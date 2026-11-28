// swift-tools-version: 6.1
// Builds the shared app code for Android with Skip (https://skip.dev).
// The iOS app is still built from Frej.xcodeproj; this package compiles the
// same source files from Frej/ so both platforms share one codebase.
import PackageDescription

let package = Package(
    name: "Frej",
    defaultLocalization: "en",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "Frej", type: .dynamic, targets: ["Frej"]),
    ],
    dependencies: [
        .package(path: "../skip"), // TEMPORARY: local Skip with fixes not yet released
        .package(path: "../skip-fuse-ui"), // TEMPORARY: local Skip with fixes not yet released
    ],
    targets: [
        .target(
            name: "Frej",
            dependencies: [.product(name: "SkipFuseUI", package: "skip-fuse-ui")],
            path: "Frej",
            exclude: [
                "FrejApp.swift",
                "Icon.swift",
                "LocationProvider-LICENSE",
                "Info.plist",
                "Frej.entitlements",
                "Assets.xcassets",
                "Preview Content",
                "icons.pxd",
                "icon.png",
                "icon2x.png",
                "icon_1024.png",
                "clear_night.svg",
                "cloud.svg",
                "fog.svg",
                "lightning.svg",
                "rain.svg",
                "snow.svg",
                "sun.svg",
                "wind.svg",
            ],
            sources: [
                "AndroidCanvas.swift",
                "AndroidSupport.swift",
                "ColorHex.swift",
                "ContentView.swift",
                "DateFromComponents.swift",
                "FrejView.swift",
                "Icons.swift",
                "LocationProvider.swift",
                "Moon.swift",
                "NaiveDate.swift",
                "SavedLocation.swift",
                "SettingsView.swift",
                "SharedStore.swift",
                "SkipRoot.swift",
                "Stars.swift",
                "Weather.swift",
            ],
            swiftSettings: [.swiftLanguageMode(.v5)],
            plugins: [.plugin(name: "skipstone", package: "skip")]
        ),
    ]
)
