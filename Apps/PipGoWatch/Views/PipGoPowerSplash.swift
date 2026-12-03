import SwiftUI

/// Full-screen power animation.
///
/// Boot (`reveal > 0`): near-black glass; a narrow line of Pip-Boy green opens vertically from the centre over
/// `reveal` seconds, uncovering the clip held on its first frame; then the clip plays once at its authored speed
/// and holds its last frame until `done`. The screen underneath (STAT › STATUS, already walking) takes over with a
/// short cross-fade, so there is no black frame, label or button between the two. Tap anywhere to skip.
///
/// Power off (`reveal == 0`): the clip plays for its own length (1–3 s), tap to skip.
/// The time stays in its usual corner: the system clock is never hidden.
struct PipGoPowerSplash: View {
    let variant: PipGoOwnerArt.Variant
    let label: String
    var reveal: TimeInterval = 0
    let done: () -> Void
    @State private var start = Date.now
    @State private var finished = false

    static var glass: Color { PipGoDesignSystem.glass }   // follows the green / amber theme

    /// Total time on screen: the reveal, then one full pass of the clip.
    static func bootDuration(_ v: PipGoOwnerArt.Variant, reveal: TimeInterval) -> TimeInterval {
        reveal + Double(max(v.frames, 1)) * v.interval
    }

    /// Frame shown at `t` seconds after the boot starts: frame 0 throughout the reveal, then the authored timing.
    static func frameIndex(_ v: PipGoOwnerArt.Variant, reveal: TimeInterval, at t: TimeInterval) -> Int {
        guard t > reveal, v.interval > 0 else { return 0 }
        return min(v.frames - 1, Int((t - reveal) / v.interval))
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { frame in
            let t = frame.date.timeIntervalSince(start)
            let opening = reveal > 0 ? min(1, max(0, t / reveal)) : 1
            let eased = 1 - pow(1 - opening, 3)                  // fast open, gentle settle
            GeometryReader { geo in
                let h = geo.size.height
                let band = max(2, h * eased)
                ZStack {
                    Self.glass.ignoresSafeArea()
                    Image(reveal > 0 ? variant.imageName(Self.frameIndex(variant, reveal: reveal, at: t))
                                     : variant.frameName(at: Date(timeIntervalSinceReferenceDate: t), playing: true))
                        .resizable().interpolation(.high).antialiased(true).ownerArtTint(variant).scaledToFit().padding(4)
                        .frame(width: geo.size.width, height: h)
                        .mask(Rectangle().frame(height: band))
                    if reveal > 0 && opening < 1 {
                        // The phosphor line: a soft green field inside the band, bright edges at its top and bottom.
                        Rectangle().fill(PipGoDesignSystem.phosphor.opacity(0.10 * (1 - opening))).frame(height: band)
                        ForEach([-1.0, 1.0], id: \.self) { side in
                            Rectangle().fill(PipGoDesignSystem.phosphor.opacity(1 - 0.6 * opening))
                                .frame(height: 1.5)
                                .shadow(color: PipGoDesignSystem.phosphor, radius: 3)
                                .offset(y: side * band / 2)
                        }
                    }
                }
                .frame(width: geo.size.width, height: h)
            }
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture(perform: finish)
        .task {
            let length = reveal > 0 ? Self.bootDuration(variant, reveal: reveal) : PipGoOwnerArt.splashDuration(variant)
            try? await Task.sleep(for: .seconds(length))
            finish()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityIdentifier("pipgo.power." + (label == "Power on" ? "on" : "off"))
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Tap to skip")
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        done()
    }
}

/// Lets the walk enter mid-stride: when the boot ends, the built-in walk is phased so the first frame on screen
/// is its widest stride (frame 4) instead of whatever the clock happened to land on.
enum PipGoWalkPhase {
    @MainActor static var offset: TimeInterval = 0

    @MainActor static func startMidStride(at date: Date = .now, walk: PipGoOwnerArt.Variant = PipGoOwnerArt.builtInWalk) {
        let cycle = walk.interval * Double(walk.frames)
        let stride = Double(walk.still ?? 4) + 0.5
        let now = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: cycle)
        offset = (stride * walk.interval - now).truncatingRemainder(dividingBy: cycle) + cycle
    }
}
