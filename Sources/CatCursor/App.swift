import AppKit
import Combine

/// Wires settings, brain, desktop layer, and the settings panel.
final class AppController: NSObject, NSApplicationDelegate {
    private let renderer: Renderer, settings = Settings.shared, startup = Startup(.system)
    private let brain = Brain()
    private lazy var desktop = Desktop(renderer: renderer, brain: brain)
    private lazy var panel = ControlPanel(settings: settings, startup: startup) { [weak self] in self?.brain.play($0) }
    private var bag = Set<AnyCancellable>()

    init(renderer: Renderer) { self.renderer = renderer }

    func applicationDidFinishLaunching(_ n: Notification) {
        let byHand = !Startup.openedAtLogin
        apply(); _ = panel; startup.begin(.standard)
        settings.objectWillChange.receive(on: DispatchQueue.main).sink { [weak self] in self?.apply() }.store(in: &bag)
        if byHand, !UserDefaults.standard.bool(forKey: "launchedOnce") {
            UserDefaults.standard.set(true, forKey: "launchedOnce"); panel.show()
        }
    }
    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows: Bool) -> Bool { panel.show(); return true }
    func applicationWillTerminate(_ n: Notification) { desktop.stop() }

    private func apply() {
        desktop.coat = .black
        brain.physique = Physique.chibi
        desktop.markerStyle = settings.marker
        desktop.effectsEnabled = settings.effects
        desktop.hiddenFromCapture = settings.capture
        brain.scale = Float(settings.scale)
        brain.restEnabled = settings.rest
        if settings.paused { if desktop.running { desktop.stop() } } else if !desktop.running { desktop.start() }
    }
}
