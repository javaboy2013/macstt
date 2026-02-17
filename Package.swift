// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "MacSTT",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "MacSTTCore", targets: ["MacSTTCore"]),
        .executable(name: "MacSTTApp", targets: ["MacSTTApp"])
    ],
    targets: [
        .target(
            name: "MacSTTCore"
        ),
        .executableTarget(
            name: "MacSTTApp",
            dependencies: ["MacSTTCore"]
        ),
        .testTarget(
            name: "MacSTTCoreTests",
            dependencies: ["MacSTTCore"]
        )
    ]
)
