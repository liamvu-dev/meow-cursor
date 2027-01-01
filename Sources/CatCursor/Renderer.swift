import CoreGraphics
import Metal
import QuartzCore

final class Renderer {
    let device: MTLDevice
    private let queue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    /// Fork: reused every draw instead of allocating a descriptor per frame.
    /// Renderer is main-thread only already (the coat cache dict is not locked).
    private let pass = MTLRenderPassDescriptor()
    /// 上一次離屏渲染花的 GPU 時間（測試用）
    private(set) var lastGPUms: Double = 0
    /// Fork: last offscreen command-buffer error, for harness diag on GPU-less CI runners
    private(set) var lastError: String?
    private var coats: [String: (look: Coat.Look, texture: MTLTexture)] = [:]

    init() throws {
        guard let d = MTLCreateSystemDefaultDevice(), let q = d.makeCommandQueue() else {
            throw NSError(domain: "CatCursor", code: 1, userInfo: [NSLocalizedDescriptionKey: "這台電腦沒有可用的 Metal GPU"])
        }
        device = d; queue = q
        let lib = try d.makeLibrary(source: shaderSource, options: nil)
        let desc = MTLRenderPipelineDescriptor()
        desc.vertexFunction = lib.makeFunction(name: "vmain")
        desc.fragmentFunction = lib.makeFunction(name: "fmain")
        desc.colorAttachments[0].pixelFormat = .bgra8Unorm
        pipeline = try d.makeRenderPipelineState(descriptor: desc)
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
    }

    /// 花紋貼圖只畫一次，顏色或開關的部位變了才重畫；重新載入設定後呼叫 forgetCoats()
    private func coatTexture(_ c: Coat, _ unitsPerPixel: Float) -> MTLTexture? {
        // 最大的一層占四分之三的記憶體，貓不夠大時根本取不到（算法跟 Shader 的 material 一樣），就不留
        let look = c.look, small = log2(unitsPerPixel * 800) - 0.6 >= 1, had = coats[c.id].flatMap { small || $0.texture.width == Coat.texSize ? $0 : nil }
        if recent.last != c.id { keep(c.id) }
        if let k = had, k.look == look { return k.texture }
        // 顏色全變就重做一張，只有幾塊花紋變了就改那幾個部位（畫筆一秒要改很多次）
        if let k = had {
            let parts = look.parts(since: k.look)
            if parts.count < Coat.parts.count, c.repaint(k.texture, parts, device, queue) { coats[c.id] = (look, k.texture); return k.texture }
        }
        guard let t = c.texture(device, queue, small: small) else { return coats[c.id]?.texture }
        coats[c.id] = (look, t); return t
    }
    /// 一隻貓的貼圖約 13 到 50 MB，只留最近畫過的幾隻
    private static let coatLimit = 4
    private var recent: [String] = []
    private func keep(_ id: String) {
        recent.removeAll { $0 == id }; recent.append(id)
        while recent.count > Renderer.coatLimit { coats[recent.removeFirst()] = nil }
    }
    var cachedCoats: Int { coats.count }
    func textureSize(_ id: String) -> Int { coats[id]?.texture.width ?? 0 }
    func forgetCoats() { coats.removeAll(); recent.removeAll() }

    /// 畫布切成幾像素一格，要跟 Shader 的 TILE 一致
    private static let tile: Float = 20
    private func encode(_ rig: Rig, _ coat: Coat, to tex: MTLTexture, _ cb: MTLCommandBuffer, headroom: Float = 1) {
        pass.colorAttachments[0].texture = tex
        guard let e = cb.makeRenderCommandEncoder(descriptor: pass) else { return }
        e.setRenderPipelineState(pipeline)
        let u = rig.uniforms, stride = MemoryLayout<V4>.stride
        e.setVertexBytes(u, length: u.count * stride, index: 0)
        e.setFragmentBytes(u, length: u.count * stride, index: 0)
        e.setFragmentTexture(coatTexture(coat, u[0].z / headroom), index: 0)
        func tiles(_ v: Float) -> Int { Int((v / Renderer.tile).rounded(.up)) }
        e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: tiles(u[0].x) * tiles(u[0].y))
        e.endEncoding()
    }

    /// headroom：之後可能會放大幾倍（例如走到倍率較高的螢幕）。先備好夠大的花紋貼圖，到時才不用重做而頓一下
    func draw(_ rig: Rig, coat: Coat, layer: CAMetalLayer, headroom: Float = 1) {
        guard let dr = layer.nextDrawable(), let cb = queue.makeCommandBuffer() else { return }
        encode(rig, coat, to: dr.texture, cb, headroom: headroom)
        cb.present(dr); cb.commit()
    }

    /// 離屏渲染，給預覽圖與模擬影片用。
    func image(_ rig: Rig, coat: Coat, size: Int) -> CGImage? {
        let td = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: size, height: size, mipmapped: false)
        td.usage = [.renderTarget]; td.storageMode = .shared
        guard let tex = device.makeTexture(descriptor: td), let cb = queue.makeCommandBuffer() else { return nil }
        encode(rig, coat, to: tex, cb)
        cb.commit(); cb.waitUntilCompleted()
        lastError = cb.error.map { "\($0)" }
        lastGPUms = (cb.gpuEndTime - cb.gpuStartTime) * 1000
        var bytes = [UInt8](repeating: 0, count: size * size * 4)
        tex.getBytes(&bytes, bytesPerRow: size * 4, from: MTLRegionMake2D(0, 0, size, size), mipmapLevel: 0)
        guard let p = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width: size, height: size, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: size * 4,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
                       provider: p, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}
