[English](README.md) | [繁體中文](README.zh-Hant.md) | **简体中文** | [日本語](README.ja.md) | [ไทย](README.th.md) | [한국어](README.ko.md) | [Español](README.es.md)

# Meow Cursor

把鼠标指针换成自己的猫，支持 Mac 和 Windows。

可以制作自己的猫，毛色、花纹和体型都能调整；也内置 13 种猫，选了就能用。

你移动鼠标，猫就跟着跑；你点一下，它就伸手拍一下。原来的箭头会变成红色激光点，激光点在哪里，就会点到哪里。

**这个 fork** 把 Mac 版的猫重画成圆滚滚、大头的 chibi 猫（默认纯黑、粗白贴纸边、圆环眼），动作也照短腿重新调过。与上游的差异见 [FORK.md](FORK.md)。这个 fork 目前还没有 release 下载，请照下面从源码编译 Mac 版。repo 里的 Windows 版仍是上游原形。

**Mac：**需要 macOS 14 以上，Apple 芯片或 Intel 都可以 · [安装步骤](#安装-mac-版)

**Windows（上游原形）：**需要 64 位的 Windows 11 · [安装步骤](#安装-windows-版)

![三花猫在桌面上伸懒腰、按按钮、推毛线球、冒爱心，最后坐下来舔爪子](docs/images/readme/hero.gif)

- 花纹可以自己画，颜色和体型也能改，左右眼可以不同色。
- 可以照着照片做出自己家的猫，再存成文件分享给朋友。
- 一共有 14 种动作。点击、拖动、滚动、调音量时，猫的反应都不一样；放着不动，它会坐下、舔毛，最后睡着。
- 不需要联网，也不会要求任何系统权限。
- 支持七种语言：简体中文、繁体中文、英文、日文、泰文、韩文、西班牙文。默认跟系统相同，也可以自己切换。

## 做出自己的猫

![在控制面板选颜色，直接在白猫身上画出橘色和黑色的花纹，转到另一面继续画，画好后指针就是这只猫](docs/images/readme/paint/zh-Hans.gif)

在“调整毛色”页按“开始画”，选颜色和笔的粗细，就能直接在猫身上画。猫可以转到背面和侧面，也可以拉近画细节，画错了能撤销。

- **改颜色**：底色、斑纹、眼睛和鼻子都能改，也可以戴上项圈、加铃铛。
- **调体型**：有 4 种现成体型，加上 11 种个性化设置。
- **分享给朋友**：存成文件传过去，对方就有一样的猫，看[分享你的猫](#分享你的猫)。

## 动作

**点击和拖动**

<table>
<tr>
<td align="center"><img src="docs/images/readme/actions/pawL.gif" width="150" alt="左手拍"><br><b>左手拍</b><br>左键</td>
<td align="center"><img src="docs/images/readme/actions/pawR.gif" width="150" alt="右手拍"><br><b>右手拍</b><br>右键</td>
<td align="center"><img src="docs/images/readme/actions/both.gif" width="150" alt="张开双手"><br><b>张开双手</b><br>中键</td>
<td align="center"><img src="docs/images/readme/actions/drag.gif" width="150" alt="推毛线球"><br><b>推毛线球</b><br>按住拖动</td>
</tr>
</table>

**滚动、晃动和其他**

<table>
<tr>
<td align="center"><img src="docs/images/readme/actions/roll.gif" width="150" alt="滚成球"><br><b>滚成球</b><br>滚轮</td>
<td align="center"><img src="docs/images/readme/actions/meow.gif" width="150" alt="喵一声"><br><b>喵一声</b><br>调音量</td>
<td align="center"><img src="docs/images/readme/actions/purr.gif" width="150" alt="呼噜转圈"><br><b>呼噜转圈</b><br>轻轻晃</td>
<td align="center"><img src="docs/images/readme/actions/dizzy.gif" width="150" alt="转晕倒下"><br><b>转晕倒下</b><br>用力晃</td>
<td align="center"><img src="docs/images/readme/actions/load.gif" width="150" alt="眼睛转圈"><br><b>眼睛转圈</b><br>系统忙碌</td>
</tr>
</table>

**放着不动**

<table>
<tr>
<td align="center"><img src="docs/images/readme/actions/sit.gif" width="150" alt="坐下"><br><b>坐下</b><br>停下来</td>
<td align="center"><img src="docs/images/readme/actions/groom.gif" width="150" alt="舔毛"><br><b>舔毛</b><br>坐一会儿</td>
<td align="center"><img src="docs/images/readme/actions/lie.gif" width="150" alt="趴下"><br><b>趴下</b><br>再久一点</td>
<td align="center"><img src="docs/images/readme/actions/sleep.gif" width="150" alt="睡着"><br><b>睡着</b><br>放着不管</td>
<td align="center"><img src="docs/images/readme/actions/stretch.gif" width="150" alt="伸懒腰"><br><b>伸懒腰</b><br>睡醒时</td>
</tr>
</table>

鼠标往哪里移，猫就往哪里走，移得快就会用跑的。滑到按钮或链接上，激光点会变大，外面多一个圈；滑到文字上，会换回平常的文字光标。

点击位置的标记可以选激光点、肉垫或箭头，也可以不显示。

全屏看视频时，猫会自动收起来，暂停或退出全屏就会回来。截图不想拍到猫，可以在“试试动作”页打开“截图时不拍到猫”；打开后，录屏和共享屏幕也看不到指针。

## 毛色

<table>
<tr>
<td align="center"><img src="docs/images/readme/coats/white.png" height="120" alt="白猫"><br>白猫</td>
<td align="center"><img src="docs/images/readme/coats/black.png" height="120" alt="黑猫"><br>黑猫</td>
<td align="center"><img src="docs/images/readme/coats/grey.png" height="120" alt="灰猫"><br>灰猫</td>
<td align="center"><img src="docs/images/readme/coats/tuxedo.png" height="120" alt="礼服猫"><br>礼服猫</td>
<td align="center"><img src="docs/images/readme/coats/greywhite.png" height="120" alt="灰白猫"><br>灰白猫</td>
</tr>
<tr>
<td align="center"><img src="docs/images/readme/coats/cow.png" height="120" alt="奶牛猫"><br>奶牛猫</td>
<td align="center"><img src="docs/images/readme/coats/orange.png" height="120" alt="橘猫"><br>橘猫</td>
<td align="center"><img src="docs/images/readme/coats/orangewhite.png" height="120" alt="橘白猫"><br>橘白猫</td>
<td align="center"><img src="docs/images/readme/coats/tabby.png" height="120" alt="虎斑猫"><br>虎斑猫</td>
<td align="center"><img src="docs/images/readme/coats/silver.png" height="120" alt="银虎斑"><br>银虎斑</td>
</tr>
<tr>
<td align="center"><img src="docs/images/readme/coats/calico.png" height="120" alt="三花猫"><br>三花猫</td>
<td align="center"><img src="docs/images/readme/coats/tortie.png" height="120" alt="玳瑁猫"><br>玳瑁猫</td>
<td align="center"><img src="docs/images/readme/coats/siamese.png" height="120" alt="暹罗猫"><br>暹罗猫</td>
</tr>
</table>

内置 13 种毛色，可以直接用，也可以选一只最接近的再改。每一块斑都能单独打开或关掉。

## 控制面板

从猫脸打开控制面板：Mac 的猫脸在屏幕上方的菜单栏，Windows 的在任务栏右边。面板的颜色会跟着你选的猫改变。

<table>
<tr>
<td align="center" width="50%"><img src="docs/images/readme/panel/zh-Hans-actions.jpg" width="410" alt="试试动作"><br><b>试试动作</b><br>点一下就能看每个动作，也可以调整大小、开关特效</td>
<td align="center" width="50%"><img src="docs/images/readme/panel/zh-Hans-shape.jpg" width="410" alt="调整体型"><br><b>调整体型</b><br>4 种现成体型，加上 11 种个性化设置</td>
</tr>
<tr>
<td align="center" width="50%"><img src="docs/images/readme/panel/zh-Hans-coat.jpg" width="410" alt="调整毛色"><br><b>调整毛色</b><br>改颜色、画花纹、导出成文件</td>
<td align="center" width="50%"><img src="docs/images/readme/panel/zh-Hans-new.jpg" width="410" alt="添加猫咪"><br><b>添加猫咪</b><br>选毛色、取名字，或导入别人给的猫</td>
</tr>
</table>

## 安装 Mac 版

需要 macOS 14 以上。这个 fork 目前还没有预先编译好的下载，请自己编译，大约一分钟，需要 Xcode 或 Command Line Tools（`xcode-select --install`）：

```bash
# 在这个 repo 的文件夹里
scripts/build.sh
open "dist/Meow Cursor.app"
```

`scripts/build.sh` 会编译 universal app（Apple 芯片 + Intel），并在 `dist/` 留一份可以分享的 zip。只想编译自己 Mac 的架构，设 `MEOW_NATIVE=1`。想保留 app，把 `dist/Meow Cursor.app` 拖进“应用程序”。如果 macOS 第一次因为没有公证而挡下来，到“系统设置 → 隐私与安全性”，往下滚动，按“仍要打开”。这个步骤只要做一次。

第一次打开时，指针会变成一只纯黑的 chibi 猫，并请你选第一只猫。想暂停、换猫或退出，点菜单栏的猫脸就可以。退出后，原来的指针就会回来。

之后每次登录，猫都会自动出现。不需要的话，从菜单栏的猫脸取消“开机自动启动”，或到控制面板“试试动作”页的右下角关掉。

## 安装 Windows 版

需要 64 位的 Windows 11，不用另外安装其他东西。Windows 10 应该也能用，但还没有人试过。

1. 到 [上游 Releases](https://github.com/ang09356684/meow-cursor/releases) 下载 `Meow-Cursor-…-Windows-x64.zip`（Windows 版是上游原形，这个 fork 没有改），在文件上按右键，选“全部解压缩”。
2. 打开解压后的文件夹，双击 `MeowCursor.exe`。
3. 它没有数字签名，所以第一次会弹出警告。看到“Windows 已保护你的电脑”，按“更多信息”，再按“仍要运行”；看到“无法验证发布者”，按“运行”。

第一次打开时，指针会变成一只三花猫，并请你选第一只猫。

| 想做的事 | 怎么做 |
|---|---|
| 换猫、改颜色、改大小 | 按任务栏右边的猫脸。没看到的话，先按旁边的“^” |
| 暂停或退出 | 在猫脸上按右键 |
| 不要开机自动启动 | 在猫脸上按右键，取消“开机自动启动”；控制面板“试试动作”页的右下角也能关 |
| 指针不见了 | 按 Ctrl+Alt+Shift+M 退出程序，原来的指针就会回来 |
| 更新 | 先退出，再用新的文件夹换掉旧的。猫和设置都会留着 |
| 移除 | 先取消“开机自动启动”并退出，再删掉文件夹。猫和设置存在 `%APPDATA%\MeowCursor` |

系统询问“要允许变更吗”，或打开开始菜单时，会暂时换回原来的指针，关掉后猫就会回来。

也可以自己编译，需要 [.NET 10 SDK](https://dotnet.microsoft.com/download/dotnet/10.0)：

```powershell
# 在这个 repo 的文件夹里，zip 会在 windows\dist
powershell -ExecutionPolicy Bypass -File windows\package.ps1
```

## 分享你的猫

1. 到“调整毛色”页按“导出…”，猫会存成一个只有几 KB 的 `.meowcat` 文件。
2. 把文件发给朋友，对方拖进控制面板，就会有一只一样的猫。在 Mac 上也可以直接双击。Mac 和 Windows 可以互传。

文件里只有猫的名字、颜色、花纹和体型，没有照片。

## 用照片做自己的猫

工具会照着照片描出花纹，先做一份初稿，再对照照片修到像。

需要下面四个角度，每个角度准备 2 到 3 张。这里的左右是猫自己的左右，两边的花纹通常不一样。

| 角度 | 怎么拍 |
|---|---|
| 正面脸 | 蹲到跟猫一样高，让它正对镜头、张开眼睛 |
| 左侧全身 | 猫头朝画面左边，站着或走路 |
| 右侧全身 | 猫头朝画面右边，站着或走路 |
| 后上方 | 从猫的背后往下拍，耳朵到背都要拍到。这张最常漏拍，少了它后颈就会画错 |

最简单的做法，是在这个文件夹打开 [Claude Code](https://claude.com/claude-code)，跟它说“用这个文件夹的照片添加一只猫”。内置的 `new-cat` skill 会检查照片、做出初稿、对照着修，最后请你确认。

工具本身只在你的电脑上处理照片。用 Claude Code 时，它需要看照片，所以照片会发给 Claude。

也可以自己运行命令：

```bash
swift build -c release
.build/release/CatCursor --new-cat mimi --name 咪咪 --photos ~/Pictures/mimi --out preview/mimi
# 看 preview/mimi/mimi-check/ 的对照图，修改 preview/mimi/mimi.json，满意后导出
.build/release/CatCursor --cats preview/mimi --export-cats ~/Desktop
```

做好后双击桌面上的 `咪咪.meowcat`，就会加进 app。完整说明在 [docs/03_new_cat.md](docs/03_new_cat.md)。

## 开发

Mac 版用 Swift、AppKit、SwiftUI 和 Metal 写成，没有用第三方库。Windows 版在 `windows/`，用 C#、WPF 和 Direct3D 写成。猫不是一张张图片，而是用骨架和 shader 实时画出来的，所以可以转到任何角度。

![骨架](docs/images/skeleton.png)

| 想知道 | 看这里 |
|---|---|
| 整体流程和文件目录 | [docs/01_flow.md](docs/01_flow.md) |
| 架构和花纹坐标 | [docs/02_architecture.md](docs/02_architecture.md) |
| 骨架和动作怎么做 | [docs/04_rig.md](docs/04_rig.md)、[docs/07_motion.md](docs/07_motion.md) |
| 翻译和加新语言 | [docs/10_languages.md](docs/10_languages.md) |
| Windows 版 | [docs/09_mac_windows.md](docs/09_mac_windows.md) |

```bash
scripts/check.sh       # 动作和画面检查 (chibi std max min)
scripts/check/panel.sh     # 控制面板检查
scripts/readme.sh          # 重做这一页的图（需要 ffmpeg）
```

## 出处

点子受 Bitan Paul（[@bitan_builds](https://x.com/bitan_builds)）的 [Cat cursor](https://x.com/bitan_builds/status/2136065279038029899) 启发，猫和程序都是重新做的。

## 许可

[MIT](LICENSE)。可以自由使用、修改和分发，只要保留许可声明。
