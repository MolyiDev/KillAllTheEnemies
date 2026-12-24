#!/bin/bash
# How many spots of a rock-roofed map the drills fit at (roofsites.luau): tools/ree/roofsites.sh <built map.rbxm>
W=$(mktemp -d)
lune run Assets/effects/mapcrystals/place.luau $1 ${LIGHT:-$HOME/.cache/katm-game-lighting-SpiderCave.rbxl} ${MATERIALS:-Assets/models/Maps/SpiderCave/backup/Matt_2MAPS_12-23-26.rbxl} $W/cave.rbxl $W/spots.json $W/Arena.rbxm 2>/dev/null || exit 1
ree run --harness tools/ree/roofsites.luau --seconds 0.1 --offline --mount ReplicatedStorage/Arena=$W/Arena.rbxm \
	--mount ReplicatedStorage/Shared/Core=src/Game/Shared/Core --mount ReplicatedStorage/Shared/Utils=src/Game/Shared/Utils \
	--mount ReplicatedStorage/GlobalShared=src/Global/Shared --mount ReplicatedStorage/Types=src/Global/Types --mount ReplicatedStorage/Data=src/Global/Data \
	--mount ReplicatedStorage/Packages=Packages --mount ServerScriptService/Server/Utils=src/Game/Server/Utils
rm -rf $W
