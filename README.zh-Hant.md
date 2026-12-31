[English](README.md) | **繁體中文** | [简体中文](README.zh-Hans.md) | [日本語](README.ja.md) | [ไทย](README.th.md) | [한국어](README.ko.md) | [Español](README.es.md)

# Meow Cursor

把滑鼠指標換成自己的貓，支援 Mac 和 Windows。

可以製作自己的貓，毛色、花紋和體型都能調整；也內建 13 種貓，選了就能用。

你移動滑鼠，貓就跟著跑；你點一下，牠就伸手拍一下。原本的箭頭會變成紅色雷射點，雷射點在哪裡，就會點到哪裡。

**這個 fork** 把 Mac 版的貓重畫成圓滾滾、大頭的 chibi 貓（預設純黑、粗白貼紙邊、圓環眼），動作也照短腿重新調過。與上游的差異見 [FORK.md](FORK.md)。這個 fork 目前還沒有 release 下載，請照下面從原始碼編譯 Mac 版。repo 裡的 Windows 版仍是上游原形。

**Mac：**需要 macOS 14 以上，Apple 晶片或 Intel 都可以 · [安裝步驟](#安裝-mac-版)

**Windows（上游原形）：**需要 64 位元的 Windows 11 · [安裝步驟](#安裝-windows-版)

![三花貓在桌面上伸懶腰、按按鈕、推毛線球、冒愛心，最後坐下來舔手](docs/images/readme/hero.gif)

- 花紋可以自己畫，顏色和體型也能改，左右眼可以不同色。
- 可以照著照片做出自己家的貓，再存成檔案分享給朋友。
- 一共有 14 種動作。點擊、拖曳、捲動、調音量時，貓的反應都不一樣；放著不動，牠會坐下、理毛，最後睡著。
- 不需要連網路，也不會要求任何系統權限。
- 支援七種語言：繁體中文、簡體中文、英文、日文、泰文、韓文、西班牙文。預設跟系統相同，也可以自己切換。

## 做出自己的貓

![在控制面板選顏色，直接在白貓身上畫出橘色和黑色的花紋，轉到另一面繼續畫，畫好後指標就是這隻貓](docs/images/readme/paint/zh-Hant.gif)

在「調整毛色」頁按「開始畫」，選顏色和筆的粗細，就能直接在貓身上畫。貓可以轉到背面和側面，也可以拉近畫細節，畫錯了能復原。

- **改顏色**：底色、斑紋、眼睛和鼻子都能改，也可以戴上項圈、加鈴鐺。
- **調體型**：有 4 種現成體型，加上 11 種個人化設定。
- **分享給朋友**：存成檔案傳過去，對方就有一樣的貓，看[分享你的貓](#分享你的貓)。

## 動作

**點擊和拖曳**

<table>
<tr>
<td align="center"><img src="docs/images/readme/actions/pawL.gif" width="150" alt="左手拍"><br><b>左手拍</b><br>左鍵</td>
<td align="center"><img src="docs/images/readme/actions/pawR.gif" width="150" alt="右手拍"><br><b>右手拍</b><br>右鍵</td>
<td align="center"><img src="docs/images/readme/actions/both.gif" width="150" alt="張開雙手"><br><b>張開雙手</b><br>中鍵</td>
<td align="center"><img src="docs/images/readme/actions/drag.gif" width="150" alt="推毛線球"><br><b>推毛線球</b><br>按住拖曳</td>
</tr>
</table>

**捲動、晃動和其他**

<table>
<tr>
<td align="center"><img src="docs/images/readme/actions/roll.gif" width="150" alt="滾成球"><br><b>滾成球</b><br>滾輪</td>
<td align="center"><img src="docs/images/readme/actions/meow.gif" width="150" alt="喵一聲"><br><b>喵一聲</b><br>調音量</td>
<td align="center"><img src="docs/images/readme/actions/purr.gif" width="150" alt="呼嚕轉圈"><br><b>呼嚕轉圈</b><br>輕輕晃</td>
<td align="center"><img src="docs/images/readme/actions/dizzy.gif" width="150" alt="轉暈倒下"><br><b>轉暈倒下</b><br>用力晃</td>
<td align="center"><img src="docs/images/readme/actions/load.gif" width="150" alt="眼睛轉圈"><br><b>眼睛轉圈</b><br>系統忙碌</td>
</tr>
</table>

**放著不動**

<table>
<tr>
<td align="center"><img src="docs/images/readme/actions/sit.gif" width="150" alt="坐下"><br><b>坐下</b><br>停下來</td>
<td align="center"><img src="docs/images/readme/actions/groom.gif" width="150" alt="理毛"><br><b>理毛</b><br>坐一會兒</td>
<td align="center"><img src="docs/images/readme/actions/lie.gif" width="150" alt="趴下"><br><b>趴下</b><br>再久一點</td>
<td align="center"><img src="docs/images/readme/actions/sleep.gif" width="150" alt="睡著"><br><b>睡著</b><br>放著不管</td>
<td align="center"><img src="docs/images/readme/actions/stretch.gif" width="150" alt="伸懶腰"><br><b>伸懶腰</b><br>睡醒時</td>
</tr>
</table>

滑鼠往哪裡移，貓就往哪裡走，移得快就會用跑的。滑到按鈕或連結上，雷射點會變大，外面多一個圈；滑到文字上，會換回平常的文字游標。

點擊位置的記號可以選雷射點、肉球或箭頭，也可以不顯示。

全螢幕看影片時，貓會自動收起來，暫停或離開全螢幕就會回來。截圖不想拍到貓，可以在「試試動作」頁打開「截圖時不拍到貓」；打開後，錄影和分享畫面也看不到指標。

## 毛色

<table>
<tr>
<td align="center"><img src="docs/images/readme/coats/white.png" height="120" alt="白貓"><br>白貓</td>
<td align="center"><img src="docs/images/readme/coats/black.png" height="120" alt="黑貓"><br>黑貓</td>
<td align="center"><img src="docs/images/readme/coats/grey.png" height="120" alt="灰貓"><br>灰貓</td>
<td align="center"><img src="docs/images/readme/coats/tuxedo.png" height="120" alt="賓士貓"><br>賓士貓</td>
<td align="center"><img src="docs/images/readme/coats/greywhite.png" height="120" alt="灰白貓"><br>灰白貓</td>
</tr>
<tr>
<td align="center"><img src="docs/images/readme/coats/cow.png" height="120" alt="乳牛貓"><br>乳牛貓</td>
<td align="center"><img src="docs/images/readme/coats/orange.png" height="120" alt="橘貓"><br>橘貓</td>
<td align="center"><img src="docs/images/readme/coats/orangewhite.png" height="120" alt="橘白貓"><br>橘白貓</td>
<td align="center"><img src="docs/images/readme/coats/tabby.png" height="120" alt="虎斑貓"><br>虎斑貓</td>
<td align="center"><img src="docs/images/readme/coats/silver.png" height="120" alt="銀虎斑"><br>銀虎斑</td>
</tr>
<tr>
<td align="center"><img src="docs/images/readme/coats/calico.png" height="120" alt="三花貓"><br>三花貓</td>
<td align="center"><img src="docs/images/readme/coats/tortie.png" height="120" alt="玳瑁貓"><br>玳瑁貓</td>
<td align="center"><img src="docs/images/readme/coats/siamese.png" height="120" alt="暹羅貓"><br>暹羅貓</td>
</tr>
</table>

內建 13 種毛色，可以直接用，也可以選一隻最接近的再改。每一塊斑都能單獨打開或關掉。

## 控制面板

從貓臉打開控制面板：Mac 的貓臉在螢幕上方的選單列，Windows 的在工作列右邊。面板的顏色會跟著你選的貓改變。

<table>
<tr>
<td align="center" width="50%"><img src="docs/images/readme/panel/zh-Hant-actions.jpg" width="410" alt="試試動作"><br><b>試試動作</b><br>點一下就能看每個動作，也可以調整大小、開關特效</td>
<td align="center" width="50%"><img src="docs/images/readme/panel/zh-Hant-shape.jpg" width="410" alt="調整體型"><br><b>調整體型</b><br>4 種現成體型，加上 11 種個人化設定</td>
</tr>
<tr>
<td align="center" width="50%"><img src="docs/images/readme/panel/zh-Hant-coat.jpg" width="410" alt="調整毛色"><br><b>調整毛色</b><br>改顏色、畫花紋、匯出成檔案</td>
<td align="center" width="50%"><img src="docs/images/readme/panel/zh-Hant-new.jpg" width="410" alt="新增貓咪"><br><b>新增貓咪</b><br>選毛色、取名字，或匯入別人給的貓</td>
</tr>
</table>

## 安裝 Mac 版

需要 macOS 14 以上。這個 fork 目前還沒有預先編譯好的下載，請自己編譯，大約一分鐘，需要 Xcode 或 Command Line Tools（`xcode-select --install`）：

```bash
# 在這個 repo 的資料夾裡
scripts/build.sh
open "dist/Meow Cursor.app"
```

`scripts/build.sh` 會編譯 universal app（Apple 晶片 + Intel），並在 `dist/` 留一份可以分享的 zip。只想編譯自己 Mac 的架構，設 `MEOW_NATIVE=1`。想保留 app，把 `dist/Meow Cursor.app` 拖進「應用程式」。如果 macOS 第一次因為沒有公證而擋下來，到「系統設定 → 隱私權與安全性」，往下捲，按「強制打開」。這個步驟只要做一次。

第一次打開時，指標會變成一隻純黑的 chibi 貓，並請你選第一隻貓。想暫停、換貓或結束，點選單列的貓臉就可以。結束後，原本的指標就會回來。

之後每次登入，貓都會自動出現。不需要的話，從選單列的貓臉取消「開機自動啟動」，或到控制面板「試試動作」頁的右下角關掉。

## 安裝 Windows 版

需要 64 位元的 Windows 11，不用另外安裝其他東西。Windows 10 應該也能用，但還沒有人試過。

1. 到 [上游 Releases](https://github.com/ang09356684/meow-cursor/releases) 下載 `Meow-Cursor-…-Windows-x64.zip`（Windows 版是上游原形，這個 fork 沒有改），在檔案上按右鍵，選「解壓縮全部」。
2. 打開解壓縮後的資料夾，連按兩下 `MeowCursor.exe`。
3. 它沒有數位簽章，所以第一次會跳出警告。看到「Windows 已保護您的電腦」，按「其他資訊」，再按「仍要執行」；看到「無法確認發行者」，按「執行」。

第一次打開時，指標會變成一隻三花貓，並請你選第一隻貓。

| 想做的事 | 怎麼做 |
|---|---|
| 換貓、改顏色、改大小 | 按工作列右邊的貓臉。沒看到的話，先按旁邊的「^」 |
| 暫停或結束 | 在貓臉上按右鍵 |
| 不要開機自動啟動 | 在貓臉上按右鍵，取消「開機自動啟動」；控制面板「試試動作」頁的右下角也能關 |
| 指標不見了 | 按 Ctrl+Alt+Shift+M 結束程式，原本的指標就會回來 |
| 更新 | 先結束，再用新的資料夾換掉舊的。貓和設定都會留著 |
| 移除 | 先取消「開機自動啟動」並結束，再刪掉資料夾。貓和設定存在 `%APPDATA%\MeowCursor` |

系統詢問「要允許變更嗎」，或打開開始功能表時，會暫時換回原本的指標，關掉後貓就會回來。

也可以自己編譯，需要 [.NET 10 SDK](https://dotnet.microsoft.com/download/dotnet/10.0)：

```powershell
# 在這個 repo 的資料夾裡，zip 會在 windows\dist
powershell -ExecutionPolicy Bypass -File windows\package.ps1
```

## 分享你的貓

1. 到「調整毛色」頁按「匯出…」，貓會存成一個只有幾 KB 的 `.meowcat` 檔。
2. 把檔案傳給朋友，對方拖進控制面板，就會有一隻一樣的貓。在 Mac 上也可以直接連按兩下。Mac 和 Windows 可以互傳。

檔案裡只有貓的名字、顏色、花紋和體型，沒有照片。

## 用照片做自己的貓

工具會照著照片描出花紋，先做一份初稿，再對照照片修到像。

需要下面四個角度，每個角度準備 2 到 3 張。這裡的左右是貓自己的左右，兩邊的花紋通常不一樣。

| 角度 | 怎麼拍 |
|---|---|
| 正面臉 | 蹲到跟貓一樣高，讓牠正對鏡頭、張開眼睛 |
| 左側全身 | 貓頭朝畫面左邊，站著或走路 |
| 右側全身 | 貓頭朝畫面右邊，站著或走路 |
| 後上方 | 從貓的背後往下拍，耳朵到背都要拍到。這張最常漏拍，少了它後頸就會畫錯 |

最簡單的做法，是在這個資料夾打開 [Claude Code](https://claude.com/claude-code)，跟它說「用這個資料夾的照片新增一隻貓」。內建的 `new-cat` skill 會檢查照片、做出初稿、對照著修，最後請你確認。

工具本身只在你的電腦上處理照片。用 Claude Code 時，它需要看照片，所以照片會傳給 Claude。

也可以自己執行指令：

```bash
swift build -c release
.build/release/CatCursor --new-cat mimi --name 咪咪 --photos ~/Pictures/mimi --out preview/mimi
# 看 preview/mimi/mimi-check/ 的對照圖，修改 preview/mimi/mimi.json，滿意後匯出
.build/release/CatCursor --cats preview/mimi --export-cats ~/Desktop
```

做好後連按兩下桌面上的 `咪咪.meowcat`，就會加進 app。完整說明在 [docs/03_new_cat.md](docs/03_new_cat.md)。

## 開發

Mac 版用 Swift、AppKit、SwiftUI 和 Metal 寫成，沒有用第三方套件。Windows 版在 `windows/`，用 C#、WPF 和 Direct3D 寫成。貓不是一張張圖片，而是用骨架和 shader 即時畫出來的，所以可以轉到任何角度。

![骨架](docs/images/skeleton.png)

| 想知道 | 看這裡 |
|---|---|
| 整體流程和文件目錄 | [docs/01_flow.md](docs/01_flow.md) |
| 架構和花紋座標 | [docs/02_architecture.md](docs/02_architecture.md) |
| 骨架和動作怎麼做 | [docs/04_rig.md](docs/04_rig.md)、[docs/07_motion.md](docs/07_motion.md) |
| 翻譯和加新語言 | [docs/10_languages.md](docs/10_languages.md) |
| Windows 版 | [docs/09_mac_windows.md](docs/09_mac_windows.md) |

```bash
scripts/check.sh       # 動作和畫面檢查 (chibi std max min)
scripts/check/panel.sh     # 控制面板檢查
scripts/readme.sh          # 重做這一頁的圖（需要 ffmpeg）
```

## 出處

點子受 Bitan Paul（[@bitan_builds](https://x.com/bitan_builds)）的 [Cat cursor](https://x.com/bitan_builds/status/2136065279038029899) 啟發，貓和程式都是重新做的。

## 授權

[MIT](LICENSE)。可以自由使用、修改和散布，只要保留授權聲明。
