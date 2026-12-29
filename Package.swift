// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "RemoteBuddy",
    platforms: [.macOS(.v14)],
    products: [
        .executable(
            name: "RemoteBuddy",
            targets: ["RemoteBuddy"]
        ),
    ],
    dependencies: [.package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.10.1")],
    targets: [
        .executableTarget(
            name: "RemoteBuddy",
            dependencies: [
                "ClipboardSnapshotSupport",
                "RemoteHIDHelperSupport",
                .product(name: "Sparkle", package: "Sparkle"),
            ],
            path: "Sources/RemoteBuddy",
            swiftSettings: [.enableUpcomingFeature("StrictConcurrency")]
        ),
        .target(name: "ClipboardSnapshotSupport"),
        .executableTarget(name: "ClipboardSnapshotService", dependencies: ["ClipboardSnapshotSupport"], exclude: ["Info.plist"]),
        .target(name: "RemoteHIDHelperSupport"),
        .executableTarget(
            name: "RemoteBuddyHIDHelper",
            dependencies: ["RemoteHIDHelperSupport"],
            exclude: ["Info.plist", "com.zfdang.remote-buddy.hid-helper.plist"]
        ),
        .testTarget(
            name: "RemoteBuddyTests",
            dependencies: ["RemoteBuddy", "RemoteHIDHelperSupport"],
            path: "Tests/RemoteBuddyTests"
        ),
    ],
    swiftLanguageModes: [.v5]
)
