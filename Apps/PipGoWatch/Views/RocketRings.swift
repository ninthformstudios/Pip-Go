import SwiftUI

private func srgb(_ hex: UInt32, _ opacity: Double = 1) -> Color {
    Color(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255, opacity: opacity)
}

/// A small finned rocket, drawn pointing right (+x) in its rect: pointed nose, body, two swept fins, a dark window.
struct RocketShape: Shape {
    func path(in r: CGRect) -> Path {
        let w = r.width, h = r.height, x = r.minX, y = r.minY
        var p = Path()
        // body with pointed nose
        p.move(to: CGPoint(x: x + w * 1.00, y: y + h * 0.50))
        p.addQuadCurve(to: CGPoint(x: x + w * 0.62, y: y + h * 0.30), control: CGPoint(x: x + w * 0.86, y: y + h * 0.30))
        p.addLine(to: CGPoint(x: x + w * 0.22, y: y + h * 0.34))
        // upper fin
        p.addLine(to: CGPoint(x: x + w * 0.04, y: y + h * 0.04))
        p.addLine(to: CGPoint(x: x + w * 0.00, y: y + h * 0.40))
        // tail
        p.addLine(to: CGPoint(x: x + w * 0.10, y: y + h * 0.50))
        p.addLine(to: CGPoint(x: x + w * 0.00, y: y + h * 0.60))
        // lower fin
        p.addLine(to: CGPoint(x: x + w * 0.04, y: y + h * 0.96))
        p.addLine(to: CGPoint(x: x + w * 0.22, y: y + h * 0.66))
        p.addLine(to: CGPoint(x: x + w * 0.62, y: y + h * 0.70))
        p.addQuadCurve(to: CGPoint(x: x + w * 1.00, y: y + h * 0.50), control: CGPoint(x: x + w * 0.86, y: y + h * 0.70))
        p.closeSubpath()
        return p
    }
}

/// One ring: faint track, the flight-trail arc, and the rocket at its leading tip. Arc and rocket are drawn from the
/// same animated `progress`, so they stay attached while easing between readings.
struct RocketRing: View, Animatable {
    var progress: Double           // 0…1 drawing fraction
    let radius: CGFloat
    let width: CGFloat
    let colour: UInt32
    let available: Bool

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        Canvas { ctx, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let track = Path(ellipseIn: CGRect(x: c.x - radius, y: c.y - radius, width: radius * 2, height: radius * 2))
            ctx.stroke(track, with: .color(available ? srgb(colour, 0.16) : Color(.sRGB, white: 0.35, opacity: 0.35)), lineWidth: width)
            guard available else { return }
            let p = min(max(progress, 0), 1)
            if p > 0.0001 {
                var arc = Path()
                arc.addArc(center: c, radius: radius, startAngle: .radians(-Double.pi / 2),
                           endAngle: .radians(PipGoRingGeometry.tipAngle(p)), clockwise: false)
                ctx.stroke(arc, with: .color(srgb(colour)), style: StrokeStyle(lineWidth: width, lineCap: .round))
            }
            // Rocket at the leading tip, nose along the clockwise tangent.
            let tip = PipGoRingGeometry.tip(p, radius: radius, centre: c)
            let len = width * 2.3, thick = width * 1.5
            var rocket = ctx
            rocket.translateBy(x: tip.x, y: tip.y)
            rocket.rotate(by: .radians(PipGoRingGeometry.heading(p)))
            let rect = CGRect(x: -len * 0.45, y: -thick / 2, width: len, height: thick)
            rocket.fill(RocketShape().path(in: rect), with: .color(srgb(colour)))
            rocket.stroke(RocketShape().path(in: rect), with: .color(srgb(0x101710, 0.55)), lineWidth: max(0.5, width * 0.08))
            let window = CGRect(x: rect.minX + len * 0.62, y: -thick * 0.11, width: thick * 0.22, height: thick * 0.22)
            rocket.fill(Path(ellipseIn: window), with: .color(srgb(0x101710)))
        }
    }
}

/// Move (outer), Exercise, Stand (inner) as rocket rings. Eases over 0.4 s to fresh data; Reduce Motion jumps.
struct RocketRingsView: View {
    let rings: PipGoRingSnapshot?
    var size: CGFloat = 40
    @Environment(\.accessibilityReduceMotion) private var reduced

    private func values(_ i: Int) -> (Double?, Double?) {
        guard let r = rings else { return (nil, nil) }
        switch i {
        case 0: return (r.move, r.moveGoal)
        case 1: return (r.exercise, r.exerciseGoal)
        default: return (r.stand, r.standGoal)
        }
    }

    var body: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { i in
                let (value, goal) = values(i)
                let band = PipGoRingGeometry.bands[i]
                let outer = size / 2 * 0.96
                RocketRing(progress: PipGoRingGeometry.fraction(value: value, goal: goal) ?? 0,
                           radius: outer * band.radius, width: outer * band.width,
                           colour: PipGoRingGeometry.colours[i], available: PipGoRingGeometry.fraction(value: value, goal: goal) != nil)
                    .animation(reduced ? nil : .easeInOut(duration: 0.4), value: PipGoRingGeometry.fraction(value: value, goal: goal) ?? 0)
                    .accessibilityElement()
                    .accessibilityLabel(["Move", "Exercise", "Stand"][i])
                    .accessibilityValue(PipGoRingGeometry.accessibilityValue(value: value, goal: goal))
                    .accessibilityIdentifier("pipgo.ring." + ["move", "exercise", "stand"][i])
            }
        }
        .frame(width: size, height: size)
    }
}
