// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Rapid",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "Engine", targets: ["Engine"]),
        .library(name: "Game", targets: ["Game"]),
        .library(name: "ContentKit", targets: ["ContentKit"]),
        .library(name: "Store", targets: ["Store"]),
        .executable(name: "PackBuilder", targets: ["PackBuilder"]),
    ],
    dependencies: [
        .package(url: "https://github.com/open-spaced-repetition/swift-fsrs", exact: "6.0.0"),
    ],
    targets: [
        .target(
            name: "FSRSBridge",
            dependencies: [.product(name: "FSRS", package: "swift-fsrs")],
            path: "Engine/Sources/FSRSBridge"
        ),
        .target(
            name: "Engine",
            dependencies: ["FSRSBridge"],
            path: "Engine/Sources/Engine"
        ),
        .target(
            name: "Game",
            dependencies: ["Engine"],
            path: "Game/Sources/Game"
        ),
        .target(
            name: "ContentKit",
            dependencies: ["Engine"],
            path: "Tools/PackBuilder/Sources/ContentKit"
        ),
        .executableTarget(
            name: "PackBuilder",
            dependencies: ["ContentKit"],
            path: "Tools/PackBuilder/Sources/PackBuilder"
        ),
        // SwiftData storage. Compiles to an empty module where SwiftData is missing (Linux CI).
        .target(
            name: "Store",
            dependencies: ["Engine", "Game", "ContentKit"],
            path: "Store/Sources/Store"
        ),
        .testTarget(name: "EngineTests", dependencies: ["Engine", "ContentKit", "FSRSBridge"], path: "Tests/EngineTests"),
        .testTarget(name: "PackBuilderTests", dependencies: ["ContentKit", "Engine", "Game"], path: "Tests/PackBuilderTests"),
        .testTarget(name: "GameTests", dependencies: ["Game", "Engine", "ContentKit"], path: "Tests/GameTests"),
    ]
)
