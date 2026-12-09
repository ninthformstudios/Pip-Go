import SwiftUI

/// The terminal's scan lines over the whole screen, except around Vault Boy (`hole`). Every 3 pt: a dark line that cuts
/// through bright text and, between those, a faint phosphor line. On the watch's black (OLED) background the dark lines
/// alone cannot show, which is why the old 16% black lines every 4 pt were hard to see on the wrist.
struct PipGoCRTOverlay: View {
    var hole: CGRect? = nil
    static let pitch: CGFloat = 3
    static let darkOpacity = 0.45
    static let glowOpacity = 0.10
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        Canvas { context, size in
            if let hole {
                var clip = Path(CGRect(origin: .zero, size: size))
                clip.addRect(hole.insetBy(dx: -2, dy: -2))
                context.clip(to: clip, style: FillStyle(eoFill: true))
            }
            let pixel = 1 / max(displayScale, 1)          // one device pixel, on the pixel grid
            var dark = Path(), glow = Path()
            for y in stride(from: CGFloat(0), to: size.height, by: Self.pitch) {
                dark.addRect(CGRect(x: 0, y: y, width: size.width, height: pixel))
                glow.addRect(CGRect(x: 0, y: y + Self.pitch / 2, width: size.width, height: pixel))
            }
            context.fill(dark, with: .color(.black.opacity(Self.darkOpacity)))
            context.fill(glow, with: .color(PipGoDesignSystem.phosphor.opacity(Self.glowOpacity)))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
