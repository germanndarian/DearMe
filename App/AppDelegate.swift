import AppKit
import DearMeCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private(set) var actions: NoteActions!
    private(set) var status: StatusController!
    private var settingsWindow: SettingsWindow!
    private let login = LoginItem()
    private let hotKeys = HotKeys()
    /// Notes that were double-clicked before the app had finished starting.
    private var waiting: [URL] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = Self.mainMenu()
        var places = Places.real()
        var store = UserDefaults.standard
        if let contained = TryOut.places {
            places = contained
            store = UserDefaults(suiteName: "com.germanndarian.dearme.tryout") ?? store
        }
        let settings = AppSettings(store: store)
        actions = NoteActions(places: places, settings: settings)
        settingsWindow = SettingsWindow(settings: settings, login: login)
        status = StatusController(actions: actions, openSettings: { [weak self] in self?.settingsWindow.show() })

        waiting.forEach(actions.open)
        waiting = []
        watchShortcut(settings)
        #if DEBUG
        DebugHooks.started(self)
        #endif
    }

    /// A double-click on a note in Finder ends up here, whether Dear Me was running or not.
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls where NoteFile.isNote(url) {
            if let actions { actions.open(url) } else { waiting.append(url) }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationWillTerminate(_ notification: Notification) {
        actions?.windows.saveAll()
    }

    /// Keeps the shortcut for a new note in step with Settings.
    private func watchShortcut(_ settings: AppSettings) {
        // A try-out run must not take a shortcut away from the real app.
        if TryOut.places != nil { return }
        Task { [weak self] in
            let changes = Observations { settings.shortcutIsOn ? settings.shortcut : nil }
            for await shortcut in changes {
                guard let self else { return }
                hotKeys.removeAll()
                if let shortcut { hotKeys.set(shortcut, id: 1) { [weak self] in self?.actions.newNote() } }
            }
        }
    }

    func showSettings() { settingsWindow.show() }

    /// Dear Me shows no menu bar of its own, but ⌘C, ⌘V, ⌘Z and ⌘W only work in a note if the menu items exist.
    private static func mainMenu() -> NSMenu {
        let main = NSMenu()

        let app = NSMenu()
        app.addItem(withTitle: "Quit Dear Me", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        main.addItem(submenu: app, title: "Dear Me")

        let file = NSMenu(title: "File")
        file.addItem(withTitle: "Close", action: #selector(NotePanel.closeNote(_:)), keyEquivalent: "w")
        main.addItem(submenu: file, title: "File")

        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        main.addItem(submenu: edit, title: "Edit")
        return main
    }
}

private extension NSMenu {
    func addItem(submenu: NSMenu, title: String) {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.submenu = submenu
        addItem(item)
    }
}
