import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255)
    }
}

enum Theme {
    static let bg = Color(hex: 0xF5F3EE)
    static let card = Color.white
    static let ink = Color(hex: 0x1B1F1E)
    static let muted = Color(hex: 0x5C6461)
    static let line = Color(hex: 0xE3DFD6)
    static let track = Color(hex: 0xE6E2D9)
    static let taken = Color(hex: 0x2F3A37)
    static let planned = Color(hex: 0x9DB0A9)
    static let heroMuted = Color(hex: 0xC9D2CE)
    static let good = Color(hex: 0x2F7A4F)
    static let warnBg = Color(hex: 0xFBEFD9)
    static let warnInk = Color(hex: 0x4A2A06)
    static let infoBg = Color(hex: 0xE3EEE9)
    static let infoInk = Color(hex: 0x173D2C)
    static let errorBg = Color(hex: 0xF8E1DE)
    static let errorInk = Color(hex: 0x6E1A12)

    static func color(_ p: ParentID) -> Color {
        p == .du ? Color(hex: 0x2B6CB0) : Color(hex: 0xB45309)
    }

    static func light(_ p: ParentID) -> Color {
        p == .du ? Color(hex: 0xA9C6E6) : Color(hex: 0xF0C9A0)
    }
}

/// Stapel: uttagna (mörk) + planerade (ljus) av totalt.
struct StackedBar: View {
    var taken: Int
    var planned: Int
    var total: Int
    var color: Color
    var light: Color
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let t = CGFloat(max(total, 1))
            let tw = min(w, w * CGFloat(max(0, taken)) / t)
            let pw = min(w - tw, w * CGFloat(max(0, planned)) / t)
            HStack(spacing: 0) {
                Rectangle().fill(color).frame(width: tw)
                Rectangle().fill(light).frame(width: pw)
                Spacer(minLength: 0)
            }
        }
        .frame(height: height)
        .background(Theme.track)
        .clipShape(Capsule())
        .accessibilityElement()
        .accessibilityLabel("\(taken) uttagna, \(planned) planerade av \(total)")
    }
}
