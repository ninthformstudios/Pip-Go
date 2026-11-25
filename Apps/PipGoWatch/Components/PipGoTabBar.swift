import SwiftUI

/// One continuous baseline, lifted over the current label as on the Mark IV.
struct PipGoTabBar: View {
    let selection: PipGoTab
    let onSelect: (PipGoTab) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(PipGoTab.allCases) { tab in
                let active = tab == selection
                Button { onSelect(tab) } label: {
                    Text(tab.title).font(.system(size: 11, weight: .bold).width(.condensed))
                        .lineLimit(1).minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity, minHeight: 25)
                        .foregroundStyle(active ? PipGoDesignSystem.phosphorBright : PipGoDesignSystem.phosphor)
                        .background { Canvas { ctx, size in
                            let y = size.height - 2
                            var rail = Path()
                            rail.move(to: CGPoint(x: 0, y: y))
                            if active {
                                rail.addLine(to: CGPoint(x: 1, y: y))
                                rail.addLine(to: CGPoint(x: 1, y: 3))
                                rail.addLine(to: CGPoint(x: size.width - 1, y: 3))
                                rail.addLine(to: CGPoint(x: size.width - 1, y: y))
                            }
                            rail.addLine(to: CGPoint(x: size.width, y: y))
                            ctx.stroke(rail, with: .color(PipGoDesignSystem.phosphor), lineWidth: 1)
                        } }
                        .contentShape(Rectangle())
                }.buttonStyle(.plain)
                .accessibilityLabel(tab.accessibilityTitle)
                .accessibilityIdentifier("pipgo.tab." + tab.title)
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }.accessibilityElement(children: .contain)
    }
}
