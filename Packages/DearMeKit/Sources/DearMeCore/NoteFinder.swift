import Foundation

/// Turns file paths into notes, and walks through folders looking for them.
public nonisolated enum NoteFinder {
    /// Reads the notes at these paths. What is gone, in the Trash, twice in the list or not a note is left out.
    public static func read(_ urls: [URL]) -> [FoundNote] {
        var seen = Set<String>()
        var found: [FoundNote] = []
        for url in urls {
            let url = url.resolvingSymlinksInPath().standardizedFileURL
            guard NoteFile.isNote(url), !NoteFile.isInTrash(url), seen.insert(url.path).inserted,
                  let note = try? NoteFile.read(url) else { continue }
            found.append(FoundNote(url: url, note: note))
        }
        return found
    }

    /// The note files directly inside a folder.
    public static func notes(in folder: URL) -> [URL] {
        let items = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return items.filter(NoteFile.isNote)
    }

    /// The note files anywhere below a folder. Hidden folders and the insides of apps are skipped.
    public static func notes(below folder: URL) -> [URL] {
        guard let walker = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil,
                                                          options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { return [] }
        var found: [URL] = []
        for case let url as URL in walker where NoteFile.isNote(url) { found.append(url) }
        return found
    }
}

/// The notes Dear Me made or opened itself. Spotlight finds most notes, but not on every disk and not in every
/// folder, so these paths are kept as well.
public nonisolated struct NoteRegistry: Equatable, Sendable {
    public private(set) var paths: Set<String> = []

    public init() {}

    public static func load(from file: URL) -> NoteRegistry {
        var registry = NoteRegistry()
        if let data = try? Data(contentsOf: file), let paths = try? JSONDecoder().decode([String].self, from: data) {
            registry.paths = Set(paths)
        }
        return registry
    }

    public func save(to file: URL) {
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(paths.sorted()).write(to: file, options: .atomic)
    }

    public var urls: [URL] { paths.sorted().map { URL(fileURLWithPath: $0) } }

    public mutating func add(_ url: URL) { paths.insert(url.standardizedFileURL.path) }
    public mutating func remove(_ url: URL) { paths.remove(url.standardizedFileURL.path) }

    /// Forgets the notes that are no longer where they were. Returns true if any were forgotten.
    @discardableResult
    public mutating func prune() -> Bool {
        let gone = paths.filter { !FileManager.default.fileExists(atPath: $0) }
        paths.subtract(gone)
        return !gone.isEmpty
    }
}
