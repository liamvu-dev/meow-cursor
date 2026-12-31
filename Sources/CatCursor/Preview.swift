import AppKit

/// 不開視窗，直接輸出圖片檢查長相與動作。
enum Preview {
    static func write(_ img: CGImage, _ path: String) {
        let rep = NSBitmapImageRep(cgImage: img)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    }
    static func context(_ w: Int, _ h: Int, _ bg: CGColor) -> CGContext {
        let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.setFillColor(bg); c.fill(CGRect(x: 0, y: 0, width: w, height: h)); return c
    }
    static func label(_ s: String, _ c: CGContext, _ x: CGFloat, _ y: CGFloat, size: CGFloat = 15) {
        let a = NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: size, weight: .medium), .foregroundColor: NSColor(white: 0.35, alpha: 1)])
        c.textPosition = CGPoint(x: x, y: y); CTLineDraw(CTLineCreateWithAttributedString(a), c)
    }
    static func cat(_ r: Renderer, _ coat: Coat, _ pose: Pose, yaw: Float, cell: Int, scale: Float, time: Float = 0) -> CGImage? {
        let upp = Rig.canvasSpan / Float(cell), pts = 1 / (upp * scale) // scale = 每 pt 幾個像素
        let rig = Rig(pose: pose, yaw: yaw, coat: coat, pixels: V2(Float(cell), Float(cell)),
                      unitsPerPixel: upp, ink: Rig.stickerInkPt / pts, border: Rig.stickerBorderPt / pts, time: time)
        return r.image(rig, coat: coat, size: cell)
    }

    /// 8 個方向的站姿大圖
    static func turn(_ r: Renderer, _ coat: Coat, _ out: String) {
        let cell = 420, names = ["右", "右下", "下", "左下", "左", "左上", "上", "右上"]
        let c = context(cell * 4, cell * 2, CGColor(gray: 0.91, alpha: 1))
        for i in 0..<8 {
            guard let im = cat(r, coat, Anim.stand(AnimContext()), yaw: -Float(i) * .pi / 4, cell: cell, scale: 3) else { continue }
            let x = CGFloat(i % 4 * cell), y = CGFloat((1 - i / 4) * cell)
            c.draw(im, in: CGRect(x: x, y: y, width: CGFloat(cell), height: CGFloat(cell)))
            label(names[i], c, x + 12, y + 12)
        }
        write(c.makeImage()!, out)
    }

    /// 指定角度的特寫，跟照片比對用
    static func look(_ r: Renderer, _ coat: Coat, yaws: [Float], pose: Pose, _ out: String) {
        let cell = 760, c = context(cell * yaws.count, cell, CGColor(gray: 0.80, alpha: 1))
        for (i, y) in yaws.enumerated() {
            guard let im = cat(r, coat, pose, yaw: y * .pi / 180, cell: cell, scale: 5) else { continue }
            c.draw(im, in: CGRect(x: i * cell, y: 0, width: cell, height: cell))
        }
        write(c.makeImage()!, out)
    }

    /// 骨架標示圖（docs/04_rig.md 用）。紅＝動作要給的點，藍＝Rig 自動算的點
    static func skeleton(_ r: Renderer, _ coat: Coat, _ out: String) {
        let cell = 900, n = CGFloat(cell), pose = Anim.stand(AnimContext())
        let c = context(cell * 2, cell, CGColor(gray: 0.94, alpha: 1))
        let red = NSColor(red: 0.85, green: 0.15, blue: 0.15, alpha: 1), blue = NSColor(red: 0.10, green: 0.35, blue: 0.85, alpha: 1)
        for (col, deg) in [Float(0), -50].enumerated() {
            let yaw = deg * .pi / 180, ox = CGFloat(col) * n
            let upp = Rig.canvasSpan / Float(cell) * 0.72
            let rig = Rig(pose: pose, yaw: yaw, coat: coat, pixels: V2(Float(cell), Float(cell)), unitsPerPixel: upp, ink: 0.013, border: 0.026, time: 0)
            if let im = r.image(rig, coat: coat, size: cell) {
                c.saveGState(); c.setAlpha(0.38); c.draw(im, in: CGRect(x: ox, y: 0, width: n, height: n)); c.restoreGState()
            }
            let u = rig.uniforms
            func at(_ i: Int) -> CGPoint {
                let w = V3(u[i].x * cos(yaw) - u[i].y * sin(yaw), u[i].x * sin(yaw) + u[i].y * cos(yaw), u[i].z)
                let q = (Rig.project(w) - Rig.canvasCenter) / upp
                return CGPoint(x: ox + n / 2 + CGFloat(q.x), y: n / 2 + CGFloat(q.y))
            }
            func bones(_ ids: [Int], _ color: NSColor) {
                c.setStrokeColor(color.withAlphaComponent(0.75).cgColor); c.setLineWidth(4); c.setLineJoin(.round)
                c.addLines(between: ids.map(at)); c.strokePath()
            }
            bones([6, 7, 8, 9], red)
            for i in 0..<4 { bones([14 + i * 3, 15 + i * 3, 16 + i * 3], blue) }
            bones(Array(26..<34), blue)
            for e in [46, 49] { bones([e, e + 1, e + 2, e], blue) }
            let handles = [6, 8, 9, 16, 19, 22, 25]
            for i in Array(6..<10) + Array(14..<34) + Array(46..<52) {
                let h = handles.contains(i), s: CGFloat = h ? 11 : 6, q = at(i)
                c.setFillColor(NSColor.white.cgColor); c.fillEllipse(in: CGRect(x: q.x - s - 2, y: q.y - s - 2, width: 2 * s + 4, height: 2 * s + 4))
                c.setFillColor((h ? red : blue).cgColor); c.fillEllipse(in: CGRect(x: q.x - s, y: q.y - s, width: 2 * s, height: 2 * s))
            }
            func tag(_ i: Int, _ s: String, _ dx: CGFloat, _ dy: CGFloat, _ color: NSColor) {
                let q = at(i), a = NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: 22, weight: .semibold), .foregroundColor: color])
                let line = CTLineCreateWithAttributedString(a), w = CTLineGetTypographicBounds(line, nil, nil, nil)
                let x = dx < 0 ? q.x + dx - CGFloat(w) : q.x + dx
                c.setStrokeColor(color.withAlphaComponent(0.5).cgColor); c.setLineWidth(1.5)
                c.move(to: q); c.addLine(to: CGPoint(x: q.x + dx, y: q.y + dy + 7)); c.strokePath()
                c.setFillColor(NSColor(white: 0.94, alpha: 0.9).cgColor); c.fill(CGRect(x: x - 4, y: q.y + dy - 6, width: CGFloat(w) + 8, height: 28))
                c.textPosition = CGPoint(x: x, y: q.y + dy); CTLineDraw(line, c)
            }
            if col == 0 {
                tag(6, "hip 臀", -150, 20, red); tag(8, "chest 胸", -40, 120, red); tag(9, "head 頭", 150, 20, red)
                tag(19, "pawFR 右前掌", 90, -60, red); tag(16, "pawFL 左前掌", 110, 30, red)
                tag(25, "pawHR 右後掌", -60, -70, red); tag(22, "pawHL 左後掌", -110, 0, red)
                tag(24, "肘、膝（IK 自動算）", -130, 30, blue); tag(31, "尾巴 8 節（角度逐節累加）", 60, 70, blue)
                tag(48, "耳：內根、外根、尖", 80, 40, blue)
            }
        }
        label("側面", c, 24, n - 44, size: 26); label("斜前方", c, n + 24, n - 44, size: 26)
        label("紅：動作函式要給的點　藍：Rig 自動算出來的點", c, 24, 24, size: 22)
        write(c.makeImage()!, out)
    }

    /// 臉部特寫（正面、左右斜前方），核對鼻子嘴邊的小斑
    static func face(_ r: Renderer, _ coat: Coat, _ out: String) {
        let side = 640, big = 3200, c = context(side * 3, side, CGColor(gray: 0.80, alpha: 1)), pose = Anim.stand(AnimContext())
        for (i, deg) in [Float(-90), -55, -125].enumerated() {
            let upp = Rig.canvasSpan / Float(big)
            let rig = Rig(pose: pose, yaw: deg * .pi / 180, coat: coat, pixels: V2(Float(big), Float(big)), unitsPerPixel: upp, ink: 0.013, border: 0.026, time: 0)
            guard let im = r.image(rig, coat: coat, size: big) else { continue }
            let h = (rig.headScreen - Rig.canvasCenter) / upp
            let box = CGRect(x: CGFloat(big / 2) + CGFloat(h.x) - CGFloat(side / 2), y: CGFloat(big / 2) - CGFloat(h.y) - CGFloat(side / 2), width: CGFloat(side), height: CGFloat(side))
            if let cut = im.cropping(to: box) { c.draw(cut, in: CGRect(x: i * side, y: 0, width: side, height: side)) }
        }
        write(c.makeImage()!, out)
    }

    /// 快速新增的基本毛色總覽：每格四個方向
    static func templates(_ r: Renderer, _ out: String) {
        let all = CoatTemplates.all, cols = 2, cell = 230, w = cell * 4 + 90, rows = (all.count + cols - 1) / cols
        let c = context(w * cols, cell * rows, CGColor(gray: 0.88, alpha: 1))
        for (i, k) in all.enumerated() {
            let x = i % cols * w, y = (rows - 1 - i / cols) * cell
            label(k.name, c, CGFloat(x + 10), CGFloat(y + cell - 30), size: 20)
            for (j, d) in [Float(-90), -50, 180, 125].enumerated() {
                guard let im = cat(r, k, Anim.stand(AnimContext()), yaw: d * .pi / 180, cell: cell * 3 / 2, scale: 2) else { continue }
                c.saveGState(); c.clip(to: CGRect(x: x + 90 + j * cell, y: y, width: cell, height: cell))
                c.draw(im, in: CGRect(x: x + 90 + j * cell - cell / 4, y: y - cell / 4, width: cell * 3 / 2, height: cell * 3 / 2)); c.restoreGState()
            }
        }
        write(c.makeImage()!, out)
    }

    /// 體型參數檢查：每個參數最小與最大各一列，最後兩列是全部最小、全部最大
    static func physique(_ r: Renderer, _ coat: Coat, _ out: String) {
        var rows: [(String, Physique)] = Physique.fields.flatMap { f in
            [f.range.lowerBound, f.range.upperBound].map { v in var p = Physique(); p[keyPath: f.path] = v; return ("\(f.title) \(Int((v * 100).rounded()))%", p) }
        }
        var low = Physique(), high = Physique()
        for f in Physique.fields { low[keyPath: f.path] = f.range.lowerBound; high[keyPath: f.path] = f.range.upperBound }
        rows = [("標準", Physique())] + rows + [("全部最小", low), ("全部最大", high)]
        let front = Float(-0.72) * .pi, side = Float.pi
        // Fork: walk/run stride follows each row's leg length (AnimContext.leg)
        func poses(_ leg: Float) -> [(Pose, Float)] {
            var c0 = AnimContext(); c0.leg = leg
            var walk = c0; walk.moving = 1; walk.gait = 0.3; var run = c0; run.moving = 1; run.run = 1; run.gait = 0.05
            var press = c0; press.press = 1; var spin = c0; spin.spin = 5.6
            return [(Anim.stand(c0), front), (Anim.stand(c0), side), (Anim.stand(c0), .pi / 2), (Anim.move(walk), side), (Anim.move(run), side), (Anim.paw(press, t: 0.2, left: true), front),
                    (Anim.both(c0, t: 0.5), -.pi / 2), (Anim.sit(c0), front), (Anim.groom(c0, t: 1), front), (Anim.sleep(c0), front), (Anim.roll(spin), front), (Anim.dizzy(c0, t: 1.4), front)]
        }
        let cell = 210, c = context(cell * 12 + 120, cell * rows.count, CGColor(gray: 0.91, alpha: 1))
        for (j, row) in rows.enumerated() {
            let y = CGFloat((rows.count - 1 - j) * cell); var k = coat; k.physique = row.1
            label(row.0, c, 8, y + CGFloat(cell / 2), size: 15)
            for (i, q) in poses(row.1.leg).enumerated() {
                guard let im = cat(r, k, q.0, yaw: q.1, cell: cell, scale: 1.5) else { continue }
                c.draw(im, in: CGRect(x: 120 + i * cell, y: Int(y), width: cell, height: cell))
            }
        }
        write(c.makeImage()!, out)
    }

    /// 每個動作一列、時間往右
    static func sheet(_ r: Renderer, _ coat: Coat, _ out: String) {
        let cell = 230, cols = 8, yaw: Float = -0.75 * .pi
        // Fork: stride/gesture scale follows the coat's leg length, like Brain
        let leg = coat.homePhysique.leg
        func ctx() -> AnimContext { var c = AnimContext(); c.leg = leg; return c }
        let rows: [(String, (Float) -> Pose)] = [
            ("走路", { var c = ctx(); c.moving = 1; c.gait = $0; return Anim.move(c) }),
            ("跑步", { var c = ctx(); c.moving = 1; c.run = 1; c.gait = $0; return Anim.move(c) }),
            ("左鍵", { var c = ctx(); c.press = 1; return Anim.paw(c, t: $0 * 0.2, left: true) }),
            ("右鍵", { var c = ctx(); c.press = 1; return Anim.paw(c, t: $0 * 0.2, left: false) }),
            ("中鍵", { var c = ctx(); c.time = $0; return Anim.both(c, t: $0 * 0.6) }),
            ("拖曳", { var c = ctx(); c.moving = 1; c.time = $0; c.gait = $0; return Anim.drag(c) }),
            ("載入", { var c = ctx(); c.time = $0 * 1.5; return Anim.load(c) }),
            ("滾動", { var c = ctx(); c.spin = $0 * tau; return Anim.roll(c) }),
            ("音量", { Anim.meow(ctx(), t: $0 * 0.8) }),
            ("輕晃", { Anim.purr(ctx(), t: $0 * 2.1) }),
            ("大力晃", { Anim.dizzy(ctx(), t: $0 * 2.7) }),
            ("坐", { var c = ctx(); c.time = $0 * 6; return Anim.sit(c) }),
            ("理毛", { Anim.groom(ctx(), t: $0 * 3) }),
            ("趴", { var c = ctx(); c.time = $0 * 4; return Anim.lie(c) }),
            ("睡", { var c = ctx(); c.time = $0 * 4; return Anim.sleep(c) }),
            ("伸懶腰", { Anim.stretch(ctx(), t: $0 * 1.4) }),
        ]
        let c = context(cell * cols + 90, cell * rows.count, CGColor(gray: 0.91, alpha: 1))
        for (j, row) in rows.enumerated() {
            let y = CGFloat((rows.count - 1 - j) * cell)
            label(row.0, c, 12, y + CGFloat(cell / 2), size: 20)
            for i in 0..<cols {
                guard let im = cat(r, coat, row.1(Float(i) / Float(cols)), yaw: yaw, cell: cell, scale: 1.7) else { continue }
                c.draw(im, in: CGRect(x: CGFloat(90 + i * cell), y: y, width: CGFloat(cell), height: CGFloat(cell)))
            }
        }
        write(c.makeImage()!, out)
        print("gpu ms/格", r.lastGPUms)
    }
}
