import AppKit
import ServiceManagement

private struct Preset {
    let resolution: Resolution
    let note: String?
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    /// 메뉴에 보여 줄 16:9 해상도 (실제 픽셀 수). 3840×2160만 예외로 HiDPI다.
    private static let presets: [Preset] = [
        Preset(resolution: Resolution(width: 1024, height: 576), note: nil),
        Preset(resolution: Resolution(width: 1280, height: 720), note: "HD"),
        Preset(resolution: Resolution(width: 1440, height: 810), note: nil),
        Preset(resolution: Resolution(width: 1600, height: 900), note: nil),
        Preset(resolution: Resolution(width: 1920, height: 1080), note: "Full HD"),
        Preset(resolution: Resolution(width: 3840, height: 2160, hiDPI: true),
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
        let presets = presetsForMenu()
        for preset in presets {
            var title = preset.resolution.label
            if let note = preset.note { title += "  (\(note))" }
            let item = actionItem(title, #selector(selectResolution(_:)))
            item.representedObject = preset.resolution
            item.indentationLevel = 1
            item.state = display.current == preset.resolution ? .on : .off
            menu.addItem(item)
        }

        let custom = actionItem("직접 입력…", #selector(promptCustomResolution(_:)))
        custom.indentationLevel = 1
        if let current = display.current, !presets.contains(where: { $0.resolution == current }) {
            custom.title = "직접 입력…  (지금 \(current.label))"
            custom.state = .on
        }
        menu.addItem(custom)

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
    }

    private func statusLine() -> String {
        if isBusy { return "적용 중…" }
        guard let current = display.current else { return "현재: 기본 화면" }
        let base = "현재: \(current.label) · \(current.aspectName)"
        guard current.hiDPI else { return base }
        return base + " · HiDPI (UI \(current.pointWidth)×\(current.pointHeight) 크기)"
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
        return list.sorted { $0.resolution.width < $1.resolution.width }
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

    @objc private func promptCustomResolution(_ sender: NSMenuItem) {
        guard let resolution = askForCustomResolution() else { return }
        change(to: resolution)
    }

    @objc private func restoreDefault(_ sender: NSMenuItem) {
        display.restore()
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

    private func askForCustomResolution() -> Resolution? {
        let widthLimits = Resolution.widthLimits
        let heightLimits = Resolution.heightLimits

        let alert = NSAlert()
        alert.messageText = "해상도 직접 입력"
        alert.informativeText = """
            가로와 세로를 입력하세요. 세로를 비우면 16:9에 맞춰 계산합니다.
            가로 \(widthLimits.lowerBound)~\(widthLimits.upperBound), \
            세로 \(heightLimits.lowerBound)~\(heightLimits.upperBound)
            """

        let widthField = NSTextField(frame: NSRect(x: 0, y: 0, width: 90, height: 24))
        widthField.placeholderString = "1920"
        let times = NSTextField(labelWithString: "×")
        times.frame = NSRect(x: 98, y: 3, width: 16, height: 18)
        let heightField = NSTextField(frame: NSRect(x: 120, y: 0, width: 90, height: 24))
        heightField.placeholderString = "자동"
        if let current = display.current, !current.hiDPI {
            widthField.stringValue = String(current.width)
        }

        let container = NSView(frame: NSRect(x: 0, y: 0, width: 210, height: 24))
        container.addSubview(widthField)
        container.addSubview(times)
        container.addSubview(heightField)
        alert.accessoryView = container
        alert.addButton(withTitle: "적용")
        alert.addButton(withTitle: "취소")
        alert.window.initialFirstResponder = widthField

        bringToFront()
        guard alert.runModal() == .alertFirstButtonReturn else { return nil }

        let widthText = widthField.stringValue.trimmingCharacters(in: .whitespaces)
        let heightText = heightField.stringValue.trimmingCharacters(in: .whitespaces)
        guard let width = Int(widthText) else {
            showMessage("가로 값을 숫자로 입력하세요", info: nil)
            return nil
        }

        let resolution: Resolution
        if heightText.isEmpty {
            resolution = .widescreen(width: width)
        } else if let height = Int(heightText) {
            resolution = Resolution(width: width, height: height)
        } else {
            showMessage("세로 값을 숫자로 입력하세요", info: nil)
            return nil
        }

        guard resolution.isWithinLimits else {
            showMessage("지원 범위를 벗어났습니다",
                        info: "가로 \(widthLimits.lowerBound)~\(widthLimits.upperBound), "
                            + "세로 \(heightLimits.lowerBound)~\(heightLimits.upperBound) 사이로 입력하세요.")
            return nil
        }
        return resolution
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
