import SwiftUI

/// STAT › STATUS workout and calendar rows. Starting a workout changes Vault Boy immediately.
struct WorkoutControls: View {
    @EnvironmentObject private var activity: PipGoActivityStore
    @State private var choosing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            if let workout = activity.workout {
                TimelineView(.periodic(from: .now, by: 1)) { tick in
                    PipGoStatusIndicator(name: "WORKOUT · " + workout.kind.title.uppercased(),
                                         value: PipGoWorkoutSession.elapsedLabel(workout.elapsed(at: tick.date)))
                }
                HStack(spacing: 2) {
                    PipGoSelectionRow(title: workout.isPaused ? "Resume" : "Pause") { activity.togglePause() }
                    PipGoSelectionRow(title: "End") { activity.endWorkout() }
                }
            } else {
                PipGoSelectionRow(title: "Start workout", value: "›") { choosing = true }
            }
            if !activity.healthStatus.isEmpty { Text(activity.healthStatus).font(.caption2) }
            Toggle("Calendar animations", isOn: $activity.calendarEnabled).font(TerminalRole.label.font)
            if activity.calendarEnabled {
                Text(activity.calendarEventTitle.map { "NOW: " + $0 } ?? activity.calendarStatus)
                    .font(.caption2).lineLimit(3).privacySensitive()
            }
        }
        .sheet(isPresented: $choosing) { PipGoSheet {
            ScrollView {
                VStack(alignment: .leading, spacing: 1) {
                    Text("START WORKOUT").font(TerminalRole.header.font)
                    PipGoDivider()
                    ForEach(PipGoWorkoutKind.selectable, id: \.self) { kind in
                        PipGoSelectionRow(title: kind.title, value: "›") {
                            activity.startWorkout(kind); choosing = false
                        }
                    }
                    #if !PIPGO_HEALTH
                    Text("Animation only. Use the Health build to record the workout to Health.").font(.caption2)
                    #endif
                }
            }
        } }
    }
}
