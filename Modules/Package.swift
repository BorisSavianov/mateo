// swift-tools-version: 6.2
import PackageDescription

// Apart from the app, a module may use only ChessCore. ModuleBoundaryTests enforces it.
let modules = ["ChessCore", "GameSession", "Engines", "Review", "Training", "Storage", "DeviceLink", "BoardUI"]

let package = Package(
    name: "Modules",
    defaultLocalization: "en",
    platforms: [.iOS("27.0"), .macOS("27.0")],
    products: modules.map { .library(name: $0, targets: [$0]) },
    targets: modules.map { name -> Target in
        .target(
            name: name,
            dependencies: name == "ChessCore" ? [] : ["ChessCore"],
            resources: name == "BoardUI" ? [.process("Resources")] : nil
        )
    } + [
        .testTarget(name: "ChessCoreTests", dependencies: ["ChessCore"], resources: [.copy("Fixtures")]),
        .testTarget(name: "BoardUITests", dependencies: ["BoardUI"]),
        .testTarget(name: "ArchitectureTests"),
    ]
)
