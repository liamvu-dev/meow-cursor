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

    // MARK: Fork realistic locomotion (docs/fork-motion-realism.md)
    // Ground units: 1 unit ~= cat standing height/body length on screen.
    // The cat has its own speed limit no matter how fast the pointer
    // moves; velocity, acceleration, jerk and yaw rate are all capped,
    // so direction reversals arc over time instead of flipping.
    private enum Motion {
        static let perceptionDelay = 0.07   // s, sensory/motor delay before chasing
        static let maxWalk: Double = 2.4    // units/s
        static let maxRun: Double = 6.2     // units/s, hard cap (539 pt/s at scale 87)
        static let maxPress: Double = 7.0   // pounce toward a click, still finite
        static let maxDrag: Double = 5.4
        static let accel: Double = 12       // units/s^2
        static let brake: Double = 16
        static let jerk: Double = 90        // units/s^3, acceleration continuity
        static let steerTau = 0.12
        static let arriveTau = 0.42
        static let yawAccel: Float = 12     // rad/s^2
    }

    // MARK: 位置與朝向
    private var started = false
    private var pointer = D2(0, 0), root = D2(0, 0)
    private var yaw: Float = -.pi / 4, yawVel: Float = 0, yawTarget: Float = -.pi / 4
    /// 朝向用的「繩子」尾端：被指標拖著走，所以來回小抖動不會轉向
    private var tailEnd = D2(0, 0)
    private var facingRight = true
    private var dragBlend: Float = 0
    // Physical locomotion state (ground units/s). Root is screen pt.
    private var vel = D2(0, 0), accel = D2(0, 0), desiredVel = D2(0, 0)
    private var goalDelta = D2(0, 0)       // ground units, root -> goal
    private var pointerHistory: [(Double, D2)] = []
    private var pointerVel = D2(0, 0)      // ground units/s, smoothed
    private var perceivedSmooth: D2?       // low-passed perceived pointer (locomotion goal)
    private var headLead: Float = 0, lean: Float = 0, leanVel: Float = 0
    // Gaze/head tracking, decoupled from body locomotion (user
    // 2026-12-31): eyes saccade to the cursor promptly, head turns
    // faster than the body but with angular speed/acceleration caps
    // and an anatomical over-shoulder limit, so a cursor behind the
    // cat never snaps the head 180 degrees -- head reaches its limit,
    // body turns underneath, relative angle unwinds.
    private var gazeHeadYaw: Float = 0, gazeHeadYawVel: Float = 0
    private var gazePitch: Float = 0, gazePitchVel: Float = 0
    private var eyeYaw: Float = 0, eyeYawVel: Float = 0
    private var eyePitch: Float = 0, eyePitchVel: Float = 0
    private var gazeBearing: Float = -.pi / 4
    private var turnLean: Float = 0, turnLeanVel: Float = 0
    private var tailLag: Float = 0, tailLagVel: Float = 0
    private var crouch: Float = 0, crouchVel: Float = 0
    private var stillT: Double = 0, startT: Double = -1
    private var runLatch = false, movingLatch = false
    // Wake-up sequence: lift head -> stretch -> stand -> speed ramp.
    private var wakeT: Double = -1, wakeFrom: Mode = .sleep
    private var wakeLift = 0.30, wakeStretch = 0.85, wakeStand = 0.25, wakeRamp = 1.1
    /// 身體往前伸長的動作（倒下、伸懶腰、趴睡）要多退開幾單位，才不會壓住點擊點
    private var backOff: Float = 0
    // Arrival anchor: once the pointer has stopped and the cat is close,
    // the goal pointer + facing freeze. Without this the goal
    // (pointer - offset(yaw)) rotates as the cat turns, the cat chases
    // its own rotating goal, and it orbits the click point forever at
    // ~1.3 u/s instead of settling (measured 2026-12-31: 8.2 units of
    // path in 20 s of stationary mouse, yaw swinging 1.26 rad, rest
    // clock never starting). `settled` = anchored, velocity exactly 0,
    // root/yaw locked; only breathing/blink/idle poses move after that.
    private var anchorPointer: D2?
    private var anchorYaw: Float = 0
    private var settled = false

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
        let modeBefore = mode
        updatePerception(now, unit, step)
        updateIdle(step, busy: f.busy)
        updateButtons(f, dt)
        updateScroll(f.scroll, raw: raw, dt: dt)
        updateShake(moved, dt)
        if f.volumeChanged, press == nil { wake(); if (meowT ?? 1) > 0.4 { meowT = 0; if mode == .meow { restart(0.08) } } }
        updatePlay(dt)
        updateWakeTrigger(modeBefore, moved, dt)

        // ---- 選模式，換了就記下差值 ----
        let next = pickMode()
        if napping, ![.lie, .sleep].contains(next), wakeT < 0 { wantStretch = true }
        napping = playing == nil && [.lie, .sleep].contains(next)
        if next != mode {
            restart(blendFor(from: mode, to: next)); unrolling = mode == .roll && next == .move; mode = next
            side = facingRight ? -1 : 1
        } else { modeT += dt }
        blendAge += dt

        let before = root
        follow(unit, raw)
        updateYaw(dt)
        updateGaze(dt, unit)
        updateSecondary(dt)
        if simd_length(vel) > 0.5 { idle = 0; rest = 0 } // still chasing: rest clock starts on arrival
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
        applySecondary(&p)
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
        o.active = !(calm && modeT > 1 && blendAge > blendTime && moving < 0.01 && abs(yawVel) < 0.02 && idle > 1 && simd_length(vel) < 0.01 && wakeT < 0)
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
        if wakeT >= 0 {
            if wakeT < wakeLift { return wakeFrom }
            if wakeT < wakeLift + wakeStretch { return .stretch }
            if wakeT < wakeLift + wakeStretch + wakeStand { return .move }
        }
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
        // Fork: transitions take visible time (anticipation / settle),
        // paw actions stay quickest so clicks still feel responsive.
        switch b {
        case .pawL, .pawR, .drag: return 0.10
        case .both: return 0.12
        case .move: return a == .roll ? 0.38 : [.pawL, .pawR, .meow].contains(a) ? 0.14 : [.sit, .groom, .lie, .sleep, .stretch].contains(a) ? 0.30 : 0.22
        case .roll: return 0.16
        case .dizzy, .meow, .purr: return 0.16
        case .sit, .load, .groom: return 0.45
        case .stretch: return 0.40
        case .lie, .sleep: return 0.85
        }
    }

    // MARK: - Perception, wake-up, secondary motion

    private func groundDelta(_ screen: D2, _ unit: Double) -> D2 {
        D2(screen.x / unit, screen.y / (unit * Double(Rig.sinB)))
    }

    /// The locomotion target is the pointer as perceived ~70 ms ago
    /// (trained-cat limb response latency is 50-70 ms; untrained
    /// 100-300 ms -- see docs/fork-motion-realism.md). Click paw
    /// targets and the marker still use the live pointer, so click
    /// accuracy is not delayed, only the body's chase.
    private func updatePerception(_ now: D2, _ unit: Double, _ dt: Double) {
        pointerHistory.append((clock, now))
        while pointerHistory.count > 2, pointerHistory[1].0 <= clock - Motion.perceptionDelay - 0.25 {
            pointerHistory.removeFirst()
        }
        if let old = pointerHistory.first(where: { $0.0 >= clock - 0.12 }) ?? pointerHistory.first {
            let span = max(clock - old.0, 0.001)
            var v = groundDelta(now - old.1, unit) / span
            let sp = simd_length(v)
            if sp > Motion.maxRun { v *= Motion.maxRun / sp }
            pointerVel += (v - pointerVel) * Double(ease(Float(dt), 0.07))
        }
    }

    private func perceivedPointer() -> D2 {
        let t = clock - Motion.perceptionDelay
        var best = pointerHistory.first?.1 ?? pointer
        for (time, p) in pointerHistory {
            if time <= t { best = p } else { break }
        }
        return best
    }

    /// Waking is a sequence, not a state flip: ear/head lift, stretch
    /// (pandiculation), stand/settle, then a walk->run speed ramp.
    /// Sitting/grooming cats get a shorter version. A click can still
    /// interrupt with a paw, but body speed stays capped by the ramp.
    private func updateWakeTrigger(_ modeBefore: Mode, _ moved: D2, _ dt: Float) {
        if wakeT >= 0 {
            wakeT += Double(dt)
            if wakeT > wakeLift + wakeStretch + wakeStand + wakeRamp { wakeT = -1 }
            return
        }
        guard playing == nil, press == nil, idle < 0.15,
              simd_length(moved) > 0.5 else { return }
        switch modeBefore {
        case .sleep:
            wakeFrom = .sleep; wakeLift = 0.30; wakeStretch = 0.85; wakeStand = 0.25; wakeRamp = 1.1
        case .lie:
            wakeFrom = .lie; wakeLift = 0.25; wakeStretch = 0.60; wakeStand = 0.22; wakeRamp = 0.9
        case .sit, .groom:
            wakeFrom = modeBefore; wakeLift = 0.18; wakeStretch = 0; wakeStand = 0.22; wakeRamp = 0.7
        default:
            return
        }
        wakeT = 0; wantStretch = false; stretching = false
    }

    /// Speed cap multiplier from wake-up stage and start anticipation.
    private func speedCapFactor() -> Double {
        var f = 1.0
        if wakeT >= 0 {
            let standEnd = wakeLift + wakeStretch + wakeStand
            if wakeT < wakeLift + wakeStretch { f = 0 }
            else if wakeT < standEnd {
                f = (Motion.maxWalk / Motion.maxRun) * smoothD(0, 1, (wakeT - wakeLift - wakeStretch) / max(wakeStand, 0.01))
            } else {
                let r = smoothD(0, 1, (wakeT - standEnd) / wakeRamp)
                f = Motion.maxWalk / Motion.maxRun + (1 - Motion.maxWalk / Motion.maxRun) * r
            }
        }
        if startT >= 0, startT < 0.16 {
            f *= 0.15 + 0.85 * smoothD(0, 1, startT / 0.16)
        }
        return f
    }

    private func lerpD(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
    private func smoothD(_ a: Double, _ b: Double, _ x: Double) -> Double {
        let t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t)
    }

    /// Springs for lean / turn bank / tail lag / crouch: parts start
    /// and stop at different times (follow-through, overlapping
    /// action), with a little overshoot when settling.
    private func updateSecondary(_ dt: Float) {
        guard dt > 0 else { return }
        let facing = D2(Double(cos(yaw)), Double(sin(yaw)))
        let longAccel = Float(simd_dot(accel, facing))
        let latAccel = Float(accel.x * facing.y - accel.y * facing.x)
        func spring(_ x: inout Float, _ v: inout Float, _ target: Float, _ k: Float, _ damp: Float) {
            v += ((target - x) * k - v * damp) * dt
            x += v * dt
        }
        spring(&lean, &leanVel, max(-0.16, min(0.16, longAccel * 0.012)), 55, 9)
        spring(&turnLean, &turnLeanVel, max(-0.22, min(0.22, -yawVel * Float(simd_length(vel)) * 0.018 - latAccel * 0.006)), 48, 8.5)
        spring(&tailLag, &tailLagVel, max(-0.55, min(0.55, -yawVel * 0.16 - latAccel * 0.010)), 28, 6)
        var crouchTarget: Float = 0
        if startT >= 0, startT < 0.20 { crouchTarget = bump(Float(startT) / 0.20) }
        if wakeT >= wakeLift + wakeStretch, wakeT < wakeLift + wakeStretch + wakeStand + 0.15 {
            crouchTarget = max(crouchTarget, 0.7)
        }
        if simd_length(vel) > 2.5, longAccel < -6 { crouchTarget = max(crouchTarget, 0.55) } // braking settle
        spring(&crouch, &crouchVel, crouchTarget, 70, 10)
        if settled {
            // No residual spring sway once planted.
            if abs(lean) < 0.002 { lean = 0; leanVel = 0 }
            if abs(turnLean) < 0.002 { turnLean = 0; turnLeanVel = 0 }
            if abs(tailLag) < 0.004 { tailLag = 0; tailLagVel = 0 }
            if abs(crouch) < 0.002 { crouch = 0; crouchVel = 0 }
        }
        if startT >= 0 { startT += Double(dt); if startT > 0.45 { startT = -1 } }
    }

    /// How much gaze overrides the pose's authored head orientation.
    private func gazeWeight() -> Float {
        switch mode {
        case .sleep, .roll, .dizzy, .purr: return 0
        case .groom: return 0.2
        case .lie: return 0.6
        case .load: return 0.5
        case .stretch: return wakeT >= 0 ? 0.7 : 0.4
        default: return 1
        }
    }

    private func updateGaze(_ dt: Float, _ unit: Double) {
        guard dt > 0 else { return }
        if mode == .sleep || mode == .roll || mode == .dizzy || mode == .purr {
            // Eyes closed / spinning: gaze state freezes, eye offset
            // decays; on wake the head lifts toward the cursor from
            // wherever it was, at the capped rate.
            eyeYaw += (0 - eyeYaw) * ease(dt, 0.08); eyePitch += (0 - eyePitch) * ease(dt, 0.08)
            eyeYawVel = 0; eyePitchVel = 0; gazeHeadYawVel = 0; gazePitchVel = 0
            return
        }
        let delta = groundDelta(pointer - root, unit)
        let dist = simd_length(delta)
        if dist > 0.18 { gazeBearing = Float(atan2(delta.y, delta.x)) }
        // Head relative yaw: clamp to over-shoulder limit +-115 deg.
        // Cats can turn the head far, but a face pointing straight
        // back through the body reads broken; body catches up instead.
        let relTarget = max(-2.0, min(2.0, wrapPi(gazeBearing - yaw)))
        let err = relTarget - gazeHeadYaw
        // Behind-the-back turns a bit slower than front tracking.
        var rateCap: Float = abs(wrapPi(gazeBearing - yaw)) > 1.6 ? 3.0 : 4.5
        if mode == .lie { rateCap = min(rateCap, 1.8) }
        if settled, abs(err) < 0.01 {
            gazeHeadYaw = relTarget; gazeHeadYawVel = 0
        } else {
            let desiredVel = max(-rateCap, min(rateCap, err / 0.09))
            let dv = max(-22 * dt, min(22 * dt, desiredVel - gazeHeadYawVel))
            gazeHeadYawVel += dv
            gazeHeadYaw += gazeHeadYawVel * dt
            if gazeHeadYaw > 2.0 { gazeHeadYaw = 2.0; gazeHeadYawVel = min(gazeHeadYawVel, 0) }
            if gazeHeadYaw < -2.0 { gazeHeadYaw = -2.0; gazeHeadYawVel = max(gazeHeadYawVel, 0) }
        }
        // Pitch: look down at a near cursor, level at a far one.
        let pitchTarget = max(-0.5, min(0.4, Float(-0.45 * atan2(0.66, max(dist, 0.3)))))
        let pErr = pitchTarget - gazePitch
        if settled, abs(pErr) < 0.01 {
            gazePitch = pitchTarget; gazePitchVel = 0
        } else {
            let desiredVel = max(-3.0, min(3.0, pErr / 0.10))
            let dv = max(-18 * dt, min(18 * dt, desiredVel - gazePitchVel))
            gazePitchVel += dv
            gazePitch = max(-0.55, min(0.45, gazePitch + gazePitchVel * dt))
        }
        // Eyes: saccade-like, prompt but not teleporting; residual
        // bearing after head orientation, clamped to eye travel.
        let eyeTarget = max(-0.5, min(0.5, wrapPi(gazeBearing - yaw - gazeHeadYaw)))
        let eErr = eyeTarget - eyeYaw
        if settled, abs(eErr) < 0.005 {
            eyeYaw = eyeTarget; eyeYawVel = 0
        } else {
            let desiredVel = max(-12.0, min(12.0, eErr / 0.045))
            let dv = max(-160 * dt, min(160 * dt, desiredVel - eyeYawVel))
            eyeYawVel += dv
            eyeYaw = max(-0.5, min(0.5, eyeYaw + eyeYawVel * dt))
        }
        let eyePTarget = max(-0.35, min(0.35, pitchTarget - gazePitch))
        let epErr = eyePTarget - eyePitch
        if settled, abs(epErr) < 0.005 {
            eyePitch = eyePTarget; eyePitchVel = 0
        } else {
            let desiredVel = max(-10.0, min(10.0, epErr / 0.045))
            let dv = max(-140 * dt, min(140 * dt, desiredVel - eyePitchVel))
            eyePitchVel += dv
            eyePitch = max(-0.35, min(0.35, eyePitch + eyePitchVel * dt))
        }
    }

    private func applySecondary(_ p: inout Pose) {
        let w = gazeWeight()
        if w > 0 {
            p.headYaw = lerp(p.headYaw, gazeHeadYaw, w)
            p.headPitch = lerp(p.headPitch, gazePitch, w * 0.85)
            p.lookY += eyeYaw * 0.06 * w
            p.lookZ += eyePitch * 0.05 * w
        }
        p.roll += turnLean
        p.chest.x -= lean * 0.35; p.head.x -= lean * 0.5; p.hip.x += lean * 0.15
        p.hip.z -= crouch * 0.035; p.chest.z -= crouch * 0.05; p.head.z -= crouch * 0.04
        p.arch += crouch * 0.04
        p.tailYaw += tailLag; p.tailYawCurl += tailLag * 0.45
        if mode == .move || mode == .meow {
            let facing = D2(Double(cos(yaw)), Double(sin(yaw)))
            let longAccel = Float(simd_dot(accel, facing))
            p.earBack += min(0.35, Float(simd_length(vel)) * 0.035 + max(0, longAccel) * 0.008)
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
    /// Body yaw follows the velocity (or the goal when slow), with a
    /// speed-dependent yaw-rate cap and angular-acceleration cap:
    /// at run speed a 180-degree reversal arcs over ~1 s instead of
    /// flipping. The head leads the turn (headLead spring target is
    /// set here, applied in applySecondary).
    private func updateYaw(_ dt: Float) {
        let speed = simd_length(vel)
        let quarter: Float = facingRight ? -50 : -130
        var target = yawTarget
        switch mode {
        case .both:
            target = (facingRight ? -72 : -108) * .pi / 180
        case .roll:
            target = (facingRight ? -40 : -140) * .pi / 180
        case .drag:
            if speed > 0.3 { target = Float(atan2(vel.y, vel.x)) }
            else if simd_length(goalDelta) > 0.35 { target = Float(atan2(goalDelta.y, goalDelta.x)) }
            if sin(target) > 0.52 { target = (facingRight ? 30 : 150) * .pi / 180 }
        case .move, .pawL, .pawR, .meow:
            // Cursor close and well off-axis (circling the cat): turn
            // the body to face it instead of only following velocity,
            // so the head is not left pinned at its over-shoulder
            // limit while gaze falls behind.
            if simd_length(goalDelta) < 1.0, abs(wrapPi(gazeBearing - yaw)) > 0.8 {
                target = gazeBearing
            } else if speed > 0.3 { target = Float(atan2(vel.y, vel.x)) }
            else if simd_length(goalDelta) > 0.35 { target = Float(atan2(goalDelta.y, goalDelta.x)) }
            else if idle > Brain.lookAway { target = quarter * .pi / 180 }
        default:
            if idle > Brain.lookAway || [.sit, .groom, .lie, .sleep, .load].contains(mode) {
                target = quarter * .pi / 180
            }
        }
        // Anchored (arrival / pointer-on-body retreat): facing is the
        // frozen anchor direction. No lookAway body turn, no velocity
        // chasing -- that feedback loop was the sway/orbit. The head
        // still glances toward the viewer once settled.
        if anchorPointer != nil, ![.both, .roll, .drag].contains(mode) {
            target = anchorYaw
        }
        yawTarget = target
        if abs(cos(yaw)) > 0.25, shakeMode == nil { facingRight = cos(yaw) > 0 }
        let diff = wrapPi(yawTarget - yaw)
        // Head/eyes look into the turn before the body gets there.
        var leadTarget = max(-0.5, min(0.5, diff * 0.38))
        if settled {
            leadTarget = max(-0.35, min(0.35, wrapPi(quarter * .pi / 180 - yaw) * 0.35))
        }
        headLead += (leadTarget - headLead) * ease(dt, 0.055)
        guard dt > 0 else { return }
        if settled, abs(diff) < 0.02 {
            // Planted: snap the last fraction of a degree and lock, so
            // yaw does not creep asymptotically forever.
            yaw = yawTarget; yawVel = 0
        }
        let rateCap: Float = anchorPointer != nil ? 2.0
            : [.sit, .groom, .lie, .sleep, .load].contains(mode) ? 1.6
            : speed < 0.5 ? 3.6 : speed < Motion.maxWalk ? 3.4 : 3.2
        if !(settled && abs(diff) < 0.02) {
            let desiredYawVel = max(-rateCap, min(rateCap, diff / 0.16))
            let dv = max(-Motion.yawAccel * dt, min(Motion.yawAccel * dt, desiredYawVel - yawVel))
            yawVel += dv
            yaw = wrapPi(yaw + yawVel * dt)
        }
        if abs(diff) < 1e-3, abs(yawVel) < 1e-2 { yawVel = 0 }
        if settled, abs(diff) < 0.01 { yawVel = 0 }
        dragBlend += ((mode == .drag ? 1 : 0) - dragBlend) * ease(dt, 0.05)
        if dragBlend < 1e-3 { dragBlend = 0 }
        let far: Float = [.dizzy: 0.36 + (room.ear + room.wide) * 1.1, .stretch: 0.24, .sleep: 0.10, .lie: 0.06][mode] ?? 0
        backOff += (far - backOff) * ease(dt, press != nil ? 0.03 : 0.10)
        if abs(far - backOff) < 1e-3 { backOff = far }
    }

    /// Physical follow: steering toward a desired velocity (arrive +
    /// pointer-velocity feedforward), with acceleration, brake and
    /// jerk caps and a hard max speed. The cat lags, arcs and settles
    /// like a body; it can never teleport after a fast flick.
    private func follow(_ unit: Double, _ dt: Float) {
        let perceived = perceivedPointer()
        // Extra low-pass on the chase goal: rapid up/down wiggling
        // around the cat is watched, not chased reversal-for-reversal.
        if let ps = perceivedSmooth {
            perceivedSmooth = ps + (perceived - ps) * Double(ease(dt, 0.09))
        } else { perceivedSmooth = perceived }
        // Pointer inside the body's clearance (mouse point on the cat):
        // the retreat direction must be chosen ONCE and held with
        // hysteresis. Re-deciding from the current yaw every frame is
        // what made the cat sway/hunt on the spot (measured: orbiting
        // at 2.3 u/s, yaw swinging 1.4 rad, never settling).
        let pointerGround = groundDelta(pointer - root, unit)
        let insideBody = simd_length(pointerGround) < 0.80
        var goal = (perceivedSmooth ?? perceived) - offset(yaw) * unit
        goalDelta = groundDelta(goal - root, unit)
        var dist = simd_length(goalDelta)
        let speed = simd_length(vel)
        if speed < 0.25 { stillT += Double(dt) } else { stillT = 0 }

        // Anchor entry: (a) pointer stopped and cat close (arrival), or
        // (b) pointer inside the body clearance (retreat). The anchor
        // freezes the facing/offset direction; the goal is then
        // anchorPointer - offset(anchorYaw), which only shifts when
        // backOff changes (lie/sleep shuffle), never from yaw feedback.
        if anchorPointer == nil, press == nil, playing == nil, wakeT < 0,
           mode == .move || mode == .meow {
            if insideBody, simd_length(pointerVel) < 1.2 {
                // Only a slow/stopped pointer on the body anchors the
                // retreat; a fast sweep through the body must not lock
                // the facing while the cat is chasing around it.
                anchorPointer = pointer; anchorYaw = yaw; settled = false
            } else if simd_length(pointerVel) < 0.2, dist < 1.2 {
                anchorPointer = pointer
                anchorYaw = dist > 0.10 ? Float(atan2(goalDelta.y, goalDelta.x)) : yaw
                settled = false
            }
        }
        if var anchor = anchorPointer {
            // While the pointer is on the body the anchor point follows
            // it (retreat direction stays frozen); once it stops, the
            // anchor stops with it and the cat settles for good.
            if insideBody, press == nil { anchor = pointer; anchorPointer = pointer }
            let pointerMoved = simd_distance(pointer, anchor)
            let pressFar = press != nil && dist > 0.35
            if (!insideBody && pointerMoved > max(6, unit * 0.07)) || pressFar || dragging
                || simd_length(pointerVel) > 2.5 {
                anchorPointer = nil; settled = false
            } else {
                goal = anchor - offset(anchorYaw) * unit
                goalDelta = groundDelta(goal - root, unit)
                dist = simd_length(goalDelta)
            }
        }
        let anchored = anchorPointer != nil

        var cap: Double
        switch mode {
        case .move, .meow: cap = Motion.maxRun
        case .pawL, .pawR, .both: cap = Motion.maxPress
        case .drag: cap = Motion.maxDrag
        default: cap = 0
        }
        if playing != nil { cap = 0 }
        // Anticipation: starting from rest toward a far goal, crouch
        // and ramp for ~0.16 s instead of launching instantly.
        if mode == .move, startT < 0, stillT > 0.25, speed < 0.25, dist > 0.8 {
            startT = 0
        }
        cap *= speedCapFactor()
        // Close maneuvering is walking, not sprinting: near the goal
        // the cat plants and turns instead of orbiting at run speed.
        if mode == .move || mode == .meow {
            cap = min(cap, lerpD(Motion.maxWalk, Motion.maxRun, smoothD(0.8, 2.2, simd_length(goal - root) / unit)))
        }
        // Retreat from a pointer on the body is a walk, never a sprint.
        if anchored, insideBody { cap = min(cap, Motion.maxWalk) }

        // Arrival deadband: close enough + slow enough = planted.
        // Velocity is zeroed exactly, root/yaw lock, legs stop. The
        // anchor stays until the pointer moves past the release
        // threshold, so sub-pixel noise cannot wake the cat.
        if anchored, press == nil, dist < 0.035, speed < 0.40 {
            settled = true
        }
        // Goal shifted under a settled cat (backOff shuffle into
        // lie/sleep, or pointer creeping on the body): re-settle.
        if settled, dist > 0.06 { settled = false }
        if settled, anchored, press == nil {
            vel = D2(0, 0); accel = D2(0, 0); desiredVel = D2(0, 0)
            goalDelta = groundDelta(goal - root, unit)
            return
        }

        var desired = D2(0, 0)
        if cap > 0, dist > 0.02 {
            let arrive = min(cap, dist / Motion.arriveTau)
            desired = goalDelta / dist * arrive
            // Feedforward only while chasing a moving pointer; anchored
            // arrival/retreat must not inherit pointer velocity noise.
            if !anchored { desired += pointerVel * 0.45 }
            let dsp = simd_length(desired)
            if dsp > cap { desired *= cap / dsp }
        }
        desiredVel = desired
        guard dt > 0 else { return }
        // Substep so jerk/accel caps behave the same at 30-120 Hz.
        let steps = max(1, Int((Double(dt) / (1.0 / 120)).rounded(.up)))
        let h = Double(dt) / Double(steps)
        for _ in 0..<steps {
            var raw = (desired - vel) / Motion.steerTau
            let opposing = simd_dot(vel, raw) < 0
            let aMax = opposing ? Motion.brake : Motion.accel
            let ra = simd_length(raw)
            if ra > aMax { raw *= aMax / ra }
            var da = raw - accel
            let dl = simd_length(da), maxDa = Motion.jerk * h
            if dl > maxDa { da *= maxDa / dl }
            accel += da
            vel += accel * h
            let sp = simd_length(vel), hard = max(cap, 0.0001)
            if sp > hard { vel *= hard / sp }
            if cap == 0, simd_length(vel) < 0.005 { vel = D2(0, 0); accel = D2(0, 0) }
            root += D2(vel.x * unit, vel.y * unit * Double(Rig.sinB)) * h
        }
        goalDelta = groundDelta(goal - root, unit)
    }

    private func updateGait(_ d: D2, _ unit: Double, _ dt: Float) {
        guard dt > 0 else { return }
        // Gait is driven by the body's actual ground velocity, so leg
        // speed always matches ground speed (no skating). Walk<->run
        // and moving use hysteresis so the gait does not flicker at a
        // threshold while accelerating or braking.
        let speed = Float(simd_length(vel))
        gaitSpeed += (speed - gaitSpeed) * ease(dt, 0.07)
        if runLatch { if speed < 2.5 { runLatch = false } }
        else if speed > 3.3 { runLatch = true }
        let runTarget: Float = runLatch ? max(0.65, smooth(2.6, 3.8, speed)) : smooth(2.6, 3.8, speed) * 0.5
        run += (runTarget - run) * ease(dt, 0.16)
        if settled { movingLatch = false }
        else if movingLatch { if speed < 0.12, abs(yawVel) < 0.5 { movingLatch = false } }
        else if speed > 0.32 || abs(yawVel) > 0.9 { movingLatch = true }
        let movingTarget: Float = movingLatch ? 1 : smooth(0.08, 0.4, speed)
        moving += (movingTarget - moving) * ease(dt, settled ? 0.05 : 0.09)
        if settled, moving < 0.01 { moving = 0; gaitSpeed = 0 }
        if gaitSpeed < 0.01 { gaitSpeed = 0; if moving < 0.005 { moving = 0 } }
        // Stride cycle matched to Anim.walk/run; turning in place also
        // steps (equivalent ground distance from yaw rate).
        let leg = max(physique.leg, 0.25)
        let cycle = lerp(0.25 / 0.6 * Anim.gaitScale(leg), 0.46 / 0.42 * leg, run), cap = lerp(6.5, 8, run) / sqrt(leg)
        let facing = D2(Double(cos(yaw)), Double(sin(yaw)))
        let along = Float(simd_dot(vel, facing))
        let turnStep = abs(yawVel) * 0.16
        let groundRate = max(abs(along), turnStep)
        let r = groundRate / cycle, knee = cap * 0.8
        let rate = r < knee ? r : knee + cap * 0.2 * (1 - exp(-(r - knee) / (cap * 0.2)))
        gait += (along < -0.05 ? -rate : rate) * min(dt, 0.1)
        if playing == .move || playing == .drag {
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
