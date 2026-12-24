// swift-tools-version: 5.9
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "FrogoUrlAds",
    platforms: [
        .iOS(.v15)
    ],
    products: [
        .library(
            name: "FrogoUrlAds",
            targets: ["FrogoUrlAds"]
        )
    ],
    targets: [
        .target(
            name: "FrogoUrlAds",
            path: "Sources/FrogoUrlAds",
            linkerSettings: [
                .linkedFramework("Foundation"),
                .linkedFramework("UIKit", .when(platforms: [.iOS])),
                .linkedFramework("WebKit", .when(platforms: [.iOS])),
                .linkedFramework("AVFoundation", .when(platforms: [.iOS])),
                .linkedFramework("ImageIO", .when(platforms: [.iOS])),
                .linkedFramework("SwiftUI", .when(platforms: [.iOS]))
            ]
        ),
        .testTarget(
            name: "FrogoUrlAdsTests",
            dependencies: ["FrogoUrlAds"],
            path: "Tests/FrogoUrlAdsTests"
        )
    ]
)
