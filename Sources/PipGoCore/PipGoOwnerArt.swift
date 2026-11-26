import Foundation

/// The manifest `tools/import-slot-art.py` writes into the app bundle (`owner-art.json`): for each slot, the
/// imported variants with their frame count and real frame interval (from the GIF timing).
public struct PipGoOwnerArt: Codable, Equatable, Sendable {
    public struct Variant: Codable, Equatable, Sendable {
        public var prefix: String
        public var frames: Int
        public var interval: Double
        public var source: String
        public init(prefix: String, frames: Int, interval: Double, source: String = "") {
            self.prefix = prefix; self.frames = frames; self.interval = interval; self.source = source
        }
        public var duration: Double { Double(frames) * interval }
        public func frameName(at date: Date, playing: Bool) -> String {
            guard playing, frames > 1, interval > 0 else { return prefix + "0" }
            return prefix + String(Int(date.timeIntervalSinceReferenceDate / interval) % frames)
        }
    }

    public static let powerOn = "powerOn"
    public static let powerOff = "powerOff"
    public static let idleRotation = "idleRotation"

    public var slots: [String: [Variant]]
    public init(slots: [String: [Variant]] = [:]) { self.slots = slots }

    public func variants(_ slot: String) -> [Variant] { slots[slot] ?? [] }

    /// Continuous states rotate every `period` seconds through their variants.
    public func variant(_ slot: String, at date: Date, period: TimeInterval = 30) -> Variant? {
        let list = variants(slot)
        guard !list.isEmpty else { return nil }
        return list[Int(date.timeIntervalSinceReferenceDate / period) % list.count]
    }

    /// One-shot animations (power on/off) take the next variant each time they play.
    public func variant(_ slot: String, occurrence: Int) -> Variant? {
        let list = variants(slot)
        guard !list.isEmpty else { return nil }
        return list[((occurrence % list.count) + list.count) % list.count]
    }

    /// Idle: the built-in walk counts as one entry in the rotation, so the original frames still appear.
    /// Returns nil when the built-in walk should show.
    public func idleVariant(at date: Date, period: TimeInterval = 30) -> Variant? {
        let list = variants(Self.idleRotation)
        guard !list.isEmpty else { return nil }
        let index = Int(date.timeIntervalSinceReferenceDate / period) % (list.count + 1)
        return index == 0 ? nil : list[index - 1]
    }

    /// Splash length: the animation's own duration, clamped to 1…3 s.
    public static func splashDuration(_ variant: Variant) -> Double { min(3, max(1, variant.duration)) }
}
