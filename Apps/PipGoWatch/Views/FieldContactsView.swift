import Contacts
import SwiftUI

private struct ContactName: Identifiable, Sendable {
    let id: String
    let name: String
}

struct FieldContactsView: View {
    @Environment(\.scenePhase) private var phase
    @State private var names: [ContactName] = []
    @State private var filter = ""
    @State private var message = ""
    @State private var loading = false
    @State private var generation = UUID()

    var body: some View {
        LazyVStack(alignment: .leading) {
            PipGoSelectionRow(title: names.isEmpty ? "Read contact names" : "Refresh names") {
                Task { await load() }
            }.disabled(loading)
            if !message.isEmpty { Text(message).font(.caption2) }
            if !names.isEmpty {
                TextField("Find a name", text: $filter)
                ForEach(names.filter { filter.isEmpty || $0.name.localizedCaseInsensitiveContains(filter) }) { entry in
                    Text(entry.name).font(TerminalRole.label.font)
                    PipGoDivider()
                }
            }
        }.privacySensitive()
        .onChange(of: phase) { _, next in if next == .background { clear() } }
        .onDisappear(perform: clear)
    }

    private func clear() {
        generation = UUID()
        names = []; filter = ""; loading = false; message = ""
    }

    @MainActor private func load() async {
        let token = UUID()
        generation = token
        names = []
        loading = true
        message = "Reading contacts…"
        defer { if generation == token { loading = false } }
        do {
            guard try await CNContactStore().requestAccess(for: .contacts) else {
                if generation == token { message = "Contacts access is off." }
                return
            }
            let result = try await Task.detached(priority: .userInitiated) {
                let request = CNContactFetchRequest(keysToFetch: [
                    CNContactFormatter.descriptorForRequiredKeys(for: .fullName)
                ])
                var result: [ContactName] = []
                try CNContactStore().enumerateContacts(with: request) { contact, _ in
                    if let name = CNContactFormatter.string(from: contact, style: .fullName), !name.isEmpty {
                        result.append(ContactName(id: contact.identifier, name: name))
                    }
                }
                return result.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            }.value
            guard token == generation else { return }
            names = result
            message = result.isEmpty ? "No readable contact names." : "\(result.count) names"
        } catch {
            if token == generation { message = "Could not read contacts. Review Contacts access in Settings." }
        }
    }
}
