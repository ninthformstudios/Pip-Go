import SwiftUI

struct WatchAppsInventory: View {
    @AppStorage("pipgo.inventory.names.v1") private var storedNames = ""
    @State private var selection: String?
    @State private var editing = false
    @State private var draft = ""
    private var directory: WatchAppDirectory { WatchAppDirectory(storedValue: storedNames) }

    var body: some View {
        let names = directory.names
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 1) {
                HStack {
                    Text("WATCH APPS").font(TerminalRole.label.font)
                    Spacer()
                    Button { edit(nil) } label: {
                        Image(systemName: "plus").frame(width: 32, height: 30)
                    }.buttonStyle(.plain).accessibilityLabel("Add app names")
                }
                PipGoDivider()
                if names.isEmpty {
                    Text("Add app names with +. From the watch face, press the Crown to see installed apps.")
                        .font(TerminalRole.caption.font)
                } else {
                    Text("Added by you").font(TerminalRole.caption.font)
                    ForEach(names, id: \.self) { name in
                        PipGoSelectionRow(title: name, selected: name == (selection ?? names.first)) {
                            edit(name)
                        }.accessibilityHint("Edit app name")
                    }
                }
            }
        }
        .sheet(isPresented: $editing) {
            ScrollView {
                VStack(alignment: .leading, spacing: 5) {
                    Text(selection == nil ? "ADD APP" : "EDIT APP").font(TerminalRole.header.font)
                    TextField("App name", text: $draft)
                    Button("Save") {
                        if let update = proposedUpdate {
                            storedNames = update.storedValue
                            selection = nil
                            editing = false
                        }
                    }.disabled(proposedUpdate == nil)
                    if let selection {
                        Button("Remove from INV") {
                            var update = directory
                            update.remove(selection)
                            storedNames = update.storedValue
                            self.selection = nil
                            editing = false
                        }
                    }
                    Button("Cancel") { editing = false }
                }
            }
        }
    }

    private func edit(_ name: String?) {
        selection = name
        draft = name ?? ""
        editing = true
    }

    private var proposedUpdate: WatchAppDirectory? {
        var update = directory
        if let selection {
            guard update.rename(selection, to: draft) else { return nil }
        } else {
            let count = update.names.count
            update.add(draft)
            guard update.names.count > count else { return nil }
        }
        return update
    }
}
