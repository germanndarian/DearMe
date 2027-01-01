import AppKit
import DearMeCore
import SwiftUI

/// The panel that opens from the menu bar icon: the pad of blank notes, and every note there is, by folder.
final class PanelController {
    var onClose: () -> Void = {}
    private let actions: NoteActions
    private let openSettings: () -> Void
    private let window = PopupWindow(size: NSSize(width: PanelView.width, height: 420), bleed: PanelView.bleed)
    private var observers: [Any] = []
    private var borrowedFrom: NSRunningApplication?

    init(actions: NoteActions, openSettings: @escaping () -> Void) {
        self.actions = actions
        self.openSettings = openSettings
        window.title = "Dear Me"
        window.onClose = { [weak self] in self?.closed() }
    }

    var isOpen: Bool { window.isVisible }
    /// True right after a click outside closed the panel, so the icon's own click doesn't open it again.
    var justClosedByClick: Bool { window.justClosedByClick }

    func open(under anchor: NSRect) {
        actions.library.refresh()
        let screen = NSScreen.screens.first { $0.frame.intersects(anchor) } ?? NSScreen.main
        let room = (screen?.visibleFrame.height ?? 800) - PopupWindow.gap * 2
        let view = PanelView(actions: actions, listRoom: max(160, room - PanelView.fixedHeight),
                             close: { [weak self] in self?.close() },
                             settings: { [weak self] in self?.leaveForSettings() },
                             resize: { [weak self] size in self?.resize(size) })
        let host = NSHostingView(rootView: view)
        // The window is always exactly as big as the content says it is (`resize`).
        host.sizingOptions = []
        host.safeAreaRegions = []
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        window.present(under: anchor)
        // The search field needs the keyboard. If macOS won't give it to a panel, Dear Me comes forward for it
        // and hands the focus back afterwards.
        if !window.isKeyWindow {
            borrowedFrom = NSWorkspace.shared.frontmostApplication
            NSApp.activate(ignoringOtherApps: true)
            window.makeKey()
        }
        watchForLeaving()
    }

    func close() { window.dismiss() }

    private func leaveForSettings() {
        borrowedFrom = nil
        close()
        openSettings()
    }

    private func resize(_ size: CGSize) {
        guard size.height > 0 else { return }
        let size = NSSize(width: size.width, height: size.height.rounded(.up))
        if window.isVisible {
            window.place(size: size)
        } else {
            let edges = PanelView.bleed
            window.setContentSize(NSSize(width: size.width + edges.left + edges.right, height: size.height + edges.top + edges.bottom))
        }
    }

    /// Switching to another app or Space puts the panel away, as it does a menu.
    private func watchForLeaving() {
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.activeSpaceDidChangeNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                let isDearMe = app?.processIdentifier == ProcessInfo.processInfo.processIdentifier
                MainActor.assumeIsolated { if !isDearMe, self?.window.closesOnOutsideClick() == true { self?.close() } }
            })
        }
    }

    private func closed() {
        observers.forEach(NSWorkspace.shared.notificationCenter.removeObserver)
        observers = []
        if let app = borrowedFrom, NSApp.isActive, !NSApp.windows.contains(where: { $0.isVisible && $0.canBecomeMain }) { app.activate() }
        borrowedFrom = nil
        // Nothing is drawn while the panel is closed.
        DispatchQueue.main.async { [weak self] in
            guard let self, !window.isVisible else { return }
            window.contentView = nil
        }
        onClose()
    }

    #if DEBUG
    /// For pictures: stays open whatever is clicked.
    func pin() { window.closesOnOutsideClick = { false } }
    var picture: NSWindow { window }
    var frame: NSRect { window.contentFrame }
    #endif
}

struct PanelView: View {
    let actions: NoteActions
    /// How tall the list of notes may get before it scrolls.
    var listRoom: CGFloat = 420
    var close: () -> Void = {}
    var settings: () -> Void = {}
    var resize: (CGSize) -> Void = { _ in }
    /// False for pictures, where the system's glass doesn't draw.
    var onGlass = true
    var startingQuery = ""

    @State private var query = ""
    @State private var listHeight: CGFloat = 0
    @Environment(\.colorScheme) private var scheme
    @FocusState private var searching: Bool

    static let width: CGFloat = 384
    static let margin: CGFloat = 16
    static let radius: CGFloat = 24
    static let tile: CGFloat = 78
    /// Everything but the list: header, search, pad, footer and the gaps between them.
    static let fixedHeight: CGFloat = 300
    /// Room around the glass for its shadow.
    static let bleed = NSEdgeInsets(top: PopupWindow.gap, left: 40, bottom: 48, right: 40)

    private var library: NoteLibrary { actions.library }
    private var groups: [NoteGroup] { NoteGroups.filter(library.groups, query: query) }

    var body: some View {
        if onGlass {
            content
                .background(Color(nsColor: .windowBackgroundColor).opacity(0.5), in: .rect(cornerRadius: Self.radius, style: .continuous))
                .glassEffect(.regular, in: .rect(cornerRadius: Self.radius))
                .onGeometryChange(for: CGSize.self, of: \.size, action: resize)
                .shadow(color: .black.opacity(0.14), radius: 16, y: 6)
                .padding(.init(top: Self.bleed.top, leading: Self.bleed.left, bottom: Self.bleed.bottom, trailing: Self.bleed.right))
        } else {
            content
                .background(Color(nsColor: .windowBackgroundColor), in: .rect(cornerRadius: Self.radius, style: .continuous))
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            search
            pad
            list
            footer
        }
        .padding(Self.margin)
        .frame(width: Self.width)
        .fixedSize()
        .onAppear { query = startingQuery }
    }

    private var header: some View {
        HStack {
            Text("Dear Me").font(.system(size: 17, weight: .bold))
            Spacer()
            Button(action: settings) {
                Image(systemName: "gearshape")
                    .font(.system(size: 13, weight: .medium))
                    .frame(width: 28, height: 28)
                    .background(.primary.opacity(0.07), in: .circle)
            }
            .buttonStyle(.plain)
            .help("Settings")
            .accessibilityLabel("Settings")
        }
    }

    private var search: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Search every note", text: $query)
                .textFieldStyle(.plain)
                .focused($searching)
            if !query.isEmpty {
                Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
            }
        }
        .font(.system(size: 13))
        .padding(.horizontal, 10)
        .frame(height: 32)
        .background(.primary.opacity(0.07), in: .rect(cornerRadius: 10, style: .continuous))
    }

    /// A row of blank notes. Drag one into a folder, or click one to write first and place it later.
    private var pad: some View {
        VStack(spacing: 7) {
            HStack(spacing: 0) {
                ForEach(Array(NoteColour.allCases.enumerated()), id: \.element) { index, colour in
                    if index > 0 { Spacer(minLength: 0) }
                    DragTile(image: Self.blank(colour), label: "New \(colour.name.lowercased()) note",
                             title: { "Note" },
                             onClick: { close(); actions.newNote(colour: colour) },
                             onDrop: { try actions.padDropped(colour, at: $0) })
                        .frame(width: 46, height: 46)
                }
            }
            Text("Drag a colour into any folder, or click one to write first")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
        }
        .padding(EdgeInsets(top: 11, leading: 10, bottom: 10, trailing: 10))
        .frame(maxWidth: .infinity)
        .background(.primary.opacity(0.05), in: .rect(cornerRadius: 16, style: .continuous))
    }

    private static let blanks: [NoteColour: NSImage] = Dictionary(uniqueKeysWithValues: NoteColour.allCases.map {
        ($0, NoteLibrary.picture(of: Note(colour: $0, tilt: 0), points: 46))
    })
    private static func blank(_ colour: NoteColour) -> NSImage { blanks[colour] ?? NSImage() }

    @ViewBuilder
    private var list: some View {
        if groups.isEmpty {
            VStack(spacing: 4) {
                Text(query.isEmpty ? "No notes yet" : "No note says “\(query)”")
                    .font(.system(size: 13, weight: .semibold))
                if query.isEmpty {
                    Text("Your notes show up here, sorted by the folder they are in.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 22)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(groups) { group in
                        GroupView(group: group, actions: actions, close: close)
                    }
                }
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { listHeight = $0 }
            }
            .scrollIndicators(.never)
            .frame(height: min(max(listHeight, Self.tile), listRoom))
        }
    }

    private var footer: some View {
        HStack {
            Text(NoteGroups.summary(of: query.isEmpty ? library.groups : groups))
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
            Spacer()
            Button { close(); actions.newNote() } label: {
                Label("New note", systemImage: "plus")
                    .font(.system(size: 12.5, weight: .semibold))
                    .padding(.horizontal, 12)
                    .frame(height: 28)
                    // Plain black and white, not the glass's own greys: this is the one button that should stand out.
                    .foregroundStyle(scheme == .dark ? Color.black : Color.white)
                    .background(scheme == .dark ? Color.white : Color.black, in: .capsule)
            }
            .buttonStyle(.plain)
            .keyboardShortcut("n")
            .help("New note (⌘N)")
        }
        .padding(.top, 12)
        .overlay(alignment: .top) { Divider() }
    }
}

/// One folder's notes: its name, which opens the folder, and the notes as small pictures.
private struct GroupView: View {
    let group: NoteGroup
    let actions: NoteActions
    let close: () -> Void

    private var rows: [[FoundNote]] {
        stride(from: 0, to: group.notes.count, by: 4).map { Array(group.notes[$0..<min($0 + 4, group.notes.count)]) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                if group.kind == .loose {
                    Label("Loose", systemImage: "square.dashed").labelStyle(.titleAndIcon)
                } else {
                    Button { close(); actions.openFolder(group) } label: {
                        Label(group.name, systemImage: group.kind == .desktop ? "menubar.dock.rectangle" : "folder.fill")
                    }
                    .buttonStyle(.plain)
                    .help("Open this folder in Finder")
                }
                Spacer()
                Text(group.hint).foregroundStyle(.tertiary).fontWeight(.medium).lineLimit(1).truncationMode(.head)
            }
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(.secondary)

            ForEach(rows, id: \.first?.id) { row in
                HStack(spacing: 12) {
                    ForEach(row) { found in
                        DragTile(image: actions.library.thumbnail(for: found),
                                 label: found.note.text.isEmpty ? found.title : "\(found.title): \(found.note.text)",
                                 title: { actions.title(for: found) },
                                 onClick: { close(); actions.open(found.url) },
                                 onDrop: { try actions.noteDropped(found, at: $0) },
                                 menu: { NoteMenu.make(for: found, in: group, actions: actions, close: close) })
                            .frame(width: PanelView.tile, height: PanelView.tile)
                    }
                }
            }
        }
    }
}

/// What a right-click on a note in the panel offers.
enum NoteMenu {
    static func make(for found: FoundNote, in group: NoteGroup, actions: NoteActions, close: @escaping () -> Void) -> NSMenu {
        let menu = NSMenu()
        menu.addItem(ActionMenuItem("Open") { close(); actions.open(found.url) })
        if group.kind != .loose {
            menu.addItem(ActionMenuItem("Show in Finder") { close(); actions.showInFinder(found) })
        }
        menu.addItem(.separator())

        let colours = NSMenu()
        for colour in NoteColour.allCases {
            let item = ActionMenuItem(colour.name, isOn: found.note.custom == nil && found.note.colour == colour) {
                actions.setColour(colour, of: found)
            }
            item.image = swatch(colour)
            colours.addItem(item)
        }
        let colour = NSMenuItem(title: "Colour", action: nil, keyEquivalent: "")
        colour.submenu = colours
        menu.addItem(colour)
        menu.addItem(.separator())

        if group.kind != .desktop {
            menu.addItem(ActionMenuItem("Put on Desktop") { actions.putOnDesktop(found) })
        }
        menu.addItem(ActionMenuItem("Move to…") { close(); actions.chooseFolder(for: found) })
        menu.addItem(.separator())
        menu.addItem(ActionMenuItem("Move to Trash") { actions.trash(found) })
        return menu
    }

    private static func swatch(_ colour: NoteColour) -> NSImage {
        NSImage(size: NSSize(width: 12, height: 12), flipped: false) { rect in
            NSColor(Color(hex: colour.tint.paper)).setFill()
            NSBezierPath(ovalIn: rect.insetBy(dx: 0.5, dy: 0.5)).fill()
            NSColor.black.withAlphaComponent(0.25).setStroke()
            NSBezierPath(ovalIn: rect.insetBy(dx: 0.5, dy: 0.5)).stroke()
            return true
        }
    }
}
