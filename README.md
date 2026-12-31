**English** | [繁體中文](README.zh-Hant.md) | [简体中文](README.zh-Hans.md) | [日本語](README.ja.md) | [ไทย](README.th.md) | [한국어](README.ko.md) | [Español](README.es.md)

# Meow Cursor

Turns your mouse pointer into your own cat, on Mac and Windows.

Make your own cat with the colors, markings and body shape you want, or pick one of the 13 built-in cats.

Move the mouse and the cat runs after it. Click, and it reaches out and taps with a paw. A red laser dot replaces the arrow, and wherever the dot is, that is where you click.

**This fork** redraws the Mac cat as a rounder, big-headed chibi cat (plain black by default, thick white sticker outline, ring eyes) and retunes its motion for stub legs. See [FORK.md](FORK.md) for what differs from upstream. There is no fork release download yet — build the Mac app from source below. The Windows version in this repo is still the upstream form.

**Mac:** macOS 14 or later, Apple silicon or Intel · [Build and install](#install-on-mac)

**Windows (upstream form):** 64-bit Windows 11 · [How to install](#install-on-windows)

![A calico stretches on the desktop, presses a button, pushes yarn, purrs with hearts, then sits down and licks a paw](docs/images/readme/hero.gif)

- Paint your own markings. You can also change the colors and body shape, and give each eye its own color.
- Make a cat that looks like your own from photos, then save it as a file to share with friends.
- 14 moves. The cat reacts differently when you click, drag, scroll or change the volume. Leave the mouse alone and it sits down, grooms itself and finally falls asleep.
- It needs no internet connection and asks for no system permissions.
- Supports seven languages: English, Traditional and Simplified Chinese, Japanese, Thai, Korean and Spanish. It uses your system language by default, and you can change it.

## Make your own cat

![Choosing colors in the control panel, painting orange and black markings on a white cat, turning it to paint the other side, and ending up with that cat as the pointer](docs/images/readme/paint/en.gif)

Click Start painting on the Coat page, choose a color and a brush size, and paint right on the cat. You can turn the cat to reach its back and sides, zoom in on details, and undo mistakes.

- **Change the colors**: base, markings, eyes and nose. You can also add a collar and a bell.
- **Adjust the shape**: 4 ready-made shapes, plus 11 settings to make it your own.
- **Share with friends**: send the cat as a file and they get the same one. See [Share your cat](#share-your-cat).

## Moves

**Click and drag**

<table>
<tr>
<td align="center"><img src="docs/images/readme/actions/pawL.gif" width="150" alt="Left paw"><br><b>Left paw</b><br>Left click</td>
<td align="center"><img src="docs/images/readme/actions/pawR.gif" width="150" alt="Right paw"><br><b>Right paw</b><br>Right click</td>
<td align="center"><img src="docs/images/readme/actions/both.gif" width="150" alt="Arms wide"><br><b>Arms wide</b><br>Middle click</td>
<td align="center"><img src="docs/images/readme/actions/drag.gif" width="150" alt="Push yarn"><br><b>Push yarn</b><br>Hold and drag</td>
</tr>
</table>

**Scroll, shake and more**

<table>
<tr>
<td align="center"><img src="docs/images/readme/actions/roll.gif" width="150" alt="Roll up"><br><b>Roll up</b><br>Scroll</td>
<td align="center"><img src="docs/images/readme/actions/meow.gif" width="150" alt="Meow"><br><b>Meow</b><br>Volume keys</td>
<td align="center"><img src="docs/images/readme/actions/purr.gif" width="150" alt="Purr & spin"><br><b>Purr & spin</b><br>Gentle shake</td>
<td align="center"><img src="docs/images/readme/actions/dizzy.gif" width="150" alt="Get dizzy"><br><b>Get dizzy</b><br>Hard shake</td>
<td align="center"><img src="docs/images/readme/actions/load.gif" width="150" alt="Swirly eyes"><br><b>Swirly eyes</b><br>System busy</td>
</tr>
</table>

**Idle**

<table>
<tr>
<td align="center"><img src="docs/images/readme/actions/sit.gif" width="150" alt="Sit"><br><b>Sit</b><br>Stop moving</td>
<td align="center"><img src="docs/images/readme/actions/groom.gif" width="150" alt="Groom"><br><b>Groom</b><br>After a bit</td>
<td align="center"><img src="docs/images/readme/actions/lie.gif" width="150" alt="Lie down"><br><b>Lie down</b><br>A bit longer</td>
<td align="center"><img src="docs/images/readme/actions/sleep.gif" width="150" alt="Sleep"><br><b>Sleep</b><br>Left alone</td>
<td align="center"><img src="docs/images/readme/actions/stretch.gif" width="150" alt="Stretch"><br><b>Stretch</b><br>On waking</td>
</tr>
</table>

The cat walks wherever you move the mouse, and runs when you move fast. Over a button or link, the laser dot grows and gets a ring around it. Over text, you get the normal text cursor back.

The mark at the click point can be a laser dot, a paw print or an arrow, or you can turn it off.

The cat hides while you watch a video in full screen, and comes back when you pause or leave full screen. To keep the cat out of screenshots, turn on Hide cat in screenshots on the Try moves page. While it is on, screen recordings and screen sharing show no pointer either.

## Coats

<table>
<tr>
<td align="center"><img src="docs/images/readme/coats/white.png" height="120" alt="White"><br>White</td>
<td align="center"><img src="docs/images/readme/coats/black.png" height="120" alt="Black"><br>Black</td>
<td align="center"><img src="docs/images/readme/coats/grey.png" height="120" alt="Gray"><br>Gray</td>
<td align="center"><img src="docs/images/readme/coats/tuxedo.png" height="120" alt="Tuxedo"><br>Tuxedo</td>
<td align="center"><img src="docs/images/readme/coats/greywhite.png" height="120" alt="Gray & white"><br>Gray & white</td>
</tr>
<tr>
<td align="center"><img src="docs/images/readme/coats/cow.png" height="120" alt="Cow cat"><br>Cow cat</td>
<td align="center"><img src="docs/images/readme/coats/orange.png" height="120" alt="Orange tabby"><br>Orange tabby</td>
<td align="center"><img src="docs/images/readme/coats/orangewhite.png" height="120" alt="Orange & white"><br>Orange & white</td>
<td align="center"><img src="docs/images/readme/coats/tabby.png" height="120" alt="Brown tabby"><br>Brown tabby</td>
<td align="center"><img src="docs/images/readme/coats/silver.png" height="120" alt="Silver tabby"><br>Silver tabby</td>
</tr>
<tr>
<td align="center"><img src="docs/images/readme/coats/calico.png" height="120" alt="Calico"><br>Calico</td>
<td align="center"><img src="docs/images/readme/coats/tortie.png" height="120" alt="Tortoiseshell"><br>Tortoiseshell</td>
<td align="center"><img src="docs/images/readme/coats/siamese.png" height="120" alt="Siamese"><br>Siamese</td>
</tr>
</table>

There are 13 built-in coats. Use one as it is, or pick the closest and change it. Each patch can be turned on or off.

## Control panel

Open the control panel from the cat face. On a Mac it is in the menu bar; on Windows it is at the right end of the taskbar. The colors of the panel change with the cat you pick.

<table>
<tr>
<td align="center" width="50%"><img src="docs/images/readme/panel/en-actions.jpg" width="410" alt="Try moves"><br><b>Try moves</b><br>Click any move to see it, change the size, and turn effects on or off</td>
<td align="center" width="50%"><img src="docs/images/readme/panel/en-shape.jpg" width="410" alt="Shape"><br><b>Shape</b><br>4 ready-made shapes, plus 11 settings to make it your own</td>
</tr>
<tr>
<td align="center" width="50%"><img src="docs/images/readme/panel/en-coat.jpg" width="410" alt="Coat"><br><b>Coat</b><br>Change colors, paint markings, export to a file</td>
<td align="center" width="50%"><img src="docs/images/readme/panel/en-new.jpg" width="410" alt="Add a cat"><br><b>Add a cat</b><br>Pick a coat and a name, or import a cat from someone else</td>
</tr>
</table>

## Install on Mac

You need macOS 14 or later. This fork has no prebuilt download yet, so build it yourself in about a minute, with Xcode or the Command Line Tools (`xcode-select --install`):

```bash
# in this repo's folder
scripts/build.sh
open "dist/Meow Cursor.app"
```

`scripts/build.sh` builds a universal app (Apple silicon + Intel) and also leaves a shareable zip in `dist/`. Set `MEOW_NATIVE=1` to build only for your own Mac's architecture. To keep the app, drag `dist/Meow Cursor.app` to Applications. If macOS blocks the first launch because the app isn't notarized, go to System Settings → Privacy & Security, scroll down and click Open Anyway. You only do this once.

The first time you open it, your pointer becomes a plain black chibi cat and the app asks you to pick your first cat. To pause, switch cats or quit, click the cat face in the menu bar. Your normal pointer comes back when you quit.

After that, the cat appears every time you log in. If you don't want that, click the cat face in the menu bar and untick Open at Login, or turn it off at the bottom right of the Try moves page.

## Install on Windows

You need 64-bit Windows 11, and nothing else to install. Windows 10 should work too, but nobody has tried it yet.

1. Download `Meow-Cursor-…-Windows-x64.zip` from the [upstream Releases](https://github.com/ang09356684/meow-cursor/releases) (the Windows build is the upstream form, unchanged in this fork), right-click it and choose Extract All.
2. Open the extracted folder and double-click `MeowCursor.exe`.
3. The app has no code signature, so Windows warns you the first time. If it says "Windows protected your PC", click More info, then Run anyway. If it says the publisher could not be verified, click Run.

The first time you open it, your pointer becomes a calico and the app asks you to pick your first cat.

| To do this | Do that |
|---|---|
| Switch cats, change colors or size | Click the cat face at the right end of the taskbar. If you can't see it, click "^" next to it first |
| Pause or quit | Right-click the cat face |
| Stop it from opening when you sign in | Right-click the cat face and untick Start with Windows, or turn it off at the bottom right of the Try moves page |
| Get a missing pointer back | Press Ctrl+Alt+Shift+M to quit the app. Your normal pointer comes back |
| Update | Quit, then replace the old folder with the new one. Your cats and settings are kept |
| Remove | Untick Start with Windows and quit, then delete the folder. Your cats and settings are in `%APPDATA%\MeowCursor` |

While Windows asks whether to allow changes, or while the Start menu is open, you see your normal pointer. The cat comes back when you close it.

You can also build it yourself with the [.NET 10 SDK](https://dotnet.microsoft.com/download/dotnet/10.0):

```powershell
# in this repo's folder; the zip ends up in windows\dist
powershell -ExecutionPolicy Bypass -File windows\package.ps1
```

## Share your cat

1. On the Coat page, click Export… to save the cat as a `.meowcat` file of just a few KB.
2. Send the file to a friend. They drag it into the control panel and get the same cat. On a Mac, double-clicking the file works too. Cats can be shared between Mac and Windows.

The file holds only the cat's name, colors, markings and body shape. It contains no photos.

## Make your own cat from photos

A tool traces the markings from your photos into a first draft. The draft is then corrected against the photos until it looks right.

You need these four angles, with 2 or 3 photos of each. Left and right mean the cat's own left and right, and the markings on the two sides usually differ.

| Angle | How to take it |
|---|---|
| Face, front | Get down to the cat's height, face toward the camera, eyes open |
| Whole left side | Head toward the left of the picture, standing or walking |
| Whole right side | Head toward the right of the picture, standing or walking |
| Above and behind | Cat facing away, shot downward, from both ears to the back. This one is missed most often, and without it the nape comes out wrong |

The easiest way is to open [Claude Code](https://claude.com/claude-code) in this folder and say "add a new cat from the photos in this folder". The included `new-cat` skill checks the photos, makes the draft, corrects it and asks you to confirm.

The tool itself handles your photos only on your Mac. With Claude Code, Claude has to look at the photos, so they are sent to Claude.

You can also run the commands yourself:

```bash
swift build -c release
.build/release/CatCursor --new-cat mimi --name Mimi --photos ~/Pictures/mimi --out preview/mimi
# compare the images in preview/mimi/mimi-check/, edit preview/mimi/mimi.json, then export
.build/release/CatCursor --cats preview/mimi --export-cats ~/Desktop
```

Double-click `Mimi.meowcat` on your desktop to add it to the app. The full guide is [docs/03_new_cat.md](docs/03_new_cat.md) (in Chinese).

## Development

The Mac version is written in Swift with AppKit, SwiftUI and Metal, with no third-party packages. The Windows version is in `windows/` and is written in C# with WPF and Direct3D. The cat isn't a set of images: a skeleton and a shader draw it live, so it can face any direction.

![Skeleton](docs/images/skeleton.png)

The docs are in Traditional Chinese.

| Topic | File |
|---|---|
| Overview and list of docs | [docs/01_flow.md](docs/01_flow.md) |
| Architecture and marking coordinates | [docs/02_architecture.md](docs/02_architecture.md) |
| Skeleton and moves | [docs/04_rig.md](docs/04_rig.md), [docs/07_motion.md](docs/07_motion.md) |
| Translations and adding a language | [docs/10_languages.md](docs/10_languages.md) |
| Windows version | [docs/09_mac_windows.md](docs/09_mac_windows.md) |

```bash
scripts/check.sh            # motion and rendering checks (chibi std max min)
scripts/check/panel.sh     # control panel checks
scripts/readme.sh          # redo the pictures on this page (needs ffmpeg)
```

## Credits

Inspired by [Cat cursor](https://x.com/bitan_builds/status/2136065279038029899) by Bitan Paul ([@bitan_builds](https://x.com/bitan_builds)). The cat and the app were built from scratch.

## License

[MIT](LICENSE). Free to use, change and share, as long as you keep the license notice.
