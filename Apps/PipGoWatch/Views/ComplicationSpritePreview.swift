#if DEBUG
import SwiftUI

/// Test builds (`-pipgo-complication-preview`): the complication sprites drawn the way the complication draws them
/// (the rectangles from Sources/PipGoCore/ComplicationSprites.swift filled as one path): a row at circular-slot size
/// in phosphor green, a row in a tinted face's blue, and two at X-Large size. STAT is left out: it is the Vault Boy
/// sprite, which the screenshots never show.
struct ComplicationSpritePreview: View {
    private let shown: [ComplicationSprite] = [.terminal, .inv, .data, .map, .radio]
    private let green = Color(red: 0.639, green: 1, blue: 0.675)
    private let blue = Color(red: 0.45, green: 0.7, blue: 1)

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 6) {
                row(green)
                row(blue)
                HStack(spacing: 8) {
                    sprite(.terminal, size: 72, colour: green)
                    sprite(.radio, size: 72, colour: blue)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Complication sprites")
        .accessibilityValue(shown.map { "\($0.rawValue) \($0.cells.count)" }.joined(separator: ", "))
        .accessibilityIdentifier("pipgo.complication.preview")
    }

    private func row(_ colour: Color) -> some View {
        HStack(spacing: 2) {
            ForEach(shown, id: \.self) { sprite($0, size: 30, colour: colour) }
        }
    }

    private func sprite(_ sprite: ComplicationSprite, size: CGFloat, colour: Color) -> some View {
        Path { $0.addRects(sprite.rects(in: CGRect(x: 0, y: 0, width: size, height: size))) }
            .fill(colour)
            .frame(width: size, height: size)
    }
}
#endif
