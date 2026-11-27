import Foundation

/// 화면 해상도. width/height는 실제 픽셀 수(스크린숏 크기)다.
/// hiDPI면 화면에 보이는 크기(UI 크기)는 가로세로 절반이다.
/// 예: 3840×2160 HiDPI → 4K로 선명하게 그리지만 UI는 1920×1080 크기로 보인다.
struct Resolution: Hashable, Sendable {
    let width: Int
    let height: Int
    let hiDPI: Bool

    init(width: Int, height: Int, hiDPI: Bool = false) {
        self.width = width
        self.height = height
        self.hiDPI = hiDPI
    }

    // UI 크기 기준 1024×576 ~ 1920×1080. 세로는 다른 비율(예: 1920×1200)도 들어가도록 조금 넉넉히.
    static let widthLimits = 1024...1920
    static let heightLimits = 576...1200

    /// 화면에 보이는 크기(포인트). UI 크기를 결정한다.
    var pointWidth: Int { hiDPI ? width / 2 : width }
    var pointHeight: Int { hiDPI ? height / 2 : height }

    var label: String { "\(width)×\(height)" }

    var isWithinLimits: Bool {
        Self.widthLimits.contains(pointWidth) && Self.heightLimits.contains(pointHeight)
    }

    /// "16:9" 같은 비율 이름. 흔한 비율이 아니면 "1.85:1" 형태로 보여 준다.
    var aspectName: String {
        let ratio = Double(width) / Double(height)
        let known: [(name: String, value: Double)] = [
            ("16:9", 16.0 / 9),
            ("16:10", 16.0 / 10),
            ("4:3", 4.0 / 3),
            ("3:2", 3.0 / 2),
            ("21:9", 64.0 / 27),
        ]
        if let match = known.first(where: { abs($0.value - ratio) < 0.01 }) {
            return match.name
        }
        return String(format: "%.2f:1", ratio)
    }

    /// 가로 폭에 맞춘 16:9 해상도. 세로는 짝수로 맞춘다.
    static func widescreen(width: Int) -> Resolution {
        let height = Int((Double(width) * 9 / 16 / 2).rounded()) * 2
        return Resolution(width: width, height: height)
    }
}
