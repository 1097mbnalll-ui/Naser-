// swift-tools-version: 6.0
// Core logic for «نبأ عظيم»: catalog models, Arabic text helpers, the "what to suggest now"
// rules and search. No UI here, so it can be tested with `swift test` on a Mac.
import PackageDescription

let package = Package(
    name: "NabaKit",
    defaultLocalization: "ar",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "NabaKit", targets: ["NabaKit"]),
    ],
    targets: [
        .target(name: "NabaKit"),
        .testTarget(name: "NabaKitTests", dependencies: ["NabaKit"]),
    ]
)
