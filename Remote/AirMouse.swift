import Foundation

/// Turns the phone's rotation into pointer steps. Works however the phone is rolled in the hand.
struct AirMouse {
    struct Vector { var x = 0.0, y = 0.0, z = 0.0; func dot(_ o: Vector) -> Double { x * o.x + y * o.y + z * o.z } }
    var speed = 1500.0          // TV pixels per radian
    private var vx = 0.0, vy = 0.0, restX = 0.0, restY = 0.0
    init() {}
    mutating func reset() { vx = 0; vy = 0; restX = 0; restY = 0 }

    /// `rate` in radians per second and `gravity` in g, both in the phone's own axes.
    mutating func step(rate: Vector, gravity: Vector, seconds: Double) -> (dx: Int, dy: Int) {
        let g = max(gravity.dot(gravity).squareRoot(), 0.001), up = Vector(x: -gravity.x / g, y: -gravity.y / g, z: -gravity.z / g)
        let l = (up.z * up.z + up.x * up.x).squareRoot()
        let right = l > 0.2 ? Vector(x: up.z / l, z: -up.x / l) : Vector(x: 1) // pointing straight up or down: use the phone's own side
        let turn = -rate.dot(up), tilt = -rate.dot(right)
        let size = (turn * turn + tilt * tilt).squareRoot()
        // Slow movement is damped, which hides hand shake; quick sweeps get a little faster.
        let gain = size < 0.02 ? 0 : min(1, (size - 0.02) / 0.12) * min(1.8, 0.85 + size * 0.35)
        let k = 1 - exp(-seconds / 0.025)
        vx += (turn * gain - vx) * k; vy += (tilt * gain - vy) * k
        restX += vx * speed * seconds; restY += vy * speed * seconds
        let dx = Int(restX), dy = Int(restY); restX -= Double(dx); restY -= Double(dy)
        return (dx, dy)
    }
}
