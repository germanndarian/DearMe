import DearMeCore
import Foundation

/// Running Dear Me inside one folder, for trying it out without touching real folders. Works in every build.
///
/// - `DEARME_HOME=<folder>`: the folder stands in for the home folder. Notes are only looked for in it, loose
///   notes and the list of known notes live in it, settings are kept apart, and no shortcut is taken.
/// - `DEARME_SPOTLIGHT=1`: with `DEARME_HOME`, finds notes by asking Spotlight about that folder, the way Dear Me
///   usually asks it about the whole Mac, instead of walking through the folder.
enum TryOut {
    static let places: Places? = {
        let environment = ProcessInfo.processInfo.environment
        guard let home = environment["DEARME_HOME"], !home.isEmpty else { return nil }
        var places = Places.contained(in: URL(fileURLWithPath: home, isDirectory: true))
        places.asksSpotlight = environment["DEARME_SPOTLIGHT"] != nil
        return places
    }()
}
