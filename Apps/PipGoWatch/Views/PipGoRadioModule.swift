import AVFoundation
import SwiftUI
import WatchConnectivity
import WatchKit

/// RADIO is one screen: the signal waveform, where the audio is playing, and the system Now Playing controls.
/// The waveform moves while audio plays on this watch (another app's audio, e.g. Music or Podcasts) or on the paired
/// iPhone (the PIP-GO iPhone app answers over WatchConnectivity). No app can read another app's samples, so the
/// trace is a drawn carrier that moves while a signal is present, like the Pip-Boy's radio, not the music's own shape.
struct PipGoRadioModule: View {
    @StateObject private var signal = PipGoAudioSignal()
    @State private var showingSystemPlayer = false
    /// Media opened from RADIO (or heard playing there) recently: STATUS shows the radio animation.
    @AppStorage("pipgo.radio.listeningUntil") private var listeningUntil = 0.0
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        VStack(spacing: 4) {
            PipGoSignalWave(live: signal.source != .none, animate: signal.source != .none && phase == .active && !reduced)
                .frame(height: 44)          // waveform + signal line + Now Playing fit above the 40 mm time bar
            Text(signal.source.title)
                .font(.system(size: 11, weight: .bold).width(.condensed))
                .foregroundStyle(signal.source == .none ? PipGoDesignSystem.phosphorDim : PipGoDesignSystem.phosphorBright)
                .lineLimit(1).minimumScaleFactor(0.7)
                .accessibilityLabel(signal.source.spoken)
                .accessibilityIdentifier("pipgo.radio.signal")
            Button {
                showingSystemPlayer = true
                listen(minutes: 30)
            } label: {
                Label("Now Playing", systemImage: "playpause.fill")
                    .frame(maxWidth: .infinity, minHeight: 32)
                    .overlay(Rectangle().stroke(PipGoDesignSystem.phosphorDim, lineWidth: 1))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the watch's Now Playing controls for the watch or the paired iPhone")
            .accessibilityIdentifier("pipgo.radio.nowplaying")
        }
        .frame(maxWidth: .infinity)
        .onAppear { signal.start() }
        .onDisappear { signal.stop() }
        .onChange(of: phase) { _, next in if next == .active { signal.start() } else { signal.stop() } }
        .onChange(of: signal.source) { _, next in if next != .none { listen(minutes: 5) } }
        .fullScreenCover(isPresented: $showingSystemPlayer) { PipGoSheet { NowPlayingView() } }
    }

    private func listen(minutes: Double) {
        listeningUntil = max(listeningUntil, Date.now.addingTimeInterval(minutes * 60).timeIntervalSince1970)
    }
}

/// The oscilloscope trace: a flat line with no signal; while audio plays, a carrier whose height breathes like music.
struct PipGoSignalWave: View {
    let live: Bool
    let animate: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: !animate)) { tick in
            Canvas { context, size in
                // Seconds within the hour as a Double: small enough for smooth sines, no Int conversion (32-bit safe).
                let t: Double = animate ? tick.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600) : 0
                Self.draw(in: &context, size: size, t: t, live: live)
            }
        }
        .accessibilityHidden(true)
    }

    private static func draw(in context: inout GraphicsContext, size: CGSize, t: Double, live: Bool) {
        let w = Double(size.width), h = Double(size.height), mid = h / 2
        var grid = Path()
        for i in 0...12 {
            let x = w * Double(i) / 12
            grid.move(to: CGPoint(x: x, y: h - 3))
            grid.addLine(to: CGPoint(x: x, y: h))
        }
        grid.move(to: CGPoint(x: 0, y: h - 1))
        grid.addLine(to: CGPoint(x: w, y: h - 1))
        context.stroke(grid, with: .color(PipGoDesignSystem.phosphorDim), lineWidth: 1)

        let level: Double = live ? 0.55 + 0.22 * sin(t * 2.3) + 0.15 * sin(t * 5.7 + 1.3) : 0
        let amplitude: Double = (mid - 4) * level
        var trace = Path()
        for i in 0...90 {
            let f = Double(i) / 90
            let taper: Double = sin(Double.pi * f)          // ends pinned to the centre line, like a scope
            let fast: Double = 0.65 * sin(8 * Double.pi * f + t * 7)
            let slow: Double = 0.35 * sin(18 * Double.pi * f - t * 11)
            let y: Double = mid - amplitude * taper * (fast + slow)
            let point = CGPoint(x: w * f, y: y)
            if i == 0 { trace.move(to: point) } else { trace.addLine(to: point) }
        }
        context.stroke(trace, with: .color(PipGoDesignSystem.phosphor), lineWidth: 1.5)
    }
}

/// Is audio playing on the watch or the paired iPhone? Checked every 2 s, only while RADIO shows.
@MainActor
final class PipGoAudioSignal: ObservableObject {
    enum Source: Equatable {
        case none, watch, iPhone
        var title: String {
            switch self {
            case .none: "NO SIGNAL"
            case .watch: "PLAYING ON WATCH"
            case .iPhone: "PLAYING ON IPHONE"
            }
        }
        var spoken: String {
            switch self {
            case .none: "No audio playing"
            case .watch: "Audio playing on this watch"
            case .iPhone: "Audio playing on the paired iPhone"
            }
        }
    }
    @Published private(set) var source = Source.none
    private var task: Task<Void, Never>?

    func start() {
        guard task == nil else { return }
        #if DEBUG
        // Test builds: `-pipgo-fake-audio watch|iphone` shows the playing state in the simulator, which has no
        // other audio apps and no paired iPhone.
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-pipgo-fake-audio"), i + 1 < args.count {
            source = args[i + 1] == "watch" ? .watch : .iPhone
            return
        }
        #endif
        PipGoPhoneLink.shared.activate()
        task = Task { [weak self] in
            while !Task.isCancelled {
                let watch = AVAudioSession.sharedInstance().isOtherAudioPlaying
                let phone = watch ? false : (await PipGoPhoneLink.shared.isPhonePlaying() ?? false)
                guard !Task.isCancelled, let self else { return }
                self.source = watch ? .watch : phone ? .iPhone : .none
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }
}

/// The watch side of the link to the PIP-GO iPhone app (it carries the watch app, so it is installed alongside).
final class PipGoPhoneLink: NSObject, WCSessionDelegate, @unchecked Sendable {
    static let shared = PipGoPhoneLink()

    func activate() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.delegate == nil else { return }
        session.delegate = self
        session.activate()
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}

    /// true or false from the iPhone app; nil when the iPhone is out of reach or its PIP-GO app can't answer within 3 s.
    func isPhonePlaying() async -> Bool? {
        let session = WCSession.default
        guard WCSession.isSupported(), session.activationState == .activated,
              session.isCompanionAppInstalled, session.isReachable else { return nil }
        return await withCheckedContinuation { continuation in
            let once = ResumeOnce(continuation)
            session.sendMessage(["pipgo": "audio"],
                                replyHandler: { reply in once.resume(reply["playing"] as? Bool) },
                                errorHandler: { _ in once.resume(nil) })
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { once.resume(nil) }
        }
    }
}

/// Resumes a continuation exactly once (the reply, the error or the timeout, whichever comes first).
private final class ResumeOnce: @unchecked Sendable {
    private var continuation: CheckedContinuation<Bool?, Never>?
    private let lock = NSLock()
    init(_ continuation: CheckedContinuation<Bool?, Never>) { self.continuation = continuation }
    func resume(_ value: Bool?) {
        lock.lock()
        let pending = continuation
        continuation = nil
        lock.unlock()
        pending?.resume(returning: value)
    }
}
