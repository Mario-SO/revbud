// swift-tools-version: 6.2

import PackageDescription

/// Dependencies point inwards: adapters and the design system know the domain, and the domain
/// knows neither. Each arrow has to be written down here before the compiler allows it.
let package = Package(
    name: "Core",
    platforms: [.macOS("27.0"), .iOS("27.0")],
    products: [
        .library(
            name: "Core",
            targets: [
                "PullRequests", "Reviews", "Prompts", "Appearance",
                "GitHub", "Storage",
                "DesignSystem",
            ]
        ),
    ],
    targets: [
        // Domain
        .target(name: "PullRequests"),
        .target(name: "Reviews", dependencies: ["PullRequests"]),
        .target(name: "Prompts", dependencies: ["PullRequests", "Reviews"]),
        .target(name: "Appearance", dependencies: ["PullRequests"], resources: [.copy("Resources/Palettes")]),

        // Infrastructure
        .target(
            name: "GitHub",
            dependencies: ["PullRequests"],
            path: "Sources/Infrastructure/GitHub"
        ),
        .target(
            name: "Storage",
            dependencies: ["PullRequests", "Reviews"],
            path: "Sources/Infrastructure/Storage"
        ),

        // Interface vocabulary, shared by the three apps
        .target(name: "DesignSystem", dependencies: ["Appearance", "PullRequests", "Reviews"]),

        // Tests
        .target(name: "Fixtures", dependencies: ["PullRequests", "Reviews"], path: "Tests/Fixtures"),
        .testTarget(name: "PullRequestsTests", dependencies: ["PullRequests"]),
        .testTarget(name: "ReviewsTests", dependencies: ["Reviews", "Fixtures"]),
        .testTarget(name: "PromptsTests", dependencies: ["Prompts", "Fixtures"]),
        .testTarget(name: "AppearanceTests", dependencies: ["Appearance"]),
        .testTarget(name: "GitHubTests", dependencies: ["GitHub"]),
        .testTarget(name: "StorageTests", dependencies: ["Storage", "Fixtures"]),
        .testTarget(name: "DesignSystemTests", dependencies: ["DesignSystem", "Fixtures"]),
        .testTarget(name: "LayeringTests"),
    ]
)
