import SwiftUI

/// Full-screen power-on / power-off animation from the owner's `powerOn` / `powerOff` slots.
/// Plays for the animation's own length (1–3 s), tap to skip, then calls `done`. Each showing takes the next variant.
struct PipGoPowerSplash: View {
    let variant: PipGoOwnerArt.Variant
    let label: String
    let done: () -> Void
    @State private var start = Date.now

    var body: some View {
        TimelineView(.animation(minimumInterval: max(0.04, variant.interval))) { frame in
            ZStack(alignment: .top) {
                PipGoDesignSystem.screen.ignoresSafeArea()
                Image(variant.frameName(at: Date(timeIntervalSinceReferenceDate: frame.date.timeIntervalSince(start)), playing: true))
                    .resizable().interpolation(.high).antialiased(true).scaledToFit().padding(4)
                    .frame(maxHeight: .infinity)
                    .accessibilityHidden(true)
                // The time stays readable during the animation (wrist raise must show the time at once).
                Text(frame.date.formatted(.dateTime.hour().minute()))
                    .font(.system(size: 22, weight: .heavy).width(.compressed)).monospacedDigit()
                    .foregroundStyle(PipGoDesignSystem.phosphorBright)
                    .padding(.horizontal, 6).background(PipGoDesignSystem.screen.opacity(0.75))
                    .accessibilityIdentifier("pipgo.power.time")
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: done)
        .task {
            try? await Task.sleep(for: .seconds(PipGoOwnerArt.splashDuration(variant)))
            done()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityIdentifier("pipgo.power." + (label == "Power on" ? "on" : "off"))
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Tap to skip")
    }
}
