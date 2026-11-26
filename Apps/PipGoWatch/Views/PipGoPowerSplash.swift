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
            ZStack {
                PipGoDesignSystem.screen.ignoresSafeArea()
                Image(variant.frameName(at: Date(timeIntervalSinceReferenceDate: frame.date.timeIntervalSince(start)), playing: true))
                    .resizable().interpolation(.high).antialiased(true).scaledToFit().padding(4)
                    .accessibilityHidden(true)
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
