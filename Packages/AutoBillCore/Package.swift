// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "AutoBillCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "AutoBillCore", targets: ["AutoBillCore"])
    ],
    targets: [
        .target(name: "AutoBillCore"),
        .testTarget(name: "AutoBillCoreTests", dependencies: ["AutoBillCore"])
    ]
)
