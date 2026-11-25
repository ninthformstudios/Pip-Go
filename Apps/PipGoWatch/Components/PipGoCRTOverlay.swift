import SwiftUI

struct PipGoCRTOverlay: View {
    var body: some View {
        Canvas { context, size in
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
