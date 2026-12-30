import Foundation

/// 動作試播：每個動作叫什麼、怎麼觸發、演多久、預覽用的姿勢。Animations.swift 有改時只要改這個檔。
struct PanelAction: Identifiable {
    let mode: Mode
    /// 預覽演幾秒
    let length: Float
    /// 貼紙縮圖取第幾秒、貓朝哪
    let still: Float, yaw: Float
    var id: Mode { mode }
    /// 叫什麼、怎麼觸發
    var title: String { tr("action.\(mode.rawValue)") }
    var trigger: String { tr("trigger.\(mode.rawValue)") }
}

enum PanelMotion {
    struct Row: Identifiable { let id: String, actions: [PanelAction]; var title: String { tr("row.\(id)") } }

    private static func deg(_ d: Float) -> Float { d * .pi / 180 }
    static let rows: [Row] = [
        Row(id: "click", actions: [
            PanelAction(mode: .pawL, length: 0.9, still: 0.2, yaw: deg(-52)),
            PanelAction(mode: .pawR, length: 0.9, still: 0.2, yaw: deg(-128)),
            PanelAction(mode: .both, length: 1.4, still: 0.5, yaw: deg(-78)),
            PanelAction(mode: .drag, length: 2.6, still: 0.4, yaw: deg(-35)),
        ]),
        Row(id: "move", actions: [
            PanelAction(mode: .roll, length: 1.8, still: 0.80, yaw: deg(-62)),
            PanelAction(mode: .meow, length: 0.9, still: 0.4, yaw: deg(-65)),
            PanelAction(mode: .purr, length: 2.1, still: 0.3, yaw: deg(-110)),
            PanelAction(mode: .dizzy, length: 2.7, still: 1.3, yaw: deg(-120)),
            PanelAction(mode: .load, length: 3.2, still: 0.1, yaw: deg(-80)),
        ]),
        Row(id: "idle", actions: [
            PanelAction(mode: .sit, length: 2.6, still: 0, yaw: deg(-60)),
            PanelAction(mode: .groom, length: 3.0, still: 1.0, yaw: deg(-55)),
            PanelAction(mode: .lie, length: 2.6, still: 0, yaw: deg(-130)),
            PanelAction(mode: .sleep, length: 3.6, still: 0, yaw: deg(-55)),
            PanelAction(mode: .stretch, length: 1.4, still: 0.6, yaw: deg(-150)),
        ]),
    ]
    /// 沒在演的時候：站著
    static let idle = PanelAction(mode: .move, length: 0, still: 0, yaw: deg(-36))
    static func action(_ m: Mode) -> PanelAction? { rows.lazy.flatMap(\.actions).first { $0.mode == m } }

    /// 畫花紋時站著不動，才畫得準；看背後時尾巴撇到旁邊，不要擋住背
    static func posing(yaw: Float) -> Pose {
        var p = Anim.stand(AnimContext()); p.tailPitch = 0.55; p.tailCurl = 0.06; p.tailYawCurl = 0
        p.tailYaw = 1.25 * smooth(0.2, 0.9, sin(yaw)); return p
    }

    /// 某個動作演到第 t 秒的姿勢
    static func pose(_ mode: Mode, t: Float, time: Float, blink: Float = 0, leg: Float = 1) -> Pose {
        var c = AnimContext(); c.time = time; c.blink = blink; c.leg = leg // Fork: preview gestures scale with leg, like Brain
        switch mode {
        case .move: return Anim.stand(c)
        case .pawL, .pawR: c.press = 1; return Anim.paw(c, t: t, left: mode == .pawL)
        case .both: return Anim.both(c, t: t)
        case .drag: c.moving = 1; c.gait = t * 1.8; return Anim.drag(c)
        case .load: return Anim.load(c)
        case .roll: c.spin = t * 7; return Anim.roll(c)
        case .meow: return Anim.meow(c, t: t)
        case .purr: return Anim.purr(c, t: t)
        case .dizzy: return Anim.dizzy(c, t: t)
        case .sit: return Anim.sit(c)
        case .groom: return Anim.groom(c, t: t)
        case .lie: return Anim.lie(c)
        case .sleep: return Anim.sleep(c)
        case .stretch: return Anim.stretch(c, t: t)
        }
    }
    /// 拖曳時毛線球的位置（貓座標）
    static let ballAt = AnimContext().target + V3(0.12, 0, 0)

    static func effect(_ mode: Mode) -> Effect.Kind? {
        switch mode {
        case .purr: return .hearts
        case .sleep: return .zzz
        case .meow: return .meow
        case .dizzy: return .stars
        case .load: return .loadDots
        default: return nil
        }
    }
}
