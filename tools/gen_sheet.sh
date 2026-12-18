#!/usr/bin/env bash
# Génère UNE planche de sprites via agy (sous-agent image-generator) et la copie dans <dossier>/<anim>.jpg.
# Usage : tools/gen_sheet.sh <dossier art_src> <anim> <N> "<contenu>" <ref1> [ref2]
set -u
dir=$1; anim=$2; n=$3; brief=$4; ref1=$5; ref2=${6:-}
[ -f "$dir/$anim.jpg" ] && exit 0
style=$(sed -n '/^Style commun/,/^$/p' "$dir/briefs.md" | tail -n +2 | tr '\n' ' ')
stamp=$(mktemp); tag="sheet_${anim}_$RANDOM"
agy -p "Invoke the image-generator subagent to create EXACTLY ONE image named ${tag}, using reference images $ref1 ${ref2}. Prompt: $style $n frames: $brief" --model gemini-helium-medium --mode auto >/dev/null 2>&1
for _ in $(seq 1 60); do
  f=$(find ~/.gemini/antigravity-cli/brain -type f \( -name "*${tag}*" -o -name "*_${anim}_*" \) -newer "$stamp" 2>/dev/null | grep -v tempmedia | head -1)
  [ -n "$f" ] && { sleep 3; cp "$f" "$dir/$anim.jpg"; echo "ok $anim"; rm -f "$stamp"; exit 0; }
  sleep 10
done
echo "ECHEC $anim"; rm -f "$stamp"; exit 1
