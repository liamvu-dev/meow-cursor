import AppKit
import simd

// 省電的做法不能改變看到的東西。這裡逐項跟「不省電的做法」比，用法：scripts/check/perf.sh same
// 前四項離屏比圖；第五項真的在桌面上跑一隻貓（約 45 秒），滑鼠位置是假的

struct Same {
    private(set) var bad = 0
    mutating func ok(_ good: Bool, _ what: String) { print(good ? "OK" : "NG", what); if !good { bad += 1 }; fflush(stdout) }

    static func bytes(_ im: CGImage) -> [UInt8] {   // 統一轉成 sRGB、BGRA
        var px = [UInt8](repeating: 0, count: im.width * im.height * 4)
        px.withUnsafeMutableBytes { b in
            let c = CGContext(data: b.baseAddress, width: im.width, height: im.height, bitsPerComponent: 8, bytesPerRow: im.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                              bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
            c.setBlendMode(.copy); c.interpolationQuality = .none; c.draw(im, in: CGRect(x: 0, y: 0, width: im.width, height: im.height))
        }
        return px
    }
    static func worst(_ a: [UInt8], _ b: [UInt8]) -> Int { a.count == b.count ? zip(a, b).reduce(0) { max($0, abs(Int($1.0) - Int($1.1))) } : 999 }
    static func total(_ a: [UInt8], _ b: [UInt8]) -> Int { zip(a, b).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) } }

    /// 1. 特效只畫會用到的那一塊：框外面一定要是空的
    mutating func boxes() {
        for scale in [CGFloat(40), 87, 110, 174] {
            let side = Int(scale * 5), head = CGPoint(x: scale * 0.21, y: scale * 0.33)
            for kind in Effect.Kind.allCases {
                var out = 0, tight = CGFloat.infinity, whole = 0
                for k in 0..<240 {
                    let e = [Effect(kind: kind, t: Float(k) * 0.037)]
                    guard let box = Effects.box(e, head: head, scale: scale, top: scale * 0.56) else { whole += 1; continue }
                    let c = DesktopWindow.canvas(side, side, nil)!
                    c.translateBy(x: CGFloat(side) / 2, y: CGFloat(side) / 2); Effects.draw(e, in: c, head: head, scale: scale, top: scale * 0.56)
                    let r = box.offsetBy(dx: CGFloat(side) / 2, dy: CGFloat(side) / 2), p = c.data!.assumingMemoryBound(to: UInt8.self)
                    for y in 0..<side { for x in 0..<side where p[y * c.bytesPerRow + x * 4 + 3] != 0 {
                        let q = CGPoint(x: CGFloat(x), y: CGFloat(side - 1 - y))
                        if !(q.x >= r.minX && q.x + 1 <= r.maxX && q.y >= r.minY && q.y + 1 <= r.maxY) { out += 1 }
                        tight = min(tight, q.x - r.minX, r.maxX - q.x - 1, q.y - r.minY, r.maxY - q.y - 1)
                    } }
                }
                if whole < 240 { ok(out == 0, "特效 \(kind) 大小 \(Int(scale))：框外有 \(out) 個點，最少還剩 \(tight) pt") }
            }
        }
    }

    /// 2. 小張的花紋貼圖：畫出來要跟完整的一樣
    mutating func textures(_ r: Renderer) throws {
        let l = CatLibrary(builtIn: [], folder: nil), poses: [Pose] = [Anim.stand(AnimContext()), Anim.sleep(AnimContext()), Anim.sit(AnimContext())]
        var most = 0, sum = 0, count = 0, half = 0
        for t in CoatTemplates.all { let c = try l.add(t, name: t.id); for (k, pose) in poses.enumerated() { for scale in [Float(44), 87, 120] {
            let n = Int(scale * 5), up = 1 / (scale * 2), rig = Rig(pose: pose, yaw: Float(k) * 1.9 - 0.8, coat: c, pixels: V2(Float(n), Float(n)), unitsPerPixel: up, ink: Rig.stickerInkPt / scale, border: Rig.stickerBorderPt / scale, time: 0)
            r.forgetCoats(); let a = Same.bytes(r.image(rig, coat: c, size: n)!)
            let small = r.textureSize(c.id)
            // 先畫一張大的，這隻貓的貼圖就會是完整的，之後沿用
            r.forgetCoats(); _ = r.image(Rig(pose: pose, yaw: 0, coat: c, pixels: V2(64, 64), unitsPerPixel: 1 / 2000, ink: 0.01, border: 0.02, time: 0), coat: c, size: 64)
            let b = Same.bytes(r.image(rig, coat: c, size: n)!)
            guard small == Coat.texSize / 2, r.textureSize(c.id) == Coat.texSize else { continue }
            half += 1; most = max(most, Same.worst(a, b)); sum += Same.total(a, b); count += a.count
        } } }
        ok(half > 0 && most <= 2, "小張的花紋貼圖：比了 \(half) 張，最大差 \(most)／255，平均差 \(Double(sum) / Double(max(1, count)))")
    }

    /// 3. 睡熟的循環：每一刻放的那張跟即時畫的比
    mutating func sleeping(_ r: Renderer, _ coat: Coat) {
        let scale: CGFloat = 110, b: CGFloat = 2, n = 550, half = DesktopNap.half(scale, b)
        func live(_ t: Float, _ side: Float) -> Rig {
            var c = AnimContext(); c.time = t; c.side = side
            return Rig(pose: Anim.sleep(c), yaw: 0.4, coat: coat, pixels: V2(Float(n), Float(n)), unitsPerPixel: 1 / Float(scale * b), ink: Rig.stickerInkPt / Float(scale), border: Rig.stickerBorderPt / Float(scale), time: t)
        }
        var off: Float = 0
        for k in 0..<400 {
            let t = Double(k) * 0.0731, x = (t * 1.25 + .pi / 2) / (2 * .pi), i = Int((x - x.rounded(.down)) * Double(half * 2) + 0.5) % (half * 2), j = i < half ? i : half * 2 - i
            let a = Float((DesktopNap.angle(j, half) + 2 * .pi) / 1.25)
            off = max(off, live(Float(t), 1).shift(from: live(a, 1)) * Float(scale * b))
        }
        ok(off <= 0.25, "睡熟的循環：放的那張跟當下該有的樣子最多差 \(off) 像素")
        // 大腦在睡著時真的只有呼吸在動
        let brain = Brain(); brain.scale = Float(scale); var f = InputFrame(), worst: Float = 0, naps = 0, zzz = 0.0; f.pointer = CGPoint(x: 400, y: 400); f.dt = 1 / 30
        for _ in 0..<30 * 70 {
            f.time += 1 / 30; let o = brain.update(f); guard let nap = o.nap else { continue }
            naps += 1; var c = AnimContext(); c.time = Float(nap.time); c.side = nap.side
            func rig(_ p: Pose) -> Rig { Rig(pose: p, yaw: o.yaw, coat: coat, pixels: V2(550, 550), unitsPerPixel: 1 / 220, ink: 0.01, border: 0.02, time: 0) }
            worst = max(worst, rig(o.pose).shift(from: rig(Anim.sleep(c))) * Float(scale * b))
            if let e = o.effects.first, o.effects.count == 1, e.kind == .zzz { zzz = max(zzz, abs(Double(e.t) - nap.puff)) } else { zzz = 99 }
        }
        ok(naps > 600 && worst < 0.01, "大腦說睡熟的 \(naps) 格，姿勢跟只有呼吸的睡姿差 \(worst) 像素")
        ok(zzz < 0.001, "睡熟時的特效只有 Zzz，時間差 \(zzz) 秒")
        func puff(_ t: Float) -> [UInt8] { let c = DesktopWindow.canvas(600, 600, nil)!; c.scaleBy(x: 2, y: 2); c.translateBy(x: 60, y: 60); Effects.draw([Effect(kind: .zzz, t: t)], in: c, head: .zero, scale: 110, top: 0); return Same.bytes(c.makeImage()!) }
        let same = (0..<12).map { Same.worst(puff(2.75 + Float($0) * 0.07), puff(2.75 + Float($0) * 0.07 + 0.9 * 7)) }.max()!
        ok(same <= 2, "Zzz 每 0.9 秒一輪都一樣：最大差 \(same)／255")
    }

    /// 循環的圖層整個畫出來，要跟即時畫的貓加 Zzz 疊在一樣的地方。圖層停在第一張：吐完氣、Zzz 剛要冒出下一個
    mutating func overlay(_ r: Renderer, _ coat: Coat) {
        let scale: CGFloat = 110, b: CGFloat = 2, canvas = CGRect(x: 47, y: 47, width: 275, height: 275), side = 369, nap = DesktopNap(), head = CGPoint(x: 210, y: 150)
        func rig(_ t: Float) -> Rig {
            var c = AnimContext(); c.time = t; c.side = 1
            return Rig(pose: Anim.sleep(c), yaw: 0.4, coat: coat, pixels: V2(550, 550), unitsPerPixel: 1 / 220, ink: Rig.stickerInkPt / 110, border: Rig.stickerBorderPt / 110, time: 0)
        }
        func page(_ rect: CGRect, _ f: (CGContext) -> Void) -> CGImage { let c = DesktopWindow.canvas(Int(rect.width * b), Int(rect.height * b), nil)!; c.scaleBy(x: b, y: b); c.translateBy(x: -rect.minX, y: -rect.minY); f(c); return c.makeImage()! }
        let top = CGFloat(rig(0).earTop) * scale
        let box = Effects.box([Effect(kind: .zzz, t: 0)], head: head, scale: scale, top: top)!, all = CGRect(x: 0, y: 0, width: side, height: side)
        let key = DesktopNap.Key(style: coat.style, scale: scale, backing: b, yaw: 0.4, side: 1, effects: true, space: nil)
        var turns = 0
        while !nap.prepare(key, cat: { r.image(rig($0), coat: coat, size: 550) }, zzz: { t in (page(box) { Effects.draw([Effect(kind: .zzz, t: t)], in: $0, head: head, scale: scale, top: top) }, box) }), turns < 200 { turns += 1 }
        nap.play(time: 0, puffTime: 0, canvas: canvas, side: CGFloat(side))
        let looped = page(all) { nap.layer.render(in: $0) }
        let live = page(all) { c in
            c.interpolationQuality = .none; c.draw(r.image(rig(Float((-Double.pi / 2 + 2 * .pi) / 1.25)), coat: coat, size: 550)!, in: canvas)
            Effects.draw([Effect(kind: .zzz, t: 2.7)], in: c, head: head, scale: scale, top: top)
        }
        let d = Same.worst(Same.bytes(looped), Same.bytes(live)); ok(d <= 3, "循環的圖層跟即時畫的疊起來：最大差 \(d)／255（準備了 \(nap.drawn) 張）")
        nap.drop(); ok(nap.layer.isHidden && !nap.playing, "醒來時循環的圖層收起來")
    }

    /// 4. 差不到四分之一像素就不重畫：圖的差別不能比整張移四分之一像素還大
    mutating func skipping(_ r: Renderer, _ coat: Coat) {
        let up = Float(1) / 220
        func draw(_ o: CatFrame, _ dx: Float = 0) -> (Rig, [UInt8]) {
            var g = Rig(pose: o.pose, yaw: o.yaw, coat: coat, pixels: V2(550, 550), unitsPerPixel: up, ink: Rig.stickerInkPt / 110, border: Rig.stickerBorderPt / 110, time: 0); let plain = g
            g.uniforms[1].z += dx * up; return (plain, Same.bytes(r.image(g, coat: coat, size: 550)!))
        }
        let brain = Brain(); brain.scale = 110; var f = InputFrame(); f.dt = 1 / 60; f.pointer = CGPoint(x: 400, y: 400)
        var kept: (Rig, [UInt8], Int)?, ratio = 0.0, pairs = 0, frames = 0, drawn = 0
        for k in 0..<60 * 24 {
            f.time += 1 / 60; let o = brain.update(f); guard k > 30 else { kept = nil; continue }
            frames += 1; let g = Rig(pose: o.pose, yaw: o.yaw, coat: coat, pixels: V2(550, 550), unitsPerPixel: up, ink: Rig.stickerInkPt / 110, border: Rig.stickerBorderPt / 110, time: 0)
            guard let was = kept, g.shift(from: was.0) * 220 < 0.25 else {
                let a = draw(o); kept = (a.0, a.1, Same.total(a.1, draw(o, 0.25).1)); drawn += 1; continue
            }
            if k % 7 == 0 { pairs += 1; ratio = max(ratio, Double(Same.total(draw(o).1, was.1)) / Double(was.2)) }
        }
        ok(pairs > 40 && ratio <= 1, "省略的重畫：\(frames) 格只畫 \(drawn) 張，抽 \(pairs) 格比，差別最多是移四分之一像素的 \(String(format: "%.2f", ratio)) 倍")
    }

    /// 系統實際把視窗放在哪（左下角為原點）
    static func placed() -> [CGRect] {
        let h = CGDisplayBounds(CGMainDisplayID()).height, l = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
        return l.filter { $0[kCGWindowOwnerPID as String] as? Int32 == getpid() }.compactMap { ($0[kCGWindowBounds as String]).flatMap { CGRect(dictionaryRepresentation: $0 as! CFDictionary) } }
            .map { CGRect(x: $0.minX, y: h - $0.maxY, width: $0.width, height: $0.height) }.sorted { $0.width < $1.width }
    }
    /// 螢幕鎖住或睡著時貓會收起來，桌面上的檢查都不算
    static func locked() -> Bool { CGDisplayIsAsleep(CGMainDisplayID()) != 0 || (CGSessionCopyCurrentDictionary() as? [String: Any])?["CGSSessionScreenIsLocked"] as? Bool == true }
    static func watchLock() { Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { _ in if locked() { print("螢幕鎖住了，這次不算，解鎖後再跑"); exit(3) } }.fire() }
    static func finish(_ s: Same) -> Never { print(s.bad == 0 ? "都一樣" : "\(s.bad) 項不一樣"); exit(s.bad == 0 ? 0 : 1) }

    /// 5. 真的在桌面上跑：視窗要在滑鼠那裡、停下來要對準、睡熟後滑鼠一動要馬上回來
    static func desktop(_ start: Same, _ coat: Coat) throws -> Never {
        var s = start; let app = NSApplication.shared; app.setActivationPolicy(.accessory); watchLock()
        let brain = Brain(), d = Desktop(renderer: try Renderer(), brain: brain); brain.scale = 110; d.coat = coat; d.effectsEnabled = true; d.pointerOnly = true
        let m = NSScreen.main!.frame, t0 = CACurrentMediaTime(); var still: CGPoint?, trail: [(Double, CGPoint)] = []
        d.readPointer = {
            let t = CACurrentMediaTime(), a = (t - t0) * 3, p = still ?? CGPoint(x: m.midX + cos(a) * 330, y: m.midY + sin(a * 1.3) * 160)
            trail.append((t, p)); if trail.count > 60 { trail.removeFirst(20) }; return p
        }
        d.start()
        func at(_ t: Double, _ f: @escaping () -> Void) { DispatchQueue.main.asyncAfter(deadline: .now() + t) { f() } }
        /// 標記視窗的中心離最近讀到的滑鼠位置多遠。系統的紀錄會慢一兩格，所以跟最近 0.05 秒內的比
        func gap(_ within: Double) -> CGFloat {
            guard let w = placed().first else { return 999 }
            let c = CGPoint(x: w.midX - 0.5, y: w.midY - 0.5), now = CACurrentMediaTime()
            return trail.filter { now - $0.0 < within }.map { max(abs($0.1.x - c.x), abs($0.1.y - c.y)) }.min() ?? 999
        }
        var far: CGFloat = 0; for k in 0..<60 { at(1 + Double(k) * 0.05) { far = max(far, gap(0.06)) } }
        at(4.1) { s.ok(far <= 1.5, "移動時標記視窗離滑鼠最多 \(far) pt（視窗只能停在整數，最多差 1）"); still = CGPoint(x: m.midX + 100.5, y: m.midY + 40.5) }
        at(5.2) { s.ok(gap(0.2) <= 1, "停下來後標記視窗對準滑鼠，差 \(gap(0.2)) pt") }
        var before = 0; at(16) { s.ok(!d.idle, "坐著時跟著螢幕更新") }; at(26) { s.ok(d.idle, "趴著時改成每秒看 30 次") }
        at(38) { s.ok(d.nap.playing, "睡熟後換成循環播放"); before = d.draws }
        at(39) { for w in app.windows.compactMap({ $0 as? DesktopWindow }) { nudge(w, 150) } }
        at(40) {
            let off = app.windows.compactMap { $0 as? DesktopWindow }.compactMap { w in real(w).map { hypot($0.x - w.rect.minX, $0.y - w.rect.minY) } }.max() ?? 999
            s.ok(off <= 1.5 && d.nap.playing, "睡熟時系統把視窗移走會自己回來，差 \(off) pt")
        }
        at(41) {
            s.ok(d.draws == before, "循環播放時沒有重畫（多畫 \(d.draws - before) 張）")
            let t = CACurrentMediaTime(); still = CGPoint(x: still!.x + 30, y: still!.y)
            func wait() {
                if !d.nap.playing, d.draws > before { s.ok(CACurrentMediaTime() - t < 0.06, String(format: "滑鼠一動 %.0f ms 後就回到即時畫的貓", (CACurrentMediaTime() - t) * 1000)); return }
                if CACurrentMediaTime() - t > 1 { s.ok(false, "滑鼠動了 1 秒還沒醒"); return }
                at(0.002, wait)
            }
            wait()
        }
        at(42.5) { d.stop() }; at(43) { s.ok(placed().isEmpty && d.nap.layer.isHidden, "停止後視窗都收起來"); finish(s) }
        app.run(); exit(1)
    }

    // MARK: 兩個螢幕的交界

    /// 視窗實際在哪（問系統），跟程式要它在哪比
    static func real(_ w: DesktopWindow) -> CGPoint? {
        guard let l = CGWindowListCopyWindowInfo(.optionIncludingWindow, CGWindowID(w.windowNumber)) as? [[String: Any]], let e = l.first,
              let b = CGRect(dictionaryRepresentation: e[kCGWindowBounds as String] as! CFDictionary) else { return nil }
        return CGPoint(x: b.minX, y: CGDisplayBounds(CGMainDisplayID()).height - b.maxY)
    }
    /// 假裝系統把視窗移走
    static func nudge(_ w: DesktopWindow, _ dx: CGFloat) {
        typealias C = @convention(c) () -> Int32; typealias M = @convention(c) (Int32, Int32, UnsafePointer<CGPoint>) -> Int32
        let h = UnsafeMutableRawPointer(bitPattern: -2)
        guard let c = dlsym(h, "CGSMainConnectionID"), let m = dlsym(h, "CGSMoveWindow"), let p = real(w) else { return }
        var q = CGPoint(x: p.x + dx, y: CGDisplayBounds(CGMainDisplayID()).height - p.y - w.frame.height)
        _ = unsafeBitCast(m, to: M.self)(unsafeBitCast(c, to: C.self)(), Int32(w.windowNumber), &q)
    }
    /// 兩個螢幕碰在一起的地方：交界上的一點，和指向第二個螢幕的方向
    static func border() -> (CGPoint, CGVector, NSScreen, NSScreen)? {
        for a in NSScreen.screens { for b in NSScreen.screens where a != b {
            let p = a.frame, q = b.frame
            let y0 = max(p.minY, q.minY), y1 = min(p.maxY, q.maxY), x0 = max(p.minX, q.minX), x1 = min(p.maxX, q.maxX)
            if abs(p.maxX - q.minX) < 1, y1 - y0 > 300 { return (CGPoint(x: p.maxX, y: y0 + (y1 - y0) * 0.8), CGVector(dx: 1, dy: 0), a, b) }
            if abs(p.maxY - q.minY) < 1, x1 - x0 > 300 { return (CGPoint(x: x0 + (x1 - x0) * 0.5, y: p.maxY), CGVector(dx: 0, dy: 1), a, b) }
        } }
        return nil
    }
    static func border(_ start: Same, _ coat: Coat) throws -> Never {
        var s = start; let app = NSApplication.shared; app.setActivationPolicy(.accessory); watchLock()
        guard let (mid, dir, one, two) = border() else { print("只有一個螢幕，沒有交界可以測"); exit(2) }
        let r = try Renderer(), brain = Brain(), d = Desktop(renderer: r, brain: brain); brain.scale = 110; d.coat = coat; d.effectsEnabled = true; d.pointerOnly = true
        func point(_ k: CGFloat) -> CGPoint { CGPoint(x: mid.x + dir.dx * k, y: mid.y + dir.dy * k) }
        var k: CGFloat = -500, from: CGFloat = -500, to: CGFloat = -500, t0 = 0.0, took = 1.0
        d.readPointer = { let u = min(1, max(0, (CACurrentMediaTime() - t0) / took)); k = from + (to - from) * CGFloat(u); return point(k) }
        func go(_ x: CGFloat, _ secs: Double) { from = k; to = x; t0 = CACurrentMediaTime(); took = secs }
        d.start()
        let all = app.windows.compactMap { $0 as? DesktopWindow }, cat = all.max { $0.frame.width < $1.frame.width }!, mark = all.min { $0.frame.width < $1.frame.width }!
        func at(_ t: Double, _ f: @escaping () -> Void) { DispatchQueue.main.asyncAfter(deadline: .now() + t) { f() } }
        var want: [ObjectIdentifier: [CGPoint]] = [:], off: CGFloat = 0
        /// 系統的紀錄會慢一兩格，跟最近幾次要的位置比，取最近的
        func look(_ keep: Int) {
            for w in [cat, mark] {
                let id = ObjectIdentifier(w); want[id] = Array((want[id] ?? []).suffix(keep - 1)) + [w.rect.origin]
                if let p = real(w) { off = max(off, want[id]!.map { hypot($0.x - p.x, $0.y - p.y) }.min()!) }
            }
        }
        var t = 0.8
        // 來回慢慢走過去，路上每 8 毫秒看一次
        for x in [500, -500] as [CGFloat] {
            at(t) { want = [:]; off = 0; go(x, 1.6) }
            for i in 1...240 { at(t + Double(i) * 0.008) { look(8) } }
            at(t + 2) { s.ok(off <= 1.5, "走過交界時（到 \(Int(x))）視窗離該在的位置最多 \(off) pt") }
            // 完全到另一邊之後，倍率和更新率要跟那個螢幕一樣
            var n = 0; at(t + 2.05) { n = d.steps }
            at(t + 2.55) {
                let on = x > 0 ? two : one, hz = Double(d.steps - n) / 0.5
                s.ok(cat.backingScaleFactor == on.backingScaleFactor && mark.backingScaleFactor == on.backingScaleFactor, "整隻到另一邊後倍率是 \(cat.backingScaleFactor)、\(mark.backingScaleFactor)，螢幕是 \(on.backingScaleFactor)")
                s.ok(hz > Double(on.maximumFramesPerSecond) * 0.8, "更新 \(Int(hz)) 次/秒，螢幕是 \(on.maximumFramesPerSecond)")
            }
            t += 2.6
        }
        // 停在交界附近：不能自己跳，也不能停在錯的地方
        var worst: CGFloat = 0, wrong: [String] = []
        for side in [500, -500] as [CGFloat] { for x in [120, 89, 40, 5, -30, -80, -160] as [CGFloat] {
            at(t) { k = side; go(x, 0.25) }
            at(t + 0.9) { want = [:]; off = 0 }
            for i in 0..<40 { at(t + 0.9 + Double(i) * 0.01) { look(2) } }
            at(t + 1.32) { worst = max(worst, off); if off > 1.5 { wrong.append("\(side > 0 ? "右" : "左")\(Int(x))") } }
            t += 1.34
        } }
        at(t) { s.ok(wrong.isEmpty, "停在交界附近 14 種位置，視窗離該在的位置最多 \(worst) pt \(wrong.joined(separator: " "))"); want = [:]; off = 0; nudge(cat, 150); nudge(mark, -150) }
        at(t + 0.5) { look(1); s.ok(off <= 1.5, "系統把視窗移走後會自己回來，差 \(off) pt（移走 \(cat.strays + mark.strays) 次）")
            NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: nil) }
        at(t + 1.2) { want = [:]; off = 0; look(1); s.ok(off <= 1.5 && cat.isVisible && mark.isVisible, "螢幕設定改變、重新開始後位置正確，差 \(off) pt")
            // 放大的貓在倍率低的螢幕上就要備好大張的花紋，走到倍率高的螢幕才不會頓一下
            brain.scale = 174; go(one.backingScaleFactor < two.backingScaleFactor ? -500 : 500, 0.2) }
        at(t + 2) { let top = max(one.backingScaleFactor, two.backingScaleFactor)
            s.ok(top < 2 || r.textureSize(coat.id) == Coat.texSize, "大小 200% 在倍率 \(cat.backingScaleFactor) 的螢幕上，花紋已經是大張的（\(r.textureSize(coat.id))）"); d.stop(); finish(s) }
        app.run(); exit(1)
    }
}
