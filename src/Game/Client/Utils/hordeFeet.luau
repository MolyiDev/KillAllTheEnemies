-- The horde's footsteps (Sounds.Horde), never one a body: 150 walking would be 330 sounds a second. Two loops sit at the
-- middle of who walks near, a sparse one giving way to a dense one, as loud as how many and how near; over them, the
-- nearest few bodies' own steps, each as its foot lands. All on the Crowd bus.
-- The player's own steps stay the louder: the whole horde reads 3 dB under them at the camera at its loudest (measured,
-- Assets/sounds/Review/Mummies/make_final.py). Raise Sounds.Horde's Volumes and that goes.
-- Apart from the horde, and not held under the player's, are the types with a sound of their own (TOwn): a giant's every
-- step, the nearest few fliers' wings.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
-- Up through PlayerScripts (this module runs there), the copy that runs (see HudController).
local GraphicsQualityController =
	require(script.Parent.Parent.Parent.GlobalClient.Controllers.GraphicsQualityController)
local TData = require(ReplicatedStorage.Types.TData)

local hordeFeet = {}

local GROUP = "Horde"

local Tune = table.freeze({
	-- How often the walkers are counted and the loops set.
	COUNT_EVERY = 0.1,
	-- A walker within REACH of the camera's focus counts, whole inside NEAR_FULL and by the square of its distance past
	-- it; FULL of them are the loops' whole Volume, RANGE_DB over a lone far one's.
	REACH = 70,
	NEAR_FULL = 14,
	FULL = 24,
	RANGE_DB = 11,
	-- The dense loop takes over from the sparse between these counts.
	DENSE_FROM = 4,
	DENSE_BY = 14,
	-- The share of the way a loop goes to its level each count, and under what Volume share it stops.
	EASE = 0.35,
	SILENT = 0.004,
	-- The nearest walkers whose own steps are heard, on each graphics tier (Low's few Crowd voices are the hits' and
	-- coins'), how near they must be, and the least time between two steps of the horde.
	NEAREST = table.freeze({ 0, 2, 3 }),
	NEAREST_REACH = 26,
	STEP_GAP = 0.09,
	-- The zoom the levels are set at. Zoomed out, the player's own steps fade with the camera's distance, and the
	-- horde's with them.
	USUAL_ZOOM = 12.5,
})

-- What a type makes in place of the horde's Step: `Cue` under `Group`, within `Reach` of the camera's focus. A giant's is
-- always heard; with `Nearest` only that many are, on each graphics tier, and only while their clip is seen playing.
type TOwn = { Group: string, Cue: string, Reach: number, Nearest: { number }? }
-- `StepGroup` holds the Step of a type that walks in the horde's loops and is only told apart up close.
type TStride = { Seconds: number, Feet: { number }, Own: TOwn?, StepGroup: string? }
-- Each set's Walk clip: its length, and when in it (0 to 1) a foot lands, measured off the clips. A set with no line has
-- no feet to hear (a spider).
local STRIDES: { [string]: TStride } = {
	Mummy = { Seconds = 1, Feet = { 0.5, 0.88 } },
	MummyCat = { Seconds = 0.42, Feet = { 0.2, 0.68 } },
	MummyColossus = {
		Seconds = 1.7,
		Feet = { 0.4, 0.9 },
		Own = { Group = "Enemies.StoneColossus", Cue = "Step", Reach = 70 },
	},
	MummyCroc = { Seconds = 1.2, Feet = { 0.38, 0.88 } },
	MummyEmbalmer = { Seconds = 0.7, Feet = { 0.24, 0.74 } },
	MummyGuard = { Seconds = 1, Feet = { 0.27, 0.88 } },
	MummyPriest = { Seconds = 1.1, Feet = { 0.38, 0.88 } },
	MummyUshabti = { Seconds = 0.56, Feet = { 0, 0.52 } },
	-- The dig's dinosaurs: a wing's beats, each from its top, and a giant's four feet.
	Pterodactyl = {
		Seconds = 2.8,
		Feet = { 0, 0.226, 0.506, 0.774 },
		Own = { Group = "Enemies.Pterodactyl", Cue = "Wing", Reach = 40, Nearest = { 1, 2, 2 } },
	},
	LongNeck = {
		Seconds = 1.1,
		Feet = { 0, 0.2, 0.5, 0.7 },
		Own = { Group = "Enemies.LongNeck", Cue = "Step", Reach = 70 },
	},
	-- The Spider Queen's cave, no two on one sound: boots on rock, gloves and boots, then points of bone, crust and
	-- crystal (quick, so the nearest one or two only), a cart dropping back on the crab under it, a miniboss's four
	-- hoofs, and hands taking a thread.
	InfestedMiner = { Seconds = 0.8, Feet = { 0, 0.5 }, StepGroup = "Enemies.InfestedMiner" },
	BentMiner = {
		Seconds = 0.333,
		Feet = { 0, 0.5 },
		Own = { Group = "Enemies.BentMiner", Cue = "Step", Reach = 30, Nearest = { 0, 1, 2 } },
	},
	SkullCrawler = {
		Seconds = 0.4,
		Feet = { 0, 0.5 },
		Own = { Group = "Enemies.SkullCrawler", Cue = "Step", Reach = 30, Nearest = { 0, 1, 2 } },
	},
	BurstTick = {
		Seconds = 0.367,
		Feet = { 0, 0.5 },
		Own = { Group = "Enemies.BurstTick", Cue = "Step", Reach = 30, Nearest = { 0, 1, 1 } },
	},
	CrystalEye = {
		Seconds = 0.85,
		Feet = { 0, 0.5 },
		Own = { Group = "Enemies.CrystalEye", Cue = "Step", Reach = 40, Nearest = { 0, 1, 2 } },
	},
	CartCrab = {
		Seconds = 0.633,
		Feet = { 0.143, 0.643 },
		Own = { Group = "Enemies.CartCrab", Cue = "Step", Reach = 40, Nearest = { 0, 1, 2 } },
	},
	NestWalker = {
		Seconds = 1.3,
		Feet = { 0, 0.12, 0.5, 0.62 },
		Own = { Group = "Enemies.NestWalker", Cue = "Step", Reach = 90 },
	},
	WebSpinner = {
		Seconds = 1.1,
		Feet = { 0, 0.5 },
		Own = { Group = "Enemies.WebSpinner", Cue = "Step", Reach = 30, Nearest = { 0, 1, 2 } },
	},
}

type TLoop = { Sound: Sound, FullVolume: number, Share: number, IsPlaying: boolean }

local walkers: { [number]: TStride } = {}
-- Where each of the nearest walkers is in its stride (0 to 1), from the last frame.
local phases: { [number]: number } = {}
local loops: { Few: TLoop, Many: TLoop }? = nil
local middle: Attachment? = nil
local untilCount = 0
local sinceStep = math.huge
local zoomScale = 1
-- The nearest walkers of this count, nearest first, and how far each is.
local nearest: { number } = {}
local nearestDistances: { number } = {}
-- Those heard in a sound of their own at this count, and the nearest of those who are only heard a few at once.
local owners: { number } = {}
local few: { number } = {}
local fewDistances: { number } = {}

-- Body `instanceId` of `enemyData` is on this client: its feet count while it walks.
function hordeFeet.Add(instanceId: number, enemyData: TData.TEnemy)
	-- A prop rides or stands (the Nest Walker's eggs, on its clip set): no feet of its own.
	if enemyData.IsBoss or enemyData.IsProp then return end
	walkers[instanceId] = STRIDES[enemyData.AnimationSet]
end

function hordeFeet.Remove(instanceId: number)
	walkers[instanceId] = nil
	phases[instanceId] = nil
end

-- Both loops on one emitter, made at the first count that needs them. Their rolloff starts past REACH: how near the
-- horde is is in their Volume already.
local function getLoops(): { Few: TLoop, Many: TLoop }?
	if loops then return loops end
	local sparse, dense = SoundsCore.FindNamed(GROUP, "Few"), SoundsCore.FindNamed(GROUP, "Many")
	if not sparse or not dense then return nil end

	local attachment = Instance.new("Attachment")
	attachment.Name = "HordeFeet"
	attachment.Parent = Workspace.Terrain
	middle = attachment
	local function newLoop(source: Sound): TLoop
		local sound = source:Clone()
		sound.Volume = 0
		sound.Parent = attachment
		return { Sound = sound, FullVolume = source.Volume, Share = 0, IsPlaying = false }
	end
	local made = { Few = newLoop(sparse), Many = newLoop(dense) }
	loops = made

	return made
end

local function ease(loop: TLoop, target: number)
	if target == loop.Share then return end
	local share = loop.Share + (target - loop.Share) * Tune.EASE
	if math.abs(target - share) < Tune.SILENT then share = target end
	loop.Share = share
	loop.Sound.Volume = loop.FullVolume * share

	local isPlaying = share > 0
	if isPlaying == loop.IsPlaying then return end
	loop.IsPlaying = isPlaying
	if isPlaying then
		loop.Sound:Play()
	else
		loop.Sound:Stop()
	end
end

-- Keeps `instanceId`, `distance` away, in `list` (`distances` beside it) while it is among the `count` nearest.
local function keepNearest(list: { number }, distances: { number }, instanceId: number, distance: number, count: number)
	local slot = #list + 1
	while slot > 1 and distances[slot - 1] > distance do
		slot -= 1
	end
	if slot > count then return end
	table.insert(list, slot, instanceId)
	table.insert(distances, slot, distance)
	list[count + 1] = nil
	distances[count + 1] = nil
end

-- Who walks near now: the loops' levels and place, and the nearest bodies whose steps are heard.
local function count(isHeld: boolean, positions: { [number]: Vector3 }, moving: { [number]: boolean })
	local camera = Workspace.CurrentCamera
	local focus = camera.Focus.Position
	local zoom = (camera.CFrame.Position - focus).Magnitude
	zoomScale = if zoom > Tune.USUAL_ZOOM then Tune.USUAL_ZOOM / zoom else 1
	local tier = GraphicsQualityController.Tier()
	local nearestCount = Tune.NEAREST[tier]

	table.clear(nearest)
	table.clear(nearestDistances)
	table.clear(owners)
	table.clear(few)
	table.clear(fewDistances)
	local weight = 0
	local sum = Vector3.zero
	if not isHeld then
		for instanceId, stride in walkers do
			local at = positions[instanceId]
			if not at or not moving[instanceId] then continue end
			local distance = (at - focus).Magnitude
			local own = stride.Own
			if own then
				if distance >= own.Reach then continue end
				if own.Nearest then
					keepNearest(few, fewDistances, instanceId, distance, own.Nearest[tier])
				else
					table.insert(owners, instanceId)
				end
				continue
			end
			if distance >= Tune.REACH then continue end
			local nearness = if distance > Tune.NEAR_FULL then Tune.NEAR_FULL / distance else 1
			weight += nearness * nearness
			sum += at * (nearness * nearness)
			if distance < Tune.NEAREST_REACH then
				keepNearest(nearest, nearestDistances, instanceId, distance, nearestCount)
			end
		end
	end
	table.move(few, 1, #few, #owners + 1, owners)
	for instanceId in phases do
		if not table.find(nearest, instanceId) and not table.find(owners, instanceId) then phases[instanceId] = nil end
	end

	local made = if weight > 0 then getLoops() else loops
	if not made then return end
	if weight <= 0 then
		ease(made.Few, 0)
		ease(made.Many, 0)
		return
	end
	local fullness = math.min(math.log(1 + weight) / math.log(1 + Tune.FULL), 1)
	local level = 10 ^ (Tune.RANGE_DB * (fullness - 1) / 20) * zoomScale
	local dense = math.clamp((weight - Tune.DENSE_FROM) / (Tune.DENSE_BY - Tune.DENSE_FROM), 0, 1) * math.pi / 2
	if middle then middle.WorldPosition = sum / weight end
	-- Crossed at one power, so the hand-over is not a dip.
	ease(made.Few, if dense < math.pi / 2 then level * math.cos(dense) else 0)
	ease(made.Many, level * math.sin(dense))
end

-- Whether body `instanceId` puts a foot down this frame, `enemyDt` of enemy time on (hordeFeet.Step's `strideOf`).
local function hasStepped(
	instanceId: number,
	stride: TStride,
	enemyDt: number,
	strideOf: (instanceId: number) -> number?
): boolean
	local last = phases[instanceId]
	local seen = strideOf(instanceId)
	if not seen and stride.Own and stride.Own.Nearest then
		phases[instanceId] = nil
		return false
	end
	local phase = seen or ((last or instanceId * 0.618) + enemyDt / stride.Seconds) % 1
	phases[instanceId] = phase
	-- Over half a stride in a frame is its clip started again or a hitch, not a walk.
	local moved = if last then (phase - last) % 1 else 0
	if moved <= 0 or moved > 0.5 then return false end
	for _, foot in stride.Feet do
		if (phase - foot) % 1 < moved then return true end
	end

	return false
end

-- Once a frame: `dt` real seconds (a held match still fades the loops out), `enemyDt` the enemies' (0 while held).
-- `strideOf` says where in its Walk clip a body is (0 to 1), nil for one not playing it (out of view): its feet then
-- keep their own time.
function hordeFeet.Step(
	dt: number,
	enemyDt: number,
	positions: { [number]: Vector3 },
	moving: { [number]: boolean },
	strideOf: (instanceId: number) -> number?
)
	untilCount -= dt
	if untilCount <= 0 then
		untilCount = Tune.COUNT_EVERY
		count(enemyDt <= 0, positions, moving)
	end

	sinceStep += dt
	if enemyDt <= 0 then return end
	-- A walker may have gone or stopped since the count.
	for _, instanceId in nearest do
		local stride = walkers[instanceId]
		local at = positions[instanceId]
		if not stride or not at or not moving[instanceId] then continue end
		if not hasStepped(instanceId, stride, enemyDt, strideOf) or sinceStep < Tune.STEP_GAP then continue end
		sinceStep = 0
		SoundsCore.PlayWorldNamed(stride.StepGroup or GROUP, "Step", at, zoomScale)
	end
	for _, instanceId in owners do
		local stride = walkers[instanceId]
		local own = if stride then stride.Own else nil
		local at = positions[instanceId]
		if not own or not at or not moving[instanceId] then continue end
		if hasStepped(instanceId, stride, enemyDt, strideOf) then SoundsCore.PlayWorldNamed(own.Group, own.Cue, at) end
	end
end

return hordeFeet
