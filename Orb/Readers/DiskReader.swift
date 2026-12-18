import Foundation
import IOKit

nonisolated struct DiskUsage: Sendable, Equatable {
    var total: UInt64
    /// What Finder shows as available, including purgeable space macOS can free on demand.
    var free: UInt64
    var used: UInt64 { total > free ? total - free : 0 }
    var fraction: Double { total == 0 ? 0 : Double(used) / Double(total) }
}

nonisolated struct DiskActivity: Sendable, Equatable {
    /// Bytes per second.
    var read: Double
    var write: Double
    var total: Double { read + write }
}

nonisolated struct DiskReader {
    private var previous: (read: UInt64, write: UInt64, time: ContinuousClock.Instant)?

    func usage() -> DiskUsage? {
        let keys: Set<URLResourceKey> = [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]
        guard let values = try? URL(fileURLWithPath: "/").resourceValues(forKeys: keys),
              let total = values.volumeTotalCapacity,
              let free = values.volumeAvailableCapacityForImportantUsage else { return nil }
        return DiskUsage(total: UInt64(total), free: UInt64(max(free, 0)))
    }

    /// Read and write rates since the last call. Disk is only read while the popover is open,
    /// so a stale previous reading (more than a few seconds old) starts a new baseline instead
    /// of averaging over the time the popover was closed.
    mutating func activity() -> DiskActivity? {
        guard let (read, write) = Self.counters() else { return nil }
        let now = ContinuousClock.now
        defer { previous = (read, write, now) }
        guard let previous, now - previous.time < .seconds(3), read >= previous.read, write >= previous.write else { return nil }
        let elapsed = now - previous.time
        let seconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
        guard seconds > 0 else { return nil }
        return DiskActivity(read: Double(read - previous.read) / seconds, write: Double(write - previous.write) / seconds)
    }

    /// Cumulative bytes read and written by every block storage driver since boot.
    private static func counters() -> (UInt64, UInt64)? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOBlockStorageDriver"), &iterator) == KERN_SUCCESS else {
            return nil
        }
        defer { IOObjectRelease(iterator) }
        var read: UInt64 = 0
        var write: UInt64 = 0
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            guard let stats = IORegistryEntryCreateCFProperty(service, "Statistics" as CFString, kCFAllocatorDefault, 0)?
                .takeRetainedValue() as? [String: Any] else { continue }
            read += (stats["Bytes (Read)"] as? NSNumber)?.uint64Value ?? 0
            write += (stats["Bytes (Write)"] as? NSNumber)?.uint64Value ?? 0
        }
        return (read, write)
    }
}
