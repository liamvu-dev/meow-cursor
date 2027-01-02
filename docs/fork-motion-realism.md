> Note (2027-01-02): customization, PhotoCoat, .meowcat, collar, and Windows were removed; references below to those are historical. Current scope: FORK.md.

# Fork motion realism: delay, inertia, turning, waking

User direction (2026-12-31): the cat must lag like a real animal. When
the pointer moves fast the cat has its own fixed maximum speed and
cannot go faster; moving the pointer up/down around the cat must not
flip its direction instantly; starting, stopping and waking up all
take time. "Correct in code" is not enough — it has to read like real
life. Every scheduled check session must include one research/test
task against the criteria in this document (see TASKS.md standing
section).

Units: ground units, 1 unit ≈ cat standing height / body length.
Default scale 87 pt/unit, so 1 unit/s = 87 pt/s on screen (vertical
screen motion is compressed by sin(27°) ≈ 0.45, the camera pitch).

## Research findings

### Reaction / perception delay is real, and bounded

- Trained cats in a limb-tracking task show response latencies of
  typically 50–70 ms from perturbation to first force change
  (Ghez & Vicario 1978). Untrained, the same cats took 100–300 ms.
  Whisker input was ~15–20 ms faster than vision, consistent with
  retinal transmission delay.
  https://pubmed.ncbi.nlm.nih.gov/700004/
- Visual temporal integration in cats saturates around ~83 ms
  stimulus duration, i.e. the visual system integrates over tens of
  milliseconds, not instantaneously.
  https://jov.arvojournals.org/article.aspx?articleid=2771759
- Conclusion for the cursor cat: a ~70 ms perception delay before the
  *body* starts chasing is realistic and still feels responsive.
  Click paw targets and the marker stay on the live pointer so click
  accuracy is never delayed — only locomotion lags.

### Speeds and gaits

- Comfortable cat walking measured on pressure walkways/treadmills:
  ~0.6–0.7 m/s, stride length ~0.48–0.52 m, gait cycle ~0.66–0.8 s.
  https://bvajournals.onlinelibrary.wiley.com/doi/10.1136/vr.160.15.512
  https://pmc.ncbi.nlm.nih.gov/articles/PMC12753478/
  https://pmc.ncbi.nlm.nih.gov/articles/PMC11654939/table/pone.0314629.t002/
- Walk→trot transition around 1 m/s (Froude ≈ 0.5); stealthy walking
  keeps the centre of mass low with poor pendular energy recovery.
  https://pmc.ncbi.nlm.nih.gov/articles/PMC2583958/
- A real cat is ~0.45 m long, so walk ≈ 1.5 body-lengths/s and the
  walk/trot boundary ≈ 2.2 BL/s. A cursor cat scaled literally would
  feel sluggish crossing a screen, so the fork keeps the *ratios*
  (walk cap, run several times walk, gait tied to ground speed) but
  runs snappier: walk cap 2.4 u/s, run cap 6.2 u/s (539 pt/s at
  scale 87). The run cap also matches the existing gait-frequency
  cap: run cycle 0.46/0.42·leg units at leg 0.5 and frequency cap
  8/√0.5 ≈ 11.3 Hz give ≈ 6.2 u/s before feet must slide.

### Turning, acceleration, stopping

- Steering-behaviour theory (Reynolds): lifelike motion comes from
  clamping both maximum speed and maximum steering force.
  `steering = desiredVelocity − velocity`, clamped, is what makes an
  agent curve and bank instead of snapping onto a new heading;
  *arrive* (desired speed ramping down inside a braking radius)
  prevents overshoot/orbiting that pure *seek* produces.
  https://interactiveprimer.com/concepts/computer-science/computer-animation/procedural/steering-behaviours
  https://rays-python-gamedev.netlify.app/advanced/lesson_05_steering_flocking.html
- Quadruped turning: shoulders lead, hips follow, spine bends; a
  rigid root rotating in place makes some part slide sideways.
  Front legs do most braking/turning, hind legs push.
  https://www.animforgesystems.com/blog/dual-pivot-locomotion.html
- Conclusion: velocity is a state with acceleration/brake/jerk caps;
  body yaw follows velocity with a speed-dependent yaw-rate cap
  (faster ⇒ wider arc); head/eyes lead the turn; close to the goal
  the cat slows to walking manoeuvring instead of orbiting at run
  speed; stopping is braking + settle overshoot, never a freeze.

### Animation principles that sell weight

- Anticipation: a small opposite/preparatory move (crouch before
  launching) shows where energy comes from; without it actions look
  uncaused. Follow-through/overlapping action: loose parts (tail,
  ears, flesh) keep moving and settle after the body stops; parts
  starting/stopping on the same frame read as a rigid block.
  Slow in/out: real things accelerate from rest and decelerate
  before stopping; spacing clusters near poses.
  https://university2u.com/arts/animation-film-craft/timing-spacing-and-the-first-moving-pictures/
  https://university2u.com/media-communication/character-animation/principles-timing-and-spacing/
  https://www.clipstudio.net/en/animation/12-principles/

### Waking up

- Cats pandiculate on waking: a stretch-yawn sequence (forelegs
  forward, spine dip/arch, hind legs in turn) that resets muscle
  tone after inactivity before real movement. Compressed for a
  cursor cat, the sequence is still staged: ear/head lift → stretch
  → stand/settle → first steps at walk speed → run ramp. A sleeping
  cat never goes sleep→full sprint in one frame.
  https://www.catworld.site/behaviours/waking-stretch-pandiculation/
  https://scienceinsights.org/do-lions-stretch-before-they-hunt-the-truth/

## Parameters implemented (Brain.swift `Motion`, mirrored in web demo)

| Parameter | Value | Justification |
|---|---|---|
| Perception delay | 0.07 s + goal low-pass τ 0.09 s | 50–70 ms trained-cat latency; low-pass = visual integration, wiggling is watched not chased |
| Max walk | 2.4 u/s (209 pt/s) | ~walk/trot boundary ratio, snappier than literal scale |
| Max run | 6.2 u/s (539 pt/s), hard cap | Fixed own speed; matches gait frequency cap at leg 0.5 |
| Max press/pounce | 7.0 u/s | Click chase is a pounce, still finite |
| Max drag | 5.4 u/s grip, 6.2 slipped | Pushing the yarn ball is loaded locomotion; grip slips when pointer far/fast, cat chases and re-grips. Contact coupling (2027-01-01): goal uses the live pointer + full pointer-velocity feedforward, not the visual perception delay/low-pass -- tactile/proprioceptive feedback is faster than vision (Ghez & Vicario 1978). Yaw steers to the goal like move (velocity-following yaw never turned the nonholonomic body; measured stuck at -45deg, paw-ball 124pt at 80pt/s) and there is no back-view clamp while dragging (diagonal-up goal bearing ~65deg vs 30deg clamp, paw-ball 112pt at 80pt/s). Steady grip measured (web Brain, scale 58, last 0.5s of 6s drag): 80pt/s all directions paw-ball 9.0-13.2pt, 300pt/s horizontal 10.0-10.3pt, threshold ball+4=15.6pt; ground speeds above 6.2 u/s slip/chase at cap, never teleport. Drag yaw goal threshold lowered 0.35→0.12 (2027-01-01 10:27): at scale 91 a straight down-screen 80pt/s drag settled 0.33u sideways inside the 0.35 deadband (root drifted +30pt, yaw locked to velocity, paw-ball mean 24.7pt web / 26.0pt CI harness run 36-37, threshold 22.2pt); paw-pad cutaneous feedback regulates lateral balance continuously in real cats (J Exp Biol 2019, jeb198648), so with paws on the ball the body keeps steering to the goal down to 0.12u. After: scale 91 paw-ball 80pt/s all directions 8.7-16.4pt, scale 58 5.6-9.7pt, 300pt/s horizontal/diagonal within cap 14.0-16.0pt, steady yaw step ~0deg/frame, max speed unchanged under caps |
| Acceleration | 14 u/s² | 0→run in ~0.62 s from first move with jerk limit (raised 12→14 on 2027-01-01, see start-from-rest section) |
| Brake | 16 u/s² | Stop from run ≈ 0.4 s / ≈ 1.2 u, plus settle |
| Jerk | 90 u/s³ | Acceleration continuity, no speed-graph corners |
| Steering τ | 0.12 s | desired−velocity steering, clamped by accel/brake |
| Arrive τ | 0.42 s | desired speed = dist/τ near goal, no orbit |
| Pointer feedforward | 0.45 × smoothed pointer velocity | Cat predicts prey motion, lag without mush |
| Yaw rate cap | 3.2 rad/s under 0.8 u/s, 4.6 walk, 4.4 run, 3.4 stepping turn, 2.8 anchored, 2.2 rest | Raised ~35% 2026-12-31 (user: turning felt slow); 180° reversal arcs over ~1.0 s at run (was ~1.4 s), still no instant flip; near-stationary heading changes step/plant instead of spinning |
| Yaw accel cap | 20 rad/s² (16 stepping turn) | Heading cannot snap even from rest; raised with yaw caps 2026-12-31 |
| Head lead | 0.38 × heading error, cap 0.5 rad, τ 0.055 s | Eyes/head look into turn before body |
| Start anticipation | 0.16 s crouch + cap ramp from rest, far goal | Anticipation principle |
| Wake (sleep) | lift 0.30 + stretch 0.85 + stand 0.25 + ramp 1.1 s | Pandiculation, compressed |
| Wake (lie) | 0.25 + 0.60 + 0.22 + ramp 0.9 s | Shorter nap, shorter sequence |
| Wake (sit/groom) | lift 0.18 + stand 0.22 + ramp 0.7 s | Already upright |
| Gait hysteresis | run enter > 3.3, exit < 2.5 u/s; moving enter > 0.32, exit < 0.12 | No gait flicker at thresholds |
| Gait cadence | walk stride 0.145·gaitScale stance 0.62; run stride 0.185·gaitScale stance 0.30 (suspension); cycle = 2·stride/stance; caps 7.5/9 ÷√leg | Organic gait 2027-01-01 (user: legs longer, running legs like a machine): home leg 0.50→0.62, longer stride + bound suspension, cadence walk 7.54→4.34 Hz @1.6 u/s, run 12.35→5.15 Hz @5 u/s, same speed caps, stance anchored so no skating |
| Paw strike | wind-up 0–0.11 s, lands ~0.14 s | Quick but not instant; marker stays exact |
| Secondary springs | lean k55/d9, turn bank k48/d8.5, tail lag k28/d6, crouch k70/d10 | Follow-through with overshoot settle |

## Audit: what was instant before (measured, scripted simulation)

Old model: `follow()` exponential τ 0.05 s (velocity ∝ distance,
unbounded), yaw critically damped ω = 26 capped at 18 rad/s.

| Scenario | Before | After (web-logic node tests) |
|---|---|---|
| Flick target 12 u | max speed ≈ 230 u/s | 6.2 u/s cap, arrival settles at goal |
| Reversal at run | max speed ≈ 768 u/s, yaw rate 18 rad/s | 6.2 u/s, yaw ≤ 3.4 rad/s measured, heading flips in ~1.0 s |
| Zigzag ±1.2 u around cat | speed ≈ 28 u/s, yaw 18 rad/s, total yaw travel ≈ 30.6 rad/4 s | speed ≤ 3.6 u/s, yaw ≤ 3.6 rad/s, cat manoeuvres near goal |
| Pointer stops after 4 u/s | cat glued to pointer | brakes, settles at goal, no oscillation |
| Wake from sleep, far target | instant chase at unbounded speed | first steps ≈ 1.3 s after trigger, near-full speed ≈ 2.3 s |
| Click far / drag fast | unbounded | pounce ≤ 7.0 u/s, drag grip ≤ 5.4, slipped chase ≤ 6.2 u/s |

## Realism criteria (re-test every scheduled session)

1. Speed never exceeds mode cap (move 6.2, press 7.0, drag grip 5.4 / slipped chase 6.2 u/s)
   in flick/reversal/zigzag/drag scenarios.
2. Yaw rate never exceeds cap for current speed; 180° reversal at
   run takes 0.8–1.8 s, trajectory has no sharp V.
3. Start from rest: visible anticipation, 0→walk ≈ 0.25 s,
   0→run ≈ 0.6 s, acceleration graph continuous (jerk cap).
4. Stop from run: ≈ 0.4 s braking, ≤ ~1.3 u stopping distance,
   settle overshoot in lean/tail, no orbiting around goal.
   Drag-release (2027-01-02): letting go of a fast drag whose target
   stops dead sails the cat past the pointer; it must turn and
   settle on the far side facing the pointer, not moonwalk back
   (backing 1.34 u at walk cap before the anchorFast overshoot-turn
   fix, 0.39 u after, drag 5.4 u/s web Brain; forelimbs do most
   braking/energy absorption in real cats, bioRxiv
   2024.07.11.603106, so a long backward return reads wrong).
5. Wake from sleep: no locomotion during lift+stretch, first steps
   at walk cap, full speed only after ramp. The stimulus still reads
   in the first frame (ears perk/twitch, eyes open, head lifts and
   orients to the cursor) even though paw/roll/meow/purr/dizzy queue
   behind the stretch with their timers held (2027-01-02, CI react
   NG lie/sleep -1.0: measured first frame eyeOpen 0->0.21,
   earBack -0.065, head +0.014u at 60 Hz; paw at 1.13 s sleep /
   0.83 s lie, firstMove 1.22 s -- no return to the 0.11 s lunge).
   Shake/purr/dizzy from deep sleep already queued behind the
   stretch; their phase timers now hold like roll/meow instead of
   playing out unseen.
6. Zigzag around cat: cat watches/manoeuvres, does not flip heading
   reversal-for-reversal; head leads, body follows.
7. Gait: leg speed matches ground speed at all speeds (no skating
   below cap), walk↔run hysteresis, turning in place steps.
8. Click/drag/scroll/shake still work; marker exact; paw lands
   ~0.14 s after click with wind-up.
9. Trajectory plots (mouse vs cat) inspected: smooth arcs, lag
   behind fast pointer, catch-up at own speed.
10. Gaze: eyes/head always track the cursor while awake, decoupled
    from body speed. Head relative yaw within +-115 deg, head angular
    velocity <= 5.6 rad/s (<= 3.8 turning to behind), settled gaze
    error ~0, circling-cursor mean error < 20 deg at test radii.
11. Stationary pointer = stationary cat. Once arrived, root, yaw and
    velocity are exactly 0 (no drift/orbit/hunting, legs stopped);
    only breathing (~0.003 u), blink, tail micro-sway (~0.035 rad)
    and the deliberate idle timeline (sit 4 s, groom 9 s, lie 16 s,
    sleep 25 s) move, and each pose settles still between actions.
    Pointer placed ON the cat's body: the cat picks ONE retreat
    direction (facing at entry, held with hysteresis), backs away at
    walk speed to the designed stopping offset, then settles.
    Drag-circle release (2027-01-02): letting go after dragging a
    tight circle (r0.8, 2.5 u/s) can brake the cat to a stop with the
    pointer inside body clearance and the goal behind the facing; the
    overshoot-turn anchor release is momentum-gated (still >0.5 s
    keeps the anchor) or it loops anchor/release/re-anchor with yaw
    oscillating around the pointer bearing and never settles
    (measured yaw 0.66-2.48 rad for 5 s+; gated: settles 3.15 s,
    drag-release backing unchanged 0.39 u at 5.4 u/s).

## Stationary-pointer fix (2026-12-31, user report)

User: mouse stationary but cat not stationary; clarified the mouse
point was on the cat's body and the cat swayed as if it could not
decide a position / had not backed off to its stopping distance.

Root cause: goal = pointer - offset(yaw). As the cat turned, the
goal rotated around the pointer; yaw chased velocity/goal direction,
so the cat chased its own rotating goal in a limit cycle. Measured
(web Brain, stationary mouse): after a flick, orbiting at 1.31 u/s,
root path 8.2 u in 20 s, yaw swinging 1.26 rad, rest clock reset by
velocity so sit/groom/lie/sleep never started. Pointer teleported
onto the body: orbiting at 2.34 u/s, yaw swinging 1.42 rad. Idle
pose sway was also large (stand tailYaw ±0.12 rad, sit headYaw
±0.35 rad) and lookAway turned the body after 3 s.

Fix: arrival/retreat anchor. When the pointer has stopped and the
cat is close, or the pointer is inside the body clearance
(< 0.80 u ground distance), the facing/offset direction freezes
(anchorYaw); the goal becomes anchorPointer - offset(anchorYaw),
which only shifts with backOff (lie/sleep shuffle). While the
pointer is on the body the anchor point follows it but the retreat
direction never re-decides; retreat is walk-capped. Arrival
deadband (dist < 0.035 u, speed < 0.12 u/s since 2027-01-01 15:27, was 0.40) zeroes velocity
exactly, locks root/yaw (last <0.02 rad snapped), stops gait and
secondary springs. Anchor releases when the pointer moves
> max(6 pt, 0.07 u) away (outside the body), on far press or drag;
sub-threshold noise does not wake the cat. Idle sway amplitudes
roughly halved/thirded (breathing, tail, sit head-look).

After (node tests, `test_stationary.js`): stationary 60 s, flick-
then-stop, near stop, click stationary, wiggle-then-stop, teleport
onto centre/head/tail/edge/front, slow enter body, approach from
4 directions — root drift 0, yaw range 0, max velocity 0 after
settle in every case; retreat from body centre settles ~1.2 s after
teleport at the designed offset; idle timeline intact.

Test scripts: `~/workspace/cat-cursor/motion-realism/`
(`sim_motion.py` before/after model, `test_web_motion.js` scenario
assertions on the actual web Brain, `test_stationary.js`
stationary-pointer/pointer-on-body assertions, `plot_paths.py`
trajectories).
Web demo logic mirrors Swift; user feel-tests on web before Mac
install. Linux cannot verify Mac build/feel — CI + user Mac test
remain the final gate.

Slow-creep crab-walk fix (2027-01-01 21:27): a pointer creeping at
0.2-0.5 u/s inside body clearance kept re-anchoring with the entry
facing, so the cat translated 45deg off its facing indefinitely
(gait cadence 0.96 Hz vs 1.36 expected at 0.5 u/s, duty factor
0.35-0.51 vs 0.62 stance, stance paws sliding sideways). Real cats
stalk aligned with travel. Anchor yaw now yields to the velocity
bearing when the cat translates crab-wise (velocity 0.12-1.2 rad off
facing; a retreat, velocity opposing facing, is untouched). After:
6.9deg off travel, cadence 1.35 Hz, duty ~0.64; straight-line slip
worst 7.6% (down-screen slow, hind legs), circle slip unchanged.
Lowering the anchor entry/release pointer-speed thresholds instead
broke the on-body settled-head test, so the anchor itself is intact.

Slow-retreat stance slip fix (2027-01-01 21:50): pointer creeping
onto the body at 0.2-1.0 u/s then stopping measured clean (retreat
0.80 u facing the pointer, yaw deviation <=5 deg, settled 0.45-0.85 s
after the pointer stops, root drift exactly 0), but a pointer that
keeps creeping through the cat at 0.2 u/s made the cat back away
with stance paws sliding at 84% of ground speed (0.5/1.0 u/s backing
was 2.1-2.2%). Cause: sustained speed 0.2 u/s never trips the moving
latch (>0.32) and the moving ramp smooth(0.08, 0.4, speed) held
moving at 0.32, so the ground-paw anchor weight
smooth(0.25, 0.85, moving) was ~0.03 -- paws planted in pose space
only, dragged by the root. Real cats keep duty factor ~0.60-0.64 in
regular walking (fore 0.64, hind 0.60; J Neurophysiol 2014,
https://pmc.ncbi.nlm.nih.gov/articles/PMC4137248/) and a planted paw
does not slide however slow the walk. Fix (Swift + web): moving ramp
smooth(0.05, 0.25, speed), full walk pose by 0.25 u/s; start/stop
softness still comes from the moving ease (tau 0.09) and latch
hysteresis. After: backing slip 1.8% at 0.2 u/s, 2.1% at 0.5, 2.2% at
1.0; creep-onto-body settle unchanged; stationary/circle/gaze/roll
suites ALL PASS, motion/click-drag/dizzy no FAIL. Script:
`~/workspace/cat-cursor/motion-realism/measure_onbody_creep.js`.

## Gaze/head tracking (2026-12-31, user requirement)

Eyes and head always face the cursor while the mouse moves, even
though the body is slower. Before: head was only a turn-lead offset
(max 0.5 rad, angular velocity measured 7.7 rad/s), settled gaze
error ~27 deg, eye offset negligible (lookY <= 0.01).

Now: gaze state decoupled from locomotion. Eyes saccade (rate cap
12 rad/s, accel 160, residual clamp +-0.5 rad, lookY/lookZ offsets).
Head yaw rate cap 5.6 rad/s front / 3.8 rad/s when the cursor is
behind, angular accel 30, relative yaw clamp +-2.0 rad (115 deg
over-shoulder; a face pointing straight back through the body reads
broken), pitch clamp -0.55..0.45 (down at near cursor, level far).
Cursor behind: head turns to its limit at the slower cap, body
turns underneath (close + off-axis body faces the cursor), relative
angle unwinds -- no 180-degree snap. Sleep/roll/dizzy/purr freeze
gaze (eyes closed/spinning); groom weight 0.2, lie 0.6, wake stretch
0.7 so the head lifts toward the cursor. Settled: gaze snaps the
last <0.01 rad and locks, head exactly still.

Measured (node, `test_gaze.js`): behind-jump gaze reacquired
(<15 deg) 0.42 s after jump, error 0.0 deg settled, max head
velocity 4.5 rad/s, max relative yaw 1.44 rad in that scenario;
circling cursor mean gaze error 0.5 deg (r=3 u, 1.2 rad/s),
4.4 deg (r=1.5 u, 2.5 rad/s), 0.3 deg (r=5 u, 0.7 rad/s); body
speed/yaw caps intact. Anchor speed gate added: a fast sweep
through the body no longer locks facing (only slow/stopped pointer
on the body anchors the retreat).

## Ground-contact turning (2026-12-31, user report)

Circling the cursor felt like turning while being dragged, feet off
the ground. Measured before (web Brain, cursor circles): lateral
(sideways) velocity mean 0.52-1.06 u/s at r=0.8-1.5, stance-paw slip
mean 0.65-1.16 u/s, yaw rate hitting the 3.6 rad/s cap at near-zero
translation. Causes: desired velocity pointed straight at the goal
regardless of facing (strafing), yaw rotated the whole rig over
procedural body-frame paws, and the goal offset rotating with yaw
kept re-aiming the chase.

Fix model:
- Nonholonomic drive: accelerate only along facing (forward drive
  scaled by heading alignment, goal behind = brake and turn first),
  strong lateral ground friction (tau 0.04 s), pure-pursuit yaw
  steering toward the goal bearing. Anchored arrival/retreat keeps
  direct desired velocity (small sidestep/back-up, frozen facing).
- Planted stepping turn for close circling: pointer within ~2.1 u
  and >0.55 rad off-axis (hysteresis exit <0.20 rad) brakes
  translation to zero and yaw advances only through sequential paw
  steps (Anim.stepTurn/turningStep, 8 steps/rev since 2026-12-31
  tune, stance paws pinned by pawTurn counter-rotation,
  weight-shift sway/bob, yaw cap 3.4 rad/s). Small heading errors close in: body stays planted,
  head/eyes track.
- World-space stance-paw anchors while walking/running an arc:
  stance paw fixed in world until lift-off, swing blends from the
  world lift-off point to the authored placement, reach clamp
  slides the anchor instead of teleporting. Click/drag paws never
  touched.

Measured after (`test_circle.js`, stance-phase + low-z paws):
close fast circle r=1.5 w=2.5: lateral 0, slip mean 0.002 u/s,
root path 0 over 10 s (planted), gaze error 6.1 deg; r=0.8 w=2.5
and reverse direction same. Far arc r=6 w=0.5: lateral 0.053,
slip 0, root path 27.1 u (travels the arc), gaze 0.2 deg.
Mid r=3 w=1.2: lateral 0.129, slip 0, gaze 0.9 deg.
Stationary/gaze/motion suites still all pass. Honest limit: this
is world-anchor paw pinning in pose space, not full IK foot
placement; Rig physique offsets and mode-blend transitions can
still move paws slightly, and Mac feel is unverified (Linux).

## Turn + cadence tune (2026-12-31, user report)

User: body turning speed and leg rhythm a bit slow. Raised yaw caps
~35% (slow 2.2->3.2, walk 3.4->4.6, run 3.2->4.4, stepping turn
2.6->3.4, anchored 2.0->2.8, rest 1.6->2.2 rad/s), yaw accel
12->20 (stepping 10->16), desired-yaw time constant 0.16->0.11 s.
Head caps raised to preserve lead: front 4.5->5.6, behind
3.0->3.8 rad/s, head angular accel 22->30; +-115 deg clamp and
no-snap behaviour unchanged. Leg cadence: walk/run stride shortened
~28% with gait cycle shortened in the same proportion, frequency
caps 6.5/8 -> 9/11 (per sqrt(leg)); stepping turn 6->8 steps/rev
(quicker, smaller steps). Translation speed caps, perception
delay, wake sequence, stationary lock unchanged.

Measured before/after (web Brain, measure_tune.js): 180-degree
reversal heading flip 1.42 -> 1.01 s, max yaw rate in reversal
2.28 -> 3.33 rad/s; walk cadence at 1.6 u/s 5.43 -> 7.54 Hz; run
cadence at 5 u/s 9.13 -> 12.35 Hz; stepping-turn cadence circling
r=1.5 w=2.5: 2.36 -> 3.14 steps/s. Suites all pass (motion 9,
stationary 25, gaze 16, circle 10): close fast circle r=1.5 stance
slip 0.002 u/s and lateral 0 unchanged, far arc slip 0, stationary
drift/yaw/vel exactly 0, gaze mean error <=0.9 deg in circle tests.
Honest note: very close fast circle r=0.8 w=2.5 stance slip mean
rose 0.002 -> 0.15 u/s (cat now keeps up and exits/re-enters the
stepping turn); still far below the 0.65-1.16 u/s pre-ground-contact
values. Mac feel unverified (Linux); user feel-tests the web demo.

## Click/drag leg stretch + fast-run body jolt (2026-12-31, user reports)

User: clicking or hold-dragging (text select) while the cat runs
toward the cursor made legs stretch long / jump around; asked repo
or web only. Verdict: **repo-wide** -- Swift `Brain.reach` and the
web port were identical: paw target allowed 0.8 units from the
shoulder (drag centre 0.6) while chibi front legs total
0.36*leg = 0.18, so the forearm capsule stretched 2-4x. Measured
before (web-logic node tests, same logic as Swift): click ahead
running reach/segment 17.7x (incl. stale-anchor teleport), click
side 25.0x, drag-select 57.8x with 1.24 u/frame paw jump, repeated
clicks 12.0x / 2.09 u/frame, settled click 2.25x, settled slow
drag 9.84x / 1.69 u/frame. Second mechanism: stance-paw lift-world
anchors went stale across press/drag and teleported a paw up to
9.6 u in one frame on release; third: gait phase rewound when
momentum pointed backward, swinging paws back to lift-off spots.

Fix (Swift + web mirror): anatomical target clamp in `reach()`
(press 1.05x, drag centre 0.95x leg total), per-paw drag clamp,
press approach -- the cat steps closer than the clearance offset
while pressing/dragging (approach scale 0.25+0.62*leg, ball forward
0.50->~0.30) so the paw lands within reach; a far click is pounced
toward and swatted when in range, never touched by a telescoping
leg; quick click while settled/anchored stays paw-only (body does
not move), holding >0.22 s steps in. Drag grip slips with
hysteresis (release >1.45 u or pointer >6.2 u/s, re-grip <1.05 u
and <4.8 u/s): grip cap 5.4 u/s, slipped chase 6.2 u/s, pose blends
to chase gait. Nonholonomic drive extended to paw/drag modes.
Stance anchors re-seed from authored paws while inactive and clamp
anatomically; final `clampPawsAnatomical` safeguard; gait phase
always advances, stride direction (`gaitDir`) eases through 0.

After: click ahead reach 1.12x, side 1.19x, drag-select 1.02x,
repeated clicks 1.12x, settled click 1.07x, settled drag 1.17x;
rendered segment <=1.26x; paw jump <=0.151 u/frame in all
scenarios. Suites: click-drag 18, motion 9, stationary 25, gaze
16, circle 10 -- all pass.

Fast-run body jolt (same day): spine arch/lift/bob were locked to
leg gait phase (~14 Hz at run speed after the cadence tune) with
lift amplitude 0.0725 u and `max(0,sin)` derivative kinks --
chest-z amplitude 0.076 u at 14.3 Hz, acceleration ~270 u/s^2,
lift acceleration spikes ~711 u/s^2. Fix: `bodyPhase` decoupled
from gait, one arch per bound at <=2.9 Hz run / sway <=2.4 Hz
walk, smooth `(0.5+0.5sin)^1.5` lift hump amplitude 0.04 u, arch
0.14->0.084, chest/head bob reduced. After: chest-z 0.046 u at
2.7 Hz, acceleration 5.7 u/s^2, lift acceleration 8.6 u/s^2; leg
cadence, foot slip, max speed, turn and stationary lock unchanged.

Criteria additions for scheduled sessions:
12. Click/drag while running: rendered leg segment <=1.30x
    anatomical, paw reach <=1.30x IK reach, paw jump <=0.35
    u/frame (test_click_drag.js).
13. Sustained fast run: body oscillation frequency <=3 Hz,
    chest-z amplitude <=0.05 u, no per-step body jolt; leg
    cadence stays at the tuned rate.

## Sudden-stop / hard-clamp fix (2027-01-01 scheduled session)

Research note: in quadrupeds the forelimbs do most of the braking
(deceleration / negative work) while hindlimbs propel, so a real
stop is a staged weight shift onto the front legs over a braking
distance, never a velocity discontinuity
(https://pmc.ncbi.nlm.nih.gov/articles/PMC6679349/ and refs therein).

Measured before (web Brain, node): chase at 5-6.2 u/s then pointer
stops dead -- cat settles at its offset with zero overshoot/orbit,
but the velocity graph had corners the brake/jerk caps should have
prevented. Root cause: the hard velocity clamp used the
distance-scaled cap (walk 2.4 near goal -> run 6.2 far), so when a
flick swept the perception-delayed goal past the cat, velocity was
cut 5.9 -> 2.3 u/s in one frame (decel ~407 u/s^2); flick arrival
had 26 clamp frames (max decel 19.3 vs brake cap 16).

Fix: hard clamp = mode cap only (move 6.2, press 7.0, drag grip
5.4/slipped 6.2); distance/anchor/wake scaling limits desired
speed and the steering integrator brakes to it. After: 0 clamp
frames in flick/chase-stop/reversal, max |accel| = 16.0 (brake
cap) in reversal, chase-stop settle 1.11 s (5 u/s) / 1.39 s
(6.2 u/s) after pointer stop including catch-up lag, overshoot 0,
post-settle path 0. Remaining max dv/dt ~21 u/s^2 is the arrival
deadband zeroing residual speed <=0.4 u/s in one frame. Suites:
motion 9, stationary 25, gaze 16, circle 10, click-drag 18 --
78 pass. Tight circle r=0.8 w=1 slip mean still 0.153 u/s
(transition in/out of stepping turn); unchanged this session.

14. No velocity discontinuity: |accel| never exceeds brake cap
    outside the arrival deadband; a flick across the cat must
    brake through the steering integrator, not a cap clamp.

## Blend-phase slip fix (2027-01-01 02:27 session)

Research: a real cat shifts weight onto the supporting limbs
before lifting a paw -- vertical ground-reaction force rises and
the scapula/pelvis lifts just prior to swing (Lavoie, McFadyen &
Drew 1995, PMID 8542976). A planted paw does not fade its grip
while the body reorients around it.

Measurement (web Brain, tight circles): residual stance slip
lived in the stepTurn blend, not steady state -- r=0.8 w=1 slip
0.19-0.22 u/s at partial turnBlend / within 0.4 s of a toggle vs
0.015-0.057 steady; r=1.5 w=1.2 the same pattern. TurnBlend tau
(0.04-0.25), stepTurn exit (0.10-0.35) and entry (0.40-0.65)
thresholds were all tried: none improved every radius. The lever
was the ground-anchor weight fading with turnBlend: keeping the
anchor at full weight through the turn (one parameter, fade
factor 1 -> 0, Swift + web) cut slip r=0.8 w=1 0.104 -> 0.069,
r=1.5 w=1.2 0.068 -> 0.016, r=0.8 w=2.5 0.084 -> 0.019,
r=1.5 w=2.5 0.016 (root path 0, stationary), far r=6 w=0.5
unchanged 0.001; root paths identical at every radius. Suites:
motion 9, stationary 24, gaze 15, circle 9, click-drag 18 PASS,
0 FAIL. Remaining r=0.8 w=1 slip 0.069 is mostly blend-low /
post-toggle samples; next lever would be dwell, not tau.

## Organic gait + longer legs (2027-01-01, user report)

User: legs a bit longer; running legs now look like a machine.
Cause: the 2026-12-31 cadence tune shortened stride ~28%, so at
5 u/s legs cycled 12.35 Hz with identical amplitude/lift every
cycle, symmetric swing easing, and spine bound decoupled at
2.9 Hz -- two unrelated rhythms, metronome legs.

Fix (Swift + web mirror): home leg 0.50 -> 0.62 (templates and
tail preset follow; saved/imported cats keep their physique).
Walk stride 0.09 -> 0.145 gaitScale, stance 0.62, diagonal pairs
at uneven offsets 0/0.27/0.51/0.76. Run is a bound: stride
0.17*leg -> 0.185 gaitScale, stance 0.42 -> 0.30 (suspension
phase), hind pair 0/0.07 pushes, front pair 0.50/0.57 lands.
Cycle ground distance 2*stride/stance in Brain, so cadence falls
at unchanged speed caps: walk 7.54 -> 4.34 Hz at 1.6 u/s, run
12.35 -> 5.15 Hz at 5 u/s (measure_tune.js). Anti-machine
variation in Anim.foot: slow deterministic per-leg/per-cycle
stride (+-9.5%) and lift (+-16%) variation continuous in phase,
asymmetric swing easing (slow lift-off, quicker reach), lift
peaks late, paws swing slightly outward; stance stays linear and
Brain world-anchors planted paws, so variation cannot skate.
Spine bound locks to every second gait cycle (rate/2, cap
3.4 Hz); ears/tail follow through with the bound. Turn speed,
stationary lock, gaze, click/drag reach, max speed/delay/wake
unchanged; click/drag reach ratios improved with longer legs
(<=1.23x vs <=1.26x). Suites: motion/stationary/gaze/circle/
click-drag all pass. Mac feel unverified (Linux); user tests web.

## Hind-leg misalignment in step turn + forward scroll roll (2027-01-01, user reports)

Hind legs occasionally misaligned turning in place / small radius.
Long circle simulations (r=0.8-2, w=+-0.6..2.5, reversals, bursts,
45-60 s each) found three mechanisms: (1) ground-anchor stance used
walk-gait phase during stepTurn, holding hind paws planted through
their authored swing -- hind paws crossed the body midline up to
0.086u, min hind gap 0.001u (paws coincident) at steady step turn;
(2) swing progress k=tf/0.4 ran backwards when turning the other
way (tf decreases), snapping ~0.2u/frame at stance seeding;
(3) switching stance source at turnBlend 0.5 could enter swing with
a stale liftWorld, teleporting a paw 0.26u/frame. Fix (Swift + web):
anchor phase follows turn-step sequence when turnBlend>0.5, swing
progress runs in turnU travel direction, stale-lift guard recaptures
lift from current paw, and a planted paw rotated far from its base
(hind crossing midline / dev>0.145) steps early and replants under
the hip over 0.15 s. After: steady step turn both directions
cross-midline 0, min hind gap 0.178u, stance jump 0; slip improved
r=0.8 w=1 0.069->0.048, r=1.5 w=1.2 0.016->0.008. Residual cross at
slow small-radius walking arcs and reversal transients remains.

Scroll roll: was sign-mapped (scroll direction flipped tumble,
read as rolling backward) and in place. Now always forward over
the head (positive pitch), scroll rate sets intensity only; far
from cursor (>1.8u) roll persists and tumbles toward the cursor
(cap 3.8 u/s, spin matched to ground travel /0.27u ball radius,
yaw steering capped), near = short forward roll and recover.
Detailed Anim.roll phases (tuck/push/squash/tail wrap/ear flatten/
contact blink) + rollArcs effect (spin arcs + dust puffs). Click
interrupts (press priority), repeated scroll chains. test_roll.js
8 PASS; all suites pass.

## Wake re-test + fleeing-pointer chase (2027-01-01 04:27 session)

Research: full pandiculation takes roughly 2-3 s from groggy to
ready in cats (popular summary of the stretch reflex resetting
muscle tone/proprioception before deliberate movement,
https://this-amazing-world.com/why-cats-stretch-when-they-wake-up/).
The fork compresses the stretch itself but the total wake-to-full-
speed should stay in that band.

Measured (web Brain, pointer teleports 12u away at t=1s, scale 87):
sleep -- root displacement during lift+stretch exactly 0, first
v>0.1 at +1.26s (lift 0.30 + stretch 0.85, during stand), walk
cap crossed +1.63s, v>5.5 at +2.32s, v>6.1 at +2.58s, max speed
6.2, max accel 10.8. Lie: first move +0.95s, full +2.09s. Sit:
first move +0.27s, full +1.27s. All within criteria 3/5; no
parameter tuned. The only jerk reading above the 90 cap is the
arrival deadband zeroing residual accel 0.86 at settle (v already
0), same known deadband as criterion 14.

CI harness gate (runs 29-31, build universal green, behavior check
red): annotations show touch NG (1-frame click paw worst 75-79pt,
0 contact frames), slip 12-15% at direction limits, purr slide
0.030 at threshold. Diagnosing touch found a real chase bug, not
just spec tension: the planted stepping turn engaged while the
pointer fled straight away (initial yaw -45deg, goal east), so the
cat turned in place for ~0.5s while the pointer escaped 160pt,
ending ~2.5u behind. Two more throttles compounded it: the
distance-scaled speed cap held the cat near walk speed while the
pointer escaped at 5.5 u/s, and the arrive desired speed braked
the pounce mid-air at mid-range clicks.

Fix (Swift + web mirror): (1) stepTurn entry/exit gated on radial
pointer speed -- mostly-radial fleeing >1.2 u/s blocks entry,
>2.0 exits; circling is tangential-dominant and keeps the planted
turn. (2) Distance cap uses predicted distance (dist + radial x
arriveTau); stopped pointer unchanged. (3) Pounce commit: paw
modes at 0.30-1.20u goal distance keep desired at press cap
instead of dist/arriveTau. After (web replica of harness touch,
S=58, 12 directions x L/R): worst paw distance 78.9 -> 68.6pt,
mean ~52 -> 35.6pt, directions touching 0 -> 2/24. All six web
suites pass (motion/stationary/gaze/circle/click-drag/roll).
Remaining touch gap is mostly vertical screen directions, where
ground distance is amplified 1/sin(27deg) -- the original harness
assumed screen-space follow; the fork's user-mandated lag/caps
make full touch after a 160pt/0.5s flick physically unreachable
there. Slip and purr NGs remain open for later sessions.

Slip + purr NGs diagnosed and fixed (2027-01-01 05:27 session).
Research anchor: walking cats' duty factor (stance fraction) is
~0.64 fore / ~0.60 hind (PMC11654939; PMC4137248), so walkStance
0.62 sits between fore and hind; paw position is stabilised in
early and terminal swing (PMC4137248) -- a paw leaves the ground
from where it was planted and is placed deliberately, it does not
jump forward at liftoff.

Slip: harness replica on the web Brain reproduced CI's 12-17%.
Decomposition showed true stance slip ~1% (the world anchor
works); the counted excess was liftoff frames (swing k<0.05, paw
centre still under the z<0.0455 threshold) with slip ~1.0. Two
compounding bugs: (1) pawLiftWorld was seeded from last frame's
local paw re-based on this frame's root, teleporting the paw one
root step forward at liftoff -- now seeded from the planted
anchor. (2) The stale-lift guard compared against the same
re-based point with a 0.10u threshold; at the 6.2 u/s cap the
root step is 0.103u, so the guard fired on every fresh liftoff at
full speed and re-introduced the teleport -- the comparison point
is now last frame's paw world (rootG - vel*dt). After: worst
slip over 6 directions x 5 speeds x sizes 58/91 is 6.8% (slow
vertical, hind-leg rig sway), 0.6-2.6% at the direction-limit
speeds, under the 10% harness threshold everywhere.

Purr slide: replica 0.0302 (threshold <0.03), worst hind-left at
t=1.242s, already in swing but paw centre only 0.0012 above its
floor height because thick-leg radius (0.09) nearly equals the
0.075 step lift. Pose-space slide is 0.0039. Raising turning()
lift 0.075 -> 0.09 gives slide 0.0241, near 100%. All six web
suites pass. CI run 32 (43ca37a) still failed before this fix;
annotations were rate-limited, touch NG remains the known open
item.

### Braking / stopping re-test (2027-01-01 06:27 session)

Research: in quadrupedal walking the forelimbs are net braking and
the hindlimbs net propulsive; forelimbs absorb body energy while
hindlimbs produce it, and crouching increases braking force
(J Exp Biol 2018, jeb162917; bioRxiv 2024.07.11.603106). So a real
stop is front-loaded: nose-down crouch, forelegs planted ahead,
hindquarters settling after -- never a uniform freeze. The fork's
brake cap (16 u/s^2) above accel (12) plus lean/crouch springs
already encode that asymmetry.

Measured on the web Brain (measure_stop.js, scale 87): pointer at
5 u/s then dead stop -- cat max 5.02 u/s, slows below 0.12 u/s
0.97 s after the pointer stops, travels 1.88 u in that time
(mostly closing the chase lag, not pure braking distance),
overshoot past final root x = 0, post-settle path = 0 (no orbit).
At the 6.2 cap: 1.02 s, 2.50 u, overshoot 0. Flick 12 u arrival:
overshoot 0. One wart: max one-frame decel 22-23 u/s^2 exceeds the
16 brake cap because settled arrival zeroes velocity below
0.40 u/s in one frame (dv ~0.19 u/s, root step ~0.0016 u --
invisible, but it is a freeze in principle; tightening the settled
threshold is a candidate tune, not done this session).

### Idle turn-back (lookAway) regression fixed (2027-01-01)

CI run 33 (65dba70): slip/purr NGs gone; remaining were touch
(53.9-70.0 pt, spec conflict) and react: diagonal-up cat never
turned back, never sat within 5 s, sleep-wake expected instant
.move. Root causes: (1) arrival anchor froze yaw forever, so
lookAway could never turn the settled cat toward the viewer;
(2) idle/rest clocks were reset while chasing, delaying
lookAway/sit by the whole chase. Fix: idle/rest count
pointer-still time and pickMode stays in .move until arrival
(speed > 0.5 or goalDist > 0.35); anchor freezes facing only
until lookAway; lookAway 3.0 -> 2.4 s so the ~1 s capped turn
finishes before sitAt 4.0; the in-place turn steps its paws
(turnBlend) instead of pivoting. Web replica (scale 58, harness
geometry): up/up-left/up-right back at 2.93-3.02 s, turned
3.25-3.33 s, sit 4.02 s; recount case passes; root/vel exactly
still throughout (only yaw turns once). Harness sleep check now
asserts the fork wake lift (sleep pose first, active) instead of
upstream instant .move.

### Zigzag / wiggle around the cat (2027-01-01)

Web Brain, scale 87, 120 Hz, 7 s after 1 s settle
(measure_zigzag.js): triangle zigzag +-1.2 u, period 0.8 s at
x=0.8 u -- max speed 1.25 u/s, max yaw rate 3.4 rad/s (stepping
cap), max yaw step 1.62 deg/frame, velocity-heading turn
<=2.77 rad/s, root path 1.62 u (watches, does not chase every
swing). Fast wiggle +-0.6 u / 0.4 s: 0.83 u/s, yaw step 1.62
deg. Orbit bait r=0.5 u at 1.5 Hz: 0.97 u/s, heading turn
0.42 rad/s, no orbit. Pointer flipping above/below +-1.5 u
every 0.5 s: max 3.15 u/s, yaw rate cap 4.6, yaw step
2.2 deg/frame, zero yaw sign flips in all four. No instant
direction flip, no V-sharp path; no parameter tuned.

### Wake-from-sleep, pointer far (2027-01-01 08:27 session)

Research: the wake stretch is pandiculation, an involuntary
contraction-and-release reflex at sleep-wake transitions that
resets muscle tone before deliberate movement (Cleveland Clinic,
health.clevelandclinic.org/why-does-pandiculation-feel-so-good).
Real cats stretch for seconds; the fork compresses it to
lift 0.30 s + stretch 0.85 s for cursor usability, but the
ordering is the realism criterion: no running before the
stretch finishes, then a ramp, not instant full speed.

Measured on the web Brain (measure_wake.js, scale 87, 120 Hz;
idle until the mode, then pointer 10 u away, still):
sleep -> stretch at 0.30 s, move at 1.16 s, root displacement
during lift+stretch exactly 0, speed >0.05 at 1.24 s, half cap
(3.1 u/s) at 1.81 s, 90% cap at 2.35 s, cap 6.2 at 2.85 s.
Lie: stretch 0.26 s, move 0.86 s, half cap 1.43 s, cap 2.36 s.
Sit (no stretch): move 0.18 s, half cap 0.70 s, cap 1.53 s.
Fleeing pointer (4 u/s) after sleep: same wake timeline, cap
reached at 2.85 s, still 2.25 u behind after 8 s -- the wake
delay is not skipped to catch up. Swift Brain.swift wake
constants match the web values exactly. No parameter tuned.

## Flick + 180-degree reversal re-test (2027-01-01 09:27 session)

Research note: sharp direction changes in quadrupeds are not
constant-speed arcs -- lateral ground-reaction force is limited,
so the animal sheds speed into the turn and the front of the body
reorients before the hindquarters (thoracic spine far more
flexible than lumbar; Higurashi et al., Anatomical Record 2026,
via New Scientist). The fork's head-lead + brake-into-turn +
stepping pivot matches that ordering.

Measured on the web Brain (measure_flick_reversal.js, scale 87,
120 Hz). Flick 12 u from rest: max speed exactly the 6.2 u/s cap,
accel ramp jerk-limited to the 12 u/s^2 cap, cap reached at
1.12 s (perception + anticipation + heading alignment from the
-45 deg rest yaw), settled at 2.98 s, zero overshoot past the
pointer, root path 11.77 u. The only accel spike above cap is
the known settle deadband zeroing 0.18 u/s in one frame.
Reversal at full run (target flips from +60 u to -60 u at
6.19 u/s): yaw 90 deg at 0.59 s, 180 deg at 1.05 s (criterion
0.8-1.8 s), max yaw rate 4.6 rad/s (walk-band cap as speed
sheds), speed profile 6.19 -> 0.74 at 0.4 s -> ~0 during the
stepping pivot (stepTurn engaged, feet stepping, root still)
-> back to cap by ~1.9 s, lateral excursion only 0.09 u, no
sharp V in the root path. No parameter tuned.

### Idle turn-back timing re-test (2027-01-01 11:27 session)

Research: in unrestrained cats orienting to a moved target, the
head starts toward the target first and limb load shifts with
the head movement; body reorientation follows, it does not snap
(Yoshimura et al., Zoological Science 27:867-874, 2010). The
fork's head-lead + capped stepping turn-back matches that
ordering; the open question was only when it starts.

CI run 38 (afa1660): drag 19/19 at sizes 58 and 91 (vertical
drag fix confirmed), coat SKIP on the GPU-less runner, 14 NG
left = touch (known lag trade-off) + react turn-back at
2.72 s (up-right) / 2.87 s (up) vs the harness window
2.9-3.6 s. Web replica of the harness geometry
(measure_react.js) at size 91 gives back 2.73/2.88 s, matching
CI to ~0.01 s, so this is timing, not a Swift/web divergence:
lookAway 2.4 s (lowered from 3.0 in the 06:27 fix on the
estimate the turn takes ~1 s) actually crosses to the viewer
~0.32 s after lookAway and finishes ~0.65 s after, well before
sitAt 4.0. One parameter tuned: lookAway 2.4 -> 2.65 s
(Swift + web). After: back 2.98-3.27 s across up/up-left/
up-right at sizes 58 and 91 (inside 2.9-3.6), turned
(sin yaw < -0.7) by 3.30-3.58 s, still standing before sit
at 4.02 s, max yaw rate 4.6 rad/s. All six web suites pass
(gaze sampling windows moved past the deliberate turn-back).

### Touch scenario decomposition (2027-01-01 12:27 session)

Research: trained cats' paw response latency to a visual target
perturbation is 50-70 ms to first force change (Ghez & Vicario,
Exp Brain Res 33:173-189, 1978) -- the strike itself is fast, but
that is latency from an already-positioned paw, not travel time
for the whole body to arrive. The fork's paw strike peaks ~167 ms
after a 1-frame click in the replica below, which is the same
order once blend/strike travel is included; the touch miss is
not strike latency.

Measured on the web Brain (measure_touch.js, exact harness
geometry: pointer 160 pt in 0.5 s, rest 0.4 s, 1-frame click,
0.5 s window; sizes 58/91, 30/60/120 Hz, both paws, 12
directions): worst paw distance 80.2 pt (58, 30 Hz, left,
150 deg), matching CI run 39's touch NGs (59-75 pt). At click
time the root is still 55-125 pt from the pointer and goalDist
is 0.3-3.2 u depending on direction -- the cat is mid-chase or
mid-turn, not settled beside the pointer, so no paw strike can
close the gap inside the window. Worst direction 150 deg
(up-left, goal behind the -45 deg rest yaw): speed at click is
exactly 0 at every size/Hz, goalDist 1.65-2.04 u; the cat is
still in its stepping turn (yaw -45 -> ~86 deg by click time at
30 Hz, pointerErr still 45 deg). stepTurn toggles on/off on
alternate frames there (exit: pointerDist > 2.7 and dist > 1.9;
re-enter next frame: speed < 0.35 and dist > 0.8), but yaw rate
stays ~3.1 rad/s either way and forward drive is 0 while the
goal is behind (align < 0), so the root stays planted until the
body comes around -- a real 180-degree turn, just slower than
the upstream harness's instant-follow assumption. The goal
offset also rotates with yaw (offset table y -0.15 -> +1.14 u
from front to back yaw), so the chase goal itself moves ~1.3 u
during the turn.

Variants tried on a /tmp copy of the web Brain, none improved
the worst case: stepTurn exit pointerErr 0.20 -> 0.35/0.55
(still 80.2 pt), stepTurn entry cap dist < 1.6 (80.4 pt). No
parameter tuned: the remaining touch gap is the structural
lag trade-off (speed cap + turn time + rotating clearance
offset), and the open decision stays with the user -- keep the
lag and adjust the harness expectation for the fork, or trade
realism for faster arrival. CI run 39 also confirmed the
lookAway fix (react 35 -> 37 pass at both sizes, drag 19/19,
slip 7/7; 13 NG = 12 touch + 1 guard flake, guard 9/9 in runs
35-38). The guard timing test now runs sequentially in
scripts/check.sh instead of competing with 10 parallel behavior
checks on the CI runner; no threshold changed.

## Tight-circle stepTurn dwell (2027-01-01 13:27 session)

Research: cats stabilise paw position in early/terminal swing and
plan placements in advance rather than correcting mid-swing
(Beloozerova et al. 2014, J Neurophysiol 112:1376-1391,
https://pmc.ncbi.nlm.nih.gov/articles/PMC4137248/) -- a planted
stepping turn should commit to its steps instead of toggling back
to translation the moment the bearing error dips.

Measured (web Brain, stance-paw slip u/s, bearing err rad):
exit bearing 0.20 -> 0.15 rad gave r0.8 w1 slip 0.048->0.044,
r1.5 w1.2 0.071->0.039, r0.8 w2.5 0.006->0 (toggles 8->0),
bearing err unchanged in those three. Trade-off: r1.5 w2.5 body
bearing err 0.234->0.394 with slip still ~0.001 (head/eyes still
track; body lags more while planted). Exit 0.18 kept r1.5 w2.5
err but made r0.8 w1 slip worse (0.067); 0.10 also made r0.8
worse (0.061). One parameter tuned, Swift + web mirrored; all
6 web suites pass. Mac feel unverified (Linux).

## Start-from-rest re-test (2027-01-01 14:27 session)

Research: sprint-start acceleration in quadrupeds averages
7.4±0.39 m/s² over the first second, closer to the ~1 g gravity
limit than bipeds (Brooks 2024, SMU dissertation,
https://scholar.smu.edu/simmons_dapw_etds/2). For a ~0.45 m cat
that is ~16 body-lengths/s²; the fork's 12 u/s² (≈5.4 m/s²
equivalent) was well under a real quadruped launch.

Measured (web Brain, settled cat, pointer jump; criteria 3):
first move +0.100 s (perception + low-pass), crouch peaks 0.58
while accelerating (crouch is still ~0 at first move and peaks
at ~2 u/s, so it reads as load-then-launch rather than a held
anticipation pose — noted, not changed this session). At accel
12: 0→walk 2.4 u/s at 0.342 s, 0→6.0 u/s at 0.767 s. One
parameter tuned, accel 12→14 (Swift + web): 0→walk 0.317 s,
0→6.0 0.717 s, max speed still capped 6.2, jerk still capped 90
(the >90 jerk samples are the settle snap accel→0 at v=0,
invisible). Accel 16 was faster again (0.308/0.683) but left
less margin under the quadruped mean for a chibi cat; the
anticipation cap ramp (0.16 s) does not bind early speed, so
shortening it changed nothing. Side effects checked: all 6 web
suites pass, sudden-stop/flick/zigzag/tight-circle unchanged in
character (slip r0.8 w1 0.054 out-of-step, r1.5 w1.2 0.044),
touch replica worst 80.2→75.9 pt (still the open lag trade-off).
CI run 41 (`6fb33d5`) confirmed the previous session's stepTurn
dwell on Swift: slip 7/7 both sizes, only the 12 touch NGs
remain. Mac feel unverified (Linux).


## Stop-from-run profile (2027-01-01 15:27, criterion 4)

Measured on web Brain (`measure_stop2.js`, scale 87): pointer chases
at 6.2 / 3.0 u/s and diagonal 4.38 u/s, then dead-stops with the cat
1.8-3.1 u behind. Half speed in 0.33 s in all three (arrive tau
0.42 exponential dominates, peak sustained decel ~13 u/s^2, inside
the 16 brake cap), lean peaks 0.066-0.137 rad and decays with no
sign flip (follow-through, no oscillation), no overshoot past the
resting point, no orbit, settle exactly still. Full stop takes
~1.0 s / ~2.4 u from run because the cat is still closing the gap
to the goal -- that is an arrive glide, not pure braking; pure
brake 6.2/16 = 0.39 s matches criterion 4 when the goal is at the
stopping point.

One flaw found: the arrival deadband zeroed velocity at speed
< 0.40 u/s, and the glide reached it still doing 0.19-0.23 u/s, so
the last step was a one-frame stop-snap (measured decel
22.6 u/s^2, above the brake cap). Gate lowered to 0.12 u/s in
Swift + web: snap <= 0.12 u/s, max decel 14.3 u/s^2, settle
~0.09 s later (1.01 -> 1.10 s from run), all six web suites pass.
Front legs do most braking in real quadrupeds (see turning
section), so a hard final plant is fine -- an instant velocity
cut is not.

## Wake variants + slow-creep wake (2027-01-01 16:27, criterion 5)

Measured on web Brain (`measure_wake2.js`, scale 87), pointer
teleports 10 u away: lie first move 0.93 s (lift+stretch 0.85),
sit/groom 0.26 s (lift 0.18, no stretch -- already upright),
displacement during lift+stretch exactly 0, walk cap reached
lie 1.28 / sit 0.58 s, 90% run cap lie 1.87 / sit 1.06 s, max
speed 6.2 cap. Click during stretch: paw interrupts (pawL at
0.6 s) but body stays capped, first move still 1.23 s. Real
pandiculation runs 5-30 s after long rest and follows every rise
from rest; the fork's compressed staging (sleep > lie > sit)
keeps the ordering without the wait.

One flaw found: a slowly creeping pointer (0.25 u/s) after sleep
skipped the wake sequence entirely -- sleep flipped straight to
move at 0.14 s with no lift/stretch. The trigger required
per-frame pointer motion > 0.5 pt, which creep (0.18 pt/frame at
120 Hz) never reaches, and the threshold was frame-rate
dependent. Noise is already filtered upstream: idle only resets
once the pointer leaves the 3 pt still radius. Trigger changed
to any nonzero motion (Swift + web): creep now goes sleep ->
stretch at 0.44 s -> move at 1.30 s, first steps 1.36 s, catch-up
peak 0.64 u/s; teleport wakes unchanged; all six web suites pass.
CI run 43 (`0ff0226`): build + universal slices green, harness
only the 12 known touch NGs, coat render-checks SKIP on the
GPU-less runner as designed.

## Scroll-roll + shake entry snap (2027-01-01 17:27, criterion 8)

Measured on web Brain (`measure_roll_shake.js`, scale 87). Entry
timing matches the design docs (07_motion): gentle shake
(30 pt, 2.5 Hz) enters purr at 0.96 s, violent shake (90 pt,
3.5 Hz) enters dizzy at 0.67 s, slow wide sway (80 pt, 1.2 Hz)
never triggers, tiny fast shake (12 pt, 6 Hz) purrs at 0.42 s.
One scroll notch near: 0.35 s roll, 0.39 rev; far (goal 10 u):
1.81 s tumble toward the cursor, spin peak ~14.7 rad/s matched
to ground travel (ball radius 0.27 u), ground speed decaying
from chase speed through the 3.8 roll cap. Real social rolling
(Feldman 1994, Animal Behaviour 47:457-459) is a slow greeting
flop, not a forward tumble; the fork's scroll roll is play
tumbling, so the realism bar is inertia, not the social form.

One flaw found: the velocity hard clamp used the *mode* cap, so
entering a lower-cap mode mid-chase cut speed in one frame --
shake purr/dizzy (cap 0) triggered while chasing a far shaking
pointer cut 5.91 -> 0 u/s (decel ~710 u/s^2, brake cap is 16),
scroll roll (cap 3.8) at full run cut 6.2 -> 3.8 (~288 u/s^2).
The clamp now only stops growth past the cap
(`hard = max(hardCap, speedBeforeSubstep)`); brake/jerk shed
the excess, so max decel is the 16 u/s^2 brake cap and the cat
skids ~1 u into purr instead of freezing mid-stride. Speed can
transiently exceed a lower mode cap while decaying from a
higher one -- that is the inertia criterion 4 asks for. Swift +
web mirrored; all six web suites pass. CI run 44 (`03a3179`):
build + universal slices green, harness only the 12 known
touch NGs, coat render-checks SKIP on the GPU-less runner.

## Dizzy recovery phased + dose (2027-01-01 17:54, user report)

User: circling the mouse continuously makes the cat dizzy, and
"the animation after that is a bit fast, not very realistic".
Baseline measured on web Brain: the pose spun two full turns in
0.65 s, head roll shook at ~3.2 Hz (sin 20t), the fall took
0.55-0.80 s, get-up 2.3-2.6 s, and exit was a fixed ~2.44 s
after the stimulus stopped whatever the dose (2 s vs 10 s of
violent shake identical). Worse, a pure circle (r 90 pt,
1.5-2 Hz) never triggered dizzy at all: the horizontal shake
detector's travelY gate rejects it; only an ellipse got through.

Redesign (Swift + web mirrored): Brain owns a dose 0...1, a phase
timeline and an integrated wobble phase. Fast circling is
detected by accumulating pointer bearing around the root
(0.55-3.4 u annulus, bearing rate > 3.6 rad/s, two revolutions;
slow play circles <= 2.5 rad/s never qualify -- raw pointer
velocity is used for the radial gate because the smoothed chase
feedforward lags ~90 degrees at circling frequency and reads as
pure radial, measured ratio ~0.9). Violent shake feeds dose via
detector intensity. While the stimulus continues the phase holds
at the peak (1.25) and dose grows; after it stops, recovery runs
3.0 + 1.5*dose seconds. Pose: onset brake/slide with head lagging
the circling direction, ears droop, spiral eyes; peak slow
figure-eight head wobble (0.62 Hz decaying to 0.30 Hz across
recovery, amplitude decaying too), body sway with weight shifts,
stagger steps out to catch balance, tail low counterbalancing,
slow dose-scaled sprawl (fall 0.85-1.75 s); recovery one slow
head shake, slow blink, spiral fades, gaze refocuses late,
get-up over ~0.8 s, tentative half-walk steps in the last
0.85 s, then a walk->run speed ramp (0.9-1.6 s by dose) before
normal chase. Stars orbit at 2.2 rad/s (was 4.6). Interruptions:
click swats with a wobble overlay and a 0.35x press speed cap,
dizzy keeps recovering underneath; a far pointer no longer
cancels recovery; re-circling during recovery re-extends dose
and eases the phase back to peak. Purr unchanged and distinct.

Measured (`test_dizzy.js`, circle r 90 pt 1.5 Hz, then pointer
far): entry 1.38 s; post-stop dizzy exit 3.47 / 4.18 / 4.49 s
for 2 / 5 / 10 s of circling (dose 0.31 / 0.79 / 1.0); peak
head-wobble ~0.67 Hz measured, recovery ~0.33 Hz with amplitude
down (0.145 -> 0.093 rad brief, 0.102 -> 0.090 at 5 s); full
chase speed only at 4.41 / 5.35 / 5.77 s after stopping (exit +
ramp, no snap); speed cap 6.2 kept. Click at peak: paw swats,
overlay present, exit still 3.71 s post-stop. Re-circle during
recovery extends exit to 4.07 s after the second stop. Gentle
shake still purrs, slow circle w 2.5 never dizzy. Suites:
dizzy/stationary/gaze/circle/roll/web-motion pass; click-drag
has one pre-existing borderline (clickRepeat segment 1.32x vs
1.30x bound, dizzy dose 0 in that scenario, unrelated).

## Click-repeat reach fix (2027-01-01 19:27 session)

Research: cat reaching is a two-phase lift-then-thrust movement
planned in extrinsic (target) space, with elbow flexion scaling the
lift and shoulder flexion driving the thrust; the paw never extends
past forelimb length, the body/trunk supplies the rest of the reach
(kinematic analysis of reaching in the cat, 1995,
https://www.scilit.com/publications/ef2c2898481f3cc653f4af5d5b091de1).
So a rendered leg longer than its segments is exactly the wrong
signal: reach must come from stepping/leaning, not stretching.

Re-test of criterion 12 after leg 0.62 + head variant C
(`test_click_drag.js`, web Brain): click-ahead 1.22x, click-side
1.21x, drag-select 1.11x, settled 1.00x, but repeated clicks while
running FAILed at 1.32x IK reach (threshold 1.30x). Diagnosis: the
worst frame is a body-crossing left paw (pose y -0.149) that passed
`clampPawsAnatomical` because its front centre was fixed at
y +-0.07, while Rig places the real shoulder at
0.070 * (1 + 0.6 * (girth - 1)) = 0.106 at girth 1.86. Fix (one
parameter, Swift + web): front clamp centres use that same
girth-widened offset; girth 1 cats are unchanged. After: repeated
clicks 1.298x, all other cases unchanged, paw jump <= 0.205
u/frame, suites motion 9 / stationary 25 / gaze 16 / circle 10 /
roll 8 / dizzy 17 / click-drag 18 all pass. Margin under 1.30x is
thin (chest lean moves the shoulder ~0.05u ahead of the clamp
centre x); watch it if chest lean grows. Mac feel unverified.

## False-trigger fix: orbit dose needs four revolutions (2027-01-01 20:27)

CI runs 46-47 regressed the harness `false` suite (17 -> 16 pass per
size): wrong counts tremor 2 / circle 11 / reading 2 / aim 20. Replica
of the harness section on the web Brain (`measure_false.js`, Rng seed
11, 40 min simulated normal use, sizes 58/91) reproduced it and showed
every false segment was dizzy, never purr: the orbit detector added
with the dizzy recovery triggered inside the suite's normal-use
circles (r 74-132pt, 0.74-1.89 Hz, 2 s segments reach two bearing
revolutions around an offset root), and the multi-second recovery
then leaked into the following aim/tremor/reading segments, which is
why those counts look unrelated. Before: size 58 wrong total 24
(circle 8 / aim 12 / tremor 2 / reading 2), size 91 total 36 (circle
11 / aim 21 / tremor 2 / reading 2, matching CI).

Fix (one parameter, Swift + web): orbit entry threshold 4pi -> 8pi
(four full revolutions). The suite's circles cap at 2 s x 2 Hz = four
pointer revolutions in theory and accumulate less bearing around the
root, so they no longer qualify; vestibular dose in a real cat also
accumulates over several revolutions -- a brief circle is play, a
sustained one is the stimulus. After: replica wrong = {} at both
sizes. Intentional circling still works: r90pt at 1.5 Hz enters dizzy
at 2.69 s, recovery 3.52 s post-stop after 3.5 s circling, 3.87 s
after 5 s, 4.49 s after 10 s (dose-response kept), slow circle never
dizzy, click/re-trigger/purr cases pass (`test_dizzy.js` timings
updated to the sustained-circle entry). Mac feel unverified: if the
user circles to make the cat dizzy and 2.7 s feels long, the lever is
this threshold, traded against normal-use false triggers.

## Frame-rate independence + dropped-frame clamp (2027-01-01 22:20 session)

Research: variable-dt integration makes behaviour frame-rate dependent
and a single long frame one large unstable step; the standard defence
is a fixed/semi-fixed timestep with the frame time clamped, trading
simulated time (brief slow motion) for stability after a stall
(Gaffer on Games, "Fix Your Timestep!",
https://gafferongames.com/post/fix_your_timestep/).

Measured on the real web Brain (`measure_framerate.js`, scale 87,
10u flick east then hold): 15/30/60/120/240 Hz and jittered
30/120 Hz / 20-90 Hz all cap at 6.20 u/s and settle at
3.67-3.77 s -- frame-rate independence already holds in the normal
range. But a single dropped frame fed straight to the Brain
teleported the root: spike 0.25/0.5/1.0 s mid-run moved it
1.50/3.05/6.14 u in one rendered frame, because `follow()` integrated
`raw` (clamped only at 1 s) while yaw/mode/gaze used `dt` clamped at
0.1 s -- locomotion ran on one clock, the body on another (reversal
spike: velocity braked 2.37 -> 0.00 u/s inside the frame while yaw
advanced only 18 deg). Both production callers already clamp dt to
0.1 s (Desktop.swift display-link step, web rAF loop), so this was
unreachable in the shipped paths, but the Brain's own door did not
enforce the contract its internals assume.

Fix (one mechanism, Swift + web): clamp `raw` to 0.1 s at the Brain
door, `dt = raw`. No behaviour change for dt <= 0.1 s (every
production/harness frame). After: spikes of any length move the root
exactly one 0.1 s step (0.589 u at run speed, same as the 0.1 s
spike before), settle time slips by the clamped excess (spike 1.0 s:
3.62 -> 4.62 s wall), max speed/yaw caps unchanged, and the
motion/stationary/circle/gaze/roll/click-drag/dizzy web suites show
no FAIL. Mac feel unverified, but production dt was already clamped
upstream, so no visible change is expected there.

## Pointer warp / teleport + ground-force budget (2027-01-01 22:50 session)

Research: in cats a gaze shift to a displaced visual target is eye
first, head following (~30 ms later, Roucoux et al. 1980,
https://pubmed.ncbi.nlm.nih.gov/7381790/; Guitton et al. 1990) --
the body never teleports with the target, it reorients and travels
under its own caps. A single cursor warp (multi-monitor jump, app
warping the pointer) should read the same way.

Measured on the web Brain (`measure_warp.js`, scale 87, 120 Hz):
single warps of 2-15 u from settled, asleep, on-body anchor and
mid-run all keep max speed at the 6.2 u/s cap, root step <=0.052 u
per frame, yaw rate <=4.6 rad/s, pointer-velocity feedforward
capped at 5.0 u/s, no purr/dizzy false trigger; asleep warp still
runs lift+stretch (first move 1.27 s). Repeated alternating warps
(+-10 u every 0.3 s) do trigger dizzy -- indistinguishable from a
fast shake in pointer samples, left as designed.

One flaw: warping behind a cat running at cap gave |accel|
19.1 u/s^2, above the 16 brake cap (criterion 14). Lateral ground
friction (tau 0.04 s) stacked on top of full steering braking;
raising the friction tau only traded lateral velocity for the same
product (18.2 at tau 0.14). Real lateral ground-reaction force is
friction-limited and shares one force budget with braking. Fix
(Swift + web): clamp total velocity change per substep to
aMax*h after steering + friction. After: reversal/warp-storm max
|accel| exactly 16.0, flick max 14.3 (accel cap), endpoints and
circle lateral velocity (r=6 mean 0.077 u/s) unchanged.

## Scroll/volume wake queue (2027-01-01 23:50 session)

Same class as the click wake fix (`f16d27f`), one stimulus over:
scroll and volume changes carry no pointer motion and no press, so
`updateWakeTrigger` never fired for them. Measured on the web Brain
(`measure_wake_scroll.js`, scale 87, 120 Hz, pointer still): from
deep sleep a scroll entered roll at 0.00 s and a volume change
entered meow at 0.00 s, with the stretch playing afterwards --
action first, pandiculation after, the reverse of a real wake.
With the pointer far, the queued roll instead decayed during
lift+stretch and never played.

Fix (Swift + web): scroll/volume count as wake stimuli, and the
roll/meow timers are held while lift+stretch are pending so the
queued action plays once standing, speed still under the wake
ramp. After: sleep -> scroll rolls at 1.16 s, sleep -> volume
meows at 1.16 s, first move 1.23-1.25 s, max speed 6.2 u/s;
click-wake measurements unchanged; web suite PASS, 0 FAIL.

## Hard brake / overshoot back-up (2027-01-02)

Re-measured after the ground-force budget (`e21b0ce`) and the
macOS-only cleanup (`6077a33`), web Brain at 120 Hz, scale 87:
flick 12u max speed 6.2 u/s, settle 3.05 s, no overshoot past the
pointer; 180-degree reversal at run: yaw 90 in 0.57 s, 180 in
1.03 s, max yaw rate 4.6 rad/s, lateral excursion 0.1u, brakes to
a planted step-turn instead of a sharp V; chase-stop from 6.2 u/s
settles 1.11 s after the pointer stops, max decel 14.8 u/s^2,
zero overshoot/orbit. All within criteria 1-4.

New scenario: pointer jumps to 0.7u ahead of a cat at run cap and
stays (hard brake). The cat overshoots 1.47u past the pointer --
braking distance from 6.2 u/s plus perception delay, physically
honest -- but then sprinted BACKWARD at -3.84 u/s facing east for
~1 s: while anchored, desired velocity is direct (no nonholonomic
drive) and the speed cap scaled with distance, with the walk cap
applied only when the pointer was inside the body. Anchored motion
is an adjustment, so the walk cap now applies to all anchored
motion: back-up peak -2.36 u/s, settle 1.88 -> 2.15 s in this
scenario, chase-stop/flick/reversal numbers unchanged, web suites
7/7 with 0 FAIL. A real cat would more likely turn around after a
1.4u overshoot than back up at walk speed; releasing the anchor
for a turn when the goal is far behind is a candidate, not done
here (anchor freeze is what prevents the orbit limit cycle).

## Overshoot turn instead of long back-up (2027-01-02 01:20 session)

Research: backward walking in cats is a real but slow, short-strided
gait -- studied at 0.3-0.6 m/s with stride ~30% shorter than forward
walking at the same speed, reversed paw-contact sequence and a
flexed lumbar spine (Buford et al. 1990, PMID 2230921
https://pubmed.ncbi.nlm.nih.gov/2230921/); it also needs greater
excitability than forward locomotion (J Neurosci 2021,
https://pmc.ncbi.nlm.nih.gov/articles/PMC7842752/). Backing a short
adjustment is cat-like; backing more than a body length at the
2.4 u/s walk cap is not.

Measured before (web Brain, 120 Hz, scale 87, pointer jumps ahead
of a cat at run cap and stays): pointer 0.7u ahead -> backing
2.10u, peak -2.37 u/s, settle 2.15 s; 1.2u ahead -> backing 1.59u,
peak -2.29 u/s, settle 1.94 s; 2.0u ahead -> backing 0.81u, peak
-1.44 u/s, settle 1.68 s.

Fix (Swift + web, one mechanism): while anchored, if the goal is
>0.85u away and >120 degrees off the facing (align < -0.5) and the
pointer is not on the body, release the anchor; the existing
step-turn plants the feet, turns the body, and the cat walks
forward to the pointer, re-anchoring on arrival. No orbit limit
cycle appeared: re-anchor requires unanchored goal dist < 1.2u,
which only happens after the turn/approach.

After: 0.7u ahead -> backing 0u, settle 2.38 s (+0.23 s for the
turn), path 4.26 -> 3.40u, settles on the overshoot side facing
the pointer; 1.2u ahead -> backing 0.12u, settle 1.47 s (faster);
2.0u ahead unchanged (goal never far behind, small back-up kept).
Web suites 7/7, 0 FAIL. Not yet verified on a real Mac / CI.

## Tight circling dizzy cliff (2027-01-02 01:50 session)

Measured (web Brain, 120 Hz, scale 87): pointer circling the cat's
root at 5 rad/s triggered dizzy at 4.9 s for radius 0.6-0.8u but
never for radius 0.4-0.5u in 12 s -- a cliff at the orbit annulus
lower bound (0.55u), not a dose effect. Vestibular dose is
cumulative bearing rotation; the radius bound only guards against
bearing noise when the pointer sits on the body, and the other
gates (bearing rate > 3.6 rad/s, tangential speed > 2.2 u/s, four
same-direction revolutions) already exclude tremor. Lowered the
annulus bound 0.55 -> 0.42u (Swift + web): root-centred r=0.5u now
dizzies at 4.9 s like larger radii; r=0.4u at 5 rad/s still does
not (tangential speed 2.0 u/s is under the speed gate). Slow
circles (<= 2.5 rad/s) at r=0.5/1.0/1.5u: body turns in planted
steps, max speed <= 2.12 u/s, gaze mean <= 23.5 deg at r=0.5u and
<= 3.2 deg at r>=1u, no dizzy. False-trigger replica (40 min
normal use, sizes 58/91) still 0 wrong; web suites 7/7, 0 FAIL.
CI run 62 (`4e15387`) success. Not yet verified on a real Mac.

## 90-degree turn at run speed (2027-01-02 02:20 session)

Real quadrupeds lean into a fast turn so ground friction supplies the
centripetal force, forelimbs steer while hindlimbs keep propulsion,
and speed dips rather than the heading snapping (speed-dependent
turning strategies, JoVE computational-modeling study; cat cornering
lean). Measured (web Brain, 120 Hz, scale 87, `measure_turn90.js`):
chasing east at the 6.2 u/s cap, pointer flicks 8u north -- heading
aligns within 10deg of north in 0.63 s, yaw rate peaks at the 4.4
rad/s run cap (never above), velocity heading rate peaks 3.54 rad/s
(velocity lags body yaw, arc not V), speed dips 6.2 -> 3.95 u/s at
0.3 s and recovers to 6.09 by 0.9 s, turn bank peaks 0.137 rad, root
never passes the pointer's x (east overshoot -0.10u). South flick is
symmetric in the turn itself (dip 3.96 at 0.3 s, align 0.63 s). From
walk speed (2.5 u/s) the same flick aligns in 0.59 s with speed
rising through the turn to 6.05. A tight 3u flick brakes to 0.92 u/s
and settles diagonally without orbiting. Criteria 1/2/9 hold; no
parameter tuned. Web suites 7/7, 0 FAIL. CI run 63 (`0c4c581`) failed in the harness: false 16, 誤判
畫圈 3 / 瞄準 3 -- the 0.42u annulus let orbit dose accumulate
across separate brief circle/aim segments of normal use.
Not yet verified on a real Mac.

## Creep then dart + orbit dose decay (2027-01-02 02:50 session)

Measured (web Brain, 120 Hz, scale 87, `measure_creep_dart.js`):
pointer creeping east at 0.3/0.5/0.8/1.5 u/s for 6 s -- cat mean
speed matches the creep (0.30/0.50/0.78/1.50 u/s, max = mean, no
sprinting at slow prey, gap 0.59-1.25u). Pointer then darts at
8 u/s: cat reaches 90% of the 6.2 u/s cap in 0.48-0.63 s (slower
creep, longer lag), max speed exactly the cap, settles at the
0.70u anchored offset with v=0 after the pointer stops. Criteria
1/3/5 hold; no parameter tuned for creep/dart.

Fix for CI run 63 (above): orbit dose now decays with tau 1.2 s
(was 2.5 s) and resets after 0.5 s without circling (was 1.2 s),
Swift + web. Sustained tight circling is unaffected (root-centred
r=0.5u at 5 rad/s still dizzies at 4.9 s), false-trigger replica
(40 min, sizes 58/91) still 0 wrong, web suites 7/7 0 FAIL.
Not yet verified on a real Mac / CI.

## Hand tremor / micro-jitter (2027-01-02 03:20 session)

Physiological hand tremor is 8-12 Hz, low amplitude, and never
switches off: a parked human cursor still wobbles a pixel or two
(Elble 1998 overview; mouse-path tremor analyses). Measured (web
Brain, 120 Hz, scale 87, `measure_jitter.js`): sinusoidal pointer
jitter around the settle point. The body never churned (root RMS
<= 0.004u, max speed <= 0.08 u/s, yaw churn ~0 at amp <= 0.1u), but
amp >= 0.05u (4.4 pt > stillRadius 3 pt) reset the idle clock on
every excursion, so the cat stayed in .move forever -- never
sit/groom/sleep, renderer never throttles -- for as long as the
hand rested on the mouse. Fix (Swift + web): a departure from
stillPoint only counts once the pointer stays away 0.18 s
continuously (tremor excursions last <= ~0.08 s) or gets > 20 pt
from the still point (24 pt first; lowered 2027-01-02 03:50 after
CI run 65: a sleeping cat + pointer moving 200 pt/s confirmed only
after the 0.1 s wake-lift window, active stayed false. 20 pt is
above 0.1u tremor peak-to-peak -- jitter numbers unchanged -- and
confirms a real 200 pt/s move at ~0.08 s, head lift active by
0.1 s, stretch sequence intact); a confirmed small move-and-stop still triggers the wake
sequence via moveConfirmed. After: amp 0.05u at 6/10 Hz sits and
grooms exactly like a still pointer; amp 0.1u sits; amp 0.2u
(17 pt, a deliberate wiggle) stays alert. Wake from sleep on a
6-20 pt move-and-stop: stretch at ~0.48 s (vs 0.32 s for 40 pt),
sequence intact. Web suites 7/7 0 FAIL, false-trigger replica 0
wrong at sizes 58/91. CI run 64 (`7da0d1f`) success.
Not yet verified on a real Mac.

## Size-slider change mid-rest (2027-01-02 04:20 session)

Changing display size is not a stimulus a real cat perceives, so
it must not wake a sleeping cat, and an awake cat should calmly
reposition to the new stand-off distance and settle again.
Measured before (web Brain, 120 Hz, `measure_scale.js`, pointer
stationary): scale 87->174 while sitting jumped goalDist to
0.30u -- under the 0.35 keep-moving threshold -- so the cat sat
forever with the pointer on its body (0.25u), settled=false;
87->174 while asleep jumped goalDist to 0.40u, over the
threshold, waking the cat into a stretch/move flip-flop for
~3.4 s; scale decreases sat 0.075u short of the goal, never
settled. Fix in pickMode (Swift + web): lie/sleep persist until
a real stimulus resets idle (pointer move/click/scroll already
wake() before pickMode), and anchored arrival/retreat
adjustments keep moving until goalDist < 0.06 (unanchored keeps
0.35 -- a plain 0.06 threshold reintroduced false dizzy in the
40-min replica at size 91, segments 313-318; plain 0.12 was
clean but final goalDist ~0.07u never re-settled). After:
parked 87->174 retreats at max 0.52 u/s, travel 38 pt,
re-settles in 0.92 s; 43.5->174 re-settles 1.00 s; decreases
re-settle 1.07-1.63 s; asleep 87->174 and 87->43.5 stay asleep,
zero travel; mid-run scale changes keep the 6.2 u/s cap and now
re-settle (3.67 s / 6.73 s for the decrease cases). Web suites
7/7 0 FAIL, false-trigger replica 0 wrong at sizes 58/91.
Not yet verified on a real Mac / CI.

## Head-on pass-through / retreat travel limit (2027-01-02 04:50 session)

Research: animals respond avoidantly and directionally to looming
(accelerated magnification specifying impending collision), cats
included (Schiff 1965, https://psycnet.apa.org/doi/10.1037/h0093887);
a real cat sidesteps or turns away from an approaching object, and
backward walking itself is slow and short-strided (Buford et al.
1990, see overshoot section). It does not back up indefinitely in a
straight line ahead of a slowly advancing object.

Measured before (web Brain, 120 Hz, scale 87, `measure_headon.js`):
cat settled beside a stationary pointer, pointer then moves west
straight through the cat to -6u. At pointer speed 0.5/1/2 u/s the
cat backed west at exactly pointer speed for the whole 7.2u,
facing frozen (yaw travel 5deg, reverse component up to
-1.41 u/s) -- a moonwalk. Cause: while the pointer is inside body
clearance (<0.80u) the anchor point follows it every frame, so the
pointer never exits clearance and the anchor only released above
2.5 u/s pointer speed (at 4-12 u/s the cat already turned and
chased, heading west 0.67s after crossing, caps intact).

Fix (Swift + web, one mechanism): retreat travel limit. The anchor
records where it engaged (`anchorOrigin`); once the pointer has
travelled >1.0u (ground) from there while the cat is actually
retreating (speed > 0.05, so a pointer teleport onto the body does
not count), the anchor releases -- origin kept as a re-entry guard
so the cat turns and follows forward instead of re-anchoring for
another backing stretch. Pointer stopping or wiggling within 1.0u
keeps the designed on-body retreat. Exposed by the new slow-follow
path: arrival anchor entry took anchorYaw from goalDelta bearing,
and offset(anchorYaw) could jump the anchored goal ~1.5u (cat
arriving alongside a 1 u/s pointer facing west settled 2.2u away);
entry now falls back to the current facing when the candidate
anchored goal is >1.2u away.

After: 0.5/1/2 u/s backing limited to the first ~1u of pointer
travel, then the cat turns (heading west 1.25-3.68s after crossing,
slower pointer = later crossing) and follows forward; max speed
0.93/1.45/2.67 u/s, settle 0.87-1.13s after the pointer stops,
final pointer distance 0.59-0.73u at every speed 0.5-12 u/s.
Web suites 7/7 0 FAIL (gaze on-body initially regressed from the
teleport-counts-as-travel case, fixed by the speed > 0.05 gate),
false-trigger replica 0 wrong at sizes 58/91, small-circle and
scale scenarios unchanged. CI run 67 (`c51129e`) success.
Not yet verified on a real Mac.

## CI run 68/69 regression fix (2027-01-02)

Annotations (GitHub API, after rate-limit cleared): runs 68
(`d6a1cfa`) and 69 (`ad5445b`) both failed Behavior check with the
same two new NGs vs run 67 success, plus the known touch NGs:
react up-right turned back after 1.00 s (window 2.9-3.6 s) and
slip 16% at 43 pt/s direction 90 (limit 10%).

React cause: crab steer (anchored body steers onto velocity
bearing) also fired during arrival braking after the pointer had
stopped -- velocity swings back toward the anchor goal, spinning
the body to -38deg at 1.0 s, then back to the anchor facing.
Fix: crab steer only while the pointer is still moving
(pointerVel > 0.15 u/s); web replica scale 91 holds yaw 79deg
until lookAway.

Slip cause: retreat travel limit 1.0u released late on a slow
up-screen pointer (43 pt/s = 1.04 u/s ground), and the turn +
close shuffle after release ran at low `moving`, where the
ground-paw anchor weight smooth(0.25, 0.85, moving) was partial,
so stance paws skated (17.5% web replica). Fix: retreat limit
and re-entry guard 1.0 -> 0.55u (turn earlier; head-on 0.5/1/2
u/s still turns and follows, maxReverse -0.67/-0.53/-0.55) and
anchor weight smooth(0.15, 0.6, moving). After: slip direction
90 worst 7.2%, all directions <= 7.6% at size 91; web suites 7/7
0 FAIL. Drag-circle grip-slip backlog re-checked: tightening
grip thresholds did not improve paw-ball at v5 (cat cannot catch
the circle within yaw/accel caps), left as backlog.

## Square pacing / corner glide (2027-01-02)

Research: quadruped turning strategy is speed-dependent -- body
bending for sharp low-speed turns, lateral force at medium speed,
lateral limb shifting at higher speed, and animals adjust speed to
the strategy (Molkov et al. 2026, Front. Bioeng. Biotechnol.
14:1787167). A follower keeping pace with a steady-speed target
sheds some speed into a corner and re-accelerates out; it does not
stop at every corner and sprint the straights.

Measured (web Brain, 120 Hz, scale 87, pointer runs a 6u square,
`measure_square.js`): before, pointer at a steady 2 u/s made the
cat brake to 0.09 u/s at corners (goal offset rotates with yaw, so
at corner entry the goal swings past the cat, goalDist collapses
and desired = dist/arriveTau collapses with it) then sprint
4.41 u/s down the next straight -- burst-stop-burst. Pointer 3:
corner min 1.17, max 4.02. Pointer 5: corner min 2.18, max 6.06.
Raising pointer-velocity feedforward (0.45 -> 0.65/0.8/1.0) made
it worse (corner overshoot, min ~0). Fix: arrive tau grows while
the pointer itself is moving, 0.42 + 0.16*smooth(0.5, 2.5,
pointerSpeed) (Swift + web); a stopped pointer keeps the base tau
so settle stays crisp. After: pointer 2 corner min 0.67, max
3.59; pointer 3 corner min 1.25, max 3.47; pointer 5 max 5.43;
pointer 6.2 max 6.07, corner min 2.07. Yaw rate <= 3.83 rad/s,
lateral velocity mean <= 0.21 u/s, settle after pointer stop
0.98-1.12 s (was 0.88-1.03). Web suites 7/7 0 FAIL, false
replica 0 wrong at sizes 58/91, drag-release baseline unchanged
(backing 0.39u at 5.4 u/s). CI run 71 (`9622cba`) success.
Criterion 15: steady-speed square pacing must not stop-and-sprint
-- corner min speed stays a substantial fraction of pointer speed
and straight-line max stays near it at walk pace.

## Figure-8 pacing / stepTurn fast-pointer gate (2027-01-02)

Research: in running turns, quadruped body rotation precedes the
deflection in heading and happens in stride-synchronised bouts while
speed is largely maintained (Walter 2003, J Exp Biol 206:1739-49,
90-degree running turns in wild mice) -- a running animal arcs
through an S-curve, it does not plant, turn in place, and sprint at
every lobe.

Measured (web Brain, 120 Hz, scale 87, pointer runs a Gerono
lemniscate half-width 3.2u at constant arc-length speed,
`measure_fig8.js`): pointer 2 u/s was fine (cat min 1.07, max 1.93).
Pointer 3.5: cat min 0.19, max 3.31. Pointer 5: cat braked to 0.00
at each lobe end (centre-crossing speed 0.22), yaw rate pinned at
the 3.4 rad/s stepTurn cap -- it was entering the planted stepping
turn twice a lap as the bearing swung off-axis, then sprinting
4.76 across. Align-exponent tuning (0.65 -> 0) changed nothing;
the plant was the cause. Fix: stepTurn entry requires pointer
speed < 2.5 u/s (the existing fast-sweep threshold) unless the cat
is already still (< 0.6 u/s), so a fast circling pointer around a
stationary cat keeps the planted turn (close-circle r1.5 w2.5
regressed without the still exception). After: pointer 3.5 cat min
1.12, max 3.20, accel max 3.6 (was 12.9); pointer 5 min 0.75,
centre 1.57, max 4.42; pointer 2 unchanged; settle 0.89-1.19 s.
Pointer 6.2 (at the cat's own cap) still dips to 0.10 at lobe ends
-- left as-is, one mechanism per session. Web suites 7/7 PASS,
false replica 0 wrong at sizes 58/91, square pacing unchanged.
CI run 72 (`571a735`) success.
Criterion 16: figure-8 pacing at walk/run pointer speeds must arc
through the lobes -- no planted stop-turn-sprint twice a lap, while
a fast pointer circling a stationary cat still gets the planted
stepping turn.

## Drag-circle grip slip (2027-01-02)

Research: turning grip is friction/force limited -- small-radius
turns are friction-limited, wider turns force-limited, and the
centripetal demand is v^2/r (Tan & Wilson 2011, PMC3107634;
dogs: PubMed 36268759). A cat whose paws are on a ball dragged
in a tight fast circle cannot supply that force; the paws come
off and it chases, it does not keep a stretched grip pose.

Measured (web Brain, 120 Hz, scale 87, `measure_drag_circle.js`):
grippable circles (r0.8-3, v1-2.5) hold paw-ball mean 12-21pt
and goalDist 0.12-0.26u with grip 1.0. At r0.8 v5 the demand
(31 u/s^2 centripetal vs accel cap 14; yaw 6.25 vs cap 4.6
rad/s) is impossible, yet grip stayed 1.0 because the old slip
test only looked at root-pointer distance (1.03u < 1.45) while
paws were 64.5pt off the ball and goalDist averaged 1.03u.
Fix (Swift + web): grip hold/entry also require goalDist
< 0.8 / < 0.45u (previous frame, paw-contact proxy). After:
r0.8 v5 grip mean 0.14 (chase gait, run cap), grippable
circles unchanged (grip 1.0, paw-ball identical), r3 v2.5 grip
mean 0.98. Paw-ball on impossible circles stays large -- that
is the honest slip; the pose no longer pretends contact. Web
suites 7/7 0 FAIL, false replica 0 wrong at sizes 58/91,
straight-drag harness unchanged at 80/300 pt/s.
Criterion 17: grip pose only while the paws can actually be on
the ball; beyond friction/force limits grip slips to a chase.

## Figure-8 at cap speed / feedforward clamp (2027-01-02)

Research: animal interception is bearing-based, not velocity-
matching -- goshawks intercept moving prey by holding constant
absolute target direction and turning into classical pursuit at
the end (Kane & Zamani 2015, J Exp Biol 218:212-22,
PMC4302165); a pursuer does not brake because the prey's
velocity points back at it, closing geometry is handled by the
approach itself.

Measured (web Brain, 120 Hz, scale 87, `measure_fig8.js`): the
6.2 u/s figure-8 dip (min 0.10, centre-crossing 0.11) was not
the stepTurn gate alone. Cutting the lobe, goalDist collapses
to ~0.82u so arrive is ~1.4 u/s, and the pointer-velocity
feedforward term goes negative as the pointer rushes across
the centre against the facing, subtracting ~0.5 u/s more;
desired falls to ~0.64, speed decays under the 0.6 still
exception, and only then does planted stepTurn latch (1.12 s
of steady state). Tightening the still threshold (0.35/0.25/
0.15) made it worse (min 0.00): the cat brakes to a full stop
first, then plants. Fix (Swift + web): non-drag feedforward is
clamped at >= 0 -- it anticipates a fleeing pointer only,
arrive already handles closing; drag keeps full two-way
coupling for paw contact. After: pointer 6.2 cat min 1.02,
mean 2.93 (was 2.65), centre 1.07, lag mean 2.38 (was 2.47),
accel max 10.4 (was 13.0); pointer 5 min 0.75 -> 1.12;
pointer 2/3.5 unchanged. Square pacing identical, web suites
7/7 0 FAIL, false replica 0 wrong at sizes 58/91.
Criterion 18: a pointer rushing toward/across the cat never
brakes it below arrive speed; figure-8 at the cat's own cap
arcs through the centre without a planted stop.

## Tightening spiral / speed shedding (2027-01-02)

Research: turning needs centripetal acceleration v^2/r, capped
by grip/limb force, so quadrupeds decelerate into tight turns
rather than holding speed (Tan & Wilson, horse turning: fitted
centripetal cap ~5.5-8 m/s^2, all horses decelerated before/
during max-rate turns; Parkes et al. 2020, PMC3107634, grip and
limb-force limits). A shrinking-radius spiral is the continuous
version: curvature grows every step, so speed must shed
progressively or the animal cuts inside / plants and tracks.

Measured (web Brain, 120 Hz, scale 87, `measure_spiral.js`):
pointer tangential 2/3.5/5 u/s, radius 4.5 -> 0.6 u over 4
turns, then stops at centre. Cat mean speed by pointer-radius
bin sheds monotonically at every pointer speed -- at 3.5 u/s:
3.06 (r>3.5) -> 2.78 -> 2.02 -> 0.51 (r1-1.5) -> 0.00 (r<1);
at 5 u/s: 4.15 -> 3.70 -> 2.28 -> 0.92 -> 0.00. Max cat speed
2.77/4.15/4.89 stays under the 6.2 cap, yaw rate max 4.60
rad/s (walk cap), lateral mean 0.04-0.17 u/s. In the tight
phase (r<1, 1.4-2.0 s, pointer sweeps ~148deg) the cat plants
and body-yaw travels 80-87deg tracking, instead of orbit-
chasing. After the pointer stops at centre: orbit 0deg, cat
settles at the normal screen-space stop offset (~1.03 u screen
distance at 3.5 u/s, inside the offset table range; ground-y
distance reads larger by 1/sinB and is not the stop metric),
then sits. No parameter change: shedding, planting and
no-orbit already match the grip-limit picture. Web suite
`test_web_motion.js` PASS.
Criterion 19: on a tightening spiral the cat sheds speed
monotonically as radius shrinks, plants and tracks in the
tight phase instead of orbit-chasing, and settles without
orbiting when the pointer stops at the centre.

## Sine slalom / amplitude cutting (2027-01-02)

Research: prey zigzag/weaving is effective precisely because the
pursuer has response delay and finite acceleration -- it cannot
mirror every weave (Janosov et al. 2017, New J Phys 19:053003,
delay + limited acceleration in the chasing model); real pursuers
combine short-term forecasting with feedback rather than pure
delayed pursuit (Martin et al. 2024, Proc R Soc B 291:20241463).
Expectation: body amplitude ratio falls as weave frequency rises,
phase lag grows, and the head tracks the weave more than the body.

Measured (web Brain, 120 Hz, scale 87, `measure_slalom.js`):
pointer advances at vx while weaving y=A*sin(2*pi*f*t).
vx 2.5, A 1.5: f 0.25 Hz body amplitude 1.09u (ratio 0.73),
phase lag 62deg, head-yaw amplitude 10deg; f 0.5 ratio 0.44,
lag 101deg, head 23deg; f 0.8 ratio 0.24, lag 138deg, head
33deg. Body-yaw amplitude stays 36-41deg, speed min 1.96-2.42
(no stop-and-sprint), yaw rate max 3.62 under the 4.6 cap,
lateral mean 0.06-0.18 u/s. Phase lag is mostly spatial
trailing, not extra temporal mush: straight-line control at
vx 2.5 trails 1.87u (v mean exactly 2.50), i.e. ~0.75 s of path,
which alone is ~67deg at 0.25 Hz. Wide weave vx 3.5 A 2.5
f 0.3: ratio 0.72, v 3.27-5.27 under cap. Slow advance vx 1.2
against a 4.71 u/s lateral weave is physically unmirrorable:
ratio 0.32, yaw rate touches the 4.6 cap, speed dips to 0.68
but never plants. No parameter change: amplitude cutting,
phase lag and head-over-body tracking already match the
delay+forecast picture. Web suite `test_web_motion.js` PASS.
Criterion 20: on a sine slalom the body cuts amplitude more as
frequency rises (never mirrors the weave), phase lag matches
the trailing distance, head-yaw amplitude grows as body
amplitude shrinks, and speed/yaw/lateral stay inside caps.

## Stop-start pointer (2027-01-02 09:20)

Research: a stalking cat moves in freeze-and-creep bursts keyed to
the prey's own motion -- it freezes while the target is still and
creeps while it moves (Amy Shojai, "How Cats Hunt",
amyshojai.com/how-cats-hunt). With finite acceleration the cat's
speed cannot sawtooth to zero and back inside a sub-second pause;
short pauses should read as gliding/waiting, only long pauses as a
full stop and restart.

Measured (web Brain, 120 Hz, scale 87, `measure_stopstart.js`):
pointer bursts straight ahead then pauses, repeated. v 2.5,
move 0.8 s / pause 0.6 s: cat speed per cycle min 0.52, max 2.15
(never stops, never exceeds pointer speed), accel max 3.9, jerk
max 86 under the 90 cap, zero mode changes, mean following
distance 1.31u. v 1.5: min 0.27 / max 1.34. v 4: min 0.87 /
max 3.45, accel max 6.1. Short cycles 0.4/0.4 smooth further
(min 0.78 / max 1.68); jerk 342 there is the lateral-friction
tau 0.04 shedding sideways velocity, not a drive jerk. Long
pause 2 s: cat stops fully (min 0.00) and restarts to max 2.14
without sprinting past the pointer; the one velocity snap is
the deliberate settled cut at speed <0.12 u/s (anchored, dist
<0.035u) so the cat stands truly still instead of creeping --
position does not jump. v 6.2 bursts 0.5/0.5: min 1.59 /
max 4.54, under the 6.2 cap. No parameter change: short pauses
glide, long pauses stop-and-restart, no mode flapping, matching
the freeze-and-creep picture. Web suite `test_web_motion.js`
PASS (see session log).
Criterion 21: on repeated stop-start pointer bursts the cat
does not stop inside sub-second pauses nor sprint past pointer
speed on restart, mode does not flap per cycle, and drive
accel/jerk stay inside caps (the settled <0.12 u/s cut aside).

## Pointer speed ramp / gait transition (2027-01-02 09:50)

Research: quadrupeds switch gait (walk -> trot -> gallop) at
speed thresholds that minimise cost of transport, with hysteresis
between up- and down-transitions (Hoyt & Taylor 1981). A smooth
pointer acceleration through the walk/run blend band should
therefore raise cadence smoothly -- no mode flapping, no jerk
spike at the blend, speed capped once the pointer exceeds the
cat's own maximum, and a clean settle on the way back down.

Measured (web Brain, 120 Hz, scale 87, `measure_ramp.js`):
pointer ramps 0 -> 8 u/s over 6 s, back to 0 over 6 s, straight
line. Cat speed tracks with a steady ~0.64 u/s deficit on the way
up (following distance grows 0.60 -> 4.76 u, the spatial trailing
already measured in the slalom session), saturates at exactly
6.20 while the pointer is above cap, then closes on the way down
and settles 0.45 s after the pointer stops with zero overshoot
past the pointer. Gait speed stays within 0.1 u/s of ground speed
through the whole blend band (no skating at the transition), zero
mode changes; the only |accel| above 6 u/s^2 is the deliberate
settled cut at the very end (speed <0.12 u/s, position does not
jump). Ramp inside cap (0 -> 4 -> 0): max cat speed 3.82, settle
0.25 s, no overshoot. Steep ramp (0 -> 8 in 2 s): cat reaches
6.19, settles 0.83 s after stop, no overshoot. No parameter
change: tracking, cap saturation, gait/ground match and settle
already match the gait-transition picture. Web suite
`test_web_motion.js` PASS.
Criterion 22: on a smooth pointer speed ramp the cat tracks with
bounded trailing, saturates at its cap without exceeding it, gait
speed matches ground speed through the walk/run blend with no
mode flapping, and settles after the ramp-down without overshoot.

## Click while running / swat on the move (2027-01-02 10:20)

Research: felid forelimbs serve both locomotion and prey capture
(Meachen-Samuels & Van Valkenburgh 2009, J. Morphol. 270:729-744),
so a strike delivered on the move should not halt the body --
momentum carries it through, speed dips in a bounded way, then
recovers smoothly; the paw still lands on the click point.

Measured (web Brain, 120 Hz, scale 87, `measure_click_run.js`):
right-click during a steady 4 u/s chase: speed never drops below
4.00 during the 0.30 s press, body travels 1.23 u while the paw
is out, max |accel| 1.0 u/s^2, jerk 23 -- no halt, no dip.
Flick 6 u then click mid-rush at 5.93 u/s: press approach lunges
to 6.27-6.76 u/s (press cap 7.0, criterion 1), body covers 1.95 u
during the 0.30 s press, click-frame accel 3.1 / jerk 90; the
only jerk spike (1683) is the known settled-cut deadband at final
arrival, not the click. Left-click during the same chase behaves
differently: `dragStart` is 5 pt, which a pointer moving at
4 u/s crosses in ~14 ms, so the press converts to drag after
2 frames of pawL and the swat never lands (speed bumps to 4.44,
brief yarn grab, release ends press with no make-up swat -- the
upstream "no swat after drag" rule). Held left button during
chase is a proper drag (grip chase to 6.18 u/s). No parameter
change this session: whether a moving click should swat or grab
is a design decision for the user (raising dragStart or gating
drag behind the 0.18 s swat minimum both trade against drag
responsiveness); logged in TASKS backlog. Web suite
`test_web_motion.js` PASS.
Criterion 23: a click delivered while the cat is running does not
halt or jerk the body -- speed holds or lunges within the press
cap, the body keeps travelling during the press, and recovery is
smooth; left-click with a moving pointer currently converts to
drag via the 5 pt dragStart before the swat lands.

## Scroll while running / roll on the move (2027-01-02 10:50)

Research: rolling locomotion in animals is momentum-driven and,
under nonslip contact, spin matches translation (omega = v / r);
angular momentum is conserved absent external torque, so a tumble
entered at speed carries the body through rather than stopping it
(Gong group, Phys. Rev. Lett. 134:198401, 2025, Drosophila larva
rolling). A scroll-roll entered mid-chase should therefore keep
most of its speed (bounded by the deliberate 3.8 u/s roll cap),
spin at v / 0.27, and hand back to running smoothly.

Measured (web Brain, 120 Hz, scale 87, `measure_scroll_run.js`):
steady 4 u/s chase + scroll burst: speed never drops below the
3.80 roll cap during the 0.64 s roll, body travels 2.46 u while
tumbling, spin error vs max(6, v/0.27) mean 0.02 rad/s (nonslip),
max |accel| 2.9, jerk at the 90 cap, back to 90% chase speed the
frame the roll ends. Single notch: 0.35 s roll, min 3.81, 1.35 u.
Rush at 5.93 u/s toward a far pointer + scroll: sheds to the 3.80
cap over ~0.4 s (max |accel| 14.2, inside brake cap, no frame
cut), tumbles 8.42 u over 2.10 s at spin ~14.1 rad/s (err 0.05),
then arrive-brakes and sits at the pointer. Teleport-far control
rolls toward the cursor at the same 3.80 cap (6.94 u). Pointer
reversing mid-roll: cat brakes through the tumble (4.00 -> 0.48,
|accel| <= 14), finishes the roll still facing the original
heading (yaw does not flip mid-tumble), then step-turns and
re-chases, recovering 90% speed 1.83 s after the scroll; the one
jerk spike (954) is the known settled/stepTurn cut at v 0.04 on
roll exit, not the roll itself. No parameter change: momentum,
nonslip spin, cap shedding and recovery already match the rolling
picture. Web suite `test_web_motion.js` PASS, `test_roll.js` ALL
PASS.
Criterion 24: scroll entered while running does not halt the
body -- speed holds at or sheds smoothly to the 3.8 u/s roll cap,
spin tracks v / 0.27 (nonslip), the tumble travels with the
chase, heading does not flip mid-roll if the pointer reverses,
and running resumes without a jerk beyond the known settled cut.

## Volume while running / meow on the move (2027-01-02 11:20)

Research: cats vocalise while locomoting without breaking stride;
the meow here is an overlay on `Anim.move` (head pitch + mouth), so
the realism bar is criterion 7 unchanged -- gait matched to ground
speed, no speed dip, no body jerk -- plus the queue rule already
established for wake: a stimulus waiting behind a higher-priority
action must not decay unseen.

Measured (web Brain, 120 Hz, scale 87, `measure_volume_run.js`):
steady 4 u/s chase + volume: speed holds exactly 4.00 through the
0.80 s meow, body travels 3.20 u, gait 4.12 cyc/s, accel/jerk 0.
Volume key repeat (every 0.12 s for 1.2 s): retrigger gate
(`meowT > 0.4`) extends the meow to 1.76 s total, speed still
exactly 4.00 -- holding the key does not stack or restart the body.
Rush at 5.93 u/s + volume: meow rides the rush to the 6.20 cap,
4.93 u travelled, gait 6.46 cyc/s at mean 6.16 u/s; the one jerk
spike (1689 at t=3.57) is the known settled cut on arrival, not
the volume press. Volume during drag is ignored (`press == nil`
gate) -- mouth stays shut while gripping the yarn. Settled control
meows in place, root exactly still.

One defect: volume pressed after scroll input ended but while the
roll was still playing queued behind the tumble with its timer
running, so the meow played truncated (0.61 s of 0.80) with the
mouth envelope starting partway. Fixed by holding `meowT` while
`rollLeft > 0`, same as the wake-stretch queue (Swift + web):
meow after roll is now the full 0.80 s, all other scenarios
unchanged. Volume during an active scroll burst is still cleared
by the continuing scroll input (newer stimulus supersedes), and
volume behind purr still truncates slightly (0.71 s) -- purr is
short and the blend covers it. Web suite `test_web_motion.js` PASS,
`test_roll.js` ALL PASS.
Criterion 25: volume while running does not halt or jerk the body
-- speed and gait hold through the 0.80 s meow, key repeat extends
without stacking, drag suppresses the meow, and a meow queued
behind a roll plays in full once the tumble finishes.

## Stimulus while asleep / during wake-stretch (2027-01-02 11:50)

Measured (web Brain, 120 Hz, scale 87, `measure_sleep_stimulus.js`,
cat asleep after 25 s idle, stimulus at t=30): every stimulus queues
behind lift (0.29 s) + stretch (to 1.14 s) and then plays in full --
scroll near rolls 0.34 s (identical to an awake single notch),
scroll far 1.57 s toward the pointer, volume meows the full
0.79-0.80 s, shake 1 s then still gives dizzy 3.59 s after the
stretch (awake 3.97 s; dose partly unseen while eyes are shut),
held click paws after standing. Scroll/volume injected mid-stretch
queue the same way. No locomotion before 1.15 s in any scenario.

One defect: a quick click (released at 0.15 s) while asleep never
played its paw at all, near or far -- `pressT` kept advancing
behind lift+stretch, burned past the 0.18 s minimum-swat gate, and
the press decayed away before `pickMode` could return it, despite
the design comment that the press stays queued and plays once
standing. `rollLeft`/`meowT`/`shakeT` already held their timers in
this queue; `pressT` was the odd one out. Fixed by holding
`pressT` while `wakeStretchPending` (Swift + web): quick click
asleep now paws 0.29 s right after the stretch, near and far,
all other scenarios unchanged. Web suite `test_web_motion.js`
ALL PASS, `test_roll.js`/`test_click_drag.js` PASS.
Criterion 26: stimulus while asleep queues behind lift+stretch
and plays in full once standing -- including a quick click's paw;
no queued timer (roll/meow/shake/press) decays unseen.

## Rapid click spam (2027-01-02 12:20)

Measured (web Brain, 120 Hz, scale 87, `measure_click_spam.js`):
same-button spam every 0.15/0.25/0.4 s at a parked pointer,
alternating left/right spam, spam while chasing 4 u/s; front-paw
pose jump per frame vs the honest single-swat peak 0.043 u/frame.
Alternating paws were fine (0.050-0.051, each paw strikes at its
own cadence) and 0.4 s spam played separate clean swats. But
same-paw spam whipped the paw: each re-click reset `pressT` to 0
mid-strike, jumping the pose phase back to wind-up while the paw
was extended, so it snapped back at 0.091 u/frame (0.15 s spam) --
2.1x the honest strike speed. Fixed with a strike queue: a
same-paw re-click while a press is active sets `pressQueued`
instead of resetting the phase, and a held button no longer snaps
`pressed` back to 1 mid-retract while a strike is queued; the paw
retracts on the normal envelope decay, then the queued strike
plays. Spam now bats at the paw's own 0.30 s cadence, peak paw
jump 0.056 u/frame (body creeping closer under press-approach
accounts for the excess over 0.043), double-click plays two full
strikes. Swift + web in sync; web suites 7/7 no FAIL, false-trigger
replica 0 wrong at size 58/91.
Criterion 27: clicks faster than the swat cycle queue at the paw's
own cadence -- the paw always retracts fully between strikes and
never phase-resets mid-extension.

## Stimulus interrupting a playing state (2027-01-02 12:50)

Measured (web Brain, 120 Hz, scale 87, `measure_interrupt.js`):
volume during purr/dizzy, click mid-roll, scroll/volume during
held press and drag, click/scroll during purr/meow; mode segments
and wrap-aware pose jump per frame. Clean interrupts: click or
scroll during purr/meow plays paw/roll immediately (jump <=0.29),
scroll again mid-roll extends the tumble, click during dizzy
swats and dizzy resumes underneath. Scroll/volume during held
press/drag are gated off entirely (holding the yarn; no queue).
Click mid-roll cancels the tumble instantly into a paw, pose
jump 0.422/frame vs <=0.29 for other interrupts -- noted, not
tuned this session. One defect: volume during purr or dizzy
never meowed at all -- `shakeMode` outranks meow in `pickMode`
but `meowT` kept advancing behind it, burning the whole 0.8 s
unseen (same queue class as meow-behind-roll and
press-behind-wake-stretch). Fixed by holding `meowT` while
`shakeMode != nil` (Swift + web): volume mid-purr now meows the
full 0.80 s right after the purr, volume mid-dizzy meows 0.80 s
once recovered, all other scenarios unchanged. Web test suites
(test_web_motion/roll/click_drag/dizzy/circle/gaze/stationary)
no FAIL.
Criterion 28: no queued stimulus timer decays unseen behind a
higher-priority mode -- roll, wake-stretch, purr and dizzy all
hold the meow queue, and it plays in full afterwards.

## Click mid-roll unroll (2027-01-02 13:20)

Follow-up to the 12:50 note. Decomposed the pose jump (web Brain,
120 Hz, scale 87): it is entirely component 37, body pitch --
0.422 rad/frame clicking at 2.35 s into the tumble, up to 0.588
clicking at 2.20 s (phase-dependent). Cause: a natural roll exit
(roll -> move) blends 0.38 s with pitch righting over 0.6x that
(~0.23 s, `unrolling`), but roll -> paw blends 0.10 s and pitch
decayed with the paw blend, snapping the body upright while the
paw struck. Fixed with `pitchTime`: leaving roll for any mode,
pitch rights itself over max(0.6*blend, 0.23 s) -- identical for
roll -> move, floored for paw/both/drag -- while limbs keep the
fast 0.10 s paw blend so the click still lands on time (pawL
segment unchanged). After: max pose jump 0.26-0.29/frame across
click phases 2.20-2.65 s (now tail curl, same band as other
interrupts), volume-mid-roll control 0.180 and scroll-again
0.251 unchanged. Swift + web in sync; web suites 7/7 no FAIL.
Criterion 29: interrupting a tumble never snaps body pitch --
pitch unrolls over ~0.23 s regardless of the interrupting mode,
only the limbs answer at paw speed.

## Dizzy/purr exits + button chords (2027-01-02 13:50)

Measured (web Brain, 120 Hz, scale 87, `measure_dizzy_exit.js`):
scroll mid-dizzy at four phases, far click mid-dizzy, scroll with a
far pointer mid-dizzy, scroll mid-purr, gentle/fast shake mid-meow,
fast-shake re-trigger mid-dizzy, and button chords (second button
held/released in both orders). Dizzy exits are clean: scroll rolls
immediately with the post-dizzy overlay ramping down underneath
(max pose jump 0.209-0.213/frame, same band as the natural exit
0.201), a far click swats and dizzy resumes to its original end
(8.02 s), shake mid-meow lets the meow finish in full (0.80 s)
before purr/dizzy starts, and re-triggering extends dizzy without
a snap. One chord defect: right button held, then left drag, then
releasing the left button dropped the still-held right paw entirely
(cat went to move; the button stayed dead until re-pressed), while
the plain paw-release path correctly resumes a held button. Fixed
by resuming pawR/both on drag release when that button is still
down (Swift + web): pawR now resumes for the rest of the hold,
max jump 0.239 -> 0.163. Web suites 7/7 no FAIL.
Criterion 30: interrupting dizzy/purr never snaps the pose and
never loses the interrupting stimulus; releasing one button always
resumes any button still held, drag included.

## Groom/sit exits (2027-01-02 14:20)

Measured (web Brain, 120 Hz, scale 87, `measure_groom_exit.js`):
far click, scroll, volume, gentle/fast shake and a fleeing pointer
from groom and from sit. Click/scroll/volume play in full from both
(paw 0.30 s, roll 0.64 s, meow 0.80 s, max pose jump 0.163, same as
sit); shake from groom/sit just wakes the cat into a chase (no
purr/dizzy, pointer circles a point offset from the root). One
defect: pointer fleeing from groom snapped the licking paw
(pawFR z 0.36 -> 0.05 in one frame, jump 0.311) -- the gait phase
called stance while the groom->move blend was only ~0.12/0.30 done,
and the stance branch forced z to pawZ. Fixed by planting xy at the
anchor while z descends with the authored pose
(`max(pawZ, authored.z)`, Swift + web; a no-op in steady gait where
authored stance z is pawZ). After: groom flee jump 0.163, identical
to sit; natural groom->sit exit 0.036. Web suites 7/7 no FAIL.
Criterion 31: leaving groom/sit never snaps a paw to the ground --
a planted paw's height follows the mode blend down.

## Repeated / reversing scroll + settle paw snap (2027-01-02 14:50)

Measured (web Brain, 120 Hz, scale 87, `measure_scroll_repeat.js`):
notches every 0.5/0.35/0.25 s near, reverse notch mid-tumble,
alternating +/- notches, continuous scroll 3 s near (fast and slow
trackpad), far burst with abrupt stop. The roll itself is clean:
reverse/alternating scroll never flips the forward tumble (user
2027-01-01), continuous scroll near rolls in place (drift 0.19 u)
and exits 0.34 s after the scroll stops, spaced notches re-enter
roll without a pitch snap (max pitch jump 0.245, same as the
one-notch control). One defect, not scroll-specific: ~0.73 s after
the roll ended, the cat creeping into its anchor settled
(speed < 0.12, dist < 0.035) while `moving` and the ground-anchor
weight were still ~1, and `applyGroundPaws` cut pinning that same
frame -- a planted hind paw snapped 0.235 u to authored in one
frame. Fixed by dropping the `!settled` gate on ground pinning
(Swift + web): the anchor weight decays with `moving` (tau 0.05
once settled), so the paws gather under the body over ~0.2 s while
root/yaw/vel stay exactly 0. After: max pose jump in the affected
scenarios 0.191-0.197 (tail swing at roll entry), roll entries,
exit timing and drift unchanged. Web suites 7/7 no FAIL.
Criterion 32: settling never snaps a planted paw -- ground
pinning fades out with `moving`, not with the settled flag.

## Long idle chain + small nudge at rest (2027-01-02 15:20)

Measured (web Brain, 120 Hz, scale 87, `measure_idle_chain.js`):
pointer parked 90 s gives move[0-4] sit[4-9] groom[9-12] sit[12-16]
lie[16-25] sleep[25-], every rest transition pose jump <= 0.001 in
the switch frame and max non-eye pose delta over the following
1.5 s of 0.005-0.030/frame -- posture changes blend, never snap.
Deep sleep (t=30-90 s) varies only in breathing (hip/chest/head z
range 0.008-0.012, girth 0.008; ears/tail/eyes exactly still). That
stillness is load-bearing: `DesktopNap` pre-renders one breath
period (2pi/1.25 s) and loops it via CAKeyframeAnimation so a
sleeping cat costs no redraws, so an aperiodic ear/tail twitch in
`Anim.sleep` would break the loop/live match -- not added.
Small-nudge probe: a 0.1u (8.7 pt) slide over 0.4 s from lie or
sleep still wakes fully (stretch, creep 0.07u, re-sit), as do
0.3u/2 s and 0.8u/4 s slow slides (maxV <= 1.11, travel tracks the
nudge). This is the deliberate tremor-session rule (a confirmed
move-and-stop wakes; only 8-12 Hz few-pt tremor is ignored), kept:
a cursor cat that ignores small deliberate moves drifts from the
pointer. No parameter changed; web suites 7/7 no FAIL.
Criterion 33: rest-posture transitions blend (switch-frame jump
~0), sleep pose stays purely breath-periodic for the nap loop,
and any confirmed pointer departure -- however small -- wakes.

## Pointer warp during non-move states (2027-01-02 15:50)

Measured (web Brain, 120 Hz, scale 87, `measure_warp_states.js`):
warp +12u mid-drag slips grip and chases at the 6.2 run cap,
settles 4.03 s after the warp; warp sideways mid-roll finishes the
tumble then chases; warp mid-dizzy keeps recovering (first move
2.70 s, settle 6.24 s); warp while asleep wakes through lift
0.29 s + stretch, first move 1.25 s; ping-pong warps +-6u every
0.5 s x8 trigger no dizzy/purr and stay under caps. One real bug:
warp behind while right-press held teleported the paw 0.349 u in
one frame, because `reach()` follows the pointer instantly inside
its anatomical clamp. Fixed with a paw-target slew: while a
press/drag continues the target travels at 8 u/s, entering the
mode snaps (pose blend covers it), synced Swift + web. Pose jump
0.349 -> 0.201/frame (settle band), every other scenario
unchanged, web suites 7/7 no FAIL.
Criterion 34: a pointer warp in any state never teleports the
cat or its paw -- grip slips, tumble/dizzy/sleep run their course,
and the press/drag paw target slews at paw speed.

## Busy/load cursor gating (2027-01-02 16:20 session)

Criterion 35: the system busy cursor is not a stimulus the cat
feels. It must not wake a lying/sleeping cat, must not replace
locomotion with the sitting load pose, and busy-cursor flicker
must not flip the pose. Measured on the web Brain at 120 Hz,
scale 87 (`measure_busy.js`): before the fix, busy for 3 s while
asleep snapped sleep->load instantly and, once it cleared, fell
into a stretch/move flip-flop (210 mode flips, never settled);
busy during a far chase entered load at run speed (sit-sliding,
settle 6.28 s); busy flicker at 0.2 s/0.2 s and 0.05 s/0.05 s
flipped move/load 21 and 41 times; a 0.1 s blip played load.
Fix (Swift + web): load entry needs busy held > 0.25 s, an awake
mode (not lie/sleep), speed <= 0.1 u/s and arrival
(goalDist within the move threshold); sit/groom hold through the
debounce instead of flipping via move; busy no longer resets the
rest clock while lying/sleeping. After: flicker/blip never enter
load (1 flip, the later sit), solid busy enters load at 0.25 s,
busy while chasing stays in move (settle 3.20 s, cap 6.2 u/s),
busy while asleep leaves sleep untouched (0 flips, pose jump 0),
busy while sitting goes sit->load at 0.25 s. loadDots in move
still show from 0.15 s. 7 web suites pass. Not yet verified on a
real Mac / CI.

## Middle button / both-paws press (2027-01-02 16:50 session)

Measured (web Brain, 120 Hz, scale 87, `measure_middle.js`): the
middle button had never been measured. Quick click, hold,
hold+drag at 4 u/s, spam every 0.15/0.4 s, chords with left
(including middle pressed mid-drag, left released), middle while
asleep (quick release and hold, pointer far) and middle while
chasing/circling all behaved: wake stretch first, held button
never dies, spam extends one rear-up instead of whipping, caps
held (maxV <= 5.66 in press scenarios). One real bug on exit:
`Anim.both` ignored the press envelope and Brain cut `pressed`
1 -> 0 in one frame, so the pose stayed fully reared until the
mode exited to move, where the anatomical paw clamp (inactive in
.both) snapped the front paws down 0.26/frame idle and
0.43-0.54/frame while moving. Fix (Swift + web): both-paws
decays `pressed` over 0.12 s like a paw and `Anim.both` scales
its rear-up by `c.press`, so release lowers the cat smoothly;
held press=1 is unchanged, preview sheet sets press=1. Exit pose
jump 0.26-0.54 -> 0.001-0.022/frame; both now lasts the 0.45 s
minimum plus the 0.12 s lowering. 7 web suites 0 FAIL, false
replica 0 wrong size 58/91. Not yet verified on a real Mac / CI.
Criterion 36: leaving the both-paws rear-up lowers through the
press envelope -- no clamp snap on exit, in any state.

## Rest-setting toggle (2027-01-02 17:20 session)

Measured (web Brain, 120 Hz, scale 87, `measure_rest_toggle.js`):
rest off from the start keeps the cat in move for a 60 s idle, and
toggling off while sitting/grooming stands it up cleanly. But
toggling off while lying or in deep sleep trapped it: rest is
pinned to 0 while rest is disabled, so the lie/sleep hold in
pickMode downgraded sleep -> lie and returned lie forever (20 s
observed, never settled) -- the opposite of what "Rest when idle"
off means. Fix (Swift + web): the lie/sleep hold only applies
while rest is enabled; switching rest off while down wakes through
the 1.4 s stretch, then move. A stretch in progress also finishes
in place now -- the anchored goalDist hovers around the 0.06
threshold while the body extends, and letting move pre-empt it
flip-flopped stretch/move 451 times in 20 s; real pointer motion
still exits via idle < 0.15. After: sleep/lie -> stretch 1.42 s ->
move, settled 1.62 s, maxV 0.16; turning rest back on replays the
full sit -> groom -> sit -> lie -> sleep chain; pointer moving far
5 s after the toggle chases and settles normally. 7 web suites
0 FAIL, false replica 0 wrong size 58/91. CI run 86 (`a6e9c55`)
success. Not yet verified on a real Mac.
Criterion 37: turning rest off while lying/asleep wakes through
the stretch and stays up -- never a sleep -> lie trap, and the
stretch never flip-flops with move.

## Scroll delta magnitude (2027-01-02 17:50 session)

Measured (web Brain, 120 Hz, scale 87, `measure_scroll_delta.js`):
precise trackpad deltas pass through Desktop as-is (wheel notches
x10), but Brain treated any nonzero delta identically. A single
0.01 pt brush launched the same 0.35 s full tumble as a notch --
and woke deep sleep through stretch into a roll. A slow creep
(0.05/frame for 2 s) rolled the whole 2.34 s, and a flick's
momentum tail kept refreshing rollLeft until 1.98 s, 0.34 s after
the last dying delta. Fix (Swift + web): accumulate |delta| with a
0.25 s decay, trigger only at 1 pt, and only a real trigger counts
as a wake stimulus. After: notch unchanged (roll 0.35 s, wake
path identical), micro brush does nothing (sleep untouched, 0
flips), creep 0.2/frame triggers at 0.04 s, creep 0.05/frame at
0.26 s and stops 0.21 s after the creep ends, momentum tail roll
ends at 1.38 s instead of 1.98 s. 7 web suites 0 FAIL, false
replica 0 wrong size 58/91. Not yet verified on a real Mac.
Criterion 38: sub-point scroll brushes never tumble or wake the
cat; real scrolling (notch or accumulated creep) still rolls.

## Right-button drag (2027-01-02 18:20 session)

Measured (web Brain, 120 Hz, scale 87, `measure_right_drag.js`):
right-drag itself is sound -- slow drag settles, hold-still holds
pawR, circle r2 w2 settles 1.07 s after release, pose jump
<=0.25/frame. But the press/pounce cap (7.0 u/s, criterion 1) is a
burst speed that a held button turned into a cruise speed: holding
right while the pointer fled at 6.5 u/s kept the cat above the
6.2 run cap for the whole 6 s chase, and a 3 u/s flee surged to
6.74. Fix (Swift + web): press cap decays from maxPress to maxRun
over pressT 0.35-0.9 s (the lunge window); a quick click pounce is
unchanged. After: flee 6.5 maxV 6.20, flee 3 maxV 6.03 (was 6.74),
circle maxV 6.16 (was 6.83), fast right-drag still lunges (6.25).
7 web suites 0 FAIL, false replica 0 wrong size 58/91. Not yet
verified on a real Mac.
Criterion 39: the pounce cap is a burst only -- holding any button
while the pointer flees never sustains speed above the run cap.

## Scroll while a button is held (2027-01-02 18:50 session)

Measured (web Brain, 120 Hz, scale 87, `measure_scroll_press.js`):
wheel notch / scroll spam / precise creep during left-drag grip,
pawL/pawR hold and both hold are all ignored cleanly -- roll time
while held is exactly 0 in every case, drag travel and max root
speed are bit-identical to the no-scroll control (3.79 u, 1.67 u/s
at 1 u/s drag), pose jump <= 0.21/frame, everything settles.
Scroll just before a press (roll 0.10 s, then drag) does not resume
as a stale tumble after release, and scroll spam that continues
past release only rolls once the button is up (2.25 s of roll,
settles). No code change needed: `updateScroll` accumulates only
while `press == nil`, and the accumulator decays during a press.
CI run 89 (`2f23d29`) success. Not yet verified on a real Mac.
Criterion 40: scrolling while any button is held never tumbles,
slips the grip, or queues a stale roll for after release.

## Shake / circling while a button is held (2027-01-02 19:20 session)

Measured (web Brain, 120 Hz, scale 87, `measure_shake_press.js`):
violent shake (90 pt, 3.5 Hz) or fast circling (r90 pt, 1.5 Hz)
during left-drag grip, pawR hold and both-style holds produces
exactly 0 s of purr/dizzy while held -- the shake detector resets
every frame under a press and the orbit detector is gated on
`press == nil`. Releasing mid-stimulus and continuing accumulates
from scratch, bit-for-bit the free-control latency: dizzy 0.67 s
after release vs 0.67 s from stimulus start free, purr 0.96 s vs
0.96 s; circling after release takes 3.13 s vs 2.78 s free (orbit
angle decayed during the hold, root offset differs), never an
instant explosion from hidden accumulation. Pose jump <= 0.19,
everything settles. No code change needed. 7 web suites 0 FAIL.
Not yet verified on a real Mac.
Criterion 41: shake/circling while any button is held never
triggers purr/dizzy, and stimulus after release accumulates from
zero at the free-control latency.

## Volume / meow while a button is held (2027-01-02 19:50 session)

Measured (web Brain, 120 Hz, scale 87, `measure_volume_press.js`):
volume during left-drag grip, pawR hold and middle hold (single
press and 0.12 s spam) is ignored cleanly -- meow time while held
is exactly 0, drag travel/maxV bit-identical to the no-volume
control (3.79 u, 1.67 u/s), pose jump <= 0.21, everything settles.
Volume spam free extends one continuous meow (0.12 s repeat x1.2 s
-> 1.76 s meow; 0.05 s repeat x2 s -> 2.40 s), no mouth-envelope
restart per key repeat. Volume just before / mid-meow press: the
click cancels the started meow (0.1-0.4 s played of 0.8, jump
0.163), the same stimulus-interrupt rule as scroll/dizzy/purr
clearing meowT -- not the queue-burn bug class, since volume
*during* a press is never queued. Spam continuing past release
meows only once the button is up. No code change needed.
7 web suites 0 FAIL, false replica 0 wrong size 58/91.
Not yet verified on a real Mac.
Criterion 42: volume while any button is held never meows, slips
the grip, or queues a stale meow; volume spam free is one
continuous meow, and a click cleanly cancels a started meow.

## Busy/load while a button is held + long still hold (2027-01-02 20:20 session)

Measured (web Brain, 120 Hz, scale 87, `measure_busy_press.js`):
busy during left-drag grip, pawR hold, middle hold and busy
flicker while held never enter load while the button is down
(loadWhileHeld exactly 0, drag travel/maxV bit-identical to the
no-busy control). One real flip on release: with busy still on,
a paw hold release sat into load 0.14 s after release, flipped
back to move 0.05 s later to step back, then sat into load again
~0.9 s after that -- the anchor goal is still recomputing as the
press envelope decays (goalDist grows 0.03 -> 0.19u over ~0.5 s),
so load entered on the stale goal. Fix (Swift + web): load entry
also needs idle >= 0.55 s; settled cats (idle already large)
still enter at the 0.25 s busy debounce, drag release entry is
unchanged (7.16 s), middle-hold release sits at 0.54 s instead
of 0.14 s. Long still holds (left/right/middle, 40 s) never sit
or sleep behind the planted paw, and the rest chain after
release is intact and identical across buttons (sit +3.88 s,
groom, lie, sleep -- no sleep-drop skipping the chain).
7 web suites 0 FAIL, false replica 0 wrong size 58/91.
Not yet verified on a real Mac.
Criterion 43: busy while any button is held never enters load,
and releasing into a still-busy system sits into load once --
no 0.05 s load blip while the anchor goal recomputes; a long
still hold never rests behind the paw and release keeps the
full sit->groom->lie->sleep chain.

## Second button while the first is held (2027-01-02 20:50 session)

Measured (web Brain, 120 Hz, scale 87, `measure_second_button.js`,
16 scenarios): a second button is a command, not a stimulus, so
it takes the paw -- right/middle tap mid left-drag grip switches
to pawR/both for 0.42-0.62 s, then the still-held left resumes
drag on its own (travel 3.71 u, bit-identical to the no-tap
control at 1 u/s drag; fast 3 u/s drag resumes too, pose jump
<= 0.23). Right/middle held past the left release keeps its paw
and settles; left tap/drag during both/pawR hold resumes the
held button after release; same-frame L+R (or L+R+M) picks the
last button in L,R,M order and a same-frame L+R move chases as
pawR (maxV 3.88) without ever entering drag, settling cleanly.
Alternating L/R clicks at 0.15 s and 0.10 s intervals flip paw
every click with no stuck press (jump <= 0.163), and a second
button during wake-from-rest queues behind the stretch like a
single click. No code change needed; Swift `updateButtons`
mirrors the web logic line for line. 7 web suites 0 FAIL, false
replica 0 wrong size 58/91. Not yet verified on a real Mac.
Criterion 44: pressing a second button while one is held hands
the paw over cleanly and releasing it resumes the still-held
button (drag grip included) with no stuck press, pose snap, or
lost settle; alternating clicks each land.

## Busy/load vs other stimuli (2027-01-02 21:20 session)

Measured (web Brain, 120 Hz, scale 87, `measure_busy_stimulus.js`,
18 scenarios): busy turning on mid roll/meow/purr/dizzy never sits
the cat into load during the stimulus -- load waits behind the
higher-priority mode and enters exactly once after it ends (roll
+0.43 s of move first, purr +0.55 s, dizzy +0.85 s, meow straight
into load since idle already exceeds the 0.55 s gate; volume spam
meow re-enters after a 0.05 s move). Stimuli during load cut it
cleanly and re-enter once while busy persists: scroll notch
(load->roll->move 0.43 s->load), volume (load->meow->load),
gentle shake (load->move->purr->move 0.55 s->load), click tap
(load->pawL->move->load), violent shake (dizzy outlasts busy, no
load at all). Busy flicker across a whole dizzy behaves like solid
busy. Busy during wake-from-lie stretch queues behind stretch and
the queued meow (full 0.8 s), busy while grooming enters load
after the 0.25 s debounce, pointer leaving/returning or creeping
slowly while busy exits load to chase and re-enters once per
arrival. Pose jump <= 0.244, everything settles, load entries are
exactly one per stimulus-free busy stretch. No code change needed;
Swift `pickMode` load gate mirrors the web logic. 7 web suites
0 FAIL, false replica 0 wrong size 58/91. Not yet verified on a
real Mac.
Criterion 45: busy during roll/meow/purr/dizzy/wake-stretch never
enters load mid-stimulus, stimuli during load cut it cleanly, and
busy still on after a stimulus re-enters load exactly once with
no flip-flop.

## Scale change mid-action (2027-01-02 21:50 session)

Measured (web Brain, 120 Hz, `measure_scale_midaction.js`, 19
scenarios; pointer fixed in screen pt, only scale changes, as with
the real slider): instant 87->174 and 87->43.5 plus 1-1.5 s slider
ramps while fleeing at 6 u/s, mid-roll, mid-dizzy, mid-meow,
mid-drag-grip and mid-paw-hold. Changing size is not a stimulus:
roll (0.35 s), dizzy (6.77 s) and meow (0.80 s) durations are
identical to control, drag grip stays 1.00 through the jump in both
directions and through a ramp, paw hold never drops. Unit speed
caps hold in every case (max 6.20 u/s shrinking mid-run, 4.32
growing -- the same body-lengths/s at a bigger size, so screen pt/s
scales with the cat, no position snap); pose jump <= 0.281 for a
single instant jump, <= 0.184 for ramps. A still cat resized
repositions once to the new pointer offset (sit->move->sit, no
flip-flop) and then chases normally. Toggling 43.5<->174 every
0.2 s (not reachable from the slider) peaks at pose jump 0.457 but
settles cleanly once it stops. No code change needed; Swift uses
scale only as the pt/unit conversion, same as web. 7 web suites
0 FAIL, false replica 0 wrong size 58/91. Not yet verified on a
real Mac.
Criterion 46: resizing mid-run/roll/dizzy/meow/drag/paw-hold never
cancels the action, drops grip or breaks the unit speed caps; a
resized still cat repositions once to the new offset, no flip-flop.

## Frame hitch / low FPS during timed states (2027-01-02 22:20 session)

Measured (web Brain, `measure_hitch_states.js`, 25 scenarios): single
0.25/0.5/1.0 s frame stalls mid-roll, mid-meow, mid-dizzy,
mid-wake-stretch, mid-drag and mid-flee, plus sustained 10/15 Hz.
dt is clamped at 0.1 s in Swift and web, so a stall never
fast-forwards the action clock: brain-time durations are identical
to the 120 Hz control in every case (roll 0.35 s, meow 0.80 s,
dizzy 6.77 s, wake first-move after lift+stretch), wall time simply
extends by stall-0.1 s, speed caps hold (flee max 6.20 u/s), and the
hitch frame itself advances at most 0.1 s of pose (roll hitch jump
0.575 vs 0.244/frame at 120 Hz -- the clamp bound, not a snap).
Repeated 0.5 s stalls every 1 s behave the same. One physical
consequence: a 1.0 s stall mid-drag while the pointer keeps moving
(87 pt during the stall) slips grip to 0.11, the same slip a 1 u
yarn yank produces -- the cat then re-grips and settles; a 0.5 s
stall keeps grip 1.00. Sustained 10/15 Hz pose jump per frame
(0.92-2.21) is sampling, not snapping: the worst component is
eyeOpen (a real blink closes in ~0.1 s) and roll pitch advancing
0.1 s of tumble per rendered frame. No code change needed. 7 web
suites 0 FAIL, false replica 0 wrong size 58/91. Not yet verified
on a real Mac.
Criterion 47: a frame stall never fast-forwards timed states or
snaps pose/speed -- brain-time durations match control, wall time
extends by stall-0.1 s; only a long stall with the pointer moving
slips drag grip, like a yarn yank.

## Motion isotropy / mirror turns (2027-01-02 22:50 session)

Measured (web Brain, `measure_isotropy.js`): chase a stationary
pointer 6u/14u away in 8 ground directions, fleeing pointer 5 u/s in
8 directions, 90-degree turns, 180-degree reversals on 4 axes, and
mirror turns at settled-yaw +/-45/90/135/180 degrees. Speed cap
6.20 u/s in every direction; mirror turns are exact (t8u 1.82/1.82 s
at +/-90, 2.31/2.30 at +/-135, 2.53/2.53 at +/-180; path to 10u
10.20/10.20 at +/-90). Apparent direction differences are not axis
anisotropy: the settled cat always faces yaw -45 degrees (toward the
viewer), so chase start time is a function of turn angle from -45
(0-degree diff t10u 1.98 s, 90-degree 2.14 s, 180-degree 2.86 s),
and the sitting goal offset toward the viewer shortens the goal
distance when running away from the viewer (+y), so braking starts
earlier (goalDist 11.5 vs 13.4 at t=0.75 s for +135 vs -135, speed
profiles identical until braking). No code change needed. 7 web
suites 0 FAIL, false replica 0 wrong size 58/91. Not yet verified on
a real Mac.
Criterion 48: motion is isotropic -- same speed cap and mirror-exact
turn times in every ground direction; direction-dependent arrival
comes only from the settled facing (-45 degrees) turn angle and the
sitting goal offset, never from screen axes.

## Suspend/resume mid-action (2027-01-02 23:20 session)

Measured (web Brain, `measure_suspend.js`, 15 scenarios): Desktop
suspend (lock screen, fullscreen video, screensaver) stops calling
`Brain.update`; `resume()` resets `lastTime` and steps once with dt
clamped to 0.001 before showing the cat, and Brain clock accumulates
dt only, so state freezes across the gap. Simulated exactly that
path: no update calls during the gap, first resume frame dt=0.001,
buttons released, pointer same or moved. No snap on resume (pose
jump vs pre-suspend frame <= 0.014 in every scenario except
drag-released-in-gap 0.117, the normal paw-lowering blend), speed
caps hold (run resumes at retained 5.66 u/s and settles in 1.27 s
with the pointer stopped 6 u ahead, 2.37 s with the pointer back at
the start; sleep + pointer moved 8 u wakes through lift+stretch,
first move after 0.30 s sleep + 0.85 s stretch, max 6.15 u/s).
No phantom input: click pressed 0.05 s then released in the gap
finishes its paw swat (0.26 s) without a make-up click, drag grip
released in the gap chases and settles in 1.52 s, paw hold lowers
in 0.13 s, drag still held on resume keeps grip. Idle timeline
freezes rather than fast-forwarding: sit resumes sitting and runs
groom/lie/sleep on the normal schedule from resume; sleep with the
pointer unmoved stays asleep. Bounded pause-semantics trade-off,
accepted: transient states resume where they froze (roll 0.21 s,
meow 0.60 s, dizzy 3.93 s remaining) even after a long lock, and
run velocity is retained; fixing that would need a Desktop-to-Brain
gap-duration API for a rare lock-mid-dizzy case. No code change.
7 web suites 0 FAIL, false replica 0 wrong size 58/91. Not yet
verified on a real Mac.
Criterion 49: suspend/resume never snaps pose, speed or idle
timeline and never invents input released during the gap; the cat
resumes as a pause (transient states and velocity retained,
bounded by their own durations), sleep/wake still goes through
lift+stretch when the pointer moved while away.

## Endurance / long-horizon drift (2027-01-02 23:50 session)

Measured (web Brain, 120 Hz, scale 87, `measure_endurance.js`):
(a) 120 s continuous circling chase, pointer 7 u/s on r=8 u --
cat holds the cap with no drift between the first and last 10 s
(mean speed 6.178 -> 6.177 u/s, max 6.192 both windows,
mean |gait-ground| 0.003 u/s both windows, max 0.089, zero mode
changes after 5 s, no NaN frames); gait phase and yaw accumulation
do not degrade over ~14 full laps at cap. (b) 3600 s simulated
idle: move 4 s -> sit 9 s -> groom 3 s -> lie 9 s -> sleep at
25.0 s, then 3575 s of uninterrupted sleep (5 mode changes total,
zero exits from sleep, no NaN) -- clock growth never spuriously
wakes or flaps the cat. Wake after the full hour is unchanged:
sleep 0.29 s -> stretch 0.86 s -> move, first speed >0.5 u/s at
1.31 s, max 6.15 u/s chasing an 8 u jump, settle 3.83 s. No code
change. 7 web suites 0 FAIL, false replica 0 wrong size 58/91.
Not yet verified on a real Mac.
Criterion 50: long horizons do not drift -- two minutes at the
speed cap keeps cap, gait/ground match and mode identical to the
first seconds, an hour idle stays asleep after the normal rest
chain, and waking after that hour still goes through lift+stretch
before chasing at cap.

## Stochastic pointer / gait-cadence lag (2027-01-03 00:20 session)

Measured (web Brain, 120 Hz, scale 87, `measure_random_walk.js`):
Ornstein-Uhlenbeck pointer velocity (mean-reverting, random heading,
soft-leashed to a desktop-sized field), 60 s x 4 seeds x target mean
pointer speeds 1.2/2.5/4.0 u/s (actual means 1.3-1.5/2.7-3.2/4.1-5.0,
peaks up to 13.5 u/s). Tracking itself was clean at every level: zero
mode changes in 60 s (no sit/move flapping, no false dizzy/purr), cat
max speed exactly the 6.2 u/s cap, max yaw rate 4.60 rad/s, max accel
16.0 u/s^2 (the cap), mean goal distance 0.5-0.7 u at slow walk rising
to 1.3-2.2 u when the pointer outruns the cat, settle 0.1-2.2 s after
the pointer stops dead, final mode sit, no NaN. One real defect:
gaitSpeed eased toward ground speed with tau 0.07 s, so during the
constant accel/brake of a stochastic path cadence lagged the ground by
mean |gait-ground| 0.10/0.19/0.24 u/s and max 0.73-1.01 u/s (skate
integral 3.6/7.9/12.5 u per minute at the three speeds) -- the code
comment claimed leg speed always matches ground speed, which the lag
broke exactly when a real hand keeps changing speed. Since vel is
already jerk-capped smooth, the long tau bought almost no cadence
smoothing: tau 0.03 (Swift + web) cuts max |gait-ground| to
0.30-0.39 u/s and the skate integral ~2.4x at every speed, for ~+6%
cadence jerk sum; tau 0.02/0.005 measured better still on paper but
chase every velocity wiggle, kept in reserve if the user still sees
skating on accel. Slip replica worst unchanged (0.0748, steady-state
scenarios), 7 web suites 0 FAIL, false replica 0 wrong size 58/91.
Not yet verified on a real Mac.
Criterion 51: a stochastic hand-like pointer never flaps the mode or
false-triggers dizzy/purr over a minute at any speed level, cap/yaw/
accel limits hold throughout, and gait cadence tracks ground speed
through continuous accel/brake with |gait-ground| max under ~0.4 u/s.

## Micro-jitter / slow creep (2027-01-03 00:50 session)

Measured (web Brain, 120 Hz, scale 87, `measure_jitter_creep.js`):
resting-hand tremor (0.5-4 pt amplitude, 6/10 Hz Lissajous + slow
drift, 60 s) while settled and in deep sleep, plus straight-line
pointer creep at 0.03/0.06/0.12/0.25 u/s for 60 s. Tremor up to
2 pt was already invisible: rest chain identical to the dead-still
control (sit 7 s -> groom 3 s -> lie 9 s -> sleep), root travel
exactly 0, deep sleep undisturbed. Creep tracking was exact at
every speed: root travel matched pointer travel (1.76/3.56/7.15/
14.8 u), max goalDist 0.06-0.09 u at <=0.12 u/s, settle <=0.15 s
after stopping; creep away from deep sleep wakes through
lift+stretch after ~1 s (net ~5 pt displacement) and follows.
An 8 pt, 8 Hz oscillation in deep sleep reads as a gentle shake
(swing 16 pt > the 14 pt purr threshold) and purrs -- by design,
that is a deliberate shake, not tremor. One real defect: tremor
>= 3 pt amplitude while sitting flipped sit/move 32-194 times a
minute. Idle/rest were not reset (the stillRadius departure gate
held); instead the anchored goalDist oscillated 0.03-0.08 u across
the 0.06 reposition threshold in pickMode, restarting the pose
blend every ~0.2 s. Fix (Swift + web): the anchored goalDist exit
now needs a 0.25 s dwell (`goalAwayT`, accumulated in updateIdle;
tremor excursions last ~0.05 s, real goal shifts -- size slider,
creep -- persist), and the busy hold covers load under the same
dwell. After the fix 4 pt tremor is identical to control (4 mode
changes = the rest chain itself, root travel 0), creep numbers
unchanged except 0.25 u/s settle 0.90 -> 1.03 s. 7 web suites
0 FAIL, false replica 0 wrong size 58/91, scale/busy/rest-toggle
measures re-run clean. CI run 91 (`427bb64`) success. Not yet
verified on a real Mac.
Criterion 52: resting-hand tremor up to at least 4 pt amplitude
never flaps the mode, moves the root, resets the rest chain or
wakes deep sleep, and a pointer creep as slow as 0.03 u/s is
followed with root travel matching pointer travel and a clean
settle when it stops.

Reading sweep / typing park (2027-01-03 01:20, web Brain 120 Hz,
scale 87, `measure_reading_sweep.js`): pointer scans right along a
10 u line at 0.5/1.0/1.5 u/s, flicks back to the next line start in
0.35 s (repeated 180-degree reversals), 8 lines, pauses 0-8 s; plus
a 40 s typing park then a 9 u jump. The repeated returns never read
as shake: 1 mode change total at pauses <=3 s (no false dizzy/purr,
no sit/move flap), yaw rate capped 4.60 rad/s, speed capped
6.20 u/s. Each return is a genuine far goal, so the cat sprints
after it by design (~1.2 s above 4 u/s per return at scan 1 u/s)
with zero overshoot past the line start and gait slip integral
~3.5 u over ~140 u travelled (~2.5%, max |gait-ground| 0.36 u/s,
consistent with criterion 51). With 8 s reading pauses the cat sits
during each pause and resumes cleanly (32 mode changes = sit+move
per pause, no flap). Skimming at 3 u/s with no pauses peaks at
5.68 u/s, still 1 mode change. The typing park runs the full rest
chain to deep sleep with zero root travel; the far jump wakes
through lift+stretch (sleep 0.3 s -> stretch 0.9 s -> move), peaks
6.19 u/s and settles goalDist 0.023. No code change needed.
7 web suites 0 FAIL, false replica 0 wrong size 58/91. Not yet
verified on a real Mac.
Criterion 53: a reading-style pointer (slow line scans, repeated
180-degree return flicks, reading pauses, long typing park) never
false-triggers dizzy/purr or flaps modes; returns are chased under
the speed cap without overshoot, long pauses sit and resume
cleanly, and a far target after a park wakes through lift+stretch.
