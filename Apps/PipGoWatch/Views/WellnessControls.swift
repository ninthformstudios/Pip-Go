import SwiftUI

/// STAT › STATUS rows for rings, the daily meditation check and the meditation timer.
struct WellnessControls: View {
    @EnvironmentObject private var wellness: PipGoWellnessStore
    @State private var choosing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            #if PIPGO_HEALTH
            if let rings = wellness.rings {
                ringRow("MOVE", rings, .move, unit: rings.moveUnit)   // CAL or MIN, per Move mode
                ringRow("EXER", rings, .exercise, unit: "MIN")
                ringRow("STAND", rings, .stand, unit: "HR")
            } else {
                PipGoSelectionRow(title: "Show activity rings", value: "›") { Task { await wellness.refreshHealth(requesting: true) } }
                if !wellness.ringStatus.isEmpty { Text(wellness.ringStatus).font(.caption2) }
            }
            #endif
            if let timer = wellness.meditation {
                TimelineView(.periodic(from: .now, by: 1)) { tick in
                    PipGoStatusIndicator(name: "MEDITATING", value: PipGoWorkoutSession.elapsedLabel(timer.remaining(at: tick.date)))
                }
                PipGoSelectionRow(title: "End meditation") { wellness.endMeditation(completed: false) }
            } else {
                TimelineView(.everyMinute) { tick in
                    let m = wellness.mindfulness
                    let done = m.doneToday(at: tick.date)
                    let streak = m.streak(at: tick.date)
                    PipGoStatusIndicator(name: done ? "MEDITATION ✓ TODAY" : "MEDITATION · NOT YET",
                                         value: done ? "\(Int(m.minutesToday(at: tick.date).rounded())) MIN · \(streak)D" : (streak > 0 ? "\(streak)D STREAK" : "—"))
                        .accessibilityIdentifier("pipgo.meditation.check")
                }
                PipGoSelectionRow(title: "Meditate", value: "›") { choosing = true }
                    .accessibilityIdentifier("pipgo.meditate")
            }
        }
        .sheet(isPresented: $choosing) { PipGoSheet {
            ScrollView {
                VStack(alignment: .leading, spacing: 1) {
                    Text("MEDITATE").font(TerminalRole.header.font)
                    PipGoDivider()
                    ForEach([1, 3, 5, 10], id: \.self) { minutes in
                        PipGoSelectionRow(title: "\(minutes) min", value: "›") {
                            wellness.startMeditation(seconds: Double(minutes) * 60); choosing = false
                        }.accessibilityIdentifier("pipgo.meditate.\(minutes)")
                    }
                    Text("Breathe in as the halo grows, out as it shrinks. A haptic marks the end.").font(.caption2)
                }
            }
        } }
    }

    #if PIPGO_HEALTH
    private func ringRow(_ name: String, _ rings: PipGoRingSnapshot, _ ring: PipGoRingSnapshot.Ring, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            PipGoStatusIndicator(name: name + (rings.isClosed(ring) ? " ✓" : ""),
                                 value: "\(Int(rings.value(ring).rounded()))/\(Int(rings.goal(ring).rounded())) \(unit)")
            PipGoProgressBar(value: rings.fraction(ring))
        }
    }
    #endif
}
