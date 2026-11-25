import SwiftUI
import UserNotifications

@MainActor
private final class CountdownController: ObservableObject {
    static let shared = CountdownController()
    private let key = "pipgo.countdown.session.v1"
    private let center = UNUserNotificationCenter.current()
    @Published private(set) var session: FieldCountdown?
    @Published private(set) var message = ""

    private init() {
        if let data = UserDefaults.standard.data(forKey: key) {
            session = try? JSONDecoder().decode(FieldCountdown.self, from: data)
        }
    }

    func start(seconds: Int, alert: Bool) {
        cancel()
        let run = FieldCountdown(seconds: seconds)
        guard let data = try? JSONEncoder().encode(run) else {
            message = "Could not save timer."
            return
        }
        UserDefaults.standard.set(data, forKey: key)
        session = run
        if alert {
            Task { await scheduleAlert(for: run) }
        }
    }

    func cancel() {
        if let id = session?.id.uuidString {
            center.removePendingNotificationRequests(withIdentifiers: [id])
            center.removeDeliveredNotifications(withIdentifiers: [id])
        }
        UserDefaults.standard.removeObject(forKey: key)
        session = nil
        message = ""
    }

    private func scheduleAlert(for run: FieldCountdown) async {
        do {
            let allowed = try await center.requestAuthorization(options: [.alert, .sound])
            guard session?.id == run.id else { return }
            guard allowed else { message = "Timer active. Notification access is off."; return }
            let interval = run.deadline.timeIntervalSinceNow
            guard interval > 0 else { return }
            let content = UNMutableNotificationContent()
            content.title = "PIP-GO timer"
            content.body = "Countdown complete."
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, interval), repeats: false)
            let id = run.id.uuidString
            try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            if session?.id != run.id {
                center.removePendingNotificationRequests(withIdentifiers: [id])
            }
        } catch {
            if session?.id == run.id { message = "Timer active. Completion alert unavailable." }
        }
    }
}

struct FieldCountdownView: View {
    @ObservedObject private var controller = CountdownController.shared
    @AppStorage("pipgo.countdown.minutes") private var minutes = 5
    @AppStorage("pipgo.countdown.seconds") private var seconds = 0
    @AppStorage("pipgo.countdown.alert") private var alert = false

    var body: some View {
        ScrollView {
            PipGoDetailPanel(title: "COUNTDOWN") {
                if let run = controller.session {
                    TimelineView(.periodic(from: .now, by: 1)) { tick in
                        let remaining = run.remaining(at: tick.date)
                        VStack(alignment: .leading) {
                            Text(FieldTime.duration(remaining)).font(TerminalRole.title.font).monospacedDigit()
                            if remaining == 0 { Text("COMPLETE").font(TerminalRole.label.font) }
                            PipGoSelectionRow(title: remaining == 0 ? "Clear" : "Cancel timer") {
                                controller.cancel()
                            }
                        }
                    }
                } else {
                    Picker("Minutes", selection: $minutes) {
                        ForEach(0..<121) { Text(String($0)).tag($0) }
                    }
                    Picker("Seconds", selection: $seconds) {
                        ForEach(0..<60) { Text(String($0)).tag($0) }
                    }
                    Toggle("Completion alert", isOn: $alert)
                    PipGoSelectionRow(title: "Start timer", selected: true) {
                        controller.start(seconds: minutes * 60 + seconds, alert: alert)
                    }.disabled(minutes == 0 && seconds == 0)
                }
                if !controller.message.isEmpty {
                    Text(controller.message).font(TerminalRole.caption.font)
                }
            }
        }
    }
}
