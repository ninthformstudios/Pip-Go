import SwiftUI

/// Layout of the owner's split fitness-rings sprite (tools/split-rings-sprite.py → rings-sprite.json).
struct RingsSpriteLayout: Decodable {
    struct Ring: Decodable { let name: String; let radius: Double; let tipDegrees: Double; let rocketSize: Double }
    let size: Double          // px at 2x
    let centre: [Double]      // px at 2x
    let trailGap: Double      // px at 2x: stroke ends this far behind the rocket's centre
    let rings: [Ring]

    static let shared: RingsSpriteLayout? = {
        guard let url = Bundle.main.url(forResource: "rings-sprite", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(RingsSpriteLayout.self, from: data)
    }()
}

/// One ring from the owner's own layers: faint track, trail revealed clockwise from 12, the drawn start cap, and
/// the drawn rocket at the leading tip pointing along its travel. Everything comes from one animatable progress.
private struct SpriteRing: View, Animatable {
    var progress: Double
    let ring: RingsSpriteLayout.Ring
    let layout: RingsSpriteLayout
    let available: Bool
    var animatableData: Double { get { progress } set { progress = newValue } }

    var body: some View {
        Canvas { ctx, size in
            let k = size.width / (layout.size / 2)             // pt per sprite point (sprite is 144 pt at 2x)
            let full = CGRect(origin: .zero, size: size)
            let c = CGPoint(x: layout.centre[0] / 2 * k, y: layout.centre[1] / 2 * k)
            let r = ring.radius / 2 * k
            let ringImage = Image("Ring" + ring.name), cap = Image("RingCap" + ring.name), rocket = Image("Rocket" + ring.name)

            var track = ctx
            track.opacity = available ? 0.18 : 0.12
            if !available { track.addFilter(.grayscale(1)) }
            track.draw(ringImage, in: full)
            guard available else { return }

            let p = min(max(progress, 0), 1)
            let trailFraction = max(0, p - (layout.trailGap / 2 * k) / (2 * .pi * r))
            if trailFraction > 0 {
                var sector = Path()
                sector.move(to: c)
                sector.addArc(center: c, radius: size.width, startAngle: .radians(-.pi / 2),
                              endAngle: .radians(PipGoRingGeometry.tipAngle(trailFraction)), clockwise: false)
                sector.closeSubpath()
                var trail = ctx
                trail.clip(to: sector)
                trail.draw(ringImage, in: full)
            }
            if p > 0 { ctx.draw(cap, in: full) }

            let tip = PipGoRingGeometry.tip(p, radius: r, centre: c)
            let side = ring.rocketSize / 2 * k
            var rk = ctx
            rk.translateBy(x: tip.x, y: tip.y)
            rk.rotate(by: .radians(PipGoRingGeometry.heading(p)))
            rk.draw(rocket, in: CGRect(x: -side / 2, y: -side / 2, width: side, height: side))
        }
    }
}

/// Move (outer), Exercise, Stand (inner) drawn from the owner's sprite layers. Eases 0.4 s to fresh data;
/// Reduce Motion places the rockets immediately. Falls back to the static sprite if the layers are missing.
struct SpriteRingsView: View {
    let rings: PipGoRingSnapshot?
    var size: CGFloat = 38
    @Environment(\.accessibilityReduceMotion) private var reduced

    private func pair(_ i: Int) -> (Double?, Double?) {
        guard let r = rings else { return (nil, nil) }
        return [(r.move, r.moveGoal), (r.exercise, r.exerciseGoal), (r.stand, r.standGoal)][i]
    }

    var body: some View {
        Group {
            if let layout = RingsSpriteLayout.shared, layout.rings.count == 3 {
                ZStack {
                    ForEach(0..<3, id: \.self) { i in
                        let (value, goal) = pair(i)
                        let f = PipGoRingGeometry.fraction(value: value, goal: goal)
                        SpriteRing(progress: f ?? 0, ring: layout.rings[i], layout: layout, available: f != nil)
                            .animation(reduced ? nil : .easeInOut(duration: 0.4), value: f ?? 0)
                            .accessibilityElement()
                            .accessibilityLabel(["Move", "Exercise", "Stand"][i])
                            .accessibilityValue(PipGoRingGeometry.accessibilityValue(value: value, goal: goal))
                    }
                }
            } else {
                Image("FitnessRings").resizable().interpolation(.high).scaledToFit()
            }
        }
        .frame(width: size, height: size)
    }
}
