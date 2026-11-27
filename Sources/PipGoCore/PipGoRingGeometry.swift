import Foundation
import CoreGraphics

/// Geometry for the rocket rings. Screen coordinates (y grows downward). Each ring starts at 12 o'clock and
/// fills clockwise; the rocket sits at the leading tip with its nose along the direction of travel.
/// 0.25 → 3 o'clock pointing down; 0.5 → 6 o'clock pointing left.
public enum PipGoRingGeometry {
    /// Ring layout measured from fitness-rings.png (144 px): centre radius and band width as fractions of the
    /// outer radius (54 px), outside → inside: Move, Exercise, Stand. Gaps ≈ 6 px.
    public static let outerRadiusPx: CGFloat = 54
    public static let bands: [(radius: CGFloat, width: CGFloat)] = [(50 / 54, 9 / 54), (35 / 54, 9 / 54), (19.5 / 54, 9.5 / 54)]
    /// sRGB colours sampled from the reference: Move, Exercise, Stand.
    public static let colours: [UInt32] = [0x26F506, 0x5ACC40, 0x2EA52B]

    /// Drawing fraction: 0…1 (a ring at or above goal stays closed). nil when value or goal is unavailable.
    public static func fraction(value: Double?, goal: Double?) -> Double? {
        guard let value, let goal, goal > 0, value.isFinite else { return nil }
        return min(max(value / goal, 0), 1)
    }

    /// Actual percentage for accessibility (may exceed 100), or nil when unavailable.
    public static func percent(value: Double?, goal: Double?) -> Int? {
        guard let value, let goal, goal > 0, value.isFinite else { return nil }
        return Int((max(value, 0) / goal * 100).rounded())
    }

    public static func accessibilityValue(value: Double?, goal: Double?) -> String {
        percent(value: value, goal: goal).map { "\($0) percent" } ?? "unavailable"
    }

    /// Angle of the leading tip in radians, 0 = 3 o'clock, clockwise positive (screen coordinates).
    public static func tipAngle(_ fraction: Double) -> Double { -Double.pi / 2 + 2 * Double.pi * min(max(fraction, 0), 1) }

    /// Rocket centre for a ring of `radius` around `centre`.
    public static func tip(_ fraction: Double, radius: CGFloat, centre: CGPoint) -> CGPoint {
        let a = tipAngle(fraction)
        return CGPoint(x: centre.x + radius * CGFloat(cos(a)), y: centre.y + radius * CGFloat(sin(a)))
    }

    /// Nose direction in radians (0 = pointing right/east, π/2 = down): the clockwise tangent.
    public static func heading(_ fraction: Double) -> Double { tipAngle(fraction) + Double.pi / 2 }
}

public extension PipGoRingSnapshot {
    /// Move goal and value in the wearer's Move mode (active energy in kcal, or Move minutes).
    var moveUnit: String { moveIsMinutes ? "MIN" : "CAL" }
}
