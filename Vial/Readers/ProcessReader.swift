import Foundation

/// One app (its helper processes summed into it) or one standalone process.
nonisolated struct ProcessEntry: Sendable, Equatable, Identifiable {
    /// The .app bundle's path, or the executable's path for a process outside an app.
    var id: String
    var name: String
    var isApp: Bool
    /// Share of the whole machine, 0...1, so it adds up to the CPU figure Vial shows.
    var cpu: Double
    /// Resident memory in bytes, summed over the app's processes.
    var memory: UInt64
}

/// Lists what's using the CPU and memory.
///
/// An app without admin rights can't read root-owned or other users' processes through
/// `proc_pid_rusage` (on macOS 26 every root process fails with EPERM, as do system users'
/// processes like WindowServer, which are often the culprits). `/bin/ps` is setuid root and sees everything,
/// so Vial runs it, only while a CPU or Memory page is open. One run takes about 30 ms.
nonisolated enum ProcessReader {
    static func read() async -> [ProcessEntry]? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                continuation.resume(returning: runPS().map { group(parse($0), cores: ProcessInfo.processInfo.activeProcessorCount) })
            }
        }
    }

    private static func runPS() -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/ps")
        // -ww: never cut long paths short, or an app's helpers could lose their ".app/".
        process.arguments = ["-A", "-ww", "-o", "pid=,%cpu=,rss=,comm="]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return nil }
        // A stuck run would block every later one, so it's cut off.
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 3) {
            if process.isRunning { process.terminate() }
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return process.terminationStatus == 0 ? String(decoding: data, as: UTF8.self) : nil
    }

    struct Line: Equatable {
        var pid: Int32
        /// Percent of one core, as ps reports it (can exceed 100).
        var cpu: Double
        /// Kilobytes.
        var rss: UInt64
        var path: String
    }

    static func parse(_ output: String) -> [Line] {
        output.split(separator: "\n").compactMap { line in
            let fields = line.split(separator: " ", maxSplits: 3, omittingEmptySubsequences: true)
            guard fields.count == 4, let pid = Int32(fields[0]), let cpu = Double(fields[1]), let rss = UInt64(fields[2]) else { return nil }
            return Line(pid: pid, cpu: cpu, rss: rss, path: String(fields[3]))
        }
    }

    /// Sums processes into the outermost .app bundle they belong to, so an app's helpers
    /// count as the app.
    static func group(_ lines: [Line], cores: Int) -> [ProcessEntry] {
        var entries: [String: ProcessEntry] = [:]
        for line in lines {
            let (id, name, isApp) = identity(of: line.path)
            var entry = entries[id] ?? ProcessEntry(id: id, name: name, isApp: isApp, cpu: 0, memory: 0)
            entry.cpu += line.cpu / 100 / Double(max(cores, 1))
            entry.memory += line.rss * 1024
            entries[id] = entry
        }
        return Array(entries.values)
    }

    static func identity(of path: String) -> (id: String, name: String, isApp: Bool) {
        let marker = path.range(of: ".app/") ?? (path.hasSuffix(".app") ? path.range(of: ".app", options: .backwards) : nil)
        guard let marker else { return (path, (path as NSString).lastPathComponent, false) }
        let bundlePath = String(path[..<path.index(marker.lowerBound, offsetBy: 4)])
        let name = ((bundlePath as NSString).lastPathComponent as NSString).deletingPathExtension
        return (bundlePath, name, true)
    }

    static func top(_ entries: [ProcessEntry], by metric: MetricKind, count: Int = 5) -> [ProcessEntry] {
        let sorted = switch metric {
        case .memory: entries.sorted { $0.memory > $1.memory }
        default: entries.sorted { $0.cpu > $1.cpu }
        }
        return Array(sorted.prefix(count))
    }
}
