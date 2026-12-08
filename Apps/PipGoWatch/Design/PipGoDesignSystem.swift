import SwiftUI

/// Display colour scheme (STAT › STATUS, and Settings › DISPLAY): the Fallout 4 green, the Fallout: New Vegas
/// amber, or the Fallout 4 blue Pip-Boy.
enum PipGoTheme: String, CaseIterable, Identifiable {
    case green, amber, blue
    static let key = "pipgo.theme"
    var id: String { rawValue }
    var title: String {
        switch self {
        case .green: "Green"
        case .amber: "Amber (New Vegas)"
        case .blue: "Blue"
        }
    }
    static var saved: PipGoTheme { PipGoTheme(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .green }
    /// Hue shift for the owner's coloured sprites (rocket rings, quest clipboard), which are drawn green.
    var spriteHue: Angle {
        switch self {
        case .green: .zero
        case .amber: .degrees(-68)
        case .blue: .degrees(82)
        }
    }
}

/// One colour, as on the Pip-Boy terminal: green sRGB #00E700 lettering on #101710 (Fallout 4) or amber
/// #FFB642 on #17110A (New Vegas), with darker shades of the same colour for secondary labels and dark text on
/// the bright selected row. Character art is white-and-black and takes `phosphor` at draw time (colorMultiply).
enum PipGoDesignSystem {
    struct Palette {
        let phosphor, phosphorDim, rule, warning, screen, panel, panelRaised, glass: Color
        init(_ theme: PipGoTheme) {
            switch theme {
            case .green:
                phosphor = PipGoDesignSystem.srgb(0x00E700); phosphorDim = PipGoDesignSystem.srgb(0x00A800); rule = PipGoDesignSystem.srgb(0x006E00); warning = PipGoDesignSystem.srgb(0xFFC238)
                screen = PipGoDesignSystem.srgb(0x101710); panel = PipGoDesignSystem.srgb(0x142014); panelRaised = PipGoDesignSystem.srgb(0x1B2E1B); glass = PipGoDesignSystem.srgb(0x050805)
            case .amber:
                phosphor = PipGoDesignSystem.srgb(0xFFB642); phosphorDim = PipGoDesignSystem.srgb(0xB57F2E); rule = PipGoDesignSystem.srgb(0x6E4C1A); warning = PipGoDesignSystem.srgb(0xFF6A3D)
                screen = PipGoDesignSystem.srgb(0x17110A); panel = PipGoDesignSystem.srgb(0x20170B); panelRaised = PipGoDesignSystem.srgb(0x2E2110); glass = PipGoDesignSystem.srgb(0x080603)
            case .blue:
                phosphor = PipGoDesignSystem.srgb(0x4FBDF5); phosphorDim = PipGoDesignSystem.srgb(0x3383B0); rule = PipGoDesignSystem.srgb(0x1C4D6C); warning = PipGoDesignSystem.srgb(0xFF6A3D)
                screen = PipGoDesignSystem.srgb(0x08121A); panel = PipGoDesignSystem.srgb(0x0C1A24); panelRaised = PipGoDesignSystem.srgb(0x132838); glass = PipGoDesignSystem.srgb(0x03080C)
            }
        }
    }
    fileprivate static func srgb(_ hex: Int) -> Color {
        Color(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255, opacity: 1)
    }
    /// Set at launch and whenever the theme changes; the root view is rebuilt with it (`.id(theme)`).
    static var palette = Palette(PipGoTheme.saved)
    static var theme = PipGoTheme.saved

    /// Primary lettering and lines.
    static var phosphor: Color { palette.phosphor }
    /// Highlights use the same primary colour (no lighter tint).
    static var phosphorBright: Color { palette.phosphor }
    /// Selected-row fill; text on it uses `screen`.
    static var selection: Color { palette.phosphor }
    /// Secondary labels.
    static var phosphorDim: Color { palette.phosphorDim }
    /// Tertiary labels, rules and inactive outlines.
    static var rule: Color { palette.rule }
    static var warning: Color { palette.warning }
    static var screen: Color { palette.screen }
    static var panel: Color { palette.panel }
    static var panelRaised: Color { palette.panelRaised }
    /// Near-black power-screen glass, faintly the theme's colour.
    static var glass: Color { palette.glass }

    static func apply(_ next: PipGoTheme) { theme = next; palette = Palette(next) }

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

/// The colour scheme (STAT › STATUS and Settings › DISPLAY): one row per colour, the current one highlighted.
/// The palette is applied before the stored value changes, so the rebuilt screen draws in the new colour.
struct PipGoThemeToggle: View {
    @AppStorage(PipGoTheme.key) private var themeRaw = PipGoTheme.green.rawValue
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("DISPLAY COLOUR").font(.system(size: 10, weight: .bold).width(.condensed))
                .foregroundStyle(PipGoDesignSystem.phosphorDim)
            ForEach(PipGoTheme.allCases) { theme in
                PipGoSelectionRow(title: theme.title, value: themeRaw == theme.rawValue ? "●" : "",
                                  selected: themeRaw == theme.rawValue) {
                    PipGoDesignSystem.apply(theme)
                    themeRaw = theme.rawValue
                }
                .accessibilityIdentifier("pipgo.theme." + theme.rawValue)
                .accessibilityAddTraits(themeRaw == theme.rawValue ? .isSelected : [])
            }
        }
    }
}
