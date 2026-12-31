import AppKit

/// 用腳本模擬滑鼠，跑完整個 Brain，輸出影片檢查動作。
enum Sim {
    /// 一段假滑鼠：t 是這段開始後幾秒，p0 是這段開始時的指標位置
    struct Step {
        var name: String, length: Double
        var act: (_ t: Double, _ p0: CGPoint, _ f: inout InputFrame) -> Void
    }
    static let area = CGSize(width: 640, height: 400)
    private static let px: CGFloat = 2, hz = 60.0, cols = 8, cell = CGSize(width: 190, height: 170)

    // ---- 腳本 ----
    static func line(_ x: Double, _ y: Double, _ seconds: Double) -> (Double, CGPoint, inout InputFrame) -> Void {
        { t, p, f in
            let k = min(1, t / seconds), e = k * k * (3 - 2 * k)
            f.pointer = CGPoint(x: p.x + x * e, y: p.y + y * e)
        }
    }
    static func shake(_ width: Double, _ hertz: Double, _ seconds: Double) -> (Double, CGPoint, inout InputFrame) -> Void {
        { t, p, f in
            let k = min(t, (seconds * hertz).rounded() / hertz)
            f.pointer = CGPoint(x: p.x + sin(k * hertz * 2 * .pi) * width / 2, y: p.y + sin(k * 9) * 3)
        }
    }
    static func drag(_ x: Double, _ y: Double, _ seconds: Double) -> (Double, CGPoint, inout InputFrame) -> Void {
        { t, p, f in
            f.left = t > 0.15 && t < seconds + 0.4
            line(x, y, seconds)(max(0, t - 0.3), p, &f)
        }
    }
    static let script: [Step] = [
        Step(name: "慢慢走", length: 2.4, act: line(200, 0, 2.2)),
        Step(name: "左右反向跑", length: 1.6, act: { t, p, f in t < 0.7 ? line(-330, 0, 0.7)(t, p, &f) : line(330, 0, 0.7)(t - 0.7, CGPoint(x: p.x - 330, y: p.y), &f) }),
        Step(name: "繞一圈", length: 3.2, act: { t, p, f in
            let a = min(1, t / 3) * 2 * .pi; f.pointer = CGPoint(x: p.x - 120 * (1 - cos(a)), y: p.y + 100 * sin(a)) }),
        Step(name: "左鍵快點一下", length: 0.8, act: { t, p, f in f.left = t >= 0.1 && t < 0.115 }),
        Step(name: "左鍵連點兩下", length: 0.9, act: { t, p, f in f.left = (t > 0.1 && t < 0.16) || (t > 0.28 && t < 0.34) }),
        Step(name: "右鍵按住", length: 1.1, act: { t, p, f in f.right = t > 0.1 && t < 0.8 }),
        Step(name: "中鍵按住", length: 1.4, act: { t, p, f in f.middle = t > 0.1 && t < 1.0 }),
        Step(name: "往上走再點", length: 1.8, act: { t, p, f in line(0, 110, 0.8)(t, p, &f); f.left = t > 1.0 && t < 1.4 }),
        Step(name: "右上走再點", length: 1.8, act: { t, p, f in line(110, 60, 0.8)(t, p, &f); f.right = t > 1.0 && t < 1.4 }),
        Step(name: "往下走再點", length: 1.8, act: { t, p, f in line(0, -170, 0.8)(t, p, &f); f.left = t > 1.0 && t < 1.4 }),
        Step(name: "往左拖曳", length: 2.4, act: drag(-240, 20, 1.6)),
        Step(name: "往右上拖曳", length: 2.2, act: drag(200, 80, 1.4)),
        Step(name: "滾輪往下", length: 1.4, act: { t, p, f in f.scroll = t < 0.9 ? -6 : 0 }),
        Step(name: "滾輪只有正值", length: 1.6, act: { t, p, f in f.scroll = t < 1.0 && Int(t * 60) % 6 == 0 ? 1 : 0 }),
        Step(name: "調音量", length: 1.2, act: { t, p, f in f.volumeChanged = t < 0.017 }),
        Step(name: "系統忙碌", length: 2.4, act: { t, p, f in f.busy = t < 2.1 }),
        Step(name: "輕輕晃", length: 4.0, act: shake(46, 2.6, 1.8)),
        Step(name: "大力晃", length: 4.4, act: shake(210, 4.2, 1.4)),
        Step(name: "暈倒中途走開", length: 2.6, act: { t, p, f in t < 1.9 ? shake(210, 4.2, 1.2)(t, p, &f) : line(-120, -30, 0.5)(t - 1.9, p, &f) }),
        Step(name: "不動", length: 29, act: { _, _, _ in }),
        Step(name: "睡醒伸懶腰", length: 3.0, act: line(60, 0, 0.4)),
        Step(name: "坐著時點一下", length: 5.0, act: { t, p, f in f.left = t > 4.0 && t < 4.05 }),
    ]

    // ---- 跑腳本 ----
    static func run(renderer: Renderer, coat: Coat, outDir: String) {
        let brain = Brain(), w = Int(area.width * px), h = Int(area.height * px)
        brain.physique = coat.physique ?? Physique()
        let frames = "\(outDir)/\(coat.id)-frames"
        try? FileManager.default.createDirectory(atPath: frames, withIntermediateDirectories: true)
        let movie = Movie("\(outDir)/\(coat.id).mp4", w, h)
        let sheet = Preview.context(Int(cell.width) * cols + 130, Int(cell.height) * script.count, CGColor(gray: 0.93, alpha: 1))
        var f = InputFrame(), seen: [Mode: Double] = [:], tick = 0
        f.dt = Float(1 / hz); f.pointer = CGPoint(x: 180, y: 190)

        for (row, step) in script.enumerated() {
            let p0 = f.pointer, n = Int(step.length * hz)
            let shots = (0..<cols).map { Int((Double($0) + 0.5) / Double(cols) * Double(n)) / 2 * 2 }
            let y = CGFloat(script.count - 1 - row) * cell.height
            Preview.label(step.name, sheet, 8, y + cell.height / 2)
            for i in 0..<n {
                f.time = Double(tick) / hz; f.left = false; f.right = false; f.middle = false
                f.scroll = 0; f.volumeChanged = false; f.busy = false
                step.act(Double(i) / hz, p0, &f)
                let o = brain.update(f)
                seen[o.mode, default: 0] += 1 / hz
                tick += 1
                guard i % 2 == 0, let img = frame(renderer, coat, brain, f, o, step.name) else { continue }
                movie?.add(img)
                for (k, s) in shots.enumerated() where s == i {
                    let mid = CGPoint(x: (o.root.x + f.pointer.x) / 2, y: (o.root.y + f.pointer.y) / 2 + 22)
                    let crop = CGRect(x: (mid.x - cell.width / 2) * px, y: CGFloat(h) - (mid.y + cell.height / 2) * px, width: cell.width * px, height: cell.height * px)
                    // 超出畫面的部分補空白，不然 cropping 會把圖拉歪
                    let at = CGPoint(x: 130 + CGFloat(k) * cell.width, y: y)
                    sheet.saveGState(); sheet.clip(to: CGRect(origin: at, size: cell).insetBy(dx: 2, dy: 2))
                    sheet.draw(img, in: CGRect(x: at.x - crop.minX / px, y: at.y - (CGFloat(h) - crop.maxY) / px, width: area.width, height: area.height))
                    Preview.label(o.mode.rawValue, sheet, at.x + 8, at.y + 8, size: 12)
                    sheet.restoreGState()
                    if k == cols / 2 { Preview.write(img, String(format: "%@/%02d-%@.png", frames, row, step.name)) }
                }
            }
        }
        movie?.finish()
        Preview.write(sheet.makeImage()!, "\(outDir)/\(coat.id)-contact.png")
        let missing = Mode.allCases.filter { seen[$0] == nil }.map(\.rawValue)
        print(coat.id, String(format: "%.0f 秒", Double(tick) / hz), missing.isEmpty ? "\(Mode.allCases.count) 種模式都有觸發" : "沒觸發：\(missing)")
    }

    /// 畫一格：格線、貓、標記、特效，再疊上點擊點十字與目前模式
    private static func frame(_ r: Renderer, _ coat: Coat, _ brain: Brain, _ f: InputFrame, _ o: CatFrame, _ name: String) -> CGImage? {
        let c = Preview.context(Int(area.width * px), Int(area.height * px), CGColor(gray: 0.95, alpha: 1))
        c.scaleBy(x: px, y: px)
        c.setStrokeColor(CGColor(gray: 0.88, alpha: 1)); c.setLineWidth(0.5)
        for x in stride(from: 0, through: area.width, by: 40) { c.move(to: CGPoint(x: x, y: 0)); c.addLine(to: CGPoint(x: x, y: area.height)) }
        for y in stride(from: 0, through: area.height, by: 40) { c.move(to: CGPoint(x: 0, y: y)); c.addLine(to: CGPoint(x: area.width, y: y)) }
        c.strokePath()

        let s = brain.scale, side = CGFloat(Rig.canvasSpan * s), n = Int(side * px)
        let rig = Rig(pose: o.pose, yaw: o.yaw, coat: coat, pixels: V2(Float(n), Float(n)), unitsPerPixel: Rig.canvasSpan / Float(n),
                      ink: Rig.stickerInkPt / s, border: Rig.stickerBorderPt / s, time: Float(f.time))
        guard let cat = r.image(rig, coat: coat, size: n) else { return nil }
        let center = CGFloat(Rig.canvasCenter.y * s)
        c.draw(cat, in: CGRect(x: o.root.x - side / 2, y: o.root.y + center - side / 2, width: side, height: side))

        c.saveGState(); c.translateBy(x: f.pointer.x, y: f.pointer.y)
        Marker.draw(in: c, frame: o, style: .laser, yarn: coat.cgHex(coat.yarn), scale: CGFloat(s))
        c.restoreGState()
        c.saveGState(); c.translateBy(x: o.root.x, y: o.root.y)
        Effects.draw(o.effects, in: c, head: CGPoint(x: CGFloat(rig.headScreen.x * s), y: CGFloat(rig.headScreen.y * s)), scale: CGFloat(s), top: CGFloat(rig.earTop * s))
        c.restoreGState()

        // 點擊點：細十字，中間留空才看得到手有沒有碰到
        c.setStrokeColor(CGColor(srgbRed: 0.9, green: 0.1, blue: 0.2, alpha: 1)); c.setLineWidth(0.8)
        for (dx, dy) in [(1.0, 0.0), (-1.0, 0.0), (0.0, 1.0), (0.0, -1.0)] {
            c.move(to: CGPoint(x: f.pointer.x + dx * 1.5, y: f.pointer.y + dy * 1.5))
            c.addLine(to: CGPoint(x: f.pointer.x + dx * 6, y: f.pointer.y + dy * 6))
        }
        c.strokePath()
        let keys = [f.left ? "左" : nil, f.right ? "右" : nil, f.middle ? "中" : nil].compactMap { $0 }.joined()
        Preview.label("\(name)｜\(o.mode.rawValue)\(keys.isEmpty ? "" : "｜按住\(keys)")\(o.active ? "" : "｜省電")", c, 12, area.height - 24)
        Preview.label(String(format: "%.1fs", f.time), c, area.width - 60, area.height - 24, size: 12)
        return c.makeImage()
    }

    /// 影格直接接到 ffmpeg，不落地
    private final class Movie {
        private let p = Process(), pipe = Pipe(), w: Int, h: Int
        init?(_ path: String, _ w: Int, _ h: Int) {
            self.w = w; self.h = h
            signal(SIGPIPE, SIG_IGN)
            p.executableURL = URL(fileURLWithPath: "/opt/homebrew/bin/ffmpeg")
            p.arguments = ["-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgba", "-s", "\(w)x\(h)", "-r", "30", "-i", "-",
                           "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "20", "-movflags", "+faststart", path]
            p.standardInput = pipe
            do { try p.run() } catch { print("找不到 ffmpeg，只輸出圖片：\(error.localizedDescription)"); return nil }
        }
        func add(_ img: CGImage) {
            guard let d = img.dataProvider?.data as Data?, img.bytesPerRow == w * 4 else { return }
            try? pipe.fileHandleForWriting.write(contentsOf: d)
        }
        func finish() {
            try? pipe.fileHandleForWriting.close(); p.waitUntilExit()
            if p.terminationStatus != 0 { print("ffmpeg 失敗，代碼 \(p.terminationStatus)") }
        }
    }
}

private extension Coat {
    func cgHex(_ hex: String) -> CGColor {
        let c = Coat.rgb(hex)
        return CGColor(srgbRed: CGFloat(c.x), green: CGFloat(c.y), blue: CGFloat(c.z), alpha: 1)
    }
}
