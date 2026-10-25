import SwiftUI

struct CardModifier: ViewModifier {
    var radius: CGFloat = 20
    func body(content: Content) -> some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

extension View {
    func card(radius: CGFloat = 20) -> some View { modifier(CardModifier(radius: radius)) }
}

struct ParentDot: View {
    let id: ParentID
    var size: CGFloat = 10
    var body: some View {
        Circle().fill(Theme.color(id)).frame(width: size, height: size)
    }
}

struct WarningCard: View {
    let warning: RuleWarning

    private var bg: Color {
        switch warning.severity {
        case .info: Theme.infoBg
        case .warning: Theme.warnBg
        case .error: Theme.errorBg
        }
    }
    private var ink: Color {
        switch warning.severity {
        case .info: Theme.infoInk
        case .warning: Theme.warnInk
        case .error: Theme.errorInk
        }
    }
    private var icon: String {
        switch warning.severity {
        case .info: "info.circle"
        case .warning: "clock"
        case .error: "exclamationmark.triangle"
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).font(.title3)
            VStack(alignment: .leading, spacing: 4) {
                Text(warning.title).font(.subheadline.bold())
                Text(warning.detail).font(.footnote).opacity(0.9)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(ink)
        .padding(16)
        .background(bg, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

struct StatusPill: View {
    let text: String
    let bg: Color
    let fg: Color
    var body: some View {
        Text(text)
            .font(.caption2.bold())
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(bg, in: Capsule())
            .foregroundStyle(fg)
    }
}
