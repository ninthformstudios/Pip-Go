import SwiftUI

/// Display colour scheme: the Fallout 4 green, or the Fallout: New Vegas amber (Settings or STAT › STATUS).
enum PipGoTheme: String, CaseIterable, Identifiable {
    case green, amber
    static let key = "pipgo.theme"
    var id: String { rawValue }
    var title: String { self == .amber ? "Amber (New Vegas)" : "Green (Fallout 4)" }
    static var saved: PipGoTheme { PipGoTheme(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .green }
    /// Hue shift for the owner's coloured sprites (rocket rings, quest clipboard), drawn green: green → amber.
    var spriteHue: Angle { self == .amber ? .degrees(-68) : .zero }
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

/// The colour-scheme switch (STAT › STATUS and Settings › DISPLAY): green Fallout 4 or amber New Vegas.
/// The palette is applied before the stored value changes, so the rebuilt screen draws in the new colour.
struct PipGoThemeToggle: View {
    @AppStorage(PipGoTheme.key) private var themeRaw = PipGoTheme.green.rawValue
    var body: some View {
        Toggle("Amber display (New Vegas)", isOn: Binding(
            get: { themeRaw == PipGoTheme.amber.rawValue },
            set: { amber in
                let next: PipGoTheme = amber ? .amber : .green
                PipGoDesignSystem.apply(next)
                themeRaw = next.rawValue
            }))
        .tint(PipGoDesignSystem.phosphor)
        .accessibilityIdentifier("pipgo.theme.amber")
    }
}
