import AppKit
import simd
// 行為檢查，由 scripts/check.sh 編譯執行：<項目> <體型> <大小> --cats <資料夾>
// 體型：std 標準、chibi fork 預設、max 全部最大、min 全部最小、或單項如 head=max（欄位名見 Physique.swift）
// 大小：1 單位等於幾 pt，沒寫就是 58
let which = CommandLine.arguments[2]
let shape: Physique = {
    // Fork: the shipped default is Physique.chibi, so it must be checked
    // directly -- std/max/min never exercised its exact proportions
    // (leg 0.50, girth 1.86, length 0.64) for cover/touch/edge/slip/ground.
    if which == "chibi" { return Physique.chibi }
    var p = Physique()
    if which == "min" || which == "max" { for f in Physique.fields { p[keyPath: f.path] = which == "min" ? f.range.lowerBound : f.range.upperBound } }
    else if which != "std" { let k = which.split(separator: "="); let f = Physique.fields.first { $0.id == String(k[0]) }!; p[keyPath: f.path] = k[1] == "min" ? f.range.lowerBound : f.range.upperBound }
    return p
}()
let coat: Coat = { var c = Coat.loadAll()[0]; c.physique = shape; return c }(), r = try! Renderer()
var fails = 0
func check(_ ok: Bool, _ s: String) { if !ok { fails += 1 }; print(ok ? "  OK  " : "  NG  ", s) }
let S = CommandLine.arguments.count > 3 ? Double(CommandLine.arguments[3]) ?? 58 : 58
struct Rng { var s: UInt64; mutating func u() -> Double { s = s &* 6364136223846793005 &+ 1442695040888963407; return Double(s >> 33) / Double(1 << 31) } }
var trail: [Double] = []
final class Run {
    let b: Brain = { let b = Brain(); b.scale = Float(S); b.physique = shape; return b }(); var f = InputFrame(), out = CatFrame(), seen: Set<Mode> = []
    init(_ p: CGPoint = CGPoint(x: 500, y: 500), hz: Double = 60) { f.pointer = p; f.dt = Float(1 / hz) }
    func go(_ sec: Double, _ act: (Double, inout InputFrame) -> Void = { _, _ in }, each: (CatFrame, InputFrame) -> Void = { _, _ in }) {
        let n = Int((sec / Double(f.dt)).rounded())
        for i in 0..<n { f.left = false; f.right = false; f.middle = false; f.scroll = 0; f.volumeChanged = false; f.busy = false
            act(Double(i) * Double(f.dt), &f); f.time += Double(f.dt); out = b.update(f); if out.mode != .purr, out.mode != .dizzy { trail.append(f.pointer.x); if trail.count > 200 { trail.removeFirst(100) } }; seen.insert(out.mode); each(out, f) }
    }
    func line(_ dx: Double, _ dy: Double, _ sec: Double) { let p = f.pointer; go(sec, { t, f in let k = min(1, t / sec + 1 / 60 / sec); f.pointer = CGPoint(x: p.x + dx * k, y: p.y + dy * k) }) }
}
/// 某個螢幕點（相對腳底，單位）被貓蓋住的透明度，只看身體不看白邊
func alpha(_ o: CatFrame, _ p: CGPoint) -> Double {
    let n = 145, rig = Rig(pose: o.pose, yaw: o.yaw, coat: coat, pixels: V2(145, 145), unitsPerPixel: 2.5 / 145, ink: Rig.stickerInkPt / Float(S), border: Rig.stickerBorderPt / Float(S), time: 0)
    let im = r.image(rig, coat: coat, size: n)!, d = im.dataProvider!.data! as Data
    let ux = (p.x - o.root.x) / S, uy = (p.y - o.root.y) / S - Double(Rig.canvasCenter.y)
    let x = Int((ux / 2.5 + 0.5) * 145), y = Int((0.5 - uy / 2.5) * 145)
    var m = 0.0 // 點擊點周圍半徑 2pt 的最大值
    for dy in -2...2 { for dx in -2...2 where dx * dx + dy * dy <= 4 { let i = ((y + dy) * n + x + dx) * 4
        if x + dx >= 0, x + dx < n, y + dy >= 0, y + dy < n { m = max(m, Double(d[i + 3]) / 255) } } }
    return m
}
func pawDist(_ o: CatFrame, _ p: CGPoint, _ paw: V3) -> Double {
    let g = Rig(pose: o.pose, yaw: o.yaw, coat: coat, pixels: V2(1, 1), unitsPerPixel: 1, ink: 0, border: 0, time: 0)
    let u = g.uniforms[paw == o.pose.pawFL ? 16 : 19], q = V3(u.x, u.y, u.z)
    let c = V3(0, 0, 0.27), rpr = simd_float3x3(simd_quatf(angle: o.pose.pitch, axis: V3(0, 1, 0)) * simd_quatf(angle: o.pose.roll, axis: V3(1, 0, 0)))
    let rz = simd_float3x3(simd_quatf(angle: o.yaw + o.pose.yaw, axis: V3(0, 0, 1)))
    let w = rz * (rpr * (q + V3(0.022, 0, 0) - c) + c) + V3(0, 0, o.pose.lift), s = Rig.project(w)
    return hypot(Double(s.x) - (p.x - o.root.x) / S, Double(s.y) - (p.y - o.root.y) / S) * S
}
let only = CommandLine.arguments.dropFirst().first ?? "all"
let dirs = stride(from: 0, to: 360, by: 30).map { Double($0) * .pi / 180 }

if only == "all" || only == "cover" {
    print("== 點擊點有沒有被蓋住（alpha > 0.6 算蓋住）")
    for (name, sec, act) in [("站", 0.6, { (_: Double, _: inout InputFrame) in }), ("坐到睡", 28, { (_: Double, _: inout InputFrame) in }),
                             ("滾", 1.0, { (t: Double, f: inout InputFrame) in f.scroll = -5 }), ("忙", 1.5, { (t: Double, f: inout InputFrame) in f.busy = true }),
                             ("中鍵", 1.0, { (t: Double, f: inout InputFrame) in f.middle = true }), ("喵", 0.8, { (t: Double, f: inout InputFrame) in f.volumeChanged = t < 0.01 })] {
        var bad: [String: Int] = [:], total = 0, longest = 0
        for a in dirs { let q = Run(); q.line(cos(a) * 160, sin(a) * 160, 0.5); q.go(0.35); var k = 0, yaw = q.out.yaw, run = 0
            q.go(sec, act, each: { o, f in k += 1
                // 停下後轉身會從點擊點旁邊掃過去，逐格量掃多久；其他時候完全不能擋
                let turning = name == "坐到睡" && abs(sin(o.yaw) - sin(yaw)) + abs(cos(o.yaw) - cos(yaw)) > 0.01; yaw = o.yaw
                if turning { run = alpha(o, f.pointer) > 0.6 ? run + 1 : 0; longest = max(longest, run); return }; run = 0
                if k % (sec > 10 ? 40 : 6) == 0 { total += 1; if alpha(o, f.pointer) > 0.6 { bad["\(o.mode) \(Int(a * 180 / .pi))°", default: 0] += 1 } } }) }
        check(bad.isEmpty, "\(name)：\(bad.values.reduce(0, +))/\(total) \(bad.sorted { $0.key < $1.key }.map { "\($0.key)×\($0.value)" }.joined(separator: " "))")
        if name == "坐到睡" { check(longest <= 8, "停下後轉身，擋住點擊點最久 \(longest) 格（8 格以內，約 0.13 秒）") }
    }
    for m in [Mode.purr, .dizzy, .stretch] { var bad = 0, total = 0
        for a in [0.0, .pi] { let q = Run(); q.line(cos(a) * 160, 0, 0.5); q.go(0.4); q.b.play(m); var k = 0
            q.go(1.3, each: { o, f in k += 1; if k % 6 == 0 { total += 1; if alpha(o, f.pointer) > 0.6 { bad += 1 } } }) }
        check(bad == 0, "\(m)：\(bad)/\(total)") }
}
if only == "all" || only == "slip" { // 呼嚕轉圈：踩著地的腳不能跟著身體滑，四隻腳不能互相穿過去。看骨架算完的位置，體型也算在內
    func feet(_ i: Int) -> [V3] { let t = Float(i) / 120, p = Anim.purr(AnimContext(), t: t), yaw: Float = -0.75 * .pi, y = yaw + p.yaw
        let u = Rig(pose: p, yaw: yaw, coat: coat, pixels: V2(145, 145), unitsPerPixel: 2.5 / 145, ink: Rig.stickerInkPt / Float(S), border: Rig.stickerBorderPt / Float(S), time: 0).uniforms
        return [16, 19, 22, 25].map { V3(u[$0].x * cos(y) - u[$0].y * sin(y), u[$0].x * sin(y) + u[$0].y * cos(y), u[$0].z) } }
    let all = (0...252).map(feet), floor = all[0].map(\.z); var slide: Float = 0, down = all[0].map { Optional($0) }
    for f in all { for k in 0..<4 { if f[k].z > floor[k] + 0.004 { down[k] = nil } else if let d = down[k] { slide = max(slide, simd_length(f[k] - d)) } else { down[k] = f[k] } } }
    func gap(_ f: [V3]) -> Float { (0..<4).flatMap { a in (0..<a).map { simd_length(f[a] - f[$0]) } }.min()! }
    let near = all.map(gap).min()! / gap(all[0])
    check(slide < 0.03 && near > 0.85, String(format: "呼嚕轉一圈：踩下去之後最多滑開 %.3f（貓高約 1）、兩隻腳最近是站著時的 %.0f%%", slide, near * 100))
}
if only == "all" || only == "touch" {
    print("== 手碰點擊點（指尖到點擊點的距離 pt）")
    for hz in [30.0, 60, 120] { for left in [true, false] {
        var worst = 0.0, minFrames = 999, first = 0.0
        for a in dirs { let q = Run(hz: hz); q.line(cos(a) * 160, sin(a) * 160, 0.5); q.go(0.4); var best = 99.0, touch = 0, t = 0.0, at = -1.0
            q.go(0.5, { t, f in if t == 0 { if left { f.left = true } else { f.right = true } } }, each: { o, f in
                let d = pawDist(o, f.pointer, left ? o.pose.pawFL : o.pose.pawFR); best = min(best, d); if d < max(4, S * 0.044) { touch += 1; if at < 0 { at = t } }; t += 1 / hz })
            worst = max(worst, best); minFrames = min(minFrames, touch); first = max(first, at) }
        check(worst < max(3, S * 0.033) && Double(minFrames) / hz > 0.06, String(format: "%.0fHz %@ 只按一幀：最差最近距離 %.2f、最少接觸 %d 幀（%.0f ms）、最慢 %.0f ms 碰到", hz, left ? "左" : "右", worst, minFrames, Double(minFrames) / hz * 1000, first * 1000))
    } }
}
if only == "all" || only == "slip" {
    // 量畫出來的腳（Rig 換算體型之後）。前後兩幀都著地才算：剛落地那一幀的位移是抬腳的動作，算進去會隨更新率變
    print("== 滑步（著地的腳相對地面的速度 / 前進速度）")
    func slip(_ v: Double, _ deg: Double) -> Double {
        let q = Run(CGPoint(x: 0, y: 0)), a = deg * .pi / 180; q.go(0.1); var prev: [V2] = [], down = [false, false, false, false], sum = 0.0, n = 0, t = 0.0
        q.go(5, { t, f in f.pointer = CGPoint(x: cos(a) * v * t, y: sin(a) * v * t) }, each: { o, _ in t += 1 / 60
            let rz = simd_float3x3(simd_quatf(angle: o.yaw, axis: V3(0, 0, 1)))
            let u = Rig(pose: o.pose, yaw: o.yaw, coat: coat, pixels: V2(1, 1), unitsPerPixel: 1, ink: 0, border: 0, time: 0).uniforms
            let now = [16, 19, 22, 25].map { i -> V2 in let s = Rig.project(rz * V3(u[i].x, u[i].y, 0)); return V2(Float(o.root.x / S) + s.x, Float(o.root.y / S) + s.y) }
            let on = [o.pose.pawFL, o.pose.pawFR, o.pose.pawHL, o.pose.pawHR].map { $0.z < 0.0455 }
            if t > 1 { for i in 0..<4 where on[i] && down[i] { sum += Double(simd_distance(now[i], prev[i])) * S * 60; n += 1 } }
            prev = now; down = on })
        return n == 0 ? .infinity : sum / Double(n) / v   // 沒量到任何一步也算沒過
    }
    /// 步伐跟得上的最快速度（pt/秒）：左右是大小 × 7，往上下因為畫面壓扁是大小 × 3.2
    func limit(_ deg: Double) -> Double { let a = deg * .pi / 180; return 7 * S / hypot(cos(a), sin(a) / Double(Rig.sinB)) }
    func say(_ v: Double, _ deg: Double, _ k: Double) -> String { String(format: "%4.0f pt/s 方向 %4.0f°：%.0f%%", v, deg, k * 100) }
    // 標準體型 3%；調過身體長度時後腳會跟著臀部前後擺，給 10%；往斜上 45 度時朝向差幾度，給 15%
    let most = which == "std" ? 0.03 : 0.10
    for d in [0.0, 180, 90, -90, 45, -45] { let ks = [0.15, 0.3, 0.5, 0.75, 1].map { ($0 * limit(d), slip($0 * limit(d), d)) }, worst = ks.max { $0.1 < $1.1 }!
        check(worst.1 < (d == 45 ? 0.15 : most), "上限 \(Int(limit(d))) pt/s 以內，最差 " + say(worst.0, d, worst.1)) }
    print("   以下是已知限制，只列出數字")
    for (d, k) in [(0.0, 1.25), (0, 1.5), (0, 2), (90, 1.25), (90, 1.5), (90, 2)] { print("   超過上限", say(k * limit(d), d, slip(k * limit(d), d))) }
    // 朝向差 0.2 弧度以內不轉，沒對準時腳會往旁邊滑。每 10 度量一次，列出超過 15% 的
    for d in stride(from: -90.0, through: 90, by: 10) { let v = limit(d) / 2, k = slip(v, d); if k > 0.15 { print("   朝向沒對準", say(v, d, k)) } }
}
if only == "all" || only == "ground" {
    // 每個動作（翻身、滾動除外）的身體、手肘、膝蓋、腳掌都不能低於地面；趴和睡還要真的貼在地上
    print("== 貼地")
    let parts = [("臀", 6), ("腰", 7), ("胸", 8), ("左前肘", 15), ("左前掌", 16), ("右前肘", 18), ("右前掌", 19), ("左後膝", 21), ("左後掌", 22), ("右後膝", 24), ("右後掌", 25)]
    var sunk: [String] = []
    for m in Mode.allCases { let q = Run(); q.go(0.5); q.b.play(m); q.go(0.3); var low = [Float](repeating: 9, count: parts.count), rest = low   // 開頭的過場、演完切回去的過場都不算
        q.go(2.1, each: { o, _ in guard o.mode == m, abs(o.pose.roll) < 0.05, abs(o.pose.pitch) < 0.05 else { return }
            let u = Rig(pose: o.pose, yaw: o.yaw, coat: coat, pixels: V2(1, 1), unitsPerPixel: 1, ink: 0, border: 0, time: 0).uniforms
            rest = parts.map { u[$0.1].z - u[$0.1].w + o.pose.lift }; for i in parts.indices { low[i] = min(low[i], rest[i]) } })
        for i in parts.indices where low[i] < -0.03 { sunk.append("\(m) \(parts[i].0) " + String(format: "%.3f", low[i])) }
        if m == .lie || m == .sleep { // 腰和膝蓋本來就離地；腿短到伸直才碰得到腳掌時，手肘也彎不到地上
            let skip = shape.leg < 0.9 ? [1, 3, 5, 7, 9] : [1, 7, 9], off = parts.indices.filter { !skip.contains($0) && abs(rest[$0]) > 0.03 }.map { parts[$0].0 + String(format: " %+.3f", rest[$0]) }
            check(off.isEmpty, "\(m)：肚子、手肘、腳掌都貼著地面 \(off)") } }
    check(sunk.isEmpty, "沒有部位陷進地面 \(sunk)")
}
if only == "all" || only == "false" {
    print("== 正常移動誤判晃動（模擬 40 分鐘）")
    var g = Rng(s: 11), wrong: [String: Int] = [:], secs = 0.0; let q = Run()
    q.b.restEnabled = false
    func note(_ k: String) { if q.seen.contains(.purr) || q.seen.contains(.dizzy) { wrong[k, default: 0] += 1 }; q.seen = [] }
    while secs < 2400 {
        let p = q.f.pointer, t0 = q.f.time, k = g.u()
        if k < 0.6 { // 瞄準目標：快速移動、可能過頭再修正一兩次
            var from = p; let goal = CGPoint(x: g.u() * 1700, y: g.u() * 1000); var target = CGPoint(x: goal.x + (g.u() - 0.5) * 90, y: goal.y + (g.u() - 0.5) * 60); var d = 0.2 + g.u() * 0.5
            for _ in 0..<3 { let a = from, b = target; q.go(d, { t, f in let k = min(1, t / d), e = k * k * k * (10 - 15 * k + 6 * k * k); f.pointer = CGPoint(x: a.x + (b.x - a.x) * e, y: a.y + (b.y - a.y) * e) }); from = q.f.pointer; target = CGPoint(x: goal.x + (g.u() - 0.5) * 14, y: goal.y + (g.u() - 0.5) * 10); d = 0.12 + g.u() * 0.1 }
            if !q.seen.isDisjoint(with: [.purr, .dizzy]) { print("   瞄準誤判", q.seen.contains(.purr) ? "purr" : "", q.seen.contains(.dizzy) ? "dizzy" : "", trail.suffix(90).enumerated().filter { $0.offset % 3 == 0 }.map { Int($0.element) }) }
            note("瞄準")
        } else if k < 0.72 { let am = 2 + g.u() * 5, hz = 1 + g.u() * 6; q.go(1.5, { t, f in f.pointer = CGPoint(x: p.x + sin(t * hz * 6.28) * am, y: p.y) }); note("手抖") }
        else if k < 0.82 { let rr = 30 + g.u() * 120, hz = 0.5 + g.u() * 1.5; q.go(2, { t, f in f.pointer = CGPoint(x: p.x + (cos(t * hz * 6.28) - 1) * rr, y: p.y + sin(t * hz * 6.28) * rr) }); note("畫圈") }
        else if k < 0.92 { let w = 200 + g.u() * 500; q.go(4, { t, f in let line = floor(t / 0.8), u = t / 0.8 - line; f.pointer = CGPoint(x: p.x + w * (u < 0.8 ? u / 0.8 : (1 - u) / 0.2), y: p.y - 20 * line) }); note("逐行閱讀") }
        else { let w = 60 + g.u() * 200; q.go(2, { t, f in f.left = true; f.pointer = CGPoint(x: p.x + sin(t * 4 * 6.28) * w, y: p.y) }); note("按住來回選字") }
        secs += q.f.time - t0
    }
    check(wrong.isEmpty, "誤判：\(wrong)")
    print("== 各種晃法")
    for hz in [60.0, 120] { for (w, h, want) in [(30.0, 3.0, Mode.purr), (46, 2.6, .purr), (60, 2, .purr), (80, 3, .purr), (150, 4, .dizzy), (210, 4.2, .dizzy), (300, 3.5, .dizzy), (400, 5, .dizzy)] {
        let q = Run(hz: hz); q.go(0.3); let p = q.f.pointer; var at = -1.0, t0 = 0.0
        q.go(2.5, { t, f in f.pointer = CGPoint(x: p.x + sin(t * h * 6.283) * w / 2, y: p.y + sin(t * 7) * 6) }, each: { o, _ in if o.mode == want, at < 0 { at = t0 }; t0 += 1 / hz })
        let other: Mode = want == .purr ? .dizzy : .purr
        check(at >= 0 && !q.seen.contains(other), String(format: "%.0fHz 幅度 %.0f 頻率 %.1f → %@，%.2f 秒觸發%@", hz, w, h, want.rawValue, at, q.seen.contains(other) ? "（也出現 \(other)）" : ""))
    } }
}
if only == "all" || only == "react" {
    // 往上走會背對，停下 3 秒後才轉回看得到臉的方向；中途再動一下要重新算
    for (name, dx, dy) in [("正上", 0.0, 200.0), ("左上", -80, 190), ("右上", 80, 190)] {
        let q = Run(); q.go(0.3); q.line(dx, dy, 0.6); let t0 = q.f.time; var back: Double?, turned: Double?, sit: Double?
        q.go(5, each: { o, f in let t = f.time - t0
            if back == nil, sin(o.yaw) < 0 { back = t }; if turned == nil, sin(o.yaw) < -0.7 { turned = t }; if sit == nil, o.mode == .sit { sit = t } })
        check(sit != nil && turned != nil && sit! > turned!, "\(name)站著轉回來，才坐下（\(turned.map { String(format: "%.2f", $0) } ?? "無")、\(sit.map { String(format: "%.2f", $0) } ?? "無")）")
        check(back.map { (2.9...3.6).contains($0) } ?? false, "\(name)停下後 \(back.map { String(format: "%.2f", $0) } ?? "沒有轉回來") 秒轉回來")
    }
    do { let q = Run(); q.go(0.3); q.line(0, 200, 0.6); q.go(2.5); q.line(0, 40, 0.15); q.go(2.5); let still = sin(q.out.yaw) > 0; q.go(1.5); check(still && sin(q.out.yaw) < 0, "中途再往上走，重新算 3 秒") }
    print("== 打斷與反應")
    var late: [String] = []
    for m in Mode.allCases where ![.move, .pawL].contains(m) { let q = Run(); q.go(0.3); q.b.play(m); q.go(0.7)
        // Fork wake spec (docs/fork-motion-realism.md): from lie/sleep
        // the paw queues behind lift+stretch -- first-frame reaction
        // is ears/eyes/head, paw lands after the stretch (~0.85 s lie,
        // ~1.15 s sleep). Every other mode keeps paw-in-first-frame.
        let before = q.out
        var t = 0.0, at = -1.0, react = false
        q.go([.lie, .sleep].contains(m) ? 1.6 : 0.4, { _, f in f.left = true }, each: { o, _ in
            if t == 0 { react = o.pose.eyeOpen - before.pose.eyeOpen > 0.1
                || before.pose.earBack - o.pose.earBack > 0.03
                || o.pose.head.z - before.pose.head.z > 0.008 }
            if o.mode == .pawL, at < 0 { at = t }; t += 1 / 60 })
        if [.lie, .sleep].contains(m) {
            if !react || !(0.5...1.6).contains(at) { late.append("\(m) react=\(react) paw=\(at)") }
        } else if at != 0 { late.append("\(m) \(at)") } }
    check(late.isEmpty, "任何動作中點擊都在當下那一幀反應（lie/sleep 先抬頭開眼、伸完懶腰才拍） \(late)")
    let q = Run(); q.go(29); check(q.out.mode == .sleep && !q.out.active, "29 秒後睡著且 active = false")
    let p = q.f.pointer; var hist: [Mode] = []; q.go(0.1, { t, f in f.pointer = CGPoint(x: p.x + 200 * t + 4, y: p.y) }, each: { o, _ in hist.append(o.mode) }); check(hist[0] == .sleep && q.out.active, "睡著時一動先抬頭（fork wake lift）變 \(hist[0])，active \(q.out.active)")
    hist = []; q.go(3, each: { o, _ in if hist.last != o.mode { hist.append(o.mode) } }); check(hist.contains(.stretch), "醒來後 \(hist)")
    // 「喵！」要在動作結束前淡完，不能整塊突然消失
    for hz in [30.0, 60, 120] { let q = Run(hz: hz); q.go(0.3); var last = 0.0, full = 0.0
        q.go(1.2, { t, f in f.volumeChanged = t == 0 }, each: { o, _ in guard o.mode == .meow else { return }
            let c = CGContext(data: nil, width: 300, height: 300, bitsPerComponent: 8, bytesPerRow: 1200, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            c.translateBy(x: 100, y: 50); Effects.draw(o.effects, in: c, head: CGPoint(x: 20, y: 60), scale: 58, top: 0)
            let d = c.makeImage()!.dataProvider!.data! as Data; last = Double(stride(from: 3, to: d.count, by: 4).map { d[$0] }.max()!) / 255; full = max(full, last) })
        check(full > 0.99 && last < 0.15, String(format: "%.0fHz 喵的對話框：最濃 %.2f，動作最後一幀剩 %.2f", hz, full, last)) }
    // 每種語言的「喵！」長短不同，對話框都不能超出桌面那塊畫布（超出會被切掉）
    let s = CGFloat(S), pad = (Effects.margin * s).rounded(.up), side = Int((CGFloat(Rig.canvasSpan) * s).rounded(.up) + pad * 2), out = 80, w = side + out * 2
    for l in Language.allCases { L10n.choice = l; var room = out
        for k in 0..<16 { let t = Float(k % 4) * 0.12 + 0.12, yaw = Float(k / 2) * .pi / 4
            let g = Rig(pose: Anim.meow(AnimContext(), t: t), yaw: yaw, coat: coat, pixels: V2(200, 200), unitsPerPixel: 2.5 / 200, ink: 0.013, border: 0.026, time: 0)
            let c = CGContext(data: nil, width: w, height: w, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            c.translateBy(x: CGFloat(w) / 2 - CGFloat(Rig.canvasCenter.x) * s, y: CGFloat(w) / 2 - CGFloat(Rig.canvasCenter.y) * s)
            Effects.draw([Effect(kind: .meow, t: t)], in: c, head: CGPoint(x: CGFloat(g.headScreen.x) * s, y: CGFloat(g.headScreen.y) * s), scale: s, top: CGFloat(g.earTop) * s)
            let d = c.data!.assumingMemoryBound(to: UInt8.self)
            for y in 0..<w { for x in 0..<w where d[(y * w + x) * 4 + 3] > 5 { room = min(room, x - out, y - out, out + side - 1 - x, out + side - 1 - y) } } }
        check(room >= 0, "\(l.name)的「\(L10n.tables[l]?["meow"] ?? "")」離畫布邊界至少 \(room) pt") }
    L10n.choice = nil
    let n = Run(); n.b.restEnabled = false; n.go(40); check(n.seen == [.move], "restEnabled = false：\(n.seen)，active \(n.out.active)")
    for m in Mode.allCases { let q = Run(); q.go(0.5); q.b.play(m); var ok = false; q.go(0.1); ok = q.out.mode == m; q.go(5); check(ok && [.move, .sit].contains(q.out.mode), "試播 \(m) → 結束後 \(q.out.mode)") }
}
if only == "all" || only == "wild" {
    print("== 極端輸入")
    var g = Rng(s: 5), bad = 0, seen: Set<Mode> = [], jump: Float = 0, big = ""; _ = jump; _ = big
    let dts: [Float] = [0, 1 / 120, 1 / 60, 1 / 60, 1 / 60, 0.5, 2, -1, Float.nan]
    for run in 0..<60 { let b: Brain = { let b = Brain(); b.scale = Float(S); b.physique = shape; return b }(); var f = InputFrame(), last: CatFrame?, l = false, rr = false, m = false
        for i in 0..<3000 {
            f.dt = dts[Int(g.u() * (run % 2 == 0 ? 5.0 : 9.0))]
            let k = g.u()
            if k < 0.02 { f.pointer = CGPoint(x: g.u() * 6000 - 3000, y: g.u() * 6000 - 3000) } else if k < 0.5 { f.pointer.x += (g.u() - 0.5) * 60; f.pointer.y += (g.u() - 0.5) * 40 } else if k < 0.503 { f.pointer = CGPoint(x: Double.nan, y: .infinity) }
            if !f.pointer.x.isFinite, g.u() < 0.5 { f.pointer = .zero }
            if g.u() < 0.03 { l.toggle() }; if g.u() < 0.02 { rr.toggle() }; if g.u() < 0.01 { m.toggle() }
            f.left = l; f.right = rr; f.middle = m; f.scroll = g.u() < 0.1 ? Float(g.u() - 0.5) * 900 : (g.u() < 0.001 ? .nan : 0); f.volumeChanged = g.u() < 0.01; f.busy = g.u() < 0.2
            if g.u() < 0.003 { b.play(Mode.allCases.randomElement()!) }
            f.time = Double(i) / 60; let o = b.update(f); seen.insert(o.mode)
            let rig = Rig(pose: o.pose, yaw: o.yaw, coat: coat, pixels: V2(100, 100), unitsPerPixel: 0.025, ink: 0.01, border: 0.02, time: 0)
            var ok = o.yaw.isFinite && o.root.x.isFinite && o.root.y.isFinite && o.yarnAngle.isFinite && o.clickAge.isFinite && o.effects.allSatisfy { $0.t.isFinite && $0.t >= 0 } && abs(o.root.x) < 1e5
            for j in 0..<64 where !o.pose.v[j].isFinite { ok = false }
            for u in rig.uniforms where !(u.x.isFinite && u.y.isFinite && u.z.isFinite && u.w.isFinite) { ok = false }
            if !ok { bad += 1 }
            // 連續性：一般 dt 下，頭在一幀內的移動量（貓座標）
            if g.u() < 0, let p = last, f.dt == 1 / 60 { let d = simd_distance(p.pose.head, o.pose.head); if d > jump { jump = d; big = "\(p.mode)→\(o.mode)" } }
            last = o } }
    check(bad == 0, "180000 幀，壞值 \(bad)；出現 \(seen.count) 種模式")
    // 連續性：一般操作下，換動作不能跳格
    var pr: CatFrame?; let q = Run(); var top: [(Double, String)] = []
    for step in Sim.script { let p0 = q.f.pointer; q.go(step.length, { t, f in step.act(t, p0, &f) }, each: { o, _ in
        if let p = pr { func w(_ v: V3, _ f: CatFrame) -> V2 { let c = V3(0, 0, 0.27); let m = simd_float3x3(simd_quatf(angle: f.yaw + f.pose.yaw, axis: V3(0, 0, 1)) * simd_quatf(angle: f.pose.pitch, axis: V3(0, 1, 0)) * simd_quatf(angle: f.pose.roll, axis: V3(1, 0, 0))); return Rig.project(m * (v - c) + c) }
            let d = Double(simd_distance(w(p.pose.head, p), w(o.pose.head, o))); top.append((d * S, "\(step.name) \(p.mode)→\(o.mode)")) }
        pr = o }) }
    top.sort { $0.0 > $1.0 }; print("   頭相對腳底單幀位移前幾名（pt）", top.prefix(8).map { String(format: "%.1f %@", $0.0, $0.1) })
}
print(fails == 0 ? "全部通過" : "\(fails) 項沒過")
if only == "all" || only == "human" {
    print("== 不規則的人手晃動（每趟幅度 ±30%、時間 ±25%、慢慢飄移，各 200 次）")
    var g = Rng(s: 99)
    for (w, half, want) in [(35.0, 0.17, Mode.purr), (60, 0.2, .purr), (90, 0.2, .purr), (180, 0.12, .dizzy), (260, 0.12, .dizzy), (400, 0.15, .dizzy)] {
        var hit = 0, wrong = 0, sum = 0.0
        for _ in 0..<200 { let q = Run(); q.go(0.2); var x0 = q.f.pointer.x, dir = 1.0, t0 = 0.0, at = -1.0; let y = q.f.pointer.y, base = x0
            for _ in 0..<Int(1.8 / half) { let goal = base + dir * w / 2 * (0.7 + 0.6 * g.u()), d = half * (0.75 + 0.5 * g.u()), a = x0
                q.go(d, { t, f in let k = min(1, t / d); f.pointer = CGPoint(x: a + (goal - a) * k * k * (3 - 2 * k), y: y + (g.u() - 0.5) * 3) }, each: { o, _ in if o.mode == want, at < 0 { at = t0 }; t0 += 1 / 60 })
                x0 = q.f.pointer.x; dir = -dir }
            if at >= 0 { hit += 1; sum += at }; if q.seen.contains(want == .purr ? .dizzy : .purr) { wrong += 1 } }
        check(hit > 180, String(format: "幅度 %.0f 單趟 %.2f 秒 → %@：觸發 %d/200、平均 %.2f 秒、混到另一種 %d", w, half, want.rawValue, hit, sum / Double(max(hit, 1)), wrong))
    }
    var o = CatFrame(); o.pose = Anim.stand(AnimContext()); o.yaw = 0
    print("   遮擋取樣校正：身體中心 \(alpha(o, CGPoint(x: 0, y: 0.36 * S)))、空白處 \(alpha(o, CGPoint(x: 60, y: 60)))")
}
if only == "all" || only == "drag" {
    let ball = Brain.ballRadius(S); print("== 拖曳：手到毛線球中心的距離（球半徑 \(ball) pt）")
    // Fork motion spec (docs/fork-motion-realism.md): the cat has a
    // fixed own speed (drag grip 5.4, slipped chase 6.2 u/s) and
    // accel/jerk caps, so it cannot stay glued to a ball dragged
    // faster than that in ground units (screen y is compressed by
    // sinB, so vertical pt/s is more ground speed than horizontal).
    // Measure steady grip over the last 0.5s of a 6s drag and only
    // require paw-on-ball when the ground speed is within the cap;
    // faster drags must slip and chase, never teleport.
    for v in [80.0, 300, 700, 1500] { for a in [0.0, .pi, .pi / 4, -.pi / 2] {
        let q = Run(); q.go(0.3); let p = q.f.pointer; var worst = 0.0, sum = 0.0, n = 0.0, modes: Set<Mode> = []
        q.go(6.0, { t, f in f.left = true; f.pointer = CGPoint(x: p.x + cos(a) * v * t, y: p.y + sin(a) * v * t) }, each: { o, f in
            if f.time > 5.8 { modes.insert(o.mode); let d = max(pawDist(o, f.pointer, o.pose.pawFL), pawDist(o, f.pointer, o.pose.pawFR)); worst = max(worst, d); sum += d; n += 1 } })
        let groundV = v / S * hypot(cos(a), sin(a) / Double(Rig.sinB))
        check(modes == [.drag] && (sum / n < ball + 4 || groundV > 6.2), String(format: "%4.0f pt/s 方向 %4.0f°：平均 %.1f、最遠 %.1f", v, a * 180 / .pi, sum / n, worst))
    } }
    let q = Run(); q.go(0.3); var h: [Mode] = []; let p = q.f.pointer
    q.go(1.6, { t, f in f.left = t < 1.0; f.right = t > 0.3 && t < 0.6; f.pointer.x = p.x + min(4, t * 100) }, each: { o, _ in if h.last != o.mode { h.append(o.mode) } })
    // 拖著檔案：不畫毛線球，其他都跟平常拖曳一樣
    func drag(_ carrying: Bool) -> [(Bool, Pose, CGPoint, Float)] {
        let q = Run(); q.go(0.3); let p = q.f.pointer; var l: [(Bool, Pose, CGPoint, Float)] = []
        q.go(1.0, { t, f in f.left = true; f.carrying = carrying; f.pointer.x = p.x + 300 * t }, each: { o, _ in l.append((o.yarn, o.pose, o.root, o.yaw)) }); return l
    }
    let plain = drag(false), held = drag(true)
    check(plain.contains { $0.0 } && !held.contains { $0.0 }, "拖著檔案：不畫毛線球")
    check(zip(plain, held).allSatisfy { $0.1.v == $1.1.v && $0.2 == $1.2 && $0.3 == $1.3 }, "拖著檔案：動作和位置跟平常拖曳一樣（\(plain.count) 格）")
    check(h == [.move, .pawL, .pawR, .pawL, .move] || h == [.pawL, .pawR, .pawL, .move], "按住左鍵再點右鍵：\(h.map(\.rawValue))")
}
if only == "edge" {
var worst: [String: Double] = [:], n = 0
for m in Mode.allCases { for a in [0.0, .pi, .pi / 2, -.pi / 2, .pi / 4] {
    let q = Run(); q.line(cos(a) * 200, sin(a) * 200, 0.4); q.b.play(m); var k = 0
    q.go(1.6, each: { o, f in k += 1; guard k % 5 == 0 else { return }; n += 1
        let rig = Rig(pose: o.pose, yaw: o.yaw, coat: coat, pixels: V2(200, 200), unitsPerPixel: 2.5 / 200, ink: Rig.stickerInkPt / Float(S), border: Rig.stickerBorderPt / Float(S), time: 0)
        let d = r.image(rig, coat: coat, size: 200)!.dataProvider!.data! as Data
        for e in 0..<200 { for i in [e, 199 * 200 + e, e * 200, e * 200 + 199] { let v = Double(d[i * 4 + 3]) / 255; if v > 0.02 { worst["\(o.mode)", default: 0] = max(worst["\(o.mode)", default: 0], v) } } }
    }) } }
check(worst.isEmpty, "\(n) 張，碰到畫布邊（會被切掉）的模式：\(worst)")
}
print(fails == 0 ? "最終：全部通過" : "最終：\(fails) 項沒過")
