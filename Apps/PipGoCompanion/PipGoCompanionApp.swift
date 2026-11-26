import SwiftUI

/// Minimal iPhone container. Its only job is to carry the PIP-GO watch app inside an .ipa so a
/// Windows signing tool (free Apple Account) can install it on the paired Apple Watch.
@main
struct PipGoCompanionApp: App {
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
                Text("This iPhone app only carries PIP-GO to your Apple Watch.").font(.headline)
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
