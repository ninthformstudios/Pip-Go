import SwiftUI

/// Scanlines over the interface, with a hole over the STATUS figure so no texture is drawn on the character.
struct PipGoCRTOverlay: View {
    var hole: CGRect? = nil
    var body: some View {
        Canvas { context, size in
            if let hole {
                var clip = Path(CGRect(origin: .zero, size: size))
                clip.addRect(hole.insetBy(dx: -2, dy: -2))
                context.clip(to: clip, style: FillStyle(eoFill: true))
            }
            var scanlines = Path()
            stride(from: CGFloat(0), through: size.height, by: 4).forEach { y in
                scanlines.move(to: CGPoint(x: 0, y: y))
                scanlines.addLine(to: CGPoint(x: size.width, y: y))
            }
            context.stroke(scanlines, with: .color(.black.opacity(0.16)), lineWidth: 0.5)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
