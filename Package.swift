// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "hitap",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "hitap", targets: ["hitap"]),
    ],
    targets: [
        // Pure logic: config, usage names, mapping plans. No IOKit, no files, no processes.
        .target(name: "HitapCore"),
        // macOS boundary: IOKit, launchd, CLI.
        .executableTarget(name: "hitap", dependencies: ["HitapCore"]),
        .testTarget(name: "HitapCoreTests", dependencies: ["HitapCore"]),
    ],
    swiftLanguageModes: [.v5]
)
