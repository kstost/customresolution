import AppKit

@main
@MainActor
enum CustomResolutionApp {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        // Dock 아이콘 없이 메뉴 막대에만 표시
        app.setActivationPolicy(.accessory)
        // NSApplication.delegate는 약한 참조라서 앱이 도는 동안 delegate를 붙잡아 둔다.
        withExtendedLifetime(delegate) {
            app.run()
        }
    }
}
