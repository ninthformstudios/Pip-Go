import Foundation

/// One frame of the scan lines' VHS motion, in global screen points.
public struct PipGoVHSFrame: Equatable, Sendable {
    /// How far the line grid has rolled down the glass, 0 ..< `PipGoVHS.pitch`, on the watch's half-point pixels.
    public var roll: Double
    /// Top of the tracking band, or nil while no band is on the glass.
    public var bandTop: Double?
    /// The lines have lost hold on this frame.
    public var stutter: Bool
    /// Extra phosphor on every faint line (a stutter's flicker); 0 most of the time.
    public var flash: Double
    /// Noise seed for this frame's specks in the band.
    public var seed: UInt64
    /// Loop time (s) when the latest stutter began; it changes once per stutter (debug probe, tests).
    public var lastStutter: Double

    public init(roll: Double, bandTop: Double?, stutter: Bool, flash: Double, seed: UInt64, lastStutter: Double) {
        self.roll = roll
        self.bandTop = bandTop
        self.stutter = stutter
        self.flash = flash
        self.seed = seed
        self.lastStutter = lastStutter
    }

    /// The lines as they were before 0.9.8: no roll, no band, no stutter (Reduce Motion, a dimmed screen).
    public static let still = PipGoVHSFrame(roll: 0, bandTop: nil, stutter: false, flash: 0, seed: 0, lastStutter: 0)

    /// One line for the debug probe the UI test reads, e.g. "roll 1.5 band 88.0 stutter last 1203.40".
    public var summary: String {
        "roll " + String(format: "%.1f", roll)
            + " band " + (bandTop.map { String(format: "%.1f", $0) } ?? "none")
            + (stutter ? " stutter" : " steady")
            + " last " + String(format: "%.2f", lastStutter)
    }
}

/// A bright fleck of tape noise inside the tracking band, in global screen points.
public struct PipGoVHSSpeck: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
}

/// How the terminal's scan lines move, like a worn VHS tape on a CRT (0.9.8, owner request: "they should stutter
/// occasionally and move like real VHS lines do").
///
/// - Roll: the line grid creeps down the glass, one line every 0.75 s.
/// - Tracking band: every 18 s a soft band with brighter lines and flecks of noise drifts down the screen in 6 s.
/// - Stutter: once in every 10 s, at a random moment, the lines lose hold for 4 frames: they jump a point or two (or
///   race down), flicker brighter and the band jerks; about one time in three a second hiccup follows at once.
///
/// Everything is a pure function of the time, in global screen points, so the two line layers (the whole screen,
/// and the strip behind Vault Boy) draw the same lines on every frame and his outline never shows a seam. The time
/// is first reduced to a 48-minute loop, so every `Int` here stays small on the 32-bit watch (`PipGoFrameClock`).
public enum PipGoVHS {
    /// Distance between dark lines (a faint phosphor line sits halfway between them).
    public static let pitch = 3.0
    /// One device pixel on every Apple Watch (2x screens).
    public static let pixel = 0.5
    /// Frame length: the lines change at most 15 times a second.
    public static let step = 1.0 / 15
    /// Roll speed, points per second down the glass.
    public static let rollSpeed = 4.0
    public static let bandHeight = 15.0
    public static let bandCycle = 18.0
    public static let bandTravel = 6.0
    /// Taller and wider than any watch screen (the 49 mm Ultra is 205 × 251 pt), so a band enters above the top
    /// edge and leaves below the bottom one on every size.
    public static let glassHeight = 260.0
    public static let glassWidth = 210.0
    public static let stutterWindow = 10.0
    public static let stutterFrames = 4
    /// 48 minutes: a whole number of frames, rolls, bands and stutter windows, so the loop has no seam.
    public static let loop = 2880.0

    public static func frame(at date: Date) -> PipGoVHSFrame {
        var t = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: loop)
        if t < 0 { t += loop }
        let slots = Int((loop / step).rounded())
        let slot = min(max(Int(t / step), 0), slots - 1)          // 0 ..< 43 200: small on a 32-bit watch
        let time = Double(slot) * step

        var roll = (time * rollSpeed).truncatingRemainder(dividingBy: pitch)
        var band = bandTop(at: time)
        var flash = 0.0
        let hiccup = stutter(at: time)
        if let frame = hiccup.frame {
            let h = mix(UInt64(slot) &+ 0x5EED)
            let jumps = [-2.0, -1.5, -1.0, 1.0, 1.5, 2.0]
            roll += hiccup.races ? Double(frame + 1) : jumps[Int(h % 6)]
            band = band.map { $0 + 2 * jumps[Int((h >> 8) % 6)] }
            flash = frame == 0 ? 0.10 : 0.05
        }
        roll = (roll / pixel).rounded() * pixel
        roll = roll.truncatingRemainder(dividingBy: pitch)
        if roll < 0 { roll += pitch }
        if roll >= pitch - pixel / 2 { roll = 0 }
        band = band.map { ($0 / pixel).rounded() * pixel }
        return PipGoVHSFrame(roll: roll, bandTop: band, stutter: hiccup.frame != nil, flash: flash,
                             seed: mix(UInt64(slot)), lastStutter: hiccup.last)
    }

    /// Top of the tracking band at loop time `time`, or nil between bands.
    static func bandTop(at time: Double) -> Double? {
        let phase = time.truncatingRemainder(dividingBy: bandCycle)
        guard phase < bandTravel else { return nil }
        return -bandHeight + phase / bandTravel * (glassHeight + bandHeight)
    }

    /// The hiccups of stutter window `window` (one, sometimes two), as loop times when each begins.
    static func stutterStarts(window: Int) -> [Double] {
        let h = mix(UInt64(bitPattern: Int64(window)) &+ 0xC0FFEE)
        let first = Double(window) * stutterWindow + unit(h) * (stutterWindow - 1.5)
        guard unit(mix(h ^ 2)) < 0.35 else { return [first] }
        return [first, first + 0.45 + unit(mix(h ^ 3)) * 0.5]
    }

    /// Which frame of a hiccup shows at `time` (nil when the lines are steady), whether that hiccup races the lines
    /// down instead of jumping them, and when the latest hiccup began.
    static func stutter(at time: Double) -> (frame: Int?, races: Bool, last: Double) {
        let window = Int(time / stutterWindow)
        let starts = stutterStarts(window: window - 1) + stutterStarts(window: window)
        let length = Double(stutterFrames) * step
        var last = starts[0]
        for start in starts where start <= time + step / 2 { last = start }
        guard time >= last - step / 2, time < last + length - step / 2 else { return (nil, false, last) }
        let frame = min(max(Int(((time - last) / step).rounded()), 0), stutterFrames - 1)
        let races = unit(mix(UInt64(bitPattern: Int64((last * 100).rounded())))) < 0.3
        return (frame, races, last)
    }

    /// Flecks of tape noise along the faint lines inside the band: up to two per line, new on every frame.
    public static func specks(in frame: PipGoVHSFrame) -> [PipGoVHSSpeck] {
        guard let top = frame.bandTop else { return [] }
        var result: [PipGoVHSSpeck] = []
        var n = ((top - frame.roll - pitch / 2) / pitch).rounded(.up)
        while frame.roll + n * pitch + pitch / 2 < top + bandHeight {
            let y = frame.roll + n * pitch + pitch / 2
            let h = mix(frame.seed ^ UInt64(bitPattern: Int64(n)))
            for i in 0 ..< Int(h % 3) {
                let s = mix(h &+ UInt64(i + 1))
                result.append(PipGoVHSSpeck(x: unit(s) * glassWidth, y: y, width: 2 + unit(mix(s)) * 8))
            }
            n += 1
        }
        return result
    }

    /// SplitMix64: a well-mixed 64-bit hash, the same on every device and run.
    static func mix(_ value: UInt64) -> UInt64 {
        var z = value &+ 0x9E37_79B9_7F4A_7C15
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// A hash as a fraction in 0 ..< 1.
    static func unit(_ value: UInt64) -> Double { Double(value >> 11) * 0x1.0p-53 }
}
