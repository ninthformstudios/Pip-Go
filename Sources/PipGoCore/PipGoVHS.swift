import Foundation

/// One frame of the scan lines' VHS motion, in global screen points.
public struct PipGoVHSFrame: Equatable, Sendable {
    /// Where the line grid sits, 0 ..< `PipGoVHS.pitch`, on the watch's half-point pixels.
    public var roll: Double
    /// How far the whole picture is knocked sideways and down by a stutter; 0 while the tape holds.
    public var shiftX: Double
    public var shiftY: Double
    /// Top of the tracking band, or nil while no band is on the glass.
    public var bandTop: Double?
    /// Top of a stutter's tear (a strip of heavy tape noise), or nil while the tape holds.
    public var tearTop: Double?
    /// Top of the faint hum bar that rolls up the glass, or nil for still lines.
    public var humTop: Double?
    /// The tape has lost hold on this frame.
    public var stutter: Bool
    /// Extra phosphor on every faint line (a stutter's flicker); 0 most of the time.
    public var flash: Double
    /// Noise seed for this frame's flecks.
    public var seed: UInt64
    /// Seed for the line-to-line shimmer; it changes every other frame.
    public var grain: UInt64
    /// Loop time (s) when the latest stutter began; it changes once per stutter (debug probe, tests).
    public var lastStutter: Double

    public init(roll: Double, shiftX: Double = 0, shiftY: Double = 0, bandTop: Double?, tearTop: Double? = nil,
                humTop: Double? = nil, stutter: Bool, flash: Double, seed: UInt64, grain: UInt64 = 0, lastStutter: Double) {
        self.roll = roll
        self.shiftX = shiftX
        self.shiftY = shiftY
        self.bandTop = bandTop
        self.tearTop = tearTop
        self.humTop = humTop
        self.stutter = stutter
        self.flash = flash
        self.seed = seed
        self.grain = grain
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

/// A streak of tape noise along one of the faint lines, in global screen points (head-switching noise: in the
/// line layer's own points). `strength` is its brightness, 0.25 ... 0.75.
public struct PipGoVHSSpeck: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var strength: Double
}

/// How the terminal's scan lines move, like a worn VHS tape played on a CRT (0.9.8; made more convincing in 0.9.9,
/// owner: "the stutter and lines need to look a bit more convincing").
///
/// - Drift: the line grid wanders down the glass at an uneven tape speed (about 2 pt/s, now and then pausing or
///   slipping back a pixel), and every line shimmers a little brighter or dimmer from frame to frame.
/// - Hum bar: a broad, faint band of brighter phosphor rolls slowly up the glass all the time.
/// - Tracking band: every 18 s a band of tape noise (brighter lines, thick dark lines, streaks) drifts down the
///   screen in 6 s.
/// - Head switching: a ragged strip of noise along the bottom edge, as on every VCR.
/// - Stutter: once in every 10 s, at a random moment, the tape loses hold for 3 to 6 frames. The whole picture is
///   knocked sideways (or drops and rolls back up), a strip of heavy noise tears across it, the lines jump and
///   flicker, and the picture settles back; about one time in three a second hiccup follows at once.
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
    /// Mean tape speed, points per second down the glass.
    public static let driftSpeed = 2.0
    public static let bandHeight = 18.0
    public static let bandCycle = 18.0
    public static let bandTravel = 6.0
    public static let humHeight = 48.0
    public static let humCycle = 9.0
    public static let tearHeight = 16.0
    /// Taller and wider than any watch screen (the 49 mm Ultra is 205 × 251 pt), so a band enters above the top
    /// edge and leaves below the bottom one on every size.
    public static let glassHeight = 260.0
    public static let glassWidth = 210.0
    public static let stutterWindow = 10.0
    public static let stutterFrames = 3 ... 6
    /// 48 minutes: a whole number of frames, drift waves, bands, hum bars and stutter windows, so the loop has no
    /// seam.
    public static let loop = 2880.0

    public static func frame(at date: Date) -> PipGoVHSFrame {
        var t = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: loop)
        if t < 0 { t += loop }
        let slots = Int((loop / step).rounded())
        let slot = min(max(Int(t / step), 0), slots - 1)          // 0 ..< 43 200: small on a 32-bit watch
        let time = Double(slot) * step

        var roll = drift(at: time)
        var band = bandTop(at: time)
        var shiftX = 0.0, shiftY = 0.0, flash = 0.0
        var tear: Double?
        let hiccup = stutter(at: time)
        if let frame = hiccup.frame {
            let h = mix(UInt64(slot) &+ 0x5EED)
            let kick = mix(UInt64(bitPattern: Int64((hiccup.last * 100).rounded())) &+ 0xD1CE)
            let jumps = [-2.0, -1.5, -1.0, 1.0, 1.5, 2.0]
            let settle = 1 - Double(frame) / Double(hiccup.length)          // 1 on the first frame, small on the last
            if hiccup.races {
                // Vertical hold slips: the picture drops and rolls back up while the lines race down.
                shiftY = 4.5 * settle
                roll += Double(frame + 1)
            } else {
                // A jolt: knocked sideways (and a little up or down), settling back frame by frame.
                shiftX = [-3.0, -2.5, -2.0, 2.0, 2.5, 3.0][Int(kick % 6)] * settle
                shiftY = [-1.0, 0.5, 1.0, 1.5][Int((kick >> 8) % 4)] * settle
                roll += jumps[Int(h % 6)]
            }
            band = band.map { $0 + 2 * jumps[Int((h >> 8) % 6)] }
            tear = 8 + unit(kick >> 3) * (glassHeight - 60) + Double(frame) * 3
            flash = frame == 0 ? 0.12 : 0.05
        }
        return PipGoVHSFrame(roll: wrap(snap(roll)), shiftX: snap(shiftX), shiftY: snap(shiftY),
                             bandTop: band.map(snap), tearTop: tear.map(snap), humTop: snap(humTop(at: time)),
                             stutter: hiccup.frame != nil, flash: flash, seed: mix(UInt64(slot)),
                             grain: mix(UInt64(slot / 2) &+ 0x9A1), lastStutter: hiccup.last)
    }

    /// Where the line grid has drifted to at loop time `time`: about 2 pt/s down, wavering like a stretched tape
    /// (at most 0.42 pt per frame either way, so the lines never skip more than a pixel between frames).
    static func drift(at time: Double) -> Double {
        driftSpeed * time + 1.1 * sin(2 * .pi * time / 3.6) + 0.45 * sin(2 * .pi * time / 1.25)
    }

    /// Top of the tracking band at loop time `time`, or nil between bands.
    static func bandTop(at time: Double) -> Double? {
        let phase = time.truncatingRemainder(dividingBy: bandCycle)
        guard phase < bandTravel else { return nil }
        return -bandHeight + phase / bandTravel * (glassHeight + bandHeight)
    }

    /// Top of the hum bar: it rises from below the bottom edge to above the top one every `humCycle` seconds.
    static func humTop(at time: Double) -> Double {
        let phase = time.truncatingRemainder(dividingBy: humCycle)
        return glassHeight - phase / humCycle * (glassHeight + humHeight)
    }

    /// The hiccups of stutter window `window` (one, sometimes two), as loop times when each begins.
    static func stutterStarts(window: Int) -> [Double] {
        let h = mix(UInt64(bitPattern: Int64(window)) &+ 0xC0FFEE)
        let first = Double(window) * stutterWindow + unit(h) * (stutterWindow - 1.5)
        guard unit(mix(h ^ 2)) < 0.35 else { return [first] }
        return [first, first + 0.55 + unit(mix(h ^ 3)) * 0.4]
    }

    /// Which frame of a hiccup shows at `time` (nil when the tape holds), how many frames that hiccup lasts,
    /// whether it is a vertical-hold slip rather than a sideways jolt, and when the latest hiccup began.
    static func stutter(at time: Double) -> (frame: Int?, length: Int, races: Bool, last: Double) {
        let window = Int(time / stutterWindow)
        let starts = stutterStarts(window: window - 1) + stutterStarts(window: window)
        var last = starts[0]
        for start in starts where start <= time + step / 2 { last = start }
        let h = mix(UInt64(bitPattern: Int64((last * 100).rounded())))
        let length = stutterFrames.lowerBound + Int(h % UInt64(stutterFrames.count))
        let races = unit(mix(h)) < 0.3
        guard time >= last - step / 2, time < last + Double(length) * step - step / 2 else { return (nil, length, races, last) }
        let frame = min(max(Int(((time - last) / step).rounded()), 0), length - 1)
        return (frame, length, races, last)
    }

    /// Streaks of tape noise in the tracking band and in a stutter's tear, on the faint lines between the dark ones.
    public static func specks(in frame: PipGoVHSFrame) -> [PipGoVHSSpeck] {
        var result: [PipGoVHSSpeck] = []
        if let top = frame.bandTop { result += noise(top: top, height: bandHeight, roll: frame.roll, seed: frame.seed, most: 3) }
        if let top = frame.tearTop { result += noise(top: top, height: tearHeight, roll: frame.roll, seed: frame.seed ^ 0x7EA2, most: 5) }
        return result
    }

    /// Head-switching noise: two ragged lines of streaks just above `bottom` (the line layer's own bottom edge, in
    /// its own points), new on every frame.
    public static func headSwitching(bottom: Double, in frame: PipGoVHSFrame) -> [PipGoVHSSpeck] {
        var result: [PipGoVHSSpeck] = []
        for row in 0 ..< 2 {
            let h = mix(frame.seed ^ (0xB0770 &+ UInt64(row)))
            for i in 0 ..< 2 + Int(h % 3) {
                let s = mix(h &+ UInt64(i + 1))
                result.append(PipGoVHSSpeck(x: unit(s) * glassWidth, y: bottom - 1 - Double(row) * 1.5,
                                            width: 3 + unit(mix(s)) * 37, strength: 0.25 + unit(s >> 7) * 0.25))
            }
        }
        return result
    }

    /// How much brighter (or dimmer) the faint line `index` (counted on the global grid) glows on this frame.
    public static func shimmer(line index: Int, grain: UInt64) -> Double {
        switch mix(grain ^ UInt64(bitPattern: Int64(index))) % 8 {
        case 0, 1: -0.035
        case 2: 0.045
        default: 0
        }
    }

    /// Up to `most` streaks per faint line inside `top ..< top + height`: mostly short, now and then a long one.
    static func noise(top: Double, height: Double, roll: Double, seed: UInt64, most: Int) -> [PipGoVHSSpeck] {
        var result: [PipGoVHSSpeck] = []
        var n = ((top - roll - pitch / 2) / pitch).rounded(.up)
        while roll + n * pitch + pitch / 2 < top + height {
            let y = roll + n * pitch + pitch / 2
            let h = mix(seed ^ UInt64(bitPattern: Int64(n)))
            for i in 0 ..< Int(h % UInt64(most + 1)) {
                let s = mix(h &+ UInt64(i + 1))
                let u = unit(mix(s))
                result.append(PipGoVHSSpeck(x: unit(s) * glassWidth, y: y, width: 2 + u * u * 34,
                                            strength: 0.3 + unit(s >> 9) * 0.45))
            }
            n += 1
        }
        return result
    }

    /// To the watch's half-point pixels.
    static func snap(_ value: Double) -> Double { (value / pixel).rounded() * pixel }

    /// Into 0 ..< pitch.
    static func wrap(_ value: Double) -> Double {
        var r = value.truncatingRemainder(dividingBy: pitch)
        if r < 0 { r += pitch }
        return r >= pitch - pixel / 2 ? 0 : r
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
