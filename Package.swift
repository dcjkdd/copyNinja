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
    targets: [
        .executableTarget(
            name: "CopyNinja",
            path: "Sources/CopyNinja",
            linkerSettings: [
                .linkedLibrary("sqlite3")
            ]
        )
    ]
)
