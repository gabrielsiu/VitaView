// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "VitaView",
    platforms: [
        // SwiftUI's Metal `layerEffect` requires these.
        .iOS(.v17), .macCatalyst(.v17), .macOS(.v14), .visionOS(.v1),
    ],
    products: [
        .library(name: "VitaView", targets: ["VitaView"]),
    ],
    targets: [
        .target(name: "VitaView", resources: [.process("Shaders")]),
        .testTarget(name: "VitaViewTests", dependencies: ["VitaView"]),
    ]
)
