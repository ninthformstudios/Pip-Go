import AVFoundation
import SwiftUI
import WatchKit

private enum FieldClip: String, CaseIterable, Identifiable {
    case interval = "field-interval"
    case chime = "terminal-chime"
    var id: Self { self }
    var title: String { self == .interval ? "Field interval" : "Terminal chime" }
}

private final class FieldAudio: NSObject, ObservableObject, AVAudioPlayerDelegate {
    enum State { case idle, playing, paused }
    @Published private(set) var state = State.idle
    @Published private(set) var selected: FieldClip?
    @Published private(set) var message = ""
    private var player: AVAudioPlayer?

    func toggle(_ clip: FieldClip) {
        if selected == clip && state == .playing { pause(); return }
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.ambient)
            try session.setActive(true)
            if selected != clip || player == nil {
                player?.stop()
                guard let url = Bundle.main.url(forResource: clip.rawValue, withExtension: "wav") else {
                    stop(); message = "Audio file unavailable."; return
                }
                let next = try AVAudioPlayer(contentsOf: url)
                next.delegate = self
                next.isMeteringEnabled = true
                player = next
                selected = clip
            }
            guard player?.play() == true else { stop(); message = "Audio output unavailable."; return }
            state = .playing
            message = ""
        } catch {
            stop()
            message = "Playback unavailable. Check your audio output."
        }
    }

    func pause() {
        guard state == .playing else { return }
        player?.pause()
        state = .paused
        releaseSession()
    }

    func stop() {
        player?.stop()
        player = nil
        selected = nil
        state = .idle
        releaseSession()
    }

    private func releaseSession() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        guard player === self.player else { return }
        stop()
        if !flag { message = "Playback was interrupted." }
    }

    func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        guard player === self.player else { return }
        stop()
        message = "Audio file could not be played."
    }

    var level: Double {
        guard let player, state == .playing else { return 0 }
        player.updateMeters()
        return min(1, max(0, pow(10, Double(player.averagePower(forChannel: 0)) / 20) * 5))
    }
}

struct PipGoRadioModule: View {
    let section: String
    @StateObject private var audio = FieldAudio()
    @State private var showingSystemPlayer = false
    /// Media opened from RADIO within the last 30 minutes: STATUS shows the radio animation.
    @AppStorage("pipgo.radio.listeningUntil") private var listeningUntil = 0.0
    @State private var route = ""
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            switch section.uppercased() {
            case "LIBRARY":
                Text("ON WATCH").font(.caption2.bold())
                ForEach(FieldClip.allCases) { clip in clipRow(clip) }
                waveform
                Text(playbackLabel).font(.caption2)
            case "SIGNALS":
                Text("AUDIO OUTPUT").font(.caption2.bold())
                Text(route).font(.caption)
                clipRow(.chime, title: "Test output")
                waveform
                Text(playbackLabel).font(.caption2)
            default:
                waveform
                Button {
                    audio.pause()
                    showingSystemPlayer = true
                    listeningUntil = Date.now.addingTimeInterval(30 * 60).timeIntervalSince1970
                } label: {
                    Label("System Now Playing", systemImage: "playpause.fill")
                        .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                }.buttonStyle(.plain)
                Text("Watch or paired iPhone").font(.caption2)
                if let selected = audio.selected { clipRow(selected) }
            }
            if !audio.message.isEmpty { Text(audio.message).font(.caption2) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { refreshRoute() }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification)) { notice in
            if (notice.userInfo?[AVAudioSessionRouteChangeReasonKey] as? NSNumber)?.uintValue ==
                AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue { audio.pause() }
            refreshRoute()
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { notice in
            if (notice.userInfo?[AVAudioSessionInterruptionTypeKey] as? NSNumber)?.uintValue ==
                AVAudioSession.InterruptionType.began.rawValue { audio.pause() }
        }
        .onChange(of: phase) { _, next in if next != .active { audio.pause() } }
        .onDisappear { if audio.selected != nil { audio.stop() } }
        .fullScreenCover(isPresented: $showingSystemPlayer) { PipGoSheet { NowPlayingView() } }
    }

    private var playbackLabel: String {
        guard let clip = audio.selected else { return "IDLE" }
        return (audio.state == .playing ? "PLAYING · " : "PAUSED · ") + clip.title
    }

    private func refreshRoute() {
        let ports = AVAudioSession.sharedInstance().currentRoute.outputs.map(\.portName)
        route = ports.isEmpty ? "No active output reported" : ports.joined(separator: ", ")
    }

    private func clipRow(_ clip: FieldClip, title: String? = nil) -> some View {
        let selected = audio.selected == clip
        return Button {
            audio.toggle(clip); refreshRoute()
            if audio.state == .playing { listeningUntil = Date.now.addingTimeInterval(30 * 60).timeIntervalSince1970 }
        } label: {
            HStack {
                Text(title ?? clip.title)
                Spacer()
                Image(systemName: selected && audio.state == .playing ? "pause.fill" : "play.fill")
            }
            .padding(.horizontal, 3)
            .frame(maxWidth: .infinity, minHeight: 28)
            .foregroundStyle(selected ? PipGoDesignSystem.screen : PipGoDesignSystem.phosphor)
            .background(selected ? PipGoDesignSystem.phosphor : .clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(selected && audio.state == .playing ? "Pause audio" : "Play audio")
    }

    private var waveform: some View {
        let animate = audio.state == .playing && phase == .active && !reduced
        return TimelineView(.animation(minimumInterval: 0.15, paused: !animate)) { tick in
            Canvas { context, size in
                let w = size.width, h = size.height
                var grid = Path()
                for i in 0...12 {
                    let x = w * CGFloat(i) / 12
                    grid.move(to: CGPoint(x: x, y: h - 3))
                    grid.addLine(to: CGPoint(x: x, y: h))
                }
                grid.move(to: CGPoint(x: 0, y: h - 1))
                grid.addLine(to: CGPoint(x: w, y: h - 1))
                context.stroke(grid, with: .color(PipGoDesignSystem.phosphorDim), lineWidth: 1)
                // A stylized carrier follows the local player's meter. Other apps expose no samples here.
                let amplitude = reduced ? (audio.state == .playing ? 0.35 : 0) : audio.level
                let offset = animate ? tick.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1) * 2 * .pi : 0
                var trace = Path()
                for i in 0...60 {
                    let fraction = Double(i) / 60
                    let y = h * (0.47 - 0.4 * amplitude * sin(10 * .pi * fraction + offset))
                    let point = CGPoint(x: w * fraction, y: y)
                    if i == 0 { trace.move(to: point) } else { trace.addLine(to: point) }
                }
                context.stroke(trace, with: .color(PipGoDesignSystem.phosphor), lineWidth: 1.5)
            }
        }.frame(height: 35).accessibilityHidden(true)
    }
}
