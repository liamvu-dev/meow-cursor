import AppKit

/// 愛心、Zzz、喵、星星等 2D 小特效。app 與模擬影片共用。
enum Effects {
    /// 特效可能超出貓的畫布，視窗每邊要多留的空間（單位）
    static let margin: CGFloat = 0.42

    /// ctx 原點在貓腳底中心，y 往上，單位 pt。head 是頭中心的位置（pt）。scale 是貓的大小（1 單位等於幾 pt）。
    /// Fork: top is the highest ear tip above the head centre (pt, from
    /// Rig.earTop). Hearts/Zzz/load dots spawn relative to it: their
    /// fixed offsets were authored for the original ear (tip 0.28-0.37
    /// units above the centre) and land inside the fork's taller ear /
    /// chibi head (0.47-0.56). The old offsets stay as floors, so a
    /// small-eared cat spawns exactly where it used to.
    static func draw(_ effects: [Effect], in ctx: CGContext, head: CGPoint, scale: CGFloat, top: CGFloat) {
        for e in effects where e.t >= 0 {
            ctx.saveGState()
            switch e.kind {
            case .hearts: hearts(ctx, CGFloat(e.t), head, scale, top)
            case .zzz: zzz(ctx, CGFloat(e.t), head, scale, top)
            case .meow: meow(ctx, CGFloat(e.t), head, scale)
            case .stars: stars(ctx, CGFloat(e.t), head, scale)
            case .shakeLines: shakeLines(ctx, CGFloat(e.t), scale)
            case .loadDots: loadDots(ctx, CGFloat(e.t), head, scale, top)
            case .rollArcs: rollArcs(ctx, CGFloat(e.t), scale)
            }
            ctx.restoreGState()
        }
    }

    /// 會畫到的範圍，座標跟 draw 一樣，往外取到整數 pt。圖越小越省；算不準的就回傳 nil，畫整張
    static func box(_ effects: [Effect], head: CGPoint, scale s: CGFloat, top: CGFloat) -> CGRect? {
        var all = CGRect.null
        for e in effects where e.t >= 0 {
            let r: CGRect
            switch e.kind {
            // Fork: heights grow with the earTop spawn lift in draw()
            // (zzz spawn max(0.26s, top-0.02s), load max(0.47s, top+0.10s)),
            // or the Desktop crop would clip the raised stickers.
            case .zzz: r = CGRect(x: head.x - s * 0.10, y: head.y + s * 0.10, width: s * 0.98, height: s * 1.03 + max(0, top - s * 0.28))
            case .loadDots: r = CGRect(x: head.x - max(15, s * 0.32), y: head.y + s * 0.38, width: 2 * max(15, s * 0.32), height: s * 0.32 + max(0, top - s * 0.37))
            default: return nil
            }
            all = all.union(r.insetBy(dx: -5, dy: -5))
        }
        return all.isNull ? nil : all.integral
    }

    private static func ease(_ a: CGFloat, _ b: CGFloat, _ x: CGFloat) -> CGFloat { CGFloat(smooth(Float(a), Float(b), Float(x))) }
    /// 彈出來：先衝過頭一點再回到 1
    private static func pop(_ t: CGFloat, _ dur: CGFloat) -> CGFloat {
        let x = min(1, max(0, t / dur)) - 1; return 1 + 2.70158 * x * x * x + 1.70158 * x * x
    }

    // MARK: 愛心：一顆接一顆往上飄，持續到特效被移除
    private static let heart: CGPath = {
        let p = CGMutablePath()   // 寬高約 1，中心在原點
        p.move(to: CGPoint(x: 0, y: -0.48))
        p.addCurve(to: CGPoint(x: -0.5, y: 0.16), control1: CGPoint(x: -0.16, y: -0.34), control2: CGPoint(x: -0.5, y: -0.12))
        p.addCurve(to: CGPoint(x: 0, y: 0.24), control1: CGPoint(x: -0.5, y: 0.50), control2: CGPoint(x: -0.11, y: 0.54))
        p.addCurve(to: CGPoint(x: 0.5, y: 0.16), control1: CGPoint(x: 0.11, y: 0.54), control2: CGPoint(x: 0.5, y: 0.50))
        p.addCurve(to: CGPoint(x: 0, y: -0.48), control1: CGPoint(x: 0.5, y: -0.12), control2: CGPoint(x: 0.16, y: -0.34))
        p.closeSubpath(); return p
    }()
    private static func hearts(_ ctx: CGContext, _ t: CGFloat, _ head: CGPoint, _ s: CGFloat, _ top: CGFloat) {
        let life: CGFloat = 1.35, every: CGFloat = 0.42
        for i in max(0, Int((t - life) / every))...max(0, Int(t / every)) {
            let a = t - CGFloat(i) * every
            guard a > 0, a < life else { continue }
            let side: CGFloat = i % 2 == 0 ? 1 : -1, k = a / life
            let w = s * (i % 3 == 1 ? 0.17 : 0.22) * pop(a, 0.25)
            let x = head.x + side * s * (0.20 + 0.10 * CGFloat(i % 3)) + sin(a * 5 + CGFloat(i)) * s * 0.04
            sticker(ctx, heart, at: CGPoint(x: x, y: head.y + max(s * 0.30, top + s * 0.02) + s * 0.62 * k), size: w, rot: sin(a * 4 + CGFloat(i) * 2) * 0.18,
                    0xF4708A, alpha: 1 - ease(0.62, 1, k), shine: true)
        }
    }

    // MARK: Zzz：由小到大往右上飄
    private static let zed: CGPath = {
        let p = CGMutablePath()   // 粗體 Z，寬高約 1
        let q: [(CGFloat, CGFloat)] = [(-0.42, 0.5), (0.44, 0.5), (0.44, 0.27), (-0.08, -0.25), (0.46, -0.25), (0.46, -0.5), (-0.46, -0.5), (-0.46, -0.27), (0.06, 0.25), (-0.42, 0.25)]
        p.addLines(between: q.map { CGPoint(x: $0.0, y: $0.1) }); p.closeSubpath(); return p
    }()
    private static func zzz(_ ctx: CGContext, _ t: CGFloat, _ head: CGPoint, _ s: CGFloat, _ top: CGFloat) {
        let life: CGFloat = 2.7, every: CGFloat = 0.9
        for i in max(0, Int((t - life) / every))...max(0, Int(t / every)) {
            let a = t - CGFloat(i) * every
            guard a > 0, a < life else { continue }
            let k = a / life
            let at = CGPoint(x: head.x + s * (0.14 + 0.52 * k) + sin(a * 2.6) * s * 0.035, y: head.y + max(s * 0.26, top - s * 0.02) + s * 0.68 * k)
            sticker(ctx, zed, at: at, size: s * (0.105 + 0.115 * k), rot: -0.10 + sin(a * 2) * 0.12, 0x8FB8EE,
                    alpha: ease(0, 0.10, k) * (1 - ease(0.78, 1, k)))
        }
    }

    // MARK: 喵！對話框：0.2 秒彈出，0.76 秒前淡完（Brain 的喵只有 0.8 秒）
    private static let meowTexts: [Language: CGPath] = Dictionary(uniqueKeysWithValues: Language.allCases.map { l in
        let size: CGFloat = 100, text = L10n.tables[l]?["meow"] ?? "喵！"
        let font = (l == .zh ? NSFont(name: "PingFangTC-Semibold", size: size) : nil) ?? .systemFont(ofSize: size, weight: .heavy)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
        let p = CGMutablePath()
        for run in CTLineGetGlyphRuns(line) as! [CTRun] {
            let n = CTRunGetGlyphCount(run), f = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] as! CTFont
            var g = [CGGlyph](repeating: 0, count: n), o = [CGPoint](repeating: .zero, count: n), at = [CFIndex](repeating: 0, count: n)
            CTRunGetGlyphs(run, CFRange(), &g); CTRunGetPositions(run, CFRange(), &o); CTRunGetStringIndices(run, CFRange(), &at)
            for i in 0..<n {
                // 全形驚嘆號左右留白太多，往回靠一點
                let dx = (text as NSString).substring(with: NSRange(location: at[i], length: 1)) == "！" ? -size * (l == .ja ? 0.12 : 0.27) : 0
                if let q = CTFontCreatePathForGlyph(f, g[i], nil) { p.addPath(q, transform: CGAffineTransform(translationX: o[i].x + dx, y: o[i].y)) }
            }
        }
        // 置中，字高變成 1。長的字縮小一點，對話框才不會比貓還大
        let b = p.boundingBoxOfPath, k = min(1 / b.height, 2.6 / b.width)
        var m = CGAffineTransform(scaleX: k, y: k).translatedBy(x: -b.midX, y: -b.midY)
        return (l, p.copy(using: &m) ?? p)
    })
    private static func meow(_ ctx: CGContext, _ t: CGFloat, _ head: CGPoint, _ s: CGFloat) {
        let out = ease(0.62, 0.76, t)
        guard out < 1 else { return }
        let side: CGFloat = head.x < -0.02 * s ? -1 : 1
        let h = max(13, s * 0.235), text = meowTexts[L10n.language]!, tw = text.boundingBoxOfPath.width * h   // 字高（pt）
        let w = tw + h * 0.95, bh = h * 1.62, r = bh * 0.46, tip = h * 0.55
        ctx.translateBy(x: head.x + side * s * 0.24, y: head.y + s * 0.36)   // 對話框尖端
        ctx.rotate(by: sin(min(t, 0.5) * 22) * 0.05 * (1 - min(1, t / 0.5)))
        let k = max(0.01, pop(t, 0.2)) * (1 - 0.25 * out); ctx.scaleBy(x: k, y: k)
        let box = CGRect(x: side > 0 ? -h * 0.62 : h * 0.62 - w, y: tip, width: w, height: bh)
        let p = CGMutablePath(), x0 = side * h * 0.18, x1 = side * h * 0.86
        p.addRoundedRect(in: box, cornerWidth: r, cornerHeight: r)
        let tail = CGMutablePath()
        tail.move(to: CGPoint(x: x0, y: tip + bh * 0.3)); tail.addLine(to: .zero); tail.addLine(to: CGPoint(x: x1, y: tip + bh * 0.3)); tail.closeSubpath()
        let shape = p.union(tail)
        Sticker.faded(ctx, 1 - out, in: shape.boundingBoxOfPath.insetBy(dx: -4, dy: -4)) {
            Sticker.draw(ctx, shape, Sticker.white, ink: 1.05, border: 1.7)
            ctx.translateBy(x: box.midX, y: box.midY); ctx.scaleBy(x: h, y: h)
            Sticker.fill(ctx, text, Sticker.ink)
        }
    }

    // MARK: 星星：繞著頭頂轉，後面的小、前面的大
    private static let star: CGPath = {
        let p = CGMutablePath()
        for i in 0..<10 {
            let a = CGFloat(i) * .pi / 5 + .pi / 2, r: CGFloat = i % 2 == 0 ? 0.55 : 0.27
            let q = CGPoint(x: cos(a) * r, y: sin(a) * r); i == 0 ? p.move(to: q) : p.addLine(to: q)
        }
        p.closeSubpath(); return p
    }()
    private static func stars(_ ctx: CGContext, _ t: CGFloat, _ head: CGPoint, _ s: CGFloat) {
        let n = 4, grow = pop(t, 0.3)
        let cy = max(head.y + s * 0.30, s * 0.70)   // 倒在地上時改繞在身體上方，不蓋住貓
        let all = (0..<n).map { i -> (CGFloat, Int) in (t * 2.2 + CGFloat(i) * 2 * .pi / CGFloat(n), i) }.sorted { sin($0.0) > sin($1.0) }
        for (a, i) in all {
            let depth = sin(a)   // 1 在後、-1 在前
            sticker(ctx, star, at: CGPoint(x: head.x + cos(a) * s * 0.44, y: cy + depth * s * 0.13),
                    size: s * (0.205 - 0.055 * depth) * grow, rot: sin(t * 2.2 + CGFloat(i)) * 0.3, i % 2 == 0 ? 0xFFC93C : 0xFFE07A, alpha: 1)
        }
    }

    // MARK: 抖動線：身體兩側各兩道弧線，快速進出
    private static func shakeLines(_ ctx: CGContext, _ t: CGFloat, _ s: CGFloat) {
        let j = sin(t * 34) * s * 0.022, a = ease(0, 0.08, t)
        Sticker.faded(ctx, a, in: CGRect(x: -s, y: 0, width: s * 2, height: s * 0.8)) {
            for side in [-1, 1] as [CGFloat] {
                for (i, r) in ([0.72, 0.86] as [CGFloat]).enumerated() {
                    let half: CGFloat = i == 0 ? 0.30 : 0.20, p = CGMutablePath()
                    // 以身體中心為圓心的一小段弧
                    let mid: CGFloat = side > 0 ? 0 : .pi
                    p.addArc(center: CGPoint(x: side * j * (i == 0 ? 1 : -1), y: s * 0.36), radius: s * r, startAngle: mid - half, endAngle: mid + half, clockwise: false)
                    Sticker.stroke(ctx, p, Sticker.white, 5.2); Sticker.stroke(ctx, p, Sticker.ink, 2.1)
                }
            }
        }
    }

    // MARK: 載入中：頭上三個點輪流跳
    private static func loadDots(_ ctx: CGContext, _ t: CGFloat, _ head: CGPoint, _ s: CGFloat, _ top: CGFloat) {
        let r = max(2.6, s * 0.056), grow = pop(t, 0.25)
        let dot = CGPath(ellipseIn: CGRect(x: -0.5, y: -0.5, width: 1, height: 1), transform: nil)
        for i in 0..<3 {
            let ph = (t * 1.25 - CGFloat(i) * 0.16).truncatingRemainder(dividingBy: 1), up = ph > 0 && ph < 0.45 ? sin(ph / 0.45 * .pi) : 0
            sticker(ctx, dot, at: CGPoint(x: head.x + CGFloat(i - 1) * r * 3.5, y: head.y + max(s * 0.47, top + s * 0.10) + up * s * 0.12), size: r * 2 * grow, rot: 0, up > 0.05 ? 0xF9A94B : 0xFFD9A0, alpha: 1)
        }
    }

    // MARK: Roll spin arcs + dust puffs at ground contact (fork)
    private static func rollArcs(_ ctx: CGContext, _ t: CGFloat, _ s: CGFloat) {
        let cy = s * 0.30, fade = ease(0, 0.10, t)
        Sticker.faded(ctx, 0.85 * fade, in: CGRect(x: -s, y: 0, width: s * 2, height: s * 1.1)) {
            for i in 0..<3 {
                let a0 = t * 9 + CGFloat(i) * 2 * .pi / 3
                let p = CGMutablePath()
                p.addArc(center: CGPoint(x: 0, y: cy), radius: s * (0.52 + 0.07 * CGFloat(i)),
                         startAngle: a0, endAngle: a0 + 0.85, clockwise: false)
                Sticker.stroke(ctx, p, Sticker.white, 4.6)
                Sticker.stroke(ctx, p, Sticker.ink, 1.9)
            }
        }
        let dot = CGPath(ellipseIn: CGRect(x: -0.5, y: -0.36, width: 1, height: 0.72), transform: nil)
        for i in 0..<4 {
            let a = (t * 2.2 + CGFloat(i) * 0.27).truncatingRemainder(dividingBy: 1)
            let px = -s * (0.18 + 0.45 * a) + sin(CGFloat(i) * 7) * s * 0.05
            let py = s * 0.03 + sin(a * .pi) * s * 0.10
            sticker(ctx, dot, at: CGPoint(x: px, y: py),
                    size: s * (0.10 + 0.13 * a), rot: 0, 0xE8DFD2,
                    alpha: 0.44 * fade * (1 - a))
        }
    }

    /// 一個單位大小的圖形，縮放後用固定線寬畫（線寬不跟著縮）
    private static func sticker(_ ctx: CGContext, _ p: CGPath, at o: CGPoint, size: CGFloat, rot: CGFloat, _ hex: UInt32, alpha: CGFloat, shine: Bool = false) {
        guard size > 0.5 else { return }
        var m = CGAffineTransform(translationX: o.x, y: o.y).rotated(by: rot).scaledBy(x: size, y: size)
        guard let q = p.copy(using: &m) else { return }
        Sticker.faded(ctx, alpha, in: q.boundingBoxOfPath.insetBy(dx: -4, dy: -4)) {
            Sticker.draw(ctx, q, Sticker.color(hex), ink: 0.95, border: 1.5)
            if shine {
                let c = CGPath(ellipseIn: CGRect(x: -0.33, y: 0.10, width: 0.2, height: 0.16), transform: &m)
                Sticker.fill(ctx, c, Sticker.color(0xFFFFFF, 0.8))
            }
        }
    }
}
