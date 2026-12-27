// swift-tools-version: 5.9
import PackageDescription

let package = Package(name: "Carcassonne", platforms: [.macOS(.v14)], targets: [
    .executableTarget(name: "Carcassonne", path: "macOS", exclude: ["engine.sh"]),
    .testTarget(name: "SessionTests", dependencies: ["Carcassonne"], path: "Tests")
])
