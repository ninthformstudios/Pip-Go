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
        for tab in PipGoTab.allCases {
            XCTAssertEqual(registry.sections(for: tab), tab.sections, "\(tab.title): its own sections, no APPS list")
            XCTAssertFalse(registry.sections(for: tab).contains("APPS"))
            XCTAssertTrue((1...5).contains(registry.sections(for: tab).count), "\(tab.title)")
        }
    }

    /// INV holds every watch app (0.9.9), each on exactly one shelf: the shelf of the tab it belongs to.
    func testEveryAppSitsOnOneInventoryShelf() throws {
        let registry = try catalog()
        XCTAssertEqual(PipGoTab.inv.sections, PipGoTab.allCases.map(\.inventorySection).sorted { a, b in
            PipGoTab.inv.sections.firstIndex(of: a)! < PipGoTab.inv.sections.firstIndex(of: b)!
        })
        let shelves = PipGoTab.inv.sections.map { registry.inventory($0) }
        XCTAssertEqual(shelves.map(\.count).reduce(0, +), registry.modules.count, "every app, once")
        XCTAssertEqual(Set(shelves.flatMap { $0.map(\.id) }).count, registry.modules.count)
        XCTAssertEqual(registry.inventory("TOOLS").map(\.id), registry.entries(for: .inv).map(\.id))
        XCTAssertEqual(registry.inventory("AID").map(\.id), registry.entries(for: .stat).map(\.id), "health apps are AID")
        XCTAssertEqual(registry.inventory("COMMS").map(\.id), registry.entries(for: .data).map(\.id))
        XCTAssertEqual(registry.inventory("NAV").map(\.id), registry.entries(for: .map).map(\.id))
        XCTAssertEqual(registry.inventory("MEDIA").map(\.id), registry.entries(for: .radio).map(\.id))
        XCTAssertTrue(registry.inventory("APPS").isEmpty)
        let names = registry.inventory("TOOLS").map(\.name)
        XCTAssertEqual(names, names.sorted { $0.localizedStandardCompare($1) == .orderedAscending }, "by name")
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
