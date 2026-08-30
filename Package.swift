// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Interlac",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "Interlac", targets: ["Interlac"]),
    ],
    targets: [
        .executableTarget(
            name: "Interlac",
            path: "Sources/Interlac"
        ),
    ]
)
