import SwiftUI

/// The terminal's scan lines over the whole screen, except on Vault Boy. Every 3 pt: a dark line that cuts through
/// bright text and, between those, a faint phosphor line. On the watch's black (OLED) background the dark lines
/// alone cannot show, which is why the old 16% black lines every 4 pt were hard to see on the wrist.
///
/// Vault Boy stays clean: the screen layer leaves out his frame (`hole`) and `PipGoCRTBehind` draws the same lines
/// behind him, so they run up to his outline instead of stopping at a black box around him (owner photo, 0.9.5).
/// `origin` is the layer's top-left corner in global coordinates: every layer draws on one screen grid.
///
/// The lines move like a VHS tape (0.9.8): they roll down, a tracking band drifts past now and then, and every few
/// seconds they stutter (`PipGoVHS`). Both layers read the same frame from the clock, so they stay in step. With
/// Reduce Motion, or while the screen is dimmed, the lines hold still as they did before.
struct PipGoCRTOverlay: View {
    var hole: CGRect? = nil
    var origin: CGPoint = .zero
    /// Debug builds with `-pipgo-vhs-probe`: the screen layer reports its frame to the UI test.
    var probe = false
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
                               hole: hole, origin: origin, probe: probe)
                    .equatable()
            }
        }
    }
}

/// One frame of the lines. While the tracking band passes, its lines glow brighter, its dark lines thicken over
/// text, a faint wash lights it and flecks of tape noise run along it. Nothing is drawn inside `hole`.
struct PipGoScanLines: View, Equatable {
    let frame: PipGoVHSFrame
    var hole: CGRect?
    var origin: CGPoint
    var probe = false
    static let darkOpacity = 0.45
    static let glowOpacity = 0.10
    static let bandGlowOpacity = 0.24
    static let washOpacity = 0.07
    static let speckOpacity = 0.45
    @Environment(\.displayScale) private var displayScale

    static func == (a: PipGoScanLines, b: PipGoScanLines) -> Bool {
        a.frame == b.frame && a.hole == b.hole && a.origin == b.origin && a.probe == b.probe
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

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        let phosphor = PipGoDesignSystem.phosphor
        let pixel = 1 / max(displayScale, 1)          // one device pixel, on the pixel grid
        let pitch = PipGoCRTOverlay.pitch
        let bandTop = frame.bandTop.map { CGFloat($0) - origin.y }
        let band = bandTop.map { $0 ..< $0 + CGFloat(PipGoVHS.bandHeight) }

        if let band, band.upperBound > 0, band.lowerBound < size.height {
            let wash = CGRect(x: 0, y: band.lowerBound, width: size.width, height: band.upperBound - band.lowerBound)
            context.fill(Path(wash), with: .linearGradient(
                Gradient(colors: [.clear, phosphor.opacity(Self.washOpacity), .clear]),
                startPoint: CGPoint(x: 0, y: wash.minY), endPoint: CGPoint(x: 0, y: wash.maxY)))
        }

        var dark = Path(), glow = Path(), bright = Path()
        let first = PipGoCRTOverlay.firstLine(originY: origin.y - CGFloat(frame.roll))
        for y in stride(from: first - pitch, to: size.height + pitch, by: pitch) {
            let inBand = band?.contains(y) == true
            dark.addRect(CGRect(x: 0, y: y, width: size.width, height: inBand ? 2 * pixel : pixel))
            let line = CGRect(x: 0, y: y + pitch / 2, width: size.width, height: pixel)
            if band?.contains(line.minY) == true { bright.addRect(line) } else { glow.addRect(line) }
        }
        context.fill(dark, with: .color(.black.opacity(Self.darkOpacity)))
        context.fill(glow, with: .color(phosphor.opacity(Self.glowOpacity + frame.flash)))
        context.fill(bright, with: .color(phosphor.opacity(Self.bandGlowOpacity + frame.flash)))

        var noise = Path()
        for speck in PipGoVHS.specks(in: frame) {
            noise.addRect(CGRect(x: CGFloat(speck.x) - origin.x, y: CGFloat(speck.y) - origin.y,
                                 width: CGFloat(speck.width), height: 2 * pixel))
        }
        context.fill(noise, with: .color(phosphor.opacity(Self.speckOpacity)))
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
