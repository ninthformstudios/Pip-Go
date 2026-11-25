import Foundation

enum RecipientAddress {
    static func url(_ raw: String, route: ModuleRoute) -> URL? {
        guard route == .phone || route == .messages else { return nil }
        let value = raw.components(separatedBy: CharacterSet(charactersIn: " ()-")).joined()
        let digits = value.hasPrefix("+") ? String(value.dropFirst()) : value
        guard (1...15).contains(digits.count), digits.utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
        return URL(string: (route == .phone ? "tel:" : "sms:") + value)
    }
}
