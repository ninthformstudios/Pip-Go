import XCTest
@testable import PipGoCore

final class ModuleRegistryTests: XCTestCase {
    private func catalog() throws -> ModuleRegistry {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let json = root.appendingPathComponent("Apps/PipGoWatch/Resources/module-registry.json")
        return try ModuleRegistry(data: Data(contentsOf: json))
    }

    func testRealResourceAndNavigation() throws {
        let registry = try catalog()
        XCTAssertEqual(registry.modules.count, 52)
        XCTAssertEqual(registry.entries(for: .inv).count, 12)
        XCTAssertEqual(registry.listing(for: .inv).count, 12 + registry.entries(for: .radio).count, "RADIO's apps join INV › APPS")
        XCTAssertEqual(registry.listing(for: .map).map(\.id), registry.entries(for: .map).map(\.id))
        for tab in PipGoTab.allCases {
            let sections = registry.sections(for: tab)
            if tab == .inv { XCTAssertEqual(sections, ["APPS"]) }
            else if tab == .radio { XCTAssertEqual(sections, ["NOW PLAYING"], "RADIO is one screen") }
            else {
                XCTAssertEqual(sections, tab.sections + ["APPS"], "the tab's own sections, then every app in one APPS list")
                XCTAssertFalse(registry.entries(for: tab).isEmpty)
            }
            XCTAssertTrue((1...5).contains(sections.count), "\(tab.title): \(sections.count) sections")
        }
    }

    func testCapabilitiesRespectBuildAndHardware() throws {
        let catalog = try catalog()
        let standard = PublicWatchIntegration(healthEnabled: false, weatherEnabled: false)
        let enabled = PublicWatchIntegration(healthEnabled: true, weatherEnabled: true)
        for module in catalog.modules {
            switch module.id {
            case "ecg", "blood-oxygen", "depth", "siren":
                XCTAssertEqual(enabled.resolve(module), .unavailable(module.explanation))
            case "weather", "heart-rate":
                if case .ready = standard.resolve(module) { XCTFail("Unexpected capability in standard build") }
                XCTAssertEqual(enabled.resolve(module), .ready(try XCTUnwrap(module.route)))
            case "calculator":
                XCTAssertEqual(standard.resolve(module), .ready(.calculator))
            default: break
            }
        }
    }

    func testRecipientURLsOnlyRepresentDocumentedActions() {
        XCTAssertEqual(RecipientAddress.url("+1 (555) 010-0123", route: .phone)?.absoluteString, "tel:+15550100123")
        XCTAssertEqual(RecipientAddress.url("123", route: .messages)?.scheme, "sms")
        XCTAssertNil(RecipientAddress.url("1?body=hi", route: .messages))
        XCTAssertNil(RecipientAddress.url("123", route: .maps))
        XCTAssertNil(RecipientAddress.url("", route: .phone))
    }
}
