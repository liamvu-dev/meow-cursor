import SwiftUI

// 「調整體型」頁：一鍵體型和滑桿。滑桿照 Physique.groups 產生，欄位增減不用改這裡。

/// 一鍵體型。values 的鍵是 Physique.Field 的 id，沒寫的欄位用這隻貓的標準值，認不得的 id 會略過。
struct PanelPreset: Identifiable {
    let id: String, values: [String: Float]
    var title: String { tr("preset.\(id)") }
    // Fork: presets are full physiques built on Physique.chibi, all 11
    // fields spelled out. The upstream values were absolute numbers tuned
    // around a home of 1, so on the chibi home (girth 1.86, leg 0.50,
    // head 1.38) they inverted: "chubby" set girth 1.5, slimmer than the
    // default cat, and "kitten" shrank the head and eyes. Spelling out
    // every field also makes a preset land the same on a cat whose home
    // is still the old standard shape; double-clicking a slider still
    // returns that cat to its own home.
    static let all = [
        PanelPreset(id: "kitten", values: ["head": 1.45, "eye": 1.60, "ear": 0.85, "earSpread": 1.18, "neck": 0.72, "length": 0.60, "girth": 1.70, "leg": 0.45, "legThick": 1.80, "tail": 0.75, "tailThick": 1.45]),
        PanelPreset(id: "chubby", values: ["head": 1.38, "eye": 1.50, "ear": 1.0, "earSpread": 1.18, "neck": 0.70, "length": 0.60, "girth": 1.95, "leg": 0.45, "legThick": 2.10, "tail": 1.05, "tailThick": 1.95]),
        PanelPreset(id: "legs", values: ["head": 1.25, "eye": 1.35, "ear": 1.0, "earSpread": 1.05, "neck": 1.05, "length": 0.95, "girth": 1.15, "leg": 1.30, "legThick": 0.85, "tail": 1.10, "tailThick": 1.10]),
        PanelPreset(id: "tail", values: ["head": 1.38, "eye": 1.50, "ear": 1.0, "earSpread": 1.18, "neck": 0.78, "length": 0.64, "girth": 1.70, "leg": 0.50, "legThick": 2.0, "tail": 1.30, "tailThick": 2.20]),
    ]
    func physique(on home: Physique) -> Physique {
        var p = home
        for f in Physique.fields { if let v = values[f.id] { p[keyPath: f.path] = min(f.range.upperBound, max(f.range.lowerBound, v)) } }
        return p
    }
}

extension Physique {
    /// 百分比看起來一樣就當作一樣
    func looksLike(_ o: Physique) -> Bool { Physique.fields.allSatisfy { abs(self[keyPath: $0.path] - o[keyPath: $0.path]) < 0.004 } }
}
extension Coat {
    /// 這隻貓的標準體型（cats/<id>.json 沒寫就全部是 1）。要用還沒套設定的 Coat 來問。
    var homePhysique: Physique { physique ?? Physique() }
}
extension Settings {
    /// 調整某隻貓的體型；全部回到標準就把紀錄拿掉
    func reshape(_ cat: Coat, _ p: Physique) {
        let next = p.looksLike(cat.homePhysique) ? nil : p
        if physiques[cat.id] != next { physiques[cat.id] = next }
    }
}

struct ShapePage: View {
    /// 還沒套設定的貓
    let cat: Coat, art: PanelArt
    @ObservedObject var settings: Settings
    /// 正在拖滑桿；這時候小圖先不重畫
    @Binding var dragging: Bool
    @Environment(\.panelTheme) private var theme
    private static let percent: CGFloat = 44
    /// 名稱那兩欄照語言決定多寬，剩下的給滑桿
    private var side: CGFloat { PanelType.room([tr("preset")] + Physique.groups.map(\.title), hand: 16, gap: 12, 78...106) }
    private var name: CGFloat { PanelType.room(Physique.fields.map(\.title), 68...104) }

    private var now: Physique { settings.dressed(cat).homePhysique }

    var body: some View {
        let home = cat.homePhysique, now = now
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Text(tr("preset")).font(PanelType.hand(16)).lineLimit(1).minimumScaleFactor(0.7).frame(width: side, alignment: .leading)
                ForEach(PanelPreset.all) { preset($0, home: home, now: now).frame(maxWidth: .infinity) }
            }
            HStack(spacing: 0) {
                Text(tr("standard")).font(PanelType.note).foregroundStyle(Color(theme.soft)).frame(maxWidth: .infinity)
            }
            .padding(.leading, side + name).padding(.trailing, Self.percent).padding(.top, PanelGap.s).accessibilityHidden(true)
            VStack(spacing: 10) {
                ForEach(Physique.groups) { g in
                    HStack(alignment: .top, spacing: 0) {
                        Text(g.title).font(PanelType.hand(16)).lineLimit(1).minimumScaleFactor(0.7).frame(width: side, height: 38, alignment: .leading)
                        VStack(spacing: 0) { ForEach(g.fields) { slider($0, home: home, now: now) } }
                    }
                }
            }
            .padding(.top, 2)
        }
    }

    private func preset(_ p: PanelPreset, home: Physique, now: Physique) -> some View {
        let target = p.physique(on: home), on = now.looksLike(target), go = { settings.reshape(cat, target) }
        var coat = settings.dressed(cat); coat.physique = target
        return Button(action: go) {
            VStack(spacing: 2) {
                if let s = art.preset(coat, p.id) { StickerImage(image: s.image, size: s.size).frame(width: 92, height: 86, alignment: .bottom) }
                Text(p.title).font(PanelType.label).lineLimit(1).minimumScaleFactor(0.7)
            }
            .padding(.top, PanelGap.xs).padding(.bottom, 7).padding(.horizontal, 6)
            .overlay(YarnLoop(shown: on))
        }
        .buttonStyle(StickerStyle()).keyOperable(go)
        .accessibilityLabel(tr("preset.apply", p.title)).accessibilityAddTraits(on ? .isSelected : [])
    }

    private func slider(_ f: Physique.Field, home: Physique, now: Physique) -> some View {
        let v = now[keyPath: f.path], h = home[keyPath: f.path], same = abs(v - h) < 0.004
        return HStack(spacing: 0) {
            Text(f.title).font(PanelType.label).minimumScaleFactor(0.7).frame(width: name, alignment: .leading)
            ButtonSlider(title: f.title, value: v, range: f.range, home: h, set: { x in
                var p = self.now; p[keyPath: f.path] = x; settings.reshape(cat, p)
            }, editing: { dragging = $0 })
            Text("\(Int((v * 100).rounded()))%").font(PanelType.note.weight(same ? .regular : .semibold).monospacedDigit())
                .foregroundStyle(Color(same ? theme.soft : theme.ink)).frame(width: Self.percent, alignment: .trailing).accessibilityHidden(true)
        }
        .lineLimit(1).frame(height: 38)
    }
}

/// 精簡滑桿：把手是毛衣鈕扣，標準值固定在正中間，偏離多少就拉出多長的毛線。
struct ButtonSlider: View {
    let title: String, value: Float, range: ClosedRange<Float>, home: Float
    let set: (Float) -> Void, editing: (Bool) -> Void
    /// 拖曳開始時手和鈕扣的距離；nil 表示沒在拖
    @State private var grip: CGFloat?
    /// 雙擊回標準後，這次按住不放的移動不算
    @State private var ignore = false
    @State private var hover = false
    @FocusState private var focused: Bool
    @EnvironmentObject private var input: PanelInput
    @Environment(\.panelTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var still
    private static let pad: CGFloat = 14, knob: CGFloat = 24, snap: CGFloat = 7, step: Float = 0.02

    /// 左半邊是最小到標準、右半邊是標準到最大，所以每條的標準值都對齊
    static func place(_ v: Float, _ r: ClosedRange<Float>, _ home: Float) -> CGFloat {
        let k = v < home ? 0.5 * (v - r.lowerBound) / max(1e-4, home - r.lowerBound) : 0.5 + 0.5 * (v - home) / max(1e-4, r.upperBound - home)
        return CGFloat(clamp01(k))
    }
    static func value(at k: CGFloat, _ r: ClosedRange<Float>, _ home: Float) -> Float {
        let k = clamp01(Float(k))
        return k < 0.5 ? r.lowerBound + (home - r.lowerBound) * k * 2 : home + (r.upperBound - home) * (k - 0.5) * 2
    }
    private func put(_ v: Float) {
        let n = abs(v - home) < 0.004 ? home : min(range.upperBound, max(range.lowerBound, (v * 100).rounded() / 100))
        if n != value { set(n) }
    }

    // Split into track/drag sub-expressions: the whole body in one
    // expression timed out the type checker on the Intel CI runner
    // (run 24, 2027-01-01). Semantics unchanged.
    @ViewBuilder
    private func track(w: CGFloat, mid: CGFloat, x: CGFloat, c: CGFloat, height: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            // 每一條都畫一段，上下接起來就是一條「標準」縫線
            Rectangle().fill(Color(theme.soft, 0.45)).frame(width: 1.5, height: height).offset(x: c - 0.75)
            SeamShape().stroke(Color(theme.soft, 0.8), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [4, 5]))
                .frame(width: w, height: height).offset(x: Self.pad)
            YarnThread(shape: SeamShape(), width: 3).frame(width: max(0.1, abs(x - c)), height: height).offset(x: min(x, c)).opacity(abs(x - c) > 1 ? 1 : 0)
            SewingButton(angle: Double(x - c) / 26).frame(width: Self.knob, height: Self.knob)
                .shadow(color: .black.opacity(hover || grip != nil ? 0.32 : 0.18), radius: hover ? 4 : 1.5, y: hover ? 2 : 1)
                .scaleEffect(hover || grip != nil ? 1.14 : 1).position(x: x, y: mid)
        }
    }

    private func drag(w: CGFloat, x: CGFloat, c: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0).onChanged { e in
            if grip == nil && !ignore {
                if PanelInput.clicks >= 2 { ignore = true; put(home); return }
                // 抓在鈕扣上就跟著手走，點在線上就直接跳過去
                grip = abs(e.startLocation.x - x) < Self.knob * 0.7 ? x - e.startLocation.x : 0
                editing(true)
            }
            guard let grip else { return }
            let at = e.location.x + grip
            put(abs(at - c) < Self.snap ? home : Self.value(at: (at - Self.pad) / w, range, home))
        }.onEnded { _ in
            ignore = false
            if grip != nil { grip = nil; editing(false) }
        }
    }

    var body: some View {
        GeometryReader { g in
            let w: CGFloat = g.size.width - Self.pad * 2
            let mid: CGFloat = g.size.height / 2
            let x: CGFloat = Self.pad + w * Self.place(value, range, home)
            let c: CGFloat = Self.pad + w / 2
            track(w: w, mid: mid, x: x, c: c, height: g.size.height)
                .animation(still || grip != nil ? nil : .spring(duration: 0.3, bounce: 0.15), value: value)
                .contentShape(Rectangle())
                .gesture(drag(w: w, x: x, c: c))
        }
        .onHover { hover = $0 }
        // 拖到一半換頁或關窗時收不到放手
        .onDisappear { if grip != nil { grip = nil; editing(false) } }
        .focusable(interactions: .edit).focused($focused).focusEffectDisabled()
        .onKeyPress(keys: [.leftArrow, .downArrow]) { _ in nudge(-1); return .handled }
        .onKeyPress(keys: [.rightArrow, .upArrow]) { _ in nudge(1); return .handled }
        .onKeyPress(keys: [.space, .return]) { _ in put(home); return .handled }
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color(theme.ink), lineWidth: 2).opacity(focused && input.keyboard ? 1 : 0).allowsHitTesting(false))
        .help(tr("standard.double"))
        .accessibilityElement().accessibilityLabel(title).accessibilityValue("\(Int((value * 100).rounded()))%")
        .accessibilityAdjustableAction { nudge($0 == .increment ? 2 : -2) }
        .accessibilityAction(named: tr("standard.back")) { put(home) }
    }
    /// 一次 2%，跨過標準值時停一下
    private func nudge(_ n: Float) {
        let next = value + n * Self.step
        put((value - home) * (next - home) < -1e-6 ? home : next)
    }
}

/// 毛衣鈕扣
struct SewingButton: View {
    var angle: Double = 0
    /// 不給就用主題色
    var fill: V3?
    @Environment(\.panelTheme) private var theme
    var body: some View {
        Canvas { g, s in
            // Split locals with explicit types: the combined form
            // timed out the type checker on the Intel CI runner
            // (run 26, 2027-01-01). Semantics unchanged.
            let c = CGPoint(x: s.width / 2, y: s.height / 2)
            let r: CGFloat = min(s.width, s.height) / 2 - 1
            let body: V3 = fill ?? theme.solid
            let mark: V3
            if let fill {
                mark = PanelTheme.lum(fill) > 0.35 ? V3(0, 0, 0) : V3(1, 1, 1)
            } else {
                mark = theme.onSolid
            }
            func ring(_ k: CGFloat) -> Path {
                let d: CGFloat = 2 * r * k
                return Path(ellipseIn: CGRect(x: c.x - r * k, y: c.y - r * k, width: d, height: d))
            }
            g.fill(ring(1), with: .color(Color(body)))
            g.stroke(ring(0.72), with: .color(Color(mark, 0.45)), lineWidth: 1)
            g.stroke(ring(0.96), with: .color(Color(theme.ink, 0.55)), lineWidth: 1)
            for i in 0..<4 {
                let a: Double = angle + .pi / 4 + Double(i) * .pi / 2
                let p = CGPoint(x: c.x + CGFloat(cos(a)) * r * 0.33,
                                y: c.y + CGFloat(sin(a)) * r * 0.33)
                g.fill(Path(ellipseIn: CGRect(x: p.x - 1.5, y: p.y - 1.5, width: 3, height: 3)), with: .color(Color(mark)))
            }
        }
    }
}
