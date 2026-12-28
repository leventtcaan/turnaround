// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Turnaround",
    defaultLocalization: "en",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "TurnaroundEngine", targets: ["TurnaroundEngine"]),
        .library(name: "TurnaroundUI", targets: ["TurnaroundUI"]),
        .library(name: "Players", targets: ["Players"]), // the on-screen test plays with these
    ],
    targets: [
        .target(name: "TurnaroundEngine", resources: [.copy("Strings"), .copy("Numbers")]),
        .target(name: "TurnaroundUI", dependencies: ["TurnaroundEngine"], resources: [.copy("Art")]),
        .executableTarget(name: "shots", dependencies: ["TurnaroundEngine", "TurnaroundUI"]),
        .executableTarget(name: "play", dependencies: ["TurnaroundEngine"]),
        .target(name: "Players", dependencies: ["TurnaroundEngine"]),
        .executableTarget(name: "balance", dependencies: ["TurnaroundEngine", "Players"]),
        .testTarget(name: "EngineTests", dependencies: ["TurnaroundEngine", "Players"]),
        .testTarget(name: "AppTests", dependencies: ["TurnaroundUI", "TurnaroundEngine"]),
    ]
)
