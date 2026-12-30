// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "ProtonVault", platforms: [.macOS(.v13)], targets: [.executableTarget(name: "ProtonVault", resources: [.process("RuntimeAssets")]), .testTarget(name: "ProtonVaultTests", dependencies: ["ProtonVault"])])
