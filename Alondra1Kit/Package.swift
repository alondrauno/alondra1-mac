// swift-tools-version:6.0
// Alondra1Kit: the shared core (models, rules, storage, sync, cloud) and shared SwiftUI of the Apple clients.
// Canonical copy: alondra1-mac/Alondra1Kit. Mirrored unchanged into alondra1-iphone/Alondra1Kit (scripts/sync-kit.sh).
import PackageDescription

let package = Package(
    name: "Alondra1Kit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "Alondra1Kit", targets: ["Alondra1Kit"]),
        .library(name: "Alondra1UI", targets: ["Alondra1UI"]),
    ],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift.git", exact: "7.5.0"),
    ],
    targets: [
        .target(
            name: "Alondra1Kit",
            dependencies: [.product(name: "GRDB", package: "GRDB.swift")],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .target(
            name: "Alondra1UI",
            dependencies: ["Alondra1Kit"],
            resources: [.copy("Resources/notes-editor"), .copy("Resources/Images")],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "Alondra1KitTests",
            dependencies: ["Alondra1Kit"],
            resources: [.copy("Fixtures")],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
