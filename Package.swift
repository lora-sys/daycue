// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DayCue",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "DayCue", targets: ["DayCue"]),
        .library(name: "DayCueDomain", targets: ["DayCueDomain"]),
        .library(name: "DayCueStore", targets: ["DayCueStore"]),
        .library(name: "DayCueScheduler", targets: ["DayCueScheduler"]),
        .library(name: "DayCuePresentation", targets: ["DayCuePresentation"]),
        .library(name: "DayCueUI", targets: ["DayCueUI"])
    ],
    targets: [
        .target(name: "DayCueDomain"),
        .target(name: "DayCueStore", dependencies: ["DayCueDomain"]),
        .target(name: "DayCueScheduler", dependencies: ["DayCueDomain", "DayCueStore"]),
        .target(name: "DayCuePresentation", dependencies: ["DayCueDomain"]),
        .target(name: "DayCueUI", dependencies: ["DayCueDomain", "DayCuePresentation"]),
        .executableTarget(
            name: "DayCue",
            dependencies: [
                "DayCueDomain",
                "DayCueStore",
                "DayCueScheduler",
                "DayCuePresentation",
                "DayCueUI"
            ]
        ),
        .testTarget(name: "DayCueDomainTests", dependencies: ["DayCueDomain"]),
        .testTarget(name: "DayCueStoreTests", dependencies: ["DayCueStore", "DayCueDomain"]),
        .testTarget(name: "DayCueSchedulerTests", dependencies: ["DayCueScheduler", "DayCueDomain", "DayCueStore"]),
        .testTarget(name: "DayCuePresentationTests", dependencies: ["DayCuePresentation", "DayCueDomain"])
    ],
    swiftLanguageModes: [.v6]
)
