// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Prism",
    platforms: [.macOS(.v26)],
    targets: [
        .executableTarget(
            name: "Prism",
            path: "Sources/Prism",
            swiftSettings: [
                .swiftLanguageMode(.v6),
                .defaultIsolation(MainActor.self)
            ],
            linkerSettings: [
                .linkedFramework("Carbon"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .testTarget(
            name: "PrismTests",
            dependencies: ["Prism"],
            path: "Tests/PrismTests",
            swiftSettings: [.swiftLanguageMode(.v6)]
        )
    ]
)
