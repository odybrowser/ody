// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ODK",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "ODK", targets: ["ODK"]),
        .library(name: "ODKLive", targets: ["ODKLive"]),
        .library(name: "ODKStub", targets: ["ODKStub"]),
    ],
    targets: [
        .target(name: "ODK"),
        .target(name: "ODKLive", dependencies: ["ODK"]),
        .target(name: "ODKStub", dependencies: ["ODK"]),
    ]
)
