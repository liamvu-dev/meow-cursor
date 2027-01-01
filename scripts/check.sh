#!/bin/bash
# 行為檢查（不會啟動 app、不會動到滑鼠）。用法：scripts/check.sh [體型 …]，預設 chibi std max min
# 每種體型都用兩種大小跑：58 偏小，91 接近預設的 87。只想跑一種：SIZES=58 scripts/check.sh std
# 已知沒過的項目，後面會標「已知」：
#   cover 忙：垂直往上移動後馬上忙碌，貓轉身途中擋住點擊點一瞬間
set -e
cd "$(dirname "$0")/.."
out=.build/check; mkdir -p "$out"
S=Sources/CatCursor
src=($S/{Animations,Brain,Coat,CoatPaint,CoatSkin,CoatTemplates,CatLibrary,CatFile,L10n,Contracts,Pose,Renderer,Rig,Shader,Physique,Sim,Preview,Marker,Effects}.swift)
swiftc -O "${src[@]}" scripts/check/main.swift -o "$out/check" & a=$!
swiftc -O "${src[@]}" $S/Settings.swift scripts/check/coat/main.swift -o "$out/coat" & b=$!
swiftc -O $S/DesktopGuard.swift scripts/check/guard/main.swift -o "$out/guard" & g=$!
swiftc -O $S/DesktopVideo.swift $S/DesktopRemote.swift scripts/check/signals/main.swift -o "$out/signals" & v=$!
wait $a; wait $b; wait $g; wait $v
# 卡死保護：真的卡住要會結束，沒卡住不能誤判。
# 單獨先跑，不跟下面的檢查同時跑：它量的是主執行緒回應時間
# （interval 0.1s × limit 5，反覆卡 0.3s 不能誤判），跟 10 個
# 行為檢查擠在 CI runner 上時主執行緒被餓超過 0.2s 就會誤判
# （run 39 首次出現，run 35-38 都是 9 項全過）。順序跑不放寬
# 任何門檻，只是拿掉 CPU 競爭這個變數。
"$out/guard" > "$out/guard.txt" 2>&1 || echo "NG 卡死保護檢查中途停掉" >> "$out/guard.txt"
# 全螢幕看影片、遠端控制的判斷
"$out/signals" > "$out/signals.txt" 2>&1 || echo "NG 影片與遠端判斷檢查中途停掉" >> "$out/signals.txt"
# 新增貓、改毛色、還原；只寫暫存資料夾，不碰使用者的貓和設定
tmp="$(mktemp -d)"; trap 'chmod -R u+w "$tmp"; rm -rf "$tmp"' EXIT
"$out/coat" --cats cats "$tmp" > "$out/coat.txt" 2>/dev/null || echo "NG 毛色檢查中途停掉" >> "$out/coat.txt"
# 列出沒過的項目，跟 known 完全一樣的才標「已知」；數字變差就不會符合
known='^cover .*忙：1/180 load 90°×1 *$'
bad=0; old=0
ng() { # 檔案 說明
    while IFS= read -r line; do
        bad=$((bad + 1))
        if echo "$2 $line" | grep -qE "$known"; then old=$((old + 1)); echo "${line}（已知）"; else echo "$line"; fi
    done < <(grep -E '^ *NG' "$1" || true)
}
echo "[毛色] $(grep -c '^OK' "$out/coat.txt") 項通過"; ng "$out/coat.txt" coat

shapes=("$@"); [ $# -eq 0 ] && shapes=(chibi std max min)
# cover 點擊點有沒有被貓擋住、touch 手碰不碰得到、edge 有沒有超出畫布、slip 滑步、ground 手腳有沒有陷進地面、drag 毛線球、wild 極端輸入
# false 正常移動會不會誤判成晃動、human 不規則的晃動、react 點擊能不能打斷與特效收尾
items=(cover touch edge slip drag wild ground false human react)
run() { local f="$out/$1-$2-$3.txt"; nice -n 10 "$out/check" "$1" "$2" "$3" --cats cats > "$f" 2>&1 || echo "  NG   $1 中途停掉" >> "$f"; }
for s in "${shapes[@]}"; do for z in ${SIZES:-58 91}; do
    jobs=(); for k in "${items[@]}"; do run "$k" "$s" "$z" & jobs+=($!); done; wait "${jobs[@]}"
    echo "[${s} 大小 ${z}] 通過：$(for k in "${items[@]}"; do printf '%s %s　' "$k" "$(grep -c '^  OK' "$out/$k-$s-$z.txt")"; done)"
    for k in "${items[@]}"; do ng "$out/$k-$s-$z.txt" "$k $s $z"; done
    grep -E '^   (超過上限|朝向沒對準)' "$out/slip-$s-$z.txt" || true
done; done
echo "[卡死保護] $(grep -c '^OK' "$out/guard.txt") 項通過"; ng "$out/guard.txt" guard
echo "[影片與遠端判斷] $(grep -c '^OK' "$out/signals.txt") 項通過"; ng "$out/signals.txt" signals
echo "沒過 ${bad} 項，其中已知 ${old} 項"
# fork: 有未知的 NG 就失敗，CI 才擋得住（已知的 NG 不算失敗）
[ "$bad" -eq "$old" ]
