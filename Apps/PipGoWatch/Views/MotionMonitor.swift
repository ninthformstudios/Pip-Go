import CoreMotion
import SwiftUI

@MainActor
final class MotionMonitor: ObservableObject {
    @Published private(set) var activity: PipGoObservedMotion?
    @Published private(set) var status = ""
    /// Created only after the wearer opts in, so no Motion & Fitness prompt appears unasked.
    private var manager: CMMotionActivityManager?
    private var generation = UUID()

    func stop() {
        generation = UUID()
        manager?.stopActivityUpdates()
        activity = nil
        status = ""
    }

    func start() {
        stop()
        guard CMMotionActivityManager.isActivityAvailable() else { status = "Motion unavailable"; return }
        let permission = CMMotionActivityManager.authorizationStatus()
        guard permission != .denied && permission != .restricted else { status = "Motion access off"; return }
        let token = generation
        status = "Waiting for motion"
        let manager = self.manager ?? CMMotionActivityManager()
        self.manager = manager
        manager.startActivityUpdates(to: .main) { [weak self] sample in
            let observed: PipGoObservedMotion?
            if let sample, sample.confidence != .low {
                if sample.running { observed = .running }
                else if sample.cycling { observed = .cycling }
                else if sample.walking { observed = .walking }
                else if sample.stationary { observed = .resting }
                else { observed = nil }
            } else { observed = nil }
            Task { @MainActor in
                guard let self, self.generation == token else { return }
                self.activity = observed
                self.status = observed == nil ? "Motion unknown" : ""
            }
        }
    }
}
