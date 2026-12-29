// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FinancasCore",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "FinancasCore", targets: ["FinancasCore"])
    ],
    targets: [
        .target(name: "FinancasCore"),
        .testTarget(name: "FinancasCoreTests", dependencies: ["FinancasCore"]),
    ]
)
