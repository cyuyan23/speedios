// swift-tools-version:5.9
import PackageDescription

// Host-app-free unit tests for the subscription parser.
// ProxyNode.swift and SubscriptionParser.swift only depend on Foundation,
// so they can be compiled and tested directly on the macOS CI runner with
// SwiftPM — no iOS simulator, no TEST_HOST, no Info.plist build-input phase.
let package = Package(
    name: "ParserCore",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "ParserCore", targets: ["ParserCore"])
    ],
    targets: [
        .target(
            name: "ParserCore",
            path: ".",
            sources: [
                "V2rayN/Models/ProxyNode.swift",
                "V2rayN/Services/SubscriptionParser.swift",
                "Shared/Constants.swift",
                "PacketTunnel/XrayConfigBuilder.swift"
            ]
        ),
        .testTarget(
            name: "ParserCoreTests",
            dependencies: ["ParserCore"],
            path: "Tests/ParserTests"
        )
    ]
)
