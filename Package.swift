// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "ZCinemaMac",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "ZCinemaKit", targets: ["ZCinemaKit"]),
        .executable(name: "zcinema", targets: ["zcinema"]),
    ],
    targets: [
        .target(
            name: "CZCinemaUSB",
            linkerSettings: [.linkedFramework("IOKit"), .linkedFramework("CoreFoundation")]
        ),
        .target(
            name: "ZCinemaKit",
            dependencies: ["CZCinemaUSB"],
            linkerSettings: [.linkedFramework("IOKit")]
        ),
        .executableTarget(
            name: "zcinema",
            dependencies: ["ZCinemaKit"]
        ),
    ]
)
