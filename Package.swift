// swift-tools-version: 6.1

import PackageDescription

let package = Package(
    name: "cronos",
    platforms: [
        .macOS(.v14)
    ],
    targets: [
        .executableTarget(
            name: "cronos",
            path: "Sources/cronos",
            resources: [
                .copy("Resources/branding/cronos-wordmark.pdf"),
                .copy("Resources/branding/cronos-menubar.pdf")
            ]
        ),
        .testTarget(
            name: "cronosTests",
            dependencies: ["cronos"],
            path: "Tests/cronosTests"
        )
    ]
)
