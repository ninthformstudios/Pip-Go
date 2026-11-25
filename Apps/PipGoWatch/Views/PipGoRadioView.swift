import SwiftUI

struct PipGoRadioView: View {
    let decision: PipGoAnimationDecision
    @State private var isPlaying = false
    @State private var stationIndex = 0

    private let stations = ["LOCAL 88.5", "CLASSICAL 91.3", "ARCHIVE 101.1"]

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 6) {
                PipGoCharacterView(decision: decision)
                    .frame(width: 55)
                VStack(alignment: .leading, spacing: 2) {
                    Text("NOW TUNING")
                        .font(PipGoDesignSystem.terminalFont(6, weight: .bold))
                        .foregroundStyle(PipGoDesignSystem.phosphorDim)
                    Text(stations[stationIndex])
                        .font(PipGoDesignSystem.terminalFont(9, weight: .bold))
                        .foregroundStyle(PipGoDesignSystem.phosphorBright)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(isPlaying ? "SIMULATED PLAY" : "STANDBY")
                        .font(PipGoDesignSystem.terminalFont(7, weight: .semibold))
                        .foregroundStyle(isPlaying ? PipGoDesignSystem.phosphor : PipGoDesignSystem.warning)
                }
            }
            .frame(maxWidth: .infinity)
            .pipGoPanel(highlighted: isPlaying)

            HStack(spacing: 4) {
                Button {
                    stationIndex = (stationIndex + stations.count - 1) % stations.count
                } label: {
                    Image(systemName: "backward.end.fill").frame(maxWidth: .infinity)
                }
                Button {
                    isPlaying.toggle()
                } label: {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill").frame(maxWidth: .infinity)
                }
                Button {
                    stationIndex = (stationIndex + 1) % stations.count
                } label: {
                    Image(systemName: "forward.end.fill").frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.bordered)
            .tint(PipGoDesignSystem.phosphor)

            Text("AUDIO MOCK · NO SPOTIFY OR MEDIA SESSION")
                .font(PipGoDesignSystem.terminalFont(6, weight: .semibold))
                .foregroundStyle(PipGoDesignSystem.warning)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
        }
    }
}
