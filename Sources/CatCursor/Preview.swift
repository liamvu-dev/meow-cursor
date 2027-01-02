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

    /// 每個動作一列、時間往右
    static func sheet(_ r: Renderer, _ coat: Coat, _ out: String) {
        let cell = 230, cols = 8, yaw: Float = -0.75 * .pi
        // Fork: stride/gesture scale follows the coat's leg length, like Brain
        let leg = coat.physique.leg
        func ctx() -> AnimContext { var c = AnimContext(); c.leg = leg; return c }
        let rows: [(String, (Float) -> Pose)] = [
            ("走路", { var c = ctx(); c.moving = 1; c.gait = $0; return Anim.move(c) }),
            ("跑步", { var c = ctx(); c.moving = 1; c.run = 1; c.gait = $0; return Anim.move(c) }),
            ("左鍵", { var c = ctx(); c.press = 1; return Anim.paw(c, t: $0 * 0.2, left: true) }),
            ("右鍵", { var c = ctx(); c.press = 1; return Anim.paw(c, t: $0 * 0.2, left: false) }),
            ("中鍵", { var c = ctx(); c.time = $0; c.press = 1; return Anim.both(c, t: $0 * 0.6) }),
            ("拖曳", { var c = ctx(); c.moving = 1; c.time = $0; c.gait = $0; return Anim.drag(c) }),
            ("載入", { var c = ctx(); c.time = $0 * 1.5; return Anim.load(c) }),
            ("滾動", { var c = ctx(); c.spin = $0 * tau; return Anim.roll(c) }),
            ("音量", { Anim.meow(ctx(), t: $0 * 0.8) }),
            ("輕晃", { Anim.purr(ctx(), t: $0 * 2.1) }),
            ("大力晃", { Anim.dizzy(ctx(), t: $0 * 5.0) }),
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
    /// App icon set: the black cat, front 3/4, on transparent ground.
    static func icon(_ r: Renderer, _ coat: Coat, to dir: String) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        for (pt, px) in [(16, 16), (16, 32), (32, 32), (32, 64), (128, 128), (128, 256), (256, 256), (256, 512), (512, 512), (512, 1024)] {
            guard let im = cat(r, coat, Anim.stand(AnimContext()), yaw: -0.72 * .pi, cell: px, scale: 2) else { continue }
            write(im, "\(dir)/icon_\(pt)x\(pt)\(px == pt ? "" : "@2x").png")
        }
    }
}
