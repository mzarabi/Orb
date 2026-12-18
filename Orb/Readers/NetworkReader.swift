import Darwin

/// Cumulative bytes over the physical interfaces since boot.
nonisolated struct NetworkCounters: Sendable, Equatable {
    var received: UInt64
    var sent: UInt64
}

nonisolated struct NetworkRate: Sendable, Equatable {
    /// Bytes per second.
    var down: Double
    var up: Double

    /// Rate between two readings. A counter that went backwards (an interface went away or was
    /// reset) gives nil so that sample is skipped rather than shown as a spike.
    static func between(_ old: NetworkCounters, _ new: NetworkCounters, seconds: Double) -> NetworkRate? {
        guard seconds > 0, new.received >= old.received, new.sent >= old.sent else { return nil }
        return NetworkRate(down: Double(new.received - old.received) / seconds,
                           up: Double(new.sent - old.sent) / seconds)
    }
}

nonisolated struct NetworkReader {
    private var previous: (counters: NetworkCounters, time: ContinuousClock.Instant)?
    private var names: [UInt16: String] = [:]

    /// Virtual interfaces whose traffic is either already counted on a physical one (VPN tunnels)
    /// or isn't internet traffic (AirDrop, bridges).
    static let ignoredPrefixes = ["lo", "utun", "awdl", "llw", "gif", "stf", "bridge", "anpi", "ap", "ipsec"]

    static func counts(interface name: String) -> Bool {
        !ignoredPrefixes.contains { name.hasPrefix($0) }
    }

    mutating func read() -> NetworkRate? {
        guard let counters = currentCounters() else { return nil }
        let now = ContinuousClock.now
        defer { previous = (counters, now) }
        guard let previous else { return nil }
        let elapsed = now - previous.time
        let seconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
        return NetworkRate.between(previous.counters, counters, seconds: seconds)
    }

    /// Walks the routing socket's interface list. Its `if_data64` counters are 64-bit, unlike the
    /// 32-bit ones `getifaddrs` returns, which wrap every 4 GB.
    private mutating func currentCounters() -> NetworkCounters? {
        var mib: [Int32] = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]
        var length = 0
        guard sysctl(&mib, u_int(mib.count), nil, &length, nil, 0) == 0, length > 0 else { return nil }
        var buffer = [UInt8](repeating: 0, count: length)
        guard sysctl(&mib, u_int(mib.count), &buffer, &length, nil, 0) == 0 else { return nil }

        var total = NetworkCounters(received: 0, sent: 0)
        buffer.withUnsafeBytes { raw in
            var offset = 0
            while offset + MemoryLayout<if_msghdr>.size <= length {
                let header = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr.self)
                guard header.ifm_msglen > 0 else { break }
                if Int32(header.ifm_type) == RTM_IFINFO2, offset + MemoryLayout<if_msghdr2>.size <= length {
                    let info = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
                    let isUp = info.ifm_flags & IFF_UP != 0
                    if isUp, Self.counts(interface: name(of: info.ifm_index)) {
                        total.received += info.ifm_data.ifi_ibytes
                        total.sent += info.ifm_data.ifi_obytes
                    }
                }
                offset += Int(header.ifm_msglen)
            }
        }
        return total
    }

    private mutating func name(of index: UInt16) -> String {
        if let cached = names[index] { return cached }
        var buffer = [CChar](repeating: 0, count: Int(IF_NAMESIZE))
        let name = if_indextoname(UInt32(index), &buffer).map { String(cString: $0) } ?? ""
        names[index] = name
        return name
    }
}
