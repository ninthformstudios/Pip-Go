import Foundation

enum ArithmeticOperation: String, CaseIterable {
    case add = "+", subtract = "−", multiply = "×", divide = "÷"
}

enum ArithmeticError: LocalizedError {
    case operand, divideByZero, overflow

    var errorDescription: String? {
        switch self {
        case .operand: return "Enter a decimal number in both fields."
        case .divideByZero: return "Cannot divide by zero."
        case .overflow: return "Result exceeds calculator range."
        }
    }
}

enum FieldArithmetic {
    /// Accept ordinary signed decimal input using the wearer's decimal separator.
    static func evaluate(_ left: String, _ op: ArithmeticOperation, _ right: String,
                         locale: Locale = .current) throws -> Decimal {
        var a = try number(left, locale: locale)
        var b = try number(right, locale: locale)
        var result = Decimal()
        let status: Decimal.CalculationError
        switch op {
        case .add: status = NSDecimalAdd(&result, &a, &b, .plain)
        case .subtract: status = NSDecimalSubtract(&result, &a, &b, .plain)
        case .multiply: status = NSDecimalMultiply(&result, &a, &b, .plain)
        case .divide:
            guard b != 0 else { throw ArithmeticError.divideByZero }
            status = NSDecimalDivide(&result, &a, &b, .plain)
        }
        guard status == .noError || status == .lossOfPrecision else { throw ArithmeticError.overflow }
        return result
    }

    private static func number(_ input: String, locale: Locale) throws -> Decimal {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: locale.decimalSeparator ?? ".", with: ".")
        guard text.count <= 38,
              text.range(of: #"^[+-]?(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)$"#, options: .regularExpression) != nil,
              let value = Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))
        else { throw ArithmeticError.operand }
        return value
    }
}

enum FieldTime {
    static func worldDate(_ date: Date, zone: TimeZone, style: Date.FormatStyle) -> String {
        var zoned = style
        zoned.timeZone = zone
        return date.formatted(zoned)
    }

    static func stopwatch(started: TimeInterval, accumulated: TimeInterval, now: Date) -> TimeInterval {
        max(0, accumulated) + (started > 0 ? max(0, now.timeIntervalSince1970 - started) : 0)
    }

    static func duration(_ seconds: TimeInterval) -> String {
        let value = Int(min(max(0, seconds), 315_576_000_000))
        let hours = value / 3600
        let minutes = (value / 60) % 60
        return hours == 0
            ? String(format: "%d:%02d", minutes, value % 60)
            : String(format: "%ld:%02d:%02d", hours, minutes, value % 60)
    }
}

struct FieldCountdown: Codable, Equatable {
    let id: UUID
    let deadline: Date

    init(seconds: Int, now: Date = .now) {
        id = UUID()
        deadline = now.addingTimeInterval(TimeInterval(max(1, seconds)))
    }

    func remaining(at now: Date) -> TimeInterval {
        max(0, ceil(deadline.timeIntervalSince(now)))
    }
}
