import SwiftUI

/// The owner's rocket fitness rings, assembled from their six layers (Design/Sprites/rocket-rings/README.md).
/// Faint full bands as tracks; a full-bright copy of each band revealed clockwise from 12 o'clock; the rocket
/// rides the leading tip, turned clockwise by 360° × progress. One animated progress per ring drives both.
struct RocketRingsView: View {
    let rings: PipGoRingSnapshot?
    @Environment(\.accessibilityReduceMotion) private var reduced

    private func progress(_ ring: PipGoRingSnapshot.Ring) -> Double? {
        guard let rings else { return nil }
        return PipGoRingGeometry.fraction(value: rings.value(ring), goal: rings.goal(ring))
    }

    var body: some View {
        let m = progress(.move), e = progress(.exercise), s = progress(.stand)
        RocketRingsCanvas(move: m ?? 0, exercise: e ?? 0, stand: s ?? 0,
                          available: (m != nil, e != nil, s != nil))
            .aspectRatio(1, contentMode: .fit)
            .hueRotation(PipGoDesignSystem.theme.spriteHue)              // green layers → amber on New Vegas
            // Ease between readings (0.4 s); Reduce Motion applies the new values at once.
            .animation(reduced ? nil : .easeInOut(duration: 0.4), value: rings)
            .accessibilityHidden(true)   // values are spoken by the shortcut and the rows
    }
}

private struct RocketRingsCanvas: View, Animatable {
    var move: Double
    var exercise: Double
    var stand: Double
    let available: (Bool, Bool, Bool)

    var animatableData: AnimatablePair<AnimatablePair<Double, Double>, Double> {
        get { AnimatablePair(AnimatablePair(move, exercise), stand) }
        set { move = newValue.first.first; exercise = newValue.first.second; stand = newValue.second }
    }

    private static let layers: [(ring: String, rocket: String)] = [("RingMove", "RocketMove"), ("RingExercise", "RocketExercise"), ("RingStand", "RocketStand")]

    var body: some View {
        Canvas { ctx, size in
            let k = min(size.width, size.height) / PipGoRingGeometry.designSize
            ctx.translateBy(x: (size.width - PipGoRingGeometry.designSize * k) / 2, y: (size.height - PipGoRingGeometry.designSize * k) / 2)
            ctx.scaleBy(x: k, y: k)                       // work in the 144 × 144 design space
            let full = CGRect(x: 0, y: 0, width: PipGoRingGeometry.designSize, height: PipGoRingGeometry.designSize)
            let centre = CGPoint(x: 72, y: 72)
            let values = [move, exercise, stand], ok = [available.0, available.1, available.2]

            // Tracks and progress bands first, rockets above all bands.
            for i in 0..<3 {
                let band = ctx.resolve(Image(Self.layers[i].ring).interpolation(.high))
                var track = ctx
                track.opacity = ok[i] ? 0.22 : 0.1        // muted when unavailable
                track.draw(band, in: full)
                let p = min(max(values[i], 0), 1)
                guard ok[i], p > 0 else { continue }
                var lit = ctx
                if p < 1 {
                    let outer = PipGoRingGeometry.bands[i].radius + PipGoRingGeometry.bands[i].width
                    lit.clip(to: Path { path in
                        path.move(to: centre)
                        path.addArc(center: centre, radius: outer, startAngle: .radians(-.pi / 2),
                                    endAngle: .radians(PipGoRingGeometry.tipAngle(p)), clockwise: false)
                        path.closeSubpath()
                        // Rounded starting cap (README step 2): a disc the band's width at 12 o'clock.
                        let w = PipGoRingGeometry.bands[i].width, r = PipGoRingGeometry.bands[i].radius
                        path.addEllipse(in: CGRect(x: 72 - w / 2, y: 72 - r - w / 2, width: w, height: w))
                    })
                }
                lit.draw(band, in: full)
            }
            for i in 0..<3 where ok[i] {
                let p = min(max(values[i], 0), 1)
                let tip = PipGoRingGeometry.tip(p >= 1 ? 0 : p, radius: PipGoRingGeometry.bands[i].radius, centre: centre)
                var rocket = ctx
                rocket.translateBy(x: tip.x, y: tip.y)
                rocket.rotate(by: .radians(p >= 1 ? 0 : 2 * .pi * p))   // closed: back at the top
                let r = PipGoRingGeometry.rocketSize
                rocket.draw(ctx.resolve(Image(Self.layers[i].rocket).interpolation(.high)),
                            in: CGRect(x: -r / 2, y: -r / 2, width: r, height: r))   // pivot (16, 16)
            }
        }
    }
}
