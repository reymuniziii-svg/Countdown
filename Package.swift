// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Countdown",
    platforms: [.macOS(.v13)],
    dependencies: [
        .package(url: "https://github.com/dmrschmidt/DSWaveformImage", .upToNextMajor(from: "14.5.0"))
    ],
    targets: [
        .executableTarget(
            name: "Countdown",
            dependencies: [
                .product(name: "DSWaveformImage", package: "DSWaveformImage")
            ],
            path: "Countdown",
            exclude: ["Info.plist", "Countdown.entitlements"]
        ),
        .testTarget(
            name: "CountdownTests",
            dependencies: ["Countdown"],
            path: "Tests/CountdownTests",
            // swift-testing's _Testing_Foundation cross-import overlay ships
            // without an importable interface in the Command Line Tools, and we
            // don't use its APIs — disable overlay auto-loading for tests so
            // importing Foundation + Testing together compiles.
            swiftSettings: [.unsafeFlags(["-disable-cross-import-overlays"])]
        )
    ]
)
