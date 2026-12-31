import AppKit
import simd

private typealias D2 = SIMD2<Double>

/// 指數平滑的係數。dt 再大也不會過衝，dt = 0 就是不動。
private func ease(_ dt: Float, _ tau: Float) -> Float { 1 - exp(-dt / tau) }
/// 角度取 (-π, π]
private func wrapPi(_ a: Float) -> Float { a - tau * ((a + .pi) / tau).rounded(.down) }

/// 滑鼠狀態 → 貓的動作。純計算，不碰視窗，所以可以用腳本模擬。
final class Brain {
    /// 1 單位等於幾 pt（貓的大小）
    var scale: Float = 58
    var restEnabled = true
    /// 體型：頭或耳朵變大時，貓要站遠一點才不會擋到點擊點
    var physique = Physique() { didSet { if physique != oldValue { room = Brain.room(physique) } } }
    private var room = Brain.room(Physique())

    // MARK: 手感參數
    private let sitAt = 4.0, groomAt = 9.0, lieAt = 16.0, sleepAt = 25.0 // 坐下要比 lookAway 晚，站著轉回來才坐
    private let dragStart = 5.0          // 按住移動幾 pt 算拖曳
    private let stillRadius = 3.0        // 抖動在這個範圍內算沒動
    private static let ballZ: Float = 0.17 // 毛線球中心離地高度（單位）
    private let ropeLength = 13.0        // 移動超過這個距離才改變朝向

    // MARK: 位置與朝向
    private var started = false
    private var pointer = D2(0, 0), root = D2(0, 0)
    private var yaw: Float = -.pi / 4, yawVel: Float = 0, yawTarget: Float = -.pi / 4
    /// 朝向用的「繩子」尾端：被指標拖著走，所以來回小抖動不會轉向
    private var tailEnd = D2(0, 0)
    private var facingRight = true
    private var dragBlend: Float = 0
    /// 身體往前伸長的動作（倒下、伸懶腰、趴睡）要多退開幾單位，才不會壓住點擊點
    private var backOff: Float = 0

    // MARK: 步態
    private var gait: Float = 0, gaitSpeed: Float = 0, moving: Float = 0, run: Float = 0

    // MARK: 計時
    private var clock: Double = 0
    private var stillPoint = D2(0, 0), idle: Double = 0, rest: Double = 0
    private var busyT: Double = 0
    private var nextBlink: Double = 2, blinkT: Double = 1, seed: UInt64 = 7

    // MARK: 按鍵
    private var wasDown = (false, false, false)
    private var press: Mode?, pressT: Float = 0, pressed: Float = 0
    private var downPoint = D2(0, 0), dragging = false
    private var yarnAngle: Float = 0
    private var clickAge: Float = -1

    // MARK: 滾動、喵、晃動、伸懶腰、試播
    private var rollLeft: Float = 0, spin: Float = 0, spinVel: Float = 0
    private var meowT: Float?
    private var shake = ShakeDetector()
    private var shakeMode: Mode?, shakeT: Float = 0, shakeSpin: Float = 0, shakeRest: D2?
    private var napping = false, wantStretch = false, stretching = false
    private var playing: Mode?, playT: Float = 0, playPoint = D2(0, 0)

    // MARK: 過場
    private var mode: Mode = .move, modeT: Float = 0, side: Float = -1
    private var last = Pose(), delta = Pose(), blendAge: Float = 1, blendTime: Float = 0.2, unrolling = false

    /// 控制面板的動作試播
    func play(_ mode: Mode) {
        playing = mode; playT = 0; playPoint = pointer
        press = nil; dragging = false; rollLeft = 0; meowT = nil; shakeMode = nil; stretching = false
        if [.pawL, .pawR, .both].contains(mode) { clickAge = 0 }
        if mode == .roll { spin = 0; spinVel = 8 }
        if self.mode == mode { restart(0.15) }
    }

    func update(_ f: InputFrame) -> CatFrame {
        // 髒資料一律擋在門口，後面就不用再檢查
        let raw = f.dt.isFinite ? min(max(f.dt, 0), 1) : 0, dt = min(raw, 0.1), step = Double(raw)
        var now = D2(Double(f.pointer.x), Double(f.pointer.y))
        if !(now.x.isFinite && now.y.isFinite) { now = pointer }
        let unit = Double(max(scale.isFinite ? scale : 58, 1))
        if !started {
            started = true; pointer = now; stillPoint = now; tailEnd = now
            root = now - offset(yaw) * unit; last = Anim.stand(AnimContext())
        }
        let moved = now - pointer; pointer = now
        clock += step

        updateIdle(step, busy: f.busy)
        updateButtons(f, dt)
        updateScroll(f.scroll, raw: raw, dt: dt)
        updateShake(moved, dt)
        if f.volumeChanged, press == nil { wake(); if (meowT ?? 1) > 0.4 { meowT = 0; if mode == .meow { restart(0.08) } } }
        updatePlay(dt)

        // ---- 選模式，換了就記下差值 ----
        let next = pickMode()
        if napping, ![.lie, .sleep].contains(next) { wantStretch = true }
        napping = playing == nil && [.lie, .sleep].contains(next)
        if next != mode {
            restart(blendFor(from: mode, to: next)); unrolling = mode == .roll && next == .move; mode = next
            side = facingRight ? -1 : 1
        } else { modeT += dt }
        blendAge += dt

        updateYaw(dt)
        let before = root
        follow(unit, raw)
        updateGait(root - before, unit, raw)
        updateYarn(moved, unit, dt)
        updateBlink(step)

        // ---- 姿勢 ----
        var c = AnimContext()
        c.time = Float(clock.truncatingRemainder(dividingBy: 200 * .pi)) // 動作頻率都是 0.01 的倍數，接得起來
        c.gait = gait; c.run = run; c.moving = moving; c.spin = spin; c.side = side; c.leg = physique.leg
        c.press = pressed; c.blink = bump(Float(blinkT) / 0.16)
        c.target = reach((pointer - root) / unit)
        var p = pose(c)
        if blendAge <= dt { delta = difference(last, p) }
        // 從球裡起身：先滾正，再伸展開
        let k = 1 - smooth(unrolling ? blendTime * 0.35 : 0, blendTime, blendAge)
        let turn = unrolling ? 1 - smooth(0, blendTime * 0.6, blendAge) : k
        let pitch = delta.pitch * turn; p = p + delta * k; p.pitch += pitch - delta.pitch * k
        last = p

        // ---- 輸出 ----
        var o = CatFrame()
        o.pose = p; o.yaw = yaw; o.mode = mode
        o.root = CGPoint(x: root.x, y: root.y)
        o.effects = effects()
        // 拖檔案、進度條、選取文字時不畫毛線球，免得蓋住；動作不變，拖檔案時看起來是推著檔案走
        o.yarn = mode == .drag && !f.carrying; o.yarnAngle = yarnAngle
        if clickAge >= 0 { o.clickAge = clickAge; clickAge += raw; if clickAge > 10 { clickAge = -1 } }
        let calm = mode == .sleep || mode == .lie || (mode == .move && idle > sitAt + 2)
        o.active = !(calm && modeT > 1 && blendAge > blendTime && moving < 0.01 && abs(yawVel) < 0.02 && idle > 1)
        // 睡熟了：Zzz 剛開始那 2.7 秒還沒有循環，所以晚一點
        if !o.active, playing == nil, press == nil, mode == .sleep, modeT > 3.5 { o.nap = (side, Double(c.time), Double(modeT) - 0.6) }
        return o
    }

    // MARK: - 輸入

    private func wake() { idle = 0; rest = 0 }

    private func updateIdle(_ dt: Double, busy: Bool) {
        if simd_distance(pointer, stillPoint) > stillRadius {
            stillPoint = pointer; wake()
        } else { idle += dt; rest += dt }
        busyT = busy ? busyT + dt : 0
        if busy || !restEnabled { rest = 0 }
    }

    private func updateButtons(_ f: InputFrame, _ dt: Float) {
        let down = (f.left, f.right, f.middle)
        func hit(_ m: Mode) {
            playing = nil; meowT = nil; rollLeft = 0; shakeMode = nil; stretching = false; shake.reset()
            if mode == m { restart(0.05) }
            press = m; pressT = 0; pressed = 1; clickAge = 0; wake()
        }
        pressT += dt
        if down.0 && !wasDown.0 { hit(.pawL); downPoint = pointer; dragging = false }
        if down.1 && !wasDown.1 { hit(.pawR) }
        if down.2 && !wasDown.2 { hit(.both) }
        wasDown = down

        if down.0, press == .pawL, !dragging, simd_distance(pointer, downPoint) > dragStart { dragging = true }
        if !down.0, dragging { dragging = false; if press == .pawL { press = nil } } // 拖完直接放手，不補拍
        guard let m = press else { return }
        let held = m == .pawL ? down.0 : m == .pawR ? down.1 : down.2
        if held { pressed = 1; wake(); return }
        // 快點一下只按住 1–2 幀，也要演完整拍再收手
        if pressT < (m == .both ? 0.45 : 0.18) { return }
        pressed = m == .both ? 0 : max(0, pressed - dt / 0.12)
        if pressed == 0 {
            // 另一顆還按著就換回那顆
            press = down.0 ? .pawL : down.1 ? .pawR : down.2 ? .both : nil
            if press != nil { pressT = 0; pressed = 1 }
        }
    }

    private func updateScroll(_ scroll: Float, raw: Float, dt: Float) {
        rollLeft = max(0, rollLeft - raw)
        if scroll.isFinite, scroll != 0, press == nil {
            // 滾一格也要看得出在轉，滾很快也不能轉到看不清
            let v = min(max(abs(scroll) / max(raw, 1 / 120) / (0.3 * max(scale, 1)), 6), 15)
            if mode != .roll { spin = 0; spinVel = 0 }
            spinVel += ((scroll > 0 ? v : -v) - spinVel) * max(ease(dt, 0.05), 0.2)
            rollLeft = 0.25; playing = nil; meowT = nil; shakeMode = nil; stretching = false; wake()
        } else if rollLeft < 0.18, playing != .roll { spinVel *= 1 - ease(dt, 0.12) }
        spin = wrapPi(spin + spinVel * dt)
    }

    private func updateShake(_ moved: D2, _ dt: Float) {
        if press != nil || rollLeft > 0 { shake.reset() }
        shake.add(pointer, moved, clock)
        if playing == nil, let kind = shake.kind(clock), shakeMode != .dizzy, shakeMode != kind {
            shakeMode = kind; shakeT = 0; shakeSpin = 0; shakeRest = nil; meowT = nil; stretching = false
        }
        guard let m = shakeMode else { return }
        shakeT += dt
        let shaking = shake.active(clock)
        if m == .dizzy, shaking, shakeT > 0.45 { shakeT = 0.45; shakeSpin = wrapPi(shakeSpin + 17 * dt) } // 還在晃就繼續轉
        // 停下來之後再動、或直接走遠，就立刻起來跟上
        if shaking { shakeRest = nil } else if shakeRest == nil, idle > 0.08 { shakeRest = pointer }
        let left = shakeRest.map { simd_distance(pointer, $0) > 8 } ?? (abs(pointer.x - shake.center) > shake.reach || abs(pointer.y - shake.centerY) > shake.reach)
        if left { shakeMode = nil; shake.reset() }
        else if shakeT > (m == .purr ? 2.1 : 2.65) {
            wake(); shakeT = 0
            if m == .purr, shaking { restart(0.15) } else { shakeMode = nil } // 還在輕晃就再呼嚕一輪
        }
    }

    private func updatePlay(_ dt: Float) {
        if let t = meowT { meowT = t + dt > 0.8 ? nil : t + dt }
        guard let m = playing else { return }
        playT += dt
        if playT < 0.6 { playPoint = pointer } // 剛按完面板按鈕手會晃，先不算
        let length: [Mode: Float] = [.move: 2.6, .pawL: 0.75, .pawR: 0.75, .both: 1.3, .drag: 2.2, .load: 2.6, .roll: 1.6,
                                     .meow: 0.8, .purr: 2.1, .dizzy: 2.65, .sleep: 4, .stretch: 1.4]
        if playT > length[m] ?? 3 || simd_distance(pointer, playPoint) > 24 { playing = nil; wake() }
    }

    // MARK: - 選模式

    private func pickMode() -> Mode {
        if let m = playing { return m }
        if let m = press { return m == .pawL && dragging ? .drag : m }
        if rollLeft > 0 { return .roll }
        if let m = shakeMode { return m }
        if meowT != nil { return .meow }
        if idle < 0.15 { stretching = false; return .move }
        if busyT > 0 { stretching = false; return .load }
        // 睡醒後找空檔伸懶腰
        if stretching {
            if mode != .stretch || modeT < 1.4 { return .stretch }
            stretching = false; wantStretch = false; rest = 0.6
        } else if wantStretch, restEnabled, idle > 0.5 { stretching = true; return .stretch }
        switch rest {
        case ..<sitAt: return .move
        case ..<groomAt: return .sit
        case ..<(groomAt + 3): return .groom
        case ..<lieAt: return .sit
        case ..<sleepAt: return .lie
        default: return .sleep
        }
    }

    private func restart(_ time: Float) { blendAge = 0; blendTime = time; modeT = 0 }

    private func blendFor(from a: Mode, to b: Mode) -> Float {
        switch b {
        case .pawL, .pawR, .drag: return 0.07
        case .both: return 0.09
        case .move: return a == .roll ? 0.32 : [.pawL, .pawR, .meow].contains(a) ? 0.10 : 0.18
        case .roll: return 0.14
        case .dizzy, .meow, .purr: return 0.12
        case .sit, .load, .groom, .stretch: return 0.35
        case .lie, .sleep: return 0.7
        }
    }

    // MARK: - 位置與朝向

    /// 點擊點相對貓腳底的位置（單位）。數字是避開頭、耳朵、手的外緣量出來的。
    private func offset(_ yaw: Float) -> D2 {
        // (sin 對應的角度, x, y)：-90 面向觀眾、0 側面、90 背對
        let table: [(Float, Double, Double)] = [(-90, 0, -0.27), (-60, 0.31, -0.22), (-30, 0.52, -0.07), (0, 0.60, 0.10),
                                                (25, 0.58, 0.28), (50, 0.52, 0.50),
                                                // 沿著臉的前面往上，過了耳尖再從頭頂滑過去。走直線會穿過耳朵，擋住點擊點
                                                (58, 0.525, 0.78), (64, 0.515, 1.04), (68, 0.47, 1.13), (72, 0.39, 1.17),
                                                (82, 0.19, 1.175), (90, 0, 1.14)]
        let deg = asin(max(-1, min(1, sin(yaw)))) * 180 / .pi, sign: Double = cos(yaw) < 0 ? -1 : 1
        var i = 0
        while i < table.count - 2, deg > table[i + 1].0 { i += 1 }
        let a = table[i], b = table[i + 1], k = Double(clamp01((deg - a.0) / (b.0 - a.0)))
        // 拖曳時點擊點是毛線球的中心，放在地上推
        let g = Rig.project(V3(0.50 * cos(yaw), 0.50 * sin(yaw), Brain.ballZ)), d = Double(dragBlend)
        let away = D2(Double(cos(yaw)), Double(sin(yaw) * Rig.sinB)) * Double(backOff) + bodyRoom(yaw)
        let free = D2((a.1 + (b.1 - a.1) * k) * sign, a.2 + (b.2 - a.2) * k) + away
        return free + (D2(Double(g.x), Double(g.y)) - free) * d
    }

    /// 頭和耳朵比標準體型往前、往上、往旁邊多出多少（單位），ear 是只算耳尖的部分
    private static func room(_ q: Physique) -> (front: Float, top: Float, wide: Float, ear: Float) {
        let neck: Float = 0.35 * (q.neck - 1) + 0.12 * (q.head - 1)
        // Fork cone ear tip local z 0.360 at spread 1 (base centre 0.145,
        // spread lowers it) vs original 0.314, so the tip-height delta is
        // head*(0.145 + 0.215*ear ...) - 0.314. Shorter than the previous
        // crossed-triangle ear (0.398), so less top room is needed.
        // The old formula left the click point ~0.08 units (~5pt at scale
        // 58) closer to the ear at back yaw than designed; measured
        // click-to-ear screen distance at std physique was 0.015 units
        // (sim_room_ear.py), now 0.087.
        let ear: Float = q.head * (0.145 + (0.215 - 0.10 * max(0, q.earSpread - 1)) * q.ear) - 0.314
        let side: Float = 0.110 + 0.096 * q.ear + 0.16 * (q.earSpread - 1)
        return (max(-0.03, 0.52 * neck + 0.25 * (q.head - 1)), max(-0.25, 0.34 * (q.leg - 1) + 0.85 * neck + ear),
                max(0, q.head * side - 0.206), max(0, ear))
    }
    /// offset 的表是標準體型量的；頭多出多少，就多讓多少
    private func bodyRoom(_ yaw: Float) -> D2 {
        let back: Float = max(0, sin(yaw))
        let x: Float = cos(yaw) * (room.front + room.wide * back)
        let y: Float = sin(yaw) * Rig.sinB * room.front + back * room.top * Rig.cosB
        return D2(Double(x), Double(y))
    }

    /// 停下幾秒後轉回斜前方，看得到臉
    static let lookAway = 3.0
    private func updateYaw(_ dt: Float) {
        // 指標拖著繩子走，繩子的方向就是朝向
        var rope = pointer - tailEnd
        let len = simd_length(rope)
        if len > ropeLength + 0.5 {
            rope /= len; tailEnd = pointer - rope * ropeLength
            if abs(rope.x) > 0.25, shakeMode == nil { facingRight = rope.x > 0 }
            // 畫面上下被壓扁，換回地面的方向
            var a = Float(atan2(rope.y / Double(Rig.sinB), abs(rope.x))) * 180 / .pi
            if mode == .drag { a = min(a, 30) }
            let t = (facingRight ? a : 180 - a) * .pi / 180
            if abs(wrapPi(t - yawTarget)) > 0.2 { yawTarget = t }
        }
        let quarter: Float = facingRight ? -50 : -130
        switch mode {
        case .move where idle < Brain.lookAway, .pawL, .pawR, .meow: break
        case .drag: if sin(yawTarget) > 0.52 { yawTarget = (facingRight ? 30 : 150) * .pi / 180 }
        case .both: yawTarget = (facingRight ? -72 : -108) * .pi / 180 // 轉向觀眾，兩隻手才都看得到
        case .roll: yawTarget = (facingRight ? -40 : -140) * .pi / 180
        default: yawTarget = quarter * .pi / 180
        }
        // 走最短的方向；但左右反向時不從背後轉，從面向觀眾那側過去
        func chart(_ a: Float) -> Float { let w = wrapPi(a); return w > .pi / 2 ? w - tau : w } // (-270°, 90°]
        let short = wrapPi(yawTarget - yaw)
        let diff = abs(short) > 1.75 ? chart(yawTarget) - chart(yaw) : short
        // 臨界阻尼，dt 再大也穩定
        guard dt > 0 else { return }
        let omega: Float = 26, x = omega * dt, e = 1 / (1 + x + 0.48 * x * x + 0.235 * x * x * x)
        let temp = (yawVel - omega * diff) * dt
        let nv = (yawVel - omega * temp) * e, left = (-diff + temp) * e
        yawVel = max(-18, min(18, nv))
        yaw = chart(yaw + max(-18 * dt, min(18 * dt, diff + left)))
        if abs(diff) < 1e-3, abs(yawVel) < 1e-2 { yaw = chart(yawTarget); yawVel = 0 }
        dragBlend += ((mode == .drag ? 1 : 0) - dragBlend) * ease(dt, 0.05)
        if dragBlend < 1e-3 { dragBlend = 0 }
        let far: Float = [.dizzy: 0.36 + (room.ear + room.wide) * 1.1, .stretch: 0.24, .sleep: 0.10, .lie: 0.06][mode] ?? 0
        backOff += (far - backOff) * ease(dt, press != nil ? 0.03 : 0.10)
        if abs(far - backOff) < 1e-3 { backOff = far }
    }

    private func follow(_ unit: Double, _ dt: Float) {
        let goal = pointer - offset(yaw) * unit
        // 手要碰得到點擊點，所以按著的時候跟得更緊
        root += (goal - root) * Double(ease(dt, press != nil ? 0.02 : 0.05))
        if simd_distance(root, goal) < 0.02 { root = goal }
    }

    private func updateGait(_ d: D2, _ unit: Double, _ dt: Float) {
        guard dt > 0 else { return }
        // 螢幕位移換回地面距離，順著身體的方向才算步伐，倒退就倒著走
        let g = V2(Float(d.x / unit), Float(d.y / unit) / Rig.sinB), f = V2(cos(yaw), sin(yaw))
        let along = simd_dot(g, f), across = abs(g.x * f.y - g.y * f.x)
        let dist = (abs(along) + across * 0.5) * (along < -across * 0.5 ? -1 : 1)
        gaitSpeed += (abs(dist) / dt - gaitSpeed) * ease(dt, 0.05)
        run += (smooth(2.2, 3.6, gaitSpeed) - run) * ease(dt, 0.08)
        moving += (smooth(0.12, 0.5, gaitSpeed) - moving) * ease(dt, 0.045)
        if gaitSpeed < 0.01 { gaitSpeed = 0; if moving < 0.005 { moving = 0 } }
        // 一個循環走幾單位，要跟 Anim.walk / run 的步幅一致才不會滑步；太快時限制頻率，不然腿會閃
        // Fork: stride scales with Physique.leg (see AnimContext.leg), so the
        // cycle does too; short legs may cycle faster (cap / sqrt(leg)) since
        // each step is smaller. leg = 1 keeps the original numbers exactly.
        // Walk stride uses Anim.gaitScale (sqrt(leg) for stub legs) while
        // run still scales by leg, so the cycle lerps between the two.
        let leg = max(physique.leg, 0.25)
        let cycle = lerp(0.25 / 0.6 * Anim.gaitScale(leg), 0.46 / 0.42 * leg, run), cap = lerp(6.5, 8, run) / sqrt(leg)
        let r = abs(dist) / dt / cycle, knee = cap * 0.8
        let rate = r < knee ? r : knee + cap * 0.2 * (1 - exp(-(r - knee) / (cap * 0.2)))
        gait += (dist < 0 ? -rate : rate) * min(dt, 0.1)
        if playing == .move || playing == .drag { // 試播：原地走給你看
            run = playing == .move ? smooth(1.2, 1.5, playT) : 0; moving = 1; gait += 2 * min(dt, 0.1)
        }
        gait -= gait.rounded(.down)
    }

    /// 毛線球的半徑（pt），unit 是貓的大小。Marker 畫的也用這個，才滾得準
    static func ballRadius(_ unit: Double) -> Double { max(unit * 0.2, 8) }
    private func updateYarn(_ moved: D2, _ unit: Double, _ dt: Float) {
        guard mode == .drag else { return }
        let radius = Brain.ballRadius(unit)
        let dir: Float = facingRight ? -1 : 1
        var d = Float(simd_length(moved) / radius)
        if playing == .drag { d += 5 * dt }
        // 往反方向拖（還沒轉身）時球要反著滾
        let back = moved.x * (facingRight ? 1 : -1) < -abs(moved.y)
        yarnAngle = wrapPi(yarnAngle + min(d, 1.2) * (back ? -dir : dir))
    }

    private func updateBlink(_ dt: Double) {
        blinkT += dt; nextBlink -= dt
        if nextBlink <= 0 {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            nextBlink = 2.2 + Double(seed >> 40) / Double(1 << 24) * 3.5; blinkT = 0
        }
    }

    /// 把點擊點換算回貓座標：同一個螢幕點對應一條視線，取離肩膀最近的那點，手才伸得自然。
    private func reach(_ s: D2) -> V3 {
        let sx = Float(s.x), sy = Float(s.y), cs = cos(yaw), sn = sin(yaw)
        func onRay(_ z: Float) -> V3 {
            let wy = (sy - z * Rig.cosB) / Rig.sinB
            return V3(sx * cs + wy * sn, -sx * sn + wy * cs, z)
        }
        /// 指標衝太快時手臂最多伸這麼長
        func limit(_ q: V3, _ from: V3, _ most: Float) -> V3 {
            let d = q - from, l = simd_length(d); return l > most ? from + d * (most / l) : q
        }
        if mode == .drag { return limit(onRay(Brain.ballZ), V3(0.2, 0, 0.25), 0.6) }
        let shoulder = V3(0.2, mode == .pawR ? -0.07 : 0.07, 0.36 + 0.34 * (physique.leg - 1))
        let a = onRay(0), b = onRay(1) - a
        let more = max(0, room.top) // 頭大、腿長時點擊點比較遠，手也要伸得比較長
        let q = onRay(max(0.035, min(1.1 + more, simd_dot(shoulder - a, b) / simd_dot(b, b))))
        // 手掌中心退一點，讓指尖剛好壓在點擊點上
        let d = q - shoulder, l = max(simd_length(d), 1e-3)
        return limit(q - d / l * 0.03, shoulder, 0.8 + more)
    }

    // MARK: - 姿勢

    private func pose(_ c: AnimContext) -> Pose {
        let t = playing != nil ? playT : modeT
        switch mode {
        case .move: return Anim.move(c)
        case .pawL, .pawR:
            var c = c
            if playing != nil { c.press = 1 - smooth(0.5, 0.65, t) }
            return Anim.paw(c, t: playing != nil ? t : pressT, left: mode == .pawL)
        case .both: return Anim.both(c, t: t)
        case .drag: return Anim.drag(c)
        case .load: return Anim.load(c)
        case .roll: return Anim.roll(c)
        case .meow: return Anim.meow(c, t: playing != nil ? t : meowT ?? 0)
        case .purr: return Anim.purr(c, t: playing != nil ? t : shakeT)
        case .dizzy:
            var p = Anim.dizzy(c, t: playing != nil ? t : shakeT)
            if playing == nil { p.yaw += shakeSpin * (1 - smooth(0.55, 0.9, shakeT)) }
            return p
        case .sit: return Anim.sit(c)
        case .groom: return Anim.groom(c, t: t)
        case .lie: return Anim.lie(c)
        case .sleep: return Anim.sleep(c)
        case .stretch: return Anim.stretch(c, t: t)
        }
    }

    /// 兩個姿勢的差。翻滾與原地轉只取一圈以內，才不會倒轉好幾圈。
    private func difference(_ a: Pose, _ b: Pose) -> Pose {
        var d = a - b
        d.roll = wrapPi(d.roll); d.yaw = wrapPi(d.yaw); d.pitch = wrapPi(d.pitch)
        // 球還在滾的話，順著滾的方向收尾
        if abs(spinVel) > 1 {
            if spinVel > 0, d.pitch > 1.2 { d.pitch -= tau } else if spinVel < 0, d.pitch < -1.2 { d.pitch += tau }
        }
        return d
    }

    private func effects() -> [Effect] {
        let t = playing != nil ? playT : modeT
        switch mode {
        case .purr: return [Effect(kind: .hearts, t: t)]
        case .sleep: return t > 0.6 ? [Effect(kind: .zzz, t: t - 0.6)] : []
        case .meow: return [Effect(kind: .meow, t: playing != nil ? t : meowT ?? 0)]
        case .load: return [Effect(kind: .loadDots, t: t)]
        case .dizzy:
            let s = playing != nil ? playT : shakeT
            return s < 0.6 ? [Effect(kind: .shakeLines, t: t)] : s < 2.4 ? [Effect(kind: .stars, t: s - 0.6)] : []
        case .move where busyT > 0.15: return [Effect(kind: .loadDots, t: Float(busyT))] // 邊走也看得出系統在忙
        default: return []
        }
    }
}

/// 用水平方向的來回次數與速度判斷晃動。
private struct ShakeDetector {
    private struct Turn { var time: Double, x: Double, swing: Double }
    private var turns: [Turn] = []
    private var dir: Double = 0, edge: Double = 0, travelY: [(Double, Double)] = []
    private(set) var center: Double = 0, centerY: Double = 0, reach: Double = 100

    mutating func reset() { turns = []; dir = 0; travelY = [] }

    mutating func add(_ p: D2, _ moved: D2, _ now: Double) {
        if dir == 0 { if moved.x != 0 { dir = moved.x > 0 ? 1 : -1; edge = p.x }; return }
        travelY.append((now, abs(moved.y))); travelY.removeAll { now - $0.0 > 1.3 }
        if (p.x - edge) * dir >= 0 { edge = p.x } else if abs(p.x - edge) > 10 {
            turns.append(Turn(time: now, x: edge, swing: abs(edge - (turns.last?.x ?? edge))))
            dir = -dir; edge = p.x
            if turns.count > 1 {
                center = (turns[turns.count - 1].x + turns[turns.count - 2].x) / 2; centerY = p.y
                reach = turns[turns.count - 1].swing * 0.7 + 45
            }
        }
        turns.removeAll { now - $0.time > 1.3 }
    }

    func active(_ now: Double) -> Bool { turns.last.map { now - $0.time < 0.28 } ?? false }

    /// 要連續來回、每一趟差不多長、大致在原地、而且以水平為主，才算晃動
    func kind(_ now: Double) -> Mode? {
        guard active(now), turns.count >= 5 else { return nil }
        let s = turns.suffix(4).map(\.swing), most = s.max()!, least = s.min()!, sum = s.reduce(0, +)
        guard least > 14, least > most * 0.35 else { return nil }
        let n = turns.count, drift = abs((turns[n - 1].x + turns[n - 2].x) - (turns[n - 4].x + turns[n - 3].x)) / 2
        guard drift < sum / 4 else { return nil }
        let time = turns[n - 1].time - turns[n - 5].time
        guard time > 0.01, travelY.filter({ $0.0 >= turns[n - 5].time }).reduce(0, { $0 + $1.1 }) < sum * 0.6 else { return nil }
        // 晃動的節奏很平均；逐行閱讀那種「慢慢過去、快速回來」不算
        let gaps = (n - 4..<n).map { turns[$0].time - turns[$0 - 1].time }
        guard gaps.min()! > gaps.max()! * 0.45 else { return nil }
        let speed = sum / time
        if speed > 1000, sum / 4 > 70 { return .dizzy }
        return .purr
    }
}
