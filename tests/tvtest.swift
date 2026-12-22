// Runs the app's own TV connection from the Mac. Usage: tvtest <tv address> <key file> pair|commands...
import Foundation
@main struct T {
    static func main() {
        setvbuf(stdout, nil, _IONBF, 0)
        let a = CommandLine.arguments, file = URL(fileURLWithPath: a[2]), saved = (try? String(contentsOf: file, encoding: .utf8))?.split(separator: "\n").map(String.init)
        let t0 = Date(), tv = TVLink(); var last = "", ran = false
        tv.onPaired = { k, c in FileManager.default.createFile(atPath: file.path, contents: Data((k + "\n" + c).utf8), attributes: [.posixPermissions: 0o600]) }
        tv.onChange = {
            let s = "\(tv.status.state) screen \(tv.status.screenOn ? "on" : "off") textbox \(tv.status.textBoxOpen)"; if s != last { last = s; print(String(format: "%5.1fs ", Date().timeIntervalSince(t0)) + s + (tv.status.state == .offline ? " (" + tv.status.lastError + ")" : "")) }
            if tv.status.state == .refused || tv.status.state == .wrongTV || tv.status.state == .offline { exit(1) }
            if tv.status.state == .ready && !ran { ran = true; DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { run(Array(a.dropFirst(3))) } }
        }
        func run(_ c: [String]) {
            guard let f = c.first else { print("done"); exit(0) }
            var wait = 0.6; let p = f.split(separator: ":", maxSplits: 1).map(String.init), v = p.count > 1 ? p[1] : ""
            switch p[0] {
            case "pair": print("connected and approved")
            case "sweep": for i in 0..<60 { DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) / 60) { tv.move(dx: i < 30 ? 12 : -12, dy: 0) } }; wait = 1.4
            case "press": if let b = TVLink.Button(rawValue: v) { tv.press(b) }
            case "click": tv.click()
            case "type": tv.type(v)
            case "erase": tv.erase(Int(v) ?? 1)
            case "screen": tv.setScreen(on: v == "on") { print("screen \(v): \($0 ? "ok" : "REFUSED")") }; wait = 2.5
            case "ask": tv.ask(v) { print(v, $0.map { "\($0)".replacingOccurrences(of: "\n", with: " ") } ?? "REFUSED") }
            case "wait": wait = Double(v) ?? 1
            default: print("unknown", f)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + wait) { run(Array(c.dropFirst())) }
        }
        tv.connect(host: a[1], key: saved?.first, certificate: saved?.last)
        DispatchQueue.main.asyncAfter(deadline: .now() + 110) { print("gave up waiting"); exit(2) }
        RunLoop.main.run()
    }
}
