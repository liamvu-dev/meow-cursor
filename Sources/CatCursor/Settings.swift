import Foundation

/// User settings, stored in UserDefaults. Bad values fall back to defaults.
/// Only the essentials remain: size, click marker, effects, rest
/// behaviour, capture hiding, pause, language, panel size.
final class Settings: ObservableObject {
    static let shared = Settings()
    static let defaultScale: Double = 87
    static let scaleRange: ClosedRange<Double> = defaultScale * 0.5...defaultScale * 2

    private enum Key {
        static let scale = "scale", marker = "marker", effects = "effects", rest = "rest"
        static let capture = "capture", paused = "paused", language = "language", panel = "panelSize"
    }
    private let store: UserDefaults?

    @Published var scale: Double = Settings.defaultScale {
        didSet {
            let ok = Settings.clampScale(scale)
            if ok != scale { scale = ok } else { store?.set(scale, forKey: Key.scale) }
        }
    }
    @Published var marker: MarkerStyle = .laser { didSet { store?.set(marker.rawValue, forKey: Key.marker) } }
    @Published var effects = true { didSet { store?.set(effects, forKey: Key.effects) } }
    @Published var rest = true { didSet { store?.set(rest, forKey: Key.rest) } }
    /// Hide the cat from screenshots, recordings, and screen sharing.
    @Published var capture = false { didSet { store?.set(capture, forKey: Key.capture) } }
    @Published var language: Language? { didSet { L10n.choice = language; store?.set(language?.rawValue, forKey: Key.language) } }
    var panelSize: CGSize? { didSet { if let s = panelSize, s != oldValue { store?.set([Double(s.width), Double(s.height)], forKey: Key.panel) } } }
    @Published var paused = false { didSet { store?.set(paused, forKey: Key.paused) } }

    init(store: UserDefaults? = .standard) {
        self.store = store
        guard let s = store else { return }
        if let v = Settings.number(s.object(forKey: Key.scale)), v >= 36 { _scale = Published(initialValue: Settings.clampScale(v)) }
        if let v = (s.object(forKey: Key.marker) as? String).flatMap(MarkerStyle.init) { _marker = Published(initialValue: v) }
        if let v = Settings.bool(s.object(forKey: Key.effects)) { _effects = Published(initialValue: v) }
        if let v = Settings.bool(s.object(forKey: Key.rest)) { _rest = Published(initialValue: v) }
        if let v = Settings.bool(s.object(forKey: Key.capture)) { _capture = Published(initialValue: v) }
        if let v = (s.object(forKey: Key.language) as? String).flatMap(Language.init) { _language = Published(initialValue: v); L10n.choice = v }
        if let v = s.array(forKey: Key.panel)?.compactMap(Settings.number), v.count == 2 { panelSize = CGSize(width: v[0], height: v[1]) }
        if let v = Settings.bool(s.object(forKey: Key.paused)) { _paused = Published(initialValue: v) }
    }

    static func clampScale(_ v: Double) -> Double {
        v.isFinite ? min(scaleRange.upperBound, max(scaleRange.lowerBound, v)) : defaultScale
    }
    private static func isBool(_ n: NSNumber) -> Bool { CFGetTypeID(n) == CFBooleanGetTypeID() }
    private static func number(_ v: Any?) -> Double? {
        guard let n = v as? NSNumber, !isBool(n), n.doubleValue.isFinite else { return nil }
        return n.doubleValue
    }
    private static func bool(_ v: Any?) -> Bool? {
        guard let n = v as? NSNumber, isBool(n) else { return nil }
        return n.boolValue
    }
}
