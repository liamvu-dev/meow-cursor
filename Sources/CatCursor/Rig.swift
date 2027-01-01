import simd

/// 把姿勢算成 shader 要的骨架點。
struct Rig {
    static let camPitch: Float = 27 * .pi / 180
    static let sinB = sin(camPitch), cosB = cos(camPitch)
    /// 畫布中心在貓腳底上方多少（單位）
    static let canvasCenter = V2(0, 0.58)
    static let canvasSpan: Float = 2.5
    /// Fork: desktop sticker outline in pt (thin ink line + thick white
    /// border, approved form). Single source for the desktop cat and
    /// every site that simulates it (Sim, Preview.cat, behaviour/perf
    /// checks) -- they previously kept the pre-fork 0.95/1.9, so the
    /// cover check tested a silhouette 0.35pt thinner per side than
    /// the shipped cat (sim_sticker_border.py). Panel/icon/readme art
    /// keeps its own fixed-unit outline for large artwork.
    static let stickerInkPt: Float = 0.6, stickerBorderPt: Float = 2.6

    var uniforms = [V4](repeating: .zero, count: 60)
    /// 頭頂在螢幕上的位置（相對腳底，單位）
    private(set) var headScreen = V2(0, 0)
    /// Fork: highest ear tip on screen, relative to the head centre
    /// (units). Effects spawn above the ears, and the fork ear is far
    /// taller than the one their fixed offsets were authored for --
    /// chibi tip is 0.47 (front) to 0.56 (profile) above the centre vs
    /// 0.28-0.37 originally (sim_effects_top.py).
    private(set) var earTop: Float = 0

    /// 世界座標（x 右、y 遠、z 高）投影到螢幕
    static func project(_ w: V3) -> V2 { V2(w.x, w.y * sinB + w.z * cosB) }

    /// 第 i 個骨架點在螢幕上的位置（相對腳底，單位）
    func screen(_ i: Int) -> V2 {
        func v(_ i: Int) -> V3 { V3(uniforms[i].x, uniforms[i].y, uniforms[i].z) }
        return Rig.project(simd_float3x3(v(2), v(3), v(4)).transpose * (v(i) - v(5)))
    }

    static func ik(_ s: V3, _ p: V3, _ l1: Float, _ l2: Float, _ bend: V3) -> V3 {
        let d = p - s, len = max(simd_length(d), 1e-4), dir = d / len
        if len >= (l1 + l2) * 0.999 { return s + d * (l1 / (l1 + l2)) }
        let a = max(-l1, min(l1, (l1 * l1 - l2 * l2 + len * len) / (2 * len)))
        let h = sqrt(max(0, l1 * l1 - a * a))
        var n = bend - dir * simd_dot(bend, dir)
        n = simd_length(n) < 1e-4 ? V3(0, 0, 1) : simd_normalize(n)
        return s + dir * a + n * h
    }

    /// 跟另一個骨架比，畫面上最多差幾個單位（寧可多算）。同一隻貓、同樣大小才能比；時間不算，只有暈眩的眼睛用到
    func shift(from o: Rig) -> Float {
        var m: Float = 0
        for i in 1..<min(uniforms.count, o.uniforms.count) {
            // 方向要乘上半徑才是距離：頭、項圈、鈴鐺
            let k: Float = 10...12 ~= i ? 0.36 : i == 61 ? 0.2 : i == 63 ? 0.06 : 1
            m = max(m, simd_reduce_max(abs(uniforms[i] - o.uniforms[i]) * V4(k, k, k, 1)))
        }
        return m
    }

    init(pose p: Pose, yaw: Float, coat: Coat, pixels: V2, unitsPerPixel upp: Float,
         ink: Float, border: Float, time: Float) {
        // ---- 整體旋轉：world = Rz(yaw) * (Rpr * (p - c) + c) + lift ----
        let c = V3(0, 0, 0.27)
        let ry = simd_quatf(angle: p.pitch, axis: V3(0, 1, 0)), rx = simd_quatf(angle: p.roll, axis: V3(1, 0, 0))
        let rpr = simd_float3x3(ry * rx)
        let rz = simd_float3x3(simd_quatf(angle: yaw + p.yaw, axis: V3(0, 0, 1)))
        let inv = rpr.transpose * rz.transpose
        let lift = V3(0, 0, p.lift)
        let t0 = c - rpr.transpose * c - inv * lift

        var u = uniforms
        u[0] = V4(pixels.x, pixels.y, upp, time)
        u[1] = V4(Rig.sinB, Rig.cosB, Rig.canvasCenter.x, Rig.canvasCenter.y)
        u[2] = V4(inv.columns.0, ink); u[3] = V4(inv.columns.1, border); u[4] = V4(inv.columns.2, 0.26)
        u[5] = V4(t0, p.eyeOpen)

        // ---- 體型（Physique）：動作照標準骨架寫，這裡換算成這隻貓的比例；全部是 1 時不改任何點 ----
        let g = p.girth, b = coat.physique ?? Physique(), ball = clamp01(g / 0.10)
        /// 縮成球時各部位的差異收回去，球才會圓；keep 是球狀時保留多少差異
        func fit(_ v: Float, _ keep: Float = 0) -> Float { 1 + (v - 1) * (1 - ball * (1 - keep)) }
        let H = fit(b.head, 0.3), W = fit(b.girth, 0.4), L = fit(b.leg), B = fit(b.length), N = fit(b.neck), TH = b.legThick
        let source = p; var p = source
        // 腿長、胖瘦：站著時身體跟著升降，趴著時只讓開變胖的厚度
        func rise(_ z: Float, _ top: Float) -> Float { (L - 1) * max(0, min(z, top) - 0.06) * smooth(0.13, 0.17, z) + 0.12 * (W - 1) * (1 - smooth(0.16, 0.32, z)) }
        p.hip.z += rise(p.hip.z, 0.45); p.chest.z += rise(p.chest.z, 0.42)
        // 身體長度：前半身不動（手要拍得到點擊點），往後、往上延伸
        let longer = (source.chest - source.hip) * (B - 1)
        p.hip.x -= longer.x; p.hip.y -= longer.y
        if longer.z > 0 { p.chest.z += longer.z } else { p.hip.z -= longer.z }
        let dHip = p.hip - source.hip, dChest = p.chest - source.chest, free = 1 - clamp01(p.pin)
        // 腳掌：踩地的不動，舉起來的跟著身體；胖的貓腳站開一點。最後才照 pawTurn 轉，不同體型踏步時才都不會滑
        // Thick legs (fork legThick 2.0) sink authored ground paws
        // below the floor: paw centre z 0.045 minus radius
        // 0.041/0.045*TH = -0.037/-0.045 at TH 2 (harness ground NG).
        // Raise an upright paw centre to its own radius so the toe
        // rests on the ground; TH 1 is unchanged (radius <= pawZ).
        // Rolled/pitched poses (roll, dizzy fall) keep authored paws.
        let pawLevel = (1 - smooth(0.25, 0.6, abs(p.roll))) * (1 - smooth(0.2, 0.5, abs(p.pitch)))
        func paw(_ q: V3, _ d: V3, _ free: Float, _ side: Float, _ turn: Float, _ radius: Float) -> V3 {
            var v = q + V3(d.x, d.y + side * 0.04 * (W - 1) * free, d.z * smooth(0.10, 0.35, q.z) * free)
            if v.z < radius { v.z = lerp(v.z, radius, pawLevel) }
            return V3(v.x * cos(turn) - v.y * sin(turn), v.x * sin(turn) + v.y * cos(turn), v.z)
        }
        p.pawFL = paw(p.pawFL, dChest, free, 1, p.pawTurn[0], 0.041 * TH); p.pawFR = paw(p.pawFR, dChest, free, -1, p.pawTurn[1], 0.041 * TH)
        p.pawHL = paw(p.pawHL, dHip, 1, 1, p.pawTurn[2], 0.045 * TH); p.pawHR = paw(p.pawHR, dHip, 1, -1, p.pawTurn[3], 0.045 * TH)
        // 脖子拉長一點，後頸的花紋才不會被頭擋住；縮成球時不拉。頭變大時也往外移，下巴才不會埋進胸口
        let neckDir = simd_normalize(source.head - source.chest + V3(1e-4, 0, 0))
        let neck = neckDir * (0.045 * clamp01(1 - g * 12) + 0.35 * (N - 1) + 0.12 * (H - 1))
        p.head += dChest + V3(0, 0, 0.17 * (H - 1) * (1 - smooth(0.25, 0.45, source.head.z)))

        // ---- 脊椎 ----
        var mid = (p.hip + p.chest) * 0.5
        let sd = simd_normalize(p.chest - p.hip + V3(1e-4, 0, 0))
        let up = simd_normalize(simd_cross(sd, V3(0, 1, 0))), left = simd_cross(up, sd)
        mid += up * p.arch
        u[6] = V4(p.hip, 0.120 * W + g); u[7] = V4(mid, 0.114 * W + g); u[8] = V4(p.chest, 0.118 * W + g)

        // ---- 頭 ----
        let hq = simd_quatf(angle: p.headYaw, axis: V3(0, 0, 1)) * simd_quatf(angle: -p.headPitch, axis: V3(0, 1, 0))
            * simd_quatf(angle: p.headRoll, axis: V3(1, 0, 0))
        let hm = simd_float3x3(hq)
        let hf = hm.columns.0, hl = hm.columns.1, hu = hm.columns.2
        let head = p.head + neck
        u[9] = V4(head, 0.196 * H)
        u[10] = V4(hf, p.eyeHappy); u[11] = V4(hl, p.mouth); u[12] = V4(hu, p.earBack)
        u[13] = V4(p.lookY, p.lookZ, p.dizzy, 0)

        // ---- 腿 ----
        let fs = p.chest + sd * 0.02 - up * 0.05, hs = p.hip - sd * 0.02 - up * 0.04
        let hindBend = simd_normalize(V3(1, 0, 0) + V3(-0.4, 0, 1.4) * p.kneeUp)
        let paws = [p.pawFL, p.pawFR, p.pawHL, p.pawHR]
        // 手肘和膝蓋不會彎到地面以下，趴著時前臂才會平貼地面；翻身、滾動時不管
        let level = (1 - smooth(0.25, 0.6, abs(p.roll))) * (1 - smooth(0.2, 0.5, abs(p.pitch)))
        for i in 0..<4 {
            let side: Float = i % 2 == 0 ? 1 : -1, front = i < 2
            let s = (front ? fs : hs) + left * (side * (front ? 0.070 : 0.075) * (1 + 0.6 * (W - 1)))
            var k = Rig.ik(s, paws[i], (front ? 0.18 : 0.19) * L, (front ? 0.18 : 0.19) * L, front ? V3(-1, 0, 0) : hindBend)
            let ground = (front ? 0.045 : 0.050) * TH - p.lift
            if k.z < ground { k.z = lerp(k.z, ground, level) }
            u[14 + i * 3] = V4(s, (front ? 0.060 : 0.066) * TH)
            u[15 + i * 3] = V4(k, (front ? 0.045 : 0.050) * TH)
            u[16 + i * 3] = V4(paws[i], (front ? 0.041 : 0.045) * TH)
        }
        // Leg bounding spheres (centre u[55+i].xyz, radius u[55+i].w) so
        // Shader/CoatSkin can skip a leg's 2 capsules + toe when it cannot
        // affect the smin result. Radius covers the 3 leg points plus the
        // thickest leg radius, and the round toe sphere; see sim_leg_bound.py.
        for i in 0..<4 {
            func at(_ j: Int) -> V3 { V3(u[j].x, u[j].y, u[j].z) }
            let o = 14 + i * 3, m = (at(o) + at(o + 2)) * 0.5
            let toe = at(o + 2) + V3(0.012, 0, -0.002) * TH
            let r = max(max(simd_length(at(o) - m), simd_length(at(o + 1) - m), simd_length(at(o + 2) - m))
                        + max(u[o].w, u[o + 1].w, u[o + 2].w),
                        simd_length(toe - m) + 0.046 * TH)
            u[55 + i] = V4(m, r)
        }

        // ---- 尾巴 ----
        let segment = 0.088 * fit(b.tail), tailRoot = p.hip - sd * 0.09 + up * (0.055 * W)
        var tp = tailRoot
        var pi = p.tailPitch, ya = p.tailYaw
        let upright = abs(p.roll) < 0.6 && abs(p.pitch) < 0.4
        // 長身體加長尾巴往後伸直時會超出畫布，超過的部分縮短
        var flat = V2(tailRoot.x, tailRoot.y), a = pi, w = ya
        for _ in 0..<7 { flat += V2(-cos(a) * cos(w), cos(a) * sin(w)) * segment; a += p.tailCurl; w += p.tailYawCurl }
        let start = simd_length(V2(tailRoot.x, tailRoot.y)), room = Rig.canvasSpan / 2 - 0.04 - 0.05 * b.tailThick
        let shrink = simd_length(flat) > room ? max(0.3, (room - start) / (simd_length(flat) - start)) : 1
        for i in 0..<8 {
            u[26 + i] = V4(tp, (i == 0 ? 0.046 : lerp(0.043, 0.034, Float(i) / 7)) * b.tailThick)
            tp += V3(-cos(pi) * cos(ya), cos(pi) * sin(ya), sin(pi)) * (segment * shrink)
            if upright { tp.z = max(tp.z, 0.045 * b.tailThick) }
            pi += p.tailCurl; ya += p.tailYawCurl
        }

        // ---- 顏色 ----
        u[42] = V4(Coat.rgb(coat.eye), 1); u[43] = V4(Coat.rgb(coat.nose), 1); u[54] = V4(Coat.rgb(coat.eyeR ?? coat.eye), 1)
        u[44] = V4(Coat.rgb(coat.earInner), 1); u[45] = V4(0.20, 0.16, 0.16, 1)

        // ---- 耳朵（左、右各三點：內側根、外側根、尖）----
        func headPt(_ x: Float, _ y: Float, _ z: Float) -> V3 { head + (hf * x + hl * y + hu * z) * H }
        let E = fit(b.ear, 0.5), open = fit(b.earSpread) - 1
        var tipReach: Float = 0
        for s in 0..<2 {
            let k: Float = s == 0 ? 1 : -1, e = p.earBack
            // Fork form: a rounded cone, not a triangle. A/B only set the
            // cone base (centre = midpoint, radius = 0.50*|B-A| in the
            // shader; A/B widened 2027-01-01 so ears are fatter, not
            // taller -- user: width small, ears looked skinny),
            // shader); the tip is shorter and closer to the midline than
            // the old crossed-triangle ear (chibi tip z 0.342 vs 0.380,
            // y 0.115 vs 0.147), so the pair reads matched and cute at
            // 3/4 instead of a tall horn + a buried stub (user screenshot
            // 2026-12-31). Cone volume emerges from the skull all round,
            // so no angle collapses to a stick or a flat flap.
            let pts = [V3(0.108, 0.038, 0.150), V3(-0.108, 0.192, 0.140), V3(-0.004 - 0.19 * e, 0.096 + 0.04 * e + 0.105 * open, 0.360 - 0.10 * e - 0.10 * max(0, open))]
            for (j, q) in pts.enumerated() {
                let root = V3(0, 0.115, 0.145), w = E == 1 ? q : root + (q - root) * E   // 以耳根為中心放大
                u[46 + s * 3 + j] = V4(headPt(w.x, w.y * k, w.z), 0); tipReach = max(tipReach, simd_length(w) * H)
            }
        }
        // Ear bounding-sphere radius (centre = centroid of the 3 ear points,
        // matching earLB), kept in the first ear point's w so Shader/CoatSkin
        // can skip the cone SDF when the ear cannot affect the result.
        // Covers the whole cone: base disc (centre M, radius 0.50*|B-A|)
        // and tip sphere (radius 0.042*H*E), plus smin swell 0.03/4.
        for s in 0..<2 {
            func at(_ i: Int) -> V3 { V3(u[i].x, u[i].y, u[i].z) }
            let A = at(46 + s * 3), B = at(47 + s * 3), T = at(48 + s * 3), M = (A + B) * 0.5
            let m = (A + B + T) / 3
            u[46 + s * 3].w = max(simd_length(M - m) + 0.50 * simd_length(B - A),
                                  simd_length(T - m) + 0.042 * H * E) + 0.008
        }
        // ---- 給 shader 的體型：頭與眼睛倍率、整隻與頭的外接球（光線行進提早跳過用）、耳朵與脖子倍率 ----
        let far = (Array(26..<34) + [6, 16, 19, 22, 25, 48, 51]).map { simd_length(V3(u[$0].x, u[$0].y, u[$0].z) - V3(0.03, 0, 0.38)) }.max()!
        u[52] = V4(H, b.eye, max(0.95, far + 0.08), TH)
        // Tail bounding sphere (centre = 4th tail point u[29], radius in
        // u[53].w, previously unused) so Shader/CoatSkin can skip the
        // 7-capsule dTail when it cannot affect the smin result.
        // radius = farthest tail point + thickest tail radius, which
        // lower-bounds every capsule (see sim_tail_bound.py).
        func tailAt(_ i: Int) -> V3 { V3(u[i].x, u[i].y, u[i].z) }
        let tailR = (26..<34).map { simd_length(tailAt($0) - tailAt(29)) }.max()!
            + (26..<34).map { u[$0].w }.max()!
        u[53] = V4(max(0.46 * H, tipReach + 0.09), H * E, 1 + (W - 1) * 0.6, tailR)
        if let c = coat.collar { Collar.put(on: &u, color: Coat.rgb(c), bell: coat.bell == true ? Coat.rgb(coat.color("bell")) : nil, big: H, curl: ball, upright: level, viewer: inv * V3(0, -1, 0)) }
        uniforms = u

        let hw = rz * (rpr * (head - c) + c) + lift
        headScreen = Rig.project(hw)
        earTop = max(screen(48).y, screen(51).y) - headScreen.y + 0.042 * H * E   // cone tip sphere radius
    }
}

/// 項圈和鈴鐺：從算好的骨架找出脖子在哪裡，每個姿勢、每種體型都一樣算。
/// 沒戴的貓不會多出這幾個數字，跟以前完全一樣。
enum Collar {
    /// 半寬、厚度、鈴鐺半徑
    static let half: Float = 0.020, thick: Float = 0.015, bell: Float = 0.036
    /// 離頭多遠、趴低時鈴鐺最多往旁邊滑多少（弧度）
    static let far: Float = 0.24, slide: Float = 1.2

    /// curl：身體縮起來多少。趴著 0.12，睡著 0.18 以上，滾成球 1
    static func put(on u: inout [V4], color: V3, bell gold: V3?, big: Float, curl: Float, upright: Float, viewer: V3) {
        // 睡著時鈴鐺壓在下巴底下、滾成球時沒有脖子，都收起來。邊收邊變小，才不會忽然不見
        let shown = 1 - smooth(0.3, 0.5, curl), hung = 1 - smooth(0.13, 0.17, curl), has = gold != nil && hung > 0
        guard shown > 0 else { return }
        func at(_ i: Int) -> V3 { V3(u[i].x, u[i].y, u[i].z) }
        func smin(_ a: Float, _ b: Float, _ k: Float) -> Float { let h = max(k - abs(a - b), 0) / k; return min(a, b) - h * h * k * 0.25 }
        func cap(_ p: V3, _ a: V3, _ ra: Float, _ b: V3, _ rb: Float) -> Float {
            let ba = b - a, h = clamp01(simd_dot(p - a, ba) / max(simd_dot(ba, ba), 1e-6))
            return simd_length(p - a - ba * h) - lerp(ra, rb, h)
        }
        let nk = u[53].z, low = at(8), top = at(9) - (at(10) + at(12)) * (0.07 * big), head = at(9)
        /// 到軀幹和肩膀表面的距離，跟 Shader 的 dSpine、dUnder 一樣
        func torso(_ p: V3) -> Float {
            let t = smin(smin(cap(p, at(6), u[6].w, at(7), u[7].w), cap(p, at(7), u[7].w, at(8), u[8].w), 0.05), cap(p, low, 0.098 * nk, top, 0.086 * nk), 0.08)
            let arms = [14, 17].map { smin(t, smin(cap(p, at($0), u[$0].w, at($0 + 1), u[$0 + 1].w), cap(p, at($0 + 1), u[$0 + 1].w, at($0 + 2), u[$0 + 2].w), 0.03), 0.05) }
            return max(min(t, arms[0], arms[1]), t - 0.045)
        }
        let k = 0.5 + 0.5 * big, neck = simd_normalize(head - low + V3(0, 0, 1e-4)), w = half * k * shown, t = thick * k * shown
        // 項圈在一顆包住頭的大圓球上，球面碰到身體的那一圈就是
        let far = Collar.far * big
        let front = simd_normalize(simd_cross(V3(0, 1, 0), neck)), side = simd_cross(neck, front)
        func on(_ d: V3, _ a: Float) -> V3 { d * sin(a) - neck * cos(a) }
        /// 從脖子裡面往 d 那一面走，走到身體表面。回傳跟 -neck 的夾角
        func edge(_ d: V3) -> Float { var a: Float = 0; for _ in 0..<12 { a = min(2.6, a - torso(head + on(d, a) * far) / far) }; return a }
        let loop = (0..<8).map { i -> V3 in let a = Float(i) / 8 * tau, d = front * cos(a) + side * sin(a); return head + on(d, edge(d)) * far }
        let mid = loop.reduce(V3(repeating: 0), +) / 8, reach = loop.map { simd_length($0 - mid) }.max()!
        /// 鈴鐺掛在 d 那一面，貼著項圈的下緣
        let r = bell * k * hung
        func hang(_ d: V3) -> V3 {
            let a = edge(d); var b = head + on(d, a) * (far + w * 0.4 + r * 0.55)
            let up = simd_normalize(d * cos(a) + neck * sin(a))
            for _ in 0..<8 { b += up * (t * 0.5 + r * 0.6 - torso(b)) }
            return b
        }
        // 平常在喉嚨。趴著時會埋進地裡，就往看得到的那一側滑
        var d = front, b = hang(d)
        let flat = upright * (1 - smooth(r * 0.9, r * 3.2, b.z))
        if has, flat > 0 {
            let a = flat * Collar.slide * max(-1, min(1, simd_dot(viewer, side) * 3)); d = front * cos(a) + side * sin(a); b = hang(d)
        }
        u[59] = V4(color, has ? 2 : 1)
        // 開口轉向看的人一點，從哪一邊都看得到
        u += [V4(head, far), V4(neck, w), V4(b, r), V4(simd_normalize(d + viewer * 0.9), t), V4(mid, reach + t + w), V4(gold ?? color, 0)]
    }
}
