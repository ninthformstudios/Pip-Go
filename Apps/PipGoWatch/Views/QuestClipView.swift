import SwiftUI

/// The clip assigned to a quest, drawn beside its title. Resolution: explicit file > category slot > neutral slot,
/// with a stable pick (by quest id) when the slot has several clips. Reduce Motion shows the still frame.
struct QuestClipView: View {
    let quest: FieldQuest
    var height: CGFloat = 52
    @Environment(\.accessibilityReduceMotion) private var reduced
    private var standIn: Bool { ProcessInfo.processInfo.arguments.contains("-pipgo-test-figure") }

    static func variant(for quest: FieldQuest) -> PipGoOwnerArt.Variant? {
        let catalog = OwnerArtCatalog.shared
        let slot = quest.art ?? PipGoQuestArt.automaticSlot(title: quest.title, objective: quest.objective)
        if slot.hasPrefix("clip:") {
            let file = String(slot.dropFirst(5))
            if let v = catalog.slots.values.joined().first(where: { $0.source == file }) { return v }
        }
        for candidate in [slot, "quest.neutral"] {
            let list = catalog.variants(candidate)
            if !list.isEmpty { return list[PipGoQuestArt.index(for: quest.id, count: list.count)] }
        }
        return nil
    }

    var body: some View {
        let v = Self.variant(for: quest)
        TimelineView(.animation(minimumInterval: max(0.04, v?.interval ?? 0.15), paused: reduced)) { frame in
            Group {
                if standIn {
                    let frames = max(v?.frames ?? 8, 1), interval = v?.interval ?? 0.15
                    TestDummyFigure(phase: reduced ? 0.5 : Double(PipGoFrameClock.index(at: frame.date, interval: interval, count: frames)) / Double(frames),
                                    celebrating: true, label: (v?.source ?? "neutral").replacingOccurrences(of: ".gif", with: ""))
                } else if let v {
                    OwnerClipFrame(name: v.frameName(at: frame.date, playing: !reduced), variant: v,
                                   width: height * 0.8, height: height)
                } else {
                    Image(systemName: "figure.walk").resizable().scaledToFit().padding(10)
                }
            }
            .frame(width: height * 0.8, height: height)
        }
        .accessibilityHidden(true)
        .accessibilityIdentifier("pipgo.quest.clip")
    }
}

/// One frame of an owner clip at full `height`, cropped to `width` around Vault Boy, so he is the same size in a
/// narrow preview as on STATUS instead of the whole scene shrinking to fit.
struct OwnerClipFrame: View {
    let name: String
    let variant: PipGoOwnerArt.Variant
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        Image(name).resizable().interpolation(.high).antialiased(true)
            .ownerArtTint(variant)
            .frame(width: height * CGFloat(variant.canvasAspect), height: height)
            .offset(x: CGFloat(variant.cropOffset(width: Double(width), height: Double(height))))
            .frame(width: width, height: height, alignment: .leading)
            .clipped()
    }
}

extension View {
    /// Imported clips are stored white-and-black ("mono") and take the theme colour here, as the walk frames do:
    /// green on the Fallout 4 scheme, amber on New Vegas. White leaves older pre-tinted frames unchanged.
    func ownerArtTint(_ variant: PipGoOwnerArt.Variant) -> some View {
        colorMultiply(variant.mono == true ? PipGoDesignSystem.phosphor : .white)
    }
}
