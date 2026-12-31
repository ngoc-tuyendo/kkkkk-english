// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Speaking",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "SpeakingCore",
            targets: ["SpeakingCore"]
        ),
        .executable(
            name: "SpeakingApp",
            targets: ["SpeakingApp"]
        )
    ],
    targets: [
        .target(
            name: "SpeakingCore",
            path: "Speaking",
            exclude: [
                "App",
                "Resources/Assets.xcassets",
                "Info.plist"
            ],
            resources: [
                .copy("Resources/seed_data.json"),
                .copy("Resources/background.jpg"),
                .copy("Resources/app_icon.png"),
                .copy("Resources/Visuals")
            ]
        ),
        .executableTarget(
            name: "SpeakingApp",
            dependencies: ["SpeakingCore"],
            path: "Speaking/App"
        ),
        .testTarget(
            name: "SpeakingTests",
            dependencies: ["SpeakingCore"],
            path: "Tests/SpeakingTests"
        )
    ]
)
