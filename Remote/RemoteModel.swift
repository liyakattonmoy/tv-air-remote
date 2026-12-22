import SwiftUI
import CoreMotion
import Security

@MainActor final class RemoteModel: ObservableObject {
    enum Phase { case searching, connecting, approve, ready, notFound, refused, wrongTV }
    @Published private(set) var phase = Phase.searching
    @Published private(set) var screenOn = true
    @Published private(set) var typing = false
    @Published var touchpad = UserDefaults.standard.bool(forKey: "touchpad") { didSet { UserDefaults.standard.set(touchpad, forKey: "touchpad") } }

    let tv = TVLink()
    private let motion = CMMotionManager()
    private var mouse = AirMouse(), lastStep = 0.0, awake = false, retry: Task<Void, Never>?, tries = 0
    private var candidate: String?, tried: Set<String> = []

    init() {
        tv.onPaired = { key, cert in Saved.write("key", key); Saved.write("certificate", cert) }
        tv.onChange = { [weak self] in MainActor.assumeIsolated { self?.changed() } }
    }

    func wake() { guard !awake else { return }; awake = true; tries = 0; connect() }
    func sleep() { awake = false; retry?.cancel(); point(false); phase = .connecting; tv.disconnect() }
    func connect() {
        retry?.cancel()
        if let host = candidate ?? UserDefaults.standard.string(forKey: "host") { return tv.connect(host: host, key: Saved.read("key"), certificate: Saved.read("certificate")) }
        phase = .searching
        retry = Task { await search(); guard !Task.isCancelled else { return }
            if candidate != nil { connect() } else { failed() } }
    }
    /// Forgets the TV and starts again, for a new TV or one that refused.
    func startOver() { Saved.clear(); UserDefaults.standard.removeObject(forKey: "host"); candidate = nil; tried = []; tries = 0; connect() }

    private func search() async {
        let h = await Finder.find(skipping: tried); guard !Task.isCancelled else { return }
        candidate = h; if let h { tried.insert(h) } else { tried = [] }
    }
    private func changed() {
        screenOn = tv.status.screenOn; typing = tv.status.textBoxOpen
        UIApplication.shared.isIdleTimerDisabled = tv.status.state == .needsApproval // the phone stays awake while you find the TV's remote
        switch tv.status.state {
        case .connecting: phase = .connecting
        case .needsApproval: phase = .approve
        case .ready:
            phase = .ready; tries = 0; tried = []
            // An address is only kept once the TV itself has answered there.
            if let h = candidate { UserDefaults.standard.set(h, forKey: "host"); candidate = nil }
        case .refused: phase = .refused
        case .wrongTV: if candidate != nil { failed() } else { phase = .wrongTV }
        case .offline:
            guard awake else { return }
            if phase == .approve { phase = .refused; return } // don't keep asking on the TV
            failed()
        }
    }
    private func failed() {
        point(false); tries += 1; phase = tries >= 2 ? .notFound : .connecting
        retry?.cancel(); retry = Task {
            try? await Task.sleep(for: .seconds(tries < 3 ? 1 : 4)); guard !Task.isCancelled, awake else { return }
            if tries % 3 == 0 { await search() } // the router may have given the TV a new address
            guard !Task.isCancelled else { return }
            connect()
        }
    }

    func power() { tv.setScreen(on: !screenOn) }

    /// Steers with the gyroscope while a thumb is down.
    func point(_ on: Bool) {
        guard on, motion.isDeviceMotionAvailable else { motion.stopDeviceMotionUpdates(); return }
        guard !motion.isDeviceMotionActive else { return }
        mouse.reset(); lastStep = 0; motion.deviceMotionUpdateInterval = 1 / 60
        motion.startDeviceMotionUpdates(to: .main) { [weak self] m, _ in
            guard let m else { return }
            MainActor.assumeIsolated {
                guard let self else { return }
                let dt = self.lastStep == 0 ? 1 / 60 : min(0.05, max(0.001, m.timestamp - self.lastStep)); self.lastStep = m.timestamp
                let s = self.mouse.step(rate: .init(x: m.rotationRate.x, y: m.rotationRate.y, z: m.rotationRate.z), gravity: .init(x: m.gravity.x, y: m.gravity.y, z: m.gravity.z), seconds: dt)
                self.tv.move(dx: s.dx, dy: s.dy)
            }
        }
    }
}

/// The TV's approval key and certificate fingerprint, kept in the Keychain on this iPhone only.
enum Saved {
    private static func query(_ n: String) -> [CFString: Any] { [kSecClass: kSecClassGenericPassword, kSecAttrService: "tv-remote", kSecAttrAccount: n] }
    static func write(_ n: String, _ v: String) {
        SecItemDelete(query(n) as CFDictionary); var q = query(n); q[kSecValueData] = Data(v.utf8); q[kSecAttrAccessible] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        SecItemAdd(q as CFDictionary, nil)
    }
    static func read(_ n: String) -> String? {
        var q = query(n), r: CFTypeRef?; q[kSecReturnData] = true
        return SecItemCopyMatching(q as CFDictionary, &r) == errSecSuccess ? (r as? Data).map { String(decoding: $0, as: UTF8.self) } : nil
    }
    static func clear() { for n in ["key", "certificate"] { SecItemDelete(query(n) as CFDictionary) } }
}
