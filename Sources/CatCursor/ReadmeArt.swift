import AppKit
import SwiftUI

/// README 的圖，由 scripts/readme.sh 執行。用基本毛色的貓，不用任何人自己的貓。
/// 輸出：coats/<毛色>.png、panel/<語言>-<頁>.png、frames/<動作>/*.png 與 frames/hero/*.png（再由 readme.sh 做成 GIF）。畫花紋的動畫在 ReadmePaint.swift。
enum ReadmeArt {
    static let fps = 16.0
    private static let paper = CGColor(srgbRed: 0.957, green: 0.925, blue: 0.878, alpha: 1)
    private static func template(_ id: String) -> Coat { CoatTemplates.all.first { $0.id == id }! }
    static let names: [Language: [String]] = [.zh: ["麻糬", "橘子", "墨墨"], .hans: ["麻薯", "橘子", "墨墨"], .en: ["Mochi", "Ginger", "Domino"], .ja: ["もち", "みかん", "すみ"],
                                                      .th: ["โมจิ", "ส้มจี๊ด", "ถ่าน"], .ko: ["모찌", "귤이", "까미"], .es: ["Mochi", "Canela", "Dominó"]]

    @MainActor static func write(_ r: Renderer, to dir: String) {
        _ = NSApplication.shared
        func folder(_ s: String) -> String { let d = "\(dir)/\(s)"; try! FileManager.default.createDirectory(atPath: d, withIntermediateDirectories: true); return d }
        let art = PanelArt(renderer: r), coats = folder("coats"), panel = folder("panel")
        for t in CoatTemplates.all { if let s = art.template(t, size: CGSize(width: 400, height: 400)) { Preview.write(s.image, "\(coats)/\(t.id).png") } }
        for (l, n) in names { L10n.choice = l; pages(art, l, n, panel) }
        L10n.choice = .en
        for a in PanelMotion.rows.flatMap(\.actions) { action(r, a, folder("frames/\(a.mode.rawValue)")) }
        hero(r, folder("frames/hero"))
    }

    @MainActor private static func pages(_ art: PanelArt, _ l: Language, _ n: [String], _ dir: String) {
        let lib = CatLibrary(builtIn: [], folder: nil), s = Settings(store: nil)
        let c = try! lib.adopt(template("calico"), name: n[0]); _ = try! lib.add(template("orange"), name: n[1]); let tux = try! lib.add(template("tuxedo"), name: n[2])
        func save(_ page: PanelPage, _ cat: Coat, _ name: String, draft: CatDraft? = nil) {
            s.catID = cat.id
            let stage = PanelStage(coat: draft?.coat.borrowed("panel-draft") ?? s.dressed(cat))
            if let im = ControlPanel.image(library: lib, art: art, settings: s, stage: stage, dark: false, page: page, draft: draft) { Preview.write(im, "\(dir)/\(l.rawValue)-\(name).png") }
        }
        save(.actions, c, "actions"); save(.coat, c, "coat"); save(.actions, c, "new", draft: CatDraft(template: "siamese"))
        s.reshape(tux, PanelPreset.all[0].physique(on: tux.homePhysique)); save(.shape, tux, "shape")
    }

    /// 一個動作：站著 → 演完 → 站著，頭尾接得起來
    private static func action(_ r: Renderer, _ a: PanelAction, _ dir: String) {
        let stage = PanelStage(coat: template("calico")), n = 300, s = CGFloat(n)
        stage.drag(a.yaw - stage.yaw, dt: 0); stage.play(a.mode)
        let unit = s / 1.86, center = V2(a.mode == .meow ? 0.2 : 0, 0.58)   // 喵的對話框在右邊，要留位置
        for i in 0..<Int((Double(a.length) + 0.3) * fps) {
            stage.step(Float(1 / fps))
            let c = Preview.context(n, n, paper), foot = CGPoint(x: s / 2 - CGFloat(center.x) * unit, y: s / 2 - CGFloat(center.y) * unit)
            let rig = PanelArt.rig(stage.shown, stage.pose, yaw: stage.yaw, center: center, span: 1.86, px: Float(n), ink: 0.015, border: 0.034, time: stage.time)
            guard let cat = r.image(rig, coat: stage.shown, size: n) else { continue }
            let body = { c.draw(cat, in: CGRect(x: 0, y: 0, width: n, height: n)) }, front = PanelStage.ballInFront(yaw: stage.yaw)
            if front { body() }
            if let b = stage.ball { PanelYarn.ball(c, center: CGPoint(x: foot.x + CGFloat(b.at.x) * unit, y: foot.y + CGFloat(b.at.y) * unit), radius: CGFloat(PanelStage.ballRadius) * unit, angle: CGFloat(b.angle), theme: PanelTheme(stage.coat, dark: false)) }
            if !front { body() }
            if let e = stage.effect {
                c.saveGState(); c.translateBy(x: foot.x, y: foot.y)
                Effects.draw([e], in: c, head: CGPoint(x: CGFloat(rig.headScreen.x) * unit, y: CGFloat(rig.headScreen.y) * unit), scale: unit, top: CGFloat(rig.earTop) * unit); c.restoreGState()
            }
            Preview.write(c.makeImage()!, String(format: "%@/%03d.png", dir, i))
        }
    }

    // MARK: 開頭的動畫：在一個假桌面上站著、伸懶腰、走過去點按鈕、把前面的視窗拖開、輕輕晃出愛心、坐下舔手。兩個視窗畫得一樣又疊在一起，才看得出拖的是視窗；拖檔案時沒有毛線球

    private static let size = CGSize(width: 760, height: 380), button = CGRect(x: 84, y: 138, width: 132, height: 44), card = CGSize(width: 244, height: 166)
    private static func hero(_ r: Renderer, _ dir: String) {
        let brain = Brain(), coat = template("calico"), hz = 60.0, every = Int(hz / 15)
        brain.scale = 104
        var f = InputFrame(), tick = 0, shot = 0, pressed = 0, cardAt = CGPoint(x: 280, y: 30)
        f.dt = Float(1 / hz); f.pointer = CGPoint(x: 628, y: 204)
        let total = 16.45 // 秒，下面幾段加起來。頭尾讓貓和前面的視窗淡入淡出，重播時才不會突然跳位置
        func play(_ seconds: Double, _ act: (Double) -> Void) {
            for i in 0..<Int(seconds * hz) {
                f.time = Double(tick) / hz; f.left = false; f.right = false; f.middle = false
                act(Double(i) / hz); let o = brain.update(f); tick += 1
                guard i % every == 0, let im = scene(r, coat, brain, f, o, pressed, cardAt, CGFloat(min(1, (f.time + 0.08) / 0.4, (total - f.time) / 0.4))) else { continue }
                Preview.write(im, String(format: "%@/%03d.png", dir, shot)); shot += 1
            }
        }
        func go(to: CGPoint, _ seconds: Double, hold: Bool = false) {
            let from = f.pointer, grab = CGPoint(x: cardAt.x - from.x, y: cardAt.y - from.y)
            play(seconds) { t in
                let k = min(1, t / (seconds * 0.92)), e = k * k * (3 - 2 * k)
                f.pointer = CGPoint(x: from.x + (to.x - from.x) * e, y: from.y + (to.y - from.y) * e); f.left = hold
                if hold { cardAt = CGPoint(x: f.pointer.x + grab.x, y: f.pointer.y + grab.y) }
            }
        }
        play(0.9) { _ in }; brain.play(.stretch); play(1.6) { _ in }
        go(to: CGPoint(x: button.midX + 22, y: button.midY), 2.2)
        for _ in 0..<2 { play(0.45) { t in f.left = t > 0.1 && t < 0.26; pressed = f.left ? 1 : 0 } }
        go(to: CGPoint(x: 484, y: 182), 1.3); play(0.25) { _ in f.left = true }
        go(to: CGPoint(x: 634, y: 176), 1.7, hold: true); play(0.35) { _ in }
        // 輕輕晃 → 轉圈冒愛心，再坐下舔手
        let p = f.pointer
        play(1.2) { t in f.pointer = CGPoint(x: p.x + sin(t * 2.6 * 2 * .pi) * 23, y: p.y) }
        play(2.3) { _ in }
        brain.play(.sit); play(0.8) { _ in }
        brain.play(.groom); play(2.95) { _ in } // 還在舔就淡出，不等牠站起來
        precondition(abs(Double(tick) / hz - total) < 0.05, "total 要改成 \(Double(tick) / hz)")
    }
    private static func scene(_ r: Renderer, _ coat: Coat, _ brain: Brain, _ f: InputFrame, _ o: CatFrame, _ pressed: Int, _ cardAt: CGPoint, _ show: CGFloat) -> CGImage? {
        let c = Preview.context(Int(size.width), Int(size.height), CGColor(srgbRed: 0.965, green: 0.80, blue: 0.86, alpha: 1))
        func box(_ b: CGRect, _ radius: CGFloat, _ g: CGColor) { c.addPath(CGPath(roundedRect: b, cornerWidth: radius, cornerHeight: radius, transform: nil)); c.setFillColor(g); c.fillPath() }
        func hex(_ h: String) -> CGColor { let v = Coat.rgb(h); return CGColor(srgbRed: CGFloat(v.x), green: CGFloat(v.y), blue: CGFloat(v.z), alpha: 1) }
        /// 一個視窗：外框、標題列、三顆圓鈕
        func window(_ w: CGRect) {
            c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: -5), blur: 16, color: CGColor(gray: 0, alpha: 0.28)); box(w, 12, hex("#FFFDFA")); c.restoreGState()
            c.saveGState(); c.addPath(CGPath(roundedRect: w, cornerWidth: 12, cornerHeight: 12, transform: nil)); c.clip()
            c.setFillColor(hex("#E9DFD3")); c.fill(CGRect(x: w.minX, y: w.maxY - 28, width: w.width, height: 28)); c.restoreGState()
            for (i, h) in ["#F2766B", "#F3BE4F", "#62C454"].enumerated() { c.setFillColor(hex(h)); c.fillEllipse(in: CGRect(x: w.minX + 14 + CGFloat(i) * 18, y: w.maxY - 19.5, width: 11, height: 11)) }
        }
        // 後面的視窗：幾行字、一顆按鈕
        window(CGRect(x: 40, y: 64, width: 400, height: 276))
        for (i, w) in [250.0, 320, 210].enumerated() { box(CGRect(x: 72, y: 276 - CGFloat(i) * 24, width: w, height: 10), 5, hex("#E7DED3")) }
        for (i, w) in [170.0, 130].enumerated() { box(CGRect(x: 72, y: 106 - CGFloat(i) * 20, width: w, height: 8), 4, hex("#E7DED3")) }
        box(button.offsetBy(dx: 0, dy: pressed > 0 ? -2 : 0), 22, hex(pressed > 0 ? "#C95B8A" : "#E57FAA"))
        box(CGRect(x: button.midX - 30, y: button.midY - 4 - (pressed > 0 ? 2 : 0), width: 60, height: 8), 4, hex("#FFFFFF"))
        // 前面的視窗：一張風景照，抓著標題列移動
        c.setAlpha(show); c.beginTransparencyLayer(auxiliaryInfo: nil)
        let k = CGRect(origin: cardAt, size: card), photo = CGRect(x: k.minX + 12, y: k.minY + 12, width: k.width - 24, height: k.height - 52)
        window(k)
        c.saveGState(); c.addPath(CGPath(roundedRect: photo, cornerWidth: 6, cornerHeight: 6, transform: nil)); c.clip()
        c.setFillColor(hex("#BFD9E8")); c.fill(photo)
        c.setFillColor(hex("#F7D774")); c.fillEllipse(in: CGRect(x: photo.minX + 26, y: photo.maxY - 50, width: 30, height: 30))
        for (x, w, h, g) in [(60.0, 190.0, 78.0, "#8FBF8A"), (-30, 170, 56, "#6FA873")] {
            c.setFillColor(hex(g)); c.move(to: CGPoint(x: photo.minX + x, y: photo.minY)); c.addLine(to: CGPoint(x: photo.minX + x + w / 2, y: photo.minY + h)); c.addLine(to: CGPoint(x: photo.minX + x + w, y: photo.minY)); c.fillPath() }
        c.restoreGState()

        let s = brain.scale, side = CGFloat(Rig.canvasSpan * s), n = Int(side * 2)
        let rig = Rig(pose: o.pose, yaw: o.yaw, coat: coat, pixels: V2(Float(n), Float(n)), unitsPerPixel: Rig.canvasSpan / Float(n), ink: 1.1 / s, border: 2.4 / s, time: Float(f.time))
        guard let cat = r.image(rig, coat: coat, size: n) else { return nil }
        c.interpolationQuality = .high
        c.draw(cat, in: CGRect(x: o.root.x - side / 2, y: o.root.y + CGFloat(Rig.canvasCenter.y * s) - side / 2, width: side, height: side))
        c.saveGState(); c.translateBy(x: f.pointer.x, y: f.pointer.y); Marker.draw(in: c, frame: o, style: .laser, yarn: hex(coat.yarn), scale: CGFloat(s)); c.restoreGState()
        c.saveGState(); c.translateBy(x: o.root.x, y: o.root.y)
        Effects.draw(o.effects, in: c, head: CGPoint(x: CGFloat(rig.headScreen.x * s), y: CGFloat(rig.headScreen.y * s)), scale: CGFloat(s), top: CGFloat(rig.earTop * s)); c.restoreGState()
        c.endTransparencyLayer()
        return c.makeImage()
    }
}
