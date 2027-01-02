// swift-tools-version: 6.2
import PackageDescription

// Apart from the app, a module may use only ChessCore. ModuleBoundaryTests enforces it.
let modules = ["ChessCore", "GameSession", "Engines", "Review", "Training", "Storage", "DeviceLink", "BoardUI", "Scanning", "Lessons"]

let package = Package(
    name: "Modules",
    defaultLocalization: "en",
    platforms: [.iOS("27.0"), .macOS("27.0")],
    products: modules.map { .library(name: $0, targets: [$0]) },
    dependencies: [.package(path: "../Vendor/GRDB.swift")], // GRDB 7.12.1 (Scripts/fetch-dependencies.sh)
    targets: modules.map { name -> Target in
        .target(
            name: name,
            dependencies: name == "ChessCore" ? []
                : name == "Engines" ? ["ChessCore", "CStockfish"]
                : name == "Storage" ? ["ChessCore", .product(name: "GRDB", package: "GRDB.swift")] : ["ChessCore"],
            resources: name == "BoardUI" ? [.process("Resources")] : nil
        )
    } + [
        // Stockfish 19, unmodified, from Vendor/ (Scripts/fetch-dependencies.sh), and our thin layer around it.
        // memory.cpp is compiled through giveback.cpp, so that closed searches give their memory back.
        .target(
            name: "CStockfish",
            exclude: ["stockfish/main.cpp", "stockfish/memory.cpp", "stockfish/universal", "stockfish/incbin",
                      "stockfish/Makefile", "stockfish/nn-1a298aa575a0.nnue"],
            cxxSettings: [
                .headerSearchPath("stockfish"),
                .define("IS_64BIT"), .define("USE_POPCNT"), .define("USE_NEON", to: "8"), .define("USE_NEON_DOTPROD"),
                .define("NNUE_EMBEDDING_OFF"), .define("NDEBUG"),
                // Optimised in Debug too: unoptimised, a search takes about a hundred times as long.
                .unsafeFlags(["-O3", "-funroll-loops", "-fno-exceptions", "-march=armv8.2-a+dotprod"]),
            ]
        ),
        .testTarget(name: "ChessCoreTests", dependencies: ["ChessCore"], resources: [.copy("Fixtures")]),
        .testTarget(name: "BoardUITests", dependencies: ["BoardUI"]),
        .testTarget(name: "GameSessionTests", dependencies: ["GameSession"], resources: [.copy("Fixtures")]),
        .testTarget(name: "EnginesTests", dependencies: ["Engines", "GameSession"], resources: [.copy("Fixtures")]),
        .testTarget(name: "DeviceLinkTests", dependencies: ["DeviceLink"]),
        // The game over the real connection, which the app joins: no module may use both.
        .testTarget(name: "LinkPlayTests", dependencies: ["ChessCore", "DeviceLink", "GameSession"]),
        .testTarget(name: "StorageTests", dependencies: ["Storage", "SaveUntilKilled"], resources: [.copy("Fixtures")]),
        // Saves moves until the test closes it by force.
        .executableTarget(name: "SaveUntilKilled", dependencies: ["Storage"], path: "Tests/SaveUntilKilled"),
        // The real engine only for ReadingGate, which runs by hand.
        .testTarget(name: "ReviewTests", dependencies: ["Review", "Engines"]),
        .testTarget(name: "TrainingTests", dependencies: ["Training"]),
        .testTarget(name: "LessonsTests", dependencies: ["Lessons"]),
        // Every position of every lesson, looked at by the engine with LESSONS_CHECK=1.
        .testTarget(name: "LessonContentTests", dependencies: ["Lessons", "Review", "Engines", "ChessCore"]),
        // The figures of the Progress screen from raw records, through the three modules that the app joins.
        .testTarget(name: "ProgressTests", dependencies: ["Storage", "Training", "Engines"], resources: [.copy("Fixtures")]),
        .testTarget(name: "ScanningTests", dependencies: ["Scanning"], resources: [.copy("Fixtures")]),
        .testTarget(name: "ArchitectureTests"),
    ],
    cxxLanguageStandard: .cxx17
)
