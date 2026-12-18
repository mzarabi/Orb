import Darwin
import Foundation
import SystemConfiguration

enum SystemInfo {
    /// The name set in System Settings › General › Sharing, e.g. "Marcus's MacBook Pro".
    static let computerName: String = SCDynamicStoreCopyComputerName(nil, nil) as String? ?? "This Mac"

    /// Seconds since boot, including time asleep.
    static var uptime: TimeInterval {
        var boot = timeval()
        var size = MemoryLayout<timeval>.size
        guard sysctlbyname("kern.boottime", &boot, &size, nil, 0) == 0 else { return 0 }
        return Date().timeIntervalSince1970 - (Double(boot.tv_sec) + Double(boot.tv_usec) / 1e6)
    }
}
