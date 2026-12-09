import CoreMotion
import SwiftUI

/// Today's steps for STATUS, counted by the watch itself (Core Motion), live while STATUS is on screen.
///
/// Counting runs only while STATUS is visible and the app is active, and restarts at midnight so the count is
/// always today's. The first start asks for Motion & Fitness access once (`NSMotionUsageDescription`).
@MainActor
final class PipGoStepCounter: ObservableObject {
    /// Steps since midnight, or nil while unknown.
    @Published private(set) var steps: Int?
    /// Why there is no count ("off" when Motion & Fitness access is denied, "n/a" without a step counter).
    @Published private(set) var unavailable: String?

    private let pedometer = CMPedometer()          // creating it does not prompt; starting updates does
    private var day: Date?

    init() {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-pipgo-demo-steps"), i + 1 < args.count, let demo = Int(args[i + 1]) {
            steps = demo; day = .distantFuture         // fixed test value, never replaced by the sensor
        }
        #endif
    }

    func setActive(_ active: Bool, now: Date = .now) {
        guard day != .distantFuture else { return }
        guard active else { stop(); return }
        let today = Calendar.current.startOfDay(for: now)
        guard day != today else { return }             // already counting today
        stop()
        guard CMPedometer.isStepCountingAvailable() else { unavailable = "n/a"; return }
        switch CMPedometer.authorizationStatus() {
        case .denied, .restricted: unavailable = "off"; return
        default: break
        }
        day = today
        // Today's count straight away: live updates may not arrive until the next step, which left "STEPS —" on
        // the watch while sitting still. A live update that already arrived is newer, so it is never replaced.
        pedometer.queryPedometerData(from: today, to: now) { @Sendable [weak self] data, _ in
            let count = data?.numberOfSteps.intValue
            Task { @MainActor in
                guard let self, self.day == today, self.steps == nil, let count else { return }
                self.steps = count; self.unavailable = nil
            }
        }
        // @Sendable: Core Motion calls back on its own queue; the result is moved to the main actor explicitly.
        pedometer.startUpdates(from: today) { @Sendable [weak self] data, error in
            let count = data?.numberOfSteps.intValue
            let failed = error != nil
            Task { @MainActor in
                guard let self, self.day == today else { return }
                if let count { self.steps = count; self.unavailable = nil }
                else if failed, self.steps == nil { self.unavailable = CMPedometer.authorizationStatus() == .denied ? "off" : "n/a" }
            }
        }
    }

    /// Called every minute while STATUS shows, so the count starts again from zero after midnight.
    func checkDay(_ now: Date = .now) {
        guard let day, day != .distantFuture, Calendar.current.startOfDay(for: now) != day else { return }
        steps = nil
        setActive(true, now: now)
    }

    private func stop() {
        guard let current = day, current != .distantFuture else { return }
        pedometer.stopUpdates()
        day = nil
    }

    /// For the STATUS strip, after a walking-figure symbol: "4,231", "OFF", "—".
    var compactLabel: String {
        if let steps { return steps.formatted(.number.grouping(.automatic)) }
        return unavailable == "off" ? "OFF" : "—"
    }

    /// "4,231 STEPS", "STEPS OFF", "STEPS —".
    var label: String {
        if let steps { return steps.formatted(.number.grouping(.automatic)) + " STEPS" }
        if unavailable == "off" { return "STEPS OFF" }
        return "STEPS —"
    }
}
