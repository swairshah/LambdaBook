// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LambdaBook",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "LambdaCore", targets: ["LambdaCore"]),
        .executable(name: "LambdaBookApp", targets: ["LambdaBookApp"]),
    ],
    dependencies: [
        .package(url: "https://github.com/mgriebling/SwiftMath.git", exact: "1.7.3"),
    ],
    targets: [
        .target(
            name: "LambdaCore",
            path: "Sources/LambdaCore"
        ),
        .executableTarget(
            name: "LambdaBookApp",
            dependencies: [
                "LambdaCore",
                .product(name: "SwiftMath", package: "SwiftMath"),
            ],
            path: "Sources/LambdaBookApp"
        ),
        .testTarget(
            name: "LambdaCoreTests",
            dependencies: ["LambdaCore"],
            path: "Tests/LambdaCoreTests"
        ),
    ]
)
