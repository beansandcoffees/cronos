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
            path: "Sources/cronos"
        ),
        .testTarget(
            name: "cronosTests",
            dependencies: ["cronos"],
            path: "Tests/cronosTests"
        )
    ]
)
