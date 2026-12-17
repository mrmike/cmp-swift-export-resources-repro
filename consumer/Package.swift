// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Consumer",
    platforms: [.iOS(.v18)],
    products: [
        // Stub library only so `xcodebuild` offers a scheme for the test target.
        .library(name: "Stub", targets: ["Stub"]),
    ],
    dependencies: [
        .package(path: "../shared/SwiftPackage/Debug"),
    ],
    targets: [
        .target(name: "Stub"),
        .testTarget(
            name: "ConsumerTests",
            dependencies: [.product(name: "ReproLibrary", package: "Debug")]
        ),
    ]
)
