// swift-tools-version: 6.0
import PackageDescription

// SwiftPM gives an executable no path to the bundle's Frameworks, where Sparkle.framework goes.
let frameworksRunpath: [LinkerSetting] = [
    .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])
]

let package = Package(
    name: "Ody",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "OdyLive", targets: ["OdyLive"]),
        .executable(name: "OdyStub", targets: ["OdyStub"]),
    ],
    dependencies: [
        .package(path: "../odk"),
        // The version Arc bundles, for its public suffix list.
        .package(url: "https://github.com/Dashlane/SwiftDomainParser", exact: "1.0.0"),
        // Ody's own choice of version: Arc bundles a fork of 2.9.4.
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.10.1"),
    ],
    targets: [
        // Keeps the app's module name, and with it Ody_Ody.bundle.
        .target(
            name: "Ody",
            dependencies: [
                .product(name: "ODK", package: "odk"),
                .product(name: "DomainParser", package: "SwiftDomainParser"),
                .product(name: "Sparkle", package: "Sparkle"),
            ],
            resources: [
                .copy("Resources/ThemeTextures"), .copy("Resources/mark-github.svg"),
                .copy("Resources/web_content_behavior.json"), .copy("Resources/Credits.html"),
            ]
        ),
        .executableTarget(
            name: "OdyLive",
            dependencies: ["Ody", .product(name: "ODKLive", package: "odk")],
            linkerSettings: frameworksRunpath
        ),
        .executableTarget(
            name: "OdyStub",
            dependencies: ["Ody", .product(name: "ODKStub", package: "odk")],
            linkerSettings: frameworksRunpath
        ),
    ]
)
