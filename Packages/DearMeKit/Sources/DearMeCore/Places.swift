import Foundation

/// The folders Dear Me works with.
public nonisolated struct Places: Equatable, Sendable {
    public let home: URL
    public let desktop: URL
    /// Dear Me's own folder, for what is not in any folder of the user's yet.
    public let support: URL
    /// Set for trying things out: notes are only looked for below this folder.
    public let searchOnly: URL?
    /// With `searchOnly`: ask Spotlight about that folder, as the real app asks it about the whole Mac,
    /// instead of walking through the folder.
    public var asksSpotlight = false

    public init(home: URL, desktop: URL, support: URL, searchOnly: URL? = nil) {
        self.home = home
        self.desktop = desktop
        self.support = support
        self.searchOnly = searchOnly
    }

    /// Where notes live that are written but not stuck anywhere yet.
    public var loose: URL { support.appendingPathComponent("Loose", isDirectory: true) }
    /// The list of notes Dear Me itself knows about, for places Spotlight doesn't look in.
    public var registry: URL { support.appendingPathComponent("notes.json") }

    public static func real() -> Places {
        let files = FileManager.default
        let home = files.homeDirectoryForCurrentUser
        let support = (files.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? home.appendingPathComponent("Library/Application Support")).appendingPathComponent("Dear Me", isDirectory: true)
        return Places(home: home,
                      desktop: files.urls(for: .desktopDirectory, in: .userDomainMask).first ?? home.appendingPathComponent("Desktop"),
                      support: support)
    }

    /// Everything inside one folder, which then stands in for the home folder. For tests and for trying the app
    /// without touching real folders.
    public static func contained(in root: URL) -> Places {
        Places(home: root, desktop: root.appendingPathComponent("Desktop", isDirectory: true),
               support: root.appendingPathComponent("Dear Me Support", isDirectory: true), searchOnly: root)
    }
}
