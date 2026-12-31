import Foundation
import simd

typealias M3 = simd_float3x3

func rotX(_ a: Float) -> M3 { M3(simd_quatf(angle: a, axis: V3(1, 0, 0))) }
func rotY(_ a: Float) -> M3 { M3(simd_quatf(angle: a, axis: V3(0, 1, 0))) }
func rotZ(_ a: Float) -> M3 { M3(simd_quatf(angle: a, axis: V3(0, 0, 1))) }

/// 真實貓比例的骨架。長度單位＝兩眼距離；比例由 39 張照片的關節點校正出來。
/// 貓座標：+x 前、+y 左、+z 上。相機座標：x 右、y 上、z 朝觀眾（正交投影）。
struct CatPose {
    enum P: Int { case tx, ty, scale, bendYaw, bendPitch, twist, girth, length, neckYaw, neckPitch, neckLen, headScale, legs, tail = 36, slipV = 40, slipTwist, slipU, count }
    var R = matrix_identity_float3x3      // 軀幹 → 相機
    var H = matrix_identity_float3x3      // 頭 → 相機
    var x = [Float](repeating: 0, count: P.count.rawValue)
    static let dof = P.count.rawValue + 6
    subscript(_ p: P) -> Float { get { x[p.rawValue] } set { x[p.rawValue] = newValue } }

    /// 往某個方向走一步（前 6 個是旋轉）
    func moved(_ d: [Float], _ k: Float = 1) -> CatPose {
        var o = self
        func rot(_ v: V3) -> M3 { let a = simd_length(v); return a < 1e-7 ? matrix_identity_float3x3 : M3(simd_quatf(angle: a, axis: v / a)) }
        o.R = CatPose.ortho(rot(V3(d[0], d[1], d[2]) * k) * R); o.H = CatPose.ortho(rot(V3(d[3], d[4], d[5]) * k) * H)
        for i in 0..<x.count { o.x[i] += d[i + 6] * k }
        return o
    }
    func nudged(_ i: Int, _ h: Float) -> CatPose { var d = [Float](repeating: 0, count: CatPose.dof); d[i] = h; return moved(d) }
    static func ortho(_ m: M3) -> M3 {
        let a = simd_normalize(m.columns.0), b = simd_normalize(m.columns.1 - a * simd_dot(a, m.columns.1))
        return M3(a, b, simd_cross(a, b))
    }

    /// 每個自由參數的常態範圍（平均、標準差）
    static let prior: [(Float, Float)] = {
        var p = [(Float, Float)](repeating: (0, 1), count: P.count.rawValue)
        p[P.tx.rawValue] = (0, 0); p[P.ty.rawValue] = (0, 0); p[P.scale.rawValue] = (0, 0)
        p[P.bendYaw.rawValue] = (0, 0.5); p[P.bendPitch.rawValue] = (0, 0.4); p[P.twist.rawValue] = (0, 0.35)
        p[P.girth.rawValue] = (0, 0.14); p[P.length.rawValue] = (0, 0.12)
        p[P.neckYaw.rawValue] = (0, 0.6); p[P.neckPitch.rawValue] = (0.45, 0.6); p[P.neckLen.rawValue] = (0, 0.15); p[P.headScale.rawValue] = (0, 0.18)
        for i in 0..<4 {
            let o = P.legs.rawValue + i * 6
            let q: [(Float, Float)] = i < 2 ? [(-0.3, 0.7), (0.05, 0.3), (0.1, 0.8), (0, 0.35), (0.3, 0.9), (0, 0.35)]
                                            : [(0.5, 0.6), (0.12, 0.3), (-0.5, 0.7), (0, 0.35), (0.3, 0.8), (0, 0.35)]
            for j in 0..<6 { p[o + j] = q[j] }
        }
        p[P.slipV.rawValue] = (0, 0.28); p[P.slipTwist.rawValue] = (0, 0.25); p[P.slipU.rawValue] = (0, 0.05)
        p[36] = (0.3, 0.9); p[37] = (0, 0.7); p[38] = (0.3, 1.1); p[39] = (0, 0.9)
        return p
    }()

    // ---- 立體比例（單位：兩眼距離）----
    static let eye = V3(0, 0.5, 0), nose = V3(0.28, 0, -0.68)
    static let earTop = V3(-0.44, 1.24, 1.67), earMid = V3(-0.64, 1.02, 1.27), earBase = V3(-0.77, 0.82, 0.87)
    static let skull = V3(-0.85, 0, 0.10)        // 頭中心（原點在兩眼中間）
    static let halfTrunk: Float = 2.2, neckLength: Float = 2.2
    static let tailRoot = V3(-0.9, 0, 0.55), tailHalf: Float = 2.6
}

/// 一節身體：兩端半徑不同的膠囊
struct Bone {
    var a: V3, b: V3, ra: Float, rb: Float
    var part: Int                    // 花紋部位（0 軀幹、1 頭、2–5 腿、6 尾巴）
    var u0: Float, u1: Float
    var fa: M3, fb: M3               // 兩端的方向（花紋角度的基準）：軀幹是前左上；腿是 前/外/沿腿往下
}

/// 姿勢展開後的立體點（相機座標，單位像素，y 往上）
struct CatBody {
    var joints = [V3](repeating: .zero, count: 25)
    var bones: [Bone] = []
    var head: M3, eyes: V3, hs: Float // 頭的方向、兩眼中點、頭的比例（像素/單位）
    var s: Float
    var earShift = [V3](repeating: .zero, count: 4) // 左根、左尖、右根、右尖
    func ear(_ s: Int, _ q: V3) -> V3 { headPoint(q * V3(1, s == 0 ? 1 : -1, 1)) + earShift[s * 2 + (q.z > 1.5 ? 1 : 0)] }
    var slip: V3                      // 花紋滑動：角度（度）、隨脊椎的變化、沿脊椎（骨架估不準的部分）
    func skin(_ u: Float, _ v: Float) -> (Float, Float) {
        let u2 = u + slip.z; var a = v + slip.x + slip.y * (u - 0.5); if a > 180 { a -= 360 } else if a < -180 { a += 360 }; return (u2, a)
    }
    func unskin(_ u: Float, _ v: Float) -> (Float, Float) { let u0 = u - slip.z; return (u0, v - slip.x - slip.y * (u0 - 0.5)) }

    init(_ p: CatPose) {
        typealias C = CatPose
        s = exp(p[.scale]); let S = s
        slip = V3(p[.slipV] * 180 / .pi, p[.slipTwist] * 180 / .pi, p[.slipU])
        let t = V3(p[.tx], p[.ty], 0)
        let by = p[.bendYaw] / 2, bp = p[.bendPitch] / 2, tw = p[.twist] / 2
        let Fh = p.R * rotZ(-by) * rotY(-bp) * rotX(-tw), Fc = p.R * rotZ(by) * rotY(bp) * rotX(tw)
        let L = C.halfTrunk * exp(p[.length]) * S, g = exp(p[.girth]) * S
        let hip = t - Fh.columns.0 * L, chest = t + Fc.columns.0 * L
        hs = S * exp(p[.headScale]); head = p.H
        func dir(_ yaw: Float, _ pitch: Float) -> V3 { V3(cos(pitch) * cos(yaw), cos(pitch) * sin(yaw), sin(pitch)) }
        let hc = chest + Fc * dir(p[.neckYaw], p[.neckPitch]) * (C.neckLength * exp(p[.neckLen]) * S)
        eyes = hc - p.H * C.skull * hs
        let e0 = eyes, h0 = hs
        func hp(_ q: V3) -> V3 { e0 + p.H * q * h0 }
        let m = V3(1, -1, 1)
        for (j, q) in [(Joint.earLTop, C.earTop), (.earLMid, C.earMid), (.earLBase, C.earBase), (.earRTop, C.earTop * m), (.earRMid, C.earMid * m),
                       (.earRBase, C.earBase * m), (.eyeL, C.eye), (.eyeR, C.eye * m), (.nose, C.nose), (.throat, V3(-0.9, 0, -0.95))] { joints[j.rawValue] = hp(q) }

        // 軀幹與脖子
        bones.append(Bone(a: hip, b: t, ra: 1.10 * g, rb: 1.16 * g, part: 0, u0: 0, u1: 0.5, fa: Fh, fb: p.R))
        bones.append(Bone(a: t, b: chest, ra: 1.16 * g, rb: 1.10 * g, part: 0, u0: 0.5, u1: 1, fa: p.R, fb: Fc))
        // 頭可以轉，脖子末端的上方以頸椎方向為準，不跟著頭歪
        let nx = simd_normalize(hc - chest), ny = simd_normalize(Fc.columns.1 - nx * simd_dot(nx, Fc.columns.1)), Fn = M3(nx, ny, simd_cross(nx, ny))
        bones.append(Bone(a: chest, b: hc, ra: 0.98 * g, rb: 0.80 * hs, part: 0, u0: 1, u1: 1.4, fa: Fc, fb: Fn))

        // 腿：花紋座標 0 腿根、1 腳掌，分段對應到大頭貓的腿
        for i in 0..<4 {
            let front = i < 2, side: Float = i % 2 == 0 ? 1 : -1, F = front ? Fc : Fh, o = C.P.legs.rawValue + i * 6
            var q = (front ? chest : hip) + F * (front ? V3(0.15, 0.60 * side, -0.25) : V3(-0.15, 0.55 * side, -0.05)) * S
            let len: [Float] = front ? [1.5, 1.5, 1.15] : [1.7, 1.9, 1.7]
            let r: [Float] = front ? [0.62, 0.42, 0.33, 0.33] : [0.95, 0.60, 0.33, 0.33]
            let us: [Float] = front ? [0, 0.34, 0.76, 1] : [0, 0.42, 0.70, 1]
            for k in 0..<3 {
                let a = p.x[o + k * 2], b = p.x[o + k * 2 + 1]
                let d = V3(sin(a) * cos(b), side * sin(b), -cos(a) * cos(b)), e = q + F * d * (len[k] * S)
                let turn = M3(simd_quatf(from: V3(0, 0, -1), to: d)), f = F * turn * M3(V3(1, 0, 0), V3(0, side, 0), V3(0, 0, -1))
                bones.append(Bone(a: q, b: e, ra: r[k] * S, rb: r[k + 1] * S, part: 2 + i, u0: us[k], u1: us[k + 1], fa: f, fb: f))
                q = e; joints[Joint.flElbow.rawValue + i * 3 + k] = e
            }
        }
        // 尾巴：兩段方向，中間用二次曲線帶過
        let tb = hip + Fh * C.tailRoot * S; joints[Joint.tailBase.rawValue] = tb
        func td(_ pi: Float, _ ya: Float) -> V3 { Fh * V3(-cos(pi) * cos(ya), cos(pi) * sin(ya), sin(pi)) }
        let tm = tb + td(p.x[36], p.x[37]) * C.tailHalf * S, te = tm + td(p.x[38], p.x[39]) * C.tailHalf * S
        joints[Joint.tailMid.rawValue] = tm; joints[Joint.tailTip.rawValue] = te
        let ctl = tm * 2 - (tb + te) * 0.5 // 曲線通過中點
        var prev = tb
        for k in 1...6 {
            let v = Float(k) / 6, w = 1 - v, q = tb * (w * w) + ctl * (2 * w * v) + te * (v * v)
            bones.append(Bone(a: prev, b: q, ra: lerp(0.36, 0.26, v - 1 / 6) * S, rb: lerp(0.36, 0.26, v) * S, part: 6, u0: v - 1 / 6, u1: v, fa: Fh, fb: Fh)); prev = q
        }
    }
    func headPoint(_ q: V3) -> V3 { eyes + head * q * hs }
    /// 頭由幾顆球組成（頭座標、半徑）
    static let headBalls: [(V3, Float)] = [(CatPose.skull, 1.04), (V3(-0.30, 0, -0.58), 0.50), (V3(-0.62, 0.42, -0.36), 0.62), (V3(-0.62, -0.42, -0.36), 0.62)]
    static let earIn = V3(-0.50, 0.40, 1.0), earOut = V3(-1.05, 1.20, 0.50), earTip = V3(-0.42, 1.32, 1.80)

    /// 2D 輪廓用的膠囊：身體＋頭＋耳朵
    func outline() -> [(a: V2, b: V2, ra: Float, rb: Float)] {
        func xy(_ v: V3) -> V2 { V2(v.x, v.y) }
        var o = bones.map { (a: xy($0.a), b: xy($0.b), ra: $0.ra, rb: $0.rb) }
        for (c, r) in CatBody.headBalls { let q = xy(headPoint(c)); o.append((q, q, r * hs, r * hs)) }
        for m: Float in [1, -1] {
            let k = V3(1, m, 1)
            o.append((xy(headPoint(CatPose.earBase * k)), xy(headPoint(CatBody.earTip * k * 0.97)), 0.42 * hs, 0.08 * hs))
        }
        return o
    }
}

extension CatBody {
    /// 畫面上一點打到身體的哪裡（頭以外）
    func touch(_ p: V2) -> (Int, Float, Float)? {
        var bz: Float = -1e9, bi = -1, bh: Float = 0
        for (i, b) in bones.enumerated() {
            let r = max(b.ra, b.rb), lo = simd_min(V2(b.a.x, b.a.y), V2(b.b.x, b.b.y)) - r, hi = simd_max(V2(b.a.x, b.a.y), V2(b.b.x, b.b.y)) + r
            if p.x < lo.x || p.y < lo.y || p.x > hi.x || p.y > hi.y { continue }
            for k in 0...8 {
                let t = Float(k) / 8, o = b.a + (b.b - b.a) * t, rr = b.ra + (b.rb - b.ra) * t, d2 = simd_length_squared(p - V2(o.x, o.y))
                if d2 < rr * rr { let z = o.z + sqrt(rr * rr - d2); if z > bz { bz = z; bi = i; bh = t } }
            }
        }
        guard bi >= 0 else { return nil }
        // 頭在前面就不算
        for (c, r) in CatBody.headBalls { let o = headPoint(c), R = r * hs, d2 = simd_length_squared(p - V2(o.x, o.y)); if d2 < R * R && o.z + sqrt(R * R - d2) > bz { return nil } }
        let b = bones[bi]
        // 最大值落在取樣點之間，用拋物線補回連續的位置，微調才有斜率
        func z(_ t: Float) -> Float { let o = b.a + (b.b - b.a) * t, r = b.ra + (b.rb - b.ra) * t; return o.z + sqrt(max(0, r * r - simd_length_squared(p - V2(o.x, o.y)))) }
        if bh > 0.01 && bh < 0.99 { let a = z(bh - 0.125), c = z(bh + 0.125), m = a - 2 * bz + c; if m < -1e-4 { bh = clamp01(bh + 0.0625 * (a - c) / m) } }
        let o = b.a + (b.b - b.a) * bh, n = V3(p.x, p.y, z(bh)) - o
        let l = b.part == 0 ? b.fa.columns.1 * (1 - bh) + b.fb.columns.1 * bh : b.fa.columns.0, up = b.part == 0 ? b.fa.columns.2 * (1 - bh) + b.fb.columns.2 * bh : b.fa.columns.1
        let u = b.u0 + (b.u1 - b.u0) * bh, v = b.part == 6 ? 0 : atan2(simd_dot(n, l), simd_dot(n, up)) * 180 / .pi
        if b.part == 0 { let t = skin(u, v); return (0, t.0, t.1) }
        return (b.part, u, v)
    }
}

/// 點到 2D 膠囊的距離（裡面是負的）
@inline(__always) func coneDistance(_ p: V2, _ a: V2, _ b: V2, _ ra: Float, _ rb: Float) -> Float {
    let ba = b - a, pa = p - a, h = clamp01(simd_dot(pa, ba) / max(simd_length_squared(ba), 1e-6))
    return simd_length(pa - ba * h) - (ra + (rb - ra) * h)
}

/// 把骨架擬合到一張照片
struct CatFit {
    var pose = CatPose()
    var body: CatBody
    var jointError: Float = 9        // 關節平均誤差（兩眼距離）
    var headError: Float = 9
    var cover: Float = 0             // 輪廓吻合度 IoU
    var hasBody = false
    var options: [(CatPose, Float)] = [] // 其他也說得通的姿勢（前後翻轉分不出來時要靠花紋決定）
    var headOK = false

    /// 觀眾在貓座標裡的方向：az 0 正前方、+90 左側；el 90 正上方
    func view(head: Bool) -> (az: Float, el: Float) {
        let c = (head ? pose.H : pose.R).transpose * V3(0, 0, 1)
        return (atan2(c.y, c.x) * 180 / .pi, asin(max(-1, min(1, c.z))) * 180 / .pi)
    }
}

final class CatFitter {
    let photo: Photo
    private let obs: [V2]            // 關節，y 往上
    private var weight = [Float](repeating: 0, count: 25)
    private var inside: [V2] = []    // 去背裡的取樣點
    private var outDist: [Float] = [] // 每個像素離去背多遠
    private let w: Int, h: Int
    let blind: Bool                  // 從後腦看，看不到臉
    private var headSize: Float = 0  // 只看得到耳朵時，用兩耳的距離與高度估頭的大小（取對數）

    /// 各關節的可信程度（1/誤差，單位兩眼距離）
    private static let trust: [Float] = [3, 6, 7, 3, 6, 7, 12, 12, 11, 2, 3, 4, 5, 3, 4, 5, 2.5, 4, 5, 2.5, 4, 5, 4, 3, 3]

    init(_ p: Photo) {
        photo = p; w = p.img.w; h = p.img.h
        obs = p.joints.map { V2($0.x, -$0.y) }
        for i in 0..<25 { weight[i] = p.conf[i] < 0.12 ? 0 : CatFitter.trust[i] * smooth(0.05, 0.6, p.conf[i]) }
        blind = p.fromBehind
        if blind {
            for j in 6...8 { weight[j] = 0 }; weight[9] *= 0.3
            headSize = log(max(8, simd_length(obs[5] - obs[2]) / 1.64, simd_length((obs[0] + obs[3] - obs[2] - obs[5]) * 0.5) / 0.92))
        }
        var pts: [V2] = []
        for y in stride(from: 2, to: h, by: 5) { for x in stride(from: 2, to: w, by: 5) where p.mask[y * w + x] > 0.5 { pts.append(V2(Float(x), -Float(y))) } }
        let n = 260
        if pts.count > n { for i in 0..<n { inside.append(pts[(i * pts.count + pts.count / 2) / n]) } } else { inside = pts }
        outDist = CatFitter.distance(w, h) { p.mask[$0] > 0.5 }
    }

    /// 到集合的距離（兩趟掃描的近似）
    static func distance(_ w: Int, _ h: Int, _ on: (Int) -> Bool) -> [Float] {
        var d = [Float](repeating: 1e6, count: w * h)
        for i in 0..<w * h where on(i) { d[i] = 0 }
        let q: Float = 1.4142
        for y in 0..<h { for x in 0..<w {
            let i = y * w + x; var v = d[i]
            if x > 0 { v = min(v, d[i - 1] + 1) }
            if y > 0 { v = min(v, d[i - w] + 1); if x > 0 { v = min(v, d[i - w - 1] + q) }; if x < w - 1 { v = min(v, d[i - w + 1] + q) } }
            d[i] = v
        } }
        for y in stride(from: h - 1, through: 0, by: -1) { for x in stride(from: w - 1, through: 0, by: -1) {
            let i = y * w + x; var v = d[i]
            if x < w - 1 { v = min(v, d[i + 1] + 1) }
            if y < h - 1 { v = min(v, d[i + w] + 1); if x > 0 { v = min(v, d[i + w - 1] + q) }; if x < w - 1 { v = min(v, d[i + w + 1] + q) } }
            d[i] = v
        } }
        return d
    }

    enum Stage { case head, joints, all, skin }
    /// 其他照片拼出來的花紋；取樣點的毛色
    var target: SkinTarget?
    var samples: [(V2, V3)] = []

    /// 誤差向量。關節誤差以兩眼距離為單位；robust 權重由目前的姿勢決定
    private func residuals(_ p: CatPose, _ stage: Stage, _ gate: [Float]) -> [Float] {
        let b = CatBody(p); var r: [Float] = []; r.reserveCapacity(480)
        for j in 0..<(stage == .head ? 9 : 25) {
            let k = weight[j] * gate[j]; if k == 0 { r.append(0); r.append(0); continue }
            let e = (V2(b.joints[j].x, b.joints[j].y) - obs[j]) / b.s * k; r.append(e.x); r.append(e.y)
        }
        r.append(blind ? max(0, p.H.columns.0.z + 0.15) * 12 : 0)   // 看不到臉：臉一定背對觀眾
        r.append(blind ? max(0, p.H.columns.0.z + 0.85) * 5 : 0); r.append(blind ? (p[.scale] + p[.headScale] - headSize) * 7 : 0)
        if stage == .head { return r }
        for (i, q) in CatPose.prior.enumerated() where q.1 > 0 { r.append((p.x[i] - q.0) / q.1) }
        // 關節只能往一個方向彎；頭不會擰太多
        for i in 0..<4 {
            let o = CatPose.P.legs.rawValue + i * 6, a = p.x[o], c = p.x[o + 2], d = p.x[o + 4]
            r.append(max(0, i < 2 ? a - c : c - a) * 3); r.append(max(0, i < 2 ? 0 : c - d) * 3)
        }
        let rel = p.R.transpose * p.H
        r.append(max(0, 0.1 - rel.columns.0.x) * 4); r.append(max(0, 0 - rel.columns.2.z) * 3); r.append(rel.columns.1.z * 0.7)
        // 側面照通常看到的是體側，不是背或肚子；真的俯拍時證據會蓋過它
        let sy = p.R.columns.1.z, sz = p.R.columns.2.z; r.append(sz / sqrt(sy * sy + sz * sz + 0.15) * 4)
        if stage == .joints { return r }
        let o = b.outline(), k1: Float = 5 / sqrt(Float(max(1, inside.count)) / 30), cap: Float = 0.9
        for q in inside {
            var d: Float = 1e9
            for c in o { d = min(d, coneDistance(q, c.a, c.b, c.ra, c.rb)) }
            r.append(min(cap, max(0, d / b.s)) * k1)
        }
        for c in o.prefix(21) {     // 尾巴之前的身體都不能超出去背
            let ax = c.b - c.a, l = simd_length(ax), n = l > 1e-3 ? V2(-ax.y, ax.x) / l : V2(0, 1)
            for t: Float in [0.25, 0.75] { for m: Float in [-1, 1] {
                let q = c.a + ax * t + n * m * (c.ra + (c.rb - c.ra) * t) * 0.9, x = pixel(q.x), y = pixel(-q.y)
                r.append(x < 0 || y < 0 || x >= w || y >= h ? 0 : min(cap, outDist[y * w + x] / b.s) * 1.6)
            } }
        }
        if stage == .skin, let t = target {
            for (q, c) in samples {
                guard let m = b.touch(q), let (e, k) = t.sample(m.0, m.1, m.2) else { r.append(0.25); r.append(0); r.append(0); continue }
                let v = (e - c) * (k * 1.4); r.append(v.x); r.append(v.y); r.append(v.z)
            }
        }
        return r
    }

    /// 花紋改變後，從某個姿勢再調一次
    /// 只看關節與輪廓的誤差（不含花紋）
    func shapeCost(_ p: CatPose) -> Float { residuals(p, .all, gates(p)).reduce(0) { $0 + $1 * $1 } }
    func refine(_ p: CatPose, iterations: Int) -> (CatPose, Float) { solve(p, .skin, iterations: iterations) }
    func finished(_ f: CatFit, pose: CatPose) -> CatFit { var o = f; o.pose = pose; finish(&o); return o }

    /// 關節在軀幹後面多深（0 看得到、1 完全擋住）
    private func hidden(_ b: CatBody, _ j: Int) -> Float {
        let q = b.joints[j]; var front: Float = -1e9
        for t in b.bones.prefix(3) { for k in 0...6 {
            let h = Float(k) / 6, o = t.a + (t.b - t.a) * h, r = lerp(t.ra, t.rb, h), d2 = simd_length_squared(V2(q.x - o.x, q.y - o.y))
            if d2 < r * r { front = max(front, o.z + sqrt(r * r - d2)) }
        } }
        return smooth(0.2, 1.4, (front - q.z) / b.s)
    }

    /// 被身體擋住的關節不該有高信心：用來分辨前後翻轉
    func hiddenCost(_ p: CatPose) -> Float {
        let b = CatBody(p); var c: Float = 0
        for j in 10..<25 where photo.conf[j] > 0.3 && j != Joint.tailMid.rawValue && j != Joint.tailTip.rawValue {
            c += (photo.conf[j] - 0.3) * hidden(b, j)
        }
        return c
    }

    /// 誤差大的關節（偵測錯）與轉到背面的五官，權重降低
    private func gates(_ p: CatPose) -> [Float] {
        let b = CatBody(p); var g = [Float](repeating: 1, count: 25)
        for j in 0..<25 where weight[j] > 0 {
            let e = simd_length(V2(b.joints[j].x, b.joints[j].y) - obs[j]) / b.s, c: Float = j < 9 ? 0.35 : 0.8
            g[j] = 1 / sqrt(1 + (e / c) * (e / c))
        }
        for j in [10, 13, 16, 19] where weight[j] > 0 { g[j] *= 1 - 0.75 * hidden(b, j) } // 被身體擋住的肘、膝是猜的
        for (j, n) in [(6, V3(0.7, 0.7, 0)), (7, V3(0.7, -0.7, 0)), (8, V3(1, 0, 0))] {
            g[j] *= 0.15 + 0.85 * smooth(-0.25, 0.15, (p.H * n).z)
        }
        return g
    }

    private func solve(_ start: CatPose, _ stage: Stage, iterations: Int) -> (CatPose, Float) {
        let n = CatPose.dof
        let free: [Int] = stage == .head ? [3, 4, 5, 6 + CatPose.P.tx.rawValue, 6 + CatPose.P.ty.rawValue, 6 + CatPose.P.scale.rawValue] : Array(0..<n)
        var p = start, lam: Float = 1e-2, g = gates(p), r = residuals(p, stage, g), cost = r.reduce(0) { $0 + $1 * $1 }
        for it in 0..<iterations {
            if it % 3 == 0 { g = gates(p); r = residuals(p, stage, g); cost = r.reduce(0) { $0 + $1 * $1 } }
            var J: [[Float]] = []
            for i in free {
                let hh: Float = i == 6 || i == 7 ? 0.5 : 2e-3
                let q = residuals(p.nudged(i, hh), stage, g); J.append((0..<r.count).map { (q[$0] - r[$0]) / hh })
            }
            let m = free.count; var A = [Double](repeating: 0, count: m * m), B = [Double](repeating: 0, count: m)
            for i in 0..<m { for j in i..<m {
                var v: Float = 0; J[i].withUnsafeBufferPointer { a in J[j].withUnsafeBufferPointer { b in for k in 0..<a.count { v += a[k] * b[k] } } }
                A[i * m + j] = Double(v); A[j * m + i] = Double(v) }
                var v: Float = 0; for k in 0..<r.count { v += J[i][k] * r[k] }; B[i] = -Double(v)
            }
            var ok = false
            for _ in 0..<5 {
                var M = A; for i in 0..<m { M[i * m + i] = A[i * m + i] * Double(1 + lam) + 1e-6 }
                guard let s = CatFitter.cholesky(&M, B, m) else { lam *= 8; continue }
                var d = [Float](repeating: 0, count: n); for (k, i) in free.enumerated() { d[i] = Float(s[k]) }
                for i in Array(0..<6) + [6 + CatPose.P.scale.rawValue] { d[i] = max(-0.5, min(0.5, d[i])) }
                let q = p.moved(d), r2 = residuals(q, stage, g), c2 = r2.reduce(0) { $0 + $1 * $1 }
                if c2.isFinite, c2 < cost { let gain = cost - c2; p = q; r = r2; cost = c2; lam = max(1e-5, lam * 0.3); ok = gain > cost * 1e-4; break }
                lam *= 6
            }
            if !ok && it % 3 != 0 { break }
        }
        return (p, cost)
    }
    static func cholesky(_ a: inout [Double], _ b: [Double], _ n: Int) -> [Double]? {
        for j in 0..<n {
            var d = a[j * n + j]; for k in 0..<j { d -= a[j * n + k] * a[j * n + k] }
            guard d > 1e-14 else { return nil }
            let l = sqrt(d); a[j * n + j] = l
            for i in (j + 1)..<max(n, j + 1) { var v = a[i * n + j]; for k in 0..<j { v -= a[i * n + k] * a[j * n + k] }; a[i * n + j] = v / l }
        }
        var x = b
        for i in 0..<n { for k in 0..<i { x[i] -= a[i * n + k] * x[k] }; x[i] /= a[i * n + i] }
        for i in stride(from: n - 1, through: 0, by: -1) { for k in (i + 1)..<max(n, i + 1) { x[i] -= a[k * n + i] * x[k] }; x[i] /= a[i * n + i] }
        return x
    }

    func fit() -> CatFit {
        // ---- 頭：眼睛、鼻子、耳朵 ----
        var best: (CatPose, Float)?
        let ec = blind ? (obs[2] + obs[5]) * 0.5 : (obs[6] + obs[7]) * 0.5, seen = (0..<9).filter { weight[$0] > 0 }
        let spread = seen.isEmpty ? 50 : seen.map { simd_length(obs[$0] - ec) }.max()!
        // 「正面朝觀眾」：前 → z，左 → 畫面右，上 → 上
        let face = blind ? M3(V3(0, 0, -1), V3(-1, 0, 0), V3(0, 1, 0)) : M3(V3(0, 0, 1), V3(1, 0, 0), V3(0, 1, 0))
        if seen.count >= 5 {
            for roll in stride(from: Float(0), to: 360, by: 45) { for yaw: Float in [-75, -30, 30, 75] { for pitch: Float in [-35, 15, 60] {
                var p = CatPose(); p.H = rotZ(roll * .pi / 180) * rotY(yaw * .pi / 180) * rotX(pitch * .pi / 180) * face
                p[.scale] = log(max(8, spread / 2)); p[.neckPitch] = 0.45
                let b = CatBody(p), off = ec - V2(b.eyes.x, b.eyes.y); p[.tx] = off.x; p[.ty] = off.y
                let q = solve(p, .head, iterations: 14); if best == nil || q.1 < best!.1 { best = q }
            } } }
        }
        guard let head = best else { return CatFit(body: CatBody(CatPose())) }
        var out = CatFit(body: CatBody(head.0))
        out.pose = head.0; out.headOK = head.1 < 14
        // ---- 身體：從很多個起始角度開始，挑最合理的 ----
        let bodySeen = [10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22].filter { weight[$0] > 0.6 }
        guard bodySeen.count >= 5 else { finish(&out); return out }
        let hb = CatBody(head.0), S = hb.s
        let hipSeen = [22, 16, 19].filter { weight[$0] > 0.5 }
        let hipPt: V2
        if hipSeen.isEmpty {
            hipPt = bodySeen.map { obs[$0] }.reduce(V2(0, 0), +) / Float(bodySeen.count)
        } else {
            hipPt = hipSeen.map { obs[$0] }.reduce(V2(0, 0), +) / Float(hipSeen.count)
        }
        let hc = hb.headPoint(CatPose.skull), axis = V2(hc.x, hc.y) - hipPt, al = max(simd_length(axis), 1), dir = V3(axis.x / al, axis.y / al, 0)
        var trials: [(CatPose, Float)] = []
        let lock = NSLock()
        let starts: [(Float, Float)] = stride(from: Float(0), to: 360, by: 45).flatMap { r in [Float(-0.7), 0, 0.7].map { (r, $0) } }
        DispatchQueue.concurrentPerform(iterations: starts.count) { i in
            let (roll, tilt) = starts[i]
            var p = head.0
            let f = simd_normalize(dir * cos(tilt) + V3(0, 0, sin(tilt))), any = simd_normalize(simd_cross(V3(0, 0, 1), f))
            p.R = M3(f, any, simd_cross(f, any)) * rotX(roll * .pi / 180)
            for (k, q) in CatPose.prior.enumerated() where q.1 > 0 { p.x[k] = q.0 }
            let c = (hipPt + V2(hc.x, hc.y)) * 0.5 - V2(dir.x, dir.y) * S * 0.6; p[.tx] = c.x; p[.ty] = c.y
            let q = solve(p, .joints, iterations: 30)
            lock.lock(); trials.append(q); lock.unlock()
        }
        trials.sort { $0.1 < $1.1 }
        var top: [(CatPose, Float)] = []
        for t in trials where !top.contains(where: { simd_length($0.0.R.columns.2 - t.0.R.columns.2) + simd_length($0.0.R.columns.0 - t.0.R.columns.0) < 0.25 }) { top.append(t); if top.count == 5 { break } }
        var done = top
        DispatchQueue.concurrentPerform(iterations: top.count) { i in
            let q = solve(top[i].0, .all, iterations: 30); lock.lock(); done[i] = q; lock.unlock()
        }
        done.sort { $0.1 < $1.1 }
        out.pose = done[0].0; out.hasBody = true; out.options = done
        finish(&out); return out
    }

    private func finish(_ f: inout CatFit) {
        f.body = CatBody(f.pose)
        var e: Float = 0, n: Float = 0
        for j in 0..<(f.hasBody ? 25 : 9) where weight[j] > 0 { e += min(1.5, simd_length(V2(f.body.joints[j].x, f.body.joints[j].y) - obs[j]) / f.body.s) * weight[j]; n += weight[j] }
        f.jointError = n > 0 ? e / n : 9
        e = 0; n = 0
        for j in [2, 5, 6, 7, 8] where weight[j] > 0 { let k: Float = j < 6 ? 0.5 : 1; e += k * simd_length(V2(f.body.joints[j].x, f.body.joints[j].y) - obs[j]) / f.body.hs; n += k }
        f.headError = n > 0.9 ? e / n : 9
        for s in 0..<2 { for (k, j) in [(0, s * 3 + 2), (1, s * 3)] where photo.conf[j] > 0.5 {
            var d = (obs[j] - V2(f.body.joints[j].x, f.body.joints[j].y)); let l = simd_length(d), m = 0.45 * f.body.hs; if l > m { d *= m / l }
            f.body.earShift[s * 2 + k] = V3(d.x, d.y, 0)
        } }
        let o = f.body.outline(); var a: Float = 0, b: Float = 0
        for y in stride(from: 0, to: h, by: 4) { for x in stride(from: 0, to: w, by: 4) {
            let q = V2(Float(x), -Float(y)), m = o.contains { coneDistance(q, $0.a, $0.b, $0.ra, $0.rb) < 0 }, k = photo.mask[y * w + x] > 0.5
            if m && k { a += 1 }; if m || k { b += 1 }
        } }
        f.cover = b > 0 ? a / b : 0
    }
}
