import SwiftUI

/// The terminal's scan lines over the whole screen, except on Vault Boy. Every 3 pt: a dark line that cuts through
/// bright text and, between those, a faint phosphor line. On the watch's black (OLED) background the dark lines
/// alone cannot show, which is why the old 16% black lines every 4 pt were hard to see on the wrist.
///
/// Vault Boy stays clean: the screen layer leaves out his frame (`hole`) and `PipGoCRTBehind` draws the same lines
/// behind him, so they run up to his outline instead of stopping at a black box around him (owner photo, 0.9.5).
/// `originY` is the layer's top edge in global coordinates: every layer puts its lines on one 3 pt screen grid.
struct PipGoCRTOverlay: View {
    var hole: CGRect? = nil
    var originY: CGFloat = 0
    static let pitch: CGFloat = 3
    static let darkOpacity = 0.45
    static let glowOpacity = 0.10
    @Environment(\.displayScale) private var displayScale

    /// Local y of the first dark line at or below the top edge, so that `originY + y` is a multiple of `pitch`.
    static func firstLine(originY: CGFloat) -> CGFloat {
        let r = originY - (originY / pitch).rounded(.down) * pitch     // originY mod pitch, in 0 ..< pitch
        return r < 0.001 || pitch - r < 0.001 ? 0 : pitch - r
    }

    var body: some View {
        Canvas { context, size in
            if let hole {
                var clip = Path(CGRect(origin: .zero, size: size))
                clip.addRect(hole)
                context.clip(to: clip, style: FillStyle(eoFill: true))
            }
            let pixel = 1 / max(displayScale, 1)          // one device pixel, on the pixel grid
            var dark = Path(), glow = Path()
            for y in stride(from: Self.firstLine(originY: originY) - Self.pitch, to: size.height, by: Self.pitch) {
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

/// The scan lines behind Vault Boy, on the screen's grid: they show through the clear parts of his frame and never
/// cross the figure itself. Off when the owner turns scan lines off in Settings.
struct PipGoCRTBehind: View {
    @AppStorage("pipgo.display.crt") private var texture = true

    var body: some View {
        if texture {
            GeometryReader { proxy in
                PipGoCRTOverlay(originY: proxy.frame(in: .global).minY)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
