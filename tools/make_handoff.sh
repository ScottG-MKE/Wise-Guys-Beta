#!/bin/bash
# Rebuilds the handoff pack: source-only zip (no exe, no Godot cache) + HANDOFF.md + AI_PROMPT.md
set -e
SRC=/home/user/mib
OUT=/mnt/project-files/wise-guys/handoff
STAGE=$(mktemp -d)/WiseGuys_source
mkdir -p "$STAGE" "$OUT"
cd "$SRC"
cp -r project.godot export_presets.cfg icon.svg icon.svg.import README.md DESIGN.md HANDOFF.md AI_PROMPT.md scenes scripts dev audio models textures "$STAGE"/
mkdir -p "$STAGE/tools" && cp /home/user/tools/*.py /home/user/tools/make_handoff.sh "$STAGE/tools/"
(cd "$(dirname "$STAGE")" && rm -f "$OUT/WiseGuys_source.zip" && zip -qr "$OUT/WiseGuys_source.zip" WiseGuys_source -x '*/__pycache__/*' '*/.godot/*')
cp HANDOFF.md AI_PROMPT.md "$OUT"/
ls -la "$OUT"
