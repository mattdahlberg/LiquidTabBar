// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "LiquidTabBar",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "LiquidTabBar", targets: ["LiquidTabBar"])
    ],
    targets: [
        .target(name: "LiquidTabBar")
    ]
)
