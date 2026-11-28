import Foundation

/// 화면 해상도. width/height는 실제 픽셀 수(스크린숏 크기)다.
/// scale은 포인트 하나를 가로세로 몇 픽셀로 그리는지다. 화면에 보이는 크기(UI 크기)는 픽셀 수 ÷ scale.
/// 예: 1920×1080 scale 2 → 녹화는 1920×1080, UI는 960×540 크기로 보인다.
struct Resolution: Hashable, Sendable {
    let width: Int
    let height: Int
    let scale: Int

    init(width: Int, height: Int, scale: Int = 1) {
        self.width = width
        self.height = height
        self.scale = scale
    }

    /// 1배보다 촘촘하게 그리는지 (macOS가 공식 지원하는 건 2배까지)
    var hiDPI: Bool { scale > 1 }

    // "지금과 같은 크기" 항목을 메뉴에 넣을지 정할 때 쓰는 UI 크기 범위.
    static let widthLimits = 1024...1920
    static let heightLimits = 576...1200

    /// 화면에 보이는 크기(포인트). UI 크기를 결정한다.
    var pointWidth: Int { width / scale }
    var pointHeight: Int { height / scale }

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
