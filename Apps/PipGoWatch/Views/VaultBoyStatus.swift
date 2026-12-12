import SwiftUI
import UIKit

/// The STATUS figure. Default idle is the walk (owner `walking` slot if mapped, otherwise the built-in Walk0-7).
/// Every frame of an animation is drawn with one scale and one bottom-centre anchor so the figure stays steady,
/// and no scanlines, glow or blur are drawn over it (the CRT overlay leaves out `CharacterBoundsKey` and the same lines
/// are drawn behind the figure, so they show around its outline).
struct VaultBoyStatus: View {
    let decision: PipGoAnimationDecision
    var detail: String? = nil
    var slotOverride: String? = nil
    var height: CGFloat = 116
    /// A clip played once from `start` (wrist-raise surprise, or a tap on him), instead of looping.
    var oneShot: (variant: PipGoOwnerArt.Variant, start: Date)? = nil
    @AppStorage("pipgo.idleRotation") private var idleRotation = false
    private var art: PipGoArtwork { .artwork(for: decision.animation) }
    private var playing: Bool { decision.intensity != .staticFrame }
    private var masked: Bool { ProcessInfo.processInfo.arguments.contains("-pipgo-mask-figure") }
    private var standIn: Bool { ProcessInfo.processInfo.arguments.contains("-pipgo-test-figure") }
    private var idle: Bool { decision.priority == 0 }
    private var label: String {
        if idle { return "Vault Boy walking" }
        if let oneShot { return "Vault Boy, surprise, " + oneShot.variant.source }
        if let v = currentVariant(at: .now), v == PipGoOwnerArt.builtInRope { return "Vault Boy, jump rope" }
        if decision.animation == .achievementEarned, let detail { return "Achievement, " + detail }
        if decision.priority == 850, let detail { return "Vault Boy, " + art.label.lowercased() + ", " + detail }
        return "Vault Boy, " + art.label.lowercased() + (detail.map { ", " + $0 } ?? "")
    }

    var body: some View {
        let variant = currentVariant(at: .now)
        TimelineView(.animation(minimumInterval: max(0.04, min(oneShot?.variant.interval ?? variant?.interval ?? art.interval, art.effect == .none ? 1 : 1.0 / 15)),
                                paused: !playing)) { frame in
            let live = playing && frame.cadence == .live
            ZStack {
                // The rings/confetti/pulse effects belong to the built-in frames only: drawn behind the owner's GIFs
                // they showed through as "a strange circle animation" (owner feedback), so owner clips play clean.
                PipGoEffectLayer(effect: idle || variant != nil || oneShot != nil ? .none : art.effect, date: frame.date, live: live)
                figure(at: frame.date, live: live)
                    .frame(height: height, alignment: .bottom)      // feet on one ground line in every clip
                    .background { PipGoCRTBehind() }                // scan lines up to his outline, never over him
                    .anchorPreference(key: CharacterBoundsKey.self, value: .bounds) { $0 }
            }
            .frame(maxWidth: .infinity, minHeight: height, maxHeight: height)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityIdentifier("pipgo.vaultboy")
    }

    /// Owner art for this moment, or nil for the built-in frames.
    private func currentVariant(at date: Date) -> PipGoOwnerArt.Variant? {
        let catalog = OwnerArtCatalog.shared
        if idle {
            if idleRotation, let v = catalog.idleVariant(at: date) { return v }
            return catalog.variant(PipGoAnimationID.walking.rawValue, at: date)
        }
        if let slotOverride, let v = catalog.variant(slotOverride, at: date) { return v }
        if let slot = art.customPrefix, let v = catalog.variant(slot, at: date) { return v }
        return nil
    }

    @ViewBuilder private func figure(at date: Date, live: Bool) -> some View {
        if let oneShot {
            let v = oneShot.variant
            let index = live ? min(v.frames - 1, max(0, Int(date.timeIntervalSince(oneShot.start) / v.interval))) : min(v.still ?? 0, v.frames - 1)
            if standIn || masked {
                TestDummyFigure(phase: Double(index) / Double(max(v.frames, 1)), celebrating: true,
                                label: v.source.replacingOccurrences(of: ".gif", with: ""))
                    .aspectRatio(PipGoOwnerArt.builtInWalkBox.width / PipGoOwnerArt.builtInWalkBox.height, contentMode: .fit)
                    .frame(height: figureHeight)
            } else if v.isBuiltIn {
                builtInFrames(v, v.imageName(index))      // jump rope as a surprise
            } else {
                OwnerFigure(name: v.imageName(index), variant: v, height: height)
            }
        } else if masked {
            // Layout capture without the character artwork.
            Rectangle().stroke(PipGoDesignSystem.phosphorDim, style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                .overlay(Text("FIGURE\n\(Int(height)) pt").font(.system(size: 9)).multilineTextAlignment(.center))
                .aspectRatio(PipGoOwnerArt.builtInWalkBox.width / PipGoOwnerArt.builtInWalkBox.height, contentMode: .fit)
                .frame(height: figureHeight)
        } else if standIn {
            // Original test dummy drawn in code, driven by the same variant timing, frame index and crop box.
            let v = currentVariant(at: date) ?? builtIn
            let frames = max(v.frames, 1)
            let index = live && frames > 1 ? PipGoFrameClock.index(at: date, interval: v.interval, count: frames) : min(v.still ?? 0, frames - 1)
            TestDummyFigure(phase: Double(index) / Double(frames), celebrating: !idle && decision.animation != .walking, label: idle ? "WALK \(index)" : art.label.uppercased())
                .aspectRatio(PipGoOwnerArt.builtInWalkBox.width / PipGoOwnerArt.builtInWalkBox.height, contentMode: .fit)
                .frame(height: figureHeight)
        } else if let owner = currentVariant(at: date), owner.isBuiltIn {
            // Built-in loop in a randomizer (jump rope in the exercise rotation): same crop box and tint as the walk.
            builtInFrames(owner, owner.frameName(at: date, playing: live))
        } else if let owner = currentVariant(at: date) {
            // Imported frames share one box per animation, bottom-anchored, scaled so Vault Boy is the walk's size.
            OwnerFigure(name: owner.frameName(at: date, playing: live), variant: owner, height: height)
        } else {
            // The idle walk is phased at boot so STATUS appears mid-stride (PipGoWalkPhase).
            builtInFrames(builtIn, builtIn.frameName(at: idle ? date.addingTimeInterval(PipGoWalkPhase.offset) : date, playing: live))
        }
    }

    /// Vault Boy's height on STATUS (hair to feet, standing): the same in the walk, every clip and the stand-in.
    private var figureHeight: CGFloat { height * CGFloat(PipGoOwnerArt.figureScale) }

    /// The walk at Vault Boy's one size. The rope's box also holds the rope's whole swing above his head and the
    /// jump, so it keeps the full height: that puts him at about the walk's size (measured on Rope0-3 and Walk0-7).
    private func builtInFrames(_ variant: PipGoOwnerArt.Variant, _ name: String) -> some View {
        BuiltInFrames(variant: variant, name: name)
            .frame(height: variant.prefix == PipGoOwnerArt.builtInRope.prefix ? height : figureHeight)
    }

    private var builtIn: PipGoOwnerArt.Variant {
        if idle { return PipGoOwnerArt.builtInWalk }
        return .init(prefix: art.framePrefix, frames: art.frameCount, interval: art.interval, still: art.framePrefix == "Walk" ? 4 : 0)
    }
}

/// An imported clip frame at the figure area's full height, always: the importer drew Vault Boy on every canvas at the
/// walk's size (PipGoOwnerArt.figureScale), so he keeps one size across clips. A canvas is never scaled to the width
/// (0.9.1 to 0.9.3 did, which made each clip a different size); the widest is 3 pt wider than the 40 mm screen each
/// side, and only that edge is lost. Centred on the canvas, so props on both sides show (power armour, rocket ride).
private struct OwnerFigure: View {
    let name: String
    let variant: PipGoOwnerArt.Variant
    let height: CGFloat
    var body: some View {
        let width = height * CGFloat(variant.canvasAspect)
        Color.clear
            .frame(maxWidth: width)                    // as wide as the clip (or the screen), so the CRT hole fits it
            .frame(height: height)
            .overlay {
                Image(name).resizable().interpolation(.high).antialiased(true)
                    .ownerArtTint(variant)
                    .frame(width: width, height: height)
            }
    }
}

/// Draws the owner-supplied Walk/Rope frames through one fixed crop box, so every frame shares scale and anchor.
private struct BuiltInFrames: View {
    let variant: PipGoOwnerArt.Variant
    let name: String

    var body: some View {
        let (canvas, box) = PipGoOwnerArt.builtInGeometry(variant)   // rope: its own square canvas, not the walk's
        GeometryReader { proxy in
            let scale = min(proxy.size.height / box.height, proxy.size.width / box.width)
            Image(name)
                .resizable().interpolation(.high).antialiased(true)
                .colorMultiply(PipGoDesignSystem.phosphor)
                .frame(width: canvas.width * scale, height: canvas.height * scale)
                .offset(x: (proxy.size.width - box.width * scale) / 2 - box.minX * scale,
                        y: proxy.size.height - box.maxY * scale)
        }
        .clipped()
        .aspectRatio(box.width / box.height, contentMode: .fit)
    }
}

/// Bounds of the figure, so the CRT texture can leave it untouched.
struct CharacterBoundsKey: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? = nil
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) { value = nextValue() ?? value }
}

/// Loads `owner-art.json`, written by tools/import-slot-art.py at build time.
enum OwnerArtCatalog {
    static let shared: PipGoOwnerArt = {
        guard let url = Bundle.main.url(forResource: "owner-art", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let art = try? JSONDecoder().decode(PipGoOwnerArt.self, from: data) else { return PipGoOwnerArt().withBuiltInRope() }
        return art.withBuiltInRope()       // jump rope joins the exercise and wrist-raise randomizers
    }()
}

/// Original effects drawn behind the character (never over it).
struct PipGoEffectLayer: View {
    let effect: PipGoArtEffect
    let date: Date
    let live: Bool

    var body: some View {
        Canvas { ctx, size in
            let t = live ? date.timeIntervalSinceReferenceDate : 0
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let r = min(size.width, size.height) / 2
            switch effect {
            case .none:
                break
            case .ringBurst:
                for i in 0..<3 {
                    let phase = (t * 0.6 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                    let radius = r * (0.45 + 0.55 * phase)
                    let arc = Path { p in p.addArc(center: c, radius: radius, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * min(1, phase * 1.6)), clockwise: false) }
                    ctx.stroke(arc, with: .color(PipGoDesignSystem.phosphor.opacity(1 - phase)), lineWidth: 3)
                }
            case .confetti:
                for i in 0..<16 {
                    let seed = Double((i * 7919) % 97) / 97
                    let fall = (t * (0.35 + seed * 0.3) + Double(i) / 16).truncatingRemainder(dividingBy: 1)
                    let rect = CGRect(x: size.width * seed + sin(t * 2 + Double(i)) * 4, y: size.height * fall - 3, width: 4, height: 4)
                    ctx.fill(Path(rect), with: .color(i % 2 == 0 ? PipGoDesignSystem.phosphor : PipGoDesignSystem.phosphorDim))
                }
            case .breathe:
                let b = live ? PipGoMeditationTimer.breath(at: date) : 0.5
                let radius = r * (0.55 + 0.4 * b)
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - radius, y: c.y - radius, width: radius * 2, height: radius * 2)),
                           with: .color(PipGoDesignSystem.phosphorDim), lineWidth: 1)
            case .pulse:
                let phase = live ? (t * 0.8).truncatingRemainder(dividingBy: 1) : 0.5
                let radius = r * (0.6 + 0.35 * phase)
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - radius, y: c.y - radius, width: radius * 2, height: radius * 2)),
                           with: .color(PipGoDesignSystem.phosphor.opacity(1 - phase)), lineWidth: 2)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// An original stick-figure stand-in used only for test recordings (`-pipgo-test-figure`).
struct TestDummyFigure: View {
    let phase: Double        // 0..<1 through the cycle
    let celebrating: Bool
    let label: String
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let swing = sin(phase * 2 * .pi)
            let ink = GraphicsContext.Shading.color(PipGoDesignSystem.phosphor)
            let hip = CGPoint(x: w / 2, y: h * 0.58), neck = CGPoint(x: w / 2, y: h * 0.26)
            ctx.stroke(Path(ellipseIn: CGRect(x: w / 2 - h * 0.08, y: h * 0.06, width: h * 0.16, height: h * 0.16)), with: ink, lineWidth: 2)
            var body = Path(); body.move(to: neck); body.addLine(to: hip)
            let leg = h * 0.40, arm = h * 0.26
            func limb(_ from: CGPoint, _ angle: Double, _ length: Double) {
                var p = Path(); p.move(to: from)
                p.addLine(to: CGPoint(x: from.x + sin(angle) * length, y: from.y + cos(angle) * length)); body.addPath(p)
            }
            if celebrating {
                let lift = abs(swing) * h * 0.05
                limb(CGPoint(x: neck.x, y: neck.y + h * 0.04), .pi - 0.6, arm); limb(CGPoint(x: neck.x, y: neck.y + h * 0.04), .pi + 0.6, arm)
                limb(CGPoint(x: hip.x, y: hip.y - lift), 0.25, leg); limb(CGPoint(x: hip.x, y: hip.y - lift), -0.25, leg)
            } else {
                limb(CGPoint(x: neck.x, y: neck.y + h * 0.04), 0.55 * swing, arm); limb(CGPoint(x: neck.x, y: neck.y + h * 0.04), -0.55 * swing, arm)
                limb(hip, -0.45 * swing, leg); limb(hip, 0.45 * swing, leg)
            }
            ctx.stroke(body, with: ink, style: StrokeStyle(lineWidth: 2, lineCap: .round))
            ctx.draw(Text(label).font(.system(size: 7)).foregroundColor(PipGoDesignSystem.phosphorDim), at: CGPoint(x: w / 2, y: h - 4))
        }
    }
}
