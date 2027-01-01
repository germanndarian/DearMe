import AppKit
import DearMeCore

/// The menu bar icon and the panel that opens from it. Every click on the icon opens the panel, or puts it away.
final class StatusController: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    let panel: PanelController
    private var lastClick: NSPoint?

    init(actions: NoteActions, openSettings: @escaping () -> Void) {
        panel = PanelController(actions: actions, openSettings: openSettings)
        super.init()
        item.autosaveName = "DearMe"
        item.button?.image = Self.icon
        item.button?.setAccessibilityLabel("Dear Me")
        item.button?.toolTip = "Dear Me"
        item.button?.target = self
        item.button?.action = #selector(clicked)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        panel.onClose = { [weak self] in self?.item.button?.highlight(false) }
    }

    @objc private func clicked() {
        lastClick = NSEvent.mouseLocation
        if panel.isOpen { return panel.close() }
        // This click already closed the panel, so it must not open it again.
        if panel.justClosedByClick { return }
        showPanel()
    }

    func showPanel() {
        panel.open(under: anchor)
        // The icon stays lit while its panel is open. The button clears that itself when the click ends, so wait for that.
        DispatchQueue.main.async { [weak self] in
            guard let self, panel.isOpen else { return }
            item.button?.highlight(true)
        }
    }

    /// Where the panel hangs from.
    private var anchor: NSRect {
        let button = item.button
        if let button, let window = button.window {
            let frame = window.convertToScreen(button.convert(button.bounds, to: nil))
            if window.frame.height > 0, NSScreen.screens.contains(where: { Self.isInMenuBar(frame, of: $0) }) { return frame }
        }
        // macOS 27 draws the icons itself and doesn't always say where. Use the last click on the icon, or else the top right.
        let pointer = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(pointer) } ?? NSScreen.screens[0]
        let width = button?.bounds.width ?? 30
        let x = lastClick.flatMap { screen.frame.contains($0) ? $0.x : nil } ?? screen.frame.maxX - 120
        let top = screen.visibleFrame.maxY
        return NSRect(x: x - width / 2, y: top, width: width, height: max(24, screen.frame.maxY - top))
    }

    /// Only a spot up in a screen's menu bar counts. macOS sometimes reports a made-up position at the bottom left.
    static func isInMenuBar(_ frame: NSRect, of screen: NSScreen) -> Bool {
        let bar = NSRect(x: screen.frame.minX, y: screen.visibleFrame.maxY - 2, width: screen.frame.width, height: screen.frame.maxY - screen.visibleFrame.maxY + 4)
        return frame.width > 0 && frame.minX > screen.frame.minX + 1 && bar.contains(NSPoint(x: frame.midX, y: frame.midY))
    }

    /// A small note with its corner folded, drawn in code so it follows the menu bar's colour.
    private static let icon: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            let rect = CGRect(x: 3, y: 3, width: 12, height: 12)
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setLineWidth(1.5)
            ctx.setLineJoin(.round)
            ctx.setStrokeColor(NSColor.black.cgColor)
            ctx.addPath(NoteGeometry.paper(in: rect, yDown: false))
            ctx.addPath(NoteGeometry.fold(in: rect, yDown: false))
            ctx.strokePath()
            return true
        }
        image.isTemplate = true
        return image
    }()
}
