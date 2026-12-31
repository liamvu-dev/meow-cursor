import AppKit

func arg(_ name: String) -> String? {
    guard let i = CommandLine.arguments.firstIndex(of: name), i + 1 < CommandLine.arguments.count else { return nil }
    return CommandLine.arguments[i + 1]
}

if let id = arg("--new-cat") {
    exit(PhotoCoat.run(id: id, name: arg("--name") ?? id, photos: arg("--photos") ?? ".", outDir: arg("--out") ?? "cats"))
}
if let l = arg("--lang") { L10n.choice = Language(rawValue: l) }   // 截圖用，不寫就跟系統
guard L10n.folder != nil else { print("找不到翻譯檔 locales/"); exit(1) }
// 發佈的 app 不附貓，這裡是空的；下面的出圖工具沒指定貓時用三花
let given = Coat.loadAll(), cats = given.isEmpty ? [CatLibrary.firstPick] : given
if let dir = arg("--export-cats") {
    try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    for c in cats { let f = "\(dir)/\(c.name.replacing("/", with: "-")).\(CatFile.ext)"; try CatFile.data(c).write(to: URL(fileURLWithPath: f)); print(f) }
    exit(0)
}
let renderer: Renderer
do { renderer = try Renderer() } catch { print("Metal 初始化失敗：\(error)"); exit(1) }
if let dir = arg("--preview") {
    try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    for c in cats {
        Preview.turn(renderer, c, "\(dir)/\(c.id)-turn.png")
        Preview.look(renderer, c, yaws: [-90, -45, -135, 0, 180, 60, 90, 120, 150, 30], pose: Anim.stand(AnimContext()), "\(dir)/\(c.id)-look.png")
        Preview.face(renderer, c, "\(dir)/\(c.id)-face.png")
        Preview.sheet(renderer, c, "\(dir)/\(c.id)-sheet.png")
    }
    exit(0)
}
if let path = arg("--templates") {
    Preview.templates(renderer, path)
    exit(0)
}
if let dir = arg("--readme-paint"), let l = arg("--lang").flatMap(Language.init(rawValue:)) {
    MainActor.assumeIsolated { ReadmePaint.write(renderer, l, to: dir) }
    exit(0)
}
if let dir = arg("--readme") {
    MainActor.assumeIsolated { ReadmeArt.write(renderer, to: dir) }
    exit(0)
}
if let path = arg("--physique") {
    Preview.physique(renderer, cats[0], path)
    exit(0)
}
if let path = arg("--skeleton") {
    Preview.skeleton(renderer, cats[0], path)
    exit(0)
}
if let dir = arg("--sim") {
    try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    for c in cats { Sim.run(renderer: renderer, coat: c, outDir: dir) }
    exit(0)
}
if let path = arg("--icon") {
    // fork app icon: fixed templates (black starter + calico), never the user's own cats,
    // so assets/AppIcon.icns regenerates identically on any machine (scripts/icon.sh)
    let iconCats = ["black", "calico"].compactMap { id in CoatTemplates.all.first { $0.id == id } }
    MainActor.assumeIsolated { PanelIcon.write(cats: iconCats, renderer: renderer, to: path) }
    exit(0)
}
if let path = arg("--panel-shot") {
    ControlPanel.snapshot(cats: cats, renderer: renderer, to: path)
    exit(0)
}
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let controller = AppController(cats: given, renderer: renderer)
app.delegate = controller
app.run()
