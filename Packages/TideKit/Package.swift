// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TideKit",
    platforms: [.iOS(.v17), .macOS(.v14), .tvOS(.v18)],
    products: [
        .library(name: "TideKit", targets: ["TideKit"]),
        .library(name: "TideUI", targets: ["TideUI"]),
    ],
    targets: [
        // Data layer: NOAA CO-OPS tides, NDBC buoys, NWS alerts, USCG bar status, sun math, rules.
        .target(name: "TideKit", resources: [.process("Resources")]),
        // SwiftUI views shared by the widget extension and the app's preview screens.
        .target(name: "TideUI", dependencies: ["TideKit"]),
        // Renders widget layouts to PNGs for eyeballing: RENDER_DIR=/some/dir swift test --filter Render
        .testTarget(name: "TideUITests", dependencies: ["TideUI"]),
        .testTarget(
            name: "TideKitTests",
            dependencies: ["TideKit"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
