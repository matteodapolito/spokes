// swift-tools-version: 6.2
import PackageDescription

/// Every feature module of the Spokes app. The app target only composes them
/// (see docs/architecture.md). A module depends on SpokesCore and on protocols,
/// never on another feature module's concrete types, except for the few UI
/// compositions declared below.
let package = Package(
    name: "SpokesKit",
    defaultLocalization: "en",
    platforms: [.macOS(.v26)],
    products: [
        .library(
            name: "SpokesKit",
            targets: [
                "SpokesCore", "SpokesDesignSystem",
            ]
        )
    ],
    targets: [
        .target(name: "SpokesCore"),
        .target(name: "SpokesDesignSystem", dependencies: ["SpokesCore"]),
        .testTarget(name: "SpokesCoreTests", dependencies: ["SpokesCore"]),
    ],
    swiftLanguageModes: [.v6]
)
