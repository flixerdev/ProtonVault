import SwiftUI
enum FPSDisplay {
    static func color(_ fps: Double?) -> Color {
        guard let fps, fps.isFinite, fps >= 0 else { return .secondary }
        if fps < 30 { return Color(red:0.95,green:0.55,blue:0.57) }
        if fps < 60 { return Color(red:0.94,green:0.69,blue:0.42) }
        return Color(red:0.28,green:0.82,blue:0.47)
    }
}
