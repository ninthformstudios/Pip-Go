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
            if tab == .inv { XCTAssertEqual(registry.sections(for: tab), ["APPS"]) }
            else {
                for item in registry.entries(for: tab) { XCTAssertTrue(registry.sections(for: tab).contains(item.category)) }
            }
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
