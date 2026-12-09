import AVFoundation
import SwiftUI
import WatchConnectivity

/// Minimal iPhone container. It carries the PIP-GO watch app inside an .ipa so a Windows signing tool (free Apple
/// Account) can install it on the paired Apple Watch, and tells the watch's RADIO whether this iPhone is playing audio.
@main
struct PipGoCompanionApp: App {
    init() { CompanionLink.shared.activate() }

    var body: some Scene {
        WindowGroup { CompanionView() }
    }
}

struct CompanionView: View {
    private let phosphor = Color(red: 0.094, green: 0.933, blue: 0.208)
    private let bright = Color(red: 0.639, green: 1, blue: 0.675)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("PIP-GO").font(.system(size: 40, weight: .heavy, design: .monospaced)).foregroundStyle(bright)
                Text("This iPhone app carries PIP-GO to your Apple Watch.").font(.headline)
                Text("Keep it installed: the watch's RADIO screen asks it whether this iPhone is playing audio.")
                    .font(.subheadline)
                step("1", "Open the Watch app on this iPhone › My Watch › scroll to PIP-GO. If it shows INSTALL, tap it.")
                step("2", "On the watch, enable Settings › Privacy & Security › Developer Mode if asked, then open PIP-GO.")
                step("3", "Touch and hold your watch face › Edit › Complications › choose PIP-GO for one-tap access.")
                step("4", "Settings › General › Return to Clock › PIP-GO › turn on Return to App.")
                Text("Free Apple Account signing lasts 7 days. Re-sign from your PC to keep using it.")
                    .font(.footnote).foregroundStyle(phosphor.opacity(0.8))
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(phosphor)
        .background(Color(red: 0.024, green: 0.063, blue: 0.031).ignoresSafeArea())
    }

    private func step(_ n: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(n).font(.system(.title3, design: .monospaced).bold()).foregroundStyle(bright)
            Text(text)
        }
    }
}

/// Answers the watch's RADIO screen: is any app on this iPhone playing audio (Music, Spotify, Podcasts, …)?
/// The watch asks every 2 s while RADIO is open; iOS wakes this app in the background to answer.
final class CompanionLink: NSObject, WCSessionDelegate, @unchecked Sendable {
    static let shared = CompanionLink()

    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any],
                 replyHandler: @escaping ([String: Any]) -> Void) {
        guard message["pipgo"] as? String == "audio" else { replyHandler([:]); return }
        let audio = AVAudioSession.sharedInstance()
        replyHandler(["playing": audio.isOtherAudioPlaying || audio.secondaryAudioShouldBeSilencedHint])
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }   // the wearer switched watches
}
