import AppKit
import SwiftUI

/// Settings window host. One window, reused; snapshot mode renders
/// the panel offscreen for scripts/build.sh bundle verification.
final class ControlPanel {
    private let settings: Settings, startup: Startup, play: (Mode) -> Void
    private var window: NSWindow?

    init(settings: Settings, startup: Startup = Startup(), play: @escaping (Mode) -> Void) {
        self.settings = settings; self.startup = startup; self.play = play
    }

    func show() {
        startup.refresh()
        if window == nil {
            let view = PanelView(settings: settings, startup: startup, play: play)
            let w = NSWindow(contentRect: CGRect(origin: .zero, size: PanelView.size),
                             styleMask: [.titled, .closable, .miniaturizable],
                             backing: .buffered, defer: false)
            w.title = tr("app.name")
            w.contentView = NSHostingView(rootView: view)
            w.isReleasedWhenClosed = false
            w.center()
            window = w
        }
        NSApplication.shared.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    /// Offscreen panel render: writes <path> (and <path>-welcome.png
    /// alias kept for scripts/build.sh's bundle check).
    @MainActor static func snapshot(to path: String) {
        let view = PanelView(settings: Settings(store: nil), startup: Startup(pretend: true), play: { _ in })
        let host = NSHostingView(rootView: view)
        host.frame = CGRect(origin: .zero, size: PanelView.size)
        host.layoutSubtreeIfNeeded()
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
        host.cacheDisplay(in: host.bounds, to: rep)
        guard let png = rep.representation(using: .png, properties: [:]) else { return }
        let url = URL(fileURLWithPath: path)
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? png.write(to: url)
        let stem = url.deletingPathExtension().path
        try? png.write(to: URL(fileURLWithPath: stem + "-welcome.png"))
        print(path)
    }
}
