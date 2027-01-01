import AppKit
import QuartzCore

/// 睡熟之後的循環播放。呼吸約 5 秒一輪、Zzz 0.9 秒一輪，每一輪都一模一樣，
/// 所以先畫好一輪交給系統重複播，程式就不必一直重畫。滑鼠一動就收掉，回到即時畫的貓。
final class DesktopNap {
    /// 這些有一項變了，畫好的就不能用
    struct Key: Equatable { let scale: CGFloat; let backing: CGFloat; let yaw: Float; let side: Float; let effects: Bool; let space: CGColorSpace? }
    static let breath = 2 * Double.pi / 1.25, puff = 0.9   // 一輪幾秒，要跟 Anim.sleep、Effects.zzz 一致
    static let puffs = 18

    let layer = CALayer()
    private let cat = CALayer(), zzz = CALayer()
    private var key: Key?, frames: [CGImage] = [], clouds: [CGImage] = [], box = CGRect.null, puffBox = CGRect.null
    private(set) var playing = false
    /// 重播過幾次、畫過幾張（測試用）
    private(set) var plays = 0, drawn = 0

    init() { layer.isHidden = true; layer.addSublayer(cat); layer.addSublayer(zzz) }

    /// 半輪要幾張：每張之間最多差 0.2 像素，看不出是一格一格的。最多動 0.006 單位（Anim.sleep 的頭）
    static func half(_ scale: CGFloat, _ backing: CGFloat) -> Int { min(40, max(8, Int((0.006 * scale * backing * .pi / 0.2).rounded(.up)))) }
    /// 第 i 張是呼吸的哪裡（sin 的角度，從吐完氣到吸飽）
    static func angle(_ i: Int, _ half: Int) -> Double { -Double.pi / 2 + Double.pi * Double(i) / Double(half) }

    /// 每次叫就多畫一張，全部畫好回傳 true。分開畫才不會卡住游標
    func prepare(_ k: Key, cat draw: (Float) -> CGImage?, zzz puff: (Float) -> (CGImage, CGRect)?) -> Bool {
        if k != key { drop(); key = k }
        let n = Self.half(k.scale, k.backing)
        if frames.count <= n {
            // 時間只影響呼吸，換算成 sin 剛好是那個角度的時間
            guard let full = draw(Float((Self.angle(frames.count, n) + 2 * .pi) / 1.25)) else { return false }
            if box.isNull { box = Self.opaque(full).insetBy(dx: -4, dy: -4).intersection(CGRect(x: 0, y: 0, width: full.width, height: full.height)) }
            guard let c = Self.crop(full, box, k.space) else { return false }
            frames.append(c); drawn += 1; return false
        }
        if k.effects, clouds.count < Self.puffs {
            guard let (im, r) = puff(Float(Self.puff * (Double(clouds.count) / Double(Self.puffs) + 3))) else { return false }
            clouds.append(im); puffBox = r; drawn += 1; return false
        }
        return true
    }
    /// time 是貓的時鐘，puffTime 是 Zzz 出現了幾秒，接著現在的樣子往下播。canvas 是貓的畫布在圖層裡的位置
    func play(time: Double, puffTime: Double, canvas: CGRect, side: CGFloat) {
        guard let k = key, !playing else { return }
        playing = true; plays += 1; layer.frame = CGRect(x: 0, y: 0, width: side, height: side); layer.isHidden = false
        let b = k.backing, n = frames.count - 1
        cat.contentsScale = b; zzz.contentsScale = b
        cat.frame = CGRect(x: canvas.minX + box.minX / b, y: canvas.maxY - box.maxY / b, width: box.width / b, height: box.height / b)
        // 吸氣 0…n，吐氣再倒著播回來。提早半張換，每張的時間點就在它播放的正中間，誤差只有一半
        let order = Array(0..<n) + (1...n).reversed()
        run(cat, order.map { frames[$0] }, Self.breath, from: (time * 1.25 + .pi / 2) / (2 * .pi) + 0.25 / Double(n), hz: 10)
        zzz.isHidden = clouds.isEmpty
        if !clouds.isEmpty { zzz.frame = puffBox; run(zzz, clouds, Self.puff, from: puffTime / Self.puff, hz: 20) }
    }
    func stop() {
        guard playing else { return }
        playing = false; layer.isHidden = true; for l in [cat, zzz] { l.removeAllAnimations(); l.contents = nil }
    }
    /// 圖也一起丟掉
    func drop() { stop(); key = nil; frames = []; clouds = []; box = .null; puffBox = .null }

    private func run(_ l: CALayer, _ images: [CGImage], _ period: Double, from: Double, hz: Float) {
        let a = CAKeyframeAnimation(keyPath: "contents"), n = images.count
        a.values = images; a.calculationMode = .discrete; a.keyTimes = (0...n).map { NSNumber(value: Double($0) / Double(n)) }
        a.duration = period; a.repeatCount = .infinity; a.isRemovedOnCompletion = false
        a.beginTime = l.convertTime(CACurrentMediaTime(), from: nil) - (from - from.rounded(.down)) * period
        a.preferredFrameRateRange = CAFrameRateRange(minimum: hz, maximum: hz, preferred: hz)
        l.contents = images[0]; l.add(a, forKey: "loop")
    }
    /// 有畫東西的範圍（像素，y 往下）
    private static func opaque(_ im: CGImage) -> CGRect {
        guard let d = im.dataProvider?.data, let p = CFDataGetBytePtr(d) else { return CGRect(x: 0, y: 0, width: im.width, height: im.height) }
        var x0 = im.width, x1 = -1, y0 = im.height, y1 = -1
        for y in 0..<im.height { let row = p + y * im.bytesPerRow; for x in 0..<im.width where row[x * 4 + 3] != 0 { x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = y } }
        return x1 < 0 ? CGRect(x: 0, y: 0, width: 1, height: 1) : CGRect(x: x0, y: y0, width: x1 - x0 + 1, height: y1 - y0 + 1)
    }
    /// 只留有貓的那一塊，順便轉成螢幕的顏色
    private static func crop(_ im: CGImage, _ r: CGRect, _ space: CGColorSpace?) -> CGImage? {
        guard let c = DesktopWindow.canvas(Int(r.width), Int(r.height), space) else { return nil }
        c.setBlendMode(.copy); c.interpolationQuality = .none
        c.draw(im, in: CGRect(x: -r.minX, y: r.maxY - CGFloat(im.height), width: CGFloat(im.width), height: CGFloat(im.height)))
        return c.makeImage()
    }
}
