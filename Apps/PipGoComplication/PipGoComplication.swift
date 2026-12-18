import SwiftUI
import WidgetKit

/// Watch-face complications. Each one is a single tap target that opens PIP-GO through a `pipgo://` link.
/// The face keeps rendering the time; the complication only carries the PIP-GO entry point.
struct PipGoEntry: TimelineEntry {
    let date: Date
}

struct PipGoProvider: TimelineProvider {
    func placeholder(in context: Context) -> PipGoEntry { PipGoEntry(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (PipGoEntry) -> Void) { completion(PipGoEntry(date: .now)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<PipGoEntry>) -> Void) {
        // Static content: one entry, refreshed rarely. No battery cost beyond the system minimum.
        completion(Timeline(entries: [PipGoEntry(date: .now)], policy: .after(.now.addingTimeInterval(6 * 3600))))
    }
}

private let phosphor = Color(red: 0, green: 231 / 255, blue: 0)   // #00E700, as in the app
private let bright = Color(red: 0.639, green: 1, blue: 0.675)

struct PipGoComplicationView: View {
    @Environment(\.widgetFamily) private var family
    let title: String
    let detail: String
    let symbol: String          // SF Symbol, for the one-line inline slot only
    let art: ComplicationSprite // the owner's sprite as vector data (Sources/PipGoCore/ComplicationSprites.swift)
    let link: PipGoDeepLink

    var body: some View {
        content
            .widgetURL(link.url)
            .containerBackground(for: .widget) { Color.black }
            .accessibilityLabel("Open PIP-GO " + detail)
    }

    /// The sprite as a filled vector shape, always scaled to fit its slot. Not an image: on the owner's watch (X-Large
    /// face, tinted) the image was drawn as a grey square (0.9.2), then not at all (0.9.3 masked, 0.9.4), while the
    /// disc behind it, a shape, always drew. A shape needs no asset lookup and is never swapped for a placeholder box;
    /// on tinted faces it takes the face's accent colour.
    private var sprite: some View {
        ComplicationSpriteShape(sprite: art)
            .fill(bright)
            .aspectRatio(1, contentMode: .fit)
            .widgetAccentable()
            .unredacted()
    }

    @ViewBuilder private var content: some View {
        switch family {
        case .accessoryCircular:
            // The sprite alone, no backing disc (owner's choice). 78% of the slot: with the art's own 6% margin its
            // corners stay inside the circle, so nothing is cut off on round faces.
            GeometryReader { space in
                sprite.padding(min(space.size.width, space.size.height) * 0.11)
                    .frame(width: space.size.width, height: space.size.height)
            }
        case .accessoryCorner:
            sprite.padding(2)
                .widgetLabel { Text("PIP-GO " + title) }
        case .accessoryInline:
            Label("PIP-GO " + title, systemImage: symbol)
        default:
            HStack(spacing: 6) {
                sprite.frame(maxHeight: .infinity)          // a square, the slot's full height
                VStack(alignment: .leading, spacing: 0) {
                    Text("PIP-GO").font(.system(size: 14, weight: .heavy, design: .monospaced)).foregroundStyle(bright)
                    Text(title).font(.system(size: 13, weight: .bold).width(.condensed)).foregroundStyle(phosphor)
                    Text(detail).font(.system(size: 11)).foregroundStyle(phosphor)
                }
                .lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 0)
            }
        }
    }
}

/// A sprite's rectangles filled as one shape (one fill, so neighbouring rectangles join without seams).
struct ComplicationSpriteShape: Shape {
    let sprite: ComplicationSprite
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addRects(sprite.rects(in: rect))
        return path
    }
}

private let families: [WidgetFamily] = [.accessoryCircular, .accessoryCorner, .accessoryRectangular, .accessoryInline]

private func configuration(kind: String, name: String, description: String, title: String, detail: String,
                           symbol: String, art: ComplicationSprite, link: PipGoDeepLink) -> some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: PipGoProvider()) { _ in
        PipGoComplicationView(title: title, detail: detail, symbol: symbol, art: art, link: link)
    }
    .configurationDisplayName(name)
    .description(description)
    .supportedFamilies(families)
}

struct PipGoTerminalWidget: Widget {
    var body: some WidgetConfiguration {
        configuration(kind: "pipgo.terminal", name: "PIP-GO", description: "Open the terminal where you left it.",
                      title: "TERMINAL", detail: "Resume", symbol: "waveform.path.ecg", art: .terminal,
                      link: PipGoDeepLink())
    }
}
struct PipGoStatWidget: Widget {
    var body: some WidgetConfiguration {
        configuration(kind: "pipgo.stat", name: "PIP-GO STAT", description: "Open STAT › STATUS.",
                      title: "STAT", detail: "Status", symbol: "figure.walk", art: .stat,
                      link: PipGoDeepLink(tab: .stat, section: "STATUS"))
    }
}
struct PipGoInvWidget: Widget {
    var body: some WidgetConfiguration {
        configuration(kind: "pipgo.inv", name: "PIP-GO INV", description: "Open the watch-app inventory.",
                      title: "INV", detail: "Apps", symbol: "square.grid.3x3.fill", art: .inv,
                      link: PipGoDeepLink(tab: .inv, section: "TOOLS"))
    }
}
struct PipGoDataWidget: Widget {
    var body: some WidgetConfiguration {
        configuration(kind: "pipgo.data", name: "PIP-GO DATA", description: "Open quests and the field journal.",
                      title: "DATA", detail: "Quests", symbol: "list.bullet.clipboard", art: .data,
                      link: PipGoDeepLink(tab: .data, section: "QUESTS"))
    }
}
struct PipGoMapWidget: Widget {
    var body: some WidgetConfiguration {
        configuration(kind: "pipgo.map", name: "PIP-GO MAP", description: "Open the local map.",
                      title: "MAP", detail: "Local", symbol: "map.fill", art: .map,
                      link: PipGoDeepLink(tab: .map, section: "LOCAL"))
    }
}
struct PipGoRadioWidget: Widget {
    var body: some WidgetConfiguration {
        configuration(kind: "pipgo.radio", name: "PIP-GO RADIO", description: "Open now playing.",
                      title: "RADIO", detail: "Now playing", symbol: "antenna.radiowaves.left.and.right", art: .radio,
                      link: PipGoDeepLink(tab: .radio, section: "NOW PLAYING"))
    }
}

@main
struct PipGoComplications: WidgetBundle {
    var body: some Widget {
        PipGoTerminalWidget()
        PipGoStatWidget()
        PipGoInvWidget()
        PipGoDataWidget()
        PipGoMapWidget()
        PipGoRadioWidget()
    }
}
