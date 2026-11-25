import Foundation

/// Names supplied by the wearer. One per line in device-local storage.
struct WatchAppDirectory {
    private(set) var names: [String] = []
    var storedValue: String { names.joined(separator: "\n") }

    init(storedValue: String = "") {
        add(storedValue)
    }

    private func matching(_ name: String) -> Int? {
        names.firstIndex { $0.caseInsensitiveCompare(name) == .orderedSame }
    }

    mutating func add(_ input: String) {
        for line in input.components(separatedBy: .newlines) {
            let name = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if !name.isEmpty, matching(name) == nil { names.append(name) }
        }
        sort()
    }

    mutating func rename(_ old: String, to input: String) -> Bool {
        let name = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let index = matching(old), !name.isEmpty,
              name.rangeOfCharacter(from: .newlines) == nil,
              matching(name).map({ $0 == index }) ?? true else { return false }
        names[index] = name
        sort()
        return true
    }

    mutating func remove(_ name: String) {
        if let index = matching(name) { names.remove(at: index) }
    }

    private mutating func sort() {
        names.sort { $0.localizedStandardCompare($1) == .orderedAscending }
    }
}
