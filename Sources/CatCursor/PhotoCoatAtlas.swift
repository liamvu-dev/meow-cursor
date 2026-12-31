import Foundation
import simd

/// 花紋座標 → 真實貓身上的位置 → 照片像素
enum CatAtlas {
    /// 各部位貼圖的格數（寬＝第一個座標、高＝第二個座標）
    static let size: [(w: Int, h: Int)] = [(192, 180), (480, 240), (72, 72), (72, 72), (72, 72), (72, 72), (120, 5), (48, 48), (48, 48)]
    static func coord(_ part: Int, _ i: Int, _ j: Int) -> (Float, Float) {
        let s = size[part], r = Coat.range(part)
        return (lerp(r.0, r.1, (Float(i) + 0.5) / Float(s.w)), lerp(r.2, r.3, (Float(j) + 0.5) / Float(s.h)))
    }

    // ---- 頭：大頭貓 → 真實貓 ----
    private static func pieces(_ x: Float, _ k: [(Float, Float)]) -> Float {
        if x <= k[0].0 { return k[0].1 + (x - k[0].0) * (k[1].1 - k[0].1) / (k[1].0 - k[0].0) }
        for i in 1..<k.count where x <= k[i].0 || i == k.count - 1 { return k[i - 1].1 + (x - k[i - 1].0) * (k[i].1 - k[i - 1].1) / (k[i].0 - k[i - 1].0) }
        return x
    }
    /// 正面平面（大頭貓的左右、上下）→ 真實貓臉的左右、上下（單位兩眼距離）
    /// 這隻貓的鼻頭在兩眼下方多遠（單位兩眼距離）；臉的長短每隻貓不同，由臉部疊圖量出來
    nonisolated(unsafe) static var noseAt: Float = -0.68
    static func realFront(_ y: Float, _ z: Float) -> V2 {
        let a = y / 0.184, b = (z - 0.012) / 0.184
        // 大頭貓的眼睛與鼻子靠得很近，中間這一帶要拉開；臉頰外側照原比例
        let mid = pieces(b, [(-0.98, min(-1.28, noseAt - 0.5)), (-0.50, noseAt - 0.22), (-0.326, noseAt), (0, 0), (1.0, 1.06)])
        let side = pieces(b, [(-0.98, -1.15), (0, 0), (1.0, 1.06)])
        var p = V2(a, lerp(mid, side, smooth(0.35, 0.95, abs(a))))
        // 大頭貓的眼睛比較大：眼睛周圍的毛往外推，眼圈的花紋才看得到
        let e = V2(abs(a) - 0.5, b), r = simd_length(e)
        if r < 0.62 && r > 1e-4 {
            let r2 = r < 0.31 ? r * (0.21 / 0.31) : 0.21 + (r - 0.31) * (0.41 / 0.31), t = V2(0.5, 0) + e / r * r2
            let k = smooth(0.62, 0.30, r)
            p = p * (1 - k) + V2(a < 0 ? -t.x : t.x, t.y) * k
        }
        return p
    }
    static func surface(_ y: Float, _ z: Float) -> V3 {
        var x: Float = -9
        for (c, r) in CatBody.headBalls { let d = (y - c.y) * (y - c.y) + (z - c.z) * (z - c.z); if d < r * r { x = max(x, c.x + sqrt(r * r - d)) } }
        if x > -9 { return V3(x, y, z) }
        let d = simd_normalize(V2(y, z - CatPose.skull.z)); return V3(CatPose.skull.x, d.x * 1.04, CatPose.skull.z + d.y * 1.04)
    }
    /// 頭的花紋座標（左右角、上下角）→ 頭座標的表面點
    static func headPoint(_ lon: Float, _ lat: Float) -> V3 {
        let a = lon * .pi / 180, b = lat * .pi / 180, d = V3(cos(b) * cos(a), cos(b) * sin(a), sin(b))
        var far: Float = 0
        for (c, r) in CatBody.headBalls {
            let o = c - CatPose.skull, k = simd_dot(o, d), q = k * k - simd_length_squared(o) + r * r; if q > 0 { far = max(far, k + sqrt(q)) }
        }
        let side = CatPose.skull + d * far, f = smooth(0.25, 0.62, d.x)
        if f <= 0 { return side }
        let r = realFront(d.y * 0.196, d.z * 0.196); return side * (1 - f) + surface(r.x, r.y) * f
    }

    /// 花紋座標的點在相機座標的位置與法線朝向
    static func point(_ part: Int, _ u1: Float, _ v1: Float, _ b: CatBody) -> (V3, Float)? {
        let (u, v) = part == 0 ? b.unskin(u1, v1) : (u1, v1), a = v * .pi / 180
        func on(_ bone: Bone, _ h: Float) -> (V3, Float) {
            let f = bone.part == 0 ? (bone.fa.columns.1 * (1 - h) + bone.fb.columns.1 * h, bone.fa.columns.2 * (1 - h) + bone.fb.columns.2 * h) : (bone.fa.columns.0, bone.fa.columns.1)
            let n = simd_normalize(f.0 * sin(a) + f.1 * cos(a)); return (bone.a + (bone.b - bone.a) * h + n * lerp(bone.ra, bone.rb, h), n.z)
        }
        switch part {
        case 0:
            if u < 0.02 { // 臀部：往尾巴根部延伸
                let p = on(b.bones[0], 0).0, n = simd_normalize(b.bones[0].fa.columns.0 * -0.7 * min(1, (0.02 - u) * 9) + (p - b.bones[0].a) / b.bones[0].ra)
                return (b.bones[0].a + n * b.bones[0].ra, n.z)
            }
            let i = u < 0.5 ? 0 : u < 1 ? 1 : 2; return on(b.bones[i], clamp01((u - b.bones[i].u0) / (b.bones[i].u1 - b.bones[i].u0)))
        case 1:
            let q = headPoint(u, v)
            // 法線用最近的球估
            var n = q - CatPose.skull, best: Float = -1e9
            for (c, r) in CatBody.headBalls { let d = simd_length(q - c) - r; if -abs(d) > best { best = -abs(d); n = q - c } }
            return (b.headPoint(q), simd_normalize(b.head * n).z)
        case 2...5:
            let o = 3 + (part - 2) * 3; for i in o..<(o + 3) where u <= b.bones[i].u1 || i == o + 2 { return on(b.bones[i], clamp01((u - b.bones[i].u0) / (b.bones[i].u1 - b.bones[i].u0))) }
            return nil
        case 6:
            let i = 15 + min(5, Int(u * 6)), bone = b.bones[i], h = u * 6 - Float(i - 15), ax = V2(bone.b.x - bone.a.x, bone.b.y - bone.a.y), l = simd_length(ax)
            guard l > 1e-3 else { return nil }
            let c = bone.a + (bone.b - bone.a) * h, r = lerp(bone.ra, bone.rb, h), k = v / 180 * 0.75
            return (c + V3(-ax.y / l * k * r, ax.x / l * k * r, r * sqrt(1 - k * k)), sqrt(1 - k * k))
        default:
            let A = b.ear(part - 7, CatBody.earIn), B = b.ear(part - 7, CatBody.earOut), T = b.ear(part - 7, CatBody.earTip), mid = (A + B) * 0.5
            let half = (B - A) * 0.5 * (1 - u) * v, nr = simd_normalize(simd_cross(B - A, T - A)) * (part == 7 ? 1 : -1)
            return (mid + (T - mid) * u + half, nr.z)
        }
    }
}

/// 一張照片：判讀結果、校色後的顏色、每個像素的部位
final class PhotoView {
    let photo: Photo
    var title: String                // 顯示用的名稱
    var fit: CatFit { didSet { hits = CatSurface.map(fit, origin: V2(0, 0), step: 1, w: photo.img.w, h: photo.img.h) } }
    var hits: [SkinHit]
    var tone: PhotoTone
    var quality: Float = 1, headQuality: Float = 1
    /// 清楚程度；clarity 再加上骨架和照片吻合的程度
    var crisp: Float { 0.35 + 0.65 * smooth(0.10, 0.22, photo.sharp) }
    var clarity: Float { max(0.05, 1 - fit.jointError * 5) * fit.cover * crisp }
    /// 大頭貓是站姿：坐著、躺著時皮膚會跟著腿移動，同一個位置以站著的照片為準。u 是軀幹位置，腿看自己那條
    func posture(_ part: Int, _ u: Float) -> Float {
        func leg(_ i: Int) -> Float {
            let o = CatPose.P.legs.rawValue + i * 6, len: [Float] = i < 2 ? [1.5, 1.5, 1.15] : [1.7, 1.9, 1.7]
            let weighted: Float = (0..<3).reduce(Float(0)) { (acc: Float, j: Int) -> Float in
                acc + len[j] * cos(fit.pose.x[o + j * 2]) * cos(fit.pose.x[o + j * 2 + 1])
            }
            return weighted / len.reduce(Float(0), +)
        }
        guard part == 0 || (part >= 2 && part <= 5) else { return 1 }
        let k = part == 0 ? lerp((leg(2) + leg(3)) / 2, (leg(0) + leg(1)) / 2, smooth(0.35, 0.75, u)) : leg(part - 2)
        let low: Float = part == 0 ? lerp(0.5, 0.25, smooth(0.8, 0.95, u)) : 0.5   // 肩膀到胸口最容易被前腿拉走
        return low + (1 - low) * smooth(0.4, 0.8, k)
    }
    var cut: Float = 0.42
    var rear: Float = 0                           // 後頸左右兩邊各拍到多少（取少的那邊）
    var flank: [CatFlank.Shift?] = [nil, nil]     // 左、右側身的修正
    var nape: (dt: Float, dv: Float, sv: Float)?   // 後頸座標的修正
    var trust = [Float](repeating: 1, count: 9) // 每個部位和其他照片吻合的程度
    let fitter: CatFitter
    var label: [Int8] = []           // 每個像素的毛色編號

    /// 依毛色分類。先平均一小塊再判斷：身體用大一點的範圍，毛尖反光才不會被當成白毛；臉用小範圍保留小斑
    func classify(_ pal: FurPalette) {
        let w = photo.img.w, h = photo.img.h
        var sum = [SIMD4<Float>](repeating: .zero, count: (w + 1) * (h + 1))
        for y in 0..<h { var row = SIMD4<Float>.zero; for x in 0..<w {
            if photo.mask[y * w + x] > 0.5 { row += SIMD4(simd_min(Lab.linear(photo.img.px[y * w + x]) / tone.white, V3(1.25, 1.25, 1.25)), 1) }
            sum[(y + 1) * (w + 1) + x + 1] = sum[y * (w + 1) + x + 1] + row
        } }
        label = [Int8](repeating: -1, count: w * h)
        let S = fit.body.s, b = pal.base, m = pal.furs.indices.filter { $0 != b }.max { pal.furs[$0].share < pal.furs[$1].share }
        var c = [V3](repeating: .zero, count: w * h), t = [Float](repeating: 0, count: w * h), all: [Float] = []
        for y in 0..<h { for x in 0..<w where photo.mask[y * w + x] > 0.5 {
            let p = hits[y * w + x].part, r = max(1, Int(S * (p == 1 || p >= 7 ? 0.022 : 0.075)))
            let x0 = max(0, x - r), x1 = min(w, x + r + 1), y0 = max(0, y - r), y1 = min(h, y + r + 1), W = w + 1
            let q = sum[y1 * W + x1] - sum[y0 * W + x1] - sum[y1 * W + x0] + sum[y0 * W + x0], i = y * w + x
            c[i] = Lab.from(V3(q.x, q.y, q.z) / max(1, q.w))
            if let m { t[i] = pal.between(c[i], b, m); if p >= 0, p < 7, !hits[i].inner, (x + y) % 3 == 0 { all.append(t[i]) } }
        } }
        cut = PhotoView.threshold(all)
        for i in 0..<w * h where photo.mask[i] > 0.5 { label[i] = pal.skin(c[i]) ? -1 : Int8(pal.pick(c[i], base: b, cut: cut)) }
        // 背與脖子上的小斑點比平均用的框還小，會被旁邊的白毛沖淡：用小框再找一次，只收明顯夠深的
        if let m {
            let r = max(1, Int(S * 0.018)), W = w + 1, deep = lerp(cut, 1, 0.2); var spot = [Bool](repeating: false, count: w * h)
            for y in r..<max(r, h - r - 1) { for x in r..<max(r, w - r - 1) {
                let i = y * w + x, q = hits[i]; guard label[i] == Int8(b), q.part == 0, q.u > 0.05, q.u < 1.36, abs(q.v) < 110 else { continue }
                let a = sum[(y + r + 1) * W + x + r + 1] - sum[(y - r) * W + x + r + 1] - sum[(y + r + 1) * W + x - r] + sum[(y - r) * W + x - r]
                spot[i] = pal.between(Lab.from(V3(a.x, a.y, a.z) / max(1, a.w)), b, m) > deep
            } }
            var seen = [Bool](repeating: false, count: w * h)
            for s in 0..<w * h where spot[s] && !seen[s] {
                var comp = [s], k = 0; seen[s] = true
                while k < comp.count { let i = comp[k]; k += 1; for j in [i - 1, i + 1, i - w, i + w] where j >= 0 && j < w * h && spot[j] && !seen[j] { seen[j] = true; comp.append(j) } }
                if Float(comp.count) > S * S * 0.012 { for i in comp { label[i] = Int8(m) } }
            }
        }
        // 底色的小區塊裡如果沒有真正夠白的地方，那是反光，不是白毛
        guard pal.furs.count > 1 else { return }
        var seen = [Bool](repeating: false, count: w * h)
        for s in 0..<w * h where !seen[s] && label[s] == Int8(b) {
            var comp = [s], k = 0, sure = 0, edge = [Int](repeating: 0, count: pal.furs.count + 1); seen[s] = true
            while k < comp.count {
                let i = comp[k]; k += 1; if t[i] < cut * 0.45 { sure += 1 }
                let x = i % w; for j in [x > 0 ? i - 1 : -1, x < w - 1 ? i + 1 : -1, i - w, i + w] where j >= 0 && j < w * h {
                    if label[j] == Int8(b) { if !seen[j] { seen[j] = true; comp.append(j) } } else { edge[Int(label[j]) + 1] += photo.mask[j] > 0.5 ? 1 : 0 }
                }
            }
            if Float(sure) < Float(comp.count) * 0.12, let to = edge.indices.dropFirst().max(by: { edge[$0] < edge[$1] }), edge[to] > 0 { for i in comp { label[i] = Int8(to - 1) } }
        }
    }
    /// 某種毛色在這張照片裡的顏色（校色後），用來決定代表色
    func tones(_ k: Int) -> [V3] {
        guard tone.hasWhite else { return [] }
        let on = stride(from: 0, to: label.count, by: 11).filter { label[$0] == Int8(k) && photo.mask[$0] > 0.95 && hits[$0].part >= 0 && !hits[$0].inner }
        let step = max(1, on.count / 400)
        return stride(from: 0, to: on.count, by: step).map { Lab.from(simd_min(Lab.linear(photo.img.px[on[$0]]) / tone.white, V3(1, 1, 1))) }
    }
    /// 這張照片裡底色與主色的分界：兩群之間最少的地方（限制在合理範圍）
    static func threshold(_ t: [Float]) -> Float {
        guard t.count > 200 else { return 0.42 }
        var h = [Float](repeating: 0, count: 60); for v in t { h[max(0, min(59, Int((v + 0.5) * 30)))] += 1 }
        for _ in 0..<4 { let s = h; for i in 1..<59 { h[i] = s[i - 1] * 0.25 + s[i] * 0.5 + s[i + 1] * 0.25 } }
        // 太靠邊的谷底加一點代價，沒有明顯谷底時會停在預設值附近
        let lo = 23, hi = 31, tilt = Float(t.count) * 2e-4
        var i = lo, best = Float.greatestFiniteMagnitude
        for k in lo...hi { let cost: Float = h[k] + abs(Float(k) - 27.6) * tilt; if cost < best { best = cost; i = k } }
        return (Float(i) + 0.5) / 30 - 0.5
    }
    /// 校色後的 Lab
    func lab(_ srgb: V3) -> V3 { Lab.from(simd_min(Lab.linear(srgb) / tone.white, V3(1.25, 1.25, 1.25))) }

    /// 拿來分析毛色的樣本：看得清楚、不是眼睛鼻子耳朵
    func furSamples() -> [V3] {
        var o: [V3] = []
        for i in stride(from: 0, to: hits.count, by: 13) {
            let h = hits[i]; guard h.part >= 0, h.part < 7, h.face > 0.4, photo.mask[i] > 0.95, fit.hasBody || h.part == 1 else { continue }
            if h.part == 1 { let q = V3(h.q.x, abs(h.q.y), h.q.z); if simd_length(q - CatPose.eye) < 0.38 || simd_length(q - CatPose.nose) < 0.3 { continue } }
            o.append(lab(photo.img.px[i]))
        }
        return o
    }

    init(_ p: Photo) {
        photo = p; title = p.name; fitter = CatFitter(p); let f = fitter.fit(); fit = f
        hits = CatSurface.map(f, origin: V2(0, 0), step: 1, w: p.img.w, h: p.img.h)
        tone = PhotoTone(p, hits)
    }

    /// 花紋座標在這張照片的像素與可信度（0 = 看不到）
    func look(_ part: Int, _ u: Float, _ v: Float) -> (V2, Float)? {
        let head = part == 1 || part >= 7
        guard head ? fit.headOK : fit.hasBody, let (p, nz) = CatAtlas.point(part, u, v, fit.body) else { return nil }
        let x = pixel(p.x), y = pixel(-p.y), S = fit.body.s
        guard x >= 0, y >= 0, x < photo.img.w, y < photo.img.h, photo.mask[y * photo.img.w + x] > 0.6 else { return nil }
        let h = hits[y * photo.img.w + x], ear = part == 7 || part == 8, face = ear ? abs(nz) : nz
        guard face > (part == 1 ? 0.25 : 0.12), h.part >= 0 else { return nil }
        if ear && (Int(h.part) != part || nz > 0) { return nil } // 朝前的耳朵看不到背面的毛色
        if part == 1 && h.inner { return nil }
        var w = face * face
        let gap = h.z - p.z, same = Int(h.part) == part
        if part == 0 && (h.part == 1 || h.part >= 7) { return nil }
        if part == 0 && u > 1 { // 脖子：太靠近頭的輪廓，會混到臉
            let q = V2(p.x, p.y); for (c, r) in CatBody.headBalls { let o = fit.body.headPoint(c); if o.z > p.z - S && simd_length(q - V2(o.x, o.y)) < (r + 0.2) * fit.body.hs { return nil } }
        }
        if !same {
            // 被別的部位擋住。大腿、肩膀和軀幹連在一起，可以互相參考
            let root = (part == 0 && h.part >= 2 && h.part <= 5 && h.u < 0.36) || (part >= 2 && part <= 5 && u < 0.36 && h.part == 0)
            if gap > (root ? 1.1 : 0.25) * S { return nil }
            if root { w *= 0.35 } else { w *= 0.5 }
        } else if gap > 0.6 * S { return nil }
        return (V2(p.x, -p.y), w)
    }
}
