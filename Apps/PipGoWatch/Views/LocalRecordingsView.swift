import AVFoundation
import SwiftUI

private struct RecordedMemo: Identifiable {
    let id: URL
    let date: Date
}

@MainActor
private final class MemoDeck: NSObject, ObservableObject, AVAudioPlayerDelegate, AVAudioRecorderDelegate {
    @Published private(set) var files: [RecordedMemo] = []
    @Published private(set) var recording = false
    @Published private(set) var playing: URL?
    @Published private(set) var requesting = false
    @Published private(set) var message = ""
    private var generation = UUID()
    private var recorder: AVAudioRecorder?
    private var player: AVAudioPlayer?

    private func folder() throws -> URL {
        let url = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                              appropriateFor: nil, create: true)
            .appendingPathComponent("Recordings", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true,
                                               attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
        return url
    }

    func refresh() {
        do {
            let urls = try FileManager.default.contentsOfDirectory(at: folder(), includingPropertiesForKeys: [.creationDateKey],
                                                                   options: [.skipsHiddenFiles])
            files = try urls.filter { $0.pathExtension == "m4a" && $0 != recorder?.url }.map {
                RecordedMemo(id: $0, date: try $0.resourceValues(forKeys: [.creationDateKey]).creationDate ?? .distantPast)
            }.sorted { $0.date > $1.date }
        } catch { message = "Could not read saved recordings." }
    }

    func begin() async {
        guard !requesting, !recording else { return }
        stop()
        let token = UUID()
        generation = token
        requesting = true
        let allowed = await AVAudioApplication.requestRecordPermission()
        guard generation == token else { return }
        requesting = false
        guard allowed else { message = "Microphone access is off."; return }
        var output: URL?
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record)
            try session.setActive(true)
            let url = try folder().appendingPathComponent(UUID().uuidString).appendingPathExtension("m4a")
            output = url
            let recorder = try AVAudioRecorder(url: url, settings: [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 22050,
                AVNumberOfChannelsKey: 1,
                AVEncoderBitRateKey: 32000
            ])
            recorder.delegate = self
            guard recorder.record() else { throw CocoaError(.fileWriteUnknown) }
            self.recorder = recorder
            recording = true
            message = "Recording on this watch"
        } catch {
            if let output { try? FileManager.default.removeItem(at: output) }
            releaseSession()
            message = "Microphone unavailable. Check audio access and available storage."
        }
    }

    func stop() {
        generation = UUID()
        requesting = false
        let usedSession = recorder != nil || player != nil
        if let recorder {
            recorder.stop()
            self.recorder = nil
            recording = false
            message = "Saved on this watch."
            refresh()
        }
        player?.stop()
        player = nil
        playing = nil
        if usedSession { releaseSession() }
    }

    func play(_ memo: RecordedMemo) {
        let wasPlaying = playing == memo.id
        stop()
        guard !wasPlaying else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback)
            try session.setActive(true)
            let next = try AVAudioPlayer(contentsOf: memo.id)
            next.delegate = self
            guard next.play() else { throw CocoaError(.fileReadUnknown) }
            player = next
            playing = memo.id
            message = "Playing"
        } catch {
            releaseSession()
            message = "Unable to play this recording. Check the audio output."
        }
    }

    func remove(_ memo: RecordedMemo) {
        guard files.contains(where: { $0.id == memo.id }) else { return }
        if playing == memo.id { stop() }
        do {
            try FileManager.default.removeItem(at: memo.id)
            message = "Recording removed."
            refresh()
        } catch { message = "Could not remove this recording." }
    }

    private func releaseSession() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            guard self.player === player else { return }
            self.stop()
            self.message = flag ? "" : "Playback interrupted."
        }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        Task { @MainActor in
            guard self.player === player else { return }
            self.stop(); self.message = "The recording could not be decoded."
        }
    }

    nonisolated func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        Task { @MainActor in
            guard self.recorder === recorder else { return }
            self.recorder = nil
            self.recording = false
            self.releaseSession()
            self.refresh()
            self.message = flag ? "Saved on this watch." : "Recording interrupted. Check the saved file."
        }
    }

    nonisolated func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: Error?) {
        Task { @MainActor in
            guard self.recorder === recorder else { return }
            self.stop(); self.message = "Recording interrupted. Check available storage."
        }
    }
}

struct LocalRecordingsView: View {
    @StateObject private var deck = MemoDeck()
    @State private var pendingRemoval: RecordedMemo?
    @Environment(\.scenePhase) private var phase

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            PipGoSelectionRow(title: deck.recording ? "Stop and save" : "Record memo", selected: deck.recording) {
                if deck.recording { deck.stop() } else { Task { await deck.begin() } }
            }.disabled(deck.requesting)
            if !deck.message.isEmpty { Text(deck.message).font(.caption2) }
            if deck.files.isEmpty { Text("No saved recordings.").font(.caption2) }
            ForEach(deck.files) { file in
                let title = file.date.formatted(date: .abbreviated, time: .shortened)
                HStack {
                    PipGoSelectionRow(title: title, value: deck.playing == file.id ? "■" : "▷") { deck.play(file) }
                        .disabled(deck.recording || deck.requesting)
                        .accessibilityLabel((deck.playing == file.id ? "Stop " : "Play ") + title)
                    Button { pendingRemoval = file } label: { Image(systemName: "trash") }
                        .buttonStyle(.plain).accessibilityLabel("Delete " + title)
                }
                PipGoDivider()
            }
        }
        .onAppear(perform: deck.refresh)
        .onChange(of: phase) { _, next in
            if next == .background || (next == .inactive && (deck.recording || deck.playing != nil)) { deck.stop() }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { notification in
            if (notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? NSNumber)?.uintValue ==
                AVAudioSession.InterruptionType.began.rawValue { deck.stop() }
        }
        .onDisappear(perform: deck.stop)
        .alert("Delete this recording?", isPresented: Binding(get: { pendingRemoval != nil }, set: { if !$0 { pendingRemoval = nil } }),
               presenting: pendingRemoval) { file in
            Button("Delete", role: .destructive) { deck.remove(file) }
            Button("Cancel", role: .cancel) {}
        }
    }
}
