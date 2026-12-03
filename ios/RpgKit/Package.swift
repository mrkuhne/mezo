// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "RpgKit",
    defaultLocalization: "hu",
    platforms: [.iOS(.v26), .macOS(.v15)],
    products: [
        .library(name: "RpgAPI", targets: ["RpgAPI"]),
        .library(name: "RpgCore", targets: ["RpgCore"]),
        .library(name: "RpgDesign", targets: ["RpgDesign"]),
        .library(name: "RpgShared", targets: ["RpgShared"]),
        .library(name: "RpgWorld", targets: ["RpgWorld"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-openapi-generator", from: "1.6.0"),
        .package(url: "https://github.com/apple/swift-openapi-runtime", from: "1.7.0"),
        .package(url: "https://github.com/apple/swift-openapi-urlsession", from: "1.0.2"),
        .package(url: "https://github.com/apple/swift-http-types", from: "1.0.0"),
    ],
    targets: [
        .target(
            name: "RpgAPI",
            dependencies: [.product(name: "OpenAPIRuntime", package: "swift-openapi-runtime")],
            plugins: [.plugin(name: "OpenAPIGenerator", package: "swift-openapi-generator")]
        ),
        .target(
            name: "RpgCore",
            dependencies: [
                "RpgAPI",
                "RpgShared",
                .product(name: "OpenAPIRuntime", package: "swift-openapi-runtime"),
                .product(name: "OpenAPIURLSession", package: "swift-openapi-urlsession"),
                .product(name: "HTTPTypes", package: "swift-http-types"),
            ]
        ),
        .target(name: "RpgDesign", resources: [.process("Resources")]),
        // The living 16-bit world (mezo-r36n9.247.2): the valley, the places, their Metal scenes and art.
        .target(name: "RpgWorld", resources: [.copy("Art")]),
        .testTarget(name: "RpgWorldTests", dependencies: ["RpgWorld"]),
        // What the app and the widget extension both read (mezo-r36n9.172): no dependencies, so the extension stays small.
        .target(name: "RpgShared"),
        .testTarget(name: "RpgCoreTests", dependencies: ["RpgCore", "RpgAPI", .product(name: "HTTPTypes", package: "swift-http-types")]),
        .testTarget(name: "RpgSharedTests", dependencies: ["RpgShared"]),
    ]
)
