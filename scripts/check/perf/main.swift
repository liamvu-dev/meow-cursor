import AppKit
import IOKit
import simd

// 量耗用。用法見 scripts/check/perf.sh
// shots <檔> [大小] [collar]：把各種動作畫成圖存起來，順便量 GPU 時間；加 collar 就戴著項圈和鈴鐺。diff <甲> <乙>：比兩次的圖差多少
// live：真的在桌面上跑一隻貓，滑鼠位置是假的，量每種狀態的 CPU、GPU。launch：量啟動要花的時間

let args = CommandLine.arguments, pid = getpid()
var base = mach_timebase_info_data_t(); mach_timebase_info(&base)
func usage() -> (cpu: Double, wakes: Double, mJ: Double, mem: Double) {
    var r = rusage_info_v6()
    _ = withUnsafeMutablePointer(to: &r) { $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V6, $0) } }
    return (Double(r.ri_user_time + r.ri_system_time) * Double(base.numer) / Double(base.denom) / 1e9, Double(r.ri_pkg_idle_wkups + r.ri_interrupt_wkups), Double(r.ri_energy_nj) / 1e6, Double(r.ri_phys_footprint) / 1048576)
}
/// 這個程式累計用掉的 GPU 秒數
func gpuTime() -> Double {
    var it: io_iterator_t = 0, sum = 0.0
    guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &it) == 0 else { return 0 }
    while case let s = IOIteratorNext(it), s != 0 {
        var c: io_iterator_t = 0; IORegistryEntryGetChildIterator(s, kIOServicePlane, &c)
        while case let u = IOIteratorNext(c), u != 0 {
            if let who = IORegistryEntryCreateCFProperty(u, "IOUserClientCreator" as CFString, nil, 0)?.takeRetainedValue() as? String, who.hasPrefix("pid \(pid),"),
               let a = IORegistryEntryCreateCFProperty(u, "AppUsage" as CFString, nil, 0)?.takeRetainedValue() as? [[String: Any]] {
                for x in a { sum += (x["accumulatedGPUTime"] as? NSNumber)?.doubleValue ?? 0 }
            }
            IOObjectRelease(u)
        }
        IOObjectRelease(c); IOObjectRelease(s)
    }
    IOObjectRelease(it); return sum / 1e9
}
func serverTime() -> Double {   // 系統的 WindowServer 累計用掉的 CPU 秒數
    let p = Process(), o = Pipe(); p.executableURL = URL(fileURLWithPath: "/bin/ps"); p.arguments = ["-Aco", "time,command"]; p.standardOutput = o
    try? p.run(); let s = String(data: o.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    guard let l = s.split(separator: "\n").first(where: { $0.hasSuffix("WindowServer") }), let t = l.split(separator: " ").first else { return 0 }
    return t.split(separator: ":").reduce(0) { $0 * 60 + (Double($1) ?? 0) }
}
func calico() -> Coat { let l = CatLibrary(builtIn: [], folder: nil); return try! l.add(CoatTemplates.all.first { $0.id == "calico" }!, name: "量") }

switch args.count > 1 ? args[1] : "" {
case "shots":
    let r = try Renderer(), scale = args.count > 3 ? Float(args[3])! : 110, n = Int((scale * 5).rounded()), l = CatLibrary(builtIn: [], folder: nil)
    var out = Data(), times: [(String, Double)] = []
    var big = Physique(), small = Physique()
    for k in [\Physique.head, \.eye, \.ear, \.earSpread, \.neck, \.length, \.girth, \.leg, \.legThick, \.tail, \.tailThick] { big[keyPath: k] = 1.2; small[keyPath: k] = 0.8 }
    let cats = ["calico", "siamese", "black"].map { id in try! l.add(CoatTemplates.all.first { $0.id == id }!, name: id) }
    let modes: [Mode] = [.move, .pawL, .pawR, .both, .drag, .load, .roll, .meow, .purr, .dizzy, .sit, .groom, .lie, .sleep, .stretch]
    for m in modes { for (k, body) in [Physique(), big, small].enumerated() {
        var c = cats[k]; c.physique = body; if args.count > 4 { c.collar = "#E2483D"; c.bell = true }
        let b = Brain(); b.scale = scale; b.physique = body
        var f = InputFrame(); f.pointer = CGPoint(x: 500, y: 500); _ = b.update(f); b.play(m)
        var ms = 0.0
        for i in 1...66 {
            f.time += 1 / 60; f.pointer.x += k == 0 ? 0 : 0.05; let o = b.update(f)
            guard i % 13 == 0 else { continue }
            let rig = Rig(pose: o.pose, yaw: o.yaw + Float(i) * 0.09 * Float(k), coat: c, pixels: V2(Float(n), Float(n)), unitsPerPixel: 1 / (scale * 2), ink: Rig.stickerInkPt / scale, border: Rig.stickerBorderPt / scale, time: Float(f.time))
            var best = 1e9; var im: CGImage?
            for _ in 0..<4 { im = r.image(rig, coat: c, size: n); best = min(best, r.lastGPUms) }
            ms += best; out.append(im!.dataProvider!.data! as Data)
        }
        times.append((m.rawValue, ms / 5))
    } }
    try out.write(to: URL(fileURLWithPath: args[2]))
    for m in modes { let t = times.filter { $0.0 == m.rawValue }.map(\.1); print(m.rawValue.padding(toLength: 9, withPad: " ", startingAt: 0), t.map { String(format: "%6.3f", $0) }.joined(separator: " ")) }
    print(String(format: "GPU 平均 %.3f ms／張（%d 張）", times.map(\.1).reduce(0, +) / Double(times.count), times.count * 5))
case "diff":
    let a = try Data(contentsOf: URL(fileURLWithPath: args[2]), options: .alwaysMapped), b = try Data(contentsOf: URL(fileURLWithPath: args[3]), options: .alwaysMapped)
    guard a.count == b.count else { print("NG 張數不同"); exit(1) }
    var hist = [Int](repeating: 0, count: 256), worst = 0, at = 0
    a.withUnsafeBytes { x in b.withUnsafeBytes { y in for i in 0..<a.count { let d = abs(Int(x[i]) - Int(y[i])); hist[d] += 1; if d > worst { worst = d; at = i } } } }
    let n = Int((Double(a.count) / 900).squareRoot()), one = n * n * 4,   // shots 一定是 225 張
         over = { (n: Int) in hist[n...].reduce(0, +) }
    // 差最多的三張：改之前、改之後、差在哪（放大兩倍），存成 <乙>.png
    let per = (0..<a.count / one).map { k in (0..<n * n).reduce(0) { n, i in n + ((0..<3).contains { abs(Int(a[k * one + i * 4 + $0]) - Int(b[k * one + i * 4 + $0])) > 32 } ? 1 : 0) } }
    let most = per.indices.sorted { per[$0] > per[$1] }, side = min(240, n), big = Preview.context(side * 6, side * 6, CGColor(gray: 0.6, alpha: 1))
    print("差超過 32 的像素，每張：\(most.prefix(8).map { "第 \($0) 張 \(per[$0])" }.joined(separator: "、"))；完全沒有的 \(per.filter { $0 == 0 }.count) 張")
    big.interpolationQuality = .none
    for (row, k) in most.prefix(3).enumerated() {
        let off = (0..<n * n).filter { i in (0..<4).contains { abs(Int(a[k * one + i * 4 + $0]) - Int(b[k * one + i * 4 + $0])) > 8 } }
        let xs = off.map { $0 % n }.sorted(), ys = off.map { $0 / n }.sorted(); guard !xs.isEmpty else { continue }
        let x0 = min(max(0, xs[xs.count / 2] - side / 2), n - side), y0 = min(max(0, ys[ys.count / 2] - side / 2), n - side)
        for (col, pic) in [a, b, nil].enumerated() {
            var px = [UInt8](repeating: 255, count: side * side * 4)
            for y in 0..<side { for x in 0..<side { for c in 0..<4 {
                let i = k * one + ((y + y0) * n + x + x0) * 4 + c
                px[(y * side + x) * 4 + c] = pic.map { $0[i] } ?? (c == 3 ? 255 : UInt8(min(255, 4 * abs(Int(a[i]) - Int(b[i])))))
            } } }
            let im = CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                             bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue), provider: CGDataProvider(data: Data(px) as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
            big.draw(im, in: CGRect(x: col * side * 2, y: (2 - row) * side * 2, width: side * 2, height: side * 2))
        }
    }
    Preview.write(big.makeImage()!, args[3] + ".png")
    print("比了 \(a.count / one) 張。不一樣的數值 \(over(1))／\(a.count)，差超過 2 的 \(over(3))、超過 8 的 \(over(9))、超過 32 的 \(over(33))，最大差 \(worst)（第 \(at / one) 張 x \(at % one / 4 % n) y \(at % one / 4 / n)）")
case "live":
    let app = NSApplication.shared; app.setActivationPolicy(.accessory)
    let brain = Brain(), d = Desktop(renderer: try Renderer(), brain: brain); brain.scale = 110; d.coat = calico(); d.effectsEnabled = true; d.pointerOnly = true
    let s = NSScreen.main!.frame, t0 = CACurrentMediaTime(), stop = 10.0
    d.readPointer = { let t = min(CACurrentMediaTime() - t0, stop), a = t * 1.8; return CGPoint(x: s.midX + cos(a) * 330, y: s.minY + 330 + sin(a) * 130) }
    d.start()
    // 停下後幾秒會做什麼，見 Brain 的 sitAt、groomAt、lieAt、sleepAt
    var plan: [(String, Double, Double)] = [("一直移動", 2, 9.8), ("站著", stop + 1.2, stop + 3.8), ("坐著", stop + 5, stop + 8.8), ("理毛", stop + 9.6, stop + 11.9), ("趴著", stop + 17.6, stop + 24.5), ("剛睡著", stop + 25.8, stop + 28.8), ("睡熟", stop + 35, stop + 43)]
    if args.count > 2 { plan = Array(plan.prefix(Int(args[2])!)) }
    print("狀態        CPU%   GPU%   喚醒/秒   CPU耗電mW  更新/秒  重畫/秒  記憶體MB  WindowServer%")
    for (name, a, b) in plan {
        var u = usage(), g = 0.0, w = 0.0, st = 0, dr = 0, from = 0.0
        DispatchQueue.main.asyncAfter(deadline: .now() + a) { w = serverTime(); u = usage(); g = gpuTime(); st = d.steps; dr = d.draws; from = CACurrentMediaTime() }
        DispatchQueue.main.asyncAfter(deadline: .now() + b) {
            let v = usage(), h = gpuTime(), dt = CACurrentMediaTime() - from, n = d.steps - st, m = d.draws - dr, x = serverTime()
            print(name.padding(toLength: 9, withPad: "　", startingAt: 0), String(format: "%6.2f %6.2f %8.1f %10.1f %8.0f %8.0f %8.0f %8.1f", (v.cpu - u.cpu) / dt * 100, (h - g) / dt * 100, (v.wakes - u.wakes) / dt, (v.mJ - u.mJ) / dt, Double(n) / dt, Double(m) / dt, v.mem, (x - w) / dt * 100))
            fflush(stdout)
        }
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + plan.last!.2 + 0.2) { d.stop(); exit(0) }
    app.run()
case "launch":
    func step(_ name: String, _ f: () throws -> Void) rethrows { let a = usage(), t = CACurrentMediaTime(); try f(); let b = usage(); print(name, String(format: "CPU %.1f ms，經過 %.1f ms，記憶體 %.0f → %.0f MB", (b.cpu - a.cpu) * 1000, (CACurrentMediaTime() - t) * 1000, a.mem, b.mem)) }
    print(String(format: "程式載入 CPU %.1f ms", usage().cpu * 1000))
    var r: Renderer!, c: Coat!
    try step("準備畫圖（編譯 shader）") { r = try Renderer() }
    step("讀貓") { c = calico() }
    let rig = Rig(pose: Anim.stand(AnimContext()), yaw: -0.8, coat: c, pixels: V2(550, 550), unitsPerPixel: 1 / 220, ink: 0.0086, border: 0.017, time: 0)
    step("第一張（畫花紋貼圖）") { _ = r.image(rig, coat: c, size: 550) }
    step("第二張") { _ = r.image(rig, coat: c, size: 550) }
case "same":
    var s = Same(); let r = try Renderer(), c = calico()
    if args.count > 2 { args[2] == "border" ? try Same.border(s, c) : args[2] == "state" ? try Same.state(s, c) : try Same.desktop(s, c) }
    s.boxes(); try s.textures(r); s.sleeping(r, c); s.overlay(r, c); s.skipping(r, c)
    var worn = c; worn.id = "worn"; worn.collar = "#E2483D"; worn.bell = true; print("戴項圈："); s.sleeping(r, worn); s.skipping(r, worn); Same.finish(s)
default: print("shots／diff／live／launch／same")
}
