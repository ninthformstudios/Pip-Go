import SwiftUI

struct VaultBoyStatus: View {
    let decision: PipGoAnimationDecision
    let ropeSession: Bool
    private var rope: Bool { ropeSession && decision.animation == .activeMotion }
    private var interval: Double { rope ? 0.20 : (decision.animation == .running ? 0.10 : 0.15) }
    private var paused: Bool {
        decision.intensity == .staticFrame || [.lowBatteryWarning, .resting, .cycling].contains(decision.animation)
    }
    private var label: String {
        if rope { return "Vault Boy · jump rope" }
        if decision.priority == 0 { return "Vault Boy · walking" }
        switch decision.animation {
        case .lowBatteryWarning: return "Low battery"
        case .cycling: return "Cycling"
        case .resting: return "Stationary"
        case .running: return "Running"
        default: return "Walking"
        }
    }
    var body: some View {
        TimelineView(.animation(minimumInterval: interval, paused: paused)) { frame in
            let play = !paused && frame.cadence == .live
            let count = rope ? 4 : 8
            let index = play ? Int(frame.date.timeIntervalSinceReferenceDate / interval) % count : 0
            VStack(spacing: 0) {
                Image((rope ? "Rope" : "Walk") + String(index)).resizable().interpolation(.none)
                    .scaledToFit().colorMultiply(.green).accessibilityHidden(true)
                if decision.animation == .cycling { Image(systemName: "bicycle").accessibilityHidden(true) }
                Text(label).font(.caption2)
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
