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
                "SpokesCore", "SpokesDesignSystem", "SpokesTriggers", "SpokesWheel", "SpokesTextBridge",
                "SpokesContext", "SpokesActions", "SpokesNetworking", "SpokesIntelligence", "SpokesPermissions",
                "SpokesVoice", "SpokesOnboarding", "SpokesSettings", "SpokesUpdates",
            ]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.10.1")
    ],
    targets: [
        .target(name: "SpokesCore"),
        .target(name: "SpokesDesignSystem", dependencies: ["SpokesCore"]),
        .target(name: "SpokesTriggers", dependencies: ["SpokesCore"]),
        .target(name: "SpokesWheel", dependencies: ["SpokesCore", "SpokesDesignSystem"]),
        .target(name: "SpokesTextBridge", dependencies: ["SpokesCore"]),
        .target(name: "SpokesContext", dependencies: ["SpokesCore"]),
        .target(name: "SpokesActions", dependencies: ["SpokesCore"]),
        .target(name: "SpokesNetworking", dependencies: ["SpokesCore"]),
        .target(name: "SpokesIntelligence", dependencies: ["SpokesCore", "SpokesNetworking", "SpokesDesignSystem"]),
        .target(name: "SpokesPermissions", dependencies: ["SpokesCore"]),
        .target(name: "SpokesVoice", dependencies: ["SpokesCore"]),
        .target(
            name: "SpokesUpdates",
            dependencies: ["SpokesCore", .product(name: "Sparkle", package: "Sparkle")]
        ),
        .target(
            name: "SpokesOnboarding",
            dependencies: ["SpokesCore", "SpokesDesignSystem", "SpokesPermissions", "SpokesIntelligence"]
        ),
        .target(
            name: "SpokesSettings",
            dependencies: ["SpokesCore", "SpokesDesignSystem", "SpokesPermissions", "SpokesIntelligence"]
        ),
        .testTarget(name: "SpokesCoreTests", dependencies: ["SpokesCore"]),
        .testTarget(name: "SpokesTriggersTests", dependencies: ["SpokesTriggers"]),
        .testTarget(name: "SpokesWheelTests", dependencies: ["SpokesWheel"]),
        .testTarget(name: "SpokesContextTests", dependencies: ["SpokesContext", "SpokesCore"]),
        .testTarget(name: "SpokesActionsTests", dependencies: ["SpokesActions", "SpokesCore"]),
        .testTarget(name: "SpokesNetworkingTests", dependencies: ["SpokesNetworking"]),
        .testTarget(
            name: "SpokesIntelligenceTests",
            dependencies: ["SpokesIntelligence", "SpokesNetworking", "SpokesCore"]
        ),
    ],
    swiftLanguageModes: [.v6]
)
