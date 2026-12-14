// swift-tools-version: 6.1
// This is a Skip (https://skip.dev) package.
import PackageDescription

let package = Package(
    name: "skip-trial",
    defaultLocalization: "en",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "SkipTrial", type: .dynamic, targets: ["SkipTrial"]),
    ],
    dependencies: [
        .package(url: "https://github.com/skiptools/skip.git", from: "1.9.26"),
        .package(url: "https://github.com/skiptools/skip-fuse-ui.git", from: "1.0.0"),
        .package(path: "../../Packages/TideKit")
    ],
    targets: [
        .target(name: "SkipTrial", dependencies: [
            .product(name: "SkipFuseUI", package: "skip-fuse-ui"),
            .product(name: "TideKit", package: "TideKit"),
            // Apple only: the real Swift Charts widget view, to compare with the Android chart.
            .product(name: "TideUI", package: "TideKit", condition: .when(platforms: [.iOS, .macOS]))
        ], resources: [.process("Resources")], plugins: [.plugin(name: "skipstone", package: "skip")]),
    ]
)
