# Fork notes

Fork of [ang09356684/meow-cursor](https://github.com/ang09356684/meow-cursor)
(MIT), macOS only. One fixed black chibi cat; all artwork, rig
parameters, and shader code drawn from scratch.

## What this fork is

- **Form:** big round head (variant C: wider skull, short muzzle),
  large amber ring eyes on a blank face, short wide rounded-cone
  ears, fat body, stub legs (0.62), thick tail, white sticker
  outline. Proportions in `Physique.chibi`; see
  `docs/fork-chibi-spec.md`.
- **Motion realism:** perception delay, fixed speed caps per mode,
  acceleration/brake/jerk limits, yaw-rate limits, grounded
  step-turns, gaze with slower head tracking, phased wake-up
  (lift, stretch, tentative ramp), forward scroll roll, phased
  dose-scaled dizzy recovery. Measurements in
  `docs/fork-motion-realism.md`.
- **Performance:** bounding-sphere culling in the shader distance
  field; solid-colour material (no coat texture).

## Removed in the 2027-01-02 cleanup

Deliberately deleted, not deprecated:

- Coat painting/colouring editor, coat templates and patterns,
  custom colours, shape/physique sliders and presets
- Photo cats (PhotoCoat) and the `.meowcat` import/export format
- Collar and bell accessories
- Cat library/picker; there is exactly one cat
- Windows port (`windows/`) and its workflow
- README and UI languages other than English and Vietnamese
  (app UI: `locales/en.lproj`, `locales/vi.lproj`)
- Old docs, panel/coat/paint screenshots, golden/panel/perf
  harnesses tied to the removed features

Settings are now: size, click marker, effects, rest behaviour,
capture hiding, launch at login, language, pause.

## Status

No signed release yet; build from source (README). Developed on
Linux, so compile and behaviour are verified by macOS CI
(universal build + `scripts/check.sh chibi`); form, feel, and
CPU/battery still need a real-Mac check. App icon regenerates
from the black cat via `scripts/icon.sh` on a Mac; README stills
in `docs/images/` come from the current head-C render.
