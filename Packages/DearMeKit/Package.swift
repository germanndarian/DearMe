// swift-tools-version: 6.2
import PackageDescription

// What a note is, how it is stored and how it is drawn. The app in App/ is only windows and menus on top of this.
let concurrency: [SwiftSetting] = [
    .defaultIsolation(MainActor.self),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("InferIsolatedConformances"),
]

let package = Package(
    name: "DearMeKit",
    platforms: [.macOS("26.0")],
    products: [
        .library(name: "DearMeCore", targets: ["DearMeCore"]),
    ],
    targets: [
        .target(name: "DearMeCore", swiftSettings: concurrency),
        .testTarget(name: "DearMeCoreTests", dependencies: ["DearMeCore"], swiftSettings: concurrency),
    ]
)
