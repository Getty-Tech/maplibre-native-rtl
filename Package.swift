// swift-tools-version:5.3
// Written by scripts/publish.sh for android-13.0.2-ios-6.25.0-rtl2. Do not edit by hand.
import PackageDescription

let package = Package(
    name: "MapLibre Native",
    products: [
        .library(
            name: "MapLibre",
            targets: ["MapLibre"])
    ],
    dependencies: [
    ],
    targets: [
        .binaryTarget(
            name: "MapLibre",
            url: "https://github.com/Getty-Tech/maplibre-native-rtl/releases/download/android-13.0.2-ios-6.25.0-rtl2/MapLibre.dynamic.xcframework.zip",
            checksum: "2f7d9347d95f848900fac49d6fd3373d026131099cb5c889770990679f1469cb")
    ]
)
