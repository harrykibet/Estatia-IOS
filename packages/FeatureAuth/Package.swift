// swift-tools-version: 6.1

import PackageDescription

let package = Package(
    name: "FeatureAuth",
    platforms: [
        .iOS(.v18),
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "FeatureAuth",
            targets: ["FeatureAuth"]
        )
    ],
    dependencies: [
        .package(path: "../CoreAppData"),
        .package(path: "../CoreDesignSystem"),
        .package(path: "../CoreSecurity")
    ],
    targets: [
        .target(
            name: "FeatureAuth",
            dependencies: [
                .product(
                    name: "CoreAppData",
                    package: "CoreAppData"
                ),
                .product(name: "CoreDesignSystem", package: "CoreDesignSystem"),
                .product(name: "CoreSecurity", package: "CoreSecurity")
            ],
            path: "Sources/FeatureAuth",
            resources: [
                .process("Resources")
            ]
        )
    ]
)
