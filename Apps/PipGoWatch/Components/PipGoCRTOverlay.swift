import SwiftUI

/// The terminal's scan lines over the whole screen, except on Vault Boy. Every 3 pt: a dark line that cuts through
/// bright text and, between those, a faint phosphor line. On the watch's black (OLED) background the dark lines
/// alone cannot show, which is why the old 16% black lines every 4 pt were hard to see on the wrist.
///
/// Vault Boy stays clean: the screen layer leaves out his frame (`hole`) and `PipGoCRTBehind` draws the same lines
/// behind him, so they run up to his outline instead of stopping at a black box around him (owner photo, 0.9.5).
/// `origin` is the layer's top-left corner in global coordinates: every layer draws on one screen grid.
///
/// The lines move like a VHS tape (0.9.8, 0.9.9): they drift at an uneven tape speed and shimmer, a hum bar rolls
/// up, a tracking band drifts down now and then, the bottom edge carries head-switching noise, and every few
/// seconds the tape stutters (`PipGoVHS`, `PipGoVHSJolt`). Both layers read the same frame from the clock, so they
/// stay in step. With Reduce Motion, or while the screen is dimmed, the lines hold still as they did before.
struct PipGoCRTOverlay: View {
    var hole: CGRect? = nil
    var origin: CGPoint = .zero
    /// Debug builds with `-pipgo-vhs-probe`: the screen layer reports its frame to the UI test.
    var probe = false
    /// The screen layer draws head-switching noise along the bottom edge; the strip behind Vault Boy does not.
    var screen = false
    static let pitch = CGFloat(PipGoVHS.pitch)
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.isLuminanceReduced) private var dimmed

    static let probing: Bool = {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-pipgo-vhs-probe")
        #else
        return false
        #endif
    }()

    /// Local y of the first dark line at or below the top edge, so that `originY + y` is a multiple of `pitch`.
    static func firstLine(originY: CGFloat) -> CGFloat {
        let r = originY - (originY / pitch).rounded(.down) * pitch     // originY mod pitch, in 0 ..< pitch
        return r < 0.001 || pitch - r < 0.001 ? 0 : pitch - r
    }

    var body: some View {
        if reduced || dimmed {
            PipGoScanLines(frame: .still, hole: hole, origin: origin, probe: probe)
        } else {
            // Ticks twice per line frame; the lines themselves only redraw when the frame changes (`equatable`).
            TimelineView(.animation(minimumInterval: PipGoVHS.step / 2)) { timeline in
                PipGoScanLines(frame: timeline.cadence == .live ? PipGoVHS.frame(at: timeline.date) : .still,
                               hole: hole, origin: origin, probe: probe, headSwitching: screen)
                    .equatable()
            }
        }
    }
}

/// One frame of the lines. The faint lines shimmer line by line, a broad hum bar rolls up the glass, and while
/// the tracking band or a stutter's tear passes, its lines glow brighter, its dark lines thicken over text and
/// streaks of tape noise run along it. The screen layer adds head-switching noise along the bottom edge. Nothing
/// is drawn inside `hole`.
struct PipGoScanLines: View, Equatable {
    let frame: PipGoVHSFrame
    var hole: CGRect?
    var origin: CGPoint
    var probe = false
    /// The screen layer only: the ragged noise along the bottom edge.
    var headSwitching = false
    static let darkOpacity = 0.45
    static let glowOpacity = 0.10
    static let bandGlowOpacity = 0.24
    static let tearGlowOpacity = 0.32
    static let washOpacity = 0.07
    static let humOpacity = 0.035
    @Environment(\.displayScale) private var displayScale

    static func == (a: PipGoScanLines, b: PipGoScanLines) -> Bool {
        a.frame == b.frame && a.hole == b.hole && a.origin == b.origin && a.probe == b.probe
            && a.headSwitching == b.headSwitching
    }

    var body: some View {
        let canvas = Canvas { context, size in
            if let hole {
                var clip = Path(CGRect(origin: .zero, size: size))
                clip.addRect(hole)
                context.clip(to: clip, style: FillStyle(eoFill: true))
            }
            draw(in: &context, size: size)
        }
        .allowsHitTesting(false)
        if probe {
            canvas
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Scan lines")
                .accessibilityValue(frame.summary)
                .accessibilityIdentifier("pipgo.vhs")
        } else {
            canvas.accessibilityHidden(true)
        }
    }

    /// `top ..< top + height` from global points to this layer's.
    private func local(_ top: Double?, _ height: Double) -> Range<CGFloat>? {
        top.map { CGFloat($0) - origin.y ..< CGFloat($0 + height) - origin.y }
    }

    private func wash(_ range: Range<CGFloat>?, _ opacity: Double, in context: inout GraphicsContext, size: CGSize) {
        guard let range, range.upperBound > 0, range.lowerBound < size.height else { return }
        let rect = CGRect(x: 0, y: range.lowerBound, width: size.width, height: range.upperBound - range.lowerBound)
        context.fill(Path(rect), with: .linearGradient(
            Gradient(colors: [.clear, PipGoDesignSystem.phosphor.opacity(opacity), .clear]),
            startPoint: CGPoint(x: 0, y: rect.minY), endPoint: CGPoint(x: 0, y: rect.maxY)))
    }

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        let phosphor = PipGoDesignSystem.phosphor
        let pixel = 1 / max(displayScale, 1)          // one device pixel, on the pixel grid
        let pitch = PipGoCRTOverlay.pitch
        let band = local(frame.bandTop, PipGoVHS.bandHeight)
        let tear = local(frame.tearTop, PipGoVHS.tearHeight)

        wash(local(frame.humTop, PipGoVHS.humHeight), Self.humOpacity, in: &context, size: size)
        wash(band, Self.washOpacity, in: &context, size: size)
        wash(tear, Self.washOpacity * 1.6, in: &context, size: size)

        // Faint lines in three shimmer levels, brighter ones in the band, brightest in a tear.
        var dark = Path(), dim = Path(), glow = Path(), lit = Path(), bright = Path(), torn = Path()
        let first = PipGoCRTOverlay.firstLine(originY: origin.y - CGFloat(frame.roll))
        for y in stride(from: first - pitch, to: size.height + pitch, by: pitch) {
            let noisy = band?.contains(y) == true || tear?.contains(y) == true
            dark.addRect(CGRect(x: 0, y: y, width: size.width, height: noisy ? 2 * pixel : pixel))
            let line = CGRect(x: 0, y: y + pitch / 2, width: size.width, height: pixel)
            if tear?.contains(line.minY) == true { torn.addRect(line); continue }
            if band?.contains(line.minY) == true { bright.addRect(line); continue }
            let index = Int(((Double(origin.y + y) - frame.roll) / PipGoVHS.pitch).rounded())
            let shimmer = PipGoVHS.shimmer(line: index, grain: frame.grain)
            if shimmer < 0 { dim.addRect(line) } else if shimmer > 0 { lit.addRect(line) } else { glow.addRect(line) }
        }
        context.fill(dark, with: .color(.black.opacity(Self.darkOpacity)))
        context.fill(dim, with: .color(phosphor.opacity(Self.glowOpacity - 0.035 + frame.flash)))
        context.fill(glow, with: .color(phosphor.opacity(Self.glowOpacity + frame.flash)))
        context.fill(lit, with: .color(phosphor.opacity(Self.glowOpacity + 0.045 + frame.flash)))
        context.fill(bright, with: .color(phosphor.opacity(Self.bandGlowOpacity + frame.flash)))
        context.fill(torn, with: .color(phosphor.opacity(Self.tearGlowOpacity + frame.flash)))

        // Tape noise: streaks in the band and the tear (global points), head switching along the bottom edge.
        var faint = Path(), mid = Path(), strong = Path()
        func add(_ speck: PipGoVHSSpeck, dx: CGFloat, dy: CGFloat) {
            let rect = CGRect(x: CGFloat(speck.x) - dx, y: CGFloat(speck.y) - dy, width: CGFloat(speck.width), height: 2 * pixel)
            if speck.strength < 0.45 { faint.addRect(rect) } else if speck.strength < 0.6 { mid.addRect(rect) } else { strong.addRect(rect) }
        }
        for speck in PipGoVHS.specks(in: frame) { add(speck, dx: origin.x, dy: origin.y) }
        if headSwitching {
            for speck in PipGoVHS.headSwitching(bottom: Double(size.height), in: frame) { add(speck, dx: origin.x, dy: 0) }
        }
        context.fill(faint, with: .color(phosphor.opacity(0.35)))
        context.fill(mid, with: .color(phosphor.opacity(0.52)))
        context.fill(strong, with: .color(phosphor.opacity(0.7)))
    }
}

/// A stutter knocks the whole picture a few points sideways or down for a few frames, then it settles back
/// (0.9.9). The lines keep to the glass: they read their origin in global points, as a CRT's raster would. Nothing is drawn on the picture: it only moves. Off with Reduce Motion, while the screen
/// is dimmed, and when the owner turns scan lines off. The timeline is always there (paused when off), so turning
/// it on or off never rebuilds the screen underneath.
struct PipGoVHSJolt: ViewModifier {
    var enabled: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.isLuminanceReduced) private var dimmed

    func body(content: Content) -> some View {
        let active = enabled && !reduced && !dimmed
        TimelineView(.animation(minimumInterval: PipGoVHS.step / 2, paused: !active)) { timeline in
            let frame = active && timeline.cadence == .live ? PipGoVHS.frame(at: timeline.date) : .still
            content.offset(x: CGFloat(frame.shiftX), y: CGFloat(frame.shiftY))
        }
    }
}

/// The scan lines behind Vault Boy, on the screen's grid: they show through the clear parts of his frame and never
/// cross the figure itself. Off when the owner turns scan lines off in Settings.
struct PipGoCRTBehind: View {
    @AppStorage("pipgo.display.crt") private var texture = true

    var body: some View {
        if texture {
            GeometryReader { proxy in
                PipGoCRTOverlay(origin: proxy.frame(in: .global).origin)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
