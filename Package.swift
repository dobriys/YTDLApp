// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "YTDLApp",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(
            name: "YTDLApp",
            path: "Sources/YTDLApp",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "YTDLAppTests",
            dependencies: ["YTDLApp"],
            path: "Tests/YTDLAppTests",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
