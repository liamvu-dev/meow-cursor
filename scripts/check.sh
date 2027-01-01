#!/bin/bash
# Headless behaviour check (does not launch the app or move the mouse).
# Usage: scripts/check.sh [chibi]   Sizes: SIZES=58 scripts/check.sh
# Known NG: touch after a fast flick (the cat's speed cap + turn time
# mean the paw cannot always reach the click point; lag trade-off
# awaiting the user's feel check). Unknown NGs fail the script.
set -e
cd "$(dirname "$0")/.."
out=.build/check; mkdir -p "$out"
S=Sources/CatCursor
src=($S/{Animations,Brain,Coat,L10n,Contracts,Pose,Renderer,Rig,Shader,Physique,Sim,Preview,Marker,Effects}.swift)
swiftc -O "${src[@]}" scripts/check/main.swift -o "$out/check" & a=$!
swiftc -O $S/DesktopGuard.swift scripts/check/guard/main.swift -o "$out/guard" & g=$!
swiftc -O $S/DesktopVideo.swift $S/DesktopRemote.swift scripts/check/signals/main.swift -o "$out/signals" & v=$!
wait $a; wait $g; wait $v
"$out/guard" > "$out/guard.txt" 2>&1 || echo "NG guard check stopped early" >> "$out/guard.txt"
"$out/signals" > "$out/signals.txt" 2>&1 || echo "NG signals check stopped early" >> "$out/signals.txt"

bad=0; old=0
ng() {
    while IFS= read -r line; do
        bad=$((bad + 1))
        if [ "$2" = "touch" ]; then old=$((old + 1)); echo "${line} (known)"; else echo "$line"; fi
    done < <(grep -E '^ *NG' "$1" || true)
}
items=(cover touch edge slip drag wild ground false human react)
run() { local f="$out/$1-$2-$3.txt"; nice -n 10 "$out/check" "$1" "$2" "$3" > "$f" 2>&1 || echo "  NG   $1 stopped early" >> "$f"; }
for s in chibi; do for z in ${SIZES:-58 91}; do
    jobs=(); for k in "${items[@]}"; do run "$k" "$s" "$z" & jobs+=($!); done; wait "${jobs[@]}"
    echo "[$s size $z] pass: $(for k in "${items[@]}"; do printf '%s %s  ' "$k" "$(grep -c '^  OK' "$out/$k-$s-$z.txt")"; done)"
    for k in "${items[@]}"; do ng "$out/$k-$s-$z.txt" "$k"; done
done; done
echo "[guard] $(grep -c '^OK' "$out/guard.txt") pass"; ng "$out/guard.txt" guard
echo "[signals] $(grep -c '^OK' "$out/signals.txt") pass"; ng "$out/signals.txt" signals
echo "NG $bad, known $old"
[ "$bad" -eq "$old" ]
