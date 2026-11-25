import SwiftUI

struct PipGoMapView: View {
    let decision: PipGoAnimationDecision

    var body: some View {
        VStack(spacing: 3) {
            ZStack {
                Canvas { context, size in
                    var grid = Path()
                    stride(from: CGFloat(0), through: size.width, by: 14).forEach { x in
                        grid.move(to: CGPoint(x: x, y: 0))
                        grid.addLine(to: CGPoint(x: x, y: size.height))
                    }
                    stride(from: CGFloat(0), through: size.height, by: 14).forEach { y in
                        grid.move(to: CGPoint(x: 0, y: y))
                        grid.addLine(to: CGPoint(x: size.width, y: y))
                    }
                    context.stroke(grid, with: .color(PipGoDesignSystem.phosphorDim.opacity(0.35)), lineWidth: 0.5)

                    var route = Path()
                    route.move(to: CGPoint(x: 12, y: size.height - 12))
                    route.addCurve(
                        to: CGPoint(x: size.width - 16, y: 15),
                        control1: CGPoint(x: size.width * 0.40, y: size.height * 0.80),
                        control2: CGPoint(x: size.width * 0.55, y: size.height * 0.20)
                    )
                    context.stroke(route, with: .color(PipGoDesignSystem.phosphor), style: StrokeStyle(lineWidth: 2, dash: [3, 2]))
                }

                HStack {
                    Spacer()
                    PipGoCharacterView(decision: decision)
                        .frame(width: 54)
                }
            }
            .frame(maxHeight: .infinity)
            .pipGoPanel(highlighted: true)

            HStack {
                Text("RANGE 0.8 KM")
                Spacer()
                Text("BEARING 041°")
            }
            .font(PipGoDesignSystem.terminalFont(6, weight: .semibold))
            .foregroundStyle(PipGoDesignSystem.phosphor)

            Text("OFFLINE MOCK · LOCATION NOT ACCESSED")
                .font(PipGoDesignSystem.terminalFont(6, weight: .semibold))
                .foregroundStyle(PipGoDesignSystem.warning)
        }
    }
}
