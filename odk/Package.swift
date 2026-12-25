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
        // core/objc/ODYCore.h as a module, with no copy of it here.
        .systemLibrary(name: "ODYCore"),
        // The text stub stands for the Chromium framework at link time and names its unversioned path in the bundle,
        // so linking needs no Chromium build and a Chromium update needs no relink.
        .target(
            name: "ODKLive",
            dependencies: ["ODK", "ODYCore"],
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "\(Context.packageDirectory)/Sources/ODYCore/Chromium Framework.tbd"])
            ]
        ),
        .target(name: "ODKStub", dependencies: ["ODK"]),
    ]
)
