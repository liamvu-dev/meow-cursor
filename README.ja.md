[English](README.md) | [繁體中文](README.zh-Hant.md) | [简体中文](README.zh-Hans.md) | **日本語** | [ไทย](README.th.md) | [한국어](README.ko.md) | [Español](README.es.md)

# Meow Cursor

マウスポインタを自分のねこに変えるアプリです。Mac と Windows で使えます。

毛色、模様、体型を調整して、自分のねこを作れます。13 種類のねこも入っていて、選ぶだけで使えます。

マウスを動かすと、ねこが追いかけて走ります。クリックすると、前足でタッチします。矢印の代わりに赤いレーザーの点が表示され、その点の位置がクリックされます。

**このフォーク**では、Mac 版のねこを丸くて頭の大きなちびねこ（デフォルトは真っ黒、太い白のステッカー縁、輪っかの目）に描き直し、短い足に合わせて動きも調整しています。上流との違いは [FORK.md](FORK.md) を見てください。このフォークにはまだダウンロードできるリリースがないため、下の手順で Mac 版をソースからビルドしてください。リポジトリ内の Windows 版は上流のままです。

**Mac：**macOS 14 以降、Apple シリコンでも Intel でも可 · [インストール方法](#mac-版のインストール)

**Windows（上流のまま）：**64 ビットの Windows 11 · [インストール方法](#windows-版のインストール)

![三毛猫がデスクトップで伸びをし、ボタンを押し、毛糸玉を転がし、ハートを浮かべ、最後に座って前足をなめる様子](docs/images/readme/hero.gif)

- 模様を自分で描けます。色や体型も変えられ、左右の目を別の色にもできます。
- 写真をもとに自分の家のねこを作り、ファイルに保存して友だちに渡せます。
- 動きは 14 種類。クリック、ドラッグ、スクロール、音量の変更で、それぞれ違う動きをします。マウスを動かさずにいると、座って毛づくろいをし、最後には眠ります。
- インターネット接続は不要で、システムの権限も求めません。
- 7 つの言語に対応：日本語、英語、繁体字中国語、簡体字中国語、タイ語、韓国語、スペイン語。最初はシステムと同じ言語で表示され、あとから変更できます。

## 自分のねこを作る

![コントロールパネルで色を選び、白いねこにオレンジと黒の模様を描き、向きを変えて反対側も描くと、そのねこがポインタになる様子](docs/images/readme/paint/ja.gif)

「毛色」ページの「描く」を押し、色とブラシの太さを選ぶと、ねこの体に直接描けます。背中や横に向きを変えたり、拡大して細かく描いたりでき、間違えたら元に戻せます。

- **色を変える**：地の色、模様、目、鼻の色を変えられます。首輪や鈴も付けられます。
- **体型を変える**：用意された体型 4 種類と、自分好みにできる設定 11 種類があります。
- **友だちに渡す**：ファイルに保存して渡すと、相手も同じねこを使えます。[ねこを共有する](#ねこを共有する)を見てください。

## 動き

**クリックとドラッグ**

<table>
<tr>
<td align="center"><img src="docs/images/readme/actions/pawL.gif" width="150" alt="左手タッチ"><br><b>左手タッチ</b><br>左クリック</td>
<td align="center"><img src="docs/images/readme/actions/pawR.gif" width="150" alt="右手タッチ"><br><b>右手タッチ</b><br>右クリック</td>
<td align="center"><img src="docs/images/readme/actions/both.gif" width="150" alt="ばんざい"><br><b>ばんざい</b><br>中央クリック</td>
<td align="center"><img src="docs/images/readme/actions/drag.gif" width="150" alt="毛糸玉ころころ"><br><b>毛糸玉ころころ</b><br>押したままドラッグ</td>
</tr>
</table>

**スクロール、振る、その他**

<table>
<tr>
<td align="center"><img src="docs/images/readme/actions/roll.gif" width="150" alt="まるまる"><br><b>まるまる</b><br>スクロール</td>
<td align="center"><img src="docs/images/readme/actions/meow.gif" width="150" alt="ニャー"><br><b>ニャー</b><br>音量を変える</td>
<td align="center"><img src="docs/images/readme/actions/purr.gif" width="150" alt="ゴロゴロ回る"><br><b>ゴロゴロ回る</b><br>軽く振る</td>
<td align="center"><img src="docs/images/readme/actions/dizzy.gif" width="150" alt="目を回す"><br><b>目を回す</b><br>強く振る</td>
<td align="center"><img src="docs/images/readme/actions/load.gif" width="150" alt="目がぐるぐる"><br><b>目がぐるぐる</b><br>処理待ち</td>
</tr>
</table>

**動かさないとき**

<table>
<tr>
<td align="center"><img src="docs/images/readme/actions/sit.gif" width="150" alt="おすわり"><br><b>おすわり</b><br>止まる</td>
<td align="center"><img src="docs/images/readme/actions/groom.gif" width="150" alt="毛づくろい"><br><b>毛づくろい</b><br>しばらくして</td>
<td align="center"><img src="docs/images/readme/actions/lie.gif" width="150" alt="ふせ"><br><b>ふせ</b><br>もう少しして</td>
<td align="center"><img src="docs/images/readme/actions/sleep.gif" width="150" alt="おやすみ"><br><b>おやすみ</b><br>放っておく</td>
<td align="center"><img src="docs/images/readme/actions/stretch.gif" width="150" alt="のび"><br><b>のび</b><br>起きたとき</td>
</tr>
</table>

ねこはマウスを動かした方向へ歩き、速く動かすと走ります。ボタンやリンクの上では、レーザーの点が大きくなり、まわりに輪が付きます。文字の上では、いつもの文字カーソルに戻ります。

クリック位置の印は、レーザーの点、肉球、矢印から選べます。表示しないこともできます。

全画面で動画を見ているあいだ、ねこは自動で隠れ、一時停止するか全画面を終えると戻ってきます。スクリーンショットにねこを写したくないときは、「うごき」ページの「スクショに写さない」をオンにします。オンのあいだは、録画や画面共有にもポインタが映りません。

## 毛色

<table>
<tr>
<td align="center"><img src="docs/images/readme/coats/white.png" height="120" alt="白猫"><br>白猫</td>
<td align="center"><img src="docs/images/readme/coats/black.png" height="120" alt="黒猫"><br>黒猫</td>
<td align="center"><img src="docs/images/readme/coats/grey.png" height="120" alt="グレー猫"><br>グレー猫</td>
<td align="center"><img src="docs/images/readme/coats/tuxedo.png" height="120" alt="ハチワレ"><br>ハチワレ</td>
<td align="center"><img src="docs/images/readme/coats/greywhite.png" height="120" alt="グレー白"><br>グレー白</td>
</tr>
<tr>
<td align="center"><img src="docs/images/readme/coats/cow.png" height="120" alt="牛柄猫"><br>牛柄猫</td>
<td align="center"><img src="docs/images/readme/coats/orange.png" height="120" alt="茶トラ"><br>茶トラ</td>
<td align="center"><img src="docs/images/readme/coats/orangewhite.png" height="120" alt="茶トラ白"><br>茶トラ白</td>
<td align="center"><img src="docs/images/readme/coats/tabby.png" height="120" alt="キジトラ"><br>キジトラ</td>
<td align="center"><img src="docs/images/readme/coats/silver.png" height="120" alt="サバトラ"><br>サバトラ</td>
</tr>
<tr>
<td align="center"><img src="docs/images/readme/coats/calico.png" height="120" alt="三毛猫"><br>三毛猫</td>
<td align="center"><img src="docs/images/readme/coats/tortie.png" height="120" alt="サビ猫"><br>サビ猫</td>
<td align="center"><img src="docs/images/readme/coats/siamese.png" height="120" alt="シャム猫"><br>シャム猫</td>
</tr>
</table>

毛色は 13 種類あります。そのまま使うことも、いちばん近いものを選んで変えることもできます。模様は一つずつ表示・非表示を切り替えられます。

## コントロールパネル

コントロールパネルは、ねこの顔から開きます。ねこの顔は、Mac ではメニューバー、Windows ではタスクバーの右端にあります。パネルの色は、選んだねこに合わせて変わります。

<table>
<tr>
<td align="center" width="50%"><img src="docs/images/readme/panel/ja-actions.jpg" width="410" alt="うごき"><br><b>うごき</b><br>クリックして動きを確認。大きさの変更、効果のオン・オフも</td>
<td align="center" width="50%"><img src="docs/images/readme/panel/ja-shape.jpg" width="410" alt="体型"><br><b>体型</b><br>用意された体型 4 種類と、自分好みにできる設定 11 種類</td>
</tr>
<tr>
<td align="center" width="50%"><img src="docs/images/readme/panel/ja-coat.jpg" width="410" alt="毛色"><br><b>毛色</b><br>色の変更、模様を描く、ファイルへの書き出し</td>
<td align="center" width="50%"><img src="docs/images/readme/panel/ja-new.jpg" width="410" alt="ねこを追加"><br><b>ねこを追加</b><br>毛色を選んで名前を付ける。もらったねこの読み込みも</td>
</tr>
</table>

## Mac 版のインストール

macOS 14 以降が必要です。このフォークにはまだビルド済みダウンロードがないため、自分でビルドしてください。1 分ほどで終わります。Xcode または Command Line Tools（`xcode-select --install`）が必要です。

```bash
# このリポジトリのフォルダで
scripts/build.sh
open "dist/Meow Cursor.app"
```

`scripts/build.sh` は universal アプリ（Apple シリコン + Intel）をビルドし、`dist/` に共有できる zip も残します。自分の Mac のアーキテクチャだけビルドしたい場合は `MEOW_NATIVE=1` を設定してください。アプリを残すには `dist/Meow Cursor.app` を「アプリケーション」に入れます。公証を受けていないため初回に macOS にブロックされたら、「システム設定 → プライバシーとセキュリティ」を下にスクロールし、「このまま開く」をクリックします。この操作は一度だけです。

初めて開くと、ポインタが真っ黒なちびねこになり、最初のねこを選ぶ画面が出ます。一時停止、ねこの切り替え、終了は、メニューバーのねこの顔から行います。終了すると元のポインタに戻ります。

その後は、ログインするたびにねこが自動で現れます。不要な場合は、メニューバーのねこの顔から「自動で起動」のチェックを外すか、「うごき」ページの右下でオフにします。

## Windows 版のインストール

64 ビットの Windows 11 が必要です。ほかにインストールするものはありません。Windows 10 でも動くはずですが、まだ誰も試していません。

1. [上流の Releases](https://github.com/ang09356684/meow-cursor/releases) から `Meow-Cursor-…-Windows-x64.zip` をダウンロードし（Windows 版は上流のままで、このフォークでは変更していません）、右クリックして「すべて展開」を選びます。
2. 展開したフォルダを開き、`MeowCursor.exe` をダブルクリックします。
3. コード署名がないため、初回は Windows の警告が出ます。「Windows によって PC が保護されました」と表示されたら、「詳細情報」をクリックし、「実行」をクリックします。「発行元を確認できませんでした」と表示されたら、「実行」をクリックします。

初めて開くと、ポインタが三毛猫になり、最初のねこを選ぶ画面が出ます。

| したいこと | 方法 |
|---|---|
| ねこ、色、大きさを変える | タスクバーの右端にあるねこの顔をクリックします。見えないときは、先に横の「^」を押します |
| 一時停止、終了 | ねこの顔を右クリックします |
| サインイン時に自動で開かないようにする | ねこの顔を右クリックして「自動で起動」のチェックを外します。「うごき」ページの右下でもオフにできます |
| ポインタが消えたとき | Ctrl+Alt+Shift+M を押すとアプリが終了し、元のポインタに戻ります |
| 更新 | 終了してから、古いフォルダを新しいものと入れ替えます。ねこと設定はそのまま残ります |
| 削除 | 「自動で起動」のチェックを外して終了してから、フォルダを削除します。ねこと設定は `%APPDATA%\MeowCursor` にあります |

変更の許可を求める画面が出ている間や、スタートメニューを開いている間は、元のポインタが表示されます。閉じるとねこが戻ります。

[.NET 10 SDK](https://dotnet.microsoft.com/download/dotnet/10.0) があれば、自分でビルドすることもできます。

```powershell
# このリポジトリのフォルダで。zip は windows\dist にできます
powershell -ExecutionPolicy Bypass -File windows\package.ps1
```

## ねこを共有する

1. 「毛色」ページの「書き出す…」を押すと、ねこが数 KB の `.meowcat` ファイルに保存されます。
2. ファイルを友だちに送ります。友だちがコントロールパネルにドラッグすると、同じねこを使えます。Mac ではダブルクリックでも開けます。Mac と Windows の間でも共有できます。

ファイルに入るのは、ねこの名前、色、模様、体型だけです。写真は入りません。

## 写真から自分のねこを作る

ツールが写真から模様を写し取って下書きを作ります。それを写真と見比べながら、似るまで直します。

次の 4 つの角度が必要です。それぞれ 2〜3 枚用意してください。左右はねこから見た左右で、模様はたいてい左右で違います。

| 角度 | 撮り方 |
|---|---|
| 顔の正面 | ねこの目の高さまでしゃがみ、顔をカメラに向けて、目が開いているとき |
| 左側の全身 | 頭を画面の左に向けて、立っているか歩いているとき |
| 右側の全身 | 頭を画面の右に向けて、立っているか歩いているとき |
| 後ろの斜め上 | 後ろ向きのねこを上から撮り、両耳から背中まで入れる。いちばん忘れやすく、ないと首の後ろの模様が違ってしまいます |

いちばん簡単なのは、このフォルダで [Claude Code](https://claude.com/claude-code) を開き、「このフォルダの写真で新しいねこを追加して」と頼む方法です。付属の `new-cat` スキルが、写真の確認、下書き、修正を行い、最後に確認を求めます。

ツール自体は、写真を自分の Mac の中だけで処理します。Claude Code を使う場合は、Claude が写真を見る必要があるため、写真が Claude に送信されます。

自分でコマンドを実行することもできます。

```bash
swift build -c release
.build/release/CatCursor --new-cat mimi --name ミミ --photos ~/Pictures/mimi --out preview/mimi
# preview/mimi/mimi-check/ の画像と見比べて preview/mimi/mimi.json を直し、書き出す
.build/release/CatCursor --cats preview/mimi --export-cats ~/Desktop
```

デスクトップの `ミミ.meowcat` をダブルクリックすると、アプリに追加されます。詳しい説明は [docs/03_new_cat.md](docs/03_new_cat.md)（中国語）にあります。

## 開発

Mac 版は Swift、AppKit、SwiftUI、Metal で書かれ、外部パッケージは使っていません。Windows 版は `windows/` にあり、C#、WPF、Direct3D で書かれています。ねこは画像ではなく、骨格とシェーダーでその場で描いているので、どの向きにもなれます。

![骨格](docs/images/skeleton.png)

ドキュメントは繁体字中国語です。

| 内容 | ファイル |
|---|---|
| 全体の流れとドキュメントの一覧 | [docs/01_flow.md](docs/01_flow.md) |
| 構成と模様の座標 | [docs/02_architecture.md](docs/02_architecture.md) |
| 骨格と動き | [docs/04_rig.md](docs/04_rig.md)、[docs/07_motion.md](docs/07_motion.md) |
| 翻訳と言語の追加 | [docs/10_languages.md](docs/10_languages.md) |
| Windows 版 | [docs/09_mac_windows.md](docs/09_mac_windows.md) |

```bash
scripts/check.sh       # 動きと描画の検査 (chibi std max min)
scripts/check/panel.sh     # コントロールパネルの検査
scripts/readme.sh          # このページの画像を作り直す（ffmpeg が必要）
```

## クレジット

このアプリは、Bitan Paul さん（[@bitan_builds](https://x.com/bitan_builds)）の [Cat cursor](https://x.com/bitan_builds/status/2136065279038029899) から着想を得ました。ねことプログラムは一から作ったものです。

## ライセンス

[MIT](LICENSE)。ライセンス表示を残せば、自由に使用、変更、配布できます。
