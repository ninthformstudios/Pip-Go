import SwiftUI

enum TerminalRole {
    case title, header, label, body, value, caption, footer

    var font: Font {
        switch self {
        case .title: .system(.title, weight: .heavy).width(.condensed)
        case .header: .system(.headline, weight: .bold).width(.condensed)
        case .label: .system(.footnote, weight: .bold).width(.condensed)
        case .body: .system(.body).width(.condensed)
        case .value: .system(.body, design: .monospaced, weight: .medium)
        case .caption: .system(.caption2).width(.condensed)
        case .footer: .system(size: 10, weight: .semibold, design: .monospaced)
        }
    }
}

struct PipGoTerminalText: View {
    let text: String
    let role: TerminalRole
    var body: some View { Text(text).font(role.font) }
}

struct PipGoDivider: View {
    var body: some View { Rectangle().fill(PipGoDesignSystem.rule).frame(height: 1).accessibilityHidden(true) }
}

struct PipGoSelectionRow: View {
    let title: String
    var value = ""
    var selected = false
    /// A secondary row (INV's LOCKED): dim lettering until it is selected.
    var dim = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Text(title).font(TerminalRole.label.font)
                Spacer(minLength: 1)
                Text(value).font(TerminalRole.caption.font).monospacedDigit()
            }
            .foregroundStyle(selected ? PipGoDesignSystem.screen : dim ? PipGoDesignSystem.phosphorDim : PipGoDesignSystem.phosphor)
            .padding(.horizontal, 4).frame(maxWidth: .infinity, minHeight: 30, alignment: .leading)
            .background(selected ? PipGoDesignSystem.selection : .clear)
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}

struct PipGoProgressBar: View {
    let value: Double
    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Rectangle().strokeBorder(PipGoDesignSystem.rule)
                Rectangle().fill(PipGoDesignSystem.phosphor).frame(width: proxy.size.width * CGFloat(min(max(0, value), 1)))
            }
        }.frame(height: 5).accessibilityHidden(true)
    }
}

struct PipGoStatusIndicator: View {
    let name: String
    let value: String
    var body: some View {
        HStack(spacing: 4) {
            PipGoTerminalText(text: name, role: .caption)
                .lineLimit(1).minimumScaleFactor(0.75)          // long names shrink on 40 mm instead of wrapping
            Spacer(minLength: 2)
            Text(value).font(TerminalRole.label.font).monospacedDigit()
                .lineLimit(1).layoutPriority(1)                 // the reading is never the part that gets cut
        }.accessibilityElement(children: .combine)
    }
}

struct PipGoDetailPanel<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            PipGoTerminalText(text: title, role: .header)
            PipGoDivider()
            content()
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct PipGoSubTabBar: View {
    let tab: PipGoTab
    let section: String
    let select: (String) -> Void
    var body: some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal) {
                HStack(spacing: 7) {
                    ForEach(ApplicationCatalog.registry?.sections(for: tab) ?? tab.sections, id: \.self) { label in
                        Button(label) { select(label) }
                            .buttonStyle(.plain).font(TerminalRole.label.font)
                            .foregroundStyle(label == section ? PipGoDesignSystem.phosphorBright : PipGoDesignSystem.phosphorDim)
                            .accessibilityAddTraits(label == section ? .isSelected : [])
                            .id(label)
                    }
                }.padding(.horizontal, 3)
            }.scrollIndicators(.hidden)
            .onChange(of: section, initial: true) { _, key in reader.scrollTo(key, anchor: .center) }
        }.fixedSize(horizontal: false, vertical: true)
    }
}

struct PipGoFooter: View {
    let clock: () -> Void
    var crownTabs = false
    var toggleCrown: () -> Void = {}
    let chooser: () -> Void
    var body: some View {
        HStack(spacing: 2) {
            Button(action: clock) {
                TimelineView(.everyMinute) { now in
                    Text(now.date, format: .dateTime.hour().minute()).monospacedDigit()
                        .font(.system(size: 14, weight: .heavy).width(.condensed))
                        .lineLimit(1).minimumScaleFactor(0.6)
                        .foregroundStyle(PipGoDesignSystem.phosphorBright)
                }.frame(maxWidth: .infinity, minHeight: 24)
            }.accessibilityLabel("Open PIP-GO clock").accessibilityIdentifier("pipgo.footer.clock")
            Button(action: toggleCrown) {
                Label(crownTabs ? "TAB" : "SCR", systemImage: "digitalcrown.arrow.clockwise")
                    .frame(maxWidth: .infinity, minHeight: 24)
                    .foregroundStyle(crownTabs ? PipGoDesignSystem.screen : PipGoDesignSystem.phosphor)
                    .background(crownTabs ? PipGoDesignSystem.selection : .clear)
            }.accessibilityLabel(crownTabs ? "Digital Crown changes tabs" : "Digital Crown scrolls")
            .accessibilityIdentifier("pipgo.footer.crown")
            Button(action: chooser) {
                Image(systemName: "list.bullet").frame(width: 26, height: 24)
            }.accessibilityLabel("Choose section using Digital Crown")
        }.font(TerminalRole.footer.font).buttonStyle(.plain)
            .frame(height: 26)
            .background(PipGoDesignSystem.panelRaised, ignoresSafeAreaEdges: [])
    }
}


/// Every sheet's frame: a visible close button (green ✕ on a dark disc) in the standard top-left place.
/// Without it the system close button took the app's green tint and drew as a plain green disc with no ✕, and
/// watchOS sheets do not close with a swipe, so a sheet could look impossible to leave (review tour, run 41).
struct PipGoSheet<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    private let content: Content

    init(@ViewBuilder content: () -> Content) { self.content = content() }

    var body: some View {
        NavigationStack {
            content
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button { dismiss() } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 13, weight: .heavy))
                                .foregroundStyle(PipGoDesignSystem.phosphor)
                        }
                        .tint(PipGoDesignSystem.panelRaised)
                        .accessibilityLabel("Close")
                        .accessibilityIdentifier("pipgo.sheet.close")
                    }
                }
        }
        ._statusBarHidden(true)                          // no white system clock over the sheets either
    }
}
