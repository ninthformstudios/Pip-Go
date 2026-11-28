import AppIntents
import PhotosUI
import ImageIO
import SwiftUI
import WatchKit

/// The wearer confirms communication in the system UI. No private URL schemes.
@MainActor
protocol SystemActionHandling {
    func prepareRecipient(_ number: String, for route: ModuleRoute)
}

struct WatchSystemActions: SystemActionHandling {
    func prepareRecipient(_ number: String, for route: ModuleRoute) {
        guard let url = RecipientAddress.url(number, route: route) else { return }
        WKApplication.shared().openSystemURL(url)
    }
}

struct SystemRecipientView: View {
    let route: ModuleRoute
    var system: any SystemActionHandling = WatchSystemActions()
    @State private var number = ""

    var body: some View {
        VStack(alignment: .leading) {
            TextField("Phone number", text: $number)
            Button(route == .phone ? "Continue in Phone" : "Continue in Messages") {
                system.prepareRecipient(number, for: route)
            }.disabled(RecipientAddress.url(number, route: route) == nil)
        }
    }
}

struct FieldPhotoPicker: View {
    @State private var selection: PhotosPickerItem?
    @State private var photo: Image?
    @State private var issue = ""
    var body: some View {
        ScrollView {
            PhotosPicker(selection: $selection, matching: .images) { Text("Choose a photo") }
            if let photo { photo.resizable().scaledToFit().privacySensitive() }
            if !issue.isEmpty { Text(issue).font(.caption) }
        }
        .task(id: selection) {
            photo = nil; issue = ""
            guard let selection else { return }
            do {
                let result = try await selection.loadTransferable(type: Data.self)
                guard !Task.isCancelled else { return }
                if let result, let source = CGImageSourceCreateWithData(result as CFData, nil),
                   let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: 480
                   ] as CFDictionary) {
                    photo = Image(decorative: thumbnail, scale: 2)
                } else { issue = "Could not display this image." }
            } catch { if !Task.isCancelled { issue = "Photo unavailable." } }
        }
    }
}

struct OpenTerminalIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Terminal"
    static var openAppWhenRun: Bool = true
    @MainActor func perform() async throws -> some IntentResult {
        // Same path as a complication link: a boot already playing gives way at once.
        if let navigator = PipGoNavigator.current { navigator.handle(PipGoDeepLink().url) }
        else { PipGoNavigator.persistOpen(PipGoDeepLink()) }
        return .result()
    }
}

struct PipGoShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: OpenTerminalIntent(), phrases: ["Open \(.applicationName) terminal"],
                    shortTitle: "Open Terminal", systemImageName: "terminal")
    }
}
