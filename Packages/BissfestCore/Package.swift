// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "BissfestCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(name: "BissfestCore", targets: ["BissfestCore"]),
    ],
    targets: [
        .target(name: "BissfestCore"),
        .testTarget(name: "BissfestCoreTests", dependencies: ["BissfestCore"]),
    ]
)
