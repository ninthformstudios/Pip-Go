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
/// seconds the tape stutters (`PipGoVHS`, `PipGoVHSJolt`). Both layers show the frame of one shared clock
/// (`PipGoVHSClock`), so they change together. With Reduce Motion, or while the screen is dimmed, the lines hold
/// still as they did before.
struct PipGoCRTOverlay: View {
    var hole: CGRect? = nil
    var origin: CGPoint = .zero
    /// Debug builds with `-pipgo-vhs-probe`: the screen layer reports its frame to the UI test.
    var probe = false
    /// The screen layer draws head-switching noise along the bottom edge; the strip behind Vault Boy does not.
    var screen = false
    static let pitch = CGFloat(PipGoVHS.pitch)
    @ObservedObject private var clock = PipGoVHSClock.shared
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
        let still = reduced || dimmed
        PipGoScanLines(frame: still ? .still : clock.frame, hole: hole, origin: origin, probe: probe,
                       headSwitching: screen && !still)
            .equatable()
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

/// The one VHS clock of the app: `PipGoVHSJolt` ticks it, and both line layers and the jolt show its frame. When
/// each layer had a timeline of its own (0.9.8) one could tick later than the other, and the lines behind Vault
/// Boy were a pixel off in about one frame in seven: a faint box flickered around him.
@MainActor final class PipGoVHSClock: ObservableObject {
    static let shared = PipGoVHSClock()
    @Published private(set) var frame = PipGoVHSFrame.still

    func show(_ next: PipGoVHSFrame) { if next != frame { frame = next } }
}

/// Ticks the VHS clock, and moves the picture with it: a stutter knocks the whole picture, lines and all, a few
/// points sideways or down for a few frames, then it settles back (0.9.9). Off with Reduce Motion, while the screen
/// is dimmed, and when the owner turns scan lines off.
struct PipGoVHSJolt: ViewModifier {
    var enabled: Bool
    @ObservedObject private var clock = PipGoVHSClock.shared
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.isLuminanceReduced) private var dimmed

    func body(content: Content) -> some View {
        let active = enabled && !reduced && !dimmed
        content
            // Only the drawing moves. A plain `.offset` also moved the layout: away from the screen's edges, views
            // lost `ignoresSafeArea`, so STATUS shrank and jumped up 20 pt for the length of every stutter.
            .modifier(PipGoPictureShift(x: active ? clock.frame.shiftX : 0, y: active ? clock.frame.shiftY : 0)
                .ignoredByLayout())
            .background {
                // Ticks twice per line frame; the clock only passes on a frame that differs from the last one.
                TimelineView(.animation(minimumInterval: PipGoVHS.step / 2, paused: !active)) { timeline in
                    let frame = active && timeline.cadence == .live ? PipGoVHS.frame(at: timeline.date) : .still
                    Color.clear.onChange(of: frame, initial: true) { _, next in PipGoVHSClock.shared.show(next) }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
    }
}

/// Draws a view `x`, `y` points from where it is laid out.
private struct PipGoPictureShift: GeometryEffect {
    var x: Double
    var y: Double

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: CGFloat(x), y: CGFloat(y)))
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
