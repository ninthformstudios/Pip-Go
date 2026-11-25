import SwiftUI

struct PipGoCharacterView: View {
    let decision: PipGoAnimationDecision

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var animatedPhase = false

    private var shouldAnimate: Bool {
        !reduceMotion && decision.intensity != .staticFrame
    }

    private var travel: CGFloat {
        decision.intensity == .full ? 4 : 1.5
    }

    private var rotation: Double {
        switch decision.animation {
        case .running, .walking, .cycling: animatedPhase ? 5 : -5
        case .radioTuning: animatedPhase ? 3 : -3
        case .lowBatteryWarning: animatedPhase ? 1 : -1
        default: 0
        }
    }

    var body: some View {
        VStack(spacing: 1) {
            Canvas { context, size in
                let color = decision.animation == .lowBatteryWarning
                    ? PipGoDesignSystem.warning
                    : PipGoDesignSystem.phosphor
                let centerX = size.width / 2
                let head = CGRect(x: centerX - 5, y: 2, width: 10, height: 10)
                context.fill(Path(ellipseIn: head), with: .color(color))

                var figure = Path()
                figure.move(to: CGPoint(x: centerX, y: 12))
                figure.addLine(to: CGPoint(x: centerX, y: 31))
                figure.move(to: CGPoint(x: centerX, y: 17))
                figure.addLine(to: CGPoint(x: centerX - 9, y: 24))
                figure.move(to: CGPoint(x: centerX, y: 17))
                figure.addLine(to: CGPoint(x: centerX + 9, y: 22))
                figure.move(to: CGPoint(x: centerX, y: 31))
                figure.addLine(to: CGPoint(x: centerX - 7, y: 42))
                figure.move(to: CGPoint(x: centerX, y: 31))
                figure.addLine(to: CGPoint(x: centerX + 8, y: 42))
                context.stroke(figure, with: .color(color), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))

                if decision.animation == .clipboard {
                    let clipboard = CGRect(x: centerX + 6, y: 18, width: 8, height: 11)
                    var clipboardPath = Path()
                    clipboardPath.addRect(clipboard)
                    context.stroke(clipboardPath, with: .color(color), lineWidth: 1)
                }
                if decision.animation == .mapReading {
                    var map = Path()
                    map.move(to: CGPoint(x: centerX - 12, y: 20))
                    map.addLine(to: CGPoint(x: centerX - 2, y: 17))
                    map.addLine(to: CGPoint(x: centerX + 8, y: 21))
                    context.stroke(map, with: .color(color), lineWidth: 1)
                }
            }
            .frame(height: 44)
            .offset(y: shouldAnimate && animatedPhase ? -travel : 0)
            .rotationEffect(.degrees(shouldAnimate ? rotation : 0))

            Text(animationLabel)
                .font(PipGoDesignSystem.terminalFont(6, weight: .medium))
                .foregroundStyle(PipGoDesignSystem.phosphorDim)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .onAppear(perform: updateAnimation)
        .onChange(of: decision.intensity) { _, _ in updateAnimation() }
        .onChange(of: decision.animation) { _, _ in updateAnimation() }
        .onChange(of: reduceMotion) { _, _ in updateAnimation() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Original PIP-GO scout animation: \(animationLabel)")
    }

    private var animationLabel: String {
        decision.animation.rawValue
            .replacingOccurrences(of: "([a-z])([A-Z])", with: "$1 $2", options: .regularExpression)
            .uppercased()
    }

    private func updateAnimation() {
        animatedPhase = false
        guard shouldAnimate else { return }
        let duration = decision.intensity == .full ? 0.45 : 1.3
        withAnimation(.easeInOut(duration: duration).repeatForever(autoreverses: true)) {
            animatedPhase = true
        }
    }
}
