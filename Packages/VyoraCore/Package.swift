// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "VyoraCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(name: "VyoraCore", targets: ["VyoraCore"]),
    ],
    targets: [
        .target(name: "VyoraCore"),
        .testTarget(name: "VyoraCoreTests", dependencies: ["VyoraCore"]),
    ]
)
