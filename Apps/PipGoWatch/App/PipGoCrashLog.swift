import Darwin
import Foundation
import SwiftUI

/// Keeps a short record of each run on the watch, so a crash on a sideloaded install (whose crash reports never
/// reach a computer) can still be read: the Swift runtime's own message (`Fatal error: …`, written to stderr),
/// Objective-C exceptions, fatal signals with the call stack as `image+offset` (symbolicated against the
/// installed build's binary), the screens visited and the app's memory footprint (the watch ends an app that
/// uses too much memory without any message, so a rising footprint before the record stops is the clue).
/// The record of the run before this one is shown on the next launch when it ended in a crash, and is always
/// available under DATA › LOGS › Last session.
enum PipGoCrashLog {
    static let fileURL: URL = {
        let directory = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                      appropriateFor: nil, create: true)) ?? FileManager.default.temporaryDirectory
        return directory.appendingPathComponent("pipgo-run.log")
    }()
    private static let launchMarker = "=== LAUNCH "

    /// The previous run's record (last 40 lines), read before this run writes anything.
    static let previousRun: String? = {
        guard let text = try? String(contentsOf: fileURL, encoding: .utf8),
              let range = text.range(of: launchMarker, options: .backwards) else { return nil }
        let lines = text[range.lowerBound...].split(separator: "\n", omittingEmptySubsequences: true)
        return lines.suffix(40).joined(separator: "\n")
    }()

    /// The previous run's record if it ended in a crash with a message (signals, exceptions, Swift errors).
    static let previousCrash: String? = {
        guard let run = previousRun,
              run.contains("Fatal error") || run.contains("CRASH ") || run.contains("Terminating app") else { return nil }
        return run
    }()

    private static var started = false

    static func start() {
        guard !started else { return }
        started = true
        _ = previousRun
        let manager = FileManager.default
        if let size = (try? manager.attributesOfItem(atPath: fileURL.path)[.size] as? NSNumber)?.intValue, size > 48_000,
           let data = try? Data(contentsOf: fileURL) {
            try? data.suffix(16_000).write(to: fileURL)
        }
        if !manager.fileExists(atPath: fileURL.path) { manager.createFile(atPath: fileURL.path, contents: nil) }
        let info = Bundle.main.infoDictionary ?? [:]
        let version = (info["CFBundleShortVersionString"] as? String ?? "?") + " (" + (info["CFBundleVersion"] as? String ?? "?") + ")"
        append("\n" + launchMarker + Date.now.formatted(.iso8601) + " v" + version + " mem \(footprintMB()) MB\n")
        _ = freopen(fileURL.path, "a", stderr)      // the Swift runtime writes "Fatal error: …" here before it traps
        setvbuf(stderr, nil, _IONBF, 0)
        NSSetUncaughtExceptionHandler { exception in
            PipGoCrashLog.append("CRASH exception \(exception.name.rawValue): \(exception.reason ?? "")\n")
            PipGoCrashLog.appendStack(exception.callStackReturnAddresses)
        }
        for code in [SIGABRT, SIGILL, SIGSEGV, SIGBUS, SIGTRAP, SIGFPE] { signal(code, pipGoCrashSignal) }
    }

    /// One breadcrumb line (screen changes, scene phase, periodic memory).
    static func note(_ text: String) {
        append("· " + text + " · mem \(footprintMB()) MB\n")
    }

    static func append(_ text: String) {
        guard let handle = try? FileHandle(forWritingTo: fileURL) else { return }
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: Data(text.utf8))
    }

    /// Return addresses as `image+0xoffset` from the image's load address (frames inside PIP-GO are
    /// symbolicated afterwards against the same build's binary).
    static func appendStack(_ addresses: [NSNumber]) {
        var lines: [String] = []
        for number in addresses.prefix(20) {
            let address = UInt(truncating: number)
            var info = Dl_info()
            if let pointer = UnsafeRawPointer(bitPattern: address), dladdr(pointer, &info) != 0,
               let base = info.dli_fbase, let file = info.dli_fname {
                let image = (String(cString: file) as NSString).lastPathComponent
                lines.append(image + "+0x" + String(address &- UInt(bitPattern: base), radix: 16))
            } else {
                lines.append("0x" + String(address, radix: 16))
            }
        }
        append(lines.joined(separator: "\n") + "\n")
    }

    /// Physical memory footprint in MB (what the watch's memory limit is measured against), or -1.
    static func footprintMB() -> Int {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? Int(info.phys_footprint / 1_048_576) : -1
    }
}

private func pipGoCrashSignal(_ code: Int32) {
    PipGoCrashLog.append("CRASH signal \(code)\n")
    PipGoCrashLog.appendStack(Thread.callStackReturnAddresses)
    signal(code, SIG_DFL)
    raise(code)
}

/// Shown on the launch after a crash, before the terminal, so it can be photographed and sent.
struct PipGoCrashReport: View {
    let report: String
    var title = "LAST CLOSE REPORT"
    var note = "PIP-GO closed unexpectedly last time. Take a screenshot (side button + Digital Crown together) of each part of this report, or photograph it, and send it. Then tap Continue."
    let done: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 12, weight: .bold, design: .monospaced))
                Text(note).font(.system(size: 9))
                Text(report).font(.system(size: 8, design: .monospaced)).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("pipgo.crash.report")
                PipGoSelectionRow(title: "Continue", selected: true, action: done)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(PipGoDesignSystem.phosphor)
        .background(PipGoDesignSystem.screen)
    }
}
