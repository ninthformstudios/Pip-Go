import SwiftUI

/// Vault Boy on STATUS. Frames come from the restored walk/rope sets; each animation adds a prop and cadence
/// from `PipGoArtwork`. Reduce Motion and inactive scenes draw a single still frame.
struct VaultBoyStatus: View {
    let decision: PipGoAnimationDecision
    let ropeSession: Bool
    var detail: String? = nil
    private var art: PipGoArtwork { .artwork(for: decision.animation, ropeSession: ropeSession) }
    private var playing: Bool { decision.intensity != .staticFrame }
    private var label: String {
        if ropeSession && decision.animation == .activeMotion { return "Vault Boy · jump rope" }
        if decision.priority == 0 { return "Vault Boy · walking" }
        return "Vault Boy · " + art.label.lowercased()
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: art.interval, paused: !playing)) { frame in
            let live = playing && frame.cadence == .live
            let beat = Int(frame.date.timeIntervalSinceReferenceDate / art.interval)
            VStack(spacing: 0) {
                ZStack(alignment: .topTrailing) {
                    Image(art.frameName(at: frame.date, playing: live)).resizable().interpolation(.none)
                        .scaledToFit().colorMultiply(.green)
                        .offset(y: art.bob && live && beat % 2 == 1 ? -2 : 0)
                        .opacity(decision.animation == .sleeping ? 0.55 : 1)
                        .accessibilityHidden(true)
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
        }
    }
}
