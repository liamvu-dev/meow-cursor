import AppKit
import QuartzCore
import simd
import SwiftUI

// 面板裡的貓：即時預覽、貼紙縮圖、貓臉。

// MARK: - 離屏圖

/// 縮圖與貓臉，算過就留著。面板關掉時一起釋放。
final class PanelArt {
    struct Sticker { let image: CGImage; let size: CGSize }
    let renderer: Renderer
    /// 同一隻貓、同一個長相的縮圖；體型或毛色變了就整組換掉
    private struct Shelf { let style: Coat.Style; var items: [String: Sticker] = [:] }
    private var faces: [String: (style: Coat.Style, image: CGImage)] = [:], stickers: [String: Shelf] = [:], presets: [String: Shelf] = [:]
    /// 選毛色頁的縮圖，內容固定
    private var templates: [String: Sticker] = [:]
    private var knit: (theme: PanelTheme, cloth: PanelKnit.Cloth)?
    init(renderer: Renderer) { self.renderer = renderer }

    func cloth(_ t: PanelTheme) -> PanelKnit.Cloth? {
        if let k = knit, k.theme == t { return k.cloth }
        guard let im = PanelKnit.cloth(t) else { return nil }
        knit = (t, im); return im
    }

    /// center 是畫面中心（單位），span 是畫面寬幾單位
    static func shot(_ r: Renderer, _ coat: Coat, _ pose: Pose, yaw: Float, center: V2, span: Float, px: Int,
                     ink: Float = 0.014, border: Float = 0.032, time: Float = 0) -> CGImage? {
        r.image(rig(coat, pose, yaw: yaw, center: center, span: span, px: Float(px), ink: ink, border: border, time: time), coat: coat, size: px)
    }
    static func rig(_ coat: Coat, _ pose: Pose, yaw: Float, center: V2, span: Float, px: Float, ink: Float, border: Float, time: Float) -> Rig {
        var rig = Rig(pose: pose, yaw: yaw, coat: coat, pixels: V2(px, px), unitsPerPixel: span / px, ink: ink, border: border, time: time)
        rig.uniforms[1].z = center.x; rig.uniforms[1].w = center.y
        return rig
    }

    /// 只有頭。uniform 的位置對應 Rig.swift：6–8 脊椎、9 頭、14–25 腿、26–33 尾巴。
    /// 頭或耳朵變大到放不下時才拉遠。
    static func face(_ r: Renderer, _ coat: Coat, px: Int, yaw: Float = -.pi / 2 + 0.10, tilt: Float = 0.06,
                     ink: Float = 0.013, border: Float = 0.030) -> CGImage? {
        var p = Pose()
        var coat = coat; coat.collar = nil   // 沒有脖子，項圈沒地方戴
        p.head = V3(0, 0, 0.55); p.chest = p.head; p.eyeOpen = 1; p.headPitch = 0.34; p.headRoll = tilt
        func head(_ center: V2, _ span: Float, _ px: Int) -> CGImage? {
            var g = rig(coat, p, yaw: yaw, center: center, span: span, px: Float(px), ink: ink, border: border, time: 0)
            // 身體、腳、尾巴縮成一小點藏進頭裡（點之間要有距離，shader 才算得出方向）
            let h = V3(g.uniforms[9].x, g.uniforms[9].y, g.uniforms[9].z)
            for i in Array(6...8) + Array(14..<34) { g.uniforms[i] = V4(h + V3(-0.05, 0, Float(i % 3) * 0.01), 0.03) }
            for i in 55..<59 { g.uniforms[i] = V4(h, 10) }   // 腿外接球跟著藏起來的腿走，不然會誤跳過
            noShadow(&g)
            return r.image(g, coat: coat, size: px)
        }
        // 先用小圖量大小
        let probe: Float = 1.6, n = 128, at = V2(0, 0.60)
        var center = V2(0, 0.575), span: Float = 0.68
        if let im = head(at, probe, n), let b = bounds(im, margin: 0) {
            let u = probe / Float(n)
            center = at + V2(Float(b.midX) - Float(n) / 2, Float(n) / 2 - Float(b.midY)) * u
            span = max(span, Float(max(b.width, b.height)) * u * 1.05)
        }
        return head(center, span, px)
    }
    /// 貼紙不要地面影子
    private static func noShadow(_ g: inout Rig) { g.uniforms[4].w = 0 }
    /// 目前存了幾張（測試用）
    var cached: Int { faces.count + (stickers.values.map(\.items.count) + presets.values.map(\.items.count)).reduce(0, +) }
    /// 刪掉的貓不用再留
    func keep(_ ids: Set<String>) {
        faces = faces.filter { ids.contains($0.key) }; stickers = stickers.filter { ids.contains($0.key) }; presets = presets.filter { ids.contains($0.key) }
    }
    /// fresh 為 false 時（拖滑桿中）長相不同也先用舊的。current 是正在當指標的貓，牠的貼圖本來就在。
    func face(_ coat: Coat, fresh: Bool = true, current: Bool = true) -> CGImage? {
        let style = coat.style
        if let f = faces[coat.id], !fresh || f.style == style { return f.image }
        guard let im = PanelArt.face(renderer, current ? coat : coat.borrowed(), px: 192) else { return nil }
        faces[coat.id] = (style, im); return im
    }
    /// 選毛色頁的一種毛色。draw 為 false 時只找現成的。
    func template(_ t: Coat, size: CGSize, draw: Bool = true) -> Sticker? {
        if let s = templates[t.id] { return s }
        guard draw, let s = render(t.borrowed(), PanelMotion.idle, unit: 78, fit: size) else { return nil }
        templates[t.id] = s; return s
    }

    /// 動作貼紙：畫大張再依內容裁切，姿勢改了也會自動置中。unit 是 1 單位幾 pt。
    func sticker(_ coat: Coat, _ a: PanelAction, unit: CGFloat, fit: CGSize) -> Sticker? {
        let style = coat.style, key = "\(a.mode.rawValue)/\(unit)"
        if stickers[coat.id]?.style != style { stickers[coat.id] = Shelf(style: style) }
        if let s = stickers[coat.id]?.items[key] { return s }
        let s = render(coat, a, unit: unit, fit: fit); stickers[coat.id]?.items[key] = s; return s
    }
    /// 一鍵體型的貼紙，coat 已經套好那個體型
    func preset(_ coat: Coat, _ id: String) -> Sticker? {
        // 四張的體型不同，分組時只看毛色
        var style = coat.style; style.shape = Physique()
        if presets[coat.id]?.style != style { presets[coat.id] = Shelf(style: style) }
        if let s = presets[coat.id]?.items[id] { return s }
        let s = render(coat, PanelMotion.idle, unit: 56, fit: CGSize(width: 92, height: 86)); presets[coat.id]?.items[id] = s; return s
    }
    private func render(_ coat: Coat, _ a: PanelAction, unit: CGFloat, fit: CGSize) -> Sticker? {
        // 平常的畫布就夠，體型大到超出才加大
        let r = PanelStage.reach(coat, a), roomy = r.top < 1.68 && r.low < 0.68 && r.side < 1.18
        let span: Float = roomy ? 2.4 : 2 * max(r.side, (r.top + r.low) / 2) + 0.06, center = V2(0, roomy ? 0.5 : (r.top - r.low) / 2)
        let px = Int(CGFloat(span) * unit * 2)
        let pose = PanelMotion.pose(a.mode, t: a.still, time: a.still, leg: coat.homePhysique.leg)
        var g = PanelArt.rig(coat, pose, yaw: a.yaw, center: center, span: span, px: Float(px), ink: 0.015, border: 0.036, time: a.still)
        PanelArt.noShadow(&g)
        guard var full = renderer.image(g, coat: coat, size: px) else { return nil }
        if a.mode == .drag { full = PanelArt.withBall(full, coat, at: (PanelStage.ballSpot(yaw: a.yaw) - center) / span + V2(0.5, 0.5), radius: PanelStage.ballRadius / span, front: PanelStage.ballInFront(yaw: a.yaw)) ?? full }
        guard let box = PanelArt.bounds(full), let cut = full.cropping(to: box) else { return nil }
        let w = box.width / 2, h = box.height / 2, k = min(1, fit.width / w, fit.height / h)
        return Sticker(image: cut, size: CGSize(width: w * k, height: h * k))
    }
    /// 加一顆毛線球；at、radius 是畫面比例
    static func withBall(_ cat: CGImage, _ coat: Coat, at: V2, radius: Float, front: Bool) -> CGImage? {
        let n = cat.width, s = CGFloat(n), c = Preview.context(n, n, .clear), r = CGFloat(radius) * s
        let cats = { c.draw(cat, in: CGRect(x: 0, y: 0, width: n, height: n)) }
        if front { cats() }
        PanelYarn.ball(c, center: CGPoint(x: CGFloat(at.x) * s, y: CGFloat(at.y) * s), radius: r, angle: 0.5, theme: PanelTheme(coat, dark: false))
        if !front { cats() }
        return c.makeImage()
    }
    /// 不透明部分的範圍
    static func bounds(_ im: CGImage, margin: CGFloat = 3) -> CGRect? {
        guard let data = im.dataProvider?.data, let p = CFDataGetBytePtr(data) else { return nil }
        var x0 = im.width, x1 = -1, y0 = im.height, y1 = -1
        for y in 0..<im.height {
            for x in 0..<im.width where p[y * im.bytesPerRow + x * 4 + 3] > 80 {
                x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y)
            }
        }
        guard x1 >= x0 else { return nil }
        return CGRect(x: x0, y: y0, width: x1 - x0 + 1, height: y1 - y0 + 1).insetBy(dx: -margin, dy: -margin)
            .intersection(CGRect(x: 0, y: 0, width: im.width, height: im.height))
    }
}

// MARK: - 預覽裡的貓

/// 大貓的取景。座標是預覽區裡的 pt，y 往下。
struct Framing: Equatable {
    /// 1 單位幾 pt、腳底在多高
    var unit: Float, foot: Float
    static let side: Float = 392, home = Framing(unit: 392 / 1.90, foot: 299)
    /// 上到狀態文字、下到角度按鈕，中間才是貓的地方（配合 PanelView 的版面）
    static let top: Float = 34, bottom: Float = 362
    var span: Float { Framing.side / unit }
    var center: V2 { V2(4, foot - Framing.side / 2) / unit }

    static func fit(_ r: PanelStage.Reach) -> Framing { home.holding(r) }
    /// 需要時才縮小、移動，讓這個範圍放得下
    func holding(_ r: PanelStage.Reach) -> Framing {
        let u = min(unit, (Framing.bottom - Framing.top) / (r.top + r.low), (Framing.side / 2 - 6) / r.side)
        return Framing(unit: u, foot: max(Framing.top + r.top * u, min(foot, Framing.bottom - r.low * u)))
    }
}

/// 四個固定角度。左右是貓自己的左右。
enum PanelFacing: String, CaseIterable, Identifiable {
    case front, left, back, right
    var id: String { rawValue }
    var title: String { tr("facing.\(rawValue)") }
    var yaw: Float {
        switch self { case .front: return -.pi / 2; case .left: return .pi; case .back: return .pi / 2; case .right: return 0 }
    }
    static func nearest(_ yaw: Float) -> PanelFacing? {
        allCases.first { abs(PanelStage.wrap(yaw - $0.yaw)) < 0.12 }
    }
}

final class PanelStage: ObservableObject {
    /// 正在試播的動作；nil 表示閒著
    @Published private(set) var playing: Mode?
    @Published private(set) var facing: PanelFacing?
    /// 要畫的貓（已套上體型）。換貓直接換，只改體型時會慢慢變過去。
    var coat: Coat { didSet { wet = []; if coat.id != oldValue.id { settle() } } }
    private(set) var shape = Physique()
    /// 取景：放不下時才拉遠、抬高
    private(set) var frame = Framing.home
    var span: Float { frame.span / lens.scale }
    var center: V2 { lens.scale > 1 ? seen : frame.center }

    // MARK: 畫花紋

    /// 現在拿的筆；nil 是沒有在畫
    @Published var brush: PaintBrush? {
        didSet {
            if (brush == nil) != (oldValue == nil) { blend(); playing = nil; clock = 0; wet = []; past = []; if brush == nil { see(.whole) } } else if brush?.size != oldValue?.size { sample = 1.2 }
        }
    }
    /// 正在畫、還沒放開的這一筆
    var wet: [Coat.Shape] = []
    /// 每畫一筆之前的樣子，復原用
    @Published var past: [[Coat.Shape]] = []
    /// 畫完一筆、畫滿了
    var finish: ((CoatPaint.Stroke) -> Void)?, full: (() -> Void)?
    /// 還要在畫布中間示範粗細幾秒
    private(set) var sample: Float = 0
    weak var canvas: PaintCanvas?

    // MARK: 放大看

    /// 現在看的是哪裡；nil 是自己放大或移動過
    @Published private(set) var look: PanelLook? = .whole
    /// 比整隻大，要加框線。縮回整隻的路上也算，不然貓會超出框線
    @Published private(set) var framed = false
    /// 已經放到最大
    @Published private(set) var closest = false
    private var lens = PanelLens(), seen = V2()
    private var bones: Rig { Rig(pose: pose, yaw: yaw, coat: shown, pixels: V2(1, 1), unitsPerPixel: 1, ink: 0, border: 0, time: 0) }

    /// 放大或縮小，畫布上的 s 那一點不動（離中心多遠，1 是畫布的寬）。gently 是慢慢變過去
    func zoom(by k: Float, at s: V2 = PanelLens.middle, gently: Bool = true) {
        lens.aim(center + s * span, at: s, bones, yaw: yaw); lens.slip = V2()
        lens.goal = min(PanelLens.most, max(1, lens.goal * k)); if !gently { lens.scale = lens.goal }
        track(nil)
    }
    /// 放大之後移動，d 的單位跟骨架一樣
    func pan(_ d: V2) {
        guard lens.goal > 1 else { return }
        lens.aim(center + d, at: V2(), bones, yaw: yaw); lens.slip = V2(); track(nil)
    }
    func see(_ l: PanelLook) {
        let was = center, h = max(1, shape.head)
        switch l {
        case .whole: lens.goal = 1; return track(l)
        case .head: lens.aim(bone: 9, up: 0.06 * h); lens.goal = frame.span / (0.86 * h)
        case .body: lens.aim(bone: 7, up: -0.07); lens.goal = frame.span / (1.02 * max(1, shape.girth, shape.length))
        }
        lens.goal = min(PanelLens.most, max(1, lens.goal))
        lens.slip = was - lens.center(bones, yaw: yaw, span: span); track(l)
    }
    /// 手指放開時幾乎是整隻，就回到整隻
    func letGo() { if lens.goal < 1.06 { see(.whole) } }
    /// 自己放大或移動過，轉動時以畫面中間為準，不是上次放大的那一點。看頭、看身體本來就對準了；鏡頭還在路上時重新對準，會停在半路
    private func recenter() { if look == nil { lens.aim(center, at: V2(), bones, yaw: yaw); lens.slip = V2() } }
    private func track(_ l: PanelLook?) {
        let now = lens.goal == 1 ? .whole : l, top = lens.goal == PanelLens.most
        if look != now { look = now }
        if closest != top { closest = top }
        gaze()
    }
    /// 算出畫布中心。不能移到貓的外面去，縮到最小時剛好是整隻的位置
    private func gaze() {
        let on = lens.scale > 1 || lens.goal > 1; if framed != on { framed = on }
        guard lens.scale > 1 else { return }
        let c = lens.center(bones, yaw: yaw, span: span) + lens.slip, base = frame.center, room = (frame.span - span) / 2, edge = span / Framing.side * min(1, lens.scale - 1)
        seen = V2(min(base.x + room, max(base.x - room, c.x)), min(base.y + room + PanelLens.lid * edge, max(base.y - room - PanelLens.trim * edge, c.y)))
    }
    /// 暫停時預覽裡的貓在睡覺
    var asleep = false { didSet { if asleep != oldValue { blend(); clock = 0 } } }
    static let restYaw: Float = -1.05
    private(set) var yaw = PanelStage.restYaw
    private(set) var pose = Pose()
    private(set) var effect: Effect?
    private(set) var time: Float = 0
    private var clock: Float = 0, since: Float = 9, from = Pose(), spin: Float = 0, aim: Float?, held = false
    private var blinkAt: Float = 2

    init(coat: Coat) { self.coat = coat; pose = PanelMotion.pose(.move, t: 0, time: 0); settle() }

    /// 這一幀實際要畫的貓
    var shown: Coat { var c = coat; c.physique = shape; c.shapes += wet; return c }
    /// 體型直接到位
    func settle() { shape = coat.homePhysique; frame = goal; framing = false }
    private var mode: Mode { brush != nil ? .move : playing ?? (asleep ? .sleep : .move) }
    private var goal: Framing { Framing.fit(PanelStage.reach(shown, mode == .move ? PanelMotion.idle : PanelMotion.action(mode) ?? PanelMotion.idle)) }
    private var framing = false
    private var morphing: Bool { shape != coat.homePhysique || framing }
    private func morph(_ dt: Float) {
        let goal = coat.homePhysique, k = 1 - exp(-dt * 20)
        var far = false
        for f in Physique.fields {
            let d = goal[keyPath: f.path] - shape[keyPath: f.path]
            if abs(d) > 0.001 { far = true; shape[keyPath: f.path] += d * k }
        }
        if !far { shape = goal }
    }
    /// 慢慢移到這個動作的取景；姿勢或體型變得比鏡頭快時，用當下的姿勢擋住，不讓貓超出去
    private func reframe(_ dt: Float) {
        let to = goal, k = 1 - exp(-dt * (to.unit < frame.unit ? 18 : 7))
        framing = abs(to.unit - frame.unit) + abs(to.foot - frame.foot) > 0.05
        if framing { frame = Framing(unit: lerp(frame.unit, to.unit, k), foot: lerp(frame.foot, to.foot, k)) } else { frame = to }
        var r = PanelStage.Reach(); r.add(shown, pose, time)
        if playing == .drag { r.addBall() }
        frame = frame.holding(r)
    }

    /// 轉到任何方向時，離腳底最高、最旁邊、最低會到哪（單位）。只用骨架點算，不用畫。
    struct Reach {
        var top: Float = 0, side: Float = 0, low: Float = 0
        mutating func add(_ w: V3, _ r: Float) {
            let out = hypot(w.x, w.y)
            side = max(side, out + r); top = max(top, out * Rig.sinB + w.z * Rig.cosB + r); low = max(low, out * Rig.sinB - w.z * Rig.cosB + r)
        }
        mutating func addBall() { add(V3(PanelMotion.ballAt.x, PanelMotion.ballAt.y, ballRadius), ballRadius) }
        mutating func add(_ coat: Coat, _ pose: Pose, _ time: Float) {
            let u = Rig(pose: pose, yaw: 0, coat: coat, pixels: V2(1, 1), unitsPerPixel: 1, ink: 0, border: 0, time: time).uniforms
            // uniform 2–5 是「世界 → 貓」，反過來就是世界座標
            let inv = simd_float3x3(V3(u[2].x, u[2].y, u[2].z), V3(u[3].x, u[3].y, u[3].z), V3(u[4].x, u[4].y, u[4].z)), t0 = V3(u[5].x, u[5].y, u[5].z)
            func at(_ i: Int) -> V3 { inv.transpose * (V3(u[i].x, u[i].y, u[i].z) - t0) }
            // 最後加上描邊；腳掌算到腳趾，耳朵只有點
            for i in 6...9 { add(at(i), u[i].w + 0.037) }
            for i in 14..<34 { add(at(i), (i < 26 && i % 3 == 1 ? u[i].w * 1.2 + 0.024 : u[i].w) + 0.037) }
            for i in 46..<52 { add(at(i), 0.057) }
        }
    }
    /// 整段動作會用到的範圍
    static func reach(_ coat: Coat, _ a: PanelAction) -> Reach {
        var r = Reach(); let n = 16, long = a.length > 0 ? a.length : 6
        if a.mode == .drag { r.addBall() }
        for j in 0...n { let t = long * Float(j) / Float(n); r.add(coat, PanelMotion.pose(a.mode, t: t, time: t, leg: coat.homePhysique.leg), t) }
        r.top += 0.02; return r
    }

    static func wrap(_ a: Float) -> Float { a - tau * floor((a + .pi) / tau) }

    private func blend() {
        from = pose; since = 0
        // 轉過整圈的角度要收回來，過場才不會倒轉
        from.yaw = PanelStage.wrap(from.yaw); from.pitch = PanelStage.wrap(from.pitch); from.roll = PanelStage.wrap(from.roll)
    }
    func play(_ m: Mode) { blend(); clock = 0; playing = m }

    /// 正在轉或正在演，需要高更新率
    var lively: Bool { !wet.isEmpty || lens.moving || playing != nil || morphing || held || aim != nil || abs(spin) > 0.02 || since < 0.24 }

    func turn(to f: PanelFacing) { recenter(); aim = f.yaw; spin = 0 }
    func grab() { recenter(); held = true; spin = 0; aim = nil }
    func drag(_ dx: Float, dt: Float) {
        yaw = PanelStage.wrap(yaw + dx); spin = dt > 0 ? min(12, max(-12, dx / dt)) : 0; note()
    }
    func release() { held = false }
    /// 停住，開始畫
    func hold() { spin = 0; aim = nil }
    private func note() { let f = PanelFacing.nearest(yaw); if f != facing { facing = f } }

    func step(_ dt: Float) {
        time += dt; clock += dt; since += dt
        if shape != coat.homePhysique { morph(dt) }
        if let m = playing, clock >= (PanelMotion.action(m)?.length ?? 1) { blend(); playing = nil; clock = 0 }
        let mode = mode
        if time > blinkAt + 0.16 { blinkAt = time + 1.8 + 2.6 * abs(sin(time * 12.9)) }
        let blink = bump((time - blinkAt) / 0.16)
        let target = brush != nil ? PanelMotion.posing(yaw: yaw) : PanelMotion.pose(mode, t: clock, time: time, blink: blink, leg: shape.leg)
        pose = since < 0.24 ? Pose.mix(from, target, smooth(0, 0.24, since)) : target
        reframe(dt)
        effect = PanelMotion.effect(mode).map { Effect(kind: $0, t: clock) }
        if let a = aim {
            let d = PanelStage.wrap(a - yaw)
            yaw = PanelStage.wrap(yaw + d * (1 - exp(-dt * 9)))
            if abs(d) < 0.004 { yaw = a; aim = nil }
            note()
        } else if !held, abs(spin) > 0.02 {
            yaw = PanelStage.wrap(yaw + spin * dt); spin *= exp(-dt * 5); note()
        }
        sample = max(0, sample - dt)
        lens.step(dt); gaze()
    }
    /// 毛線球在螢幕上的位置（相對腳底，單位）與滾動角
    var ball: (at: V2, angle: Float)? {
        guard playing == .drag else { return nil }
        return (PanelStage.ballSpot(yaw: yaw), clock * 5)
    }
    static func ballSpot(yaw a: Float) -> V2 {
        let b = PanelMotion.ballAt
        return Rig.project(V3(b.x * cos(a) - b.y * sin(a), b.x * sin(a) + b.y * cos(a), ballRadius))
    }
    static let ballRadius: Float = 0.15
    /// 球在貓的前面還是後面（看貓朝哪邊）
    static func ballInFront(yaw: Float) -> Bool { sin(yaw) < 0.1 }
}

/// 即時預覽：球在後、貓在中間、特效在前。看不到時完全停下來。
final class CatStageView: NSView {
    private let renderer: Renderer
    let stage: PanelStage
    private let ballLayer = CALayer(), catLayer = CAMetalLayer(), fxLayer = PanelFXLayer()
    private var link: CADisplayLink?, last: CFTimeInterval = 0, watching: [NSObjectProtocol] = [], lastDrag: TimeInterval = 0
    var effectsOn = true
    var theme: PanelTheme? { didSet { if theme != oldValue, let t = theme { ballLayer.contents = PanelYarn.ballImage(CGFloat(PanelStage.ballRadius) * 2 * 200, theme: t) } } }
    private var unit: CGFloat { max(1, bounds.width) / CGFloat(stage.span) }
    /// 有沒有在畫（測試用）
    var isRunning: Bool { link.map { !$0.isPaused } ?? false }
    private(set) var frames = 0
    private(set) var canvas: PaintCanvas!

    init(renderer: Renderer, stage: PanelStage) {
        self.renderer = renderer; self.stage = stage
        super.init(frame: .zero)
        wantsLayer = true; layer = CALayer()
        catLayer.device = renderer.device; catLayer.pixelFormat = .bgra8Unorm; catLayer.isOpaque = false
        catLayer.colorspace = CGColorSpace(name: CGColorSpace.sRGB); catLayer.maximumDrawableCount = 3
        ballLayer.isHidden = true; fxLayer.zPosition = 2
        [ballLayer, catLayer, fxLayer].forEach { layer?.addSublayer($0) }
        setAccessibilityElement(false)
        canvas = PaintCanvas(self, stage); stage.canvas = canvas
    }
    required init?(coder: NSCoder) { fatalError() }
    deinit { link?.invalidate(); watching.forEach(NotificationCenter.default.removeObserver) }

    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func updateTrackingAreas() {
        super.updateTrackingAreas(); trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.activeAlways, .inVisibleRect, .mouseEnteredAndExited, .mouseMoved], owner: self))
    }
    override func mouseEntered(with e: NSEvent) { canvas.enter(true); canvas.follow(e) }
    override func mouseMoved(with e: NSEvent) { canvas.enter(true); canvas.follow(e) }
    override func mouseExited(with e: NSEvent) { canvas.enter(false) }
    /// 滑鼠在畫布的哪裡：離中心多遠，1 是畫布的寬
    private func spot(_ e: NSEvent) -> V2 { let p = convert(e.locationInWindow, from: nil), w = max(1, bounds.width); return V2(Float((p.x - bounds.midX) / w), Float((p.y - bounds.midY) / w)) }
    /// 滾輪、⌘ 加兩指滑是放大；兩指滑在放大時是移動，畫花紋又沒放大時是轉動
    override func scrollWheel(with e: NSEvent) {
        guard !canvas.busy else { return }
        let x = Float(e.scrollingDeltaX), y = Float(e.scrollingDeltaY), fine = e.hasPreciseScrollingDeltas
        if !fine || e.modifierFlags.contains(.command) {
            guard y != 0 else { return }
            // 不管系統的捲動方向設成哪一種，滾輪往前都是放大
            let k = min(4, max(-4, fine ? y / 24 : y)) * (e.isDirectionInvertedFromDevice ? -1 : 1); stage.zoom(by: pow(1.18, k), at: spot(e), gently: !fine)
        } else if stage.look != .whole { pan(x, y) } else if stage.brush != nil { stage.hold(); stage.drag(x * 0.012, dt: 0) } else { return super.scrollWheel(with: e) }
        canvas.follow(e)
    }
    private func pan(_ x: Float, _ y: Float) { stage.pan(V2(-x, y) / Float(unit)) }
    /// 兩指張開、捏合
    override func magnify(with e: NSEvent) {
        guard !canvas.busy else { return }
        stage.zoom(by: max(0.5, 1 + Float(e.magnification)), at: spot(e), gently: false); canvas.follow(e)
        if e.phase == .ended || e.phase == .cancelled { stage.letGo() }
    }
    /// 兩指點兩下：放大那裡，再一次回到整隻
    override func smartMagnify(with e: NSEvent) {
        guard !canvas.busy else { return }
        if stage.look == .whole { stage.zoom(by: 3, at: spot(e)) } else { stage.see(.whole) }
    }
    /// 沒有觸控板時，按住右鍵拖就是移動
    override func rightMouseDown(with e: NSEvent) {}
    override func rightMouseDragged(with e: NSEvent) { if !canvas.busy { pan(Float(e.deltaX), Float(e.deltaY)); canvas.follow(e) } }
    /// 放大時，左右拖是轉動、上下拖是移動。看一開始往哪邊拖，決定了就到放開為止，不然上下拖時貓會跟著歪來歪去。nil 是還沒決定
    private var climbing: Bool? = false, slid = V2()
    override func mouseDown(with e: NSEvent) { if !canvas.down(e) { stage.grab(); lastDrag = e.timestamp; slid = V2(); climbing = stage.look == .whole ? false : nil } }
    override func mouseDragged(with e: NSEvent) {
        if canvas.busy { return canvas.drag(e) }
        var d = V2(Float(e.deltaX), Float(e.deltaY))
        if climbing == nil { slid += d; guard simd_length(slid) >= 4 else { return }; climbing = abs(slid.y) > abs(slid.x); d = slid }
        if climbing == true { pan(0, d.y) } else { stage.drag(d.x * 0.012, dt: Float(e.timestamp - lastDrag)) }
        lastDrag = e.timestamp
    }
    override func mouseUp(with e: NSEvent) {
        if canvas.busy { return canvas.up() }
        // 停住才放手就不要再滑出去
        if e.timestamp - lastDrag > 0.08 { stage.drag(0, dt: 1) }
        stage.release()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        watching.forEach(NotificationCenter.default.removeObserver); watching = []
        link?.invalidate(); link = nil
        guard let w = window else { return }
        let l = displayLink(target: self, selector: #selector(tick(_:)))
        l.isPaused = true; l.add(to: .main, forMode: .common); link = l
        for n in [NSWindow.didChangeOcclusionStateNotification, NSWindow.didMiniaturizeNotification, NSWindow.didDeminiaturizeNotification,
                  NSWindow.didBecomeKeyNotification] {
            watching.append(NotificationCenter.default.addObserver(forName: n, object: w, queue: .main) { [weak self] _ in self?.refresh() })
        }
        refresh()
    }
    private func refresh() {
        guard let w = window, let l = link else { return }
        l.isPaused = !(w.isVisible && w.occlusionState.contains(.visible) && !w.isMiniaturized)
        last = 0; pace(l)
    }
    /// 只有在轉動或試播時用 60 fps，發呆時減半省電
    private func pace(_ l: CADisplayLink) {
        let hz: Float = stage.lively ? 60 : 30
        if l.preferredFrameRateRange.preferred != hz { l.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: hz, preferred: hz) }
    }

    override func layout() {
        super.layout()
        let s = window?.backingScaleFactor ?? 2
        CATransaction.begin(); CATransaction.setDisableActions(true)
        for l in [catLayer, fxLayer] { l.frame = bounds; l.contentsScale = s }
        // 特效會飄到貓的上方，往上多留一段
        fxLayer.frame.size.height += 96
        catLayer.drawableSize = CGSize(width: bounds.width * s, height: bounds.width * s)
        CATransaction.commit()
    }
    override func viewDidChangeBackingProperties() { super.viewDidChangeBackingProperties(); needsLayout = true }

    /// 腳底中心在畫面上的位置（y 往上）
    private var foot: CGPoint { CGPoint(x: bounds.midX - CGFloat(stage.center.x) * unit, y: bounds.midY - CGFloat(stage.center.y) * unit) }

    @objc private func tick(_ l: CADisplayLink) {
        let now = l.timestamp, dt = last == 0 ? 1 / 60 : min(0.05, now - last)
        last = now; pace(l); frame(Float(dt))
    }
    func frame(_ dt: Float) {
        guard bounds.width > 1 else { return }
        stage.step(dt); frames += 1
        let coat = stage.shown
        let rig = PanelArt.rig(coat, stage.pose, yaw: stage.yaw, center: stage.center, span: stage.span,
                               px: Float(catLayer.drawableSize.width), ink: 0.011, border: 0.026, time: stage.time)
        renderer.draw(rig, coat: coat, layer: catLayer)
        canvas.rig = rig; canvas.tick()
        CATransaction.begin(); CATransaction.setDisableActions(true)
        if let b = stage.ball {
            let d = CGFloat(PanelStage.ballRadius) * 2 * unit
            ballLayer.zPosition = PanelStage.ballInFront(yaw: stage.yaw) ? 1 : -1
            ballLayer.isHidden = false; ballLayer.bounds = CGRect(x: 0, y: 0, width: d, height: d)
            ballLayer.position = CGPoint(x: foot.x + CGFloat(b.at.x) * unit, y: foot.y + CGFloat(b.at.y) * unit)
            ballLayer.setAffineTransform(CGAffineTransform(rotationAngle: CGFloat(b.angle) * (cos(stage.yaw) > 0 ? -1 : 1)))
        } else { ballLayer.isHidden = true }
        CATransaction.commit()
        let fx = effectsOn ? stage.effect.map { [$0] } ?? [] : []
        if !fx.isEmpty || !fxLayer.effects.isEmpty {
            fxLayer.effects = fx; fxLayer.foot = foot; fxLayer.unit = unit
            fxLayer.head = CGPoint(x: CGFloat(rig.headScreen.x) * unit, y: CGFloat(rig.headScreen.y) * unit)
            fxLayer.top = CGFloat(rig.earTop) * unit
            fxLayer.setNeedsDisplay()
        }
    }
}

/// 特效層，跟桌面用同一套畫法
final class PanelFXLayer: CALayer {
    var effects: [Effect] = [], foot = CGPoint.zero, head = CGPoint.zero, unit: CGFloat = 1, top: CGFloat = 0
    override func draw(in ctx: CGContext) {
        guard !effects.isEmpty else { return }
        ctx.translateBy(x: foot.x, y: foot.y)
        Effects.draw(effects, in: ctx, head: head, scale: unit * 0.88, top: top)
    }
}

struct CatStage: NSViewRepresentable {
    let renderer: Renderer, stage: PanelStage, theme: PanelTheme, effects: Bool
    func makeNSView(context: Context) -> CatStageView { CatStageView(renderer: renderer, stage: stage) }
    func updateNSView(_ v: CatStageView, context: Context) { v.theme = theme; v.effectsOn = effects }
}
