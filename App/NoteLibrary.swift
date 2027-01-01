import AppKit
import DearMeCore
import Observation

extension Notification.Name {
    /// Posted after a note window saved its note, so the panel shows it as it is now.
    static let dearMeNoteSaved = Notification.Name("DearMeNoteSaved")
}

/// Every note on the Mac that Dear Me can find. Three sources, put together: what Spotlight finds, the notes
/// Dear Me made or opened itself (Spotlight doesn't look everywhere), and the loose notes in Dear Me's own folder.
@Observable
final class NoteLibrary {
    let places: Places
    private(set) var notes: [FoundNote] = []
    private(set) var groups: [NoteGroup] = []

    @ObservationIgnored private var registry: NoteRegistry
    @ObservationIgnored private let spotlight = NSMetadataQuery()
    @ObservationIgnored private var observers: [Any] = []
    @ObservationIgnored private var pending: Task<Void, Never>?
    @ObservationIgnored private var thumbnails: [String: (note: Note, image: NSImage)] = [:]

    init(places: Places) {
        self.places = places
        registry = NoteRegistry.load(from: places.registry)

        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: .dearMeNoteSaved, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshSoon() }
        })
        if usesSpotlight {
            // Found by the ending, so notes are found even before macOS has learnt the file type.
            spotlight.predicate = NSPredicate(format: "kMDItemFSName LIKE[c] %@", "*.\(NoteFile.fileExtension)")
            spotlight.searchScopes = places.searchOnly.map { [$0] } ?? [NSMetadataQueryLocalComputerScope]
            for name in [NSNotification.Name.NSMetadataQueryDidFinishGathering, .NSMetadataQueryDidUpdate] {
                observers.append(center.addObserver(forName: name, object: spotlight, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.refreshSoon() }
                })
            }
            spotlight.start()
        }
        refresh()
    }

    private var usesSpotlight: Bool { places.searchOnly == nil || places.asksSpotlight }

    /// Looks again. Cheap enough to call whenever something may have changed.
    func refresh() {
        pending?.cancel()
        pending = nil
        var urls = NoteFinder.notes(in: places.loose) + registry.urls
        if !usesSpotlight, let only = places.searchOnly {
            urls += NoteFinder.notes(below: only)
        } else {
            spotlight.disableUpdates()
            for case let item as NSMetadataItem in spotlight.results {
                if let path = item.value(forAttribute: NSMetadataItemPathKey) as? String { urls.append(URL(fileURLWithPath: path)) }
            }
            spotlight.enableUpdates()
        }
        let found = NoteFinder.read(urls)
        if found != notes {
            notes = found
            groups = NoteGroups.make(from: found, places: places)
            let kept = Set(found.map(\.id))
            thumbnails = thumbnails.filter { kept.contains($0.key) }
        }
        if registry.prune() { registry.save(to: places.registry) }
    }

    /// Looks again in a moment. Several calls in a row make one look.
    func refreshSoon() {
        guard pending == nil else { return }
        pending = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            self?.refresh()
        }
    }

    /// Keeps a note's place, so it is still listed where Spotlight doesn't look.
    func remember(_ url: URL) {
        guard !registry.paths.contains(url.standardizedFileURL.path) else { return }
        registry.add(url)
        registry.save(to: places.registry)
    }

    func isLoose(_ url: URL) -> Bool {
        url.deletingLastPathComponent().standardizedFileURL.path == places.loose.standardizedFileURL.path
    }

    /// A small picture of the note for the panel, drawn once and kept until the note changes.
    func thumbnail(for found: FoundNote) -> NSImage {
        if let kept = thumbnails[found.id], kept.note == found.note { return kept.image }
        let image = Self.picture(of: found.note, points: 78)
        thumbnails[found.id] = (found.note, image)
        return image
    }

    static func picture(of note: Note, points: CGFloat) -> NSImage {
        let rep = NoteRenderer.bitmap(of: note, pixels: Int(points * 2))
        rep.size = NSSize(width: points, height: points)
        let image = NSImage(size: rep.size)
        image.addRepresentation(rep)
        return image
    }
}
