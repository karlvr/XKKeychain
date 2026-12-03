// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "XKKeychain",
    platforms: [
        .iOS(.v12),
        .tvOS(.v12),
        .visionOS(.v1)
    ],
    products: [
        .library(name: "XKKeychain", targets: ["XKKeychain"])
    ],
    targets: [
        .target(
            name: "XKKeychain",
            path: "Pod/Classes",
            exclude: [".gitkeep"],
            publicHeadersPath: ".",
            linkerSettings: [
                .linkedFramework("Security")
            ]
        )
    ]
)
