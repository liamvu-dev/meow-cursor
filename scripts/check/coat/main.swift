// 新增貓與改毛色的檢查，由 scripts/check.sh 編譯執行：--cats <內建貓資料夾> <空的暫存資料夾>
// 重點是「一定還原得回來」：改色、關部位之後還原，畫面要逐點相同。
import Foundation
import simd
L10n.choice = .zh   // 下面比對的是中文名稱，不管系統是什麼語言
func ok(_ b: Bool, _ s: String) { print(b ? "OK" : "NG", s) }
let dir = URL(fileURLWithPath: CommandLine.arguments[3]), base = Coat.loadAll(), lib = CatLibrary(builtIn: base, folder: dir), s = Settings(store: nil), r = try! Renderer()
func shot(_ c: Coat) -> Data { let g = Rig(pose: Anim.stand(AnimContext()), yaw: -0.9, coat: c, pixels: V2(200, 200), unitsPerPixel: 2.5 / 200, ink: 0.013, border: 0.026, time: 0); return r.image(g, coat: c, size: 200)!.dataProvider!.data! as Data }
// Fork: GPU-less CI runners return a fully transparent offscreen image
// (run 36 DIAG: opaque=0/40000), so render-dependent checks cannot run
// there -- SKIP them instead of reporting false NGs. On a real Mac the
// probe sees the cat and every check runs as before.
let probe = [UInt8](shot(CoatTemplates.all.first { $0.id == "calico" }!))
let renderWorks = stride(from: 3, to: probe.count, by: 4).contains { probe[$0] > 10 }
func okRender(_ b: Bool, _ s: String) { if renderWorks { ok(b, s) } else { print("SKIP", s, "(offscreen render blank on this machine)") } }
ok(s.marker == .laser && MarkerStyle.allCases.first == .laser, "點擊標記預設是雷射點")
ok(Set(CoatTemplates.all.map(\.id)).count == CoatTemplates.all.count, "\(CoatTemplates.all.count) 種基本毛色、id 不重複")
let t = CoatTemplates.all.first { $0.id == "calico" }!, c = try! lib.add(t, name: "  花花\n ")
ok(c.name == "花花" && lib.isMine(c.id) && !lib.isMine("momo"), "新增三花並清理名字：\(c.name)")
ok(shot(c) == shot(t), "新增的貓跟範本畫面相同")
try! lib.rename(c.id, to: "小花"); let again = CatLibrary(builtIn: base, folder: dir)
ok(again[c.id]?.name == "小花" && again.cats.count == base.count + 1 && shot(again[c.id]!) == shot(t), "重新載入後還在、改名有存、畫面相同")
for k in base + [again[c.id]!] {
    let before = shot(s.dressed(k)); s.coatEdits[k.id] = CoatEdit(colors: ["base": "#88CCFF", "eye": "#FF0000", "main": "不是顏色"], hidden: k.groups)
    let mid = shot(s.dressed(k)); s.forget(k.id); okRender(before != mid && shot(s.dressed(k)) == before && s.dressed(k).colors == k.colors, "\(k.name)：改色後畫面有變，還原後逐點相同")
}
ok(c.groups.count >= 7, "三花可以個別開關的部位：\(c.groups.joined(separator: "、"))"); print("可調顏色：", c.swatches.map(\.title).joined(separator: "、"), "／墨墨：", base[0].swatches.map(\.title).joined(separator: "、"))
let mem = CatLibrary(builtIn: base, folder: nil), m = try! mem.add(t, name: ""); ok(m.name == t.name, "沒取名字就用毛色名"); try! mem.remove(m.id); try! mem.remove("momo"); ok(mem.cats.count == base.count, "可刪自己新增的，內建的刪不掉")
try! "{壞掉".write(to: dir.appendingPathComponent("bad.json"), atomically: true, encoding: .utf8); ok(CatLibrary(builtIn: base, folder: dir).cats.count == base.count + 1, "壞檔不影響其他貓")

// 面板上的每個開關，至少要有一個方向看得出差別，不能按了沒反應
func turn(_ c: Coat) -> [[UInt8]] { [-90, -50, 0, 50, 90, 125, 180, -125].map { d in
    let g = Rig(pose: Anim.stand(AnimContext()), yaw: Float(d) * .pi / 180, coat: c, pixels: V2(120, 120), unitsPerPixel: 2.5 / 120, ink: 0.013, border: 0.026, time: 0)
    return [UInt8](r.image(g, coat: c, size: 120)!.dataProvider!.data! as Data) } }
for t in CoatTemplates.all {
    let now = turn(t); var dead: [String] = []
    for g in t.groups {
        var k = t; let h = t.hidden ?? []; k.hidden = h.contains(g) ? h.filter { $0 != g } : h + [g]
        let most = zip(now, turn(k)).map { a, b in stride(from: 0, to: a.count, by: 4).filter { i in (0..<3).contains { abs(Int(a[i + $0]) - Int(b[i + $0])) > 24 } }.count }.max()!
        if most < 12 { dead.append("\(g)(\(most))") }
    }
    okRender(dead.isEmpty, "\(t.name)：\(t.groups.count) 個開關都看得出差別" + (dead.isEmpty ? "" : "，除了 " + dead.joined(separator: "、")))
}
// Fork diag: CI annotations cap at 10, so summarise the render itself in
// one line -- blank/transparent or single-colour shots on the runner would
// explain every toggle reading 0 diff at once.
do { let b = [UInt8](shot(t)); var opaque = 0, colours = Set<UInt32>()
    for i in stride(from: 0, to: b.count, by: 4) { if b[i + 3] > 10 { opaque += 1 }; colours.insert(UInt32(b[i]) << 16 | UInt32(b[i + 1]) << 8 | UInt32(b[i + 2])) }
    var bare = t; bare.hidden = t.groups
    let again = [UInt8](shot(t)), off = [UInt8](shot(bare))
    func diff(_ a: [UInt8]) -> Int { stride(from: 0, to: b.count, by: 4).filter { i in (0..<4).contains { a[i + $0] != b[i + $0] } }.count }
    print("DIAG calico opaque=\(opaque)/\(b.count / 4) colours=\(colours.count) repeatDiff=\(diff(again)) allHiddenDiff=\(diff(off)) texW=\(r.textureSize(t.id)) cached=\(r.cachedCoats) device=\(r.device.name) gpuMs=\(r.lastGPUms) err=\(r.lastError ?? "none")") }
ok(r.cachedCoats <= 4, "畫過 \(CoatTemplates.all.count + base.count + 1) 隻貓之後，貼圖只留 \(r.cachedCoats) 隻")

// 項圈和鈴鐺
var worn = t; worn.id = "worn"; worn.collar = "#E2483D"; worn.bell = true
func bones(_ p: Pose, _ yaw: Float, _ c: Coat) -> [V4] { Rig(pose: p, yaw: yaw, coat: c, pixels: V2(1, 1), unitsPerPixel: 1, ink: 0, border: 0, time: 0).uniforms }
let plain = String(decoding: try! CatFile.data(t), as: UTF8.self), kept = try! CatFile.data(worn), back = try! CatFile.read(kept, named: "x")
ok(bones(Pose(), 0, t).count == 60 && !plain.contains("collar") && !plain.contains("bell"), "沒戴項圈的貓，骨架和檔案都跟以前一樣")
ok(back.collar == worn.collar && back.bell == true && shot(back) == shot(worn), "戴項圈的貓，匯出再匯入都還在")
ok((try? CatFile.read(Data(String(decoding: kept, as: UTF8.self).replacingOccurrences(of: "#E2483D", with: "red").utf8), named: "x")) == nil, "項圈的顏色寫錯，不收")
var bare = worn; bare.bell = nil; okRender(shot(t) != shot(bare) && shot(bare) != shot(worn), "項圈、鈴鐺都看得到")
// 每種體型、每個動作連著跑：數字正常、鈴鐺不會陷進地裡、也不會忽然跳到別的地方
var broken = 0, odd = 0, deep: Float = 1, jump: Float = 0, at = "", frames = 0
for k in 0..<7 {
    var b = Physique(); if k > 0 { for (i, f) in Physique.fields.enumerated() { b[keyPath: f.path] = [k == 1, k == 2, i % 2 == 0, i % 2 == 1, i < 6, i >= 6][k - 1] ? f.range.upperBound : f.range.lowerBound } }
    worn.physique = b; let brain = Brain(); brain.scale = 91; brain.physique = b; var f = InputFrame(), old: [V4]?; f.dt = 1 / 60; f.pointer = CGPoint(x: 400, y: 400)
    for m in Mode.allCases { brain.play(m); for i in 0..<110 {
        f.time += 1 / 60; if i > 80 { f.pointer.x += 4 }; let o = brain.update(f), u = bones(o.pose, o.yaw, worn); frames += 1
        if u.contains(where: { !($0.x.isFinite && $0.y.isFinite && $0.z.isFinite && $0.w.isFinite) }) { broken += 1; continue }
        // 睡著時沒有鈴鐺、滾成球時沒有項圈，其他時候都要有
        let hung = u[59].w > 1.5; if o.pose.girth > 0.05 ? u.count != 60 : o.pose.girth > 0.0171 ? hung || u.count == 60 : o.pose.girth < 0.0129 && !hung { odd += 1 }
        if !hung { old = nil; continue }
        if abs(o.pose.roll) + abs(o.pose.pitch) < 0.01 { deep = min(deep, u[62].z + o.pose.lift - u[62].w) }
        if let w = old {   // 比胸口和頭多動了多少
            func d(_ n: Int) -> Float { simd_length(V3(u[n].x - w[n].x, u[n].y - w[n].y, u[n].z - w[n].z)) }
            let j = d(62) - 2 * max(d(8), d(9)); if j > jump { jump = j; at = "\(m) 第 \(i) 格 體型 \(k)" }
        }
        old = u
    } }
}
ok(broken == 0, "項圈：\(frames) 格的數字都正常"); ok(odd == 0, "只有睡著時沒有鈴鐺，只有滾成球時沒有項圈，\(odd) 格不對"); ok(deep > -0.02, "鈴鐺最低離地 \(deep)"); ok(jump < 0.1, "鈴鐺一格最多自己多動 \(jump)（\(at)）")
