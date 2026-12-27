// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Turnaround",
    defaultLocalization: "en",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "TurnaroundEngine", targets: ["TurnaroundEngine"]),
    ],
    targets: [
        .target(name: "TurnaroundEngine", resources: [.copy("Strings")]),
        .executableTarget(name: "play", dependencies: ["TurnaroundEngine"]),
        .target(name: "Players", dependencies: ["TurnaroundEngine"]),
        .executableTarget(name: "balance", dependencies: ["TurnaroundEngine", "Players"]),
        .testTarget(name: "EngineTests", dependencies: ["TurnaroundEngine", "Players"]),
    ]
)
