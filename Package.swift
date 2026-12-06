// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "GitBar",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "GitBar", targets: ["GitBar"])
    ],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle.git", exact: "2.9.6")
    ],
    targets: [
        .executableTarget(
            name: "GitBar",
            dependencies: [.product(name: "Sparkle", package: "Sparkle")],
            path: "Sources/GitBar"
        )
    ]
)
