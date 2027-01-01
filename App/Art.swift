#if DEBUG
import AppKit
import DearMeCore
import SwiftUI

/// `Dear Me --art <repo folder>` draws everything Dear Me is shown with outside the app, from the app's own
/// note art: the app icon, the disk image's background, and the README's banner and buttons.
enum Art {
    static func write(to repo: URL) {
        _ = NSApplication.shared
        let files = FileManager.default

        // The app icon, in every size the asset catalog asks for.
        let iconset = repo.appendingPathComponent("App/Assets.xcassets/AppIcon.appiconset")
        try? files.createDirectory(at: iconset, withIntermediateDirectories: true)
        var images: [[String: String]] = []
        for points in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let pixels = points * scale, name = "icon-\(pixels).png"
                save(AppIcon(detailed: pixels >= 128), size: 1024, pixels: pixels, to: iconset.appendingPathComponent(name))
                images.append(["idiom": "mac", "size": "\(points)x\(points)", "scale": "\(scale)x", "filename": name])
            }
        }
        let info: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
        try? JSONSerialization.data(withJSONObject: info, options: [.prettyPrinted, .sortedKeys]).write(to: iconset.appendingPathComponent("Contents.json"))
        try? Data(#"{"info":{"author":"xcode","version":1}}"#.utf8).write(to: repo.appendingPathComponent("App/Assets.xcassets/Contents.json"))

        // The disk image's window, at both sharpnesses. build.sh joins the two into one picture.
        let disk = repo.appendingPathComponent("Tools/DiskImage")
        try? files.createDirectory(at: disk, withIntermediateDirectories: true)
        save(DiskImageBackground(), size: DiskImageBackground.size.width, pixels: 660, to: disk.appendingPathComponent("background.png"))
        save(DiskImageBackground(), size: DiskImageBackground.size.width, pixels: 1320, to: disk.appendingPathComponent("background@2x.png"))

        // The README.
        let shots = repo.appendingPathComponent("screenshots")
        try? files.createDirectory(at: shots, withIntermediateDirectories: true)
        save(AppIcon(detailed: true), size: 1024, pixels: 512, to: shots.appendingPathComponent("icon.png"))
        save(Banner(), size: Banner.size.width, pixels: 2560, to: shots.appendingPathComponent("banner.png"))
        save(ReadmeButton(title: "Download for macOS", symbol: "arrow.down.circle.fill", isMain: true), size: 300, pixels: 900,
             to: shots.appendingPathComponent("button-download.png"))
        save(ReadmeButton(title: "Website", symbol: "safari.fill", isMain: false), size: 190, pixels: 570,
             to: shots.appendingPathComponent("button-website.png"))
    }

    /// Draws a view that is `size` points wide into a picture `pixels` wide.
    private static func save(_ view: some View, size: CGFloat, pixels: Int, to file: URL) {
        let renderer = ImageRenderer(content: view)
        renderer.scale = CGFloat(pixels) / size
        guard let image = renderer.cgImage else { return }
        try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: file)
    }

    /// A note as a picture, for placing in the art.
    static func note(_ text: String, _ colour: NoteColour, paper: NotePaper = .plain, writing: NoteWriting = .marker) -> Image {
        Image(nsImage: NSImage(cgImage: NoteRenderer.bitmap(of: Note(text: text, colour: colour, paper: paper, writing: writing, tilt: 0),
                                                            pixels: 512).cgImage!, size: NSSize(width: 256, height: 256))).resizable()
    }

    static let folderBlue = LinearGradient(colors: [Color(hex: 0x7ccaff), Color(hex: 0x3a9df2)], startPoint: .top, endPoint: .bottom)
}

/// The app icon: a yellow note stuck on Finder's folder blue. Drawn on a 1024 point canvas, in the shape and with
/// the margins macOS icons have.
private struct AppIcon: View {
    /// Small sizes leave the writing out: it would only be noise.
    let detailed: Bool

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 186, style: .continuous)
                .fill(Art.folderBlue)
                .overlay(RoundedRectangle(cornerRadius: 186, style: .continuous).strokeBorder(.white.opacity(0.28), lineWidth: 6))
                .frame(width: 824, height: 824)
                .shadow(color: .black.opacity(0.28), radius: 18, y: 12)
            paper
                .frame(width: 560, height: 560)
                .rotationEffect(.degrees(-5))
                .offset(y: 6)
        }
        .frame(width: 1024, height: 1024)
    }

    private var paper: some View {
        let tint = NoteColour.yellow.tint
        return ZStack(alignment: .topLeading) {
            IconPaper().fill(Color(hex: tint.paper)).shadow(color: .black.opacity(0.32), radius: 22, y: 16)
            Rectangle().fill(Color(hex: tint.strip)).frame(height: 560 * NoteGeometry.stripFraction)
            IconFold().fill(Color(hex: tint.fold)).shadow(color: .black.opacity(0.22), radius: 6, x: -3, y: -3)
            if detailed {
                Text("Dear\nme,")
                    .font(Font(NoteRenderer.font(for: .marker, size: 150) as CTFont))
                    .lineSpacing(-22)
                    .foregroundStyle(Color(hex: tint.ink))
                    .padding(.top, 560 * NoteGeometry.stripFraction + 34)
                    .padding(.leading, 64)
            }
        }
        .clipShape(IconPaper())
        .compositingGroup()
        .shadow(color: .black.opacity(0.3), radius: 20, y: 14)
    }
}

private nonisolated struct IconPaper: Shape {
    func path(in rect: CGRect) -> Path { Path(NoteGeometry.paper(in: rect, yDown: true)) }
}

private nonisolated struct IconFold: Shape {
    func path(in rect: CGRect) -> Path { Path(NoteGeometry.fold(in: rect, yDown: true)) }
}

/// The window that opens from the disk image. build.sh puts Dear Me on the left spot and Applications on the right.
private struct DiskImageBackground: View {
    static let size = CGSize(width: 660, height: 420)
    /// Where Finder puts the two icons (their centres, from the top left).
    static let app = CGPoint(x: 170, y: 236), applications = CGPoint(x: 490, y: 236)

    var body: some View {
        ZStack(alignment: .topLeading) {
            Art.folderBlue
            // A few notes peeking in from the edges.
            Art.note("", .pink).frame(width: 150, height: 150).rotationEffect(.degrees(-14)).position(x: 18, y: 398)
            Art.note("", .green).frame(width: 140, height: 140).rotationEffect(.degrees(12)).position(x: 648, y: 22)
            Art.note("", .purple).frame(width: 130, height: 130).rotationEffect(.degrees(-8)).position(x: 640, y: 404)
            // The message, on a note of its own.
            ZStack {
                Art.note("", .yellow).frame(width: 300, height: 300).scaleEffect(x: 1.24, y: 0.44)
                VStack(spacing: 0) {
                    Text("Dear me,").font(Font(NoteRenderer.font(for: .marker, size: 30) as CTFont))
                    Text("drag Dear Me into Applications").font(Font(NoteRenderer.font(for: .hand, size: 19) as CTFont))
                }
                .foregroundStyle(Color(hex: NoteColour.yellow.tint.ink))
                .offset(y: 10)
            }
            .rotationEffect(.degrees(-2))
            .position(x: 330, y: 74)
            // Soft spots the two icons land on, and the way from one to the other.
            ForEach([Self.app, Self.applications], id: \.x) { spot in
                RoundedRectangle(cornerRadius: 30, style: .continuous).fill(.white.opacity(0.16))
                    .frame(width: 172, height: 186).position(x: spot.x, y: spot.y + 12)
            }
            Arrow().stroke(.white.opacity(0.92), style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))
                .frame(width: 96, height: 40).position(x: 330, y: 232)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .clipped()
    }

    /// A hand-drawn arrow: a slight arc with an open head.
    private nonisolated struct Arrow: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.midY + 6))
            path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.midY), control: CGPoint(x: rect.midX, y: rect.minY - 4))
            path.move(to: CGPoint(x: rect.maxX - 20, y: rect.midY - 16))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX - 22, y: rect.midY + 14))
            return path
        }
    }
}

/// The picture at the top of the README.
private struct Banner: View {
    static let size = CGSize(width: 1280, height: 520)

    var body: some View {
        ZStack {
            Art.folderBlue
            // Notes scattered to both sides, as in a folder someone actually uses.
            placed(Art.note("Final versions only. Drafts go in Old", .yellow), 190, -7, 150, 150)
            placed(Art.note("Hand in by Fri 15 Jan!", .pink), 170, 6, 290, 392)
            placed(Art.note("Ask Lena for the stats slides", .blue, paper: .grid, writing: .clean), 150, -4, 88, 410)
            placed(Art.note("Delete after the tax return", .grey, paper: .lined), 180, 5, 1120, 150)
            placed(Art.note("Sort these on Sunday", .green, paper: .dots, writing: .typed), 160, -6, 1000, 392)
            placed(Art.note("Guest Wi-Fi is on the router", .purple, writing: .hand), 150, 8, 1190, 400)
            VStack(spacing: 14) {
                AppIcon(detailed: true).frame(width: 1024, height: 1024).scaleEffect(0.15).frame(width: 154, height: 154)
                Text("Dear Me").font(.system(size: 84, weight: .bold, design: .rounded)).tracking(-2)
                Text("Sticky notes that live in your folders.").font(.system(size: 30, weight: .medium, design: .rounded)).opacity(0.92)
            }
            .foregroundStyle(.white)
            .shadow(color: Color(hex: 0x0b4f96).opacity(0.35), radius: 14, y: 6)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .clipped()
    }

    private func placed(_ note: Image, _ side: CGFloat, _ tilt: Double, _ x: CGFloat, _ y: CGFloat) -> some View {
        note.frame(width: side, height: side).rotationEffect(.degrees(tilt)).position(x: x, y: y)
    }
}

/// A button for the README, drawn as a picture because GitHub shows no buttons of its own.
private struct ReadmeButton: View {
    let title: String, symbol: String, isMain: Bool

    var body: some View {
        Label(title, systemImage: symbol)
            .font(.system(size: 19, weight: .semibold, design: .rounded))
            .foregroundStyle(isMain ? Color(hex: NoteColour.yellow.tint.ink) : .white)
            .padding(.horizontal, 26)
            .frame(height: 56)
            .background(isMain ? AnyShapeStyle(Color(hex: NoteColour.yellow.tint.paper)) : AnyShapeStyle(Art.folderBlue), in: .capsule)
            .overlay(Capsule().strokeBorder(.black.opacity(0.1), lineWidth: 1))
            .padding(6)
            .fixedSize()
    }
}
#endif
