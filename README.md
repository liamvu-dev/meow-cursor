**English** | [Tiếng Việt](README.vi.md)

# Meow Cursor

A small black cat lives at your Mac pointer. It chases the cursor
with its own speed limit, swats at clicks, grips a ball of yarn
while you drag, rolls forward when you scroll, purrs when you shake
the mouse gently, gets dizzy when you circle it too long, and
sits, grooms, lies down, and sleeps when you stop moving. Waking
up takes time: head lift, stretch, then tentative first steps.

![The cat, front view](docs/images/hero.png)
![The cat, three-quarter view](docs/images/three-quarter.png)
![The cat, side view](docs/images/side.png)

| Scroll: roll forward | Circle too long: dizzy |
| --- | --- |
| ![Rolling forward](docs/images/roll.gif) | ![Dizzy recovery](docs/images/dizzy.gif) |

This fork of [ang09356684/meow-cursor](https://github.com/ang09356684/meow-cursor)
(MIT) redraws the cat as one fixed black chibi form — big round
head, large amber ring eyes, short rounded-cone ears, fat body,
stub legs, thick tail, white sticker outline — and retunes all
motion for realistic delay, acceleration, braking, turning, and
wake-up timing. Customization (coat painting, templates, photo
cats, shape sliders, collars, import/export) and the Windows port
were removed on purpose: one cat, done well. See [FORK.md](FORK.md).

## Requirements

- macOS 14 or later, Apple Silicon or Intel (universal build)
- To build: Xcode command-line tools (`xcode-select --install`)

## Install

There is no signed release download yet. Build from source:

```bash
git clone https://github.com/liamvu-dev/meow-cursor.git
cd meow-cursor
scripts/build.sh
cp -R "dist/Meow Cursor.app" /Applications/
open "/Applications/Meow Cursor.app"
```

The app is ad-hoc signed, not notarized. If macOS blocks the first
launch, right-click the app and choose **Open**, or allow it under
**System Settings > Privacy & Security**. Moving it to
`/Applications` is required for launch-at-login to stick.

## What the cat does

| You | Cat |
| --- | --- |
| Move | Walks, then bounds after the pointer; eyes track it, head turns slower |
| Move fast | Chases at its own capped speed, arcs through turns, brakes to a stop |
| Click | Swats the click point with the nearer paw |
| Hold and drag | Grips a yarn ball at the pointer and pushes along |
| Scroll | Rolls forward over its head; far from the pointer, rolls toward it |
| Shake gently | Purrs and spins |
| Circle repeatedly | Gets dizzy, staggers, recovers slowly |
| Volume keys | Meows |
| System busy cursor | Swirly eyes |
| Stop moving | Sits (4 s), grooms (9 s), lies down (16 s), sleeps (25 s) |
| Move again | Wakes with a head lift and stretch before chasing |

The cat settles at a fixed distance from a resting pointer and
stays still there; it does not cover the click point.

## Settings

Open the app again (or relaunch it) to show the settings window:

- Cat size (50%–200%)
- Click marker: laser dot, paw, system arrow, or none
- Effects on/off; rest behaviour on/off
- Hide from screenshots, recordings, and screen sharing
- Launch at login
- Interface language: English or Vietnamese (or follow the system)
- Preview buttons for each move, pause/resume, quit

## Privacy and permissions

Everything runs locally. No network access, no analytics, no
account. The app reads pointer position, buttons, scroll, and
volume-key changes only to animate the cat; it does not record
keystrokes or screen content. Settings live in the app's
UserDefaults. The cat hides itself over full-screen video and
remote-control sessions, and returns the normal pointer over text
fields where precision matters.

## Development

```bash
swift build -c release        # build the executable
scripts/build.sh              # universal .app + zip in dist/
scripts/check.sh chibi        # headless behaviour harness
scripts/icon.sh               # regenerate assets/AppIcon.icns
scripts/readme.sh             # regenerate docs/images stills
.build/release/CatCursor --preview /tmp/preview   # pose sheets
.build/release/CatCursor --sim /tmp/sim           # scripted motion sheet
```

CI (`.github/workflows/macos.yml`) builds the universal release
binary and runs the behaviour harness on every push to `main`.
Known harness failure: paw-touch after a fast flick — the speed
cap and turn time mean the paw cannot always reach the click
point in time. That is the deliberate realism trade-off.

Design notes: [docs/fork-chibi-spec.md](docs/fork-chibi-spec.md)
(form) and [docs/fork-motion-realism.md](docs/fork-motion-realism.md)
(motion timing and measurements).

## License

MIT, see [LICENSE](LICENSE). Upstream:
[ang09356684/meow-cursor](https://github.com/ang09356684/meow-cursor).
All artwork, rig parameters, and shader code in this fork were
drawn from scratch; no third-party cat artwork is included.
