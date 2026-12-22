import Foundation
import Network

/// Finds the TV by trying its remote-control port on each address of the home network.
enum Finder {
    static func find(skipping: Set<String> = []) async -> String? {
        guard let base = network() else { return nil }
        return await withTaskGroup(of: String?.self) { g in
            var n = 1
            func add() { if n < 255 { let h = "\(base).\(n)"; n += 1; g.addTask { if skipping.contains(h) { return nil }; return await answers(h) ? h : nil } } }
            for _ in 0..<48 { add() }
            while let r = await g.next() { if let r { g.cancelAll(); return r }; if !Task.isCancelled { add() } }
            return nil
        }
    }
    static func network() -> String? {
        var list: UnsafeMutablePointer<ifaddrs>?; guard getifaddrs(&list) == 0 else { return nil }; defer { freeifaddrs(list) }
        var p = list
        while let i = p {
            p = i.pointee.ifa_next
            guard let a = i.pointee.ifa_addr, a.pointee.sa_family == UInt8(AF_INET), String(cString: i.pointee.ifa_name) == "en0" else { continue }
            var s = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard getnameinfo(a, socklen_t(a.pointee.sa_len), &s, socklen_t(s.count), nil, 0, NI_NUMERICHOST) == 0 else { continue }
            let parts = String(cString: s).split(separator: "."); if parts.count == 4 { return parts.prefix(3).joined(separator: ".") }
        }
        return nil
    }
    private static func answers(_ host: String) async -> Bool {
        let c = NWConnection(host: .init(host), port: 3001, using: .tcp), q = DispatchQueue(label: "find")
        return await withTaskCancellationHandler {
            await withCheckedContinuation { k in
                nonisolated(unsafe) var open = true // only touched on q
                @Sendable func end(_ ok: Bool) { if open { open = false; c.cancel(); k.resume(returning: ok) } }
                c.stateUpdateHandler = { s in switch s { case .ready: end(true); case .failed, .cancelled: end(false); default: break } }
                c.start(queue: q); q.asyncAfter(deadline: .now() + 1.2) { end(false) }
            }
        } onCancel: { c.cancel() }
    }
}
