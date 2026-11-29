import SwiftUI

/// STATUS › LVL: the level, progress to the next one, and where the XP came from.
struct LevelSheet: View {
    let xp: PipGoXP

    var body: some View {
        let level = xp.level
        ScrollView {
            VStack(alignment: .leading, spacing: 3) {
                Text("LEVEL \(level.level)").font(TerminalRole.header.font)
                    .accessibilityIdentifier("pipgo.level.title")
                PipGoProgressBar(value: level.fraction)
                Text("\(level.intoLevel) / \(level.span) XP")
                    .font(TerminalRole.label.font).monospacedDigit()
                    .accessibilityIdentifier("pipgo.level.progress")
                Text(level.level < PipGoLevel.maxLevel ? "\(level.toNext) XP to LVL \(level.level + 1)" : "Top level")
                    .font(.caption2).foregroundStyle(PipGoDesignSystem.phosphorDim)
                PipGoDivider()
                ForEach(xp.lines, id: \.title) { line in
                    HStack(spacing: 2) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(line.title).lineLimit(1).minimumScaleFactor(0.75)
                            Text("\(line.count) × \(line.each) XP").font(.system(size: 9))
                                .foregroundStyle(PipGoDesignSystem.phosphorDim)
                        }
                        Spacer(minLength: 2)
                        Text("\(line.count * line.each)").monospacedDigit()
                    }
                    .accessibilityElement(children: .combine)
                }
                PipGoDivider()
                HStack {
                    Text("TOTAL").bold()
                    Spacer()
                    Text("\(level.totalXP) XP").bold().monospacedDigit()
                }
                Text("Complete quests (calendar quests too), record field notes, earn perks and fitness achievements. "
                     + "Each level needs 150 XP more than the last.")
                    .font(.system(size: 9)).foregroundStyle(PipGoDesignSystem.phosphorDim)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.system(.caption, design: .monospaced))
        .foregroundStyle(PipGoDesignSystem.phosphor)
    }
}
