import CoreGraphics
import Foundation
import simd

/// 畫面上的一點對應到貓身上的哪裡。形狀和花紋座標的算法跟 Shader.swift 一樣，改那邊時這裡要一起改；
/// scripts/check/panel/testPaint.swift 會拿實際畫出來的圖比對。
struct CoatSkin {
    /// Rig 算好的骨架點
    let u: [V4]
    init(_ rig: Rig) { u = rig.uniforms }

    private func at(_ i: Int) -> V3 { V3(u[i].x, u[i].y, u[i].z) }
    private var big: Float { u[52].x }      // 頭的倍率
    private var thick: Float { u[52].w }    // 腿的粗細

    // MARK: 形狀（到表面的距離）

    private static func smin(_ a: Float, _ b: Float, _ k: Float) -> Float { let h = max(k - abs(a - b), 0) / k; return min(a, b) - h * h * k * 0.25 }
    /// 一節骨頭：到表面的距離、靠近哪一端（0–1）
    private static func cap(_ p: V3, _ a: V3, _ ra: Float, _ b: V3, _ rb: Float) -> (d: Float, h: Float) {
        let pa = p - a, ba = b - a, h = clamp01(simd_dot(pa, ba) / max(simd_dot(ba, ba), 1e-6))
        return (simd_length(pa - ba * h) - lerp(ra, rb, h), h)
    }
    private func bone(_ p: V3, _ i: Int) -> (d: Float, h: Float) { Self.cap(p, at(i), u[i].w, at(i + 1), u[i + 1].w) }
    private func neck(_ p: V3) -> (d: Float, h: Float) {
        let k = u[53].z; return Self.cap(p, at(8), 0.098 * k, at(9) - (at(10) + at(12)) * (0.07 * big), 0.086 * k)
    }
    private func spine(_ p: V3) -> Float { Self.smin(Self.smin(bone(p, 6).d, bone(p, 7).d, 0.05), neck(p).d, 0.08) }
    private func toe(_ p: V3, _ i: Int) -> Float { simd_length((p - at(16 + i * 3) - V3(0.022, 0, -0.002) * thick) * V3(0.88, 1, 1)) - 0.050 * thick }
    private func leg(_ p: V3, _ i: Int) -> Float { Self.smin(Self.smin(bone(p, 14 + i * 3).d, bone(p, 15 + i * 3).d, 0.03), toe(p, i), 0.02) }
    private func tail(_ p: V3) -> (d: Float, u: Float) {
        var m: Float = 1e9, at: Float = 0
        for i in 0..<7 { let c = bone(p, 26 + i); if c.d < m { m = c.d; at = (Float(i) + c.h) / 7 } }
        return (m, at)
    }
    private func toHead(_ p: V3) -> V3 { let d = p - at(9); return V3(simd_dot(d, at(10)), simd_dot(d, at(11)), simd_dot(d, at(12))) / big }
    private func skull(_ p: V3) -> Float {
        // 跟 Shader 的 dSkull 一致（fork form：圓寬頭、滿頰、短嘴）
        let q = toHead(p), m = V3(q.x, abs(q.y), q.z)
        var d = simd_length(q * V3(0.98, 0.86, 1.02) - V3(0, 0, 0.012)) - 0.198
        d = Self.smin(d, simd_length(m - V3(0.048, 0.090, -0.062)) - 0.112, 0.085)
        return Self.smin(d, simd_length(m - V3(0.130, 0.018, -0.062)) - 0.040, 0.055) * big
    }
    private static func tri(_ p: V3, _ a: V3, _ b: V3, _ c: V3) -> Float {
        let ba = b - a, pa = p - a, cb = c - b, pb = p - b, ac = a - c, pc = p - c, n = simd_cross(ba, ac)
        func side(_ e: V3, _ v: V3) -> Float { simd_dot(simd_cross(e, n), v) < 0 ? -1 : 1 }
        func edge(_ e: V3, _ v: V3) -> Float { simd_length_squared(e * clamp01(simd_dot(e, v) / simd_length_squared(e)) - v) }
        if side(ba, pa) + side(cb, pb) + side(ac, pc) < 2 { return sqrt(min(edge(ba, pa), edge(cb, pb), edge(ac, pc))) }
        return abs(simd_dot(n, pa)) / simd_length(n)
    }
    private func ear(_ p: V3, _ s: Int) -> Float {
        // 跟 Shader 的 dEar 一致（fork form：兩個交叉三角形共用耳尖）
        let A = at(46 + s * 3), B = at(47 + s * 3), T = at(48 + s * 3)
        let M = (A + B) * 0.5, axis = B - A
        let perp = simd_normalize(V3(-axis.y, axis.x, 0)) * simd_length(axis) * 0.38
        return Self.smin(Self.tri(p, A, B, T), Self.tri(p, M + perp, M - perp, T), 0.035) - 0.033
    }
    private func distance(_ p: V3) -> Float {
        let far = simd_length(p - V3(0.03, 0, 0.38)) - u[52].z; if far > 0.25 { return far }
        let torso = spine(p); var body = torso
        for i in 0..<4 {
            // 跟 Shader 的 mapD 一致：腿外接球（中心 u[55+i]、半徑 u[55+i].w）夠遠就跳過這條腿
            let dm = simd_length(p - at(55 + i)), lb: Float = dm > u[55 + i].w ? 0.88 * (dm - u[55 + i].w) - 0.0125 : -1e9
            if Self.smin(torso, lb, 0.05) < body { body = min(body, Self.smin(torso, leg(p, i), 0.05)) }
        }
        // 跟 Shader 的 mapD 一致：尾巴外接球（中心 u[29]、半徑 u[53].w）夠遠就跳過 7 節膠囊
        let tailLB = simd_length(p - at(29)) - u[53].w
        if Self.smin(torso, tailLB, 0.035) < body { body = min(body, Self.smin(torso, tail(p).d, 0.035)) }
        let near = simd_length(p - at(9)) - u[53].x; if near > body { return body }
        // 跟 Shader 的 mapD 一致：耳朵外接球（半徑在 Rig 寫進第一個耳點的 w）夠遠就跳過三角形距離
        let head = skull(p); var earD: Float = 1e9
        for s in 0..<2 {
            let o = 46 + s * 3
            let lb = simd_length(p - (at(o) + at(o + 1) + at(o + 2)) / 3) - u[o].w
            if lb < head + 0.03 && (head < body + 0.02 || lb < body + 0.02) { earD = min(earD, ear(p, s)) }
        }
        return Self.smin(body, Self.smin(head, earD, 0.03), 0.012)
    }

    /// 畫面上的一點打到貓身上的哪裡；s 是離畫面中心多遠（單位，y 往上）。沒打到是 nil
    func hit(_ s: V2) -> V3? {
        let X = at(2), Y = at(3), Z = at(4), sb = u[1].x, cb = u[1].y, x = s.x + u[1].z, y = s.y + u[1].w
        let fwd = Y * cb - Z * sb, from = X * x + (Y * sb + Z * cb) * y + at(5) - fwd * 2.2
        var t: Float = 0
        for _ in 0..<72 where t < 4.6 {
            let d = distance(from + fwd * t); if d < 0.0012 { return from + fwd * t }
            t += max(d * 0.85, 0.003)
        }
        return nil
    }

    // MARK: 花紋座標

    /// 耳朵的座標：u 是 0 根 1 尖、w 是 -1 內緣 1 外緣（跟 Shader material 的 eu/w 一致；fork form 沒有粉紅內耳，整隻耳都能畫）
    private func earSpot(_ p: V3, _ s: Int) -> (u: Float, w: Float, high: Float, wide: Float) {
        let A = at(46 + s * 3), B = at(47 + s * 3), T = at(48 + s * 3), mid = (A + B) * 0.5
        let ab = simd_normalize(B - A), nr = simd_normalize(simd_cross(B - A, T - A)) * (s == 0 ? 1 : -1)
        var up = simd_normalize(simd_cross(nr, ab)); if simd_dot(up, T - mid) < 0 { up = -up }
        let high = simd_dot(T - mid, up), e = clamp01(simd_dot(p - mid, up) / high), wide = simd_length(B - A) * 0.5 * (1 - e) + 0.016
        let w = (simd_dot(p - mid, ab) - simd_dot(T - mid, ab) * e) / wide
        return (e, w, high, wide)
    }
    /// 繞著一節骨頭的角度，跟離骨頭多遠
    private static func around(_ r: V3, _ axis: V3) -> (angle: Float, far: Float) {
        let up = simd_normalize(simd_cross(axis, V3(0, 1, 0))), left = simd_cross(up, axis), q = r - axis * simd_dot(r, axis)
        return (atan2(simd_dot(q, left), simd_dot(q, up)) * 180 / .pi, simd_length(q))
    }

    /// 以 p 為中心、半徑 r 的一個圓點，畫到每個碰得到的部位。回傳各部位貼圖上的封閉輪廓（像素）
    func dab(_ p: V3, _ r: Float) -> [(part: Int, ring: [CGPoint])] {
        var out: [(part: Int, ring: [CGPoint])] = []
        let near = min(ear(p, 0), ear(p, 1)), s = ear(p, 0) < ear(p, 1) ? 0 : 1, dh = skull(p)
        let a = bone(p, 6), b = bone(p, 7), c = neck(p), t = tail(p), legs = (0..<4).map { (hi: bone(p, 14 + $0 * 3), lo: bone(p, 15 + $0 * 3), toe: toe(p, $0)) }
        // 部位相接的地方表面會鼓起來，離哪個部位都有一點距離；最近的那個算 0，很細的筆才畫得到
        let swell = max(0, min(min(a.d, b.d, c.d), min(dh, near, t.d), legs.map { min($0.hi.d, $0.lo.d, $0.toe) }.min()!))
        let spot = earSpot(p, s)

        /// 離這個部位 d 時，圓點碰到它的半徑；碰不到是 nil
        func reach(_ d: Float) -> Float? { let h = max(d - swell, 0); return h < r * 0.85 ? sqrt(r * r - h * h) : nil }
        /// 圓筒形的部位：u 沿著骨頭、v 繞一圈。long 是 u 走 1 等於多長；past 是超出這一節多遠，圓點只有一部分在這一節上
        func wrap(_ part: Int, _ u0: Float, _ v0: Float, far: Float, long: Float, k: Float, _ lo: Float, _ hi: Float, past: Float = 0) {
            guard past < k else { return }
            let k = past > 0 ? sqrt(k * k - past * past) : k, du = k / long, dv = k / max(far, 1e-3) * 180 / .pi
            let ring: [V2] = dv > 150 ? [V2(-1, -1), V2(1, -1), V2(1, 1), V2(-1, 1)].map { V2(u0 + $0.x * du, $0.y * 200) }
                : (0..<Self.sides).map { let a = Self.turn($0); return V2(u0 + cos(a) * du, v0 + sin(a) * dv) }
            Self.put(&out, part, ring.map { V2(min(hi, max(lo, $0.x)), $0.y) }, v0 + dv, v0 - dv, dv > 150)
        }
        /// 圓頭：以 c 為中心的球面。圓點邊上的每一點各自換成（u, 角度），畫在貼圖外側的那一段。ends 是那一段的兩頭
        func ball(_ part: Int, _ c: V3, k: Float, ends: (Float, Float), _ at: (V3) -> V2) {
            let n = simd_normalize(p - c), e1 = simd_normalize(simd_cross(n, abs(n.y) < 0.9 ? V3(0, 1, 0) : V3(1, 0, 0))), e2 = simd_cross(n, e1)
            var ring = (0..<Self.sides).map { let t = Self.turn($0); return at(p + (e1 * cos(t) + e2 * sin(t)) * k) }
            for i in 1..<ring.count { ring[i].y = ring[i - 1].y + Self.short(ring[i].y - ring[i - 1].y) }
            let turned = ring.last!.y + Self.short(ring[0].y - ring.last!.y) - ring[0].y
            if abs(turned) > 180 {
                // 正中央包在圓點裡：貼圖上是整條，一直蓋到頭
                let f = ring[0], mid = at(p).x, edge = abs(mid - ends.0) < abs(mid - ends.1) ? ends.0 : ends.1
                ring += [V2(f.x, f.y + turned), V2(edge, f.y + turned), V2(edge, f.y)]
            }
            Self.put(&out, part, ring, ring.map(\.y).max()!, ring.map(\.y).min()!, false)
        }
        // 軀幹。脖子的座標從 1 開始，跟背部不連續，分開算
        let axis = (6..<9).map { simd_normalize(at($0 + 1) - at($0) + V3(1e-4, 0, 0)) }
        let rear = simd_dot(at(6) - p, axis[0]), front = simd_dot(p - at(8), axis[1]), under = simd_dot(at(8) - p, axis[2])
        if let k = reach(min(a.d, b.d)) {
            let low = a.d < b.d, i = low ? 6 : 7, v = Self.around(p - at(i), axis[i - 6])
            wrap(0, low ? a.h * 0.5 : 0.5 + b.h * 0.5, v.angle, far: v.far, long: simd_length(at(i + 1) - at(i)) * 2, k: k, -0.005, 1.0, past: low ? rear : front)
            if low, rear > -k {   // 屁股
                ball(0, at(6), k: k, ends: (-0.1, 0)) { let s = simd_dot(simd_normalize(at(6) - $0), axis[0]); return V2(s > 0 ? -0.015 - 0.07 * s : -0.005, Self.around($0 - at(6), axis[0]).angle) }
            }
        }
        if let k = reach(c.d) {
            let v = Self.around(p - at(8), axis[2])
            wrap(0, 1 + c.h * 0.4, v.angle, far: v.far, long: simd_length(at(9) - (at(10) + at(12)) * (0.07 * big) - at(8)) * 2.5, k: k, 1.0, 1.5, past: under)
        }
        if let k = reach(min(b.d, c.d)), b.d < c.d ? front > -k : under > -k {   // 胸口
            ball(0, at(8), k: k, ends: (1.62, 1.505)) { V2(1.605 - 0.09 * (0.5 + 0.5 * simd_dot(simd_normalize($0 - at(8)), axis[2])), Self.around($0 - at(8), axis[2]).angle) }
        }
        for i in 0..<4 {
            let o = 14 + i * 3, (hi, lo, foot) = legs[i], side: Float = i % 2 == 0 ? 1 : -1
            /// 繞著第 j 節骨頭的角度，跟離骨頭多遠
            func spin(_ x: V3, _ j: Int) -> (angle: Float, far: Float) {
                let d = simd_normalize(at(j + 1) - at(j)), q = (x - at(j)) - d * simd_dot(x - at(j), d); return (atan2(q.x, q.y * side) * 180 / .pi, simd_length(q))
            }
            if let k = reach(min(hi.d, lo.d)) {
                let j = hi.d < lo.d ? o : o + 1, v = spin(p, j), long = simd_length(at(j + 1) - at(j)), d = (at(j + 1) - at(j)) / long, root = simd_dot(at(o) - p, d)
                if j == o { wrap(2 + i, hi.h * 0.5, v.angle, far: v.far, long: long / 0.5, k: k, -0.005, 0.97, past: root) } else { wrap(2 + i, 0.5 + lo.h * 0.45, v.angle, far: v.far, long: long / 0.45, k: k, 0, 0.97) }
                if j == o, root > -k {   // 大腿根
                    ball(2 + i, at(o), k: k, ends: (-0.1, 0)) { let s = simd_dot(simd_normalize(at(o) - $0), d); return V2(s > 0 ? -0.015 - 0.07 * s : -0.005, spin($0, o).angle) }
                }
            }
            if let k = reach(foot) {   // 腳掌
                let toe = at(o + 2) + V3(0.022, 0, -0.002) * thick, d = simd_normalize(at(o + 2) - at(o + 1))
                ball(2 + i, toe, k: k, ends: (1.005, 1.1)) { V2(1.015 + 0.07 * (0.5 + 0.5 * simd_dot(simd_normalize($0 - toe), d)), spin($0, o + 1).angle) }
            }
        }
        // 尾巴只分前後，一筆就是一整圈
        if let k = reach(t.d) {
            let long = (0..<7).reduce(Float(0)) { $0 + simd_length(at(27 + $1) - at(26 + $1)) }, du = k / max(long, 1e-3)
            Self.put(&out, 6, [V2(-1, -1), V2(1, -1), V2(1, 1), V2(-1, 1)].map { V2(t.u + $0.x * du, $0.y * 200) }, 0, 0, true)
        }
        if let k = reach(dh) {
            let q = toHead(p), dir = simd_normalize(q), wide = k / max(simd_length(q) * big, 1e-3)
            let side = simd_normalize(simd_cross(abs(dir.z) < 0.9 ? V3(0, 0, 1) : V3(1, 0, 0), dir)), up = simd_cross(dir, side)
            var ring = (0..<Self.sides).map { i -> V2 in
                let a = Self.turn(i), d = dir * cos(wide) + (side * cos(a) + up * sin(a)) * sin(wide)
                return V2(atan2(d.y, d.x) * 180 / .pi, asin(max(-1, min(1, d.z))) * 180 / .pi)
            }
            // 左右角接起來，不要在正後方跳一圈
            for i in 1..<ring.count { ring[i].x = ring[i - 1].x + Self.short(ring[i].x - ring[i - 1].x) }
            let turned = ring.last!.x + Self.short(ring[0].x - ring.last!.x) - ring[0].x
            if abs(turned) > 180 {
                // 頭頂正中央包在裡面：貼圖上是整條橫的，一直蓋到頂
                let edge: Float = dir.z > 0 ? 100 : -100, first = ring[0]
                ring += [V2(first.x + turned, first.y), V2(first.x + turned, edge), V2(first.x, edge)]
            }
            Self.put(&out, 1, ring, ring.map(\.x).max()!, ring.map(\.x).min()!, false)
        }
        if let k = reach(near) {
            let ring = (0..<Self.sides).map { i -> V2 in let a = Self.turn(i); return V2(spot.u + cos(a) * k / spot.high, spot.w + sin(a) * k / spot.wide) }
            Self.put(&out, 7 + s, ring, 0, 0, true)
        }
        return out
    }
    private static let sides = 28
    private static func turn(_ i: Int) -> Float { Float(i) / Float(sides) * 2 * .pi }
    private static func short(_ a: Float) -> Float { a - 360 * ((a + 180) / 360).rounded(.down) }
    /// 換成貼圖的像素。繞一圈的部位跨過接縫（±180）時，另一邊也要畫一份
    private static func put(_ out: inout [(part: Int, ring: [CGPoint])], _ part: Int, _ ring: [V2], _ hi: Float, _ lo: Float, _ whole: Bool) {
        for turn in whole ? [Float(0)] : [0, -360, 360] where turn == 0 || (turn < 0 ? hi > 180 : lo < -180) {
            out.append((part, ring.map { CoatPaint.pixel(part == 1 ? $0.x + turn : $0.x, part == 1 ? $0.y : $0.y + turn, part) }))
        }
    }
}
