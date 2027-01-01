import Foundation

/// The colours a note can have.
public nonisolated enum NoteColour: String, Codable, CaseIterable, Sendable {
    case yellow, orange, pink, purple, blue, green, grey

    public var name: String { rawValue.capitalized }

    public var tint: NoteTint {
        switch self {
        case .yellow: NoteTint(paper: 0xffe872, strip: 0xffd940, fold: 0xe6bd24, ink: 0x342600)
        case .orange: NoteTint(paper: 0xffc98f, strip: 0xffb468, fold: 0xe6964a, ink: 0x3c1c00)
        case .pink: NoteTint(paper: 0xffbcd6, strip: 0xff9fc4, fold: 0xe884ab, ink: 0x460a24)
        case .purple: NoteTint(paper: 0xdcc8ff, strip: 0xcaafff, fold: 0xae92ea, ink: 0x281050)
        case .blue: NoteTint(paper: 0xb4e0ff, strip: 0x95d0fd, fold: 0x74b6ea, ink: 0x06284a)
        case .green: NoteTint(paper: 0xc4f2b0, strip: 0xa9e690, fold: 0x8ccd72, ink: 0x123606)
        case .grey: NoteTint(paper: 0xecebe7, strip: 0xdbdad5, fold: 0xc2c1bb, ink: 0x1e1e1e)
        }
    }
}

/// The four colours one note is drawn with, as 0xRRGGBB.
public nonisolated struct NoteTint: Equatable, Sendable {
    public let paper, strip, fold, ink: UInt32

    public init(paper: UInt32, strip: UInt32, fold: UInt32, ink: UInt32) {
        self.paper = paper
        self.strip = strip
        self.fold = fold
        self.ink = ink
    }

    /// A whole note from one colour of the user's own: the strip and the fold a shade off the paper,
    /// and ink that stays readable on it.
    public static func derived(from paper: UInt32) -> NoteTint {
        let (r, g, b) = parts(paper)
        let isLight = luminance(paper) > 0.42
        func shade(_ amount: Double) -> UInt32 {
            // Light paper gets darker edges, dark paper lighter ones.
            isLight ? join(r * (1 - amount), g * (1 - amount), b * (1 - amount))
                    : join(r + (1 - r) * amount, g + (1 - g) * amount, b + (1 - b) * amount)
        }
        let ink = isLight ? join(r * 0.2, g * 0.2, b * 0.2)
                          : join(r + (1 - r) * 0.88, g + (1 - g) * 0.88, b + (1 - b) * 0.88)
        return NoteTint(paper: paper, strip: shade(0.09), fold: shade(0.2), ink: ink)
    }

    /// How bright a colour looks, from 0 (black) to 1 (white).
    public static func luminance(_ hex: UInt32) -> Double {
        let (r, g, b) = parts(hex)
        return 0.2126 * r + 0.7152 * g + 0.0722 * b
    }

    /// "#ffcc00" or "ffcc00" as a number. Nil for anything else.
    public static func parse(_ text: String) -> UInt32? {
        let digits = text.hasPrefix("#") ? String(text.dropFirst()) : text
        guard digits.count == 6 else { return nil }
        return UInt32(digits, radix: 16)
    }

    public static func string(_ hex: UInt32) -> String {
        "#" + String(repeating: "0", count: 6 - String(hex & 0xffffff, radix: 16).count) + String(hex & 0xffffff, radix: 16)
    }

    private static func parts(_ hex: UInt32) -> (Double, Double, Double) {
        (Double((hex >> 16) & 0xff) / 255, Double((hex >> 8) & 0xff) / 255, Double(hex & 0xff) / 255)
    }

    private static func join(_ r: Double, _ g: Double, _ b: Double) -> UInt32 {
        func byte(_ value: Double) -> UInt32 { UInt32((min(max(value, 0), 1) * 255).rounded()) }
        return byte(r) << 16 | byte(g) << 8 | byte(b)
    }
}

public nonisolated enum NotePaper: String, Codable, CaseIterable, Sendable {
    case plain, lined, grid, dots

    public var name: String { rawValue.capitalized }
}

public nonisolated enum NoteWriting: String, Codable, CaseIterable, Sendable {
    case marker, hand, clean, typed

    public var name: String { rawValue.capitalized }
}

/// One sticky note, as it is stored in its `.dearme` file. The title is not in here: it is the file's name.
public nonisolated struct Note: Codable, Equatable, Sendable, Identifiable {
    public static let currentVersion = 1

    public var version: Int
    public var id: UUID
    public var text: String
    public var colour: NoteColour
    /// A colour of the user's own, as 0xRRGGBB. When set, it is used in place of `colour`.
    public var custom: UInt32?
    public var paper: NotePaper
    public var writing: NoteWriting
    /// Degrees the note is turned on its icon, so a folder of notes looks placed by hand.
    public var tilt: Double
    public var created: Date
    public var modified: Date

    public init(text: String = "", colour: NoteColour = .yellow, custom: UInt32? = nil, paper: NotePaper = .plain,
                writing: NoteWriting = .marker, tilt: Double? = nil, now: Date = Date()) {
        version = Self.currentVersion
        id = UUID()
        self.text = text
        self.colour = colour
        self.custom = custom
        self.paper = paper
        self.writing = writing
        self.tilt = tilt ?? (Double.random(in: -2.5...2.5) * 10).rounded() / 10
        created = Self.wholeSeconds(now)
        modified = created
    }

    /// Marks the note as changed just now.
    public mutating func touch(now: Date = Date()) {
        modified = Self.wholeSeconds(now)
    }

    /// Dates are stored to the second, so a note reads back exactly as it was written.
    static func wholeSeconds(_ date: Date) -> Date {
        Date(timeIntervalSince1970: date.timeIntervalSince1970.rounded(.down))
    }

    /// The colours this note is drawn with.
    public var tint: NoteTint { custom.map(NoteTint.derived(from:)) ?? colour.tint }

    enum CodingKeys: String, CodingKey {
        case version, id, text, colour, custom, paper, writing, tilt, created, modified
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(version, forKey: .version)
        try c.encode(id, forKey: .id)
        try c.encode(text, forKey: .text)
        try c.encode(colour.rawValue, forKey: .colour)
        try c.encodeIfPresent(custom.map(NoteTint.string), forKey: .custom)
        try c.encode(paper.rawValue, forKey: .paper)
        try c.encode(writing.rawValue, forKey: .writing)
        try c.encode(tilt, forKey: .tilt)
        try c.encode(created, forKey: .created)
        try c.encode(modified, forKey: .modified)
    }

    /// Reads leniently: a missing field or a value this version doesn't know (a colour from a newer Dear Me)
    /// falls back to the default, so a note always opens.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let now = Date()
        version = (try? c.decode(Int.self, forKey: .version)) ?? Self.currentVersion
        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        text = (try? c.decode(String.self, forKey: .text)) ?? ""
        colour = (try? c.decode(String.self, forKey: .colour)).flatMap(NoteColour.init(rawValue:)) ?? .yellow
        custom = (try? c.decode(String.self, forKey: .custom)).flatMap(NoteTint.parse)
        paper = (try? c.decode(String.self, forKey: .paper)).flatMap(NotePaper.init(rawValue:)) ?? .plain
        writing = (try? c.decode(String.self, forKey: .writing)).flatMap(NoteWriting.init(rawValue:)) ?? .marker
        tilt = (try? c.decode(Double.self, forKey: .tilt)) ?? 0
        created = (try? c.decode(Date.self, forKey: .created)) ?? now
        modified = (try? c.decode(Date.self, forKey: .modified)) ?? created
    }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(self)
    }

    public static func decoded(from data: Data) throws -> Note {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(Note.self, from: data)
    }
}
