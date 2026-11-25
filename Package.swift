// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "PipGo",
    platforms: [
        .watchOS(.v10),
        .iOS(.v17),
        .macOS(.v13)
    ],
    products: [
        .library(name: "PipGoCore", targets: ["PipGoCore"])
    ],
    targets: [
        .target(name: "PipGoCore"),
        .testTarget(name: "PipGoCoreTests", dependencies: ["PipGoCore"])
    ]
)
