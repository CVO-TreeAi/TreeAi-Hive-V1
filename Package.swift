// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "HiveSwarmIOS",
    platforms: [
        .iOS(.v17)
    ],
    products: [
        .library(
            name: "HiveSwarmIOS",
            targets: ["HiveSwarmIOS"]),
    ],
    dependencies: [
        .package(url: "https://github.com/get-convex/convex-swift", from: "0.1.0"),
        .package(url: "https://github.com/apple/swift-algorithms", from: "1.0.0"),
        .package(url: "https://github.com/CombineCommunity/CombineExt", from: "1.8.0"),
        .package(url: "https://github.com/vapor/websocket-kit", from: "2.6.0"),
    ],
    targets: [
        .target(
            name: "HiveSwarmIOS",
            dependencies: [
                .product(name: "ConvexSwift", package: "convex-swift"),
                .product(name: "Algorithms", package: "swift-algorithms"),
                .product(name: "CombineExt", package: "CombineExt"),
                .product(name: "WebSocketKit", package: "websocket-kit"),
            ]
        ),
        .testTarget(
            name: "HiveSwarmIOSTests",
            dependencies: ["HiveSwarmIOS"]
        ),
    ]
)