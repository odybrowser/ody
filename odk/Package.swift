// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ODK",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "ODK", targets: ["ODK"]),
        .library(name: "ODKLive", targets: ["ODKLive"]),
    ],
    targets: [
        .target(name: "ODK"),
        .target(name: "ODKLive", dependencies: ["ODK"]),
    ]
)
