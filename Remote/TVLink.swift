import Foundation
import Network
import CryptoKit
import Security

/// Talks to an LG webOS TV over the home network, using LG's own remote connection.
/// Everything runs on `queue`; `onChange` is called on the main queue.
final class TVLink {
    enum State: Equatable { case offline, connecting, needsApproval, ready, refused, wrongTV }
    enum Button: String { case up = "UP", down = "DOWN", left = "LEFT", right = "RIGHT", ok = "ENTER", back = "BACK", home = "HOME", volumeUp = "VOLUMEUP", volumeDown = "VOLUMEDOWN" }

    /// What the app sees. Copied to the main queue after each change.
    struct Status { var state = State.offline, screenOn = true, textBoxOpen = false, lastError = "" }
    private(set) var status = Status()
    var onChange: (() -> Void)?
    /// Called once the TV approves: the key to reuse, and the TV's certificate fingerprint.
    var onPaired: ((_ key: String, _ certificate: String) -> Void)?

    private let queue = DispatchQueue(label: "tv-link")
    private var main: NWConnection?, pointer: NWConnection?
    private var waiting: [String: ([String: Any]?) -> Void] = [:], lasting: [String: ([String: Any]) -> Void] = [:]
    private var now = Status(), registered = false, run = 0
    private var edits: [(path: String, payload: [String: Any])] = [], editing = false, turn = 0, timer = 0
    private var next = 0, host = "", key: String?, pinned: String?, seen: String?, pointerReady = false

    func connect(host: String, key: String?, certificate: String?) {
        queue.async { [self] in
            closeAll(); self.host = host; self.key = key; pinned = certificate; seen = nil
            guard let url = URL(string: "wss://\(host):3001/") else { return set(.offline) }
            set(.connecting)
            let c = open(url); main = c
            c.stateUpdateHandler = { [weak self, weak c] s in
                guard let self, let c, self.main === c else { return }
                switch s {
                case .ready: self.register(); self.read(c) { self.handle($0) }
                case .waiting(let e), .failed(let e): self.lost("\(e)")
                default: break
                }
            }
            c.start(queue: queue)
            limit(c)
        }
    }
    /// Gives up if a connection is still not usable after six seconds.
    private func limit(_ c: NWConnection?) {
        timer += 1; let t = timer // only the newest limit counts
        queue.asyncAfter(deadline: .now() + 6) { [weak self, weak c] in
            guard let self, let c, self.timer == t, self.main === c, self.now.state == .connecting else { return }
            self.lost()
        }
    }
    func disconnect() { queue.async { self.closeAll(); self.set(.offline) } }

    // MARK: controls

    func move(dx: Int, dy: Int) {
        guard dx != 0 || dy != 0 else { return }
        point("type:move\ndx:\(dx)\ndy:\(dy)\ndown:0\n\n")
        // A tap still waiting for typing would now land somewhere else, so drop it.
        queue.async { [self] in edits.removeAll { $0.payload["message"] as? String == TVLink.tap } }
    }
    private static let tap = "type:click\n\n"
    func click() { afterEdits(TVLink.tap) }
    func press(_ b: Button) {
        let m = "type:button\nname:\(b.rawValue)\n\n"
        switch b {
        case .volumeUp, .volumeDown: point(m) // nothing to do with text
        case .left, .right, .up, .down: afterEdits(m, for: 0.3) // held arrows must not pile up
        default: afterEdits(m)
        }
    }
    func type(_ text: String) {
        queue.async { [self] in
            if let l = edits.last, l.path == "insertText", let t = l.payload["text"] as? String { edits[edits.count - 1].payload["text"] = t + text } else { edits.append(("insertText", ["text": text, "replace": 0])) }
            nextEdit()
        }
    }
    /// Drops text that is still waiting before asking the TV to delete.
    /// webOS 4 removes one letter per request, whatever count it is given.
    func erase(_ count: Int) {
        queue.async { [self] in
            var n = max(0, count)
            while n > 0, let l = edits.last, l.path == "insertText", let t = l.payload["text"] as? String {
                if t.count > n { edits[edits.count - 1].payload["text"] = String(t.dropLast(n)); n = 0 } else { n -= t.count; edits.removeLast() }
            }
            for _ in 0..<n { edits.append(("deleteCharacters", ["count": 1])) }
            nextEdit()
        }
    }
    func enter() { queue.async { [self] in edits.append(("sendEnterKey", [:])); nextEdit() } }
    /// Taps and keys wait for typing to finish, so Search never runs on half the text.
    private func afterEdits(_ message: String, for life: Double = 60) {
        queue.async { [self] in
            if editing || !edits.isEmpty { edits.append(("pointer", ["message": message, "until": Date().addingTimeInterval(life)])) } else { point(message) }
        }
    }
    /// Edits go one at a time with a short gap: the TV drops some when they arrive together.
    private func nextEdit() {
        guard !editing, !edits.isEmpty else { return }
        guard registered else { edits = []; return }
        while let k = edits.first, k.path == "pointer" {
            edits.removeFirst()
            if let u = k.payload["until"] as? Date, u > Date() { point(k.payload["message"] as? String ?? "") }
        }
        guard !edits.isEmpty else { return }
        let e = edits.removeFirst()
        editing = true; turn += 1
        let mine = run, t = turn
        func release(after s: Double) {
            queue.asyncAfter(deadline: .now() + s) { [weak self] in
                guard let self, self.run == mine, self.turn == t, self.editing else { return }
                self.editing = false; self.nextEdit()
            }
        }
        ask("com.webos.service.ime/" + e.path, e.payload) { _ in release(after: 0.08) }
        release(after: 2) // a lost reply must not stop typing
    }
    /// Screen and sound only: the TV stays on the network, so it can be switched back on from here.
    func setScreen(on: Bool, done: ((Bool) -> Void)? = nil) {
        let name = on ? "turnOnScreen" : "turnOffScreen", mode = ["standbyMode": "active"]
        func finish(_ r: [String: Any]?) {
            guard r != nil else { done?(false); return }
            now.screenOn = on; tell()
            ask("audio/setMute", ["mute": !on]) { m in done?(m != nil) }
        }
        // webOS 4 and older use the first name, newer TVs the second.
        ask("com.webos.service.tv.power/" + name, mode) { [weak self] r in
            if r != nil { finish(r) } else { self?.ask("com.webos.service.tvpower/power/" + name, mode, reply: finish) }
        }
    }
    func powerOff() { ask("system/turnOff") }

    func ask(_ path: String, _ payload: [String: Any] = [:], reply: (([String: Any]?) -> Void)? = nil) {
        queue.async { [self] in
            guard registered else { reply?(nil); return }
            let id = newID(); if let reply { waiting[id] = reply }
            send(["type": "request", "id": id, "uri": "ssap://" + path, "payload": payload])
        }
    }

    // MARK: connection

    private func open(_ url: URL) -> NWConnection {
        let tls = NWProtocolTLS.Options(), mine = run
        // The TV signs its own certificate, so the first one seen is remembered and any other is refused later.
        sec_protocol_options_set_verify_block(tls.securityProtocolOptions, { [weak self] _, trust, done in
            guard let self, self.run == mine, let chain = SecTrustCopyCertificateChain(sec_trust_copy_ref(trust).takeRetainedValue()) as? [SecCertificate], let leaf = chain.first else { return done(false) }
            let print = SHA256.hash(data: SecCertificateCopyData(leaf) as Data).map { String(format: "%02x", $0) }.joined()
            if let p = self.pinned ?? self.seen, p != print { self.closeAll(); self.set(.wrongTV); return done(false) }
            self.seen = print; done(true)
        }, queue)
        let tcp = NWProtocolTCP.Options(); tcp.noDelay = true; tcp.enableKeepalive = true; tcp.keepaliveIdle = 5; tcp.keepaliveInterval = 3; tcp.keepaliveCount = 2
        let p = NWParameters(tls: tls, tcp: tcp), ws = NWProtocolWebSocket.Options(); ws.autoReplyPing = true
        p.defaultProtocolStack.applicationProtocols.insert(ws, at: 0)
        return NWConnection(to: .url(url), using: p)
    }
    private func read(_ c: NWConnection, _ got: @escaping ([String: Any]) -> Void) {
        c.receiveMessage { [weak self, weak c] data, context, _, error in
            guard let self, let c, c === self.main || c === self.pointer else { return }
            if let error { return self.lost("\(error)") }
            // Pings arrive here too, often empty, so only a real close message or a missing one ends the connection.
            guard let m = context?.protocolMetadata(definition: NWProtocolWebSocket.definition) as? NWProtocolWebSocket.Metadata else { return self.lost("closed by the TV") }
            if m.opcode == .close { return self.lost("closed by the TV, code \(m.closeCode)") }
            if let data, let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any] { got(o) }
            if c === self.main || c === self.pointer { self.read(c, got) }
        }
    }
    private func write(_ text: String, to c: NWConnection?) {
        let m = NWProtocolWebSocket.Metadata(opcode: .text)
        c?.send(content: Data(text.utf8), contentContext: .init(identifier: "text", metadata: [m]), isComplete: true, completion: .idempotent)
    }
    private func send(_ o: [String: Any]) { if let d = try? JSONSerialization.data(withJSONObject: o) { write(String(decoding: d, as: UTF8.self), to: main) } }
    private func point(_ s: String) { queue.async { if self.pointerReady { self.write(s, to: self.pointer) } } }
    private func newID() -> String { next += 1; return "r\(next)" }

    private func register() {
        var p: [String: Any] = ["forcePairing": false, "pairingType": "PROMPT", "manifest": ["manifestVersion": 1, "appVersion": "1.0", "permissions":
            ["CONTROL_POWER", "CONTROL_AUDIO", "CONTROL_INPUT_TEXT", "CONTROL_MOUSE_AND_KEYBOARD", "CONTROL_TV_SCREEN", "READ_POWER_STATE"]]]
        if let key { p["client-key"] = key }
        send(["type": "register", "id": "register", "payload": p])
    }
    private func handle(_ o: [String: Any]) {
        let id = o["id"] as? String ?? "", type = o["type"] as? String ?? "", p = o["payload"] as? [String: Any] ?? [:]
        if id == "register" {
            if type == "registered" {
                if let k = p["client-key"] as? String, let c = seen { key = k; DispatchQueue.main.async { self.onPaired?(k, c) } }
                registered = true; set(.connecting); limit(main); started()
            } else if type == "error" { closeAll(); set(.refused) } else if p["pairingType"] != nil { set(.needsApproval) }
            return
        }
        let ok = type != "error" && p["returnValue"] as? Bool != false
        if let l = lasting[id] { if ok { l(p) } } else if let w = waiting.removeValue(forKey: id) { w(ok ? p : nil) }
    }
    private func started() {
        ask("com.webos.service.networkinput/getPointerInputSocket") { [weak self] r in
            guard let self, self.registered else { return }
            // Some TVs leave the port out of this address.
            guard let path = r?["socketPath"] as? String, var parts = URLComponents(string: path), parts.host == self.host else { return self.lost("no pointer: \(r ?? [:])") }
            parts.scheme = "wss"; parts.port = 3001; guard let u = parts.url else { return self.lost("no pointer") }
            let c = self.open(u); self.pointer = c
            c.stateUpdateHandler = { [weak self, weak c] s in
                guard let self, let c, self.pointer === c else { return }
                switch s { case .ready: self.pointerReady = true; self.read(c) { _ in }; self.set(.ready); case .failed(let e), .waiting(let e): self.lost("pointer: \(e)"); default: break }
            }
            c.start(queue: self.queue)
        }
        follow("com.webos.service.ime/registerRemoteKeyboard") { [weak self] p in
            guard let self, let w = p["currentWidget"] as? [String: Any] else { return }
            self.now.textBoxOpen = w["focus"] as? Bool ?? false; self.tell()
            if !self.now.textBoxOpen { self.edits = [] } // nowhere left for them to go
        }
        follow("com.webos.service.tvpower/power/getPowerState") { [weak self] p in
            guard let self, let s = p["state"] as? String else { return }
            self.now.screenOn = s != "Screen Off"; self.tell()
        }
    }
    private func follow(_ path: String, _ got: @escaping ([String: Any]) -> Void) {
        let id = newID(); lasting[id] = got
        send(["type": "subscribe", "id": id, "uri": "ssap://" + path, "payload": ["subscribe": true]])
    }
    private func lost(_ why: String = "no answer") { closeAll(); now.lastError = why; set(.offline) }
    private func closeAll() {
        let a = main, b = pointer; main = nil; pointer = nil; pointerReady = false; registered = false; run += 1; edits = []; editing = false; now.textBoxOpen = false; lasting = [:]
        a?.cancel(); b?.cancel(); let w = waiting; waiting = [:]; w.values.forEach { $0(nil) }
    }
    private func set(_ s: State) { now.state = s; tell() }
    private func tell() { let copy = now; DispatchQueue.main.async { self.status = copy; self.onChange?() } }
}
