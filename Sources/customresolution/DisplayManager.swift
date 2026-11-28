import AppKit
import CoreGraphics
import VirtualDisplayBridge

enum DisplayError: LocalizedError {
    case unsupported
    case noBuiltInDisplay
    case createFailed
    case settingsRejected
    case modeNotFound(Resolution, diagnostics: String)
    case configuration(CGError)

    var errorDescription: String? {
        switch self {
        case .unsupported:
            return "이 macOS에서는 가상 디스플레이 기능(CGVirtualDisplay)을 찾을 수 없습니다."
        case .noBuiltInDisplay:
            return "내장 디스플레이를 찾지 못했습니다. 맥북 덮개가 열려 있는지 확인하세요."
        case .createFailed:
            return "가상 디스플레이를 만들지 못했습니다."
        case .settingsRejected:
            return "macOS가 이 해상도 설정을 받아들이지 않았습니다."
        case .modeNotFound(let resolution, let diagnostics):
            return "\(resolution.label) 모드가 준비되지 않았습니다.\n\n[진단 정보]\n\(diagnostics)"
        case .configuration(let error):
            return "디스플레이 설정을 바꾸지 못했습니다. (CGError \(error.rawValue))"
        }
    }
}

/// 원하는 해상도의 가상 디스플레이를 만들고, 내장 화면이 그것을 미러링하게 한다.
/// 16:10 내장 화면에 16:9 가상 화면이 위아래 검은 띠와 함께 표시된다.
///
/// - 가상 화면을 만들 때 메뉴의 해상도를 모두 등록해 두고, 해상도를 바꿀 때는
///   외장 모니터 해상도를 바꾸듯 모드만 바꾼다. 화면 구성이 바뀌지 않아 중간 화면이 안 보인다.
/// - 가상 화면은 처음 바꿀 때 한 번만 만든다. 등록 안 된 해상도가 오면 그때만 새로 만든다.
/// - 피했던 동작:
///   · 켜져 있는 가상 화면의 모드 목록을 다시 쓰기 → 시스템이 멈추고 재부팅된 일이 있었다.
///   · HiDPI를 끄고 가상 화면 만들기 → 재부팅, 모드 등록 실패가 있었다.
///     그래서 가상 화면은 늘 HiDPI 설정으로 만든다. 등록한 픽셀 크기마다
///     1배 모드(예: 1920×1080)와 절반 크기 HiDPI 모드(3840×2160 → 1920×1080 크기)가 함께 생긴다.
///     보통은 1배 모드를 쓰고, 메뉴에서 scale 2로 지정한 해상도만 HiDPI 모드를 쓴다.
///   · 4배 모드(3840×2160 픽셀을 UI 960×540으로) → macOS가 만들지 않았다.
///     등록한 크기 말고도 모드가 여럿 더 생기지만, 전부 1배 아니면 2배였다.
///   · 가상 화면 두 개를 두고 미러링 대상을 옮기기 → 이전 화면을 없앨 때 미러링이 풀렸다.
@MainActor
final class DisplayManager {
    static var isSupported: Bool { CRVirtualDisplay.isSupported }

    /// 지금 적용 중인 해상도. 기본 화면이면 nil.
    private(set) var current: Resolution?

    /// 시스템이 가상 화면을 예기치 않게 종료했을 때 호출된다.
    var onUnexpectedStop: (() -> Void)?

    var isActive: Bool { virtualDisplay != nil }

    private var virtualDisplay: CRVirtualDisplay?
    /// 지금 가상 화면에 등록된 해상도
    private var registered: [Resolution] = []
    /// 되돌릴 때 쓸, 바꾸기 전 내장 화면 모드
    private var savedBuiltInMode: CGDisplayMode?

    private let noDisplay: CGDirectDisplayID = 0
    private let refreshRate = 60.0

    var builtInDisplayID: CGDirectDisplayID? {
        onlineDisplayIDs().first { CGDisplayIsBuiltin($0) != 0 }
    }

    private func onlineDisplayIDs() -> [CGDirectDisplayID] {
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetOnlineDisplayList(count, &ids, &count) == .success else { return [] }
        return Array(ids.prefix(Int(count)))
    }

    /// 바꾸기 전 내장 화면의 가로 폭(포인트)
    var builtInPointWidth: Int? {
        if isActive, let saved = savedBuiltInMode { return saved.width }
        guard let id = builtInDisplayID else { return nil }
        return CGDisplayCopyDisplayMode(id)?.width
    }

    /// - Parameters:
    ///   - resolution: 바꿀 해상도
    ///   - presets: 가상 화면을 새로 만들 때 함께 등록해 둘 해상도 (메뉴 목록)
    func apply(_ resolution: Resolution, alsoRegister presets: [Resolution]) async throws {
        guard Self.isSupported else { throw DisplayError.unsupported }
        guard let builtIn = builtInDisplayID else { throw DisplayError.noBuiltInDisplay }

        if !isActive {
            savedBuiltInMode = CGDisplayCopyDisplayMode(builtIn)
        }

        // 1) 이미 등록된 픽셀 크기면 모드만 바꾼다.
        //    픽셀 크기 하나를 등록하면 1배 모드와 HiDPI(UI가 절반 크기) 모드가 함께 생기므로,
        //    같은 해상도의 1배와 HiDPI를 오갈 때도 가상 화면을 새로 만들 필요가 없다.
        if let virtual = virtualDisplay,
           registered.contains(where: { $0.width == resolution.width && $0.height == resolution.height }) {
            let mode = try await waitForMode(on: virtual.displayID, resolution: resolution,
                                             switchingOnly: true)
            try configure { config in
                CGConfigureDisplayWithDisplayMode(config, virtual.displayID, mode, nil)
            }
            current = resolution
            try await ensureMirrored(builtIn: builtIn, to: virtual)
            return
        }

        // 2) 처음이거나 등록 안 된 해상도면 가상 화면을 새로 만든다.
        if let old = virtualDisplay {
            let oldID = old.displayID
            restore()
            try await waitUntilGone(oldID)
        }

        // 메뉴 항목은 UI 크기 허용 범위로 거르지 않고 다 등록한다.
        // (UI 960×540처럼 범위 밖인 HiDPI 항목도 픽셀 크기는 등록해 둬야 모드만 바꿔서 전환할 수 있다.)
        var modes = presets
        if !modes.contains(resolution) { modes.append(resolution) }

        do {
            let virtual = try makeVirtualDisplay(modes: modes, builtIn: builtIn)
            virtualDisplay = virtual
            registered = modes

            let mode = try await waitForMode(on: virtual.displayID, resolution: resolution,
                                             switchingOnly: false)
            try configure { config in
                let result = CGConfigureDisplayWithDisplayMode(config, virtual.displayID, mode, nil)
                guard result == .success else { return result }
                // 내장 화면이 가상 화면을 미러링하도록 설정
                return CGConfigureDisplayMirrorOfDisplay(config, builtIn, virtual.displayID)
            }
            current = resolution
            try await ensureMirrored(builtIn: builtIn, to: virtual)
        } catch {
            // 중간에 실패하면 화면이 어중간하게 남지 않도록 기본 화면으로 되돌린다.
            restore()
            throw error
        }
    }

    /// 미러링을 풀고 가상 화면을 없애서 원래 내장 화면으로 돌아간다.
    func restore() {
        guard let virtual = virtualDisplay else { return }
        virtual.onTerminate = nil

        if let builtIn = builtInDisplayID {
            try? configure { config in
                if CGDisplayMirrorsDisplay(builtIn) != noDisplay {
                    let result = CGConfigureDisplayMirrorOfDisplay(config, builtIn, noDisplay)
                    guard result == .success else { return result }
                }
                guard let saved = savedBuiltInMode else { return .success }
                return CGConfigureDisplayWithDisplayMode(config, builtIn, saved, nil)
            }
        }

        virtualDisplay = nil
        registered = []
        current = nil
    }

    // MARK: - 내부 처리

    /// 가상 화면을 만들고 해상도 모드를 등록한다. 아직 미러링은 하지 않는다.
    private func makeVirtualDisplay(modes: [Resolution], builtIn: CGDirectDisplayID) throws -> CRVirtualDisplay {
        // 물리 크기는 내장 화면 가로 길이에 16:9로 맞춘다 (macOS가 화면 밀도를 계산할 때 쓴다).
        var physicalWidth = CGDisplayScreenSize(builtIn).width
        if physicalWidth <= 0 { physicalWidth = 300 }
        let physical = CGSize(width: physicalWidth, height: physicalWidth * 9 / 16)

        // 맨 처음 맥에서 동작을 확인한 최대 크기(5120×2880)를 기본값으로 쓴다.
        let maxWidth = modes.map(\.width).max() ?? 0
        let maxHeight = modes.map(\.height).max() ?? 0
        guard let virtual = CRVirtualDisplay(name: "customresolution",
                                             serialNumber: 1,
                                             maxPixelsWide: max(maxWidth, 5120),
                                             maxPixelsHigh: max(maxHeight, 2880),
                                             sizeInMillimeters: physical) else {
            throw DisplayError.createFailed
        }

        // 실제 픽셀 크기를 큰 것부터, 겹치지 않게 등록한다.
        var seen = Set<String>()
        let pixelModes = modes
            .sorted { $0.width > $1.width }
            .filter { seen.insert("\($0.width)x\($0.height)").inserted }
            .map { CGSize(width: $0.width, height: $0.height) }
        guard virtual.applyModes(pixelModes, count: pixelModes.count,
                                 refreshRate: refreshRate, hiDPI: true) else {
            throw DisplayError.settingsRejected
        }

        let displayID = virtual.displayID
        virtual.onTerminate = { [weak self] in
            self?.virtualDisplayDidTerminate(displayID)
        }
        return virtual
    }

    private func virtualDisplayDidTerminate(_ displayID: CGDirectDisplayID) {
        // 지금 쓰고 있는 가상 화면이 아니면 무시한다.
        guard let virtual = virtualDisplay, virtual.displayID == displayID else { return }
        virtual.onTerminate = nil
        virtualDisplay = nil
        registered = []
        current = nil
        onUnexpectedStop?()
    }

    /// macOS가 화면 구성을 다시 잡으면서 미러링을 풀어 버리는 경우가 있어서,
    /// 잠깐 기다린 뒤 미러링이 유지되는지 확인하고 풀렸으면 다시 건다.
    private func ensureMirrored(builtIn: CGDirectDisplayID, to virtual: CRVirtualDisplay) async throws {
        try await Task.sleep(nanoseconds: 500_000_000)
        guard virtualDisplay === virtual,
              CGDisplayMirrorsDisplay(builtIn) != virtual.displayID else { return }
        NSLog("customresolution: 미러링이 풀려 있어 다시 설정합니다")
        try configure { config in
            CGConfigureDisplayMirrorOfDisplay(config, builtIn, virtual.displayID)
        }
    }

    /// 모드가 시스템에 등록될 때까지 최대 3초 기다린다.
    private func waitForMode(on displayID: CGDirectDisplayID, resolution: Resolution,
                             switchingOnly: Bool) async throws -> CGDisplayMode {
        for _ in 0..<30 {
            if let mode = findMode(on: displayID, resolution: resolution) {
                return mode
            }
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        let diagnostics = diagnose(displayID, resolution: resolution, switchingOnly: switchingOnly)
        NSLog("customresolution 모드 없음:\n%@", diagnostics as NSString)
        throw DisplayError.modeNotFound(resolution, diagnostics: diagnostics)
    }

    private func allModes(of displayID: CGDirectDisplayID) -> [CGDisplayMode] {
        let options = [kCGDisplayShowDuplicateLowResolutionModes as String: true] as CFDictionary
        return (CGDisplayCopyAllDisplayModes(displayID, options) as? [CGDisplayMode]) ?? []
    }

    /// 모드를 못 찾았을 때 원인을 알 수 있도록 가상 화면 상태를 글로 정리한다.
    private func diagnose(_ displayID: CGDirectDisplayID, resolution: Resolution,
                          switchingOnly: Bool) -> String {
        let modes = allModes(of: displayID)
        let modeList = modes.isEmpty
            ? "없음"
            : modes.map { "\($0.width)×\($0.height) [\($0.pixelWidth)×\($0.pixelHeight)px]" }
                .joined(separator: ", ")
        let registeredList = registered.map(\.label).joined(separator: ", ")
        let mirrorOf = CGDisplayMirrorsDisplay(displayID)
        let mirrorText = mirrorOf == noDisplay ? "안 함" : "함(대상 \(mirrorOf))"
        let online = CGDisplayIsOnline(displayID) != 0 ? "예" : "아니오"
        let currentMode = CGDisplayCopyDisplayMode(displayID).map {
            "\($0.width)×\($0.height) [\($0.pixelWidth)×\($0.pixelHeight)px]"
        } ?? "없음"
        return """
            요청: \(resolution.label) (\(resolution.scale)배, UI \(resolution.pointWidth)×\(resolution.pointHeight))
            방식: \(switchingOnly ? "기존 가상 화면에서 모드 전환" : "가상 화면 새로 만들기")
            가상 화면: 온라인 \(online), 미러링 \(mirrorText)
            가상 화면 현재 모드: \(currentMode)
            등록 요청한 해상도: \(registeredList)
            실제 등록된 모드: \(modeList)
            """
    }

    private func findMode(on displayID: CGDirectDisplayID, resolution: Resolution) -> CGDisplayMode? {
        let modes = allModes(of: displayID)
        // 보이는 크기와 실제 픽셀 수가 둘 다 맞는 모드만 고른다.
        // (1배 해상도면 같은 크기의 HiDPI 모드를, HiDPI 해상도면 같은 크기의 1배 모드를 제외)
        return modes.first {
            $0.width == resolution.pointWidth && $0.height == resolution.pointHeight
                && $0.pixelWidth == resolution.width && $0.pixelHeight == resolution.height
        }
    }

    /// 없앤 가상 화면이 시스템 목록에서 사라질 때까지 최대 3초 기다린다.
    private func waitUntilGone(_ displayID: CGDirectDisplayID) async throws {
        for _ in 0..<30 {
            if !onlineDisplayIDs().contains(displayID) { return }
            try await Task.sleep(nanoseconds: 100_000_000)
        }
    }

    /// 디스플레이 설정을 한 번에 바꾼다.
    /// .forAppOnly라서 앱이 종료되거나 비정상 종료돼도 macOS가 원래 설정으로 되돌린다.
    private func configure(_ changes: (CGDisplayConfigRef) -> CGError) throws {
        var configRef: CGDisplayConfigRef?
        let begin = CGBeginDisplayConfiguration(&configRef)
        guard begin == .success, let config = configRef else {
            throw DisplayError.configuration(begin)
        }
        let result = changes(config)
        guard result == .success else {
            CGCancelDisplayConfiguration(config)
            throw DisplayError.configuration(result)
        }
        let complete = CGCompleteDisplayConfiguration(config, .forAppOnly)
        guard complete == .success else {
            throw DisplayError.configuration(complete)
        }
    }
}
