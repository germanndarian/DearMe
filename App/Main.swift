import AppKit

@main
enum Main {
    static func main() {
        #if DEBUG
        let arguments = CommandLine.arguments
        if let index = arguments.firstIndex(of: "--snapshots"), index + 1 < arguments.count {
            return Snapshots.write(to: URL(fileURLWithPath: arguments[index + 1], isDirectory: true))
        }
        if let index = arguments.firstIndex(of: "--art"), index + 1 < arguments.count {
            return Art.write(to: URL(fileURLWithPath: arguments[index + 1], isDirectory: true))
        }
        if let index = arguments.firstIndex(of: "--samples"), index + 1 < arguments.count {
            return Snapshots.writeSamples(to: URL(fileURLWithPath: arguments[index + 1], isDirectory: true))
        }
        #endif

        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}
