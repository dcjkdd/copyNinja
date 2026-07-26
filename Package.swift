// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "CopyNinja",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "CopyNinja", targets: ["CopyNinja"])
    ],
    dependencies: [
        .package(url: "https://github.com/Clipy/Sauce", exact: "2.5.0")
    ],
    targets: [
        .executableTarget(
            name: "CopyNinja",
            dependencies: [
                .product(name: "Sauce", package: "Sauce")
            ],
            path: "Sources/CopyNinja",
            linkerSettings: [
                .linkedLibrary("sqlite3")
            ]
        )
    ]
)
