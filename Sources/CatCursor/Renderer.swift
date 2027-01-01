import CoreGraphics
import Metal
import QuartzCore

final class Renderer {
    let device: MTLDevice
    private let queue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    /// Fork: reused every draw instead of allocating a descriptor per frame.
    /// Renderer is main-thread only already (the main-thread only).
    private let pass = MTLRenderPassDescriptor()
    /// 上一次離屏渲染花的 GPU 時間（測試用）
    private(set) var lastGPUms: Double = 0
    /// Fork: last offscreen command-buffer error, for harness diag on GPU-less CI runners
    private(set) var lastError: String?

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

    /// 畫布切成幾像素一格，要跟 Shader 的 TILE 一致
    private static let tile: Float = 20
    private func encode(_ rig: Rig, _ coat: Coat, to tex: MTLTexture, _ cb: MTLCommandBuffer, headroom: Float = 1) {
        pass.colorAttachments[0].texture = tex
        guard let e = cb.makeRenderCommandEncoder(descriptor: pass) else { return }
        e.setRenderPipelineState(pipeline)
        let u = rig.uniforms, stride = MemoryLayout<V4>.stride
        e.setVertexBytes(u, length: u.count * stride, index: 0)
        e.setFragmentBytes(u, length: u.count * stride, index: 0)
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
