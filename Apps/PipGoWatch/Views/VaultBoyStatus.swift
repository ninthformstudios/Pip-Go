import SwiftUI
import UIKit

/// Vault Boy on STATUS. Frames are the owner-supplied walk/rope sets, or an owner-supplied custom set when one
/// exists in the asset catalog (see `PipGoArtwork.customPrefix`). Effects are original shapes drawn in code.
/// Reduce Motion and inactive scenes draw a single still frame with no effect motion.
struct VaultBoyStatus: View {
    let decision: PipGoAnimationDecision
    let ropeSession: Bool
    var detail: String? = nil
    /// Owner art slot to prefer over the animation's own (an achievement's or a watch app's slot).
    var slotOverride: String? = nil
    private var art: PipGoArtwork { .artwork(for: decision.animation, ropeSession: ropeSession) }
    private var playing: Bool { decision.intensity != .staticFrame }
    private var tick: Double {
        let owner = art.customPrefix.flatMap { OwnerArtCatalog.shared.variants($0).map(\.interval).min() } ?? art.interval
        let base = min(art.interval, owner, OwnerArtCatalog.shared.variants(PipGoOwnerArt.idleRotation).map(\.interval).min() ?? art.interval)
        return art.effect == .none ? base : min(base, 1.0 / 15)
    }
    private var label: String {
        if ropeSession && decision.animation == .activeMotion { return "Vault Boy · jump rope" }
        if decision.priority == 0 { return "Vault Boy · walking" }
        if decision.animation == .achievementEarned, let detail { return "Achievement · " + detail }
        return "Vault Boy · " + art.label.lowercased()
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: tick, paused: !playing)) { frame in
            let live = playing && frame.cadence == .live
            let beat = Int(frame.date.timeIntervalSinceReferenceDate / art.interval)
            VStack(spacing: 0) {
                ZStack(alignment: .topTrailing) {
                    PipGoEffectLayer(effect: art.effect, date: frame.date, live: live)
                    character(at: frame.date, live: live, beat: beat)
                    if let prop = art.prop {
                        Image(systemName: prop).font(.system(size: 15, weight: .bold))
                            .foregroundStyle(decision.animation == .lowBatteryWarning ? PipGoDesignSystem.warning : PipGoDesignSystem.phosphorBright)
                            .scaleEffect(art.bob && live && beat % 2 == 0 ? 1.12 : 1)
                            .accessibilityHidden(true)
                    }
                }
                Text(label).font(.caption2).lineLimit(1).minimumScaleFactor(0.7)
                if let detail { Text(detail).font(.system(size: 9, design: .monospaced)).lineLimit(1).foregroundStyle(PipGoDesignSystem.phosphorDim) }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label + (detail.map { ", " + $0 } ?? ""))
            .accessibilityIdentifier("pipgo.vaultboy")
        }
    }

    /// Owner art for this moment: the slot's rotating variant, or for the default walk an idle-rotation entry.
    private func ownerVariant(at date: Date) -> PipGoOwnerArt.Variant? {
        let catalog = OwnerArtCatalog.shared
        if decision.priority == 0 && !ropeSession { return catalog.idleVariant(at: date) }
        if let slotOverride, let v = catalog.variant(slotOverride, at: date) { return v }
        if let slot = art.customPrefix, let v = catalog.variant(slot, at: date) { return v }
        if let slot = art.customPrefix, let n = OwnerFrames.count(for: slot) {
            return .init(prefix: slot, frames: n, interval: art.interval)
        }
        return nil
    }

    @ViewBuilder private func character(at date: Date, live: Bool, beat: Int) -> some View {
        let owner = ownerVariant(at: date)
        Image(owner?.frameName(at: date, playing: live) ?? art.frameName(at: date, playing: live))
            .resizable().interpolation(owner == nil ? .none : .high).antialiased(owner != nil).scaledToFit()
            .colorMultiply(owner == nil ? .green : .white)
            .offset(y: owner == nil && art.bob && live && beat % 2 == 1 ? -2 : 0)
            .opacity(decision.animation == .sleeping && owner == nil ? 0.55 : 1)
            .accessibilityHidden(true)
    }
}

/// Loads `owner-art.json`, written by tools/import-slot-art.py at build time.
enum OwnerArtCatalog {
    static let shared: PipGoOwnerArt = {
        guard let url = Bundle.main.url(forResource: "owner-art", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let art = try? JSONDecoder().decode(PipGoOwnerArt.self, from: data) else { return PipGoOwnerArt() }
        return art
    }()
}

/// Owner-supplied frame sets: images named `<prefix>0`, `<prefix>1`, … in Assets.xcassets.
enum OwnerFrames {
    private static var cache: [String: Int] = [:]
    static func count(for prefix: String) -> Int? {
        if let hit = cache[prefix] { return hit == 0 ? nil : hit }
        var n = 0
        while n < 24, UIImage(named: prefix + String(n)) != nil { n += 1 }
        cache[prefix] = n
        return n == 0 ? nil : n
    }
}

/// Original effects drawn around the character.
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
                    ctx.stroke(arc, with: .color(PipGoDesignSystem.phosphorBright.opacity(1 - phase)), lineWidth: 3)
                }
            case .confetti:
                for i in 0..<16 {
                    let seed = Double((i * 7919) % 97) / 97
                    let x = size.width * seed
                    let fall = (t * (0.35 + seed * 0.3) + Double(i) / 16).truncatingRemainder(dividingBy: 1)
                    let rect = CGRect(x: x + sin(t * 2 + Double(i)) * 4, y: size.height * fall - 3, width: 4, height: 4)
                    let color = i % 3 == 0 ? PipGoDesignSystem.warning : (i % 3 == 1 ? PipGoDesignSystem.phosphorBright : PipGoDesignSystem.selection)
                    ctx.fill(Path(rect), with: .color(color))
                }
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r * 0.9, y: c.y - r * 0.9, width: r * 1.8, height: r * 1.8)),
                           with: .color(PipGoDesignSystem.phosphorBright), lineWidth: 2)
            case .breathe:
                let b = live ? PipGoMeditationTimer.breath(at: date) : 0.5
                let radius = r * (0.55 + 0.4 * b)
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - radius, y: c.y - radius, width: radius * 2, height: radius * 2)),
                         with: .color(PipGoDesignSystem.phosphor.opacity(0.10 + 0.12 * b)))
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - radius, y: c.y - radius, width: radius * 2, height: radius * 2)),
                           with: .color(PipGoDesignSystem.phosphorDim), lineWidth: 1)
            case .pulse:
                let phase = live ? (t * 0.8).truncatingRemainder(dividingBy: 1) : 0.5
                let radius = r * (0.6 + 0.35 * phase)
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - radius, y: c.y - radius, width: radius * 2, height: radius * 2)),
                           with: .color(PipGoDesignSystem.phosphorBright.opacity(1 - phase)), lineWidth: 2)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
