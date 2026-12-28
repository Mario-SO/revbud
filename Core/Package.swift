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
                "PullRequests", "Reviews", "Prompts", "Accounts", "Appearance", "Reading",
                "GitHub", "Storage", "Highlighting", "Listening",
                "DesignSystem",
            ]
        ),
    ],
    targets: [
        // Domain
        .target(name: "PullRequests"),
        .target(name: "Reviews", dependencies: ["PullRequests"]),
        .target(name: "Prompts", dependencies: ["PullRequests", "Reviews"]),
        .target(name: "Accounts"),
        .target(name: "Appearance", dependencies: ["PullRequests"], resources: [.copy("Resources/Palettes")]),

        .target(name: "Reading", dependencies: ["PullRequests"]),

        // Infrastructure
        .target(
            name: "GitHub",
            dependencies: ["Accounts", "PullRequests", "Reviews"],
            path: "Sources/Infrastructure/GitHub"
        ),
        .target(
            name: "Storage",
            dependencies: ["PullRequests", "Reviews"],
            path: "Sources/Infrastructure/Storage"
        ),
        .target(
            name: "Highlighting",
            dependencies: ["Appearance", "PullRequests"],
            path: "Sources/Infrastructure/Highlighting",
            resources: [.copy("Resources/HighlightJS")]
        ),

        .target(name: "Listening", dependencies: ["Reviews"], path: "Sources/Infrastructure/Listening"),

        // Interface vocabulary, shared by the three apps
        .target(name: "DesignSystem", dependencies: ["Accounts", "Appearance", "PullRequests", "Reading", "Reviews"]),

        // Tests
        .target(name: "Fixtures", dependencies: ["PullRequests", "Reviews"], path: "Tests/Fixtures"),
        .testTarget(name: "PullRequestsTests", dependencies: ["PullRequests"]),
        .testTarget(name: "ReviewsTests", dependencies: ["Reviews", "Fixtures"]),
        .testTarget(name: "PromptsTests", dependencies: ["Prompts", "Fixtures"]),
        .testTarget(name: "AccountsTests", dependencies: ["Accounts"]),
        .testTarget(name: "AppearanceTests", dependencies: ["Appearance"]),
        .testTarget(name: "ReadingTests", dependencies: ["Reading", "Fixtures"]),
        .testTarget(name: "GitHubTests", dependencies: ["Accounts", "Fixtures", "GitHub", "PullRequests", "Reviews"]),
        .testTarget(name: "StorageTests", dependencies: ["Storage", "Fixtures"]),
        .testTarget(name: "HighlightingTests", dependencies: ["Appearance", "Highlighting", "Fixtures"]),
        .testTarget(name: "DesignSystemTests", dependencies: ["DesignSystem", "Fixtures"]),
        .testTarget(name: "LayeringTests"),
    ]
)
