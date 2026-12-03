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
                    // Compact rows: on 40 mm the caption size pushed the XP figure against the screen edge.
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(line.title).font(.system(size: 12, design: .monospaced))
                                .lineLimit(1).minimumScaleFactor(0.7)
                            Text(line.detail ?? "\(line.count) × \(line.each) XP").font(.system(size: 9, design: .monospaced))
                                .foregroundStyle(PipGoDesignSystem.phosphorDim)
                        }
                        Spacer(minLength: 2)
                        Text("\(line.xp)").font(.system(size: 12, design: .monospaced)).monospacedDigit()
                            .lineLimit(1).fixedSize()
                    }
                    .padding(.trailing, 6)
                    .accessibilityElement(children: .combine)
                }
                PipGoDivider()
                HStack {
                    Text("TOTAL").bold()
                    Spacer()
                    Text("\(level.totalXP) XP").bold().monospacedDigit()
                }
                .font(.system(size: 12, design: .monospaced))
                .padding(.trailing, 6)
                Text("Complete quests (calendar quests too), record field notes, earn perks and fitness achievements; "
                     + "at 8 PM each day's steps add 1 XP per 100. Each level needs 150 XP more than the last.")
                    .font(.system(size: 9)).foregroundStyle(PipGoDesignSystem.phosphorDim)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.system(.caption, design: .monospaced))
        .foregroundStyle(PipGoDesignSystem.phosphor)
    }
}
