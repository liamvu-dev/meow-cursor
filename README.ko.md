[English](README.md) | [繁體中文](README.zh-Hant.md) | [简体中文](README.zh-Hans.md) | [日本語](README.ja.md) | [ไทย](README.th.md) | **한국어** | [Español](README.es.md)

# Meow Cursor

마우스 포인터를 내 고양이로 바꿔 주는 앱이에요. Mac과 Windows에서 쓸 수 있어요.

털색, 무늬, 체형을 조절해서 나만의 고양이를 만들 수 있어요. 기본 고양이도 13가지 들어 있어서 고르기만 하면 돼요.

마우스를 움직이면 고양이가 따라 달리고, 클릭하면 앞발로 톡 쳐요. 화살표 대신 빨간 레이저 점이 보이고, 그 점이 있는 곳이 클릭돼요.

**이 포크**는 Mac용 고양이를 둥글고 머리가 큰 치비 고양이(기본값은 새까만 몸, 두꺼운 흰 스티커 테두리, 동그란 눈)로 다시 그리고, 짧은 다리에 맞게 동작도 다시 맞췄어요. 원본과 다른 점은 [FORK.md](FORK.md)를 보세요. 이 포크는 아직 내려받을 릴리스가 없으니, 아래 방법대로 Mac용 앱을 소스에서 빌드하세요. 저장소 안의 Windows용은 원본 그대로예요.

**Mac:** macOS 14 이상, Apple Silicon이나 Intel 모두 가능 · [설치 방법](#mac에-설치)

**Windows(원본 그대로):** 64비트 Windows 11 · [설치 방법](#windows에-설치)

![삼색 고양이가 바탕화면에서 기지개를 켜고, 버튼을 누르고, 털실을 굴리고, 하트를 띄우고, 마지막에 앉아서 앞발을 핥는 모습](docs/images/readme/hero.gif)

- 무늬를 직접 그릴 수 있어요. 색과 체형도 바꿀 수 있고, 양쪽 눈을 다른 색으로 할 수도 있어요.
- 사진을 보고 우리 집 고양이를 만든 다음, 파일로 저장해 친구에게 보낼 수 있어요.
- 동작은 14가지예요. 클릭, 드래그, 스크롤, 음량 조절에 저마다 다르게 반응해요. 마우스를 가만히 두면 앉아서 그루밍을 하다가 잠이 들어요.
- 인터넷 연결이 필요 없고, 시스템 권한도 요구하지 않아요.
- 일곱 가지 언어를 지원해요: 한국어, 영어, 중국어 번체와 간체, 일본어, 태국어, 스페인어. 처음에는 시스템 언어로 나오고, 직접 바꿀 수도 있어요.

## 내 고양이 만들기

![제어판에서 색을 골라 흰 고양이에 주황색과 검은색 무늬를 그리고, 고양이를 돌려 반대쪽도 그린 뒤, 그 고양이가 포인터가 되는 모습](docs/images/readme/paint/ko.gif)

‘털색’ 페이지에서 ‘그리기 시작’을 누르고 색과 붓 굵기를 고르면 고양이 몸에 바로 그릴 수 있어요. 고양이를 돌려 등과 옆면에도 그리고, 확대해서 세밀하게 그리고, 잘못 그리면 되돌릴 수 있어요.

- **색 바꾸기**: 바탕, 무늬, 눈, 코의 색을 바꿀 수 있어요. 목걸이와 방울도 달아 줄 수 있어요.
- **체형 바꾸기**: 준비된 체형 4가지와 취향대로 바꾸는 설정 11가지가 있어요.
- **친구에게 보내기**: 파일로 저장해 보내면 친구도 똑같은 고양이를 쓸 수 있어요. [고양이 공유하기](#고양이-공유하기)를 보세요.

## 동작

**클릭과 드래그**

<table>
<tr>
<td align="center"><img src="docs/images/readme/actions/pawL.gif" width="150" alt="왼발 톡"><br><b>왼발 톡</b><br>왼쪽 클릭</td>
<td align="center"><img src="docs/images/readme/actions/pawR.gif" width="150" alt="오른발 톡"><br><b>오른발 톡</b><br>오른쪽 클릭</td>
<td align="center"><img src="docs/images/readme/actions/both.gif" width="150" alt="두 팔 활짝"><br><b>두 팔 활짝</b><br>가운데 클릭</td>
<td align="center"><img src="docs/images/readme/actions/drag.gif" width="150" alt="털실 굴리기"><br><b>털실 굴리기</b><br>누른 채 끌기</td>
</tr>
</table>

**스크롤, 흔들기, 그 밖의 동작**

<table>
<tr>
<td align="center"><img src="docs/images/readme/actions/roll.gif" width="150" alt="데굴데굴"><br><b>데굴데굴</b><br>스크롤</td>
<td align="center"><img src="docs/images/readme/actions/meow.gif" width="150" alt="야옹"><br><b>야옹</b><br>음량 조절</td>
<td align="center"><img src="docs/images/readme/actions/purr.gif" width="150" alt="골골 빙글"><br><b>골골 빙글</b><br>살살 흔들기</td>
<td align="center"><img src="docs/images/readme/actions/dizzy.gif" width="150" alt="어질어질"><br><b>어질어질</b><br>세게 흔들기</td>
<td align="center"><img src="docs/images/readme/actions/load.gif" width="150" alt="눈이 빙글"><br><b>눈이 빙글</b><br>시스템 사용 중</td>
</tr>
</table>

**가만히 둘 때**

<table>
<tr>
<td align="center"><img src="docs/images/readme/actions/sit.gif" width="150" alt="앉기"><br><b>앉기</b><br>멈추면</td>
<td align="center"><img src="docs/images/readme/actions/groom.gif" width="150" alt="그루밍"><br><b>그루밍</b><br>잠시 뒤</td>
<td align="center"><img src="docs/images/readme/actions/lie.gif" width="150" alt="엎드리기"><br><b>엎드리기</b><br>조금 더 뒤</td>
<td align="center"><img src="docs/images/readme/actions/sleep.gif" width="150" alt="잠자기"><br><b>잠자기</b><br>계속 두면</td>
<td align="center"><img src="docs/images/readme/actions/stretch.gif" width="150" alt="기지개"><br><b>기지개</b><br>깨어날 때</td>
</tr>
</table>

고양이는 마우스를 움직이는 쪽으로 걷고, 빠르게 움직이면 달려요. 버튼이나 링크 위에서는 레이저 점이 커지고 둘레에 고리가 생겨요. 글자 위에서는 원래의 텍스트 커서로 돌아와요.

클릭 위치 표시는 레이저 점, 발바닥, 화살표 중에서 고를 수 있고, 표시하지 않을 수도 있어요.

전체 화면으로 영상을 보는 동안에는 고양이가 자동으로 숨고, 일시 정지하거나 전체 화면을 끝내면 돌아와요. 스크린샷에 고양이가 나오지 않게 하려면 ‘동작’ 페이지에서 ‘스크린샷에서 숨기기’를 켜세요. 켜 두면 화면 녹화와 화면 공유에도 포인터가 보이지 않아요.

## 털색

<table>
<tr>
<td align="center"><img src="docs/images/readme/coats/white.png" height="120" alt="흰 고양이"><br>흰 고양이</td>
<td align="center"><img src="docs/images/readme/coats/black.png" height="120" alt="검은 고양이"><br>검은 고양이</td>
<td align="center"><img src="docs/images/readme/coats/grey.png" height="120" alt="회색 고양이"><br>회색 고양이</td>
<td align="center"><img src="docs/images/readme/coats/tuxedo.png" height="120" alt="턱시도"><br>턱시도</td>
<td align="center"><img src="docs/images/readme/coats/greywhite.png" height="120" alt="회색·흰색"><br>회색·흰색</td>
</tr>
<tr>
<td align="center"><img src="docs/images/readme/coats/cow.png" height="120" alt="젖소 고양이"><br>젖소 고양이</td>
<td align="center"><img src="docs/images/readme/coats/orange.png" height="120" alt="치즈 고양이"><br>치즈 고양이</td>
<td align="center"><img src="docs/images/readme/coats/orangewhite.png" height="120" alt="치즈·흰색"><br>치즈·흰색</td>
<td align="center"><img src="docs/images/readme/coats/tabby.png" height="120" alt="갈색 태비"><br>갈색 태비</td>
<td align="center"><img src="docs/images/readme/coats/silver.png" height="120" alt="은색 태비"><br>은색 태비</td>
</tr>
<tr>
<td align="center"><img src="docs/images/readme/coats/calico.png" height="120" alt="삼색 고양이"><br>삼색 고양이</td>
<td align="center"><img src="docs/images/readme/coats/tortie.png" height="120" alt="카오스"><br>카오스</td>
<td align="center"><img src="docs/images/readme/coats/siamese.png" height="120" alt="샴 고양이"><br>샴 고양이</td>
</tr>
</table>

기본 털색은 13가지예요. 그대로 써도 되고, 가장 비슷한 것을 골라 바꿔도 돼요. 무늬는 하나씩 켜거나 끌 수 있어요.

## 제어판

제어판은 고양이 얼굴에서 열어요. 고양이 얼굴은 Mac에서는 메뉴 막대에, Windows에서는 작업 표시줄 오른쪽 끝에 있어요. 제어판 색은 고른 고양이에 맞춰 바뀌어요.

<table>
<tr>
<td align="center" width="50%"><img src="docs/images/readme/panel/ko-actions.jpg" width="410" alt="동작"><br><b>동작</b><br>누르면 동작을 볼 수 있어요. 크기를 바꾸고 효과를 켜거나 끌 수도 있어요</td>
<td align="center" width="50%"><img src="docs/images/readme/panel/ko-shape.jpg" width="410" alt="체형"><br><b>체형</b><br>준비된 체형 4가지와 취향대로 바꾸는 설정 11가지</td>
</tr>
<tr>
<td align="center" width="50%"><img src="docs/images/readme/panel/ko-coat.jpg" width="410" alt="털색"><br><b>털색</b><br>색 바꾸기, 무늬 그리기, 파일로 내보내기</td>
<td align="center" width="50%"><img src="docs/images/readme/panel/ko-new.jpg" width="410" alt="고양이 추가"><br><b>고양이 추가</b><br>털색을 고르고 이름을 짓거나, 받은 고양이 가져오기</td>
</tr>
</table>

## Mac에 설치

macOS 14 이상이 필요해요. 이 포크는 아직 빌드된 다운로드가 없으니 직접 빌드하세요. 1분쯤 걸리고, Xcode나 Command Line Tools(`xcode-select --install`)가 필요해요.

```bash
# 이 저장소 폴더에서
scripts/build.sh
open "dist/Meow Cursor.app"
```

`scripts/build.sh`는 universal 앱(Apple Silicon + Intel)을 빌드하고, `dist/`에 공유할 수 있는 zip도 남겨요. 내 Mac 아키텍처만 빌드하려면 `MEOW_NATIVE=1`을 설정하세요. 앱을 남기려면 `dist/Meow Cursor.app`을 ‘응용 프로그램’으로 끌어다 놓으세요. 공증을 받지 않아 처음에 macOS가 막으면 ‘시스템 설정 → 개인정보 보호 및 보안’에서 아래로 스크롤해 ‘그래도 열기’를 누르세요. 한 번만 하면 돼요.

처음 열면 포인터가 새까만 치비 고양이로 바뀌고, 첫 고양이를 고르는 화면이 나와요. 일시 정지, 고양이 바꾸기, 종료는 메뉴 막대의 고양이 얼굴에서 해요. 종료하면 원래 포인터로 돌아와요.

그다음부터는 로그인할 때마다 고양이가 자동으로 나타나요. 원하지 않으면 메뉴 막대의 고양이 얼굴을 누르고 ‘자동 시작’을 끄거나, ‘동작’ 페이지 오른쪽 아래에서 끄세요.

## Windows에 설치

64비트 Windows 11이 필요하고, 따로 설치할 것은 없어요. Windows 10에서도 될 것 같지만 아직 아무도 해 보지 않았어요.

1. [원본 Releases](https://github.com/ang09356684/meow-cursor/releases)에서 `Meow-Cursor-…-Windows-x64.zip`을 내려받아(Windows용은 원본 그대로이고 이 포크에서는 바꾸지 않았어요), 파일을 마우스 오른쪽 버튼으로 누르고 압축을 모두 푸세요.
2. 압축을 푼 폴더를 열고 `MeowCursor.exe`를 두 번 클릭하세요.
3. 코드 서명이 없어서 처음에는 Windows 경고가 나와요. ‘Windows의 PC 보호’라고 나오면 ‘추가 정보’를 누른 다음 ‘실행’을 누르세요. 게시자를 확인할 수 없다고 나오면 ‘실행’을 누르세요.

처음 열면 포인터가 삼색 고양이로 바뀌고, 첫 고양이를 고르는 화면이 나와요.

| 하고 싶은 일 | 방법 |
|---|---|
| 고양이, 색, 크기 바꾸기 | 작업 표시줄 오른쪽 끝의 고양이 얼굴을 클릭하세요. 보이지 않으면 옆의 ‘^’를 먼저 누르세요 |
| 일시 정지, 종료 | 고양이 얼굴을 마우스 오른쪽 버튼으로 클릭하세요 |
| 로그인할 때 자동으로 열리지 않게 하기 | 고양이 얼굴을 마우스 오른쪽 버튼으로 누르고 ‘자동 시작’을 끄세요. ‘동작’ 페이지 오른쪽 아래에서도 끌 수 있어요 |
| 포인터가 사라졌을 때 | Ctrl+Alt+Shift+M을 누르면 앱이 종료되고 원래 포인터로 돌아와요 |
| 업데이트 | 종료한 다음 이전 폴더를 새 폴더로 바꾸세요. 고양이와 설정은 그대로 남아요 |
| 삭제 | ‘자동 시작’을 끄고 종료한 다음 폴더를 삭제하세요. 고양이와 설정은 `%APPDATA%\MeowCursor`에 있어요 |

Windows가 변경을 허용할지 묻는 동안이나 시작 메뉴가 열려 있는 동안에는 원래 포인터가 보여요. 닫으면 고양이가 돌아와요.

[.NET 10 SDK](https://dotnet.microsoft.com/download/dotnet/10.0)로 직접 빌드할 수도 있어요.

```powershell
# 이 저장소 폴더에서. zip은 windows\dist에 생겨요
powershell -ExecutionPolicy Bypass -File windows\package.ps1
```

## 고양이 공유하기

1. ‘털색’ 페이지에서 ‘내보내기…’를 누르면 고양이가 몇 KB짜리 `.meowcat` 파일로 저장돼요.
2. 파일을 친구에게 보내세요. 친구가 제어판으로 끌어다 놓으면 똑같은 고양이가 생겨요. Mac에서는 파일을 두 번 클릭해도 돼요. Mac과 Windows끼리도 주고받을 수 있어요.

파일에는 고양이의 이름, 색, 무늬, 체형만 들어 있어요. 사진은 들어 있지 않아요.

## 사진으로 내 고양이 만들기

도구가 사진에서 무늬를 따서 초안을 만들어요. 그다음 사진과 비교하면서 닮을 때까지 고쳐요.

아래 네 각도가 필요하고, 각도마다 2~3장씩 준비하세요. 왼쪽과 오른쪽은 고양이 기준이고, 양쪽 무늬는 보통 달라요.

| 각도 | 찍는 방법 |
|---|---|
| 얼굴 정면 | 고양이 눈높이로 몸을 낮추고, 얼굴이 카메라를 향하고 눈을 뜨고 있을 때 |
| 왼쪽 전신 | 머리가 사진 왼쪽을 향하고, 서 있거나 걷고 있을 때 |
| 오른쪽 전신 | 머리가 사진 오른쪽을 향하고, 서 있거나 걷고 있을 때 |
| 뒤쪽 위 | 등을 돌린 고양이를 위에서 내려다보며, 두 귀부터 등까지 나오게. 가장 자주 빠뜨리는 사진인데, 없으면 목덜미 무늬가 잘못 나와요 |

가장 쉬운 방법은 이 폴더에서 [Claude Code](https://claude.com/claude-code)를 열고 “이 폴더의 사진으로 새 고양이를 추가해 줘”라고 말하는 거예요. 함께 들어 있는 `new-cat` 스킬이 사진을 확인하고, 초안을 만들어 고친 다음, 마지막에 확인을 부탁해요.

도구 자체는 사진을 내 Mac 안에서만 처리해요. Claude Code를 쓰면 Claude가 사진을 봐야 하므로 사진이 Claude로 전송돼요.

명령어를 직접 실행할 수도 있어요.

```bash
swift build -c release
.build/release/CatCursor --new-cat mimi --name 미미 --photos ~/Pictures/mimi --out preview/mimi
# preview/mimi/mimi-check/의 그림과 비교하면서 preview/mimi/mimi.json을 고친 다음 내보내기
.build/release/CatCursor --cats preview/mimi --export-cats ~/Desktop
```

바탕화면의 `미미.meowcat`을 두 번 클릭하면 앱에 추가돼요. 자세한 설명은 [docs/03_new_cat.md](docs/03_new_cat.md)(중국어)에 있어요.

## 개발

Mac 버전은 Swift와 AppKit, SwiftUI, Metal로 만들었고 외부 패키지는 쓰지 않아요. Windows 버전은 `windows/`에 있고 C#, WPF, Direct3D로 만들었어요. 고양이는 이미지가 아니라 골격과 셰이더로 실시간으로 그려서, 어느 방향이든 볼 수 있어요.

![골격](docs/images/skeleton.png)

문서는 중국어 번체로 되어 있어요.

| 내용 | 파일 |
|---|---|
| 전체 흐름과 문서 목록 | [docs/01_flow.md](docs/01_flow.md) |
| 구조와 무늬 좌표 | [docs/02_architecture.md](docs/02_architecture.md) |
| 골격과 동작 | [docs/04_rig.md](docs/04_rig.md), [docs/07_motion.md](docs/07_motion.md) |
| 번역과 언어 추가 | [docs/10_languages.md](docs/10_languages.md) |
| Windows 버전 | [docs/09_mac_windows.md](docs/09_mac_windows.md) |

```bash
scripts/check.sh       # 동작과 화면 검사 (chibi std max min)
scripts/check/panel.sh     # 제어판 검사
scripts/readme.sh          # 이 페이지의 그림 다시 만들기(ffmpeg 필요)
```

## 출처

아이디어는 Bitan Paul([@bitan_builds](https://x.com/bitan_builds))의 [Cat cursor](https://x.com/bitan_builds/status/2136065279038029899)에서 영감을 받았고, 고양이와 프로그램은 처음부터 새로 만들었어요.

## 라이선스

[MIT](LICENSE). 라이선스 고지만 남기면 자유롭게 쓰고, 고치고, 배포할 수 있어요.
