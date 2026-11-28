import AppKit
import ServiceManagement

private struct Preset {
    let resolution: Resolution
    let note: String?
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    /// 메뉴에 보여 줄 16:9 해상도 (실제 픽셀 수). scale 2인 항목은 HiDPI다.
    /// HiDPI 항목은 같은 UI 크기의 1배 해상도와 화면에서 보이는 크기가 같고, 더 선명하게 녹화된다.
    /// - 1920×1080 HiDPI: 녹화는 1920×1080 그대로, 화면에서는 Full HD의 2배 크기(UI 960×540).
    /// - 2560×1440 HiDPI: 녹화할 때 1920×1080으로 줄이면 UI 1280×720 크기의 Full HD 영상이 된다.
    /// - 4K 녹화에 UI 960×540은 포인트 하나를 4배로 그려야 하는데, macOS는 1배·2배 모드만 만든다(맥에서 확인함).
    private static let presets: [Preset] = [
        Preset(resolution: Resolution(width: 1024, height: 576), note: nil),
        Preset(resolution: Resolution(width: 1280, height: 720), note: "HD"),
        Preset(resolution: Resolution(width: 1440, height: 810), note: nil),
        Preset(resolution: Resolution(width: 1600, height: 900), note: nil),
        Preset(resolution: Resolution(width: 1920, height: 1080), note: "Full HD"),
        Preset(resolution: Resolution(width: 1920, height: 1080, scale: 2),
               note: "Full HD · HiDPI, UI는 960×540 크기"),
        Preset(resolution: Resolution(width: 2560, height: 1440, scale: 2),
               note: "QHD · HiDPI, UI는 1280×720 크기"),
        Preset(resolution: Resolution(width: 3840, height: 2160, scale: 2),
               note: "4K · HiDPI, UI는 1920×1080 크기"),
    ]

    private let display = DisplayManager()
    private var statusItem: NSStatusItem?
    private var isBusy = false

    // MARK: - 앱 생명주기

    func applicationDidFinishLaunching(_ notification: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            if let image = NSImage(systemSymbolName: "rectangle.ratio.16.to.9",
                                   accessibilityDescription: "해상도") {
                image.isTemplate = true
                button.image = image
            } else {
                button.title = "16:9"
            }
        }
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        item.menu = menu
        statusItem = item

        display.onUnexpectedStop = { [weak self] in
            self?.showMessage("가상 화면이 종료되어 기본 화면으로 돌아왔습니다.", info: nil)
        }

        if !DisplayManager.isSupported {
            showMessage("이 macOS에서는 해상도를 바꿀 수 없습니다",
                        info: DisplayError.unsupported.localizedDescription)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        display.restore()
    }

    // MARK: - 메뉴

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        menu.addItem(disabledItem(statusLine()))
        menu.addItem(.separator())

        menu.addItem(disabledItem("16:9 해상도"))
        for preset in presetsForMenu() {
            var title = preset.resolution.label
            if let note = preset.note { title += "  (\(note))" }
            let item = actionItem(title, #selector(selectResolution(_:)))
            item.representedObject = preset.resolution
            item.indentationLevel = 1
            item.state = display.current == preset.resolution ? .on : .off
            menu.addItem(item)
        }

        menu.addItem(.separator())
        let restore = actionItem("기본 화면으로 되돌리기", #selector(restoreDefault(_:)))
        restore.isEnabled = display.isActive && !isBusy
        menu.addItem(restore)

        menu.addItem(.separator())
        let login = actionItem("로그인 시 자동 실행", #selector(toggleLaunchAtLogin(_:)))
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        login.isEnabled = true
        menu.addItem(login)

        menu.addItem(.separator())
        let quit = NSMenuItem(title: "종료", action: #selector(NSApplication.terminate(_:)),
                              keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)

        menu.addItem(.separator())
        let channel = actionItem("코드깎는노인 유튜브채널", #selector(openYouTubeChannel(_:)))
        channel.isEnabled = true
        menu.addItem(channel)
    }

    private func statusLine() -> String {
        if isBusy { return "적용 중…" }
        guard let current = display.current else { return "현재: 기본 화면" }
        let base = "현재: \(current.label) · \(current.aspectName)"
        guard current.hiDPI else { return base }
        return base + " · \(current.scale)배 (UI \(current.pointWidth)×\(current.pointHeight) 크기)"
    }

    /// 고정 목록에 "지금 화면과 같은 폭"의 16:9 해상도를 더한다 (허용 범위 안일 때만).
    /// 가로 폭이 같으니 글자와 아이콘 크기가 지금과 똑같다.
    private func presetsForMenu() -> [Preset] {
        var list = Self.presets
        if let sameWidth = display.builtInPointWidth.map(Resolution.widescreen(width:)),
           sameWidth.isWithinLimits {
            if let index = list.firstIndex(where: { $0.resolution == sameWidth }) {
                list[index] = Preset(resolution: sameWidth, note: "지금과 같은 크기")
            } else {
                list.append(Preset(resolution: sameWidth, note: "지금과 같은 크기"))
            }
        }
        return list.sorted {
            ($0.resolution.width, $0.resolution.scale) < ($1.resolution.width, $1.resolution.scale)
        }
    }

    private func disabledItem(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }

    private func actionItem(_ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.isEnabled = !isBusy
        return item
    }

    // MARK: - 메뉴 동작

    @objc private func selectResolution(_ sender: NSMenuItem) {
        guard let resolution = sender.representedObject as? Resolution else { return }
        change(to: resolution)
    }

    @objc private func restoreDefault(_ sender: NSMenuItem) {
        display.restore()
    }

    @objc private func openYouTubeChannel(_ sender: NSMenuItem) {
        guard let url = URL(string: "https://www.youtube.com/@CodingArtisan") else { return }
        NSWorkspace.shared.open(url)
    }

    /// 로그인 항목(시스템 설정 > 일반 > 로그인 항목)에 이 앱을 넣거나 뺀다.
    /// 앱만 실행할 뿐, 해상도를 자동으로 바꾸지는 않는다.
    @objc private func toggleLaunchAtLogin(_ sender: NSMenuItem) {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled {
                try service.unregister()
            } else {
                try service.register()
            }
        } catch {
            showMessage("로그인 시 자동 실행을 바꾸지 못했습니다", info: error.localizedDescription)
            return
        }
        if service.status == .requiresApproval {
            showMessage("시스템 설정에서 허용이 필요합니다",
                        info: "시스템 설정 > 일반 > 로그인 항목에서 customresolution을 켜 주세요.")
            SMAppService.openSystemSettingsLoginItems()
        }
    }

    // MARK: - 해상도 변경

    private func change(to resolution: Resolution) {
        guard !isBusy, display.current != resolution else { return }

        isBusy = true
        // 메뉴의 해상도를 미리 다 등록해 두면 메뉴끼리 옮겨 다닐 때 모드만 바뀐다.
        // (가상 화면에는 픽셀 크기로 등록되고, 같은 크기의 1배·2배 모드가 함께 생긴다.)
        let menuResolutions = presetsForMenu().map(\.resolution)

        Task {
            defer { self.isBusy = false }
            do {
                try await self.display.apply(resolution, alsoRegister: menuResolutions)
            } catch {
                self.showMessage("해상도를 바꾸지 못했습니다", info: error.localizedDescription)
            }
        }
    }

    // MARK: - 공통

    private func showMessage(_ title: String, info: String?) {
        let alert = NSAlert()
        alert.messageText = title
        if let info { alert.informativeText = info }
        bringToFront()
        _ = alert.runModal()
    }

    private func bringToFront() {
        if #available(macOS 14.0, *) {
            NSApp.activate()
        } else {
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}
