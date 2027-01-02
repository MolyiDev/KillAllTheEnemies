-- Ground warnings (GDD 11, 14): exactly the area an enemy attack will hit, drawn for its whole wind-up and then its
-- hit. The server sends the hitbox itself (EnemyAttacksService); draw that and nothing else.
--
-- A warning lies on the floors it covers (TelegraphCore's footprint, flooded on this client's own bake of the nav
-- grid), cut into flat pieces, one per run of floor at one height, each showing its slice of the shape's texture. A
-- Texture tiles, so no piece is ever wider than the picture it shows. How it looks (the pictures, the pieces, the pop,
-- pulse, heat and flash) is GlobalClient/Utils/floorWarning, which a player's own warnings draw with too; this owns
-- the colours that say it is an enemy's, the cutting over the floor and the hit. What it throws besides (pixels, bricks, light) is Client/Utils/telegraphFx, at
-- points picked on those pieces, so nothing is drawn past the floor the hit covers.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
-- Through PlayerScripts, the copy that runs (see HudController).
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorldRef = require(ReplicatedStorage.GlobalShared.ECS.References.EnemyWorldRef)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local GiantCore = require(ReplicatedStorage.Shared.Core.GiantCore)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local TelegraphCore = require(ReplicatedStorage.Shared.Core.TelegraphCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local coreLava = require(script.Parent.Parent.Utils.coreLava)
local telegraphFx = require(script.Parent.Parent.Utils.telegraphFx)
local doomsdayFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.doomsdayFx)
local floorMap = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.floorMap)
local floorWarning = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.floorWarning)
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local ServerNetworkEnemies = Network.Server.Enemies

local TelegraphsFolder = Workspace:WaitForChild("Telegraphs")

local TelegraphController = {}

-- A warning shown for a body's attack (casterId, ETelegraphs kind, centre, yaw, size, width, seconds, the warning's id):
-- what the body throws, dives or runs down onto it is drawn by whoever listens (EnemiesController, a mummy's moves).
TelegraphController.OnShown = Signal.new()
-- (id): a warning taken back before its time (its caster thrown off its blow, or killed), after OnShown gave it.
TelegraphController.OnTakenBack = Signal.new()

-- Measured against the map's floors (VFX.md section 15): red vanishes on the track, and violet is the hits' colour.
-- Above 1 brightens a Texture, the way a Decal's Color3 does.
-- selene: allow(roblox_incorrect_color3_new_bounds)
local COLOR = Color3.new(1.5, 0.18, 0.65)
-- A boss's: purple, so a player tells the heavier hit apart at a glance. Measured the same way: it reads on every floor
-- better than COLOR does, and apart from COLOR by a deltaE of 30 at the sweep's density.
-- selene: allow(roblox_incorrect_color3_new_bounds)
local BOSS_COLOR = Color3.new(0.6, 0.15, 1.5)
local WHITE_HOT = floorWarning.WHITE_HOT
local IMAGES = floorWarning.IMAGES
local Look = floorWarning.Look
local CANCEL_COLOR = Color3.new(0.55, 0.5, 0.55)

local Tune = table.freeze({
	-- What baking the nav grid takes of a frame, and while the loading screen covers it.
	BAKE_SECONDS = 0.004,
	BAKE_COVERED_SECONDS = 0.012,
	-- Over lava (overLava): its marks' heights in steps, never higher over the floor than this, looked for this near a cell's corners.
	LAVA_STEP = 0.35,
	LAVA_MOST = 8,
	-- Past a cell's own corner by what a place is rounded by (reusableMarks).
	LAVA_CORNER = 0.9,
	-- What lies this little under the highest of a mark there takes its height: one whole shape over platforms and the lava between them, never shreds of
	-- it at the height of each.
	LAVA_FLAT = 2.6,
	-- Trim: a part this thin or thinner, lying flat, whose top is at most SKIN_REACH above a floor. The pitch's grass,
	-- stripes and lines stand 0.1-0.4 above the slab enemies walk on.
	SKIN_MAX_THICKNESS = 1,
	SKIN_REACH = 1,
	-- A rotated shape samples the floor finer, since its cells cross the grid's.
	FINE_STEP = 1,
	-- Floors this close in height are one piece, at the highest of them: the map's slabs differ by tenths.
	MERGE_HEIGHT = 0.3,
	-- A boss's warning throbs deeper than floorWarning's own pulse.
	BOSS_GLOW_PULSE = 0.6,
	-- An ended warning still this far from its hit was taken back (its exploder died).
	CANCEL_MARGIN = 0.12,
	CANCEL_SECONDS = 0.22,
	-- A rolling shockwave dims its area so the front is what reads.
	ROLL_BODY_TRANSPARENCY = 0.6,
	ROLL_FADE_SECONDS = 0.2,
	-- A line its blow runs down goes from white-hot to this share of it, over this long, as the blow comes in.
	RUN_HEAT = 0.15,
	RUN_COOLS = 0.14,
	-- The blast shake: SHAKE at its centre, falling off with the square of the distance to nothing FELT_RADII radii
	-- out, so only a blast the player stood in or beside is felt, and a crowd going off across the arena is not.
	SHAKE = 3,
	SHAKE_ROUGHNESS = 0.4,
	SHAKE_SECONDS = 0.3,
	FELT_RADII = 2.5,
	-- The blow's sound: a bag of takes under Sounds.Enemies.Attacks. An explosion this wide or wider is the big one.
	BLOW_GROUP = "Enemies.Attacks",
	BIG_BLAST_SIZE = 15,
	-- Pieces kept for reuse.
	-- A giant's Lock lies in some 1,200 over broken ground: with fewer kept, hundreds were made and thrown away in its frame.
	POOL_SIZE = 1200,
	-- Glowing pixels rising off the rim as it appears, per stud of outline. None after: a boss's dozen warnings at once boiled
	-- with hundreds, and the floor alone tells the time (the user, 2026-12-31).
	RIM_MOTES_POP = 0.3,
	-- Rim pixels sit this far inside the outline, on its bright band.
	RIM_INSET = 0.3,
	-- The landing: pixels out of the floor, per square stud of what it covers, within a range. A shockwave throws them along its
	-- front as it rolls, with stud bricks knocked loose, per stud of front a second.
	SPRAY_PER_AREA = 0.04,
	SPRAY_MIN = 3,
	SPRAY_MAX = 10,
	-- An explosion throws this many times what a slam does: the biggest moment an ordinary enemy has.
	BLAST_SHARE = 1.6,
	FRONT_SPRAY = 2,
	FRONT_BRICKS = 0.25,
	-- A shockwave's slam where it starts, before its front rolls out.
	RING_SLAM_RADIUS = 5,
	-- Grey pixels off the rim of a warning taken back, per stud of outline.
	FIZZLE_PER_STUD = 0.3,
	FIZZLE_MAX = 20,
	-- A point on a floor is looked for this many times its count before giving up (off a wall, past a ledge).
	TRIES = 2,
	-- The floor's colour where it cannot be found.
	NO_FLOOR_COLOR = Color3.fromRGB(160, 160, 160),
})

local MAX_LAYERS = ArenaCore.MAX_LAYERS

local EState = table.freeze({
	WindUp = 1,
	Impact = 2,
	Rolling = 3,
	Cancelled = 4,
})

type TPiece = floorWarning.TPiece

type TTelegraph = {
	Kind: number,
	Color: Color3,
	GlowPulse: number,
	Frame: CFrame,
	Size: number,
	Width: number,
	Duration: number,
	Speed: number,
	-- nil for a boss's: it voices its own blows on its moves (BossController), and a second sound would stack on them.
	Blow: string?,
	IsExplosion: boolean,
	-- A giant's: its pixels keep off the lens (telegraphFx).
	IsGiant: boolean,
	Palette: number,
	-- The length of its outline, and what is owed to its rim and its front (a fraction carries over): pixels, and a
	-- rolling shockwave's bricks.
	Perimeter: number,
	FrontDebt: number,
	BrickDebt: number,
	-- The floor's colour at its centre, read as it lands: its dust.
	Dust: Color3,
	Elapsed: number,
	Phase: number,
	State: number,
	StateElapsed: number,
	-- Per piece, flat: x0, x1, z0, z1 in the warning's frame, and its height above the centre.
	Rects: { number },
	Bodies: { TPiece },
	Sweeps: { TPiece },
	SweepImage: string,
}

local active: { [number]: TTelegraph } = {}
local pool: { TPiece } = {}
local selfRoot: BasePart? = nil
-- Whether the arena's bake has been started: once, as this player's first body comes in (bakeArena).
local isBakeStarted = false
-- The last bake begun, still going or over.
local baking: thread? = nil
-- Per nav node, the top of the trim lying on it, where that is above the floor: what a warning must lie on to be seen.
local skin: { [number]: number } = {}
-- Per nav node, the colour of what lies on top there (its trim, stamped at the bake, else what a ray down met the
-- first time a brick was knocked out of it): the map never changes, so a node is looked at once.
local floorColors: { [number]: Color3 } = {}
local random = Random.new()

-- Reused by every build.
local reusableFootprint: { [number]: boolean } = {}
local reusableXs: { number } = {}
local reusableZs: { number } = {}
local reusableCounts: { number } = {}
local reusableHeights: { number } = {}
local reusableUsed: { boolean } = {}
local reusableOutside: { boolean } = {}
local reusableStrip: { number } = {}
-- What the lava stands at by the half stud (a whole one lifts the mark off the floor in more places), false where there is none: each cell asks at
-- five places, and the next one at four of the same. All of the Shattered
-- Giant's lock asked anew was 285 of a phone's ms in one frame.
local reusableMarks: { [number]: number | false } = {}
-- Points on a warning's floor handed to telegraphFx, with the floor's height and colour under each.
local reusablePoints: { Vector3 } = {}
local reusableFloors: { number } = {}
local reusableColors: { Color3 } = {}

-- ============================== Pieces ==============================

local function takePiece(image: string): TPiece
	local taken = table.remove(pool) or floorWarning.NewPiece(image)
	taken.Texture.Texture = image
	if taken.Transparency ~= 0 then
		taken.Transparency = 0
		taken.Texture.Transparency = 0
	end
	return taken
end

local function showPiece(piece: TPiece, isShown: boolean)
	floorWarning.ShowPiece(piece, isShown, TelegraphsFolder)
end

local function releasePiece(piece: TPiece)
	showPiece(piece, false)
	if #pool >= Tune.POOL_SIZE then
		piece.Part:Destroy()
		return
	end

	table.insert(pool, piece)
end

local placePiece = floorWarning.PlacePiece
local mapTexture = floorWarning.MapTexture
local imageRect = floorWarning.ImageRect
local fillRect = floorWarning.FillRect
local bodyImage = floorWarning.BodyImage
local sweepImage = floorWarning.SweepImage

-- Grid lines over [min, max] every `step`, on the lattice `phase + k * step`, clipped to the ends.
local function gridLines(out: { number }, min: number, max: number, step: number, phase: number): number
	table.clear(out)
	out[1] = min
	local count = 1
	local line = phase + (math.floor((min - phase) / step) + 1) * step
	while line < max - 1e-3 do
		count += 1
		out[count] = line
		line += step
	end

	count += 1
	out[count] = max
	return count
end

-- Columns i0..i1 x rows j0..j1 taken for one piece at `height`: each cell an unused floor that high, or outside the shape (its
-- picture is clear there, so any piece may cover it). Returns the highest of them and `top`, nil with nothing taken when a
-- cell is neither.
local function takeStrip(
	nx: number,
	i0: number,
	i1: number,
	j0: number,
	j1: number,
	height: number,
	top: number
): number?
	local found = 0
	for j = j0, j1 do
		for cell = (j - 1) * nx + i0, (j - 1) * nx + i1 do
			if reusableOutside[cell] then continue end
			local base = (cell - 1) * MAX_LAYERS
			local slot = 0
			for k = base + 1, base + reusableCounts[cell] do
				if not reusableUsed[k] and math.abs(reusableHeights[k] - height) <= Tune.MERGE_HEIGHT then
					slot = k
					break
				end
			end
			if slot == 0 then return nil end
			found += 1
			reusableStrip[found] = slot
		end
	end

	for index = 1, found do
		local slot = reusableStrip[index]
		reusableUsed[slot] = true
		top = math.max(top, reusableHeights[slot])
	end

	return top
end

-- What a mark lies on at (x, z) over the floor at `height`: the lava there, its crust or a giant's shelf, in steps, so that it
-- is still cut into few pieces. By the cell's corners too: the edge of what stands beside it would show through the mark.
local function overLava(markAt: (number, number) -> number?, x: number, z: number, height: number): number
	local highest = height
	for corner = 0, 4 do
		local aside = if corner == 0 then 0 else Tune.LAVA_CORNER
		local atX, atZ = (x + (corner % 2 * 2 - 1) * aside) * 2 // 1, (z + (corner // 3 * 2 - 1) * aside) * 2 // 1
		local key = atX * 8192 + atZ
		local top = reusableMarks[key]
		if top == nil then
			top = markAt((atX + 0.5) / 2, (atZ + 0.5) / 2) or false
			reusableMarks[key] = top
		end
		if top and top > highest and top - height < Tune.LAVA_MOST then highest = top end
	end

	return height + math.ceil((highest - height) / Tune.LAVA_STEP) * Tune.LAVA_STEP
end

-- Cuts the warning into as few pieces as its floors allow: the picture's extent in cells (the nav grid's own cells
-- when it is not turned, finer when it is), each cell kept at every covered floor under it; then from each unused
-- floor a rectangle grows in all four directions while every cell it takes is a floor at that height or outside the
-- shape. Every seam is a place where a wall, a step or a ledge really is: on open ground a warning is ONE piece.
-- Fills `rects` (x0, x1, z0, z1, dy per piece).
local function buildRects(kind: number, center: Vector3, yaw: number, size: number, width: number, rects: { number })
	local nav = ArenaCore.Nav
	local x0, x1, z0, z1 = imageRect(kind, size, width, 1)
	table.clear(reusableFootprint)
	local floorY = TelegraphCore.Footprint(nav, kind, center :: any, yaw, size, width, reusableFootprint)
	local isAligned = yaw == 0
	local step = if isAligned then ArenaCore.CELL_SIZE else Tune.FINE_STEP
	local phaseX = if nav and isAligned then nav.OriginX - nav.CellSize / 2 - center.X else x0
	local phaseZ = if nav and isAligned then nav.OriginZ - nav.CellSize / 2 - center.Z else z0
	local nx = gridLines(reusableXs, x0, x1, step, phaseX) - 1
	local nz = gridLines(reusableZs, z0, z1, step, phaseZ) - 1
	local reach = step * 0.7072
	local c, s = math.cos(yaw), math.sin(yaw)
	-- Read once here, not once a cell: a boss's warning is thousands of cells, and a call into another module or a
	-- field of the grid a cell was most of the loop.
	local distance = TelegraphCore.Distance
	local centerX, centerY, centerZ = center.X, center.Y, center.Z
	local originX, originZ, cellSize, gridWidth, gridDepth = 0, 0, 1, 0, 0
	local firstNodes: buffer?, layerCounts: buffer?, nodeHeights: buffer? = nil, nil, nil
	if nav then
		originX, originZ, cellSize, gridWidth, gridDepth = nav.OriginX, nav.OriginZ, nav.CellSize, nav.Width, nav.Depth
		firstNodes, layerCounts, nodeHeights = nav.CellFirstNode, nav.CellLayerCount, nav.NodeHeight
	end
	-- Asked once: with no lava on the map a cell costs what it did.
	local markAt = coreLava.Marks()

	table.clear(reusableCounts)
	table.clear(reusableHeights)
	table.clear(reusableUsed)
	table.clear(reusableOutside)
	table.clear(reusableMarks)
	for j = 1, nz do
		local z = (reusableZs[j] + reusableZs[j + 1]) / 2
		for i = 1, nx do
			local cell = (j - 1) * nx + i
			local base = (cell - 1) * MAX_LAYERS
			local x = (reusableXs[i] + reusableXs[i + 1]) / 2
			reusableCounts[cell] = 0
			local isOutside = distance(kind, size, width, x, z) > reach
			reusableOutside[cell] = isOutside
			if isOutside then continue end
			if not firstNodes or not layerCounts or not nodeHeights or not floorY then
				reusableCounts[cell] = 1
				reusableHeights[base + 1] = centerY
				continue
			end

			-- The frame's local (x, z) in the world, then the nav cell under it.
			local wx, wz = centerX + x * c + z * s, centerZ - x * s + z * c
			local cx = math.floor((wx - originX) / cellSize + 0.5)
			local cz = math.floor((wz - originZ) / cellSize + 0.5)
			if cx < 0 or cx >= gridWidth or cz < 0 or cz >= gridDepth then continue end
			local navCell = cz * gridWidth + cx
			local first = buffer.readu32(firstNodes, navCell * 4)
			local count = 0
			for node = first, first + buffer.readu8(layerCounts, navCell) - 1 do
				if not reusableFootprint[node] then continue end
				count += 1
				local height = skin[node] or buffer.readf32(nodeHeights, node * 4)
				if markAt then height = overLava(markAt, wx, wz, height) end
				reusableHeights[base + count] = height
			end

			reusableCounts[cell] = count
		end
	end

	if markAt then
		local highest = -math.huge
		for cell, count in reusableCounts do
			for k = 1, count do
				highest = math.max(highest, reusableHeights[(cell - 1) * MAX_LAYERS + k])
			end
		end
		for cell, count in reusableCounts do
			for k = 1, count do
				local slot = (cell - 1) * MAX_LAYERS + k
				if highest - reusableHeights[slot] < Tune.LAVA_FLAT then reusableHeights[slot] = highest end
			end
		end
	end

	table.clear(rects)
	local written = 0
	for j = 1, nz do
		for i = 1, nx do
			local cell = (j - 1) * nx + i
			local base = (cell - 1) * MAX_LAYERS
			for k = 1, reusableCounts[cell] do
				if reusableUsed[base + k] then continue end
				reusableUsed[base + k] = true
				local height = reusableHeights[base + k]
				local top = height
				local i0, i1, j0, j1 = i, i, j, j
				-- A way that is blocked stays so: the piece only gets wider across it, and no floor is ever given back.
				local canEast, canWest, canSouth, canNorth = true, true, true, true
				while canEast or canWest or canSouth or canNorth do
					if canEast then
						local taken = if i1 < nx then takeStrip(nx, i1 + 1, i1 + 1, j0, j1, height, top) else nil
						if taken then
							top, i1 = taken, i1 + 1
						else
							canEast = false
						end
					end
					if canWest then
						local taken = if i0 > 1 then takeStrip(nx, i0 - 1, i0 - 1, j0, j1, height, top) else nil
						if taken then
							top, i0 = taken, i0 - 1
						else
							canWest = false
						end
					end
					if canSouth then
						local taken = if j1 < nz then takeStrip(nx, i0, i1, j1 + 1, j1 + 1, height, top) else nil
						if taken then
							top, j1 = taken, j1 + 1
						else
							canSouth = false
						end
					end
					if canNorth then
						local taken = if j0 > 1 then takeStrip(nx, i0, i1, j0 - 1, j0 - 1, height, top) else nil
						if taken then
							top, j0 = taken, j0 - 1
						else
							canNorth = false
						end
					end
				end

				rects[written + 1] = reusableXs[i0]
				rects[written + 2] = reusableXs[i1 + 1]
				rects[written + 3] = reusableZs[j0]
				rects[written + 4] = reusableZs[j1 + 1]
				rects[written + 5] = top - center.Y + Look.LIFT
				written += 5
			end
		end
	end
end

-- ============================== Points ==============================

-- The length of a shape's outline.
local function perimeterOf(kind: number, size: number, width: number): number
	if kind == ETelegraphs.Line then return 2 * (size + width) end
	if kind == ETelegraphs.Cone then return size * (math.rad(width) + 2) end
	return 2 * math.pi * size
end

-- How much floor a shape covers, in square studs.
local function areaOf(kind: number, size: number, width: number): number
	if kind == ETelegraphs.Line then return size * width end
	if kind == ETelegraphs.Cone then return size * size * math.rad(width) / 2 end
	return math.pi * size * size
end

-- A random point (local x, z) on the outline of the shape grown to `reach` from its anchor. The whole outline when
-- `isFront` is false; when it is true, only the edge its fill leads with (a cone's arc, a line's far end).
local function outlinePoint(kind: number, width: number, reach: number, isFront: boolean): (number, number)
	if kind == ETelegraphs.Line then
		local halfWidth = width / 2
		if isFront then return random:NextNumber(-halfWidth, halfWidth), reach end
		local along = random:NextNumber(0, 2 * (reach + width))
		if along < 2 * reach then return if along < reach then -halfWidth else halfWidth, along % reach end
		along -= 2 * reach
		return along % width - halfWidth, if along < width then 0 else reach
	end

	local half = if kind == ETelegraphs.Cone then math.rad(width / 2) else math.pi
	-- A cone's arc against its two straight sides, by length.
	if kind == ETelegraphs.Cone and not isFront and random:NextNumber(0, 2 * half + 2) >= 2 * half then
		local along = random:NextNumber(0, reach)
		local side = if random:NextNumber() < 0.5 then -1 else 1
		return side * math.sin(half) * along, math.cos(half) * along
	end
	local angle = random:NextNumber(-half, half)
	return math.sin(angle) * reach, math.cos(angle) * reach
end

-- A random point (local x, z) spread evenly over the shape.
local function areaPoint(kind: number, size: number, width: number): (number, number)
	if kind == ETelegraphs.Line then return random:NextNumber(-width / 2, width / 2), random:NextNumber(0, size) end
	local reach = size * math.sqrt(random:NextNumber())
	local half = if kind == ETelegraphs.Cone then math.rad(width / 2) else math.pi
	local angle = random:NextNumber(-half, half)
	return math.sin(angle) * reach, math.cos(angle) * reach
end

-- The height above its centre of the piece a warning lies on at local (x, z), nil off its pieces: past a wall or a
-- ledge, or on a deck the hit does not reach.
local function surfaceAt(rects: { number }, x: number, z: number): number?
	for r = 0, #rects - 5, 5 do
		if x >= rects[r + 1] and x <= rects[r + 2] and z >= rects[r + 3] and z <= rects[r + 4] then
			return rects[r + 5]
		end
	end

	return nil
end

-- The colour of the floor at `position`, kept per nav node (floorColors).
local function floorColorAt(position: Vector3): Color3
	local nav = ArenaCore.Nav
	local node = if nav then ArenaCore.NodeAt(nav, position.X, position.Y, position.Z, Tune.SKIN_REACH) else nil
	local known = if node then floorColors[node] else nil
	if known then return known end

	local result = sightCast(position + Vector3.new(0, 1, 0), Vector3.new(0, -3, 0))
	local color = if result then result.Instance.Color else Tune.NO_FLOOR_COLOR
	if node and node ~= ArenaCore.NO_NODE then floorColors[node] = color end
	return color
end

-- Keeps the `found`-th point (local x, z) when it is on the warning's own floor, into reusablePoints, and for the
-- first `bricks` the floor's height and colour there into reusableFloors and reusableColors. Returns whether it was.
local function keepPoint(telegraph: TTelegraph, found: number, bricks: number, x: number, z: number): boolean
	local dy = surfaceAt(telegraph.Rects, x, z)
	if not dy then return false end

	local point = telegraph.Frame * Vector3.new(x, dy, z)
	reusablePoints[found] = point
	if found <= bricks then
		reusableFloors[found] = point.Y - Look.LIFT
		reusableColors[found] = floorColorAt(point)
	end
	return true
end

-- Up to `count` points on the warning's outline grown to `reach` (`isFront` as outlinePoint takes it), kept as
-- keepPoint keeps them. Returns how many.
local function gatherOutline(
	telegraph: TTelegraph,
	count: number,
	bricks: number,
	reach: number,
	isFront: boolean
): number
	local kind, width = telegraph.Kind, telegraph.Width
	local found = 0
	for _ = 1, count * Tune.TRIES do
		if found >= count then break end
		local x, z = outlinePoint(kind, width, reach, isFront)
		if keepPoint(telegraph, found + 1, bricks, x, z) then
			found += 1
		end
	end

	return found
end

-- Up to `count` points spread over the warning, kept as keepPoint keeps them. Returns how many.
local function gatherArea(telegraph: TTelegraph, count: number): number
	local kind, size, width = telegraph.Kind, telegraph.Size, telegraph.Width
	local found = 0
	for _ = 1, count * Tune.TRIES do
		if found >= count then break end
		local x, z = areaPoint(kind, size, width)
		if keepPoint(telegraph, found + 1, 0, x, z) then
			found += 1
		end
	end

	return found
end

-- Pixels owed to `debt` after `seconds` at `perSecond`, thinned by distance; the fraction carries to the next frame.
local function owed(debt: number, perSecond: number, seconds: number, share: number): (number, number)
	debt += perSecond * seconds * share
	local whole = math.floor(debt)
	return whole, debt - whole
end

-- ============================== Juice ==============================

-- The middle of the warning, to judge its distance from the camera by: a line's frame sits on its start.
local function middleOf(telegraph: TTelegraph): Vector3
	if telegraph.Kind ~= ETelegraphs.Line then return telegraph.Frame.Position end
	return telegraph.Frame * Vector3.new(0, 0, telegraph.Size / 2)
end

-- A warning appears: its rim's pixels pop up all round, and a round one opens a square ring from its centre.
local function appear(telegraph: TTelegraph)
	local center = middleOf(telegraph)
	local share = telegraphFx.Share(center)
	if share <= 0 then return end

	local kind = telegraph.Kind
	if kind == ETelegraphs.Circle or kind == ETelegraphs.Ring then
		telegraphFx.Ping(telegraph.Palette, center, telegraph.Size)
	end
	local count = math.floor(telegraph.Perimeter * Tune.RIM_MOTES_POP * share)
	local found = gatherOutline(telegraph, count, 0, telegraph.Size - Tune.RIM_INSET, false)
	telegraphFx.Motes(telegraph.Palette, reusablePoints, found, telegraph.IsGiant)
end

-- Where the blow lands: the shape's centre, or a line's far end (its frame sits on its start), where a charge stops.
local function landingOf(telegraph: TTelegraph): Vector3
	if telegraph.Kind ~= ETelegraphs.Line then return telegraph.Frame.Position end
	return telegraph.Frame * Vector3.new(0, 0, telegraph.Size)
end

-- The blow lands: the floor lit, a square shock on a round one, an explosion's heart, pixels shooting out of the
-- whole area. A shockwave slams only where it starts; its front does the
-- rest as it rolls (roll).
local function burst(telegraph: TTelegraph)
	local center = landingOf(telegraph)
	local kind = telegraph.Kind
	local isRing = kind == ETelegraphs.Ring
	local radius = if isRing
		then math.min(telegraph.Size, Tune.RING_SLAM_RADIUS)
		elseif kind == ETelegraphs.Line then telegraph.Width
		else telegraph.Size
	local hasShock = isRing or kind == ETelegraphs.Circle
	telegraph.Dust = floorColorAt(center)
	if not telegraphFx.Land(telegraph.Palette, center, radius, hasShock, telegraph.IsExplosion) then return end
	if isRing then return end

	local share = telegraphFx.Share(center) * (if telegraph.IsExplosion then Tune.BLAST_SHARE else 1)
	local area = areaOf(kind, telegraph.Size, telegraph.Width)
	local sprays = math.ceil(math.clamp(area * Tune.SPRAY_PER_AREA, Tune.SPRAY_MIN, Tune.SPRAY_MAX) * share)
	telegraphFx.Spray(
		telegraph.Palette,
		reusablePoints,
		gatherArea(telegraph, sprays),
		telegraph.Dust,
		telegraph.IsGiant
	)
end

-- One frame of a shockwave's front at `reach` from its centre, or of a blow's that far down its line: pixels and dust
-- kicked up all along it, and bricks torn out of the floor it rolls over.
local function roll(telegraph: TTelegraph, reach: number, dt: number)
	local isLine = telegraph.Kind == ETelegraphs.Line
	local center = if isLine then telegraph.Frame * Vector3.new(0, 0, reach) else telegraph.Frame.Position
	local share = telegraphFx.Share(center)
	if share <= 0 or reach <= 0 then return end

	local front = if isLine then telegraph.Width else 2 * math.pi * reach
	local sprays
	sprays, telegraph.FrontDebt = owed(telegraph.FrontDebt, front * Tune.FRONT_SPRAY, dt, share)
	local bricks
	bricks, telegraph.BrickDebt = owed(telegraph.BrickDebt, front * Tune.FRONT_BRICKS, dt, share)
	local count = math.max(sprays, bricks)
	if count == 0 then return end

	local found = gatherOutline(telegraph, count, bricks, reach, isLine)
	telegraphFx.Bricks(reusablePoints, reusableFloors, reusableColors, math.min(bricks, found), center)
	telegraphFx.Spray(telegraph.Palette, reusablePoints, math.min(sprays, found), telegraph.Dust, telegraph.IsGiant)
end

-- A warning taken back: its rim's pixels go grey and sink.
local function fizzle(telegraph: TTelegraph)
	local share = telegraphFx.Share(middleOf(telegraph))
	if share <= 0 then return end

	local count = math.ceil(math.min(telegraph.Perimeter * Tune.FIZZLE_PER_STUD, Tune.FIZZLE_MAX) * share)
	local found = gatherOutline(telegraph, count, 0, telegraph.Size - Tune.RIM_INSET, false)
	telegraphFx.Fizzle(reusablePoints, found, telegraph.IsGiant)
end

-- ============================== Telegraphs ==============================

-- Lays the body's picture at `scale` on every body piece.
local function mapBodies(telegraph: TTelegraph, scale: number)
	local ix0, ix1, iz0, iz1 = imageRect(telegraph.Kind, telegraph.Size, telegraph.Width, scale)
	local rects = telegraph.Rects
	for index, piece in telegraph.Bodies do
		local r = (index - 1) * 5
		mapTexture(piece.Texture, rects[r + 2], rects[r + 4], ix0, ix1, iz0, iz1)
	end
end

-- Shows the sweep's picture over [ix0, ix1] x [iz0, iz1]: each sweep piece is its body piece cut to the picture, so
-- the picture never tiles, and hidden where they do not meet. `from`: nothing of it before this far down a line.
local function mapSweeps(telegraph: TTelegraph, ix0: number, ix1: number, iz0: number, iz1: number, from: number?)
	local rects = telegraph.Rects
	local least = math.max(iz0, from or iz0)
	local isEmpty = ix1 - ix0 < 0.05 or iz1 - iz0 < 0.05
	for index, piece in telegraph.Sweeps do
		local r = (index - 1) * 5
		local x0, x1 = math.max(rects[r + 1], ix0), math.min(rects[r + 2], ix1)
		local z0, z1 = math.max(rects[r + 3], least), math.min(rects[r + 4], iz1)
		if isEmpty or x1 - x0 < 0.02 or z1 - z0 < 0.02 then
			showPiece(piece, false)
			continue
		end

		placePiece(piece, telegraph.Frame, x0, x1, z0, z1, rects[r + 5] + Look.SWEEP_LIFT)
		mapTexture(piece.Texture, x1, z1, ix0, ix1, iz0, iz1)
		showPiece(piece, true)
	end
end

-- A line's outline from `reach` studs down it on: what the blow running down it has passed is no longer warned of.
local function wipeBodies(telegraph: TTelegraph, reach: number)
	local ix0, ix1, iz0, iz1 = imageRect(telegraph.Kind, telegraph.Size, telegraph.Width, 1)
	local rects = telegraph.Rects
	for index, piece in telegraph.Bodies do
		local r = (index - 1) * 5
		local z0, z1 = math.max(rects[r + 3], reach), rects[r + 4]
		if z1 - z0 < 0.02 then
			showPiece(piece, false)
			continue
		end
		placePiece(piece, telegraph.Frame, rects[r + 1], rects[r + 2], z0, z1, rects[r + 5])
		mapTexture(piece.Texture, rects[r + 2], z1, ix0, ix1, iz0, iz1)
	end
end

local paint = floorWarning.Paint

local function finish(id: number)
	local telegraph = active[id]
	if not telegraph then return end
	active[id] = nil
	coreLava.Unshade(id)
	for _, piece in telegraph.Bodies do
		releasePiece(piece)
	end

	for _, piece in telegraph.Sweeps do
		releasePiece(piece)
	end
end

local function shakeForBlast(telegraph: TTelegraph)
	local root = selfRoot
	if not root then return end
	local distance = (root.Position - landingOf(telegraph)).Magnitude
	local felt = 1 - distance / (telegraph.Size * Tune.FELT_RADII)
	if felt <= 0 then return end
	CameraController.Shake(Tune.SHAKE * felt * felt, Tune.SHAKE_ROUGHNESS, Tune.SHAKE_SECONDS)
end

-- The wind-up has run out: a shockwave starts rolling, a blow that runs down its line starts down it, anything else lands.
local function strike(telegraph: TTelegraph)
	if telegraph.Kind == ETelegraphs.Line and telegraph.Speed > 0 then
		telegraph.StateElapsed = 0
		telegraph.State = EState.Rolling
		telegraph.FrontDebt = 0
		telegraph.Dust = floorColorAt(telegraph.Frame.Position)
		return
	end
	shakeForBlast(telegraph)
	-- A Lich's guards standing in it flinch from it (they cannot be hurt).
	doomsdayFx.Struck(landingOf(telegraph), telegraph.Size)
	local blow = telegraph.Blow
	if blow then SoundsCore.PlayWorldRandom(Tune.BLOW_GROUP, blow, telegraph.Frame.Position) end
	burst(telegraph)
	telegraph.StateElapsed = 0
	if telegraph.Kind == ETelegraphs.Ring then
		telegraph.State = EState.Rolling
		telegraph.FrontDebt = 0
		for _, piece in telegraph.Sweeps do
			piece.Texture.Texture = IMAGES.Ring
		end
		return
	end

	telegraph.State = EState.Impact
	mapSweeps(telegraph, 0, 0, 0, 0)
end

-- Draws a warning: `size` and `width` as TelegraphCore.Distance takes them, `center` on the floor it was cast on,
-- in the boss's colour when a boss cast it, sounding as a blast when it is an explosion's. Replaces any warning
-- already shown under `id`. `isGiant`: a giant of the pool's.
function TelegraphController.Show(
	id: number,
	kind: number,
	center: Vector3,
	yaw: number,
	size: number,
	width: number,
	seconds: number,
	speed: number,
	isBoss: boolean,
	isExplosion: boolean,
	isGiant: boolean?
)
	finish(id)
	if kind == ETelegraphs.Cone then width = TelegraphCore.ConeAngle(width) end

	local rects = {}
	buildRects(kind, center, yaw, size, width, rects)
	coreLava.Shade(id, kind, center, yaw, size, width)
	local count = #rects // 5
	local telegraph: TTelegraph = {
		Kind = kind,
		Color = if isBoss then BOSS_COLOR else COLOR,
		GlowPulse = if isBoss then Tune.BOSS_GLOW_PULSE else Look.GLOW_PULSE,
		Frame = TelegraphCore.Frame(center, yaw),
		Size = size,
		Width = width,
		Duration = math.max(seconds, 0.05),
		Speed = speed,
		IsExplosion = isExplosion,
		IsGiant = isGiant == true,
		Palette = if isBoss then telegraphFx.BOSS else telegraphFx.ORDINARY,
		Perimeter = perimeterOf(kind, size, width),
		FrontDebt = 0,
		BrickDebt = 0,
		Dust = Tune.NO_FLOOR_COLOR,
		Blow = if isBoss
			then nil
			elseif kind == ETelegraphs.Ring then "Shockwave"
			elseif not isExplosion then "Slam"
			elseif size >= Tune.BIG_BLAST_SIZE then "ExplodeBig"
			else "ExplodeSmall",
		Elapsed = 0,
		Phase = 0,
		State = EState.WindUp,
		StateElapsed = 0,
		Rects = rects,
		Bodies = table.create(count),
		Sweeps = table.create(count),
		SweepImage = sweepImage(kind, width),
	}

	local body = bodyImage(kind, size, width)
	for index = 1, count do
		local r = (index - 1) * 5
		local piece = takePiece(body)
		placePiece(piece, telegraph.Frame, rects[r + 1], rects[r + 2], rects[r + 3], rects[r + 4], rects[r + 5])
		telegraph.Bodies[index] = piece
		telegraph.Sweeps[index] = takePiece(telegraph.SweepImage)
	end

	mapBodies(telegraph, Look.POP_SCALE)
	paint(telegraph.Bodies, telegraph.Color, 1)
	for _, piece in telegraph.Bodies do
		showPiece(piece, true)
	end

	active[id] = telegraph
	appear(telegraph)
end

-- Warning `id` lands with the blow sound `name` (Tune.BLOW_GROUP) in place of its shape's.
function TelegraphController.SetBlow(id: number, name: string)
	local telegraph = active[id]
	if telegraph then telegraph.Blow = name end
end

-- The server says a warning is over. Far from its hit it was taken back and greys out; near it, it lands now if it
-- has not already. A rolling shockwave runs out on its own.
function TelegraphController.End(id: number)
	local telegraph = active[id]
	if not telegraph or telegraph.State ~= EState.WindUp then return end
	if telegraph.Elapsed < telegraph.Duration - Tune.CANCEL_MARGIN then
		telegraph.State = EState.Cancelled
		telegraph.StateElapsed = 0
		mapSweeps(telegraph, 0, 0, 0, 0)
		fizzle(telegraph)
		TelegraphController.OnTakenBack:Fire(id)
		return
	end

	strike(telegraph)
end

-- One frame of the blow running down a line that was full as it came in at the near end. What it has passed is wiped away,
-- so all that is still drawn still hurts. Returns false once it is at the far end.
local function runDown(telegraph: TTelegraph, dt: number): boolean
	local kind, size, width = telegraph.Kind, telegraph.Size, telegraph.Width
	local reach = telegraph.StateElapsed * telegraph.Speed
	if reach >= size then return false end

	-- White as the blow comes in, then its own colour again: a white sheet outshone what came down it.
	local cooled = math.min(telegraph.StateElapsed / Tune.RUN_COOLS, 1)
	local heat = floorWarning.Heat(0) * (1 - (1 - Tune.RUN_HEAT) * cooled)
	paint(telegraph.Bodies, floorWarning.OutlineTint(telegraph.Color, telegraph.Phase, telegraph.GlowPulse, heat), 0)
	paint(telegraph.Sweeps, floorWarning.FillTint(telegraph.Color, heat), 0)
	wipeBodies(telegraph, reach)
	local ix0, ix1, iz0, iz1 = fillRect(kind, size, width, 1)
	mapSweeps(telegraph, ix0, ix1, iz0, iz1, reach)
	roll(telegraph, reach, dt)
	return true
end

-- One frame of one warning. Returns false once it is done.
local function step(telegraph: TTelegraph, dt: number): boolean
	telegraph.Elapsed += dt
	telegraph.StateElapsed += dt
	local state = telegraph.State

	if state == EState.WindUp then
		local elapsed, duration = telegraph.Elapsed, telegraph.Duration
		local progress = math.clamp(elapsed / duration, 0, 1)
		if elapsed - dt < Look.POP_SECONDS then mapBodies(telegraph, floorWarning.PopScale(elapsed)) end

		telegraph.Phase += 2 * math.pi * floorWarning.PulseHz(progress) * dt
		local heat = floorWarning.Heat(duration - elapsed)
		local color = telegraph.Color
		paint(
			telegraph.Bodies,
			floorWarning.OutlineTint(color, telegraph.Phase, telegraph.GlowPulse, heat),
			floorWarning.PopClear(elapsed)
		)
		paint(telegraph.Sweeps, floorWarning.FillTint(color, heat), 0)

		-- A fill means "this lands when it is full", and a shockwave does not land then: it starts rolling, and only its
		-- front hurts. So its wind-up is the outline alone, and the fill is the front itself (Rolling).
		if telegraph.Kind ~= ETelegraphs.Ring then
			local ix0, ix1, iz0, iz1 = fillRect(telegraph.Kind, telegraph.Size, telegraph.Width, progress)
			mapSweeps(telegraph, ix0, ix1, iz0, iz1)
		end
		if elapsed >= duration then strike(telegraph) end
		return true
	end

	if state == EState.Impact then
		local t = math.clamp(telegraph.StateElapsed / Look.IMPACT_SECONDS, 0, 1)
		local swell, tint, clear = floorWarning.Impact(telegraph.Color, t)
		mapBodies(telegraph, swell)
		paint(telegraph.Bodies, tint, clear)
		return t < 1
	end

	if state == EState.Rolling then
		if telegraph.Kind == ETelegraphs.Line then return runDown(telegraph, dt) end
		local travelled = telegraph.StateElapsed * telegraph.Speed
		local reach = math.min(travelled, telegraph.Size)
		local ix0, ix1, iz0, iz1 = imageRect(ETelegraphs.Ring, reach, 0, 1)
		mapSweeps(telegraph, ix0, ix1, iz0, iz1)
		if travelled < telegraph.Size then roll(telegraph, reach - Tune.RIM_INSET, dt) end
		local fade = math.clamp((travelled - telegraph.Size) / (telegraph.Speed * Tune.ROLL_FADE_SECONDS), 0, 1)
		paint(telegraph.Bodies, telegraph.Color, Tune.ROLL_BODY_TRANSPARENCY + (1 - Tune.ROLL_BODY_TRANSPARENCY) * fade)
		paint(telegraph.Sweeps, WHITE_HOT:Lerp(telegraph.Color, 0.5), fade)
		return fade < 1
	end

	local t = math.clamp(telegraph.StateElapsed / Tune.CANCEL_SECONDS, 0, 1)
	paint(telegraph.Bodies, CANCEL_COLOR, t)
	paint(telegraph.Sweeps, CANCEL_COLOR, t)
	return t < 1
end

-- The client floods warnings over its own copy of the nav grid, baked from the same map the server baked.
-- Stamps one trim part onto the nav nodes under it whose floor it lies on.
local function stampTrim(nav: ArenaCore.TNavGrid, part: BasePart)
	local frame = part.CFrame
	local size = part.Size
	local top = frame.Position.Y + size.Y / 2
	local right, look = frame.RightVector, frame.LookVector
	local reachX = math.abs(right.X) * size.X / 2 + math.abs(look.X) * size.Z / 2
	local reachZ = math.abs(right.Z) * size.X / 2 + math.abs(look.Z) * size.Z / 2
	local cellSize = nav.CellSize
	local cx0 = math.max(math.ceil((frame.Position.X - reachX - nav.OriginX) / cellSize), 0)
	local cx1 = math.min(math.floor((frame.Position.X + reachX - nav.OriginX) / cellSize), nav.Width - 1)
	local cz0 = math.max(math.ceil((frame.Position.Z - reachZ - nav.OriginZ) / cellSize), 0)
	local cz1 = math.min(math.floor((frame.Position.Z + reachZ - nav.OriginZ) / cellSize), nav.Depth - 1)

	for cz = cz0, cz1 do
		for cx = cx0, cx1 do
			local at = Vector3.new(nav.OriginX + cx * cellSize, frame.Position.Y, nav.OriginZ + cz * cellSize)
			local offset = frame:PointToObjectSpace(at)
			if math.abs(offset.X) > size.X / 2 or math.abs(offset.Z) > size.Z / 2 then continue end
			local cell = cz * nav.Width + cx
			local first = buffer.readu32(nav.CellFirstNode, cell * 4)
			for node = first, first + buffer.readu8(nav.CellLayerCount, cell) - 1 do
				local floorY = ArenaCore.NodeHeight(nav, node)
				if top <= floorY or top - floorY > Tune.SKIN_REACH or top < (skin[node] or floorY) then continue end
				skin[node] = top
				floorColors[node] = part.Color
			end
		end
	end
end

-- The client floods warnings over its own copy of the nav grid, baked from the same map the server baked. The bake
-- sees only what can be queried, so trim lying on a floor (CanQuery off, so its curves never touch the grid) is
-- stamped on top of it here: a warning on the floor under the pitch's grass is drawn under the grass.
-- Baked once this player's own body is in, never as Workspace.Arena appears: the map's thousands of parts reach a
-- client over several frames, and a grid baked from half of them ended mid-map, so UnstuckController stood every
-- step past its edge back on it. The server places the map before it spawns anybody, and a client is sent instances
-- in the order they were made, so the body comes after the whole map.
local function bakeArena()
	local arena = Workspace:WaitForChild("Arena", math.huge)
	if not arena then return end
	floorMap.Clear()
	-- Most of each frame while the loading screen is up, a little of it once the player sees the world.
	local rest = ArenaCore.RestAfter(function()
		return if LoadingGate.IsLifted then Tune.BAKE_SECONDS else Tune.BAKE_COVERED_SECONDS
	end)
	ArenaCore.Bake(rest, false)
	local nav = ArenaCore.Nav
	if not nav then return end

	table.clear(skin)
	table.clear(floorColors)
	for index, part in arena:GetDescendants() do
		if index % 64 == 0 then rest() end
		if not part:IsA("BasePart") or part.CanQuery or part.Transparency >= 1 then continue end
		if part.Size.Y > Tune.SKIN_MAX_THICKNESS or math.abs(part.CFrame.UpVector.Y) < 0.99 then continue end
		stampTrim(nav, part)
	end
	local nodeParts = nav.NodeParts
	if nodeParts then floorMap.Set(nav, nodeParts, rest) end
end

-- The ground has changed (DeepController): this client's grid again. The old one answers until the new one is whole.
-- A bake still going is dropped: it reads ground that is gone, and each spends its own share of every frame (eight at
-- once were 50 ms of a phone's, 768 rays).
function TelegraphController.BakeAgain()
	local going = baking
	if going and coroutine.status(going) == "suspended" then task.cancel(going) end
	baking = task.spawn(bakeArena)
end

-- Whether who casts it is a giant of the pool, or something of one's that is a body of its own.
local function isGiantOf(casterId: number): boolean
	local entity = EnemyWorldRef:Search(casterId)
	local data = if entity then EnemyWorld:get(entity, Components.Data) else nil
	return data ~= nil and (GiantCore.IsGiant(data.Id) or GiantCore.IsPart(data.Id))
end

ServerNetworkEnemies.Telegraph.On(
	function(
		id: number,
		kind: number,
		center: Vector3,
		yaw: number,
		size: number,
		width: number,
		seconds: number,
		speed: number,
		isBoss: boolean,
		isExplosion: boolean,
		casterId: number
	)
		TelegraphController.Show(
			id,
			kind,
			center,
			yaw,
			size,
			width,
			seconds,
			speed,
			isBoss,
			isExplosion,
			isBoss and isGiantOf(casterId)
		)
		if casterId ~= 0 then
			TelegraphController.OnShown:Fire(casterId, kind, center, yaw, size, width, seconds, id)
		end
	end
)

ServerNetworkEnemies.TelegraphEnded.On(TelegraphController.End)

TelegraphController.OnStart = function()
	RunService.PreRender:Connect(frameLabel("TelegraphController", function(dt: number)
		telegraphFx.BeginFrame(TimeCore.TimeScale * TimeCore.EnemyTimeScale)
		local enemyDt = TimeCore.GetEnemyDeltaTime(dt)
		for id, telegraph in active do
			if not step(telegraph, enemyDt) then finish(id) end
		end
	end))
end

TelegraphController.OnSelfCharacterAdded = function(character: TCharacter.TCharacter)
	selfRoot = character.HumanoidRootPart
	if isBakeStarted then return end
	isBakeStarted = true
	TelegraphController.BakeAgain()
end :: TCharacterEvents.OnCharacterAdded

TelegraphController.OnSelfCharacterRemoving = function()
	selfRoot = nil
end :: TCharacterEvents.OnCharacterRemoving

return Ignis.Register(TelegraphController)
