// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "CustomResolution",
    platforms: [.macOS(.v13)],
    targets: [
        // macOS 비공개 API(CGVirtualDisplay)를 감싼 Objective-C 모듈
        .target(
            name: "VirtualDisplayBridge",
            cSettings: [.unsafeFlags(["-fobjc-arc"])],
            linkerSettings: [
                .linkedFramework("Foundation"),
                .linkedFramework("CoreGraphics"),
            ]
        ),
        // 메뉴 막대 앱
        .executableTarget(
            name: "CustomResolution",
            dependencies: ["VirtualDisplayBridge"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("ServiceManagement"),
            ]
        ),
    ]
)
