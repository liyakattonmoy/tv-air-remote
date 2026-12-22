import Foundation
@main struct M { static func main() {
    typealias V = AirMouse.Vector; var bad = 0
    func go(_ r: V, _ g: V, _ n: Int = 60) -> (Int, Int) { var m = AirMouse(), x = 0, y = 0; for _ in 0..<n { let s = m.step(rate: r, gravity: g, seconds: 1 / 60); x += s.dx; y += s.dy }; return (x, y) }
    func check(_ n: String, _ ok: Bool, _ got: Any) { print(ok ? "pass" : "FAIL", n, got); if !ok { bad += 1 } }
    let flat = V(z: -1), side = V(x: 1), up = V(y: -1)
    var r = go(V(z: -0.5), flat); check("turn right moves right", r.0 > 300 && abs(r.1) < 5, r)
    r = go(V(z: 0.5), flat); check("turn left moves left", r.0 < -300 && abs(r.1) < 5, r)
    r = go(V(x: 0.5), flat); check("tilt up moves up", r.1 < -300 && abs(r.0) < 5, r)
    r = go(V(x: 0.5), side); check("rolled on its side, still turns sideways", abs(r.0) > 300 && abs(r.1) < 5, r)
    r = go(V(z: 0.5), side); check("rolled on its side, still tilts", abs(r.1) > 300 && abs(r.0) < 5, r)
    r = go(V(y: 1), flat); check("rolling the wrist does nothing", r == (0, 0), r)
    r = go(V(x: 0.5), up); check("upright still tilts", r.1 < -300, r)
    r = go(V(x: 0.01, z: 0.012), flat, 600); check("resting hand stays still", r == (0, 0), r)
    exit(bad == 0 ? 0 : 1)
} }
