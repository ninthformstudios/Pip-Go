import SwiftUI

struct TerminalPreviews: PreviewProvider {
    static var previews: some View {
        Group {
            PipGoClock(enter: {}, settings: {}).previewDisplayName("Clock")
            ForEach(PipGoTab.allCases) { tab in
                ForEach(ApplicationCatalog.registry?.sections(for: tab) ?? tab.sections, id: \.self) { section in
                    VStack(spacing: 2) {
                        PipGoTabBar(selection: tab) { _ in }
                        if tab.sections.count > 1 { PipGoSubTabBar(tab: tab, section: section) { _ in } }
                        FieldTerminal(tab: tab, section: section)
                    }.previewDisplayName(tab.title + " · " + section)
                }
            }
        }.environmentObject(FieldJournalStore(preview: FieldJournal()))
            .foregroundStyle(PipGoDesignSystem.phosphor).background(PipGoDesignSystem.screen)
    }
}
