# Fork notes

This fork redraws the Mac cat rig and shader toward a rounder,
big-headed, big-eyed chibi style with lively cursor animations:
walk/run/bound chasing, paw swats on click, both front paws holding
on while dragging, rolling on scroll, meowing on volume change,
purr/spin on a gentle shake, dizzy tumbles on a hard shake, and
sit/nap/wake when idle.

The proportions and motion feel are inspired by the original Cat
Cursor style. All artwork, rig parameters, and shader code in this
fork are drawn from scratch; no third-party cat artwork or animation
assets are copied here.

Upstream: https://github.com/ang09356684/meow-cursor (MIT)

## What differs from upstream (Mac)

- **Form:** templates carry a chibi home physique (head 1.38, eye
  1.50, length 0.64, girth 1.86, leg 0.50, legThick 2.0, tailThick
  1.75; see `docs/fork-chibi-spec.md`). The skull is rounder with
  fat cheeks and a short muzzle, ears are short rounded cones
  (smooth silhouette, matched pair at 3/4), eyes are plain amber rings on an
  otherwise empty face (no nose/mouth, no pink inner ear), and the
  desktop sticker outline is thicker (ink 0.6pt, white border
  2.6pt). The first-run starter cat is plain black (`#17171B`, eyes
  `#F5B83D`) instead of calico. Shape presets (kitten/chubby/legs/
  tail) are rebased on the chibi home so they still mean what their
  names say.
- **Motion retuned for stub legs:** walk stride/lift scale with
  `sqrt(leg)` plus a waddle roll, run keeps its stride but bounds
  with more arch/lift, free-raised paws (both/groom/stretch/dizzy)
  pull in toward the chest, and hind paws step under the body when
  a front paw reaches high. Paws pinned to the click point are
  unchanged, and physique leg ≥ 1 keeps upstream motion exactly.
- **Click clearance:** `Brain.room` measures ear clearance from the
  fork ear tips, so the ears no longer nearly touch the click
  point when the cat faces away.
- **Effects:** hearts/Zzz/loading dots spawn above the real ear
  tips (`Rig.earTop`, including the cone tip radius).
- **Paint panel:** the paint hit-test SDF (`CoatSkin`) matches the
  new skull/ears, and the front face of the ear is paintable again.
  Eye rings get a thin ink edge so they still read on light fur
  (orange/tortie/calico), without changing the black starter.
- **Performance:** bounding-sphere culling for ears, tail, and legs
  in the shader's distance field and material pass, plus fewer
  per-frame allocations in the renderer. Results are designed to be
  pixel-identical; savings are estimated from simulation, not yet
  measured on a real Mac.
- **Build:** `scripts/build.sh` builds a universal app (arm64 +
  x86_64) by default and verifies both slices with `lipo`;
  `MEOW_NATIVE=1` restores the native-only build.
  `scripts/icon.sh` regenerates the app icon deterministically from
  the black + calico templates. `scripts/check.sh` tests the chibi
  physique by default alongside std/max/min, and exits nonzero on
  unknown failures. A macOS GitHub Actions workflow
  (`.github/workflows/macos.yml`) builds the universal release binary
  and runs `scripts/check.sh chibi` on every push to `main` /
  `chibi-rig` (the harness step is non-gating until its first green
  run proves headless Metal works on the runner).

## Compatibility

- The `.meowcat` file format is unchanged (format 1): markings use
  per-part UVs, so the new form does not break saved or shared cats.
  Slider ranges were widened to hold the chibi values; values from
  older files clamp on decode. Cats saved before the fork keep the
  physique they already have — only templates and the starter use
  the chibi home.
- Cats made from photos (PhotoCoat) still get the all-1 physique
  and the old skull/ear surface in `PhotoCoatSurface.swift`; that
  path is frozen for now.
- The Windows version in `windows/` is unchanged upstream form.
- README pictures and the app icon still show the upstream form
  until `scripts/readme.sh` / `scripts/icon.sh` are run on a Mac.
  All seven READMEs describe the fork; the translations have not had
  a native-speaker review.

## Status

There is no fork release download yet; build from source (see
README, "Install on Mac"). The fork is developed on a Linux machine
that cannot build the macOS app, so form, feel, and CPU/battery
still need verification on a real Mac (`scripts/check.sh chibi`,
`scripts/build.sh`, `scripts/icon.sh`, `scripts/readme.sh`).
