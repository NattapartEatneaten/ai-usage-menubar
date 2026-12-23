// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "AIUsageApp",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "ClaudeUsage", targets: ["ClaudeUsage"])
    ],
    targets: [
        .executableTarget(
            name: "ClaudeUsage",
            path: "Sources/ClaudeUsage",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("WebKit"),
                .linkedFramework("Security"),
                .linkedFramework("UserNotifications"),
                .linkedFramework("Carbon")
            ]
        ),
        .testTarget(
            name: "ClaudeUsageTests",
            dependencies: ["ClaudeUsage"],
            path: "Tests/ClaudeUsageTests"
        )
    ]
)
