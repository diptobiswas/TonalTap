// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "TonalTap",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "TonalTapCore", targets: ["TonalTapCore"]),
        .library(name: "TonalTapAnalysis", targets: ["TonalTapAnalysis"]),
        .executable(name: "TonalTap", targets: ["TonalTap"]),
        .executable(name: "TonalTapChecks", targets: ["TonalTapChecks"]),
        .executable(name: "TonalTapKeyEval", targets: ["TonalTapKeyEval"]),
        .executable(name: "TonalTapKeyReliabilityEval", targets: ["TonalTapKeyReliabilityEval"]),
    ],
    targets: [
        .target(name: "TonalTapCore"),
        .target(
            name: "TonalTapAnalysis",
            dependencies: ["TonalTapCore"],
            linkerSettings: [
                .linkedFramework("AVFoundation"),
                .linkedFramework("CoreML"),
            ]
        ),
        .executableTarget(
            name: "TonalTap",
            dependencies: ["TonalTapCore", "TonalTapAnalysis"],
            linkerSettings: [
                .linkedFramework("Accelerate"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("SwiftUI"),
            ]
        ),
        .executableTarget(name: "TonalTapChecks", dependencies: ["TonalTapCore", "TonalTapAnalysis"]),
        .executableTarget(
            name: "TonalTapKeyEval",
            dependencies: ["TonalTapCore", "TonalTapAnalysis"],
            linkerSettings: [.linkedFramework("AVFoundation")]
        ),
        .executableTarget(
            name: "TonalTapKeyReliabilityEval",
            dependencies: ["TonalTapCore", "TonalTapAnalysis"],
            linkerSettings: [.linkedFramework("AVFoundation")]
        ),
        .testTarget(
            name: "TonalTapCoreTests",
            dependencies: ["TonalTapCore"],
            swiftSettings: [.unsafeFlags(["-F", "/Library/Developer/CommandLineTools/Library/Developer/Frameworks"])],
            linkerSettings: [.unsafeFlags([
                "-F", "/Library/Developer/CommandLineTools/Library/Developer/Frameworks",
                "-Xlinker", "-rpath", "-Xlinker", "/Library/Developer/CommandLineTools/Library/Developer/Frameworks",
                "-Xlinker", "-rpath", "-Xlinker", "/Library/Developer/CommandLineTools/Library/Developer/usr/lib",
            ])]
        ),
        .testTarget(
            name: "TonalTapAnalysisTests",
            dependencies: ["TonalTapAnalysis", "TonalTapCore"],
            swiftSettings: [.unsafeFlags(["-F", "/Library/Developer/CommandLineTools/Library/Developer/Frameworks"])],
            linkerSettings: [.unsafeFlags([
                "-F", "/Library/Developer/CommandLineTools/Library/Developer/Frameworks",
                "-Xlinker", "-rpath", "-Xlinker", "/Library/Developer/CommandLineTools/Library/Developer/Frameworks",
                "-Xlinker", "-rpath", "-Xlinker", "/Library/Developer/CommandLineTools/Library/Developer/usr/lib",
            ])]
        ),
    ],
    swiftLanguageModes: [.v6]
)
