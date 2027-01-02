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
    var physique = Physique.chibi { didSet { if physique != oldValue { room = Brain.room(physique) } } }
    private var room = Brain.room(Physique.chibi)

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
        static let accel: Double = 14       // units/s^2
        static let brake: Double = 16
        static let jerk: Double = 90        // units/s^3, acceleration continuity
        static let steerTau = 0.12
        static let arriveTau = 0.42
        static let yawAccel: Float = 20     // rad/s^2 (tuned up 2026-12-31: turning felt slow)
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
    private var anchorOrigin: D2? // pointer pos where anchor engaged (retreat travel limit)
    private var anchorYaw: Float = 0
    private var anchorFast = false // anchor engaged mid-brake (overshoot), not on a settled cat
    private var settled = false
    // Ground-contact turning (user 2026-12-31: circling the cursor
    // felt like turning while being dragged, feet off the ground).
    // Measured before: cursor circling at r=1.5 units gave mean
    // lateral (sideways) velocity 0.52-0.83 u/s and stance-paw slip
    // 0.65-0.94 u/s, because desired velocity pointed straight at
    // the goal regardless of facing and yaw rotated the whole rig
    // over procedural paws. Fixes: nonholonomic drive (accelerate
    // only along facing, strong lateral friction), a planted
    // stepping turn for close circling, body-yaw hold for small
    // heading errors (head/eyes track instead), and world-space
    // stance-paw anchors while walking/running an arc.
    private var stepTurn = false
    private var turnBlend: Float = 0, turnU: Float = 0, prevYaw: Float = -.pi / 4
    private var goalBearing: Float = -.pi / 4, goalDist: Double = 0, headingErr: Float = 0
    private var pointerBearing: Float = -.pi / 4, pointerErr: Float = 0
    private var pawAnchor: [D2?] = [nil, nil, nil, nil]
    private var pawWasStance = [false, false, false, false]
    private var bodyPhase: Float = 0
    private var gaitDir: Float = 1
    // Press approach / drag grip (user 2026-12-31: clicking or
    // hold-dragging while running stretched legs long / made them
    // jump). Root causes measured on web logic: Brain.reach allowed
    // the paw target 0.8 units from the shoulder (drag 0.6) while
    // chibi front legs total 0.18 -- up to 4.4x IK reach, forearm
    // capsule stretched; and stance-paw anchors went stale across
    // press/drag, teleporting a paw up to 9.6 units in one frame on
    // release. Fixes: anatomical target clamp in reach(), the cat
    // steps closer while pressing/gripping (pressApproach scales the
    // clearance offset), grip slips with hysteresis when the pointer
    // is too far/fast, anchors re-seed while inactive.
    private var pressApproach: Float = 0
    private var pressHeldT: Float = 0
    // Paw-target slew (fork, 2027-01-02): reach() follows the pointer
    // instantly, so a pointer warp mid-press teleported the paw
    // 0.349 u in one frame. While a press/drag continues, the target
    // travels at paw speed (8 u/s); entering the mode snaps (the pose
    // blend covers it).
    private var reachSlew = V3.zero
    private var reachSlewActive = false
    private var gripBlend: Float = 0
    private var pawLiftLocal = [V3](repeating: .zero, count: 4)
    private var pawLastLocal = [V3](repeating: .zero, count: 4)
    private var pawLiftWorld = [D2](repeating: .zero, count: 4)
    private var pawReplant = [Float](repeating: 0, count: 4)
    private var pawReplantFrom = [D2](repeating: .zero, count: 4)

    // MARK: 步態
    private var gait: Float = 0, gaitSpeed: Float = 0, moving: Float = 0, run: Float = 0

    // MARK: 計時
    private var clock: Double = 0
    private var stillPoint = D2(0, 0), idle: Double = 0, rest: Double = 0
    private var awayT: Double = 0, moveConfirmed = false
    private var goalAwayT: Double = 0
    private var busyT: Double = 0
    private var nextBlink: Double = 2, blinkT: Double = 1, seed: UInt64 = 7

    // MARK: 按鍵
    private var wasDown = (false, false, false)
    private var press: Mode?, pressT: Float = 0, pressed: Float = 0
    private var pressQueued = false
    private var downPoint = D2(0, 0), dragging = false
    private var yarnAngle: Float = 0
    private var clickAge: Float = -1

    // MARK: 滾動、喵、晃動、伸懶腰、試播
    private var rollLeft: Float = 0, spin: Float = 0, spinVel: Float = 0
    private var scrollAccum: Float = 0
    private var meowT: Float?
    private var shake = ShakeDetector()
    private var shakeMode: Mode?, shakeT: Float = 0, shakeRest: D2?
    // Fork dizzy recovery (user 2027-01-01): dose from how long/fast
    // the cursor circled or shook, a phase timeline that holds at
    // the peak while the stimulus continues, an integrated wobble
    // phase (frequency decays in recovery) and a post-dizzy speed
    // ramp so the first chase steps are tentative, not a snap back
    // to full run. Orbit tracking catches fast circling around the
    // cat, which the horizontal shake detector cannot see (its
    // travelY gate rejects a pure circle).
    private var dizzyDose: Float = 0, dizzyPhase: Float = 0
    private var dizzyClock: Float = 0, dizzyWobble: Float = 0
    private var dizzyDir: Float = 1, dizzyDuration: Float = 5
    private var dizzyStimulus = false
    private var dizzyAfterT: Double = -1, dizzyAfterRamp: Double = 1.2
    private var orbitAngle: Float = 0, orbitBearing: Float?
    private var orbitQuiet: Double = 0
    private var napping = false, wantStretch = false, stretching = false
    private var playing: Mode?, playT: Float = 0, playPoint = D2(0, 0)

    // MARK: 過場
    private var mode: Mode = .move, modeT: Float = 0, side: Float = -1
    private var last = Pose(), delta = Pose(), blendAge: Float = 1, blendTime: Float = 0.2, unrolling = false
    private var pitchTime: Float = 0

    /// 控制面板的動作試播
    func play(_ mode: Mode) {
        playing = mode; playT = 0; playPoint = pointer
        press = nil; pressQueued = false; dragging = false; rollLeft = 0; meowT = nil; shakeMode = nil; stretching = false
        dizzyDose = 0; dizzyAfterT = -1; orbitAngle = 0; orbitBearing = nil
        if [.pawL, .pawR, .both].contains(mode) { clickAge = 0 }
        if mode == .roll { spin = 0; spinVel = 8 }
        if self.mode == mode { restart(0.15) }
    }

    func update(_ f: InputFrame) -> CatFrame {
        // 髒資料一律擋在門口，後面就不用再檢查。dt 上限 0.1 秒在這裡就夾好
        // (Desktop/網頁也夾，但 Brain 自己守約): follow 用 raw 積分、yaw/mode 用
        // dt, raw 若放到 1 秒, 卡頓一幀貓會跳 6u 而身體只轉 0.1 秒份, 兩個時鐘不一致
        let raw = f.dt.isFinite ? min(max(f.dt, 0), 0.1) : 0, dt = raw, step = Double(raw)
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
        let scrollTriggered = updateScroll(f.scroll, raw: raw, dt: dt)
        updateShake(moved, dt, unit)
        if f.volumeChanged, press == nil { wake(); if (meowT ?? 1) > 0.4 { meowT = 0; if mode == .meow { restart(0.08) } } }
        updatePlay(dt)
        updateWakeTrigger(modeBefore, moved, stimulus: scrollTriggered || f.volumeChanged || moveConfirmed, dt)
        moveConfirmed = false

        // ---- 選模式，換了就記下差值 ----
        let next = pickMode()
        if napping, ![.lie, .sleep].contains(next), wakeT < 0 { wantStretch = true }
        napping = playing == nil && [.lie, .sleep].contains(next)
        if next != mode {
            restart(blendFor(from: mode, to: next)); unrolling = mode == .roll && next == .move
            // Leaving a tumble for anything (click mid-roll included):
            // the body pitch rights itself over the same ~0.23 s as a
            // natural roll exit, even though the paw blend is 0.10 s.
            // Pitch used to decay with the paw blend and snapped
            // 0.42-0.59 rad/frame at 120 Hz (measured 2027-01-02).
            pitchTime = mode == .roll ? max(blendTime * 0.6, 0.23) : 0
            mode = next
            side = facingRight ? -1 : 1
        } else { modeT += dt }
        blendAge += dt

        let before = root
        follow(unit, raw)
        updateYaw(dt)
        updateGaze(dt, unit)
        updateSecondary(dt)
        // idle/rest count pointer-still time, not arrival: resetting
        // them while chasing delayed lookAway/sit by the whole chase
        // (CI react NG 2027-01-01). pickMode keeps the cat in .move
        // until it has actually arrived, so it never sits mid-chase.
        updateGait(root - before, unit, raw)
        updateYarn(moved, unit, dt)
        updateBlink(step)

        // ---- 姿勢 ----
        var c = AnimContext()
        c.time = Float(clock.truncatingRemainder(dividingBy: 200 * .pi)) // 動作頻率都是 0.01 的倍數，接得起來
        c.gait = gait; c.run = run; c.moving = moving; c.spin = spin; c.side = side; c.leg = physique.leg
        c.press = pressed; c.blink = bump(Float(blinkT) / 0.16)
        c.turnU = turnU; c.turnBlend = turnBlend
        c.bodyPhase = bodyPhase; c.grip = gripBlend; c.gaitDir = gaitDir
        if playing == .dizzy {
            c.dizzyDose = 0.65; c.dizzyDuration = 5; c.dizzyWobble = -1
        } else if shakeMode == .dizzy {
            c.dizzyDose = dizzyDose; c.dizzyDuration = dizzyDuration
            c.dizzyDir = dizzyDir; c.dizzyWobble = dizzyWobble
        } else if dizzyAfterT >= 0 {
            let left = Float(max(0, 1 - dizzyAfterT / max(dizzyAfterRamp, 0.01)))
            c.dizzyDose = dizzyDose * left; c.dizzyDuration = dizzyDuration
            c.dizzyDir = dizzyDir; c.dizzyWobble = dizzyWobble
        } else { c.dizzyDose = 0 }
        let desiredTarget = reach((pointer - root) / unit)
        if mode == .pawL || mode == .pawR || mode == .both || mode == .drag {
            if reachSlewActive {
                let d = desiredTarget - reachSlew, l = simd_length(d)
                let maxStep = Float(8 * dt)
                reachSlew = l > maxStep ? reachSlew + d * (maxStep / l) : desiredTarget
            } else { reachSlew = desiredTarget; reachSlewActive = true }
        } else { reachSlew = desiredTarget; reachSlewActive = false }
        c.target = reachSlew
        var p = pose(c)
        applySecondary(&p)
        if blendAge <= dt { delta = difference(last, p) }
        // 從球裡起身：先滾正，再伸展開
        let k = 1 - smooth(unrolling ? blendTime * 0.35 : 0, blendTime, blendAge)
        let turn = pitchTime > 0 ? 1 - smooth(0, pitchTime, blendAge) : k
        let pitch = delta.pitch * turn; p = p + delta * k; p.pitch += pitch - delta.pitch * k
        applyGroundPaws(&p, unit, dt)
        clampPawsAnatomical(&p)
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
        // Hand tremor is 8-12 Hz and a parked cursor still wobbles a
        // few pt: resetting idle on every excursion past stillRadius
        // meant jitter >= ~4 pt kept the cat in .move forever (never
        // sit/sleep, renderer never throttles; measured 2027-01-02).
        // A departure only counts once the pointer stays away for
        // 0.18 s (tremor excursions last <= ~0.08 s) or gets > 20 pt
        // from the still point (above the peak-to-peak of 0.1 u
        // tremor, measured; a real 200 pt/s move confirms in
        // ~0.08 s, so a sleeping cat still lifts its head promptly
        // -- CI run 65 NG with the old 24 pt gate, which confirmed
        // only after the 0.1 s wake-lift window). moveConfirmed
        // lets a small move-and-stop still trigger the wake sequence even though `moved` is 0 by the
        // time the departure confirms.
        let away = simd_distance(pointer, stillPoint)
        if away > stillRadius {
            awayT += dt
            if awayT >= 0.18 || away > 20 {
                if idle >= 0.18 { moveConfirmed = true }
                stillPoint = pointer; wake(); awayT = 0
            } else { idle += dt; rest += dt }
        } else { awayT = 0; idle += dt; rest += dt }
        busyT = busy ? busyT + dt : 0
        // Busy is a system state, not a stimulus the cat feels:
        // resetting rest while lying/sleeping woke it into load
        // and then a stretch/move flip-flop that never settled
        // (210 flips, measured 2027-01-02). Awake cats stay
        // alert (rest held at 0) while the system is busy.
        if !restEnabled || (busy && mode != .lie && mode != .sleep) { rest = 0 }
        // Dwell for the anchored goalDist exit in pickMode: hand
        // tremor +-3-4 pt swings goalDist 0.03-0.08 across the
        // 0.06 threshold, flipping sit/move 32-194 times a minute
        // (measured 2027-01-03). Excursions last ~0.05 s; a real
        // goal shift (size slider, creep) persists.
        if anchorPointer != nil, goalDist > 0.06 { goalAwayT += dt } else { goalAwayT = 0 }
    }

    private func updateButtons(_ f: InputFrame, _ dt: Float) {
        let down = (f.left, f.right, f.middle)
        func hit(_ m: Mode) {
            playing = nil; meowT = nil; rollLeft = 0; stretching = false; shake.reset()
            // A click interrupts dizzy with a paw swat, but the
            // vestibular state keeps recovering underneath (pose
            // overlay + speed cap), it does not vanish (2027-01-01).
            if shakeMode != .dizzy { shakeMode = nil }
            // Rapid same-paw re-clicks queue the next strike instead
            // of resetting pressT mid-swat: resetting the phase while
            // the paw was extended whipped it back at ~2x the honest
            // strike speed (0.091 vs 0.043 u/frame, measured
            // 2027-01-02). The paw retracts on the normal pressed
            // decay, then the queued strike plays at its own cadence.
            if press == m, m == .pawL || m == .pawR {
                pressQueued = true; clickAge = 0; wake(); return
            }
            pressQueued = false
            if mode == m { restart(0.05) }
            press = m; pressT = 0; pressed = 1; clickAge = 0; wake()
        }
        // A click queued behind wake lift+stretch holds its timer
        // like rollLeft/meowT/shakeT: a quick click while asleep
        // used to burn past the 0.18 s minimum during the stretch
        // and the queued paw never played (measured 2027-01-02).
        if !wakeStretchPending { pressT += dt }
        if down.0 && !wasDown.0 { hit(.pawL); downPoint = pointer; dragging = false }
        if down.1 && !wasDown.1 { hit(.pawR) }
        if down.2 && !wasDown.2 { hit(.both) }
        wasDown = down

        if down.0, press == .pawL, !dragging, simd_distance(pointer, downPoint) > dragStart { dragging = true; pressQueued = false }
        if !down.0, dragging {
            dragging = false
            // 拖完直接放手，不補拍 -- but a button still held (right/
            // middle pressed before the drag) resumes its paw, like
            // the plain paw-release path below; dropping it left the
            // held button dead until re-pressed (measured 2027-01-02).
            if press == .pawL {
                press = down.1 ? .pawR : down.2 ? .both : nil
                if press != nil { pressT = 0; pressed = 1 }
            }
        }
        guard let m = press else { return }
        let held = m == .pawL ? down.0 : m == .pawR ? down.1 : down.2
        if held, !pressQueued { pressed = 1; wake(); return }
        // Held with a queued strike: do not snap pressed back to 1
        // mid-retract (that whipped the paw out again, measured
        // 0.17 u/frame); the envelope keeps decaying, the paw
        // retracts fully, then the queued strike plays and the
        // still-held button keeps it out.
        // 快點一下只按住 1–2 幀，也要演完整拍再收手
        if pressT < (m == .both ? 0.45 : 0.18) { return }
        // Both-paws used to cut pressed 1 -> 0 in one frame on
        // release: pose jump 0.26/frame idle, 0.54 while chasing
        // (middle button, measured 2027-01-02). Decay like a paw
        // so the rear-up lowers over the same 0.12 s.
        pressed = max(0, pressed - dt / 0.12)
        if pressed == 0 {
            if pressQueued {
                pressQueued = false; pressT = 0; pressed = 1
            } else {
                // 另一顆還按著就換回那顆
                press = down.0 ? .pawL : down.1 ? .pawR : down.2 ? .both : nil
                if press != nil { pressT = 0; pressed = 1 }
            }
        }
    }

    @discardableResult
    private func updateScroll(_ scroll: Float, raw: Float, dt: Float) -> Bool {
        // A scroll queued behind wake lift+stretch must not decay
        // away while waiting to play (measured 2027-01-01).
        if !wakeStretchPending { rollLeft = max(0, rollLeft - raw) }
        // Precise trackpad deltas pass through as-is, so a 0.01 pt
        // brush (or the dying momentum tail) used to launch the
        // same full tumble -- and wake deep sleep -- as a wheel
        // notch (measured 2027-01-02). Accumulate |delta| with a
        // 0.25 s decay and only trigger at 1 pt: a notch (10)
        // passes instantly, a slow creep in ~40-200 ms, a brush
        // never. Returns whether this frame really triggered.
        scrollAccum *= exp(-raw / 0.25)
        var triggered = false
        if scroll.isFinite, scroll != 0, press == nil {
            scrollAccum += abs(scroll)
            triggered = scrollAccum >= 1
            if triggered { scrollAccum = 0 }
        }
        if triggered {
            // 滾一格也要看得出在轉，滾很快也不能轉到看不清
            let scrollRate: Float = abs(scroll) / max(raw, Float(1) / 120)
            let v: Float = min(max(scrollRate / (0.3 * max(scale, 1)), 6), 15)
            if mode != .roll { spin = 0; spinVel = 0 }
            // Always roll FORWARD over the head (user 2027-01-01:
            // scroll used to roll backward). Scroll direction no
            // longer flips the tumble; rate only sets intensity.
            // Positive pitch is forward (top of body moves toward
            // facing). Spin also matches ground travel (ball radius
            // ~0.27u) so a travelling tumble does not slide.
            let groundSpin = min(15, Float(simd_length(vel)) / 0.27)
            spinVel += (max(v, groundSpin) - spinVel) * max(ease(dt, 0.05), 0.2)
            // Far from cursor: keep tumbling toward it instead of
            // one in-place roll; near: short roll and recover.
            rollLeft = goalDist > 1.8
                ? max(rollLeft, min(1.8, Float(goalDist / 3.0)))
                : 0.35
            playing = nil; meowT = nil; stretching = false; wake()
            if shakeMode == .dizzy { endDizzyToAfter() } else { shakeMode = nil }
            anchorPointer = nil; anchorOrigin = nil; settled = false // roll travels, even near
        } else if mode == .roll, rollLeft > 0 {
            let groundSpin = min(15, Float(simd_length(vel)) / 0.27)
            spinVel += (max(6, groundSpin) - spinVel) * ease(dt, 0.10)
        } else if rollLeft < 0.18, playing != .roll { spinVel *= 1 - ease(dt, 0.12) }
        spin = wrapPi(spin + spinVel * dt)
        return triggered
    }

    /// Dizzy dose -> seconds of recovery after the stimulus stops:
    /// a brief circle is mild and short, prolonged fast circling
    /// saturates near the top. Total dizzy+recovery after stopping
    /// lands ~3.3-4.5 s (user 2027-01-01: old fixed ~2.44 s exit
    /// read too fast, and did not care about dose at all).
    private func dizzyPostDuration() -> Float { 3.0 + 1.5 * dizzyDose }

    private func startDizzy(dose: Float, dir: Float) {
        if shakeMode != .dizzy {
            shakeMode = .dizzy; dizzyPhase = 0; dizzyClock = 0
            dizzyWobble = 0; dizzyDose = 0
        }
        dizzyDose = max(dizzyDose, min(1, dose))
        dizzyDir = dir < 0 ? -1 : 1
        dizzyStimulus = true; dizzyAfterT = -1
        meowT = nil; stretching = false
        dizzyDuration = max(dizzyPhase, 1.25) + dizzyPostDuration()
    }

    private func endDizzyToAfter() {
        guard shakeMode == .dizzy else { return }
        shakeMode = nil; dizzyAfterT = 0
        dizzyAfterRamp = 0.9 + 0.7 * Double(dizzyDose)
        shake.reset(); orbitAngle = 0
    }

    /// Fast circling around the cat: accumulate the pointer bearing
    /// around the root while it stays in a believable annulus and
    /// moves mostly tangentially. Four full fast revolutions
    /// (>= ~3.6 rad/s bearing rate, a 90pt circle at ~1.2 Hz+
    /// sustained ~2.7 s) make the cat dizzy; the slow circles of
    /// normal play (<= 2.5 rad/s in the circle/gaze suites) never
    /// qualify. Four, not two: the harness false-trigger suite's
    /// normal-use circles (r 30-150pt, 0.5-2 Hz, 2 s) reached two
    /// revolutions and made the cat dizzy during ordinary use,
    /// and the recovery then leaked into the following aim /
    /// tremor / reading segments (CI runs 46-47). Vestibular
    /// dose accumulates over several revolutions in a real cat;
    /// a brief circle is play, a sustained one is the stimulus.
    /// Returns true while the circling stimulus is present.
    private func updateOrbit(_ moved: D2, _ dt: Float, _ unit: Double) -> Bool {
        let delta = groundDelta(pointer - root, unit)
        let radius = simd_length(delta)
        guard dt > 0, press == nil, rollLeft == 0, playing == nil,
              radius > 0.35 else {
            orbitAngle *= exp(-dt / 2.5); orbitBearing = nil
            return false
        }
        let bearing = Float(atan2(delta.y, delta.x))
        defer { orbitBearing = bearing }
        guard let last = orbitBearing else { return false }
        let dAng = wrapPi(bearing - last)
        let angVel = dAng / dt
        // Raw pointer velocity, not pointerVel: the smoothed chase
        // feedforward lags ~90 degrees at circling frequency and
        // reads as radial (measured radial ratio ~0.9, gate never
        // passed). Threshold 3.6: bearing rate around an offset
        // root dips well under the circling rate each revolution.
        let rawVel = groundDelta(moved / Double(dt), unit)
        let pSpeed = simd_length(rawVel)
        let radial = abs(simd_dot(rawVel, delta) / radius)
        let circling = radius > 0.42 && radius < 3.4
            && abs(angVel) > 3.6 && pSpeed > 2.2
            && radial < 0.85 * pSpeed + 0.4
        if circling {
            orbitAngle += dAng; orbitQuiet = 0
            let dir: Float = orbitAngle < 0 ? -1 : 1
            if shakeMode != .dizzy, abs(orbitAngle) >= 8 * .pi {
                startDizzy(dose: 0.22, dir: dir)
            }
            if shakeMode == .dizzy {
                dizzyDose = min(1, dizzyDose
                    + dt * (0.10 + 0.006 * abs(angVel)))
                if abs(orbitAngle) > 2 * .pi { dizzyDir = dir }
                return true
            }
            return false
        }
        // Dose decays fast and resets after 0.5 s without circling:
        // separate brief circles/aims in normal use must not sum
        // into a dizzy (CI run 63 false-triggered 畫圈/瞄準 after the
        // annulus lower bound dropped to 0.42u). Sustained circling
        // keeps orbitQuiet at 0, so tight-circle dizzy is unchanged.
        orbitQuiet += Double(dt)
        orbitAngle *= exp(-dt / 1.2)
        if orbitQuiet > 0.5 { orbitAngle = 0 }
        return false
    }

    private func updateShake(_ moved: D2, _ dt: Float, _ unit: Double) {
        if press != nil || rollLeft > 0 { shake.reset() }
        shake.add(pointer, moved, clock)
        let orbitStimulus = updateOrbit(moved, dt, unit)
        var shakeStimulus = false
        if playing == nil, let kind = shake.kind(clock) {
            if kind == .dizzy {
                shakeStimulus = true
                let dir: Float = yawVel < -0.2 ? -1 : 1
                if shakeMode != .dizzy {
                    startDizzy(dose: 0.20 + 0.18 * shake.intensity, dir: dir)
                }
            } else if shakeMode == nil {
                shakeMode = .purr; shakeT = 0; shakeRest = nil
                meowT = nil; stretching = false
            }
        }
        if shakeMode == .dizzy, shake.active(clock),
           shake.lastSpeed > 850, shake.lastSwing > 55 {
            shakeStimulus = true
        }
        // Post-dizzy tentative-chase ramp clock.
        if shakeMode != .dizzy, dizzyAfterT >= 0 {
            dizzyAfterT += Double(dt)
            if dizzyAfterT > dizzyAfterRamp { dizzyAfterT = -1; dizzyDose = 0 }
        }
        guard let m = shakeMode else { return }
        if m == .dizzy {
            let stimulus = orbitStimulus || shakeStimulus
            if stimulus, !dizzyStimulus, dizzyPhase > 1.25 {
                // Re-triggered during recovery: dose grows again,
                // phase eases back toward the peak below.
                dizzyDose = min(1, dizzyDose + 0.08)
            }
            if shakeStimulus {
                dizzyDose = min(1, dizzyDose
                    + dt * (0.05 + 0.09 * shake.intensity))
            }
            dizzyStimulus = stimulus
            // Queued behind wake lift+stretch (shake during deep
            // sleep, measured 2027-01-02): dose may accumulate but
            // the phase/clock/wobble hold, like roll/meow timers,
            // so the wobble does not play out unseen while the cat
            // is still stretching.
            if wakeStretchPending { shakeT = dizzyPhase; return }
            dizzyClock += dt
            if stimulus {
                // Hold at the peak while circling/shaking continues;
                // phase approaches the hold slowly from either side
                // so re-triggering never snaps the pose.
                if dizzyPhase < 1.25 {
                    dizzyPhase = min(1.25, dizzyPhase + dt * 0.85)
                } else if dizzyPhase > 1.25 {
                    dizzyPhase = max(1.25, dizzyPhase - dt * 0.75)
                }
                dizzyDuration = max(dizzyPhase, 1.25) + dizzyPostDuration()
            } else {
                if dizzyClock > dt, dizzyPhase <= 1.25,
                   dizzyDuration > dizzyPhase + dizzyPostDuration() + 0.01 {
                    // Stimulus stopped before the hold: the recovery
                    // clock starts from here, not from the hold.
                    dizzyDuration = dizzyPhase + dizzyPostDuration()
                }
                dizzyPhase += dt
            }
            // Wobble frequency: 0.62 Hz through the peak, decaying
            // to 0.30 Hz across recovery. Integrated, so the head
            // figure-eight never jumps phase.
            let recStart = dizzyDuration - 1.75
            var freq: Float = 0.62
            if dizzyPhase > recStart {
                let k = min(1, (dizzyPhase - recStart) / 1.75)
                freq = 0.62 + (0.30 - 0.62) * k
            }
            dizzyWobble += freq * dt
            shakeT = dizzyPhase
            // Pointer far away does not cancel recovery: the cat
            // finishes getting its balance, takes tentative steps
            // late in the timeline (follow cap), then chases under
            // the post-dizzy ramp. No snap to full speed.
            if !stimulus, dizzyPhase >= dizzyDuration {
                endDizzyToAfter(); wake()
            }
            return
        }
        // Purr: gentle shake, unchanged timing, still leaves when
        // the pointer moves away. Timer holds while queued behind
        // wake lift+stretch (same as dizzy above).
        if !wakeStretchPending { shakeT += dt }
        let shaking = shake.active(clock)
        if shaking { shakeRest = nil }
        else if shakeRest == nil, idle > 0.08 { shakeRest = pointer }
        let left = shakeRest.map { simd_distance(pointer, $0) > 8 }
            ?? (abs(pointer.x - shake.center) > shake.reach
                || abs(pointer.y - shake.centerY) > shake.reach)
        if left { shakeMode = nil; shake.reset() }
        else if shakeT > 2.1 {
            wake(); shakeT = 0
            if shaking { restart(0.15) } else { shakeMode = nil }
        }
    }

    private func updatePlay(_ dt: Float) {
        // A meow queued behind a roll holds its timer, like the
        // wake-stretch queue: volume pressed mid-roll used to decay
        // unseen and play truncated (0.61 s of 0.8, mouth envelope
        // starting partway) once the tumble finished (2027-01-02).
        // Same queue behind purr/dizzy (shakeMode outranks meow in
        // pickMode): volume during purr/dizzy burned the whole
        // 0.8 s unseen and never played at all (2027-01-02).
        if let t = meowT, !wakeStretchPending, rollLeft <= 0, shakeMode == nil { meowT = t + dt > 0.8 ? nil : t + dt }
        guard let m = playing else { return }
        playT += dt
        if playT < 0.6 { playPoint = pointer } // 剛按完面板按鈕手會晃，先不算
        let length: [Mode: Float] = [.move: 2.6, .pawL: 0.75, .pawR: 0.75, .both: 1.3, .drag: 2.2, .load: 2.6, .roll: 1.6,
                                     .meow: 0.8, .purr: 2.1, .dizzy: 5.0, .sleep: 4, .stretch: 1.4]
        if playT > length[m] ?? 3 || simd_distance(pointer, playPoint) > 24 { playing = nil; wake() }
    }

    // MARK: - 選模式

    private func pickMode() -> Mode {
        if let m = playing { return m }
        // Waking from sleep/lie outranks a click until lift+stretch
        // finish: a far click at the wake instant used to skip the
        // whole sequence and lunge in 0.11s (measured 2027-01-01).
        // The press stays queued and plays once standing, speed
        // still capped by the wake ramp. Sit/groom (no stretch)
        // keep instant paw response.
        if wakeT >= 0, wakeStretch > 0, wakeT < wakeLift + wakeStretch {
            return wakeT < wakeLift ? wakeFrom : .stretch
        }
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
        // Load is a sitting pose, so it may only replace an awake
        // cat that has actually arrived: busy mid-chase used to
        // sit-slide at run speed, busy asleep snapped it awake,
        // and busy-cursor flicker flipped move/load 21-41 times
        // (measured 2027-01-02). The 0.25 s entry debounce eats
        // flicker/blips; loadDots still show from 0.15 s in move.
        // idle >= 0.55: right after a paw release the anchor
        // goal is still recomputing (goalDist grows 0.03 ->
        // 0.19u over ~0.5 s as the press envelope decays), so
        // load entered on the stale goal, flipped out 0.05 s
        // later for the step-back, and re-entered ~0.9 s after
        // that (measured 2027-01-02). Settled cats (idle
        // already large) still enter at 0.25 s.
        if busyT > 0.25, idle >= 0.55, mode != .lie, mode != .sleep,
           simd_length(vel) <= 0.1,
           goalDist <= (anchorPointer != nil ? 0.06 : 0.35) {
            stretching = false; return .load
        }
        // During the debounce a sitting/grooming cat holds its
        // pose instead of flipping through .move (rest is held
        // at 0 while busy, so the rest chain would say move).
        if busyT > 0, mode == .sit || mode == .groom || mode == .load,
           simd_length(vel) <= 0.1,
           goalDist <= (anchorPointer != nil ? 0.06 : 0.35)
               || (anchorPointer != nil && goalAwayT < 0.25) {
            return mode
        }
        // A goal shift with no stimulus (size slider: goalDist
        // jumps 0.30u on 87->174 while sitting, 0.40u while
        // asleep) is not something the cat perceives. Lying/
        // sleeping cats stay down until a real stimulus resets
        // idle (pointer move/click/scroll all wake() above);
        // before this, goalDist > 0.35 woke the cat into a
        // stretch/move flip-flop for ~3.4 s (measured
        // 2027-01-02). Awake cats instead reposition: anchored
        // (arrival/retreat) adjustments keep moving until
        // goalDist < 0.06 -- at 0.35 a size increase left the
        // pointer on the body (0.25u) with the cat sitting
        // forever, and a size decrease sat 0.075u short, never
        // settled. Unanchored keeps 0.35: a plain 0.06 threshold
        // reintroduced false dizzy in the 40-min replica (size
        // 91, segments 313-318), 0.12 was clean but never
        // re-settled (final goalDist ~0.07u). This also keeps a
        // travelling cat in .move even if the rest clock passed
        // sitAt during the chase.
        if mode == .lie || mode == .sleep {
            if restEnabled { return rest < sleepAt ? .lie : .sleep }
            // Rest switched off while down: rest is pinned to 0, so
            // the hold above used to downgrade sleep -> lie and trap
            // the cat lying forever (measured 2027-01-02). Turning
            // rest off is a wake: stretch, then stay up.
            stretching = true; wantStretch = false; return .stretch
        }
        // A stretch in progress finishes in place: the anchored
        // goalDist hovers around the 0.06 threshold while the body
        // extends, and letting .move pre-empt it flip-flopped
        // stretch/move hundreds of times when rest was switched
        // off while asleep (measured 2027-01-02). Real pointer
        // motion still exits via idle < 0.15 above.
        if !stretching, simd_length(vel) > 0.5
            || (anchorPointer != nil ? goalDist > 0.06 && goalAwayT >= 0.25
                                      : goalDist > 0.35) {
            return .move
        }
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
        case .move: return a == .roll || a == .dizzy ? 0.38 : [.pawL, .pawR, .meow].contains(a) ? 0.14 : [.sit, .groom, .lie, .sleep, .stretch].contains(a) ? 0.30 : 0.22
        case .roll: return 0.16
        case .dizzy: return 0.28
        case .meow, .purr: return 0.16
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
    private var wakeStretchPending: Bool {
        wakeT >= 0 && wakeStretch > 0 && wakeT < wakeLift + wakeStretch
    }

    private func updateWakeTrigger(_ modeBefore: Mode, _ moved: D2, stimulus: Bool, _ dt: Float) {
        if wakeT >= 0 {
            wakeT += Double(dt)
            if wakeT > wakeLift + wakeStretch + wakeStand + wakeRamp { wakeT = -1 }
            return
        }
        // Any real pointer motion wakes, however slow: idle only
        // resets once the pointer leaves stillRadius, so sub-threshold
        // jitter never reaches here. A per-frame moved threshold made
        // slow creep skip lift+stretch entirely (and depended on Hz).
        // A click also wakes (press held), even with no pointer
        // motion; pickMode queues the paw behind lift+stretch.
        // Scroll/volume wake the same way: without this they fired
        // roll/meow instantly from deep sleep, stretch after
        // (measured 2027-01-01), and the queued roll/meow timers
        // are held so the action plays once standing.
        guard playing == nil, idle < 0.15,
              simd_length(moved) > 0 || press != nil || stimulus else { return }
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
        // Start at dt, not 0: the stimulus frame itself must already
        // show the lift reaction (eyes/ears/head, applySecondary),
        // not one more frame of frozen sleep pose (CI react NG
        // 2027-01-02: click during lie/sleep reacted -1.0, i.e.
        // never in the first frame, once the paw queued behind
        // lift+stretch).
        wakeT = Double(dt); wantStretch = false; stretching = false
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
        // Dizzy: a click swat/drag still works but the body cannot
        // lunge at full press speed while balance is gone; after
        // recovery the chase ramps walk -> run like a short wake.
        if shakeMode == .dizzy, press != nil { f *= 0.35 }
        if dizzyAfterT >= 0 {
            let r = smoothD(0, 1, dizzyAfterT / max(dizzyAfterRamp, 0.01))
            f *= Motion.maxWalk / Motion.maxRun
                + (1 - Motion.maxWalk / Motion.maxRun) * r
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
        case .sleep:
            // Waking: gaze orients during the lift, ramping in over
            // wakeLift; deep sleep proper stays frozen.
            return wakeT >= 0 && wakeStretch > 0
                ? 0.7 * smooth(0, Float(wakeLift), Float(wakeT)) : 0
        case .roll, .purr: return 0
        case .dizzy:
            // Eyes refocus only late in recovery.
            let k = (dizzyPhase - (dizzyDuration - 0.95)) / 0.95
            return 0.65 * smooth(0, 1, playing != nil ? 0 : k)
        case .groom: return 0.2
        case .lie: return 0.6
        case .load: return 0.5
        case .stretch: return wakeT >= 0 ? 0.7 : 0.4
        default: return 1
        }
    }

    private func updateGaze(_ dt: Float, _ unit: Double) {
        guard dt > 0 else { return }
        if (mode == .sleep && wakeT < 0) || mode == .roll || mode == .purr
            || (mode == .dizzy && dizzyPhase <= dizzyDuration - 0.95) {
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
        var rateCap: Float = abs(wrapPi(gazeBearing - yaw)) > 1.6 ? 3.8 : 5.6
        if mode == .lie || mode == .sleep { rateCap = min(rateCap, 1.8) }
        if mode == .dizzy { rateCap = min(rateCap, 2.2) }
        if settled, abs(err) < 0.01 {
            gazeHeadYaw = relTarget; gazeHeadYawVel = 0
        } else {
            let desiredVel = max(-rateCap, min(rateCap, err / 0.09))
            let dv = max(-30 * dt, min(30 * dt, desiredVel - gazeHeadYawVel))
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
            // Gain scaled x1.75 with head variant C's 175% eyes so the
            // ring shift stays ~21% of eye radius (was 12% after the
            // resize); head still does the gaze work, eye clamp +-0.5
            // rad ~ +-29deg vs real cat oculomotor range ~+-25deg
            // (Guitton et al. 1984).
            p.lookY += eyeYaw * 0.105 * w
            p.lookZ += eyePitch * 0.0875 * w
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
        // Wake lift reaction: the paw/locomotion queue behind
        // lift+stretch, but the stimulus must read in the FIRST
        // frame -- ears perk/twitch, eyes open, head lifts off the
        // paws toward the cursor (gaze above). Fast attacks, no
        // snap to full alert: at 60 Hz frame one is eyeOpen ~0.21,
        // earBack -0.065, head +0.014u; by lift end eyes ~1, head
        // +0.12u, twitch decayed into the stretch blend.
        if wakeT >= 0, wakeStretch > 0, wakeT < wakeLift, mode == wakeFrom {
            let lt = Float(wakeT)
            let lift = smooth(0, Float(wakeLift), lt)
            p.eyeOpen = max(p.eyeOpen, 1 - exp(-lt / 0.07))
            p.earBack -= 0.30 * bump(lt / 0.24)
            p.head.z += 0.14 * (1 - exp(-lt / 0.16))
            p.head.y *= 1 - 0.8 * lift
            p.chest.z += 0.03 * lift
            p.headPitch = lerp(p.headPitch, 0, lift)
            p.headRoll *= 1 - lift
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
        // Pressing/gripping, the cat steps closer than the clearance
        // offset: stub legs cannot reach the click point from the
        // full offset (that was the stretched-leg bug), so the body
        // pounces in and the paw lands within anatomical reach.
        let approachScale = max(0.5, min(1, 0.25 + 0.62 * Double(physique.leg)))
        let ballForward = Float(lerpD(0.50, max(0.28, 0.50 * approachScale + 0.02), Double(pressApproach)))
        let g = Rig.project(V3(ballForward * cos(yaw), ballForward * sin(yaw), Brain.ballZ)), d = Double(dragBlend)
        let away = D2(Double(cos(yaw)), Double(sin(yaw) * Rig.sinB)) * Double(backOff) + bodyRoom(yaw)
        var free = D2((a.1 + (b.1 - a.1) * k) * sign, a.2 + (b.2 - a.2) * k) + away
        free *= lerpD(1, approachScale, Double(pressApproach))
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
        let side: Float = 0.128 + 0.096 * q.ear + 0.16 * (q.earSpread - 1) // wider variant-C ears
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
    // 2.65 s (upstream 3.0): measured turn-back crosses to the
    // viewer ~0.32 s after lookAway and finishes ~0.65 s after
    // (CI run 37/38), so 2.65 still turns fully standing before
    // sitAt 4.0 while keeping the ~3 s settle the harness and
    // the idle timeline expect; 2.4 turned back at 2.72 s.
    static let lookAway = 2.65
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
            // Tumble toward the cursor, steering with yaw caps.
            target = goalDist > 0.35 ? goalBearing : pointerBearing
        case .drag:
            // Steer toward the goal like .move: velocity runs along
            // facing (nonholonomic drive), so yaw following velocity
            // never turns the body toward the ball -- measured stuck
            // at -45 degrees driving diagonally away from a horizontal
            // drag, goal drifting off, paw-ball 124pt at 80pt/s.
            // No back-view clamp while dragging either: pushing the
            // ball up-screen the cat faces away like a real cat, and
            // clamping yaw to 30 degrees made diagonal-up drags
            // unsteerable (goal bearing ~65 degrees, paw-ball 112pt
            // at only 80pt/s). Yaw rate/accel caps still apply.
            // Goal threshold is 0.12, not move's 0.35: with the paws
            // on the ball, tactile feedback corrects lateral drift
            // continuously (paw-pad cutaneous feedback regulates
            // lateral balance, J Exp Biol 2019 jeb198648). At 0.35 a
            // straight down-screen drag at scale 91 settled 0.33u
            // sideways inside the deadband and never steered back
            // (paw-ball 24.7pt vs 14.9pt at 0.12, web Brain; CI
            // harness NG 26.0pt at scale 91, run 36/37).
            if goalDist > 0.12 { target = goalBearing }
            else if speed > 0.3 { target = Float(atan2(vel.y, vel.x)) }
        case .dizzy:
            // Body holds its facing through onset/peak (the pose
            // carries the sway); late recovery it turns slowly
            // toward the goal for the tentative first steps.
            if dizzyPhase > dizzyDuration - 0.85, goalDist > 0.35 {
                target = goalBearing
            } else { target = yaw }
        case .move, .pawL, .pawR, .meow:
            if stepTurn {
                // Planted stepping turn toward the pointer bearing
                // (not the goal: its offset rotates with yaw and
                // flipped the turn direction mid-circle, measured).
                target = pointerBearing
            } else if goalDist < 1.35, abs(pointerErr) <= 0.55, speed < 0.8,
                      anchorPointer == nil {
                // Small heading error close in: body stays planted,
                // head/eyes do the tracking. Rotating the whole body
                // for every small cursor move is what read as floating.
                target = yaw
            } else if goalDist > 0.35 {
                // Pure-pursuit steering: with nonholonomic drive the
                // facing must steer toward the goal, not follow the
                // velocity (which is along facing by construction --
                // that froze yaw and drove straight past the goal).
                target = goalBearing
            } else if speed > 0.3 { target = Float(atan2(vel.y, vel.x)) }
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
        // Anchor freezes facing only until lookAway: after that the
        // settled cat must be free to turn back toward the viewer
        // (root goal stays anchor-based, so no offset feedback).
        // Freezing forever left it back-facing through sit/sleep
        // (CI react NG 2027-01-01).
        if anchorPointer != nil, idle <= Brain.lookAway,
           ![.both, .roll, .drag].contains(mode) {
            target = anchorYaw
            // Creeping pointer inside body clearance keeps
            // re-anchoring with the entry facing; if the cat is
            // translating crab-wise (velocity well off facing but
            // in the forward half-plane, unlike a retreat where
            // velocity opposes facing), steer the body onto its
            // travel direction like a stalking cat instead of
            // walking diagonally forever (web Brain measured 45deg
            // off travel at 0.2-0.5 u/s, gait cadence 0.96 vs
            // 1.36 Hz expected, stance paws sliding sideways;
            // after: 6.9deg, cadence 1.35 Hz, duty ~0.64).
            // Pointer must still be moving: on arrival braking the
            // velocity swings back toward the anchor goal and crab
            // steer spun the body to -38deg 1.0s after an up-right
            // stop at scale 91, long before lookAway (CI run 68/69
            // react NG; web Brain yaw 79deg held after the gate).
            if speed > 0.15, simd_length(pointerVel) > 0.15 {
                let velBearing = Float(atan2(vel.y, vel.x))
                let crab = abs(wrapPi(velBearing - yaw))
                if crab > 0.12, crab < 1.2 { target = velBearing }
            }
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
        // Slow body yaw is capped hardest (3.2 rad/s under 0.8 u/s):
        // near-stationary heading changes must step/plant, not spin.
        // Caps raised ~35% 2026-12-31 (user: turning felt slow);
        // 180-degree reversal now arcs in ~1.0 s instead of ~1.4 s,
        // still far from an instant flip.
        let rateCap: Float = stepTurn ? 3.4
            : mode == .dizzy ? (dizzyPhase > dizzyDuration - 0.85 ? 2.4 : 1.5)
            : anchorPointer != nil ? 2.8
            : [.sit, .groom, .lie, .sleep, .load].contains(mode) ? 2.2
            : speed < 0.8 ? 3.2
            : speed < Motion.maxWalk ? 4.6 : 4.4
        if !(settled && abs(diff) < 0.02) {
            let desiredYawVel = max(-rateCap, min(rateCap, diff / 0.11))
            let yawAccel: Float = stepTurn ? 16 : Motion.yawAccel
            let dv = max(-yawAccel * dt, min(yawAccel * dt, desiredYawVel - yawVel))
            yawVel += dv
            yaw = wrapPi(yaw + yawVel * dt)
        }
        // Stepping-turn phase advances exactly with body yaw, so
        // stance paws (counter-rotated by pawTurn) stay planted.
        // In-place lookAway turn steps its paws like a stepping
        // turn instead of pivoting on planted feet.
        let stepping = stepTurn || (idle > Brain.lookAway && speed < 0.1
            && abs(diff) > 0.2 && press == nil && playing == nil)
        turnBlend += ((stepping ? 1 : 0) - turnBlend) * ease(dt, 0.12)
        if turnBlend < 0.001 { turnBlend = 0 }
        if turnBlend > 0.01 { turnU += wrapPi(yaw - prevYaw) / tau * 8 } // 8 = Anim.turnSteps
        prevYaw = yaw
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
        // Press approach + drag grip state (see pressApproach note).
        // Quick click while settled/anchored: paw only, body does
        // not move (stationary-lock behaviour). Approach steps in
        // only when running, dragging, or the press is held.
        if (press == .pawL || press == .pawR) && pressed > 0.99 { pressHeldT += dt } else if press == nil { pressHeldT = 0 }
        let pressTarget: Float = (dragging
            || ((press == .pawL || press == .pawR)
                && (anchorPointer == nil || pressHeldT > 0.22))) ? 1 : 0
        pressApproach += (pressTarget - pressApproach) * ease(dt, 0.18)
        if pressApproach < 0.001 { pressApproach = 0 }
        if mode == .drag {
            let pDist = simd_length(pointerGround), pSpeed = simd_length(pointerVel)
            // Grip also slips when the goal itself is far: on a tight
            // fast circle (r0.8, 5 u/s: centripetal demand 31 u/s^2 vs
            // accel cap 14, yaw demand 6.25 vs cap 4.6 rad/s) the root
            // stayed within 1.03u of the pointer so grip held at 1.0
            // while the paws were 64pt off the ball -- stretched-paw
            // pretend contact. Turning grip is friction/force limited
            // (Tan & Wilson 2011, PMC3107634: small-radius turns are
            // friction-limited, centripetal v^2/r). goalDist (previous
            // frame) is the paw-contact proxy: grippable circles hold
            // it at 0.12-0.26u, the impossible one at 1.03u. Slipped
            // grip blends to chase gait and the run cap (6.2) instead
            // of the loaded drag cap, like a cat whose paws came off.
            let gripTarget: Float = gripBlend > 0.5
                ? (pDist < 1.45 && pSpeed < 6.2 && goalDist < 0.8 ? 1 : 0)
                : (pDist < 1.05 && pSpeed < 4.8 && goalDist < 0.45 ? 1 : 0)
            gripBlend += (gripTarget - gripBlend) * ease(dt, 0.12)
        } else {
            gripBlend += (0 - gripBlend) * ease(dt, 0.08)
            if gripBlend < 0.001 { gripBlend = 0 }
        }
        // Drag contact coupling: the ball is in the paws, so tactile /
        // proprioceptive feedback -- faster than vision (Ghez &
        // Vicario 1978: vibrissae deflection guides the limb with no
        // latency increase, vision adds 15-20ms retinal delay) --
        // drives the goal, not the delayed visual perception +
        // low-pass used for chasing. Speed/accel/jerk caps still
        // apply, so the cat cannot teleport after a fast drag; it
        // grips within its caps and slips/chases beyond them.
        let goalBase = mode == .drag ? pointer : (perceivedSmooth ?? perceived)
        var goal = goalBase - offset(yaw) * unit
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
            if insideBody, simd_length(pointerVel) < 1.2,
               anchorOrigin == nil
                || simd_length(groundDelta(pointer - anchorOrigin!, unit)) < 0.55
                || simd_length(pointerVel) < 0.2 {
                // Only a slow/stopped pointer on the body anchors the
                // retreat; a fast sweep through the body must not lock
                // the facing while the cat is chasing around it.
                // Origin guard: after a retreat-travel release the cat
                // must turn and follow, not re-anchor and back up
                // another stretch while the pointer keeps pushing
                // through (web mirror identical).
                anchorPointer = pointer; anchorYaw = yaw; settled = false; anchorFast = anchorFast || speed > 1.2
                anchorOrigin = pointer
            } else if simd_length(pointerVel) < 0.2, dist < 1.2 {
                anchorPointer = pointer; anchorFast = anchorFast || speed > 1.2
                anchorOrigin = pointer
                anchorYaw = dist > 0.10 ? Float(atan2(goalDelta.y, goalDelta.x)) : yaw
                // Anchor must not teleport the goal: when the cat
                // arrives alongside a slow pointer facing west,
                // goalDelta bearing is ~NW and offset(anchorYaw)
                // jumped the anchored goal ~1.5u north, so the cat
                // walked away and settled 2.2u from the pointer
                // (measured 2027-01-02 head-on 1 u/s, web Brain).
                // If the candidate anchored goal is far, freeze the
                // current facing instead -- the anchored goal then
                // equals the arrival goal.
                let candDelta = groundDelta(pointer - offset(anchorYaw) * unit - root, unit)
                if simd_length(candDelta) > 1.2 { anchorYaw = yaw }
                settled = false
            }
        }
        if var anchor = anchorPointer {
            // While the pointer is on the body the anchor point follows
            // it (retreat direction stays frozen); once it stops, the
            // anchor stops with it and the cat settles for good.
            if insideBody, press == nil { anchor = pointer; anchorPointer = pointer }
            let pointerMoved = simd_distance(pointer, anchor)
            let pressFar = press != nil && dist > 0.8
            if (!insideBody && pointerMoved > max(6, unit * 0.07)) || pressFar || dragging
                || simd_length(pointerVel) > 2.5 {
                anchorPointer = nil; anchorOrigin = nil; settled = false; anchorFast = false
            } else {
                goal = anchor - offset(anchorYaw) * unit
                goalDelta = groundDelta(goal - root, unit)
                dist = simd_length(goalDelta)
                // Retreat travel limit: the anchor point follows a
                // pointer inside body clearance, so a pointer pushing
                // slowly through the cat (<=2.5 u/s) kept the cat
                // backing straight ahead of it indefinitely (measured
                // web Brain 2027-01-02 head-on: 7.2u at exactly
                // pointer speed 0.5-2 u/s, yaw travel 5deg -- a
                // moonwalk; real backward walking is slow and short,
                // Buford et al. 1990). Backing is a small adjustment:
                // once the pointer has travelled >0.55u from where
                // the anchor engaged, release it (origin kept as a
                // re-entry guard at the same 0.55u, else it re-anchors
                // and backs another stretch) so the cat turns and
                // follows forward. 0.55 not 1.0: at 1.0 the turn +
                // close shuffle after release slipped stance paws
                // 17.5% on a slow up-screen pointer (CI run 68/69
                // slip NG, 43pt/s direction 90); 0.55 turns earlier
                // and head-on 0.5-2 u/s still turns and follows.
                // Pointer stopping/wiggling within 0.55u
                // keeps the retreat. speed > 0.05: a pointer teleport
                // onto the body jumps the displacement in one frame
                // while the cat is still settled; that is not retreat
                // travel (the >2.5 u/s release above clears the
                // origin for a fresh retreat anchor instead).
                if insideBody, press == nil, speed > 0.05, let origin = anchorOrigin,
                   simd_length(groundDelta(pointer - origin, unit)) > 0.55 {
                    anchorPointer = nil; settled = false
                    goal = goalBase - offset(yaw) * unit
                    goalDelta = groundDelta(goal - root, unit)
                    dist = simd_length(goalDelta)
                }
                // Overshoot turn: anchored backing is a small
                // adjustment; if the goal ended up far behind the
                // facing (>0.85u, >120deg off-axis) release the
                // anchor so the cat step-turns and walks forward
                // instead of backing >1u at walk cap. Real backward
                // walking is slow and short-strided (0.3-0.6 m/s
                // studied, stride ~30% shorter than forward; Buford
                // et al. 1990, PMID 2230921), so a long back-up at
                // 2.4 u/s reads wrong. Measured web Brain hard-brake
                // (pointer 0.7u ahead of a run): backing 2.10u at
                // -2.37 u/s -> 0u backing, settle 2.15 -> 2.38 s,
                // path 4.26 -> 3.40u; small adjustments keep
                // backing. No insideBody exclusion: a cat that sails
                // past a just-released drag target has the pointer
                // inside body clearance precisely because it
                // overshot, and excluding that case backed it up
                // 1.34u at walk cap (measured web Brain 2027-01-02
                // drag-release 5.4 u/s: backing 1.34 -> 0.39u,
                // settles on the far side facing the pointer); a
                // genuine on-body retreat goal stays <=0.85u behind
                // the facing, so it still backs away. anchorFast
                // (anchor engaged while still moving >1.2 u/s, i.e.
                // mid-brake after an overshoot) distinguishes that
                // from a pointer teleported onto a settled cat,
                // which keeps the old retreat behaviour.
                // Momentum gate: the overshoot turn carries braking
                // momentum; a cat already still >0.5 s has none, and
                // releasing then looped anchor -> release -> re-anchor
                // with yaw oscillating around the pointer bearing,
                // root planted, never settling (measured web Brain
                // 2027-01-02 drag-circle r0.8 v2.5: yaw 0.66-2.48 rad
                // for 5 s+). Keeping the anchor lets it back to the
                // offset and settle (3.15 s); drag-release numbers
                // unchanged (back 0.39u at 5.4 u/s).
                if !insideBody || anchorFast, press == nil,
                   speed > 0.25 || stillT < 0.5, dist > 0.85,
                   simd_dot(goalDelta / dist,
                            D2(Double(cos(yaw)), Double(sin(yaw)))) < -0.5 {
                    anchorPointer = nil; anchorOrigin = nil; settled = false
                    goal = goalBase - offset(yaw) * unit
                    goalDelta = groundDelta(goal - root, unit)
                    dist = simd_length(goalDelta)
                }
            }
        }
        let anchored = anchorPointer != nil
        goalDist = dist
        goalBearing = dist > 0.02 ? Float(atan2(goalDelta.y, goalDelta.x)) : yaw
        headingErr = wrapPi(goalBearing - yaw)
        // Planted stepping turn for close circling, with hysteresis:
        // enter when the goal is close and well off-axis, leave once
        // roughly facing it (then body holds, head tracks) or the
        // goal moves away (then walk/run the arc).
        let pointerDist = simd_length(pointerGround)
        pointerBearing = pointerDist > 0.05
            ? Float(atan2(pointerGround.y, pointerGround.x)) : yaw
        pointerErr = wrapPi(pointerBearing - yaw)
        // Radial pointer speed: a pointer fleeing straight away is
        // a chase, not close circling -- planting the feet to
        // step-turn while it escapes left the cat ~2.5u behind a
        // 160pt/0.5s flick and the paw never reached a click 0.4s
        // later (CI touch NG, worst 79pt). Only mostly-radial
        // motion counts as fleeing; circling is tangential-dominant
        // and keeps the planted turn. Hysteresis: enter < 1.2,
        // exit > 2.0 u/s fleeing.
        let radialRaw = pointerDist > 0.05
            ? simd_dot(pointerVel, pointerGround) / Double(pointerDist) : 0
        let radial = radialRaw > 0.7 * simd_length(pointerVel) ? radialRaw : 0
        if stepTurn {
            // Exit bearing 0.15 rad (was 0.20, 2027-01-01): a
            // slightly longer planted dwell cut stance slip on
            // tight circles (web Brain r0.8 w1 0.048->0.044,
            // r1.5 w1.2 0.071->0.039, r0.8 w2.5 0.006->0 u/s)
            // with bearing error unchanged; 0.10 made r0.8 worse.
            // Exit on pointer distance, not goal distance: the goal
            // offset rotates with yaw, so goalDist jumps past any
            // threshold mid-turn and dumped the cat into a 3.6 rad/s
            // spin-in-place (measured paw teleports on replant).
            if press != nil || playing != nil || anchored || settled
                || !(mode == .move || mode == .meow)
                || (pointerDist > 2.7 && dist > 1.9) || abs(pointerErr) < 0.15
                || radial > 2.0 {
                stepTurn = false
            }
        } else if press == nil, playing == nil, wakeT < 0, !anchored,
                  mode == .move || mode == .meow,
                  abs(pointerErr) > 0.55, radial < 1.2,
                  // Planted step turn only for a slow pointer: a fast
                  // pointer sweeping past (figure-8 pacing at 3.5-5
                  // u/s, measured 2027-01-02) swung the bearing
                  // off-axis while the cat braked into the lobe end,
                  // stepTurn planted it at v=0 twice a lap, then it
                  // sprinted across -- stop-turn-sprint. A fast
                  // pointer is a chase: keep arcing after it (same
                  // 2.5 u/s fast-sweep threshold as anchor release).
                  // Cat already still + fast circling pointer keeps
                  // the planted turn (close-circle suite r1.5 w2.5).
                  simd_length(pointerVel) < 2.5 || speed < 0.6,
                  (pointerDist < 2.1 && speed < (pointerDist < 1.6 ? 2.8 : 1.1))
                      || (speed < 0.35 && dist > 0.8) {
            stepTurn = true
        }

        var cap: Double
        switch mode {
        case .move, .meow: cap = Motion.maxRun
        case .pawL, .pawR, .both:
            // Pounce cap is a burst, not a cruise speed: holding a
            // button while the pointer flees kept the cat above the
            // run cap indefinitely (right-drag, measured 2027-01-02).
            // Decay to the run cap after the lunge window.
            cap = lerpD(Motion.maxPress, Motion.maxRun,
                        smoothD(0.35, 0.9, Double(pressT)))
        case .drag: cap = lerpD(Motion.maxRun, Motion.maxDrag, Double(gripBlend))
        case .roll: cap = 3.8 // tumble toward cursor, below run cap
        case .dizzy:
            // Planted through onset/peak (brakes to a stop); the
            // last ~0.85 s allows tentative half-walk steps toward
            // a far cursor instead of waiting, then snapping.
            cap = dizzyPhase > dizzyDuration - 0.85
                ? Motion.maxWalk * 0.5 : 0
        default: cap = 0
        }
        if playing != nil { cap = 0 }
        // Anticipation: starting from rest toward a far goal, crouch
        // and ramp for ~0.16 s instead of launching instantly.
        if mode == .move, startT < 0, stillT > 0.25, speed < 0.25, dist > 0.8 {
            startT = 0
        }
        // Hard clamp uses the mode cap only. The distance/anchor
        // scaling below limits *desired* speed; applying it to the
        // velocity itself cut 5.9 -> 2.3 u/s in one frame when a
        // flick swept the delayed goal past the cat (measured
        // 2027-01-01), bypassing brake/jerk. Braking to the lower
        // desired speed is the steering integrator's job. The clamp
        // also never cuts speed the cat already has when the mode
        // cap drops under it (shake purr/dizzy cap 0 mid-chase cut
        // 5.9 -> 0 in one frame, decel ~710 u/s^2; scroll roll cap
        // 3.8 cut 6.2 -> 3.8; measured 2027-01-01 17:27): it only
        // stops growth past the cap, brake/jerk shed the excess.
        let hardCap = cap
        cap *= speedCapFactor()
        // Close maneuvering is walking, not sprinting: near the goal
        // the cat plants and turns instead of orbiting at run speed.
        if mode == .move || mode == .meow {
            // Distance cap on the *predicted* distance: a fleeing
            // pointer is a chase at full run, not a near-goal
            // manoeuvre. Capping by current distance throttled the
            // cat to walk speed while the pointer escaped at
            // 5.5 u/s (CI touch NG). Stopped pointer: radial ~0,
            // cap unchanged.
            let effDist = simd_length(goal - root) / unit
                + max(0, radial) * Motion.arriveTau
            cap = min(cap, lerpD(Motion.maxWalk, Motion.maxRun, smoothD(0.8, 2.2, effDist)))
        }
        // Anchored motion is an adjustment, never a sprint: arrival
        // creep and pointer-on-body retreat both walk. Capping only
        // the inside-body case let an overshoot past a stopped
        // pointer sprint BACKWARD facing the old heading (desired is
        // direct while anchored, cap scaled with distance): web
        // Brain measured -3.84 u/s facing east for ~1 s after a
        // hard brake 0.7u ahead of a run (2027-01-02); walk cap
        // bounds the back-up to -2.36 u/s, chase-stop/flick/
        // reversal numbers unchanged.
        if anchored { cap = min(cap, Motion.maxWalk) }

        // Arrival deadband: close enough + slow enough = planted.
        // Velocity is zeroed exactly, root/yaw lock, legs stop. The
        // anchor stays until the pointer moves past the release
        // threshold, so sub-pixel noise cannot wake the cat. Speed
        // gate 0.12 (was 0.40): measured on web Brain 2027-01-01,
        // the arrive glide reached the deadband still doing
        // 0.19-0.23 u/s and zeroing it in one frame was a visible
        // stop-snap (decel 22.6 u/s^2, above the 16 brake cap);
        // at 0.12 the snap is <=0.12 u/s (decel within brake cap)
        // and settle lands ~0.09 s later, still exactly still.
        if anchored, press == nil, dist < 0.035, speed < 0.12 {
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
        if stepTurn, speed < 0.08 {
            // Planted: root locked, only stepping yaw moves the cat.
            vel = D2(0, 0); accel = D2(0, 0); desiredVel = D2(0, 0)
            return
        }
        if cap > 0, dist > 0.02, !stepTurn {
            // Pounce commit: a click beyond paw reach is a lunge,
            // not an arrive -- desired stays at press cap until the
            // body closes to swat range, instead of braking on
            // dist/arriveTau mid-air (CI touch NG: paw stopped
            // 24-79pt short of a 1-frame click).
            // Arrive tau grows while the pointer itself is moving:
            // a steady-speed pointer turning corners (square
            // pacing, measured 2027-01-02) swings the goal past
            // the cat, dist collapses and dist/tau brakes the cat
            // to ~0.1 u/s at a 2 u/s corner, then it sprints
            // 4.4 u/s to catch up -- a burst-stop-burst no real
            // follower does. A longer tau while the pointer moves
            // glides through corners; a stopped pointer keeps the
            // crisp base tau settle.
            let arriveTau = Motion.arriveTau
                + 0.16 * smoothD(0.5, 2.5, simd_length(pointerVel))
            let arrive = (mode == .pawL || mode == .pawR) && dist > 0.30 && dist < 1.20
                ? cap
                : min(cap, dist / arriveTau)
            if (mode == .move || mode == .meow || mode == .pawL || mode == .pawR || mode == .drag || mode == .roll || mode == .dizzy) && !anchored {
                // Nonholonomic drive (anchored arrival/retreat is a
                // small sidestep/back-up adjustment with frozen
                // facing, so it keeps direct desired velocity): a cat accelerates along its
                // facing, never strafes sideways toward the goal.
                // Goal off-axis => slower forward drive while the
                // body turns; goal behind => brake and turn first
                // (anchored retreat / tiny adjustments may back up).
                let facing = D2(Double(cos(yaw)), Double(sin(yaw)))
                let align = simd_dot(goalDelta / dist, facing)
                var forward: Double
                if align > 0 {
                    forward = arrive * pow(align, 0.65)
                    if !anchored {
                        // Feedforward only anticipates a fleeing
                        // pointer; a pointer rushing toward/across
                        // the cat must not brake it to a stop while
                        // the goal is still ahead (figure-8 at cap
                        // speed dipped to 0.10 u/s; arrive already
                        // handles closing). Drag keeps full coupling.
                        let ff = simd_dot(pointerVel, facing)
                        forward += mode == .drag ? ff : max(0, ff) * 0.45
                    }
                } else if anchored {
                    forward = -min(arrive, Motion.maxWalk * 0.75)
                } else if dist < 0.45 {
                    forward = -min(arrive, 0.7)
                } else {
                    forward = 0
                }
                desired = facing * max(-0.9, min(cap, forward))
            } else {
                desired = goalDelta / dist * arrive
                if !anchored { desired += pointerVel * 0.45 }
                let dsp = simd_length(desired)
                if dsp > cap { desired *= cap / dsp }
            }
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
            let velBefore = vel
            let sp0 = simd_length(vel)
            vel += accel * h
            if (mode == .move || mode == .meow || mode == .pawL || mode == .pawR || mode == .drag || mode == .roll || mode == .dizzy) && !anchored {
                // Ground friction kills sideways velocity fast: paws
                // grip, the body cannot be dragged laterally.
                let facing = D2(Double(cos(yaw)), Double(sin(yaw)))
                let left = D2(-facing.y, facing.x)
                let along = simd_dot(vel, facing)
                let lat = simd_dot(vel, left) * exp(-h / 0.04)
                vel = facing * along + left * lat
            }
            // One ground-force budget: steering and lateral friction
            // share the accel/brake cap, so total |dv| in a substep
            // never exceeds aMax*h. Measured 2027-01-01 (pointer
            // warp behind a running cat): friction stacked on full
            // braking gave |accel| 19.1 u/s^2 vs the 16 brake cap;
            // real lateral ground-reaction force is friction-limited
            // and cannot add on top of maximum braking.
            let dv = vel - velBefore
            let dvl = simd_length(dv), dvMax = aMax * h
            if dvl > dvMax { vel = velBefore + dv * (dvMax / dvl) }
            let sp = simd_length(vel), hard = max(hardCap, sp0)
            if sp > hard { vel *= hard / sp }
            if cap == 0, simd_length(vel) < 0.005 { vel = D2(0, 0); accel = D2(0, 0) }
            root += D2(vel.x * unit, vel.y * unit * Double(Rig.sinB)) * h
        }
        goalDelta = groundDelta(goal - root, unit)
    }

    /// World-space stance-paw anchors while walking/running an arc:
    /// a paw in stance stays fixed in the world until lift-off, the
    /// swing paw blends from its lift-off spot to the authored
    /// placement. Without this, procedural paws rotate/translate
    /// with the rig and skate (measured stance slip 0.65-1.16 u/s
    /// circling close, vs 0.02 u/s straight). The anchor weight
    /// used to fade out as turnBlend rose (stepping turns pin paws
    /// via pawTurn), but measured 2027-01-01 the residual tight-
    /// circle slip lived exactly in that blend (0.19-0.22 u/s at
    /// partial blend vs 0.015 steady), and keeping the anchor at
    /// full weight through the turn cut slip r=0.8 w=1 0.104 ->
    /// 0.069, r=1.5 w=1.2 0.068 -> 0.016, r=0.8 w=2.5 0.084 ->
    /// 0.019 u/s with root path unchanged: a planted paw stays
    /// planted while the body turns around it, like a real cat
    /// shifting weight before lifting (Lavoie et al. 1995).
    /// Click/drag paws are never touched (press/drag modes
    /// excluded), preserving click accuracy.
    /// Final anatomical safeguard for locomotion/press/drag poses:
    /// mode-blend deltas and swing interpolation can still carry a
    /// paw outside IK reach even with clamped targets/anchors
    /// (measured 1.35x hind after drag release). Rest poses
    /// (sit/lie/sleep/stretch/both) keep their authored paws.
    private func clampPawsAnatomical(_ p: inout Pose) {
        guard [.move, .meow, .pawL, .pawR, .drag].contains(mode) else { return }
        let leg = physique.leg
        // Front centres mirror Rig's shoulder side offset, which
        // girth widens (0.070 * (1 + 0.6 * (girth - 1)) = 0.106 at
        // the chibi girth 1.86): with a fixed 0.07 centre a paw
        // crossing the body passed this clamp yet rendered 1.32x
        // IK reach from the real shoulder in repeated clicks
        // while running (measured 2027-01-01, criterion 12).
        let frontY = 0.07 * (1 + 0.6 * (physique.girth - 1))
        let centres = [V3(0.20, frontY, 0.36 + 0.34 * (leg - 1)),
                       V3(0.20, -frontY, 0.36 + 0.34 * (leg - 1)),
                       V3(-0.25, 0.106, 0.20), V3(-0.25, -0.106, 0.20)]
        let radii: [Float] = [0.36 * leg * 1.08, 0.36 * leg * 1.08,
                              0.38 * leg * 1.02, 0.38 * leg * 1.02]
        var paws = [p.pawFL, p.pawFR, p.pawHL, p.pawHR]
        for i in 0..<4 {
            let turn = p.pawTurn[i], tc = cos(turn), ts = sin(turn)
            var q = V3(paws[i].x * tc - paws[i].y * ts,
                       paws[i].x * ts + paws[i].y * tc, paws[i].z)
            let d = q - centres[i], l = simd_length(d)
            if l > radii[i] { q = centres[i] + d * (radii[i] / l) }
            paws[i] = V3(q.x * tc + q.y * ts, -q.x * ts + q.y * tc, q.z)
        }
        p.pawFL = paws[0]; p.pawFR = paws[1]; p.pawHL = paws[2]; p.pawHR = paws[3]
    }

    private func applyGroundPaws(_ p: inout Pose, _ unit: Double, _ dt: Float) {
        // No !settled gate: settled engages at speed < 0.12 while
        // `moving` (and the anchor weight) is still ~1 after a slow
        // creep-in, so cutting ground pinning that frame snapped a
        // planted hind paw 0.235u to authored (measured 2027-01-02,
        // scroll-notch settle). Letting weight decay with `moving`
        // (tau 0.05 once settled) gathers the paws under the body
        // over ~0.2 s instead; root/yaw/vel stay exactly 0.
        let active = (mode == .move || mode == .meow) && press == nil
            && playing == nil && moving > 0.05
        let rootG = D2(root.x / unit, root.y / (unit * Double(Rig.sinB)))
        let cs = Double(cos(yaw)), sn = Double(sin(yaw))
        // Re-seed lift/last state from the authored paws whenever
        // ground pinning is inactive (press/drag/settled): stale
        // lift-world points from before a click/drag teleported a
        // paw up to 9.6 units in one frame on release (measured).
        func reseed() {
            pawWasStance = [false, false, false, false]
            pawAnchor = [nil, nil, nil, nil]
            pawReplant = [0, 0, 0, 0]
            let authored = [p.pawFL, p.pawFR, p.pawHL, p.pawHR]
            for i in 0..<4 {
                let turn = p.pawTurn[i], tc = Double(cos(turn)), ts = Double(sin(turn))
                let q = authored[i]
                let local = V3(Float(Double(q.x) * tc - Double(q.y) * ts),
                               Float(Double(q.x) * ts + Double(q.y) * tc), q.z)
                pawLastLocal[i] = local; pawLiftLocal[i] = local
                pawLiftWorld[i] = rootG + D2(cs * Double(local.x) - sn * Double(local.y),
                                             sn * Double(local.x) + cs * Double(local.y))
            }
        }
        guard active else { reseed(); return }
        // Anchor weight reaches full at lower `moving`: close
        // shuffle after a retreat release runs at low moving and
        // partial weight let stance paws skate (slip 12.3% ->
        // 7.2% on the 43pt/s up-screen case, web Brain).
        let weight = smooth(0.15, 0.6, moving)
        guard weight > 0.001 else { reseed(); return }
        // Must match Anim.walk/run paw offsets + stance fractions.
        let walkOff: [Float] = [0.27, 0.76, 0, 0.51]
        let runOff: [Float] = [0.50, 0.57, 0, 0.07]
        let stanceFrac = lerp(Anim.walkStance, Anim.runStance, run)
        var paws = [p.pawFL, p.pawFR, p.pawHL, p.pawHR]
        for i in 0..<4 {
            // Effective paw position includes pawTurn (Rig rotates
            // the paw around the body centre by it); solve in that
            // space so fading turnBlend cannot swing planted paws.
            let turn = p.pawTurn[i], tc = Double(cos(turn)), ts = Double(sin(turn))
            let raw = paws[i]
            let authored = V3(Float(Double(raw.x) * tc - Double(raw.y) * ts),
                              Float(Double(raw.x) * ts + Double(raw.y) * tc), raw.z)
            let phase = gait + lerp(walkOff[i], runOff[i], run)
            let f = phase - floor(phase)
            // During a stepping turn the anchor phase must follow
            // the turn-step sequence (Anim.stepTurn late offsets,
            // swing 0.4), not the walk gait: gait-phase anchors held
            // hind paws planted through their authored swing,
            // dragging them across the body midline until both hind
            // paws coincided (measured min gap 0.001, cross-midline
            // up to 0.086, user 2027-01-01).
            let turnLate: Float = [0, 0.2, 0.6, 0.4][i]
            let tfRaw = turnU - turnLate
            let tf = tfRaw - floor(tfRaw)
            let turning = turnBlend > 0.5
            let stance = turning ? tf >= 0.4 : f < stanceFrac
            var out: V3
            if pawReplant[i] > 0 {
                // Early replant swing: paw lifts and re-places under
                // the hip instead of staying anchored across the body.
                pawReplant[i] = max(0, pawReplant[i] - dt)
                let k = clamp01(1 - pawReplant[i] / 0.15)
                let kk = Double(k * k * (3 - 2 * k))
                let targetW = rootG + D2(cs * Double(authored.x) - sn * Double(authored.y),
                                         sn * Double(authored.x) + cs * Double(authored.y))
                let swingW = pawReplantFrom[i] + (targetW - pawReplantFrom[i]) * kk
                let rel = swingW - rootG
                let swing = V3(Float(cs * rel.x + sn * rel.y),
                               Float(-sn * rel.x + cs * rel.y),
                               Anim.pawZ + sin(k * .pi) * 0.07)
                out = simd_mix(authored, swing, V3(repeating: weight))
                if pawReplant[i] <= 0 { pawAnchor[i] = targetW }
                pawWasStance[i] = false // replant is a swing, not stance
                pawLastLocal[i] = out
                paws[i] = V3(Float(Double(out.x) * tc + Double(out.y) * ts),
                             Float(-Double(out.x) * ts + Double(out.y) * tc), out.z)
                continue
            }
            if stance {
                if !pawWasStance[i] || pawAnchor[i] == nil {
                    pawAnchor[i] = rootG + D2(cs * Double(authored.x) - sn * Double(authored.y),
                                              sn * Double(authored.x) + cs * Double(authored.y))
                }
                let a = pawAnchor[i]! - rootG
                // Plant xy at the anchor, but let z descend with the
                // authored pose: leaving groom (licking paw at mouth
                // height, z ~0.51) the gait phase can call stance
                // while the mode blend is only ~0.12/0.30 done, and
                // forcing pawZ snapped the paw 0.36 -> 0.05 in one
                // frame (measured 2027-01-02). In steady gait the
                // authored stance z is pawZ, so this is a no-op.
                var local = V3(Float(cs * a.x + sn * a.y), Float(-sn * a.x + cs * a.y),
                               max(Anim.pawZ, authored.z))
                // Anatomical anchor clamp: a planted paw the body
                // has turned/moved away from must slide/replant, not
                // stretch the leg (measured hind reach 2.96x after
                // drag release with the old 0.34-from-base clamp).
                let shoulderApprox = V3(i < 2 ? 0.17 : -0.25,
                                        (i % 2 == 0 ? 0.106 : -0.106), i < 2 ? 0.18 : 0.19)
                let maxReach = (i < 2 ? 0.36 : 0.38) * physique.leg * 1.02
                let reach = simd_length(local - shoulderApprox)
                if reach > maxReach {
                    local = shoulderApprox + (local - shoulderApprox) * (maxReach / reach)
                    pawAnchor[i] = rootG + D2(cs * Double(local.x) - sn * Double(local.y),
                                              sn * Double(local.x) + cs * Double(local.y))
                }
                // Bound misalignment while turning: a planted paw
                // the body has rotated away from (hind paw crossing
                // the midline, or offset far from its base) steps
                // early and replants under the hip, like a real cat
                // pivoting (user 2027-01-01).
                let bases = [V3(0.18, 0.075, Anim.pawZ), V3(0.18, -0.075, Anim.pawZ),
                             V3(-0.27, 0.085, Anim.pawZ), V3(-0.27, -0.085, Anim.pawZ)]
                let baseY = bases[i].y * (1 + 0.3 * turnBlend)
                let dev = hypot(local.x - bases[i].x, local.y - baseY)
                let side: Float = i % 2 == 0 ? 1 : -1
                if (turnBlend > 0.25 || abs(yawVel) > 0.45),
                   dev > (i >= 2 ? 0.145 : 0.17) || (i >= 2 && side * local.y < 0.01) {
                    pawReplant[i] = 0.15
                    pawReplantFrom[i] = pawAnchor[i]!
                }
                out = simd_mix(authored, local, V3(repeating: weight))
            } else {
                // Swing starts at the world lift-off point (paw leaves
                // the ground where it was planted) and blends to the
                // authored placement in world space; holding the
                // lift spot in body space dragged the paw with the
                // root at full speed while z was still low.
                if pawWasStance[i] {
                    pawLiftLocal[i] = pawLastLocal[i]
                    // Lift from the planted anchor itself, not from
                    // last frame's local paw re-based on this frame's
                    // root: that re-basing teleported the paw forward
                    // by one root step at liftoff (measured slip ~1.0
                    // on the liftoff frame, harness slip 12-17% at
                    // run speed while true stance slip was ~1%,
                    // 2027-01-01). A real paw leaves the ground from
                    // where it was planted.
                    pawLiftWorld[i] = pawAnchor[i] ?? (rootG + D2(cs * Double(pawLastLocal[i].x) - sn * Double(pawLastLocal[i].y),
                                                 sn * Double(pawLastLocal[i].x) + cs * Double(pawLastLocal[i].y)))
                }
                // Swing progress must run in the direction turnU
                // actually travels: turning the other way, tf
                // decreases through the swing window, and k = tf/0.4
                // ran the swing backwards then snapped ~0.2u at
                // stance seeding (measured).
                let k = turning
                    ? clamp01(yawVel < -0.05 ? 1 - tf / 0.4 : tf / 0.4)
                    : clamp01((f - stanceFrac) / max(1 - stanceFrac, 0.01))
                // Stale lift guard: switching stance source (gait
                // <-> turn phase at turnBlend 0.5) can enter swing
                // without a stance transition, leaving pawLiftWorld
                // from an old cycle; the paw then teleports to that
                // stale spot (measured 0.26u/frame).
                if k < 0.25 {
                    let l = pawLastLocal[i]
                    // Last frame's paw in world space: pawLastLocal
                    // belongs to last frame's root, so re-basing it
                    // on this frame's root shifts it one root step
                    // forward -- at the 6.2 u/s cap that step is
                    // 0.103u, past the 0.10 stale threshold, so the
                    // guard fired on every fresh liftoff at full
                    // speed and re-introduced the liftoff teleport
                    // (measured slip 0.88 on liftoff frames at the
                    // harness limit speed, 2027-01-01).
                    let lastW = rootG - vel * Double(dt) + D2(cs * Double(l.x) - sn * Double(l.y),
                                           sn * Double(l.x) + cs * Double(l.y))
                    if simd_length(pawLiftWorld[i] - lastW) > 0.10 {
                        pawLiftWorld[i] = lastW
                    }
                }
                let kk = Double(k * k * (3 - 2 * k))
                let targetW = rootG + D2(cs * Double(authored.x) - sn * Double(authored.y),
                                         sn * Double(authored.x) + cs * Double(authored.y))
                let swingW = pawLiftWorld[i] + (targetW - pawLiftWorld[i]) * kk
                let rel = swingW - rootG
                let swing = V3(Float(cs * rel.x + sn * rel.y), Float(-sn * rel.x + cs * rel.y),
                               lerp(Anim.pawZ, authored.z, k))
                out = simd_mix(authored, swing, V3(repeating: weight))
            }
            pawWasStance[i] = stance
            pawLastLocal[i] = out
            paws[i] = V3(Float(Double(out.x) * tc + Double(out.y) * ts),
                         Float(-Double(out.x) * ts + Double(out.y) * tc), out.z)
        }
        p.pawFL = paws[0]; p.pawFR = paws[1]; p.pawHL = paws[2]; p.pawHR = paws[3]
    }

    private func updateGait(_ d: D2, _ unit: Double, _ dt: Float) {
        guard dt > 0 else { return }
        // Gait is driven by the body's actual ground velocity, so leg
        // speed always matches ground speed (no skating). Walk<->run
        // and moving use hysteresis so the gait does not flicker at a
        // threshold while accelerating or braking.
        let speed = Float(simd_length(vel))
        // Tau 0.03, not 0.07: vel is already jerk-capped smooth, so a
        // long gait lag only desyncs cadence from ground speed during
        // accel/brake (random-walk pointer, measured 2027-01-03:
        // |gait-ground| max 0.91 -> 0.39 u/s, skate integral /2.4,
        // cadence jerk +~6%).
        gaitSpeed += (speed - gaitSpeed) * ease(dt, 0.03)
        if runLatch { if speed < 2.5 { runLatch = false } }
        else if speed > 3.3 { runLatch = true }
        let runTarget: Float = stepTurn ? 0
            : runLatch ? max(0.65, smooth(2.6, 3.8, speed)) : smooth(2.6, 3.8, speed) * 0.5
        run += (runTarget - run) * ease(dt, 0.16)
        if settled { movingLatch = false }
        else if stepTurn { movingLatch = true }
        else if movingLatch { if speed < 0.12, abs(yawVel) < 0.5 { movingLatch = false } }
        else if speed > 0.32 || abs(yawVel) > 0.9 { movingLatch = true }
        // Ramp reaches full walk pose by 0.25 u/s (was 0.4): a slow
        // sustained retreat at 0.2 u/s sat at moving 0.32, so the
        // ground-paw anchor weight smooth(0.25, 0.85, moving) was
        // ~0.03 and stance paws slid with the root (84% slip,
        // measured 2027-01-01). A cat translating steadily is
        // walking, however slowly; start/stop softness comes from
        // the ease below and the latch hysteresis.
        let movingTarget: Float = stepTurn ? 1 : movingLatch ? 1 : smooth(0.05, 0.25, speed)
        moving += (movingTarget - moving) * ease(dt, settled ? 0.05 : 0.09)
        if settled, moving < 0.01 { moving = 0; gaitSpeed = 0 }
        if gaitSpeed < 0.01 { gaitSpeed = 0; if moving < 0.005 { moving = 0 } }
        // Stride cycle matched to Anim.walk/run; turning also steps.
        // Equivalent ground rate from yaw uses the paw radius from
        // the body centre (~0.28-0.32): at 0.16 the cadence lagged
        // the turn, stance lasted so long the planted paw hit the
        // anatomical anchor clamp and slid (tight-circle stance
        // slip 0.153 u/s at r=0.8 w=1, 0.104 at 0.32; measured
        // 2027-01-01). Real cats gate stance->swing on unloading +
        // hip extension, so a turning cat steps sooner, not later.
        let leg = max(physique.leg, 0.25)
        // Cycle ground distance = 2*stride/stance (Anim.walkStride/
        // runStride): longer legs + suspension stance fraction give
        // a longer bound cycle, so cadence falls at the same speed
        // cap instead of legs blurring like a machine (2027-01-01).
        let walkCycle: Float = 2 * Anim.walkStride(leg) / Anim.walkStance
        let runCycle: Float = 2 * Anim.runStride(leg) / Anim.runStance
        let cycle = lerp(walkCycle, runCycle, run)
        let cap = lerp(7.5, 9, run) / sqrt(leg)
        let facing = D2(Double(cos(yaw)), Double(sin(yaw)))
        let along = Float(simd_dot(vel, facing))
        let turnStep = abs(yawVel) * 0.42 // longer legs, larger paw radius (2027-01-01)
        let groundRate = max(abs(along), turnStep)
        let r = groundRate / cycle, knee = cap * 0.8
        let rate = r < knee ? r : knee + cap * 0.2 * (1 - exp(-(r - knee) / (cap * 0.2)))
        // Phase always advances; stride direction eases through 0
        // instead of rewinding phase (see AnimContext.gaitDir).
        gaitDir += ((along < -0.05 ? -1 : 1) - gaitDir) * ease(dt, 0.12)
        gait += rate * min(dt, 0.1)
        // Body bound/sway phase at believable frequency, decoupled
        // from leg cadence (see AnimContext.bodyPhase).
        // Bound arch locked to every second gait cycle (rate/2),
        // capped so the spine never jolts; walk sway slower still.
        let walkFreq = min(2.2, speed / 1.0), runFreq = min(3.4, rate * 0.5)
        let bodyFreq = stepTurn ? 0 : lerp(walkFreq, runFreq, run)
        bodyPhase += bodyFreq * min(dt, 0.1)
        if playing == .move || playing == .drag {
            run = playing == .move ? smooth(1.2, 1.5, playT) : 0; moving = 1; gait += 2 * min(dt, 0.1)
            bodyPhase += 2 * min(dt, 0.1)
        }
        gait -= gait.rounded(.down)
        bodyPhase -= bodyPhase.rounded(.down)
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
        // Anatomical clamp (fork): front legs total 0.36*leg in Rig
        // (0.18 at chibi leg 0.5). The authored limits (0.8 press /
        // 0.6 drag from the shoulder) stretched the forearm capsule
        // to 2-4x its segment -- the long/jumping leg bug when
        // clicking or hold-dragging while running (user 2026-12-31,
        // repo-wide: web port reproduced Swift exactly). The cat
        // steps closer instead (pressApproach) and swats/grips only
        // within reach; a far click is pounced toward, not touched
        // instantly by a telescoping leg.
        let legTotal = 0.36 * physique.leg
        if mode == .drag { return limit(onRay(Brain.ballZ), V3(0.2, 0, 0.25), legTotal * 0.95) }
        let shoulder = V3(0.2, mode == .pawR ? -0.07 : 0.07, 0.36 + 0.34 * (physique.leg - 1))
        let a = onRay(0), b = onRay(1) - a
        let more = max(0, room.top) // 頭大、腿長時點擊點比較遠，手也要伸得比較長
        let q = onRay(max(0.035, min(1.1 + more, simd_dot(shoulder - a, b) / simd_dot(b, b))))
        // 手掌中心退一點，讓指尖剛好壓在點擊點上
        let d = q - shoulder, l = max(simd_length(d), 1e-3)
        return limit(q - d / l * 0.03, shoulder, legTotal * 1.05)
    }

    // MARK: - 姿勢

    private func pose(_ c: AnimContext) -> Pose {
        let t = playing != nil ? playT : modeT
        var p = poseMode(c, t)
        // Interruptions keep the wobble: click/drag/tentative chase
        // poses get the dizzy overlay while dose remains.
        if mode != .dizzy, mode != .roll,
           shakeMode == .dizzy || dizzyAfterT >= 0 {
            Anim.dizzyOverlay(&p, c)
        }
        return p
    }

    private func poseMode(_ c: AnimContext, _ t: Float) -> Pose {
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
            return Anim.dizzy(c, t: playing != nil ? t : dizzyPhase)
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
        if playing == nil, shakeMode == .dizzy, mode != .dizzy, mode != .roll,
           !wakeStretchPending {
            return dizzyPhase < dizzyDuration - 0.55
                ? [Effect(kind: .stars, t: max(0, dizzyClock - 0.45))] : []
        }
        switch mode {
        case .purr: return [Effect(kind: .hearts, t: t)]
        case .sleep: return t > 0.6 && wakeT < 0 ? [Effect(kind: .zzz, t: t - 0.6)] : []
        case .meow: return [Effect(kind: .meow, t: playing != nil ? t : meowT ?? 0)]
        case .load: return [Effect(kind: .loadDots, t: t)]
        case .dizzy:
            let s = playing != nil ? playT : dizzyPhase
            let dur = playing != nil ? 5.0 : dizzyDuration
            let starT = playing != nil ? s - 0.45 : dizzyClock - 0.45
            return s < 0.45 ? [Effect(kind: .shakeLines, t: t)]
                : s < dur - 0.55 ? [Effect(kind: .stars, t: max(0, starT))] : []
        case .roll: return [Effect(kind: .rollArcs, t: t)]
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
    /// Fork dizzy dose input: how violent the shake is, 0...1,
    /// plus the raw speed/swing for stimulus continuation.
    private(set) var intensity: Float = 0
    private(set) var lastSpeed: Double = 0, lastSwing: Double = 0

    mutating func reset() {
        turns = []; dir = 0; travelY = []
        intensity = 0; lastSpeed = 0; lastSwing = 0
    }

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
    mutating func kind(_ now: Double) -> Mode? {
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
        lastSpeed = speed; lastSwing = sum / 4
        let bySpeed = min(1, max(0, (speed - 1000) / 1200))
        let bySwing = min(1, max(0, (sum / 4 - 70) / 90))
        intensity = Float(0.6 * bySpeed + 0.4 * bySwing)
        if speed > 1000, sum / 4 > 70 { return .dizzy }
        return .purr
    }
}
