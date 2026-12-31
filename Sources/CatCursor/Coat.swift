import CoreGraphics
import Foundation
import Metal
import simd

/// 一隻貓的長相，全部來自 cats/<id>.json。花紋是對著照片描的輪廓，畫成每個身體部位一張貼圖。
struct Coat: Codable {
    struct Shape: Codable, Equatable {
        var part: String            // torso head legFL legFR legHL legHR tail earL earR
        var color: String
        var pts: [[Float]]?         // 封閉輪廓
        var line: [[Float]]?        // 或一條線（虎斑紋）
        var width: Float?           // 線寬（身體單位）
        var space: String?          // "front"：頭部正面的平面座標 [左右, 上下]，畫鼻子嘴邊用
        var fur: Float?             // 邊緣毛躁程度，預設 1
        var clip: Bool?             // 只畫在主色塊上
        var alpha: Float?
        var note: String?
        var group: String?          // 這一塊屬於哪個可以開關的部位，例如「白襪子」
        var brush: Bool?            // 用畫筆畫的，見 margins(_:)

        /// 備註不影響長相，不比
        static func == (a: Shape, b: Shape) -> Bool {
            (a.part, a.color, a.space, a.group, a.clip) == (b.part, b.color, b.space, b.group, b.clip) && (a.width, a.fur, a.alpha, a.brush) == (b.width, b.fur, b.alpha, b.brush) && a.pts == b.pts && a.line == b.line
        }

        /// 一個點在貼圖上的位置，0–1 是貼圖的範圍
        func place(_ q: [Float], in r: (Float, Float, Float, Float)) -> CGPoint {
            var a = q[0], b = q[1]
            if space == "front" {
                let d = simd_normalize(V3(sqrt(max(0.0004, 0.0384 - a * a - b * b)), a, b))
                a = atan2(d.y, d.x) * 180 / .pi; b = asin(d.z) * 180 / .pi
            }
            return CGPoint(x: CGFloat((a - r.0) / (r.1 - r.0)), y: CGFloat((b - r.2) / (r.3 - r.2)))
        }
    }
    var id: String
    var name: String
    var order: Int?
    var colors: [String: String]    // 一定要有 base、main
    var eye: String
    /// 右眼（貓自己的右邊）不同色時才寫；沒寫就跟 eye 一樣
    var eyeR: String?
    var nose: String
    var earInner: String
    var yarn: String
    /// 項圈的顏色；沒寫就是沒戴。bell：項圈上掛不掛鈴鐺，沒戴項圈時沒有作用。bellColor：鈴鐺的顏色，沒寫就是金色
    var collar: String?, bell: Bool?, bellColor: String?
    var shapes: [Shape]
    /// 這隻貓的體型；沒寫就是標準體型。使用者在面板調的值由 Settings.dressed 蓋上去
    var physique: Physique?
    /// 這隻貓的標準體型（cats/<id>.json 沒寫就全部是 1）。要用還沒套設定的 Coat 來問。
    /// (Lived in PanelShape.swift until 2027-01-01; Preview.swift
    /// uses it and scripts/check.sh compiles Preview without the
    /// panel sources, so it belongs with the type -- CI run 27.)
    var homePhysique: Physique { physique ?? Physique() }
    /// 關掉不畫的部位（Shape.group 的名稱）
    var hidden: [String]?

    static let parts = ["torso", "head", "legFL", "legFR", "legHL", "legHR", "tail", "earL", "earR"]
    /// 各部位花紋的座標範圍 [a 起, a 迄, b 起, b 迄]
    static func range(_ part: Int) -> (Float, Float, Float, Float) {
        switch part {
        case 0: return (-0.1, 1.5, -180, 180)
        case 1: return (-180, 180, -90, 90)
        case 7, 8: return (0, 1, -1, 1)
        default: return (0, 1, -180, 180)
        }
    }
    static let texSize = 1024
    /// 貼圖的範圍：花紋的範圍外側再留一段給圓頭，要跟 Shader 的 coat() 一致
    static func canvas(_ part: Int) -> (Float, Float, Float, Float) {
        switch part { case 0: return (-0.1, 1.62, -180, 180); case 2...5: return (-0.1, 1.1, -180, 180); default: return range(part) }
    }

    static func rgb(_ hex: String) -> V3 {
        let v = UInt32(hex.hasPrefix("#") ? hex.dropFirst() : hex[...], radix: 16) ?? 0xFF00FF
        return V3(Float((v >> 16) & 255), Float((v >> 8) & 255), Float(v & 255)) / 255
    }
    func cg(_ name: String, _ alpha: Float = 1) -> CGColor {
        let c = Coat.rgb(colors[name] ?? "#FF00FF")
        return CGColor(srgbRed: CGFloat(c.x), green: CGFloat(c.y), blue: CGFloat(c.z), alpha: CGFloat(alpha))
    }

    private static func noise(_ i: Int) -> Float {
        let s = sin(Float(i) * 127.1 + 311.7) * 43758.5453; return (s - floor(s)) * 2 - 1
    }

    /// 平滑曲線（Catmull-Rom）經過每個點，再加上毛邊
    static func path(_ p: [CGPoint], closed: Bool, fur: CGFloat) -> CGPath {
        let n = p.count, path = CGMutablePath()
        guard n > 1 else { return path }
        var out: [CGPoint] = []
        for i in 0..<(closed ? n : n - 1) {
            func at(_ k: Int) -> CGPoint { closed ? p[(k + n) % n] : p[max(0, min(n - 1, k))] }
            let a = at(i - 1), b = at(i), c = at(i + 1), d = at(i + 2)
            let steps = max(2, Int(hypot(c.x - b.x, c.y - b.y) / 7))
            for s in 0..<steps {
                let t = CGFloat(s) / CGFloat(steps), t2 = t * t, t3 = t2 * t
                func f(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat) -> CGFloat {
                    0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (3 * b - a - 3 * c + d) * t3)
                }
                out.append(CGPoint(x: f(a.x, b.x, c.x, d.x), y: f(a.y, b.y, c.y, d.y)))
            }
        }
        if !closed { out.append(p[n - 1]) }
        if fur > 0 && closed {
            let m = out.count, src = out
            for i in 0..<m {
                let a = src[(i + m - 1) % m], b = src[(i + 1) % m], l = max(hypot(b.x - a.x, b.y - a.y), 0.001)
                let k = CGFloat(noise(i)) * fur * (i % 2 == 0 ? 1 : -0.6)
                out[i].x += -(b.y - a.y) / l * k; out[i].y += (b.x - a.x) / l * k
            }
        }
        path.addLines(between: out); if closed { path.closeSubpath() }
        return path
    }

    /// 畫某個部位的花紋貼圖
    func paint(_ part: Int, into memory: UnsafeMutableRawPointer? = nil) -> CGContext {
        let n = Coat.texSize, s = CGFloat(n), r = Coat.range(part), wide = Coat.canvas(part)
        let ctx = CGContext(data: memory, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(cg("base")); ctx.fill(CGRect(x: 0, y: 0, width: s, height: s))
        var mains = CGMutablePath(), spread = false
        // 描的花紋照原本的大小畫，再整個縮進比較寬的貼圖，形狀和毛邊才會一模一樣
        let fit = CGAffineTransform(translationX: CGFloat((r.0 - wide.0) / (wide.1 - wide.0)) * s, y: 0).scaledBy(x: CGFloat((r.1 - r.0) / (wide.1 - wide.0)), y: 1)
        for sh in shapes where sh.part == Coat.parts[part] && !(hidden ?? []).contains(sh.group ?? "") {
            let brush = sh.brush == true
            if brush, !spread { Coat.spread(ctx, part); spread = true }
            func map(_ q: [Float]) -> CGPoint { let p = sh.place(q, in: brush ? wide : r); return CGPoint(x: p.x * s, y: p.y * s) }
            ctx.saveGState(); if !brush { ctx.concatenate(fit) }
            if sh.clip == true { ctx.addPath(mains); ctx.clip() }
            if let pts = sh.pts, pts.count > 2 {
                let p = Coat.path(pts.map(map), closed: true, fur: CGFloat(sh.fur ?? 1) * 7)
                ctx.addPath(p); ctx.setFillColor(cg(sh.color, sh.alpha ?? 1)); ctx.fillPath()
                if sh.color == "main", !brush { let m = CGMutablePath(); m.addPath(mains); m.addPath(p); mains = m }
            } else if let l = sh.line, l.count > 1 {
                ctx.addPath(Coat.path(l.map(map), closed: false, fur: 0))
                ctx.setLineCap(.round); ctx.setLineJoin(.round); ctx.setLineWidth(CGFloat(sh.width ?? 0.02) * 800)
                ctx.setStrokeColor(cg(sh.color, sh.alpha ?? 1)); ctx.strokePath()
            }
            ctx.restoreGState()
        }
        if !spread { Coat.spread(ctx, part) }
        return ctx
    }
    /// 圓頭（屁股、胸口、大腿根、腳掌）用貼圖外側的這幾段：(從, 到, 照哪一條)。
    /// 描出來的花紋在圓頭上只有一條線，照那一條延伸過去，長相跟以前一樣；畫筆畫的在這之後才畫，圓頭上就能只畫一小塊
    static func margins(_ part: Int) -> [(Float, Float, Float)] {
        switch part { case 0: return [(-0.1, 0, 0), (1.5, 1.62, 1)]; case 2...5: return [(-0.1, 0, 0.01), (1, 1.1, 0.99)]; default: return [] }
    }
    private static func spread(_ ctx: CGContext, _ part: Int) {
        guard let d = ctx.data else { return }
        let r = canvas(part), k = Float(texSize) / (r.1 - r.0)
        for (from, to, line) in margins(part) {
            // 取樣時會混到旁邊幾格，取平均才會跟原本看到的一樣
            let m = Int(((line - r.0) * k).rounded()), near = (m - 2...m + 1), span = max(0, Int(((from - r.0) * k).rounded()))..<min(texSize, Int(((to - r.0) * k).rounded()))
            for y in 0..<texSize {
                let row = d.advanced(by: y * ctx.bytesPerRow).assumingMemoryBound(to: SIMD4<UInt8>.self)
                let sum = near.reduce(SIMD4<UInt16>(repeating: 2)) { $0 &+ SIMD4<UInt16>(truncatingIfNeeded: row[$1]) }, mean = SIMD4<UInt8>(truncatingIfNeeded: sum / 4)
                for x in span { row[x] = mean }
            }
        }
    }

    /// small：少了最大的那一層，其他層一模一樣。給畫得小的貓用，約 13 MB，完整的約 50 MB
    func texture(_ device: MTLDevice, _ queue: MTLCommandQueue, small: Bool = false) -> MTLTexture? {
        let n = small ? Coat.texSize / 2 : Coat.texSize, d = MTLTextureDescriptor()
        d.textureType = .type2DArray; d.pixelFormat = .rgba8Unorm; d.width = n; d.height = n
        d.arrayLength = Coat.parts.count; d.mipmapLevelCount = small ? 6 : 7; d.usage = .shaderRead; d.storageMode = .shared
        guard let t = device.makeTexture(descriptor: d) else { return nil }
        return repaint(t, Array(Coat.parts.indices), device, queue) ? t : nil
    }
    /// 重畫貼圖的幾個部位。排在同一個佇列，前面還沒畫完的畫面不會用到一半新一半舊的貼圖
    func repaint(_ t: MTLTexture, _ parts: [Int], _ device: MTLDevice, _ queue: MTLCommandQueue) -> Bool {
        let n = Coat.texSize, size = MTLSize(width: n, height: n, depth: 1)
        // 小的那種先放進中繼貼圖縮一次，再把縮好的那一層搬過去
        var mid: MTLTexture?
        if t.width < n {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: t.pixelFormat, width: n, height: n, mipmapped: true)
            d.mipmapLevelCount = 2; d.storageMode = .private; d.usage = .shaderRead; mid = device.makeTexture(descriptor: d)
            if mid == nil { return false }
        }
        return autoreleasepool {   // 搬運用的記憶體一用完就還
            // 直接畫在要給顯示卡的記憶體上，不用畫完再複製一次
            guard let pages = device.makeBuffer(length: n * n * 4 * max(1, parts.count), options: .storageModeShared), let cb = queue.makeCommandBuffer(), let b = cb.makeBlitCommandEncoder() else { return false }
            let zero = MTLOrigin(x: 0, y: 0, z: 0)
            for (k, i) in parts.enumerated() {
                let at = k * n * n * 4; _ = paint(i, into: pages.contents() + at)
                b.copy(from: pages, sourceOffset: at, sourceBytesPerRow: n * 4, sourceBytesPerImage: n * n * 4, sourceSize: size, to: mid ?? t, destinationSlice: mid == nil ? i : 0, destinationLevel: 0, destinationOrigin: zero)
                if let mid {
                    b.generateMipmaps(for: mid)
                    b.copy(from: mid, sourceSlice: 0, sourceLevel: 1, sourceOrigin: zero, sourceSize: MTLSize(width: n / 2, height: n / 2, depth: 1), to: t, destinationSlice: i, destinationLevel: 0, destinationOrigin: zero)
                }
            }
            b.generateMipmaps(for: t); b.endEncoding(); cb.commit(); return true
        }
    }

    static func loadAll() -> [Coat] {
        var dirs: [URL] = []
        if let i = CommandLine.arguments.firstIndex(of: "--cats"), i + 1 < CommandLine.arguments.count {
            dirs.append(URL(fileURLWithPath: CommandLine.arguments[i + 1]))
        }
        if let r = Bundle.main.resourceURL { dirs.append(r.appendingPathComponent("cats")) }
        for d in dirs {
            let cats = load(from: d); if !cats.isEmpty { return cats }
        }
        return []
    }
    /// 讀一個資料夾裡所有的貓；壞掉的檔案略過，不影響其他隻
    static func load(from folder: URL) -> [Coat] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        var cats: [Coat] = []
        for f in files where f.pathExtension == "json" {
            do { cats.append(try JSONDecoder().decode(Coat.self, from: Data(contentsOf: f))) }
            catch { FileHandle.standardError.write("讀不了 \(f.lastPathComponent)：\(error)\n".data(using: .utf8)!) }
        }
        return cats.sorted { ($0.order ?? 99, $0.id) < ($1.order ?? 99, $1.id) }
    }
}
