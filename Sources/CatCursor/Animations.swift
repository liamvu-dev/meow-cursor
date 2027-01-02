import simd

/// 11 種互動，加上休息時的幾個小動作。
enum Mode: String, CaseIterable {
    case move, pawL, pawR, both, drag, load, roll, meow, purr, dizzy
    case sit, groom, lie, sleep, stretch
}

/// 動作函式需要知道的外部狀況。
struct AnimContext {
    var time: Float = 0          // 全域時間（呼吸、尾巴）
    var gait: Float = 0          // 步態相位，1 = 走完一個循環
    var run: Float = 0           // 0 走、1 跑
    var moving: Float = 0        // 0 站著、1 正在移動
    var spin: Float = 0          // 滾動時累積的翻滾角
    var target = V3(0.55, 0, 0.1) // 點擊位置換算到貓座標
    var press: Float = 0         // 按住時 1，放開回 0
    var blink: Float = 0
    /// Fork: leg-length multiplier (Physique.leg). Stride, foot lift and
    /// raised-paw gestures scale with it, so stub legs scurry and wave
    /// instead of stretching past their IK reach. Brain scales the gait
    /// cycle by the same factor; 1 = original motion.
    var leg: Float = 1
    /// 觀眾看到的是貓的哪一側：1 左側、-1 右側。尾巴、側躺、理毛都朝那側做，才看得到
    var side: Float = 1
    /// Fork ground-contact turn: accumulated stepping-turn phase
    /// (6 steps per revolution, same unit as Anim.turning's u) and
    /// how much of the pose is the planted stepping turn vs gait.
    /// Body yaw only advances through these steps when the cursor
    /// circles close -- feet lift/place in sequence instead of the
    /// whole rig rotating over planted paws (user 2026-12-31:
    /// circling cursor felt like turning while being dragged, feet
    /// not touching the ground).
    var turnU: Float = 0
    var turnBlend: Float = 0
    /// Fork: body bound/sway phase (cycles), decoupled from leg gait.
    /// Legs cycle at up to ~14 Hz at run speed (short stride, fast
    /// cadence the user asked for); locking spine arch/lift/bob to
    /// that phase made the whole body jolt at 14 Hz with 0.07-unit
    /// lift amplitude (user 2026-12-31: running fast, body jerks).
    /// Brain advances this at a believable bound frequency
    /// (<= ~2.9 Hz); -1 = preview contexts, fall back to gait.
    var bodyPhase: Float = -1
    /// Fork: drag grip 0...1. 1 = both front paws gripping the
    /// pointer/ball, 0 = grip slipped (pointer too far/fast), cat
    /// chases in a normal gait instead of stretching its legs to a
    /// far pin target. Brain drives it with hysteresis.
    var grip: Float = 1
    /// Fork: stride direction -1...1. Gait phase itself always
    /// advances; reversing the phase when momentum pointed backward
    /// rewound swing paws to their lift-off spots and teleported
    /// them on replant (measured hind reach 2.61x after drag
    /// release). Brain eases this through 0 on direction changes.
    var gaitDir: Float = 1
    /// Fork dizzy recovery (user 2027-01-01: the old dizzy exit was
    /// too fast to believe). Brain owns the dose (0...1 from how long
    /// and how fast the cursor circled/shook), the phase timeline
    /// length, the vestibular direction and an integrated wobble
    /// phase in cycles whose frequency decays during recovery.
    /// Defaults are the panel/preview dose; dizzyWobble -1 means a
    /// static preview, which derives the phase from t instead.
    var dizzyDose: Float = 0.65
    var dizzyDuration: Float = 5.0
    var dizzyDir: Float = 1
    var dizzyWobble: Float = -1
}

enum Anim {
    static let pawZ: Float = 0.045

    /// Fork: how far a free raised paw reaches from the chest, by leg
    /// length. The gesture targets below were authored for the standard
    /// skeleton; at leg 0.5 the IK reach halves but the target does not, so
    /// the forearm capsule stretched to ~1.9x its segment (both/groom,
    /// measured against Rig's physique fit). leg^0.75 brings both to ~1.0x
    /// and groom to ~1.26x reach. Capped at 1: long legs keep the original
    /// gesture, and leg = 1 is bit-identical. Pinned paws (click/drag) and
    /// grounded paws are never scaled -- they must stay where they are.
    private static func reachScale(_ c: AnimContext) -> Float {
        let leg = max(c.leg, 0.01)
        return min(1, sqrt(leg * sqrt(leg))) // leg^0.75
    }

    /// Fork: walk stride/lift scale by leg. Scaling by leg itself (0.5 at
    /// the chibi physique) kept IK reach at 0.86 of the leg segments but
    /// the step vanished under the fat body -- a rendered gait cycle
    /// (render_walk_gif.py) showed the paws barely reading. sqrt(leg)
    /// restores the standard cat's reach ratio (0.94 vs 0.937, measured
    /// over 4000 gait phases, sim_walk_stride.py) with a 41% longer
    /// stride. Long legs keep scaling by leg; leg = 1 is unchanged.
    /// Brain's gait cycle must use this same scale or the feet slide.
    static func gaitScale(_ leg: Float) -> Float {
        max(leg, min(1, sqrt(max(leg, 0.01))))
    }

    /// Fork organic gait (2027-01-01, user: legs a bit longer, running
    /// legs looked like a machine). Longer home legs (0.50 -> 0.62)
    /// carry a longer stride and the run gets a real suspension
    /// phase: stance fraction 0.42 -> 0.30, so one bound cycle covers
    /// 2*stride/stance of ground and cadence at 5 u/s drops from
    /// ~12.4 to ~5.1 Hz at the same speed cap. Brain's gait cycle and
    /// ground-paw stance detection must use these same numbers or
    /// the feet skate. Walk stride grows likewise (cadence at
    /// 1.6 u/s ~7.5 -> ~4.3 Hz); diagonal pairs, slight offsets.
    static let walkStance: Float = 0.62
    static let runStance: Float = 0.30
    static func walkStride(_ leg: Float) -> Float { 0.145 * gaitScale(leg) }
    static func runStride(_ leg: Float) -> Float { 0.185 * gaitScale(leg) }

    /// Fork: paw pull-in for the two rest poses whose targets visibly
    /// outrun stub legs. A rendered sheet of sit/lie/sleep/stretch/dizzy
    /// at leg 0.50 (render_rest_poses.py) showed the thick leg capsules
    /// hide the paper IK excess in sit/lie/sleep (hind 1.84/1.57, front
    /// 1.39), so those grounded paws stay put; stretch front paws (2.08x
    /// reach) and the dizzy fallen sprawl (1.63x) read as long thin legs.
    /// Scaling their offset from chest/hip by 1 - 0.5*(1 - leg) brings
    /// stretch to 1.71x and dizzy to 1.17x (sim_rest_paws.py) while the
    /// play-bow / fallen silhouette survives. leg >= 1 is unchanged.
    private static func restPull(_ c: AnimContext) -> Float {
        1 - 0.5 * max(0, 1 - c.leg)
    }

    // Idle life is deliberately subtle (fork, 2026-12-31): with the
    // pointer stationary the cat must read as standing still --
    // breathing ~0.003 units, tail micro-sway ~0.035 rad, blink.
    // Larger continuous sway read as 'not standing still' to the user.
    static func stand(_ c: AnimContext) -> Pose {
        var p = Pose()
        let br = sin(c.time * 2.2)
        p.hip = V3(-0.25, 0, 0.385 + br * 0.0015)
        p.chest = V3(0.15, 0, 0.40 + br * 0.003)
        p.head = V3(0.31, 0, 0.66 + br * 0.0035)
        p.pawFL = V3(0.18, 0.075, pawZ); p.pawFR = V3(0.18, -0.075, pawZ)
        p.pawHL = V3(-0.27, 0.085, pawZ); p.pawHR = V3(-0.27, -0.085, pawZ)
        p.tailPitch = 0.75 + sin(c.time * 1.3) * 0.02
        p.tailCurl = 0.10 + sin(c.time * 1.3 + 0.8) * 0.015
        p.tailYaw = sin(c.time * 1.7) * 0.035
        p.tailYawCurl = sin(c.time * 1.7 - 0.7) * 0.025
        p.eyeOpen = 1 - c.blink
        return p
    }

    static func move(_ c: AnimContext) -> Pose {
        let s = stand(c)
        guard c.moving > 0.001 || c.turnBlend > 0.001 else { return s }
        let gait = Pose.mix(s, Pose.mix(walk(c, s), run(c, s), c.run), c.moving)
        guard c.turnBlend > 0.001 else { return gait }
        return Pose.mix(gait, stepTurn(c, s), clamp01(c.turnBlend))
    }

    /// Planted stepping turn: root stays put (Brain brakes translation
    /// to zero), paws lift/place in sequence via turningStep, weight
    /// shifts side to side with a small bob. Stance paws are pinned
    /// by pawTurn counter-rotation, so yaw advances only as feet step.
    private static func stepTurn(_ c: AnimContext, _ s: Pose) -> Pose {
        var p = s
        let u = c.turnU
        let fl = turningStep(s.pawFL, u, 0), fr = turningStep(s.pawFR, u, 0.2)
        let hr = turningStep(s.pawHR, u, 0.4), hl = turningStep(s.pawHL, u, 0.6)
        p.pawFL = fl.paw; p.pawFR = fr.paw; p.pawHL = hl.paw; p.pawHR = hr.paw
        p.pawTurn = SIMD4(fl.turn, fr.turn, hl.turn, hr.turn)
        let sway = sin(u * tau), bob = cos(u * tau * 2)
        p.roll = sway * 0.045
        p.hip += V3(0, sway * 0.016, bob * 0.008 - 0.006)
        p.chest += V3(0, -sway * 0.012, -bob * 0.007 - 0.006)
        p.head += V3(0, -sway * 0.008, -bob * 0.006 - 0.004)
        p.tailPitch = 0.9; p.tailCurl = 0.09
        p.tailYaw = -sway * 0.12; p.tailYawCurl = -sway * 0.05
        return p
    }

    /// Continuous version of turning() for an unbounded stepping
    /// turn in either direction: each paw swings for 0.4 of a step,
    /// then stays planted (pawTurn exactly cancels body yaw) for
    /// the remaining 0.6 while the body rotates over it.
    private static func turningStep(_ base: V3, _ u: Float, _ late: Float) -> (paw: V3, turn: Float) {
        let swing: Float = 0.4, n = turnSteps, i = floor(u - late)
        let f = clamp01((u - late - i) / swing), k = f * f * (3 - 2 * f)
        func planted(_ j: Float) -> Float { j - 1 + late + swing / 2 + 0.5 }
        let up = f < 1 ? sin(f * .pi) * 0.08 : 0
        return (V3(base.x, base.y * 1.3, base.z + up),
                (lerp(planted(i), planted(i + 1), k) - u) / n * tau)
    }

    /// One paw's cycle. Anti-machine (2027-01-01): stride/lift carry
    /// a slow deterministic variation per leg (seed) and per cycle --
    /// continuous in phase, no random jitter -- swing easing is
    /// asymmetric (slow lift-off, quicker reach), lift peaks late,
    /// and the paw swings slightly outward. Stance stays linear and
    /// Brain anchors planted paws in world space, so variation in
    /// the authored plant point cannot skate the foot.
    private static func foot(_ phase: Float, stride: Float, lift: Float, stance: Float, seed: Float) -> (Float, Float, Float) {
        let ampVar: Float = 1 + 0.06 * sin(phase * tau * 0.31 + seed)
            + 0.035 * sin(phase * tau * 0.83 + seed * 1.7)
        let liftVar: Float = 1 + 0.16 * sin(phase * tau * 0.47 + seed * 2.3)
        let amp = stride * ampVar
        let f = phase - floor(phase)
        if f < stance { return (lerp(amp, -amp, f / stance), 0, 0) }
        let k = (f - stance) / (1 - stance)
        var e = k * k * (3 - 2 * k)
        e += 0.10 * sin(k * .pi) * (k - 0.5)
        let z = sin(k * .pi) * (0.82 + 0.36 * k) * lift * liftVar
        return (lerp(-amp, amp, e), z, sin(k * .pi) * 0.012)
    }

    private static func walk(_ c: AnimContext, _ s: Pose) -> Pose {
        var p = s
        let gs = gaitScale(c.leg)
        func step(_ base: V3, _ off: Float, _ seed: Float, _ side: Float) -> V3 {
            let (x, z, sway) = foot(c.gait + off, stride: walkStride(c.leg),
                                    lift: 0.085 * gs, stance: walkStance, seed: seed)
            return base + V3(x * c.gaitDir, side * sway, z)
        }
        // Diagonal pairs with slightly uneven offsets (not metronome).
        p.pawHL = step(s.pawHL, 0, 0.0, 1); p.pawFL = step(s.pawFL, 0.27, 1.9, 1)
        p.pawHR = step(s.pawHR, 0.51, 3.7, -1); p.pawFR = step(s.pawFR, 0.76, 5.4, -1)
        // Body sway runs on bodyPhase (<= ~2.4 Hz), not leg gait
        // (~10 Hz at walk speed): sway locked to gait read as body
        // vibration, not waddle (user 2026-12-31).
        let a = (c.bodyPhase >= 0 ? c.bodyPhase : c.gait) * tau
        // Fork: stub legs waddle. The sway/bob below were authored for the
        // standard skeleton and disappear under the chibi body, so amplify
        // them and add a whole-body roll, all scaled by (1 - leg): at
        // leg 0.5 roll is +-0.055 rad (paw ground shift ~0.006, far under
        // the toe radius) and leg = 1 keeps the original numbers exactly.
        let stub = max(0, 1 - c.leg), sway = 1 + 1.2 * stub, bob = 1 + 0.8 * stub
        p.roll = 0.11 * stub * sin(a)
        p.hip += V3(0, sin(a) * 0.012 * sway, cos(a * 2) * 0.007 * bob)
        p.chest += V3(0, -sin(a) * 0.012 * sway, cos(a * 2 + 1.2) * 0.007 * bob)
        p.head += V3(cos(a * 2) * 0.006 * bob, -sin(a) * 0.006 * sway, cos(a * 2 + 1.6) * 0.008 * bob - 0.01)
        p.tailPitch = 0.95; p.tailCurl = 0.09 + sin(a) * 0.03
        p.tailYaw = sin(a) * 0.16; p.tailYawCurl = sin(a - 0.9) * 0.07
        return p
    }

    private static func run(_ c: AnimContext, _ s: Pose) -> Pose {
        var p = s
        let gs = gaitScale(c.leg)
        func step(_ base: V3, _ off: Float, _ seed: Float, _ side: Float, _ lift: Float) -> V3 {
            let (x, z, sway) = foot(c.gait + off, stride: runStride(c.leg),
                                    lift: lift * gs, stance: runStance, seed: seed)
            return base + V3(x * c.gaitDir, side * sway, z)
        }
        // Bound: hind pair pushes together, front pair lands half a
        // cycle later, each pair slightly split; long swing/air time
        // between contacts is the suspension phase.
        p.pawHL = step(s.pawHL, 0, 0.4, 1, 0.11); p.pawHR = step(s.pawHR, 0.07, 2.6, -1, 0.11)
        p.pawFL = step(s.pawFL, 0.50, 4.1, 1, 0.13); p.pawFR = step(s.pawFR, 0.57, 5.9, -1, 0.13)
        // Bound cycle on bodyPhase (<= ~2.9 Hz, one arch per bound),
        // not leg gait (~14 Hz): arch/lift/bob at gait frequency was
        // the fast-run body jolt (chest z amplitude 0.076 at 14 Hz,
        // lift acceleration spikes ~700 u/s^2 from max(0,sin) kinks).
        let a = (c.bodyPhase >= 0 ? c.bodyPhase : c.gait) * tau
        let ext = sin(a + 0.6)
        p.hip += V3(-0.02 * ext - 0.02, 0, 0.02 * sin(a + 2.2) - 0.03)
        p.chest += V3(0.035 * ext + 0.02, 0, 0.02 * sin(a - 0.9) - 0.04)
        p.head += V3(0.035 * ext + 0.07, 0, 0.015 * sin(a - 1.4) - 0.10)
        // Fork: stub legs bound instead of striding longer. Run stride
        // stays scaled by leg: at leg 0.5 the IK reach ratio is already
        // 1.081 vs the standard cat's 1.065, and sqrt(leg) stride would
        // stretch it to 1.279 (sim_run_stride.py, 4000 gait phases).
        // So the airborne phase carries the run instead -- spine arch
        // and whole-body lift amplified by (1 - leg): at leg 0.5 arch
        // x1.4, lift x1.45 (max 0.073). Arch only moves the spine
        // midpoint and lift shifts the whole cat (Rig accounts for it
        // in the elbow ground clamp), so paw targets, IK reach and
        // Brain's gait cycle are untouched. leg >= 1 is unchanged.
        let stub = max(0, 1 - c.leg)
        p.arch = -0.035 * ext * (1 + 0.4 * stub)
        // Smooth airborne hump: (0.5+0.5sin)^1.5 has no derivative
        // kink where max(0,sin) used to slam lift acceleration.
        let air = 0.5 + 0.5 * sin(a + 1.2)
        p.lift = air * sqrt(air) * 0.032 * (1 + 0.5 * stub)
        p.earBack = 0.50 + 0.10 * sin(a + 0.9)
        p.tailPitch = 0.25 + sin(a) * 0.12; p.tailCurl = 0.03 - sin(a + 0.6) * 0.05
        p.tailYaw = sin(a - 1.1) * 0.07; p.tailYawCurl = sin(a - 1.9) * 0.04
        return p
    }

    /// 單手拍：先收再打出去，按住不放就一直壓著。目標在高處（背對觀眾時）會站起來搆。
    static func paw(_ c: AnimContext, t: Float, left: Bool) -> Pose {
        var p = move(c)
        // Fork realism: a short wind-up (paw draws back, body crouches)
        // before the strike lands at ~0.14 s -- quick, but not instant.
        let wind = bump(t / 0.11) * c.press
        let k = smooth(0.045, 0.14, t) * c.press, side: Float = left ? 1 : -1
        let up = smooth(0.45, 0.85, c.target.z), low = 1 - up
        let far = clamp01((c.target.x - 0.45) / 0.3) * low
        let rest = left ? p.pawFL : p.pawFR, other = left ? p.pawFR : p.pawFL
        p.hip = simd_mix(p.hip, V3(-0.12, 0, 0.32), V3(repeating: up * k)) + V3(0.03 * far, 0, 0.01 * low) * k
        p.chest = simd_mix(p.chest, V3(0.05, 0, 0.62), V3(repeating: up * k)) + V3(0.05 + 0.05 * far, side * 0.01, -0.03 - 0.04 * far) * (k * low)
        p.head = simd_mix(p.head, V3(0.06, -side * 0.05, 0.84), V3(repeating: up * k)) + V3(0.05 + 0.03 * far, -side * 0.03, -0.05 - 0.03 * far) * (k * low)
        let hit = rest + (c.target - rest) * k + V3(-0.055, side * 0.02, 0.055) * wind + V3(-0.02, 0, 0.10) * bump(max(0, t - 0.045) / 0.11)
        p.chest.z -= wind * 0.025; p.head.z -= wind * 0.02; p.earBack += wind * 0.18
        let idle = simd_mix(other, V3(0.20, -side * 0.08, 0.50), V3(repeating: up * k))
        if left { p.pawFL = hit; p.pawFR = idle } else { p.pawFR = hit; p.pawFL = idle }
        // Fork: standing up to reach a high target, stub hind legs step
        // under the hip like both() does. Left at the stand position they
        // measure 1.43x IK reach at leg 0.50 (sim_pin_reach.py, Brain's
        // real target over a yaw sweep); stepped under, 1.13x. Scaled by
        // stub length so leg >= 1 keeps the original pose exactly, and
        // the pinned paw still lands on the click point.
        let step = up * k * min(1, 2 * max(0, 1 - c.leg))
        if step > 0 {
            p.pawHL = simd_mix(p.pawHL, V3(-0.08, 0.10, pawZ), V3(repeating: step))
            p.pawHR = simd_mix(p.pawHR, V3(-0.08, -0.10, pawZ), V3(repeating: step))
        }
        p.pin = k
        p.headYaw = side * 0.10 * k; p.headPitch = (0.25 * up - 0.12 * low) * k; p.headRoll = -side * 0.06 * k
        p.tailPitch = lerp(p.tailPitch, 0.25, up * k); p.tailCurl = 0.10 + sin(t * 16) * 0.05
        return p
    }

    /// 中鍵：站起來張開雙手。
    static func both(_ c: AnimContext, t: Float) -> Pose {
        var p = stand(c)
        // Rear-up scales with the press envelope like a paw strike:
        // ignoring c.press left the pose fully reared until the mode
        // exited, where the move-mode anatomical clamp (inactive in
        // .both) snapped the front paws down 0.26-0.54/frame in one
        // frame (middle button, measured 2027-01-02). Held press=1
        // is unchanged; release lowers over the 0.12 s decay.
        let k = smooth(0.03, 0.18, t) * c.press // crouch/anticipation before rearing up
        let w = sin(t * 11) * 0.02
        p.hip = simd_mix(p.hip, V3(-0.12, 0, 0.30), V3(repeating: k))
        p.chest = simd_mix(p.chest, V3(0.02, 0, 0.60), V3(repeating: k))
        p.head = simd_mix(p.head, V3(0.09, 0, 0.87), V3(repeating: k))
        let chestUp = V3(0.02, 0, 0.60), reach = reachScale(c)
        p.pawFL = simd_mix(p.pawFL, chestUp + (V3(0.22, 0.31, 0.76 + w) - chestUp) * reach, V3(repeating: k))
        p.pawFR = simd_mix(p.pawFR, chestUp + (V3(0.22, -0.31, 0.76 - w) - chestUp) * reach, V3(repeating: k))
        p.pawHL = V3(-0.08, 0.10, pawZ); p.pawHR = V3(-0.08, -0.10, pawZ)
        p.tailPitch = lerp(p.tailPitch, 0.15, k)
        p.lift = bump(t / 0.22) * 0.06
        return p
    }

    /// 拖曳：兩隻前手搭在毛線球上緣，屁股抬高往前推。
    static func drag(_ c: AnimContext) -> Pose {
        let base = move(c)
        var p = base
        let w = sin(c.time * 7) * 0.04
        p.chest = V3(0.13, 0, 0.31); p.hip = V3(-0.23, w * 0.4, 0.40)
        p.head = V3(0.22, 0, 0.55); p.headPitch = -0.15
        // Paw offsets pulled in/down from the authored (-0.07, +-0.08,
        // +0.17): with the anatomical target clamp in Brain.reach the
        // old offsets still stretched stub front legs to ~1.4x reach.
        p.pawFL = c.target + V3(-0.10, 0.08, 0.10 + w * 0.4); p.pawFR = c.target + V3(-0.10, -0.08, 0.10 - w * 0.4)
        // Per-paw anatomical clamp: a sideways drag target puts one
        // paw across the body (measured 1.44x reach) even when the
        // target centre is clamped in Brain.reach.
        let maxReach = 0.36 * c.leg * 1.05
        func clampPaw(_ q: V3, _ side: Float) -> V3 {
            let sh = V3(0.17, side * 0.106, 0.18), d = q - sh, l = simd_length(d)
            return l > maxReach ? sh + d * (maxReach / l) : q
        }
        p.pawFL = clampPaw(p.pawFL, 1); p.pawFR = clampPaw(p.pawFR, -1)
        p.pin = 1; p.tailPitch = 1.15; p.tailYaw = sin(c.time * 6) * 0.35; p.tailYawCurl = sin(c.time * 6 - 1) * 0.08
        p.earBack = 0; p.lift = 0; p.arch = -0.03
        // Grip slipped (pointer far/fast): blend back to the chase
        // gait instead of pinning paws to a far target (leg stretch
        // / jumping, user 2026-12-31). Brain drives c.grip.
        return Pose.mix(base, p, clamp01(c.grip))
    }

    static func sit(_ c: AnimContext) -> Pose {
        var p = stand(c)
        let br = sin(c.time * 2.0)
        p.hip = V3(-0.17, 0, 0.165); p.chest = V3(0.06, 0, 0.40 + br * 0.003)
        p.head = V3(0.15, 0, 0.68 + br * 0.004)
        p.pawFL = V3(0.17, 0.06, pawZ); p.pawFR = V3(0.17, -0.06, pawZ)
        p.pawHL = V3(0.05, 0.135, pawZ); p.pawHR = V3(0.05, -0.135, pawZ)
        p.kneeUp = 1; p.arch = 0.03
        p.tailPitch = -0.35; p.tailCurl = 0.06
        p.tailYaw = c.side * (0.75 + sin(c.time * 1.1) * 0.04); p.tailYawCurl = c.side * (0.27 + sin(c.time * 1.1 - 0.8) * 0.025)
        let look = sin(c.time * 0.55)
        p.headYaw = look * abs(look) * 0.12
        p.headRoll = sin(c.time * 0.37) * 0.02
        return p
    }

    static func load(_ c: AnimContext) -> Pose {
        var p = sit(c)
        let a = c.time * 4
        p.headYaw = cos(a) * 0.16; p.headPitch = sin(a) * 0.12
        p.lookY = cos(a) * 0.012; p.lookZ = sin(a) * 0.012
        p.tailYaw = c.side * (0.3 + sin(c.time * 5) * 0.40); p.tailYawCurl = c.side * (0.12 + sin(c.time * 5 - 0.9) * 0.12)
        return p
    }

    /// 坐著舔手。
    static func groom(_ c: AnimContext, t: Float) -> Pose {
        var p = sit(c)
        let k = smooth(0, 0.35, t) * (1 - smooth(2.6, 2.95, t))
        let lick = sin(t * 13)
        let up = p.chest + (V3(0.33, 0.045 * c.side, 0.54 + lick * 0.018) - p.chest) * reachScale(c)
        if c.side > 0 { p.pawFL = simd_mix(p.pawFL, up, V3(repeating: k)) } else { p.pawFR = simd_mix(p.pawFR, up, V3(repeating: k)) }
        p.headPitch = (-0.30 + lick * 0.10) * k; p.headYaw = 0.10 * k * c.side; p.headRoll = 0.12 * k * c.side
        p.eyeOpen = lerp(p.eyeOpen, 0.0, k); p.mouth = k * (0.25 + 0.2 * lick)
        return p
    }

    static func lie(_ c: AnimContext) -> Pose {
        var p = stand(c)
        let br = sin(c.time * 1.7)
        // 肚子貼地、前臂平放、後腳收在身體旁。手腳離身體太遠時，鏡頭從上往下看會像踩在更低的地方
        p.hip = V3(-0.21, 0, 0.122 + br * 0.0015); p.chest = V3(0.12, 0, 0.128 + br * 0.0025)
        p.head = V3(0.24, 0, 0.36 + br * 0.004)
        p.pawFL = V3(0.29, 0.06, pawZ); p.pawFR = V3(0.29, -0.06, pawZ)
        p.pawHL = V3(0.03, 0.11, pawZ); p.pawHR = V3(0.03, -0.11, pawZ)
        p.kneeUp = 0.3; p.girth = 0.012
        p.tailPitch = -0.50; p.tailCurl = 0.08 // 往下垂到地上，不然會浮在半空
        p.tailYaw = 0.10 * c.side; p.tailYawCurl = (0.10 + sin(c.time * 0.9) * 0.02) * c.side
        p.eyeOpen = min(p.eyeOpen, 0.72)
        return p
    }

    static func sleep(_ c: AnimContext) -> Pose {
        var p = lie(c)
        let br = sin(c.time * 1.25)
        let y = 0.02 * c.side
        p.hip = V3(-0.18, y, 0.124 + br * 0.004); p.chest = V3(0.10, y, 0.122 + br * 0.005)
        p.head = V3(0.25, 0.05 * c.side, 0.185 + br * 0.006)
        p.pawFL = V3(0.33, y + 0.06, pawZ); p.pawFR = V3(0.33, y - 0.06, pawZ) // 下巴枕在前掌上
        p.pawHL = V3(0.01, y + 0.10, pawZ); p.pawHR = V3(0.01, y - 0.10, pawZ)
        p.headPitch = -0.22; p.headRoll = 0.16 * c.side
        p.girth = 0.022 + br * 0.004
        p.eyeOpen = 0; p.earBack = 0.12
        p.tailYaw = 0.30 * c.side; p.tailYawCurl = 0.46 * c.side
        return p
    }

    /// 睡醒伸懶腰：前手往前趴、屁股翹高。
    static func stretch(_ c: AnimContext, t: Float) -> Pose {
        let s = stand(c)
        var p = s
        p.hip = V3(-0.25, 0, 0.43); p.chest = V3(0.08, 0, 0.20)
        p.head = V3(0.27, 0, 0.36); p.headPitch = 0.22
        // Fork: front-paw reach pulled toward the chest for stub legs
        // (horizontal only, paws stay grounded); see restPull.
        let pf = restPull(c)
        p.pawFL = V3(0.08 + 0.34 * pf, 0.085 * pf, pawZ)
        p.pawFR = V3(0.08 + 0.34 * pf, -0.085 * pf, pawZ)
        p.tailPitch = 1.35; p.tailCurl = 0.02
        p.eyeOpen = 0; p.arch = -0.05; p.mouth = 0.55 * bump((t - 0.25) / 0.7)
        return Pose.mix(s, p, smooth(0, 0.28, t) * (1 - smooth(1.05, 1.35, t)))
    }

    static func meow(_ c: AnimContext, t: Float) -> Pose {
        var p = move(c)
        let k = smooth(0, 0.10, t) * (1 - smooth(0.62, 0.8, t))
        p.headPitch += 0.28 * k; p.head += V3(0.01, 0, 0.02) * k
        p.mouth = k; p.eyeOpen = lerp(p.eyeOpen, 0.55, k)
        return p
    }

    /// 滾輪：縮成一顆球滾。球心就是 Rig 的旋轉中心 (0, 0, 0.27)，尾巴貼著肚子繞、耳朵往後收。
    static func roll(_ c: AnimContext) -> Pose {
        // Detailed forward tumble (user 2027-01-01): anticipation
        // tuck, push-off extension, airborne curl, landing squash,
        // tail wrap. Phase from spin: push at spin~0, tuck tightest
        // upside-down, squash as the back meets the ground.
        var p = Pose()
        let ph = c.spin
        let push = max(0, cos(ph))
        let tuck = 0.5 + 0.5 * sin(ph)
        let squash = pow(max(0, -sin(ph)), 2)
        p.hip = V3(-0.05 - 0.02 * push, 0, 0.25 - 0.02 * squash)
        p.chest = V3(0.05 + 0.02 * push, 0, 0.29 - 0.03 * squash)
        p.girth = 0.13 + 0.03 * squash; p.arch = 0.02 + 0.05 * tuck
        p.head = V3(0.10 - 0.03 * tuck, 0, 0.19 - 0.02 * tuck)
        p.headPitch = 0.25 + 0.35 * tuck // chin tucked to chest
        let ext = 0.05 * push
        p.pawFL = V3(0.15 + ext, 0.10, 0.085 - 0.05 * push)
        p.pawFR = V3(0.15 + ext, -0.10, 0.085 - 0.05 * push)
        p.pawHL = V3(0.00 - ext, 0.11, 0.045 - 0.02 * push)
        p.pawHR = V3(0.00 - ext, -0.11, 0.045 - 0.02 * push)
        p.kneeUp = 1; p.earBack = 0.65 + 0.25 * tuck
        p.eyeOpen = 1 - 0.7 * squash // blink on ground contact
        p.tailPitch = -1.32 - 0.25 * tuck // tail wraps the ball
        p.tailCurl = -0.46 - 0.30 * tuck
        p.tailYaw = 0.15 * sin(ph * 2)
        p.lift = 0.03 + 0.035 * abs(sin(ph)) - 0.02 * squash
        p.pitch = c.spin // positive pitch = forward over the head
        return p
    }

    /// 輕晃：瞇眼呼嚕，原地慢慢轉一圈。
    static func purr(_ c: AnimContext, t: Float) -> Pose {
        var p = stand(c)
        let w = sin(t * 38) * 0.006
        p.hip.y += w; p.chest.y -= w; p.head.y += w
        p.eyeHappy = smooth(0, 0.15, t); p.headPitch = 0.10
        p.headRoll = sin(t * 5) * 0.13
        p.tailPitch = 1.30; p.tailCurl = 0.05; p.tailYaw = sin(t * 7) * 0.20
        p.yaw = smooth(0.35, 1.95, t) * tau
        // 頭先轉過去，身體跟著彎，尾巴留在後面
        let k = smooth(0.25, 0.6, t) * (1 - smooth(1.65, 2.0, t)), u = p.yaw / tau * turnSteps
        p.headYaw = 0.38 * k; p.head.y += 0.045 * k; p.chest.y += 0.025 * k; p.tailYaw += 0.35 * k
        let bob = cos(u * tau * 2) * 0.008 * k
        p.hip.z += bob; p.chest.z -= bob; p.head.z -= bob * 0.8
        let fl = turning(p.pawFL, u, 0), fr = turning(p.pawFR, u, 0.2), hr = turning(p.pawHR, u, 0.4), hl = turning(p.pawHL, u, 0.6)
        p.pawFL = fl.paw; p.pawFR = fr.paw; p.pawHL = hl.paw; p.pawHR = hr.paw; p.pawTurn = SIMD4(fl.turn, fr.turn, hl.turn, hr.turn)
        return p
    }
    /// 原地轉一圈，每隻腳踏幾步
    private static let turnSteps: Float = 8 // raised 6->8 2026-12-31: quicker, smaller turn steps
    /// 原地轉的時候一隻腳在哪裡、比身體少轉或多轉幾度（Pose.pawTurn）。踩著地時釘在原地不跟著身體轉，抬起來才跨到前面，
    /// 落在下一次著地期間的正中間。轉的途中左右腳張開一點，四隻腳輪流抬的順序也是挑過的，不然腳會互相穿過去。
    /// u 是轉到第幾步，late 是這隻腳晚多少抬（0 到 0.6）
    private static func turning(_ base: V3, _ u: Float, _ late: Float) -> (paw: V3, turn: Float) {
        let swing: Float = 0.4, n = turnSteps, i = floor(u - late), f = clamp01((u - late - i) / swing), k = f * f * (3 - 2 * f)
        func planted(_ i: Float) -> Float { i <= 0 ? 0 : i >= n ? n : i - 1 + late + swing / 2 + 0.5 }
        func wide(_ i: Float) -> Float { i <= 0 || i >= n ? 1 : 1.35 }
        // Lift 0.075 -> 0.09 (2027-01-01): at the fork's thick-leg
        // radius the paw centre rests at 0.09, so a 0.075 lift kept
        // the centre within 0.004 of its floor height well into
        // swing while the paw was already travelling sideways --
        // measured purr slide 0.0302 (harness threshold 0.03) vs
        // 0.0241 with the higher step. A stepping cat clears the
        // ground before it swings the paw across.
        let up = i < 0 || i >= n ? 0 : sin(f * .pi) * 0.09
        return (V3(base.x, base.y * lerp(wide(i), wide(i + 1), k), base.z + up), (lerp(planted(i), planted(i + 1), k) - u) / n * tau)
    }

    /// 大力晃：轉兩圈後倒下，肚子朝觀眾、腳抽動，最後爬起來。
    /// Fork dizzy recovery, phased and dose-scaled (user
    /// 2027-01-01: "animation sau đó hơi nhanh, không giống thật").
    /// The old pose spun two full turns in 0.65 s, shook the head
    /// at ~3.2 Hz, fell in 0.25 s and got up in 0.3 s on a fixed
    /// 2.65 s timeline whatever the dose. This one takes the whole
    /// dizzyDuration Brain hands it (phase timeline; ~4.3-5.8 s,
    /// of which 3.0-4.5 s runs after the stimulus stops):
    ///   onset   brake/slide, head lagging the circling direction,
    ///           ears droop, eyes unfocus into spirals
    ///   peak    slow figure-eight head wobble (Brain integrates
    ///           dizzyWobble at 0.62 Hz decaying to 0.30 Hz), body
    ///           sway with weight shifts, occasional stagger step
    ///           out to catch balance, tail low counterbalancing,
    ///           then a slow sprawl scaled by dose
    ///   recover wobble amplitude decays, one slow head shake,
    ///           slow blink, spiral fades, get up over ~0.8 s and
    ///           tentative first steps (Brain ramps speed after)
    static func dizzy(_ c: AnimContext, t: Float) -> Pose {
        var p = stand(c)
        let dose = clamp01(c.dizzyDose)
        let dur = max(c.dizzyDuration, 2.5)
        let dir: Float = c.dizzyDir < 0 ? -1 : 1
        let wob = c.dizzyWobble >= 0 ? c.dizzyWobble : t * 0.55
        let a = wob * tau
        // Severity envelope: builds over the onset, holds through
        // the peak, releases across the last ~0.9 s of recovery.
        let env = smooth(0, 0.55, t) * (1 - smooth(dur - 0.9, dur, t))
        // Wobble amplitude decays across the whole recovery, not
        // just the final envelope release.
        let ampDecay = 1 - 0.55 * smooth(dur - 1.75, dur, t)
        let amp = (0.55 + 0.45 * dose) * env * ampDecay
        // Fall: slow sprawl starting after the first stagger,
        // deeper with dose; get up slowly near the end.
        let fallIn = smooth(0.85, 1.75, t)
        let getUp = smooth(dur - 1.25, dur - 0.45, t)
        let fall = fallIn * (1 - getUp) * (0.45 + 0.55 * dose)
        // Head: figure-eight wobble -- yaw and roll a quarter cycle
        // apart, pitch at twice the frequency, all slow. Plus a
        // vestibular lag toward the circling direction that unwinds
        // as recovery completes.
        let lag = dir * 0.30 * smooth(0, 0.7, t) * (1 - smooth(dur - 1.4, dur, t))
        p.headYaw = lag + dir * sin(a) * 0.17 * amp
        p.headRoll = sin(a + 1.1) * 0.21 * amp
        p.headPitch = -0.10 * env + sin(a * 2 + 0.4) * 0.07 * amp
        p.head += V3(-0.02 * env, sin(a + 0.6) * 0.020 * amp,
                     -0.035 * env + cos(a * 2) * 0.008 * amp)
        // One slow head shake late in recovery, then a slow blink
        // as the eyes refocus (spiral fades before it).
        let shakeWin = smooth(dur - 1.55, dur - 1.25, t)
            * (1 - smooth(dur - 0.75, dur - 0.45, t))
        p.headYaw += sin((t - (dur - 1.55)) * 9.0) * 0.16 * shakeWin
        let blinkWin = smooth(dur - 0.85, dur - 0.55, t)
            * (1 - smooth(dur - 0.35, dur - 0.05, t))
        p.dizzy = smooth(0.15, 0.6, t) * (1 - smooth(dur - 1.1, dur - 0.55, t))
        p.eyeOpen = max(0.08, 1 - 0.30 * env - 0.75 * blinkWin)
        p.earBack = 0.5 * env
        p.mouth = 0.14 * env
        p.lookY = sin(a) * 0.35 * amp
        p.lookZ = -0.15 * env + cos(a * 2) * 0.12 * amp
        // Body sway with weight shift, counter-phase to the head;
        // crouches a little as balance goes.
        let sway = sin(a - 0.7) * amp
        p.roll = sway * 0.15
        p.hip += V3(0, sway * 0.030, -0.030 * env)
        p.chest += V3(0, -sway * 0.020, -0.026 * env)
        p.yaw = dir * 0.35 * smooth(0, 0.9, t)
            * (1 - smooth(dur - 1.3, dur, t))
        // Stagger steps: while still upright (onset/peak and again
        // while getting up) each paw occasionally steps out wide
        // and lifts to catch balance, in sequence, never in unison.
        let upright = env * (1 - fall)
        func stagger(_ base: V3, _ off: Float, _ sideSign: Float) -> V3 {
            let cyc = wob * 0.5 + off
            let f = cyc - floor(cyc)
            let lift = sin(f * .pi) * upright
            return base + V3(dir * 0.018 * lift,
                             sideSign * 0.045 * lift,
                             0.055 * lift)
        }
        p.pawFL = stagger(p.pawFL, 0.0, 1)
        p.pawHR = stagger(p.pawHR, 0.28, -1)
        p.pawFR = stagger(p.pawFR, 0.52, -1)
        p.pawHL = stagger(p.pawHL, 0.76, 1)
        // Tail low, counterbalancing the sway.
        p.tailPitch = lerp(p.tailPitch, 0.16, env)
        p.tailCurl = lerp(p.tailCurl, 0.30, env)
        p.tailYaw = -sway * 0.5
        p.tailYawCurl = -sway * 0.22
        // Fallen sprawl, reached slowly; twitches are slow now.
        var f = p
        let tw = sin(a * 0.5 + 1.3) * 0.012 * env
        f.hip = V3(-0.18, 0, 0.20); f.chest = V3(0.10, 0, 0.20)
        f.head = V3(0.29, 0, 0.27)
        f.headPitch = -0.62 + sin(a * 0.5) * 0.05 * env
        f.headYaw = lag * 0.5 + 0.10 * c.side
        f.headRoll = sin(a + 1.1) * 0.10 * amp
        let near = V3(0.24, 0.10 * c.side, -0.08 + tw)
        let farF = V3(0.18, -0.08 * c.side, -0.06 - tw)
        f.pawFL = c.side > 0 ? near : farF
        f.pawFR = c.side > 0 ? farF : near
        f.pawHL = V3(-0.16, 0.11, -0.10 - tw)
        f.pawHR = V3(-0.20, -0.11, -0.08 + tw)
        // Fork: fallen sprawl pulled toward chest/hip for stub legs
        // (full 3D, paws are in the air); see restPull.
        let pf = restPull(c)
        f.pawFL = f.chest + (f.pawFL - f.chest) * pf
        f.pawFR = f.chest + (f.pawFR - f.chest) * pf
        f.pawHL = f.hip + (f.pawHL - f.hip) * pf
        f.pawHR = f.hip + (f.pawHR - f.hip) * pf
        f.roll = 1.80 * c.side; f.lift = -0.05
        f.tailPitch = 0.12; f.tailCurl = 0.18
        f.tailYaw = 0.30 * c.side - sway * 0.2
        f.tailYawCurl = (0.10 + sin(a * 0.5) * 0.04) * c.side
        f.mouth = 0.20 * env
        return Pose.mix(p, f, fall)
    }

    /// Wobble overlay for poses that interrupt dizzy (click swat,
    /// drag, tentative chase steps): the paw action wins, but the
    /// head/body keep swaying slowly, ears stay drooped and the
    /// eyes stay unfocused until recovery finishes. Amplitude is
    /// the remaining dose Brain passes in the context.
    static func dizzyOverlay(_ p: inout Pose, _ c: AnimContext) {
        let dose = clamp01(c.dizzyDose)
        guard dose > 0.01 else { return }
        let wob = c.dizzyWobble >= 0 ? c.dizzyWobble : c.time * 0.55
        let a = wob * tau
        let amp = dose
        p.headYaw += sin(a) * 0.14 * amp
        p.headRoll += sin(a + 1.1) * 0.17 * amp
        p.headPitch += -0.06 * amp + sin(a * 2 + 0.4) * 0.05 * amp
        p.roll += sin(a - 0.7) * 0.10 * amp
        p.earBack = max(p.earBack, 0.45 * amp)
        p.dizzy = max(p.dizzy, smooth(0.25, 0.7, dose))
        p.eyeOpen = min(p.eyeOpen, 1 - 0.25 * amp)
        p.tailPitch = lerp(p.tailPitch, 0.20, amp * 0.8)
        p.tailYaw += -sin(a - 0.7) * 0.35 * amp
    }
}
