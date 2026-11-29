// swift-tools-version:6.0
// Alondra1 for Mac (DEV). Built with SwiftPM; scripts/build-app.sh wraps the executable into Alondra1 Dev.app.
import PackageDescription

let package = Package(
    name: "Alondra1Mac",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "Alondra1Mac", targets: ["Alondra1Mac"])],
    dependencies: [.package(path: "Alondra1Kit")],
    targets: [
        .executableTarget(
            name: "Alondra1Mac",
            dependencies: [.product(name: "Alondra1Kit", package: "Alondra1Kit"), .product(name: "Alondra1UI", package: "Alondra1Kit")],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
