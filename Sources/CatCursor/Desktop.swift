import AppKit
import QuartzCore

/// 桌面層：藏系統游標、讀滑鼠、把貓畫在最上層的透明視窗。
final class Desktop: NSObject {
    private let renderer: Renderer, brain: Brain
    var coat: Coat? { didSet { redraw = true } }
    var markerStyle: MarkerStyle = .laser { didSet { if markerStyle != oldValue { showOrHideCursor() } } }
    var effectsEnabled = true { didSet { redraw = true } }
    /// 截圖、錄影、分享畫面時拍不到貓
    var hiddenFromCapture = false { didSet { if hiddenFromCapture != oldValue { share() } } }
    private(set) var running = false

    /// 滑鼠位置的來源；測試時可換成模擬路徑，不必真的移動滑鼠
    var readPointer: () -> CGPoint = { NSEvent.mouseLocation }
    /// 測試用：只看 readPointer，不理真的滑鼠的按鍵和滾輪，使用者剛好在用電腦也不會影響結果
    var pointerOnly = false
    /// 現在是否不該顯示（鎖定、睡眠、切到別的使用者）；測試時可換掉
    var isBlocked: () -> Bool = Desktop.sessionBlocked
    /// 正在全螢幕看影片：貓收起來，換回系統游標
    var isWatching: (CGPoint) -> Bool = DesktopVideo.playing
    /// 貓被系統的畫面藏起來或蓋住：換回系統游標，貓照樣跟著
    var isCovered: (Int, CGPoint) -> Bool = DesktopCover.covered
    private var covered = false
    /// 滑鼠在這裡時貓先讓開，只留游標（控制面板畫花紋時，貓會擋住要畫的地方）
    var aside: (CGPoint) -> Bool = { _ in false }
    private(set) var away = false
    let cursor = DesktopCursor()
    /// 只在游標藏著的時候監看
    private let watchdog = DesktopGuard()
    private(set) var steps = 0, draws = 0, idle = false, suspended = true

    private var catWindow: DesktopWindow!, markerWindow: DesktopWindow!
    private let metal = CAMetalLayer(), effectLayer = CALayer(), markerLayer = CALayer()
    let nap = DesktopNap()
    /// 遠端控制時系統游標要看得到，貓照樣跟著
    private(set) lazy var remote = DesktopRemote { [weak self] in self?.showOrHideCursor() }
    private lazy var volume = DesktopVolume { [weak self] in self?.volumeChanged = true }

    private var link: CADisplayLink?, idleTimer: Timer?, housekeeping: Timer?
    private var monitors: [Any] = [], observers: [(NotificationCenter, NSObjectProtocol)] = []
    private var lastTime = 0.0, lastDraw = 0.0, lastActive = 0.0, lastEnforce = 0.0, epoch = 0.0
    private var lastPointer = CGPoint.zero, redraw = true, screensaver = false

    init(renderer: Renderer, brain: Brain) { self.renderer = renderer; self.brain = brain; super.init() }

    // MARK: 開始與停止

    /// 開始取代滑鼠指標；stop() 必須把系統游標還原
    func start() {
        guard !running else { return }
        running = true
        if catWindow == nil { buildWindows() }
        volume.start(); watchInput(); watchSystem()
        let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in self?.check() }
        t.tolerance = 0.1; RunLoop.main.add(t, forMode: .common); housekeeping = t
        check()
    }
    func stop() {
        guard running else { return }
        running = false
        suspend(); housekeeping?.invalidate(); housekeeping = nil
        volume.stop(); remote.stop(); monitors.forEach { NSEvent.removeMonitor($0) }; monitors = []
        observers.forEach { $0.0.removeObserver($0.1) }; observers = []
    }

    private func buildWindows() {
        catWindow = DesktopWindow(above: 0); markerWindow = DesktopWindow(above: 1)
        share()
        metal.device = renderer.device; metal.pixelFormat = .bgra8Unorm; metal.isOpaque = false
        metal.colorspace = CGColorSpace(name: CGColorSpace.sRGB)   // 廣色域螢幕上毛色才不會過飽和
        for (w, l) in [(catWindow!, metal as CALayer), (catWindow!, effectLayer), (catWindow!, nap.layer), (markerWindow!, markerLayer)] { w.contentView!.layer!.addSublayer(l) }
    }

    private func share() { for w in [catWindow, markerWindow] { w?.sharingType = hiddenFromCapture ? .none : .readOnly } }

    // MARK: 系統狀態：鎖定、睡眠、切換使用者、螢幕保護時收起來並還原游標

    private func watchSystem() {
        let ws = NSWorkspace.shared.notificationCenter, dn = DistributedNotificationCenter.default(), nc = NotificationCenter.default
        func on(_ c: NotificationCenter, _ n: String, _ f: @escaping (Desktop) -> Void) {
            observers.append((c, c.addObserver(forName: Notification.Name(n), object: nil, queue: .main) { [weak self] _ in if let s = self, s.running { f(s) } }))
        }
        let re: (Desktop) -> Void = { $0.check() }
        for n in [NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification, NSWorkspace.didWakeNotification,
                  NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.sessionDidBecomeActiveNotification] { on(ws, n.rawValue, re) }
        on(dn, "com.apple.screenIsLocked", re); on(dn, "com.apple.screenIsUnlocked", re)
        on(dn, "com.apple.screensaver.didstart") { $0.screensaver = true; $0.check() }
        on(dn, "com.apple.screensaver.didstop") { $0.screensaver = false; $0.check() }
        on(ws, NSWorkspace.activeSpaceDidChangeNotification.rawValue) { if !$0.suspended { $0.front() } }
        on(nc, NSApplication.didChangeScreenParametersNotification.rawValue) { s in
            guard !s.suspended else { return s.check() }
            s.suspend(); s.check()   // 解析度、更新率都可能變了，整個重來
        }
    }
    /// 每 0.5 秒一次：直接問系統現在的狀態，漏收通知也會自己恢復
    private func check() {
        guard running else { return }
        // 螢幕保護結束的通知若漏掉，滑鼠一動就當作結束
        if screensaver, suspended, readPointer() != lastPointer { screensaver = false }
        remote.look(now: CACurrentMediaTime())
        if isBlocked() || screensaver || isWatching(readPointer()) { suspend(); return }
        // 剛放上去的視窗，系統要過一下才查得到，下一次再看有沒有被蓋住
        if suspended { resume() } else { look() }
        cursor.enforce()
    }
    private func look() {
        let now = isCovered(markerWindow.windowNumber, readPointer())
        if now != covered { covered = now; showOrHideCursor() }
    }
    private static func sessionBlocked() -> Bool {
        if NSScreen.screens.isEmpty || CGDisplayIsAsleep(CGMainDisplayID()) != 0 { return true }
        guard let d = CGSessionCopyCurrentDictionary() as? [String: Any] else { return false }
        return d["CGSSessionScreenIsLocked"] as? Bool == true || d["kCGSSessionOnConsoleKey"] as? Bool == false
    }
    private func front() { if !away { catWindow.orderFrontRegardless() }; markerWindow.orderFrontRegardless() }

    private func resume() {
        guard suspended else { return }
        suspended = false; redraw = true
        let now = CACurrentMediaTime()
        if epoch == 0 { epoch = now }
        lastTime = now; lastActive = now; markerKey = nil; catWindow.forget(); markerWindow.forget()
        sharpest = NSScreen.screens.map(\.backingScaleFactor).max() ?? 1
        resetCounters(); step(now, period: 1 / 60)   // 先把貓放到定位再藏游標，中間不會兩個都看不到
        front(); showOrHideCursor(); watchdog.start(); wake()
    }
    private func showOrHideCursor() { if suspended || remote.active || covered || markerStyle == .arrow { cursor.show() } else { cursor.hide() } }
    private func suspend() {
        guard !suspended else { return }
        suspended = true; covered = false
        link?.invalidate(); link = nil; idleTimer?.invalidate(); idleTimer = nil; idle = false
        nap.drop(); metal.isHidden = false
        cursor.show(); watchdog.stop(); lastPointer = readPointer()
        catWindow.orderOut(nil); markerWindow.orderOut(nil)
    }

    // MARK: 更新節奏：有動靜時跟螢幕更新率，沒動靜時約 30Hz 輪詢、15fps 重繪

    private func wake() {
        idle = false; idleTimer?.invalidate(); idleTimer = nil
        if link == nil {
            // 用標記視窗的時鐘：它永遠在滑鼠所在的螢幕上
            link = markerWindow.displayLink(target: self, selector: #selector(onLink)); link?.add(to: .main, forMode: .common)
        }
        link?.isPaused = false
    }
    private func rest() {
        idle = true; link?.isPaused = true
        catWindow.settle(); markerWindow.settle()
        let t = Timer(timeInterval: 1 / 30, repeats: true) { [weak self] _ in self?.step(CACurrentMediaTime(), period: 1 / 30) }
        t.tolerance = 0.006; RunLoop.main.add(t, forMode: .common); idleTimer = t
    }
    @objc private func onLink(_ l: CADisplayLink) { step(l.timestamp, period: l.targetTimestamp - l.timestamp) }

    private func step(_ now: Double, period: Double) {
        steps += 1
        cursor.update(now: now)
        // 切換 app 時系統偶爾會把游標叫出來，查一次幾乎不花時間，所以比 check() 更常看
        if now - lastEnforce > 0.1 { lastEnforce = now; cursor.enforce() }
        var i = InputFrame()
        i.time = now - epoch
        // 上限 0.1 秒：睡眠喚醒或卡頓之後不會一口氣衝過去
        i.dt = Float(min(0.1, max(0.001, now - lastTime))); lastTime = max(now, lastTime)
        i.busy = cursor.kind == .busy
        let touched = gather(&i)
        let off = aside(i.pointer)
        if off { i.left = false; i.right = false; i.middle = false; i.scroll = 0 }
        if off != away { away = off; redraw = true; if off { catWindow.orderOut(nil) } else if !suspended { front() } }
        let f = brain.update(i)
        if touched || f.active { lastActive = now }

        CATransaction.begin(); CATransaction.setDisableActions(true)
        if layoutChanged() { redraw = true }
        // 貓最多約 60fps（120Hz 每兩格一次），位置跟畫面同一格更新；閒置時每兩次輪詢畫一次
        let every = idle ? 2 : max(1, (1 / 60 / max(period, 0.001)).rounded())
        // 睡熟時畫面是系統在播，只要還在睡、設定也沒改，就不用算
        let asleep = nap.playing && f.nap != nil && !redraw && !away
        if !asleep, redraw || now - lastDraw >= (every - 0.5) * period {
            lastDraw = now; if redraw { shown = nil; redraw = false }
            let c = Rig.canvasCenter
            catWindow.place(center: CGPoint(x: f.root.x + CGFloat(c.x) * scale, y: f.root.y + CGFloat(c.y) * scale), side: catSide)
            if !away, !loop(f, now) { metal.isHidden = false; drawCat(f, now) }
        }
        drawMarker(f, at: i.pointer)
        CATransaction.commit()

        if idle { if lastActive == now { wake() } } else if now - lastActive > 0.25, link != nil { rest() }
    }

    // MARK: 滑鼠輸入（位置與按鍵用輪詢，滾輪用事件監聽；都不需要權限）

    private var clicks: [UInt32] = [0, 0, 0], wheel: UInt32 = 0
    /// 拖著東西時，來源的 app 會把它放上這個剪貼簿。只看次數有沒有變，不讀內容
    private let dragboard = NSPasteboard(name: .drag)
    private var dragCount: Int?, delicate = false
    /// 按下時看得出來會擋住嗎。不是一般箭頭：手指（網頁的進度條）、文字、十字、縮放；自己的面板則是滑桿和轉貓
    static func delicate(_ k: DesktopCursor.Kind, own: Bool) -> Bool { own || k == .hand || k == .image }
    /// 這一點上面是不是自己的視窗，例如控制面板。貓和標記點不到，不算
    static func ownWindow(at p: CGPoint) -> Bool {
        NSApp.window(withWindowNumber: NSWindow.windowNumber(at: p, belowWindowWithWindowNumber: 0)).map { !($0 is DesktopWindow) } ?? false
    }
    private var scrolled: Float = 0, wheelMonitored = false, wheelMissed: UInt32 = 0, volumeChanged = false
    private static let downs: [CGEventType] = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
    private static func count(_ t: CGEventType) -> UInt32 { CGEventSource.counterForEventType(.combinedSessionState, eventType: t) }

    private func resetCounters() {
        clicks = Self.downs.map(Self.count); wheel = Self.count(.scrollWheel); scrolled = 0; volumeChanged = false; lastPointer = readPointer()
    }
    private func watchInput() {
        let take: (NSEvent) -> Void = { [weak self] e in
            guard let s = self else { return }
            s.wheelMonitored = true; s.scrolled += Float(e.scrollingDeltaY) * (e.hasPreciseScrollingDeltas ? 1 : 10)
        }
        if let m = NSEvent.addGlobalMonitorForEvents(matching: .scrollWheel, handler: take) { monitors.append(m) }
        // 在自己的控制面板上滾動時，全域監聽收不到
        if let m = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel, handler: { take($0); return $0 }) { monitors.append(m) }
    }
    /// 填好輸入，回傳使用者有沒有動作
    private func gather(_ i: inout InputFrame) -> Bool {
        i.pointer = readPointer()
        let held = NSEvent.pressedMouseButtons
        // Fork: unrolled, no [Bool] allocation on every step (30-120Hz)
        i.left = pressed(0, held); i.right = pressed(1, held); i.middle = pressed(2, held)
        if i.left {
            let n = dragboard.changeCount
            if dragCount == nil { dragCount = n; delicate = Self.delicate(cursor.kind, own: Self.ownWindow(at: i.pointer)) }
            i.carrying = delicate || n != dragCount
        } else { dragCount = nil }
        let w = Self.count(.scrollWheel), n = w &- wheel; wheel = w
        if scrolled != 0 { i.scroll = scrolled; scrolled = 0 } else if n > 0, !wheelMonitored {
            // 監聽收不到時的備援：只知道有在滾，不知道方向，給正值
            wheelMissed += n; if wheelMissed > 3 { i.scroll = Float(min(n, 10)) * 6 }
        }
        i.volumeChanged = volumeChanged; volumeChanged = false
        let moved = i.pointer != lastPointer; lastPointer = i.pointer
        if pointerOnly { i.left = false; i.right = false; i.middle = false; i.scroll = 0; i.volumeChanged = false; i.carrying = false; return moved }
        return moved || i.left || i.right || i.middle || i.scroll != 0 || i.volumeChanged
    }
    private func pressed(_ b: Int, _ held: Int) -> Bool {
        // 次數有增加但現在沒按著：點得太快，補一幀，才不會漏掉
        let c = Self.count(Self.downs[b]), down = held & (1 << b) != 0 || c != clicks[b]
        clicks[b] = c; return down
    }

    // MARK: 貓

    private var scale: CGFloat = 0, backing: CGFloat = 0, catSide: CGFloat = 0
    /// 所有螢幕裡最高的倍率
    private var sharpest: CGFloat = 1
    /// 畫面上現在那一張的骨架，nil 表示一定要重畫
    private var shown: Rig?

    /// 貓的大小或螢幕倍率變了就重新排圖層
    private func layoutChanged() -> Bool {
        let s = CGFloat(max(8, brain.scale)), b = catWindow.backingScaleFactor
        guard s != scale || b != backing else { return false }
        scale = s; backing = b
        // 貓的畫布外再留一圈給特效
        let canvas = (CGFloat(Rig.canvasSpan) * s).rounded(.up), pad = (Effects.margin * s).rounded(.up)
        catSide = canvas + pad * 2
        metal.contentsScale = b; metal.frame = CGRect(x: pad, y: pad, width: canvas, height: canvas)
        metal.drawableSize = CGSize(width: canvas * b, height: canvas * b)
        effectLayer.contentsScale = b
        return true
    }
    private func rig(_ pose: Pose, _ yaw: Float, _ coat: Coat, _ time: Float) -> Rig {
        let px = Float(metal.drawableSize.width), s = Float(scale)
        return Rig(pose: pose, yaw: yaw, coat: coat, pixels: V2(px, px), unitsPerPixel: 1 / (s * Float(backing)), ink: Rig.stickerInkPt / s, border: Rig.stickerBorderPt / s, time: time)
    }
    /// 特效的圖和它在圖層裡的位置
    private func effectImage(_ fx: [Effect], _ rig: Rig) -> (CGImage, CGRect)? {
        let c = CGPoint(x: CGFloat(Rig.canvasCenter.x) * scale, y: CGFloat(Rig.canvasCenter.y) * scale), half = catSide / 2
        let head = CGPoint(x: CGFloat(rig.headScreen.x) * scale, y: CGFloat(rig.headScreen.y) * scale), all = CGRect(x: 0, y: 0, width: catSide, height: catSide)
        let r = Effects.box(fx, head: head, scale: scale, top: CGFloat(rig.earTop) * scale).map { $0.offsetBy(dx: half - c.x, dy: half - c.y).integral.intersection(all) } ?? all
        guard !r.isEmpty, let im = catWindow.bitmap(r.offsetBy(dx: -half, dy: -half), { g in
            g.translateBy(x: -c.x, y: -c.y)   // 原點移到腳底
            Effects.draw(fx, in: g, head: head, scale: scale, top: CGFloat(rig.earTop) * scale)
        }) else { return nil }
        return (im, r)
    }
    /// 睡熟了就換成先畫好的循環。回傳 true 表示這一幀不用畫
    private func loop(_ f: CatFrame, _ now: Double) -> Bool {
        guard let n = f.nap, let coat, NSScreen.screens.contains(where: { $0.frame.intersects(catWindow.rect) }) else { nap.drop(); return false }
        let key = DesktopNap.Key(style: coat.style, scale: scale, backing: backing, yaw: f.yaw, side: n.side, effects: effectsEnabled, space: catWindow.space)
        func asleep(_ t: Float) -> Rig { var c = AnimContext(); c.time = t; c.side = n.side; return rig(Anim.sleep(c), f.yaw, coat, 0) }
        guard nap.prepare(key, cat: { renderer.image(asleep($0), coat: coat, size: Int(metal.drawableSize.width)) },
                          zzz: { effectImage([Effect(kind: .zzz, t: $0)], asleep(0)) }) else { return false }
        if !nap.playing { effectLayer.contents = nil; shown = nil; metal.isHidden = true; nap.play(time: n.time, puffTime: n.puff, canvas: metal.frame, side: catSide) }
        return true
    }
    private func drawCat(_ f: CatFrame, _ now: Double) {
        // 整個在螢幕外就不畫，免得等不到畫布卡住
        guard let coat = coat, NSScreen.screens.contains(where: { $0.frame.intersects(catWindow.rect) }) else { return }
        let rig = rig(f.pose, f.yaw, coat, Float((now - epoch).truncatingRemainder(dividingBy: 600)))
        // 跟畫面上那一張差不到四分之一像素就不用重畫，看不出來。會動的特效在另一層，照樣更新
        if f.pose.dizzy > 0 || shown.map({ rig.shift(from: $0) * Float(scale * backing) >= 0.25 }) ?? true {
            draws += 1; shown = rig; renderer.draw(rig, coat: coat, layer: metal, headroom: Float(max(1, sharpest / backing)))
        }

        let fx = effectsEnabled ? f.effects : []
        if let (im, r) = fx.isEmpty ? nil : effectImage(fx, rig) { effectLayer.frame = r; effectLayer.contents = im } else if effectLayer.contents != nil { effectLayer.contents = nil }
    }

    // MARK: 點擊點標記

    private struct MarkerKey: Equatable { var style: MarkerStyle, yarn: String?, angle: Int, yaw: Int, age: Int, cursor: Int, ringed: Bool, scale: CGFloat, backing: CGFloat }
    private var markerKey: MarkerKey?, markerSide: CGFloat = Marker.size

    /// 游標是手指時標記外面加一圈。推著東西時不加，例如滑桿和影片的進度條，才不會擋住拉鈕
    static func ringed(_ k: DesktopCursor.Kind, _ m: Mode) -> Bool { k == .hand && m != .drag }
    private func drawMarker(_ f: CatFrame, at p: CGPoint) {
        let rippling = f.clickAge >= 0 && f.clickAge < Marker.rippleTime, ringed = Self.ringed(cursor.kind, f.mode)
        let key = MarkerKey(style: markerStyle, yarn: f.yarn ? (coat?.yarn ?? "#F08DB3") : nil, angle: f.yarn ? Int(f.yarnAngle * 60) : 0, yaw: f.yarn ? Int(f.yaw * 40) : 0,
                            age: rippling ? Int(f.clickAge * 240) : -1, cursor: cursor.version, ringed: ringed, scale: scale, backing: markerWindow.backingScaleFactor)
        let shape = cursor.kind == .image && markerStyle != .arrow ? cursor.image : nil, hot = cursor.hotSpot
        if key != markerKey {
            markerKey = key
            // 原本的游標圖可能比標記大，熱點也不一定在中間
            let reach = shape.map { max(hot.x, $0.size.width - hot.x, hot.y, $0.size.height - hot.y) } ?? 0
            markerSide = max(f.yarn ? Marker.ballSide(scale) : Marker.size, (reach.rounded(.up) + 1) * 2)
            markerLayer.contentsScale = key.backing; markerLayer.frame = CGRect(x: 0, y: 0, width: markerSide, height: markerSide)
            markerLayer.contents = markerWindow.bitmap(side: markerSide) { c in
                if f.yarn {
                    let y = Coat.rgb(key.yarn!)
                    Marker.draw(in: c, frame: f, style: markerStyle, yarn: CGColor(srgbRed: CGFloat(y.x), green: CGFloat(y.y), blue: CGFloat(y.z), alpha: 1), scale: scale)
                } else if shape == nil { Self.pointer(c, f, markerStyle, ringed: ringed, scale) }
                if let im = shape {   // 文字、縮放、十字等：直接畫原本的游標，才知道現在能做什麼
                    if !f.yarn, markerStyle != .none { Marker.ripple(in: c, age: f.clickAge) }
                    NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false)
                    im.draw(in: NSRect(x: -hot.x, y: hot.y - im.size.height, width: im.size.width, height: im.size.height))
                    NSGraphicsContext.restoreGraphicsState()
                }
            }
        }
        markerWindow.place(center: p, side: markerSide)
    }
    /// 一般標記；ringed 是放大並加一圈
    static func pointer(_ c: CGContext, _ f: CatFrame, _ style: MarkerStyle, ringed: Bool, _ scale: CGFloat) {
        guard ringed, style != .arrow else { return Marker.draw(in: c, frame: f, style: style, yarn: Sticker.red, scale: scale) }
        let r: CGFloat = 11, ring = CGPath(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2), transform: nil)
        Sticker.stroke(c, ring, Sticker.color(0x33292A, 0.8), 4.4); Sticker.stroke(c, ring, Sticker.white, 3.2); Sticker.stroke(c, ring, Sticker.red, 1.6)
        var still = f; still.clickAge = -1
        c.saveGState(); c.scaleBy(x: style == .laser ? 1.35 : 1, y: style == .laser ? 1.35 : 1)
        Marker.draw(in: c, frame: still, style: style, yarn: Sticker.red, scale: scale)
        c.restoreGState()
        if style != .none { Marker.ripple(in: c, age: f.clickAge) }
    }
}
