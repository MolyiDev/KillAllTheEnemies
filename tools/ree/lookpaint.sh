#!/bin/sh
# Films a cosmetic repainted by the game's own code offline (tools/ree/LookPaint.luau). From the repo root:
#   tools/ree/lookpaint.sh <Look model name> '<Sets JSON: [["Red","Black","Gold"], ...]>' <out dir> [seconds] [every]
# The equipment's meshes are private: each MeshPart's MeshId is swapped for its local copy in
# Assets/models/Equipment/meshes (fetch_meshes.py). Writes <out>/video.mp4 and <out>/sheet.png.
LOOK="$1"; SETS="$2"; OUT="$3"; SECONDS_="${4:-4}"; EVERY="${5:-1.2}"
MODEL="$(realpath Assets/models/Equipment/equipment_models.rbxm)"
MESHES="$(realpath Assets/models/Equipment/meshes)"
CONTENT=$(ls -d ~/.var/app/org.vinegarhq.Vinegar/data/vinegar/versions/*/content | head -1)
REC="$OUT/record"
mkdir -p "$REC"
CTX="{\"Model\":\"$MODEL\",\"Look\":\"$LOOK\",\"Sets\":$SETS,\"Every\":$EVERY}"
MOUNTS="--mount ReplicatedStorage/Packages=Packages --mount ReplicatedStorage/Types=src/Global/Types
	--mount ReplicatedStorage/Data=src/Global/Data --mount ReplicatedStorage/GlobalShared=src/Global/Shared
	--mount ReplicatedStorage/GlobalClient=src/Global/Client"
# shellcheck disable=SC2086
ree record --harness tools/ree/LookPaint.luau --out "$REC" --seconds "$SECONDS_" --viewport 900x700 --offline \
	--context "$CTX" $MOUNTS > "$OUT/ree.log" 2>&1 || { tail -3 "$OUT/ree.log"; exit 1; }
grep -o '"errors":[1-9][0-9]*' "$OUT/ree.log" && grep -o '"message":"[^"]*"' "$OUT/ree.log" | head -5
# shellcheck disable=SC2086
SETS_ARGS=$(ree run --harness tools/ree/LookPaint.luau --seconds 0.02 --offline --context "$CTX" $MOUNTS 2>&1 \
	| grep -o 'MESHPART [^ ]* rbxassetid://[0-9]*' | awk -v d="$MESHES" \
	'{sub("rbxassetid://","",$3); path=$2; sub("^Workspace\\.","",path); printf "--set %s.MeshId=file://%s/%s ", path, d, $3}')
echo "$SETS_ARGS" > "$OUT/sets.txt"
# shellcheck disable=SC2086
ROR_ROBLOX_CONTENT="$CONTENT" ror video "$REC/scene.rbxm" --no-service --offline --playback "$REC/playback.json" \
	--camera-track "$REC/camera.json" --duration "$SECONDS_" --sheet ${SHEET:-12} $SETS_ARGS --size 900x700 \
	--out "$OUT" > "$OUT/ror.log" 2>&1 || { tail -5 "$OUT/ror.log"; exit 1; }
echo "$OUT"
