import Foundation
import CoreGraphics

/// The manifest `tools/import-slot-art.py` writes into the app bundle (`owner-art.json`): for each slot, the
/// imported variants with their frame count and real frame interval (from the GIF timing).
public struct PipGoOwnerArt: Codable, Equatable, Sendable {
    public struct Variant: Codable, Equatable, Sendable {
        public var prefix: String
        public var frames: Int
        public var interval: Double
        public var source: String
        /// Frame shown when the animation is still (Reduce Motion, inactive): the clearest stride or pose.
        public var still: Int?
        /// For a short built-in loop played as a longer clip: image n is `prefix + (n % repeatEvery)`.
        public var repeatEvery: Int?
        /// Canvas width / height. Clips scaled by Vault Boy (so he matches the walk) are wider than whole-scene ones;
        /// older manifests have none (240 x 372).
        public var aspect: Double?
        /// Where Vault Boy stands, as a fraction of the canvas width, so small previews can crop around him.
        public var figureX: Double?
        /// Stored white-and-black: the app colours it with the theme (green or amber) at draw time, like the walk.
        /// Older manifests (frames already tinted green) have none.
        public var mono: Bool?
        public init(prefix: String, frames: Int, interval: Double, source: String = "", still: Int? = nil, repeatEvery: Int? = nil,
                    aspect: Double? = nil, figureX: Double? = nil, mono: Bool? = nil) {
            self.prefix = prefix; self.frames = frames; self.interval = interval; self.source = source; self.still = still
            self.repeatEvery = repeatEvery; self.aspect = aspect; self.figureX = figureX; self.mono = mono
        }
        public static let sceneAspect = 240.0 / 372.0
        public var canvasAspect: Double { aspect.map { max(0.2, min($0, 3)) } ?? Self.sceneAspect }

        /// Horizontal offset that shows this clip `height` tall in a `width`-wide window: centred when it fits,
        /// otherwise Vault Boy is kept as near the middle as the canvas allows (no empty edge is shown).
        public func cropOffset(width: Double, height: Double) -> Double {
            let full = height * canvasAspect
            guard full > width else { return (width - full) / 2 }
            let centre = full * min(max(figureX ?? 0.5, 0), 1)
            return min(0, max(width - full, width / 2 - centre))
        }
        public var duration: Double { Double(frames) * interval }
        /// Asset name of frame `index`.
        public func imageName(_ index: Int) -> String {
            prefix + String(repeatEvery.map { index % max($0, 1) } ?? index)
        }
        public func frameName(at date: Date, playing: Bool) -> String {
            guard playing, frames > 1, interval > 0 else { return imageName(min(max(still ?? 0, 0), max(frames - 1, 0))) }
            return imageName(PipGoFrameClock.index(at: date, interval: interval, count: frames))   // 32-bit safe
        }
        /// Drawn from the built-in Walk/Rope frames (shared crop box, tinted at draw time) rather than an imported clip.
        public var isBuiltIn: Bool { source == PipGoOwnerArt.builtInRope.source || source == PipGoOwnerArt.builtInWalk.source }
    }

    /// Vault Boy's one size on STATUS: his height as a fraction of the figure area's, in the walk, the clips (the
    /// importer draws him at this size on every clip canvas: FIGURE_SCALE in tools/import-slot-art.py) and the test
    /// stand-in. The rest is room above his head for a trophy held up or a companion behind him.
    public static let figureScale = 0.88

    public static let powerOn = "powerOn"
    /// The boot clip (fresh launch, explicit Power on): the owner's Enclave logo animation.
    public static let boot = "boot"
    public static let powerOff = "powerOff"
    public static let idleRotation = "idleRotation"

    /// The built-in 8-frame walk (owner-supplied Walk0…Walk7, 160x248 canvas, 150 ms per frame as exported).
    /// One crop box covers every frame's widest arm swing and longest stride, so a single scale and anchor keep
    /// the figure steady; frame 4 has the widest foot separation and is the still for Reduce Motion.
    public static let builtInWalk = Variant(prefix: "Walk", frames: 8, interval: 0.15, source: "Walk0-7", still: 4)
    /// The built-in jump-rope loop (owner-supplied Rope0…Rope3, 240 × 240 frames: see builtInRopeCanvas), played as
    /// four loops (3.2 s). It joins the exercise randomizer (`activeMotion`) and the wrist-raise surprise pool.
    public static let builtInRope = Variant(prefix: "Rope", frames: 16, interval: 0.20, source: "Rope0-3", still: 0, repeatEvery: 4)
    public static let builtInRopeSlots = ["activeMotion", "idleRotation"]

    public static let builtInWalkCanvas = CGSize(width: 160, height: 248)
    public static let builtInWalkBox = CGRect(x: 23, y: 0, width: 115, height: 238)
    /// The rope frames have their own canvas (240 × 240, square) and box (the rope's full swing and the jump).
    /// Drawing them through the walk's 160 × 248 canvas squeezed Vault Boy to 2/3 of his width ("stretched").
    public static let builtInRopeCanvas = CGSize(width: 240, height: 240)
    public static let builtInRopeBox = CGRect(x: 20, y: 4, width: 201, height: 232)
    /// Canvas and crop box of a built-in frame set.
    public static func builtInGeometry(_ variant: Variant) -> (canvas: CGSize, box: CGRect) {
        variant.prefix == builtInRope.prefix ? (builtInRopeCanvas, builtInRopeBox) : (builtInWalkCanvas, builtInWalkBox)
    }

    public var slots: [String: [Variant]]
    public init(slots: [String: [Variant]] = [:]) { self.slots = slots }

    /// The catalog with the built-in jump rope added to the exercise and idle randomizers (once each).
    /// Slots shown full screen (boot and power), not by the figure on STATUS.
    public static let fullScreenSlots: Set<String> = [boot, powerOn, powerOff]

    /// The wrist-raise surprise pool: every distinct clip that plays on STATUS, once each (one variant per source
    /// file), plus the built-in rope. A shuffle bag over it plays every one before any repeats; it used to hold only
    /// the idleRotation slot, so clips such as the power-armour one (power on, workshops) never came up.
    public var surprisePool: [Variant] {
        var seen = Set<String>(), pool: [Variant] = []
        for slot in slots.keys.sorted() where !Self.fullScreenSlots.contains(slot) {
            for variant in slots[slot] ?? [] where seen.insert(variant.source).inserted { pool.append(variant) }
        }
        return pool
    }

    public func withBuiltInRope() -> PipGoOwnerArt {
        var copy = self
        for slot in Self.builtInRopeSlots where !(copy.slots[slot] ?? []).contains(Self.builtInRope) {
            copy.slots[slot, default: []].append(Self.builtInRope)
        }
        return copy
    }

    /// Imported clips only (the quest Animation picker lists files, not the built-in loops).
    public var importedSources: [String] {
        Array(Set(slots.values.joined().filter { !$0.isBuiltIn }.map(\.source))).sorted()
    }

    public func variants(_ slot: String) -> [Variant] { slots[slot] ?? [] }

    /// Continuous states rotate every `period` seconds through their variants.
    public func variant(_ slot: String, at date: Date, period: TimeInterval = 30) -> Variant? {
        let list = variants(slot)
        guard !list.isEmpty else { return nil }
        return list[PipGoFrameClock.index(at: date, interval: period, count: list.count)]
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
        let index = PipGoFrameClock.index(at: date, interval: period, count: list.count + 1)
        return index == 0 ? nil : list[index - 1]
    }

    /// Splash length: the animation's own duration, clamped to 1…3 s.
    public static func splashDuration(_ variant: Variant) -> Double { min(3, max(1, variant.duration)) }
}
