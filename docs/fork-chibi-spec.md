> Note (2027-01-02): customization, PhotoCoat, .meowcat, collar, and Windows were removed; references below to those are historical. Current scope: FORK.md.

# Chibi redraw spec v1 (fork)

Goal: rounder, big-headed, big-eyed cat with lively cursor motion.
All numbers below are this fork's own; no third-party artwork, frames, or
animation code is copied. Units: 1 ≈ standing height, ground z = 0,
+x forward, +y left (`Pose.swift`).

## Current form (mapped 2026-12-30)

Standing pose (`Animations.stand`): hip (-0.25, 0, 0.385),
chest (0.15, 0, 0.40), head (0.31, 0, 0.66),
front paws (0.18, ±0.075, 0.045), hind paws (-0.27, ±0.085, 0.045).
Nose-to-rump ≈ 0.90 long vs ≈ 0.97 tall incl. ear tips — a long,
adult-proportioned cat.

| Part | Where | Current size |
|---|---|---|
| Spine capsules (hip/mid/chest radius) | `Rig.swift:93` | 0.120 / 0.114 / 0.118 × girth |
| Head uniform radius | `Rig.swift:101` | 0.196 × head scale |
| Skull SDF | `Shader.swift:94` `dSkull` | ellipsoid r 0.188 scaled (1.04, 0.95, 1.06), cheek spheres r 0.104 at (0.060, ±0.066, -0.055), muzzle r 0.058 at (0.166, ±0.022, -0.070) — wedge face, protruding muzzle |
| Eyes | `Shader.swift:222` | centers y ±0.092, z 0.012; radii (0.054, 0.062) × eye scale; pupil (0.034, 0.043) |
| Nose / mouth | `Shader.swift` `face()` | z -0.048 / -0.062 (head-local) |
| Ears | `Rig.swift:150`, `Shader.swift:102` | tip (-0.020, ±0.206, 0.314) head-local; two-triangle cup, thickness 0.028, cup depth 0.040 |
| Legs | `Rig.swift` leg IK | 2 segments: front 0.18+0.18, hind 0.19+0.19 × leg scale; radii shoulder 0.060/0.066, knee 0.045/0.050, paw 0.041/0.045 (front/hind), round toe sphere r 0.046 offset +0.012 x, leg smin 0.05/0.04 — hind taper + spherical toe fixed the distorted hind-paw blob (2026-12-31 user screenshot) |
| Tail | `Rig.swift:123` | 8 points, segment 0.088 × tail scale, radius 0.046 → 0.034 |
| Camera / canvas | `Rig.swift` | pitch 27°, canvas span 2.5, center (0, 0.58) |

`Physique.swift` already scales every part per cat (1 = standard):
head 0.8–1.3, eye 0.75–1.2, ear 0.6–1.4, earSpread 0.6–1.2,
neck 0.85–1.35, length 0.8–1.3, girth 0.8–1.5, leg 0.7–1.3,
legThick 0.75–1.4, tail 0.4–1.3, tailThick 0.7–1.6.
Built-in cats (`cats/juzi.json`, `cats/momo.json`) carry no `physique`,
so they render at all-1 defaults.

Key structural facts that shape the redraw:

- Head markings use spherical UV (direction from head center,
  `Shader.swift` `material()`), so reshaping `dSkull` does **not**
  break coat textures or `.meowcat` files. Same for torso/leg/tail
  capsule UVs as long as part topology stays.
- Front paws can be pinned to the click point (`Pose.pin`); body
  length changes extend backward from the chest (`Rig.swift`), so a
  shorter body must not move the chest/paw anchor.
- Tile culling assumes skull fits in radius 0.29 × head scale
  (`Shader.swift:169`) and head bound `max(0.46H, earTip + 0.09)`
  (`Rig.swift` u[53]); widening the skull must update both.
- `Rig.shift()` weights head-direction uniforms by 0.36 for the
  redraw-skip optimization; bigger head ⇒ revisit if frames get
  skipped while the face moves.

## Target proportions (v1)

Silhouette targets at stand, before squash-and-stretch:

- Head width ≈ 0.48 (≈ 50% of total height incl. ears, up from ≈ 0.40)
- Body (hip–chest) ≈ 0.35 long, chest height ≈ 0.34 (shorter, lower)
- Eyes: diameter ≈ 30% of head width each, set lower and wider
- Legs short and thick; paws oversized, toe pad readable at cursor size
- Tail shorter and thicker, tip radius ≥ 0.045
- Ears slightly smaller relative to head, tips a touch wider apart

### Step A — preset first (no shader change, reversible) — DONE 2026-12-30

Implemented as `Physique.chibi`, set as the home physique of all 13
`CoatTemplates` (the release built-ins; the starter cat is the calico
template) and of the dev cats `cats/juzi.json` / `cats/momo.json`.
New cats made from a template inherit it; cats saved earlier keep
their saved physique, and imported `.meowcat` files are untouched.
Not yet visually verified on a real Mac.

Ship as a named physique preset + apply to built-in cats only; user
cats keep their saved physique. All values inside current slider
ranges, so no format change:

```json
{ "head": 1.22, "eye": 1.18, "ear": 0.92, "earSpread": 1.05,
  "neck": 0.92, "length": 0.88, "girth": 1.18,
  "leg": 0.82, "legThick": 1.25, "tail": 0.85, "tailThick": 1.35 }
```

Sanity (hand-computed from `Rig.swift` rise/length rules, stand pose):
chest z 0.40 → ≈ 0.339, hip x -0.25 → -0.202, hip z → ≈ 0.327.
Front leg reach 0.36 × 0.82 = 0.295 vs shoulder→paw ≈ 0.244 (bent,
not locked); hind reach 0.38 × 0.82 = 0.312 vs ≈ 0.242. Head center
z ≈ 0.64 after neck/head offsets; ear tips ≈ 1.0, inside canvas
(span 2.5, center 0.58). Needs visual check on a real Mac.

### Step B — skull/face reshape (own form)

In `dSkull` (head-local, before head scale):

- Main ellipsoid: r 0.188 → 0.192, scale (1.04, 0.95, 1.06) →
  (1.02, 0.90, 1.08): wider cheeks, flatter top-to-chin.
- Cheek spheres: center (0.060, ±0.066, -0.055) → (0.055, ±0.078, -0.062),
  r 0.104 → 0.110, smin k 0.07 → 0.085 (rounder, less wedge).
- Muzzle: center x 0.166 → 0.148, r 0.058 → 0.052 (shorter snout,
  face reads front-on at small size).
- Eyes: centers y ±0.092 → ±0.098, z 0.012 → 0.000;
  radii (0.054, 0.062) → (0.058, 0.068); pupil (0.034, 0.043) →
  (0.037, 0.047); highlight r 0.0125 → 0.014.
- Nose z -0.048 → -0.052, mouth z -0.062 → -0.068 (keep spacing
  after muzzle shrink).
- Update tile skull radius 0.29H → 0.31H (`Shader.swift:169`) and
  re-check u[53] head bound.

### Step C — motion retune (after A+B look right)

- Walk/run: shorter stride, higher step frequency, more vertical bob;
  bound keeps front-paw pin exact on click.
- Squash-and-stretch via existing `girth`/arch channels first; add a
  dedicated squash channel only if `Pose` blending fights it.
- Sit/lie/sleep: head rests lower relative to chest; check collar
  slide and bell hang with neck 0.92.

## Open decisions (owner)

- `.meowcat` compatibility: preset approach above needs no format
  change; a v2 format only if new channels (squash) get saved.
- Mac-only first + PhotoCoat frozen: assumed yes in this spec;
  PhotoCoat fit targets the old skull and will need re-fit after B.

## Final black-cat form (approved 2026-12-30, implemented)

After render/check rounds against the owner's reference image (flat black
silhouette, thick white sticker outline, tall rounded-triangle ears, plain
yellow oval ring eyes, blank face, fat one-piece body, stub legs, thick
curved tail), the fork form is:

- Physique (`Physique.chibi`, slider ranges widened, format unchanged):
  head 1.38, eye 1.50, ear 1.0, earSpread 1.18, neck 0.78, length 0.64,
  girth 1.86, leg 0.62, legThick 2.0, tail 1.05, tailThick 1.75
  (leg 0.50 -> 0.62 on 2027-01-01, user asked legs a bit longer;
  still stubby chibi, saved cats keep their own physique).
- Skull: variant C (user picked 2027-01-01 from A-H sheets): wider
  ellipsoid r 0.203 scale (0.98, 0.80, 1.0), cheeks r 0.118 at
  (0.048, ±0.090, -0.062), shorter/smaller muzzle r 0.034 at
  (0.115, ±0.018, -0.058); tile skull radius 0.31H.
- Ears: rounded cones (2026-12-31 user direction: cone with rounded
  tip, shorter/cuter; triangles felt angular). Widened 2027-01-01
  (user: width small, ears looked skinny; fatter, not taller):
  A (0.108, ±0.038, 0.150), B (-0.108, ±0.192, 0.140) set the base
  (centre (0, ±0.115, 0.145), radius 0.50*|B-A| ≈ 0.133, +32%),
  tip (-0.004, ±0.115, 0.342) at chibi earSpread, tip radius 0.042,
  all head-local xH. EARPAD gather margin 0.040 -> 0.052, earTop and
  bounding sphere use the new tip radius, Brain.room side clearance
  0.110 -> 0.128. Exact rounded-cone
  SDF in Shader/CoatSkin; no pink inner ear. Replaces the crossed
  triangles (tip z 0.380 / y 0.147 at chibi spread), whose near ear
  buried in the skull at 3/4 while the far ear read as a tall horn
  (owner screenshot 2026-12-31; previews had hidden this with a
  near-ear lift the app never had). Cone axis 0.197 vs 0.252 local,
  height above skull 0.136 vs 0.174, projected tip height gap at the
  screenshot angle 0.100 vs 0.128 units. Ear bounding sphere covers
  base disc + tip sphere; gather margin worst +0.038 over physique
  ranges; earLB verified <= cone SDF on 60k random points.
- Eyes: variant C 175% size placed higher: yellow oval rings on the
  tangent plane at (0.118, ±0.120, 0.010), base radii (0.049, 0.0578)
  x eye scale 1.5 = (0.0735, 0.0867), ring half-width 0.0097 x eye
  scale = 0.0146; readable in profile and at 48 px cursor size.
  No nose, no closed mouth; happy/closed lids, dizzy spiral and
  open meow mouth remain. Physique values unchanged, so saved cats
  keep their proportions; the base head form applies to all.
- Default cat: plain black template (#17171B, eye #F5B83D) is the starter;
  desktop sticker border thickened (ink 0.6/s, border 2.6/s).
- Saved cats and .meowcat files are untouched; physique values clamp to
  the widened ranges on decode.

Iteration log (Python SDF port, sheets checked by eye each round):
1. Ear plane turned forward: front/back fixed, 3/4 near ear flattened.
2. Diagonal ear plane + lateral tangent ring eyes: profile eye fixed,
   3/4 ear still a thin stick / flat flap.
3. Crossed-triangle ear volume: triangle read from every angle.
4. Cross narrowed (0.38), near-ear lift compensation removed.
5. Smooth union (smin) on the cross; final hero + 3 sheets rendered.
6. 2026-12-31: owner screenshot showed the cross ear broken at 3/4 in
   the real app (horn + buried stub); cone ear above, verified on
   before/after + yaw-360 + pitch + head + pose sheets
   (`ear-fix-*.png`, app-faithful, no near-ear lift).

Not yet verified on a real Mac (Linux dev machine, no Swift/Metal):
build, in-app form at cursor size, screenshot/fullscreen/text-cursor
behaviour, CPU/battery.

## Click-point clearance audit (2026-12-31)

`Brain.room` compensates head/neck/ear/leg only; girth, length,
legThick and tailThick are ignored, so the fat chibi torso (radius
+0.10 vs standard) could in principle creep over the click point.
Checked by porting the Rig stand/rest fit + Shader SDF to Python and
taking min `mapD` along the camera ray through the click point
(`Brain.offset` + `room` + per-mode `backOff`), yaw swept every 5°.
Clearance must stay above the sticker border (0.6+2.6)/58 = 0.055
units at scale 58 (the check harness's alpha > 0.6 cover test).

Worst clearance by pose (chibi): stand 0.096 @ yaw 50° (skull),
sit 0.128, lie 0.101, sleep 0.101, stretch 0.162 — all clear, and
the torso is never the nearest part (skull/ear/leg dominate).
Single-field slider extremes at stand also clear: worst is
head = 0.8 at 0.066 (ear, back yaw); girth = 1.95 alone leaves the
worst clearance unchanged at 0.078. All-max 0.142, all-min 0.151.

Conclusion: no girth term in `room`. Adding one would only stand
the cat farther from the click point and lengthen the pinned-paw
reach for no cover benefit. Re-check if the skull/ear form or the
offset table changes; the Mac harness (`scripts/check.sh chibi`)
remains the ground truth for cover.

## Collar audit (2026-12-31)

`Collar.put` puts the band on a sphere of radius 0.24·H around the
head centre and walks 8 directions to the torso surface, so the band
adapts to girth/neck by construction: at chibi stand/sit/lie the
centreline sits 0.029–0.067 outside the skull, visible arc 64/64,
and the bell hangs with 8–9% of its surface inside the body (same as
standard physique), bottom z ≥ 0.10 standing. No geometry change.

One real defect: the fork cheek sphere reaches 0.247·H from the head
centre, past the 0.24·H band sphere (original cheek 0.210·H, muzzle
0.238·H). When the head drops — sleep, groom — the cheek enters the
band shell (~6% of shell samples inside the skull at chibi, worst
−0.023), and `collar()` painted band colour onto the cheek surface.
Pushing the sphere out to 0.26·H clears the cheek but drops the bell
(stand bottom z 0.101→0.073, lie bell surface-inside 8%→27%), so
instead `collar()` now takes `dh` (skull SDF at the hit point) and
fades band/bell paint by `smoothstep(0.002, 0.010, dh)`: cheek hits
(dh≈0) stay fur, the real band (dh≥0.01 at 100% of standard
stand/sit/lie shell samples, ≥85% chibi in every pose) is unchanged.

## Belly / ground-shadow audit (2026-12-31)

The ground shadow (`Shader.swift` fmain: strength 0.26 from
`Rig` u[4].w, `1 - smoothstep(-0.03, 0.17, mapD(g))` on the z=0.07
plane) and the belly clearance were authored for the original cat,
whose torso bottom stands 0.253 above ground. At the fork default
(girth 1.86, leg 0.50 at audit time; home leg is 0.62 since
2027-01-01, belly sits ~0.04 higher) the spine drops while the torso radius grows
to 0.223, so the belly bottom sits at z = -0.008 standing, -0.002
sitting, -0.021 lie / -0.030 sleep, 0.000 stretch
(sim_ground_shadow.py). That is the approved mochi form, not a
defect: lie/sleep bellies are below z=0 for the original cat too
(-0.023/-0.030), and the chibi toe bottom (-0.059, legThick 2.0)
already sits lower than the belly in every pose. Slider extremes
stay in the same band: girth 1.95/leg 0.45 belly -0.035 standing,
girth 0.8/leg 1.3 belly +0.379.

The shadow does not saturate into a blob either. Peak strength is
0.26 for every physique (legs are near the plane), and the
half-strength shadow width at the chest is 0.55 against a 0.45 body
width at chibi (ratio 1.22) vs 0.37 against 0.24 for the original
cat (ratio 1.54) -- proportionally the chibi shadow is tighter,
because the fixed 0.20 falloff band is relatively smaller next to
the fat body. Half-strength area doubles (0.201 -> 0.403) roughly
with body width, as it should. Conclusion: no change to the shadow
constants or to `rise()`; re-check only if the girth/leg defaults
move again.

## Eye-ring contrast (2026-12-31)

The hollow ring eye reads only by eye-vs-fur contrast; the original
filled iris + pupil read on any fur. Measured over the 13 templates
(sim_eye_contrast.py, WCAG ratio / CIE76 dE of coat.eye against the fur
under the eye centre): the approved black starter is 10.05 / 99.9, but
orange is 1.22 / 9.5 (eye colour almost identical to the fur), tortie
orange side 1.12 / 24.8, calico orange side 1.18 / 47.3, and grey,
tabby, silver sit at 1.27-1.33 luminance ratio, reading by hue only.
Fix in Shader.face: a thin ink edge (0.003 eye-units beyond the ring
band, same for the happy/closed lid arcs) under the ring. Ink against
the worst furs is WCAG 5.5-9.5, and against the black starter fur
1.04, so the approved form is visually unchanged while light/mid-fur
templates get a defined eye. Template eye colours and user-picked eye
colours are untouched. Not yet verified on a real Mac.

## Sticker outline single source (2026-12-31)

The approved desktop outline (ink 0.6pt + white border 2.6pt, fixed in
pt so it doubles relative to the cat at 50% scale and halves at 200%)
was only changed in Desktop.swift; Preview.cat, Sim, the behaviour
harness and the perf checks still rendered the pre-fork 0.95/1.9pt, so
the cover check tested a silhouette 0.35pt thinner per side than the
shipped cat (sim_sticker_border.py). Rig.stickerInkPt/stickerBorderPt
is now the single source for the desktop cat and everything that
simulates it; panel/icon/readme art keeps its fixed-unit outline.
Desktop pixels are unchanged; the harness is now honest, so a cover
count change on the next Mac run is the check catching up, not a
regression (worst chibi click clearance 0.096 units vs 0.055 outline
at S=58 still leaves margin). Not yet verified on a real Mac.

## Shape presets rebased on the chibi home (2026-12-31)

The four one-tap shape presets (kitten/chubby/legs/tail in
PanelShape.swift) were absolute values tuned around a home physique of
1, overriding only some fields. On the fork's chibi home (girth 1.86,
leg 0.50 at audit time (0.62 since 2027-01-01), legThick 2.0, head 1.38, eye 1.50, tailThick 1.75) they
inverted: "chubby" set girth 1.5 / legThick 1.25, slimmer than the
default cat; "kitten" shrank head to 1.2 and eyes to 1.1; "tail" made
the tail thinner (1.35 < 1.75); only "legs" still read as named
(sim_presets.py). Presets are now full 11-field physiques built on
Physique.chibi -- kitten pushes head/eye to the slider caps with a
shorter tail, chubby pushes girth/legThick to their caps, legs keeps
the fork face on a long-legged slimmer body, tail maxes tail length
and thickness on a slightly slimmer body. Spelling out every field
means a preset also lands identically on a cat whose home is still the
old standard shape; sliders still return to that cat's own home.
Preset ids and localisations are unchanged. Not yet verified on a
real Mac.

## Tile gather coverage audit (2026-12-31)

`docs/13_performance.md` warns that changing body thickness requires
rechecking the per-tile `gather` padding in `Shader.swift`, or tiles can
miss part of the cat. Audited every `gather` bone radius against the true
SDF extent at the chibi home physique (girth 1.86, legThick 2.0) and the
slider extremes: spine/neck capsules carry +0.034 over the capsule radius
(smin swell max 0.02), legs +0.014 (swell 0.0075), toe 0.057*th+0.014
covers the 0.0568*th ellipsoid x-extent, tail has no padding but the
global reach slack is +0.075 against 0.0088 swell, skull 0.31H against
~0.24H extent, collar sphere is reach+thick+half by construction. The
ear is the tightest: `gather` bounds only the 3 ear points (not the
cross-triangle M±perp vertices the Rig bounding sphere includes), so it
was simulated over earBack/earSpread/ear/head ranges
(`sim_gather_ear.py`): worst margin +0.0134 over true extent
(thickness 0.033 + swell) before the +0.075 reach slack. No padding
change needed.
