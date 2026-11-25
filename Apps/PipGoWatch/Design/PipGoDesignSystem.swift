import SwiftUI

enum PipGoDesignSystem {
    private static func rgb(_ hex: Int) -> Color {
        Color(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
    static let phosphor = rgb(0x18EE35)
    static let selection = rgb(0x70FA7C)
    static let phosphorBright = rgb(0xA3FFAC)
    static let phosphorDim = rgb(0x79BA80)
    static let rule = rgb(0x137C29)
    static let warning = Color(red: 1.00, green: 0.76, blue: 0.22)
    static let screen = rgb(0x061008)
    static let panel = rgb(0x08120A)
    static let panelRaised = rgb(0x123719)

    static let hairline: CGFloat = 0.75
    static let cornerRadius: CGFloat = 0
    static let compactSpacing: CGFloat = 3

    static func terminalFont(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight).width(.condensed)
    }
}

struct PipGoPanelModifier: ViewModifier {
    let highlighted: Bool

    func body(content: Content) -> some View {
        content
            .padding(5)
            .background(highlighted ? PipGoDesignSystem.panelRaised : PipGoDesignSystem.panel)
            .overlay(
                RoundedRectangle(cornerRadius: PipGoDesignSystem.cornerRadius)
                    .stroke(
                        highlighted ? PipGoDesignSystem.phosphor : PipGoDesignSystem.phosphorDim,
                        lineWidth: PipGoDesignSystem.hairline
                    )
            )
            .clipShape(RoundedRectangle(cornerRadius: PipGoDesignSystem.cornerRadius))
    }
}

extension View {
    func pipGoPanel(highlighted: Bool = false) -> some View {
        modifier(PipGoPanelModifier(highlighted: highlighted))
    }
}
