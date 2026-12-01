import Foundation

/// Which frame of a looping animation shows at a moment in time, safely on 32-bit watches.
///
/// The Apple Watch SE (2nd generation) and other S4–S8 watches run apps as arm64_32, where `Int` holds at most
/// 2,147,483,647. The seconds since 2001 (about 818 million in late 2026) divided by a frame length of 0.15 s is
/// about 5.4 billion, so `Int(date.timeIntervalSinceReferenceDate / interval)` trapped on the watch the moment any
/// animation played (the simulator and every Mac are 64-bit, so no test saw it). This reduces the time to one loop
/// first, so every value stays small.
public enum PipGoFrameClock {
    /// Index (0..<count) of the step showing at `date` when each of `count` steps lasts `interval` seconds.
    public static func index(at date: Date, interval: Double, count: Int) -> Int {
        guard count > 1, interval > 0, interval.isFinite else { return 0 }
        let loop = interval * Double(count)
        var t = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: loop)
        if t < 0 { t += loop }
        return min(max(Int(t / interval), 0), count - 1)
    }

    /// True during the first half of each `period` (blinking).
    public static func firstHalf(of period: Double, at date: Date) -> Bool {
        index(at: date, interval: period / 2, count: 2) == 0
    }
}
