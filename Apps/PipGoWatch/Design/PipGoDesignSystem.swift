import SwiftUI

/// One green, as on the Fallout 4 terminal: sRGB #00E700 lettering on #101710, with darker shades of the same
/// green for secondary labels and dark text on the bright selected row.
enum PipGoDesignSystem {
    private static func srgb(_ hex: Int) -> Color {
        Color(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255, opacity: 1)
    }
    /// Primary lettering and lines.
    static let phosphor = srgb(0x00E700)
    /// Highlights use the same primary green (no lighter tint).
    static let phosphorBright = srgb(0x00E700)
    /// Selected-row fill; text on it uses `screen`.
    static let selection = srgb(0x00E700)
    /// Secondary labels.
    static let phosphorDim = srgb(0x00A800)
    /// Tertiary labels, rules and inactive outlines.
    static let rule = srgb(0x006E00)
    static let warning = srgb(0xFFC238)
    static let screen = srgb(0x101710)
    static let panel = srgb(0x142014)
    static let panelRaised = srgb(0x1B2E1B)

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
                    .stroke(highlighted ? PipGoDesignSystem.phosphor : PipGoDesignSystem.phosphorDim, lineWidth: PipGoDesignSystem.hairline)
            )
            .clipShape(RoundedRectangle(cornerRadius: PipGoDesignSystem.cornerRadius))
    }
}

extension View {
    func pipGoPanel(highlighted: Bool = false) -> some View {
        modifier(PipGoPanelModifier(highlighted: highlighted))
    }
}
