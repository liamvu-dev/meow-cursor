import AppKit

func arg(_ name: String) -> String? {
    guard let i = CommandLine.arguments.firstIndex(of: name), i + 1 < CommandLine.arguments.count else { return nil }
    return CommandLine.arguments[i + 1]
}

if let l = arg("--lang") { L10n.choice = Language(rawValue: l) }
guard L10n.folder != nil else { print("locales/ not found"); exit(1) }
let renderer: Renderer
do { renderer = try Renderer() } catch { print("Metal init failed: \(error)"); exit(1) }
let coat = Coat.black
if let dir = arg("--preview") {
    try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    Preview.turn(renderer, coat, "\(dir)/turn.png")
    Preview.look(renderer, coat, yaws: [-90, -45, -135, 0, 180, 60, 90, 120, 150, 30], pose: Anim.stand(AnimContext()), "\(dir)/look.png")
    Preview.face(renderer, coat, "\(dir)/face.png")
    Preview.sheet(renderer, coat, "\(dir)/sheet.png")
    exit(0)
}
if let path = arg("--icon") {
    Preview.icon(renderer, coat, to: path)
    exit(0)
}
if let path = arg("--panel-shot") {
    MainActor.assumeIsolated { ControlPanel.snapshot(to: path) }
    exit(0)
}
if let dir = arg("--sim") {
    try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    Sim.run(renderer: renderer, coat: coat, outDir: dir)
    exit(0)
}
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let controller = AppController(renderer: renderer)
app.delegate = controller
app.run()
