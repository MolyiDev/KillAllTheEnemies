-- The tutorial's crystal field as this client draws it (PlanTutorial.md sections 1 and 3): every crystal the server
-- laid (TutorialService/Field) as the meteor shower's own cluster (meteorPieces), standing under Workspace.Arena so a
-- shot lands on it and never breaks it. Bravo's four are the first four, a trooper inside each (bravoSquad), unseen
-- until the scan reaches them, half out of their crystals from then on (bravoShut). The first time the player's own view
-- has them after it, one pulse shows all four's shapes through everything, and no more: left on, their outlines lay over the
-- scenes after it (the user's, 2026-12-24).
-- A plain module: TutorialController owns the field and steps it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Scan = require(script.Parent.Scan)
local bravoFace = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.bravoFace)
local bravoShut = require(script.Parent.Parent.Parent.Utils.bravoShut)
local bravoSquad = require(script.Parent.Parent.Parent.Utils.bravoSquad)
local crystalWhite = require(script.Parent.Parent.Parent.Utils.crystalWhite)
local meteorFx = require(script.Parent.Parent.Parent.Utils.meteorFx)
local meteorPieces = require(script.Parent.Parent.Parent.Utils.meteorPieces)
local mummyFx = require(script.Parent.Parent.Parent.Utils.mummyFx)
local raiseShard = require(script.Parent.Parent.Parent.Utils.raiseShard)
local siegeFx = require(script.Parent.Parent.Parent.Utils.siegeFx)
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local trexFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.trexFx)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local Field = {}

export type TSpec = { At: Vector3, Yaw: number, Size: number, Look: number }

type TCrystal = {
	Index: number,
	Spec: TSpec,
	Crystal: meteorPieces.TCrystal,
	Collider: Part,
	IsBravo: boolean,
	-- Whether the scan's front has passed it.
	IsSwept: boolean,
	-- The field's clock a shot last sparked on it at.
	HitAt: number,
	-- Bravo's: where its trooper stood when it took them (their root, facing out), where they are caught in it now (half
	-- out of its spire: bravoShut), the trooper once made, and its light from within.
	Stand: CFrame?,
	Body: CFrame?,
	Trooper: Model?,
	Inner: PointLight?,
	-- The field's clock it bursts up out of the sand at with its effects (Grow from a point), nil once it has.
	BurstAt: number?,
	-- The trooper's shape while the pulse shows it, how lit the light within is (1 as they are found, 0 at rest) and as
	-- last written (-1: not yet).
	Outline: Highlight?,
	Flare: number,
	FlareShown: number,
	-- Raising its dead (Raise): the field's clock its beat began quickening and the one it lets go on, nil when it is
	-- not.
	ChargeFrom: number?,
	RaiseAt: number?,
	-- Its prisms gone white (the raise's flash, the user's, 2026-12-20: "they go white"): a white copy of each, made at
	-- the first, how white they are now (0 to 1, settling at WHITE_RATE) and the step last written.
	Whites: { BasePart }?,
	White: number,
	WhiteShown: number,
	-- The field's clock the anger running out over the field reaches it at (Anger), nil once it has.
	AngerAt: number?,
}

export type TField = {
	Crystals: { TCrystal },
	-- Every crystal's place, those past #Crystals not built yet (buildSome), and whether they wait under the sand (Bury).
	Specs: { TSpec },
	IsBuried: boolean,
	-- Whether the scan has found Bravo's four; how long they have been in the player's view since, the field's clock the
	-- view is looked at next and the one their pulse began at, and whether it is done with (seen, or never to be).
	IsFound: boolean?,
	SeenFor: number,
	LookAt: number,
	PulseAt: number?,
	IsPulsed: boolean?,
	ByPart: { [BasePart]: TCrystal },
	Folder: Folder,
	Clock: number,
	Parts: { BasePart },
	Frames: { CFrame },
	-- The scan's wave: where it rang out, when (the field's clock), how far it runs and over how long (Scan's curve).
	ScanFrom: Vector3?,
	ScanAt: number,
	ScanReach: number,
	ScanSeconds: number,
	-- The field's clock a crystal's burst was last heard at, its take and pitch, its voice, and the voice before it
	-- fading out under it (its volume then, and the field's clock it began fading at).
	HeardAt: number,
	HeardTake: number,
	HeardSpeed: number,
	Voice: Sound?,
	Fading: Sound?,
	FadingFrom: number,
	FadingAt: number,
	-- The field's clock a raise's tick was last heard at.
	TickAt: number,
	-- The crystal the commander is asked to shoot (Beckon), the field's clock its next beat comes at, its ring's colour
	-- and how many beats are still loud.
	Beckoned: TCrystal?,
	BeckonAt: number,
	BeckonColor: Color3,
	BeckonLoud: number,
}

local Tune = table.freeze({
	-- Long enough that nothing ever counts down (the crystals never burst).
	FOREVER = 1e9,
	-- How much of a frame the crystals still to be built may take, past the first of them: all 38 in one held a phone for
	-- 0.5 s as scene 1 began.
	BUILD_SECONDS = 0.002,
	-- A struck crystal's sparks, at most this often.
	HIT_EVERY = 0.07,
	-- Bravo's light from within once revealed, and how much more on a flare.
	INNER = 0.35,
	INNER_FLARE = 0.45,
	-- A collider round a crystal's foot (its rock is about 8 across at size 1), as tall as a body.
	COLLIDER = 3.8,
	COLLIDER_HEIGHT = 7,
	-- Grow's run out from the meteor (studs a second), each crystal up to this much later than its distance says.
	GROW_SPEED = 80,
	GROW_JITTER = 0.25,
	-- A crystal bursting up: the chips it throws (the floor it shoulders aside is the floor's own colour).
	BURST_CHIPS = 7,
	-- Each burst is heard from its crystal, one voice at a time (the user's, 2026-12-20: like the coins, never over
	-- each other): none within BURST_HEARD of the last (dropped, never stacked), and the last fading out under the new
	-- one over VOICE_FADE. Never the last's take, and pitched by its size (a big one deeper: SPEED_AT_1 at size 1,
	-- SPEED_BY_SIZE less a size more, held to SPEED_MIN and SPEED_MAX) give or take SPEED_JITTER, at least SPEED_APART
	-- off the last's.
	BURST_HEARD = 0.26,
	VOICE_FADE = 0.12,
	SPEED_AT_1 = 1.1,
	SPEED_BY_SIZE = 0.14,
	SPEED_MIN = 0.84,
	SPEED_MAX = 1.2,
	SPEED_JITTER = 0.04,
	SPEED_APART = 0.05,
	-- Lights only on these: Bravo's and the biggest (a light on every crystal is light for nothing at a distance).
	LIT_SIZE = 2.4,
	-- The light within each settles from its flare at FLARE_RATE a second in FLARE_STEPS steps.
	FLARE_RATE = 3,
	FLARE_STEPS = 24,
	-- The pulse, once the four's middle has been SEEN_FOR seconds (looked at every SEEN_EVERY) within SEEN_MARGIN of the screen's edges, no further than
	-- SEEN_REACH and nothing of the map before it: each a dark shape with a white edge (the user's, 2026-12-21: over a light
	-- one, so each is made out against the pale prisms), struck to FLARE over PULSE_IN, settled to the dark by PULSE_DARK,
	-- held to PULSE_HOLD, gone by PULSE_OUT; its crystal white with it, a ring out of the four.
	SEEN_FOR = 0.3,
	SEEN_EVERY = 0.1,
	SEEN_MARGIN = 0.12,
	SEEN_REACH = 170,
	SHAPE = Color3.fromRGB(26, 14, 60),
	SHAPE_CLEAR = 0.1,
	SHAPE_EDGE = Color3.fromRGB(255, 255, 255),
	FLARE = Color3.fromRGB(236, 214, 255),
	PULSE_IN = 0.09,
	PULSE_DARK = 0.5,
	PULSE_HOLD = 1.25,
	PULSE_OUT = 1.9,
	PULSE_WHITE = 0.85,
	PULSE_RING = 26,
	PULSE_RING_SECONDS = 0.6,
	-- A crystal raising its dead (Raise) beats as the mission's giant crystal does toward its raise
	-- (MissionsController/Kinds/Crystals): a fuse of RAISE_FUSE seconds run down to RAISE_LEFT, then let go on the
	-- raise in a breath, a pulse out to RAISE_RING studs a size of it, RAISE_CHIPS chips and a flash; its tick heard
	-- once in RAISE_HEARD.
	RAISE_FUSE = 13,
	RAISE_LEFT = 3,
	RAISE_RING = 11,
	RAISE_CHIPS = 5,
	RAISE_HEARD = 0.2,
	-- Each lets go up to this much after the time asked (never all on one frame).
	RAISE_JITTER = 0.12,
	-- Raising, a crystal goes white: up to WHITE_CHARGE of it as its beat quickens, all of it on the raise, settling
	-- back at WHITE_RATE (a second's share), written in WHITE_STEPS steps; its white copy WHITE_GROW times its prism.
	WHITE_CHARGE = 0.45,
	WHITE_RATE = 3.2,
	WHITE_STEPS = 12,
	WHITE_GROW = 1.05,
	-- A crystal letting go of a shard (Shard) flashes SHARD_WHITE white and its prisms SHARD_FLASH, SHARD_GLINTS glints
	-- out of it; where the shard goes in, the sand is kicked up as a body SHARD_KICK studs tall climbing out kicks it
	-- (mummyFx.Rise), a pulse runs SHARD_RING studs out over the floor and SHARD_CHIPS chips jump off it.
	SHARD_WHITE = 0.9,
	SHARD_FLASH = 0.85,
	SHARD_GLINTS = 6,
	SHARD_KICK = 3.5,
	SHARD_RING = 5,
	SHARD_CHIPS = 3,
	-- The crystal to shoot shines this white every BECKON_EVERY until it is let go of (Beckon), the first BECKON_IN
	-- after it is asked for (the mark on its way over), a ring running out from its foot to BECKON_RING times its reach
	-- with each. Called again, its next BECKON_LOUD beats come LOUD_EVERY apart, all white, their ring LOUD_RING.
	BECKON_WHITE = 0.6,
	BECKON_EVERY = 0.9,
	BECKON_IN = 0.14,
	BECKON_RING = 2.1,
	BECKON_SECONDS = 0.6,
	BECKON_LOUD = 3,
	LOUD_EVERY = 0.5,
	LOUD_RING = 3.2,
	-- The shots stinging it (Sting): it and every crystal within STING_REACH go this white, by how far on it is.
	STING_WHITE = table.freeze({ 0.35, 0.9 }),
	STING_REACH = 60,
	-- Its anger running out over the field (Anger), studs a second: each crystal it reaches goes white and jolts, and
	-- answers with a pulse ANGER_RING studs a size of it and ANGER_CHIPS chips.
	ANGER_SPEED = 95,
	ANGER_RING = 9,
	ANGER_CHIPS = 4,
})

-- A trooper waits this far under its spire until the scan finds it.
local HIDDEN_DEPTH = 600
local FLAT = Vector3.new(1, 0, 1)
-- Bravo's four are the field's first crystals.
local BRAVO = #TutorialCore.BRAVO

-- The field's next crystal, stood up grown, or under the sand once the field is buried.
local function build(field: TField)
	local i = #field.Crystals + 1
	local spec = field.Specs[i]
	local folder = field.Folder
	local turn = CFrame.Angles(0, spec.Yaw, 0)
	local crystal = meteorPieces.NewCrystal(9000 + i, spec.Look, spec.At, turn, Tune.FOREVER, spec.Size)
	local isBravo = i <= BRAVO
	if isBravo then
		local _, keeps, stumps = TutorialCore.BravoCluster(i)
		meteorPieces.Trim(crystal, keeps, stumps)
	elseif GraphicsQualityController.Tier() < GraphicsQualityController.HIGH then
		-- As the cave's (mapCrystalsShow): 51 climbing shines were 180 of the 490 draws of the stand. The four's, seen from
		-- up close, keep theirs.
		meteorPieces.DropShine(crystal)
	end
	meteorPieces.Show(crystal)
	local isLit = isBravo or spec.Size >= Tune.LIT_SIZE
	crystal.Light.Enabled = isLit
	-- Shots land on it (sightCast takes the arena's parts), its chips in its colour.
	local entry: TCrystal = {
		Index = i,
		Spec = spec,
		Crystal = crystal,
		Collider = Instance.new("Part"),
		IsBravo = isBravo,
		IsSwept = false,
		HitAt = 0,
		Stand = nil,
		Body = nil,
		Trooper = nil,
		Inner = nil,
		BurstAt = nil,
		Outline = nil,
		Flare = 0,
		FlareShown = -1,
		ChargeFrom = nil,
		RaiseAt = nil,
		Whites = nil,
		White = 0,
		WhiteShown = 0,
		AngerAt = nil,
	}
	for _, item in crystal.Model:GetDescendants() do
		if item:IsA("BasePart") and item.Transparency < 1 then
			item.CanQuery = true
			item.Color = TutorialCore.VIOLET
			field.ByPart[item] = entry
		end
	end
	local collider = entry.Collider
	collider.Name = "Collider"
	collider.Shape = Enum.PartType.Cylinder
	collider.Size =
		Vector3.new(Tune.COLLIDER_HEIGHT * spec.Size, Tune.COLLIDER * 2 * spec.Size, Tune.COLLIDER * 2 * spec.Size)
	collider.CFrame = CFrame.new(spec.At + Vector3.new(0, Tune.COLLIDER_HEIGHT * spec.Size / 2, 0))
		* CFrame.Angles(0, 0, math.pi / 2)
	collider.Transparency = 1
	collider.Anchored = true
	collider.CanCollide, collider.CanQuery, collider.CanTouch = true, false, false
	collider.Parent = folder
	if isBravo then
		-- Their boots on the dig's floor as they stood when it took them, facing out from the four.
		entry.Stand = TutorialCore.BravoStood(i, spec.At, spec.Yaw) + Vector3.new(0, 3, 0)
		local inner = Instance.new("PointLight")
		inner.Color = TutorialCore.VIOLET
		inner.Range = 10
		inner.Brightness = 0
		inner.Shadows = false
		inner.Parent = crystal.Prisms[1].Part
		entry.Inner = inner
	end
	crystal.Model.Parent = folder
	if field.IsBuried then meteorPieces.Grow(crystal, math.huge) end
	table.insert(field.Crystals, entry)
end

-- Its crystals still to be built, a few a frame.
local function buildSome(field: TField)
	local from = os.clock()
	while #field.Crystals < #field.Specs do
		build(field)
		if os.clock() - from >= Tune.BUILD_SECONDS then return end
	end
end

-- All of them there now (one is about to be seen).
local function buildAll(field: TField)
	while #field.Crystals < #field.Specs do
		build(field)
	end
end

-- The field of `specs`, grown (the dig has been like this since the meteor): Bravo's four at once, for the scenes staged
-- on them, the rest over the next frames (Step), before they are first seen (Grow).
function Field.New(specs: { TSpec }): TField
	local arena = Workspace:FindFirstChild("Arena") or Workspace
	local folder = Instance.new("Folder")
	folder.Name = "TutorialField"
	local field: TField = {
		Crystals = {},
		Specs = specs,
		IsBuried = false,
		ByPart = {},
		Folder = folder,
		Clock = 0,
		Parts = {},
		Frames = {},
		ScanFrom = nil,
		ScanAt = 0,
		ScanReach = 0,
		ScanSeconds = 1,
		HeardAt = -math.huge,
		HeardTake = 0,
		HeardSpeed = 0,
		Voice = nil,
		Fading = nil,
		FadingFrom = 0,
		FadingAt = 0,
		SeenFor = 0,
		LookAt = 0,
		TickAt = -math.huge,
		Beckoned = nil,
		BeckonAt = 0,
		BeckonColor = TutorialCore.VIOLET,
		BeckonLoud = 0,
	}
	local places = {}
	for index = 1, math.min(BRAVO, #specs) do
		build(field)
		places[index] = TutorialCore.BravoCaught(index, specs[index].At, specs[index].Yaw)
	end
	for index, body in bravoShut.Bodies(places) do
		field.Crystals[index].Body = body
	end
	folder.Parent = arena
	return field
end

-- Every crystal of the field under the sand, until Grow (the intro's meteor has not fallen yet).
function Field.Bury(field: TField)
	field.IsBuried = true
	for _, entry in field.Crystals do
		meteorPieces.Grow(entry.Crystal, math.huge)
	end
end

-- The crystals shoot up out of the sand, the nearest `from` first, running out from it at GROW_SPEED: the field's
-- (`isBravo` false: the meteor's hit) or Bravo's four (true: they are taken, off screen). Nil `from`: all at once.
function Field.Grow(field: TField, from: Vector3?, isBravo: boolean)
	buildAll(field)
	for _, entry in field.Crystals do
		if entry.IsBravo ~= isBravo then continue end
		local away = if from then (entry.Spec.At - from).Magnitude else 0
		local at = field.Clock + away / Tune.GROW_SPEED + math.random() * Tune.GROW_JITTER
		meteorPieces.Grow(entry.Crystal, at)
		-- Seen (the meteor's hit): each bursts up with its own sparkle, chips and torn floor.
		entry.BurstAt = if from then at else nil
	end
end

-- Crystal `entry`'s prisms at least `level` white (its white copies made on its first).
local function whiten(entry: TCrystal, level: number)
	if not entry.Whites then entry.Whites = crystalWhite.Make(entry.Crystal, Tune.WHITE_GROW) end
	entry.White = math.max(entry.White, level)
end

-- Crystal `entry`'s white settling back, written only on a new step.
local function stepWhite(entry: TCrystal, dt: number)
	local whites = entry.Whites
	if not whites or (entry.White == 0 and entry.WhiteShown == 0) then return end
	entry.White *= math.exp(-Tune.WHITE_RATE * dt)
	if entry.White < 0.02 then entry.White = 0 end
	local shown = math.round(entry.White * Tune.WHITE_STEPS) / Tune.WHITE_STEPS
	if shown == entry.WhiteShown then return end
	entry.WhiteShown = shown
	crystalWhite.Show(whites, shown)
end

-- The field's crystals within `reach` of `from` (never Bravo's four) raise their dead: each beats quicker and brighter
-- for `seconds`, then lets go in a pulse (raise, each within RAISE_JITTER of the rest), as the dead climb out beside
-- it.
function Field.Raise(field: TField, from: Vector3, reach: number, seconds: number)
	for _, entry in field.Crystals do
		if entry.IsBravo then continue end
		local away = (entry.Spec.At - from) * FLAT
		if away.Magnitude > reach then continue end
		entry.ChargeFrom = field.Clock
		entry.RaiseAt = field.Clock + seconds + math.random() * Tune.RAISE_JITTER
	end
end

-- Where a shard goes into the sand (raiseShard's landing): the sand kicked up as a body's climb kicks it, a pulse of
-- the crystal's light run out over it and chips off the shard, as the body under it starts to climb.
local function shardIn(at: Vector3)
	mummyFx.Rise(at, Tune.SHARD_KICK)
	siegeFx.Wave(at, Tune.SHARD_RING, 0.42, TutorialCore.VIOLET, 1.2)
	siegeFx.Chips(at + Vector3.new(0, 0.5, 0), Tune.SHARD_CHIPS, TutorialCore.VIOLET)
end

-- The field's crystal nearest `at` (never one of Bravo's four), or nil with none.
local function nearestTo(field: TField, at: Vector3): TCrystal?
	local nearest, nearestAt = nil, math.huge
	for _, entry in field.Crystals do
		if entry.IsBravo then continue end
		local away = ((entry.Spec.At - at) * FLAT).Magnitude
		if away < nearestAt then
			nearest, nearestAt = entry, away
		end
	end
	return nearest
end

-- The foot of the field's crystal nearest `at` (never one of Bravo's four), or nil with none.
function Field.NearestTo(field: TField, at: Vector3): Vector3?
	local entry = nearestTo(field, at)
	return if entry then entry.Spec.At else nil
end

-- One of the dead woken at `at` (the floor it climbs out of): the crystal standing at `from` (its foot) flashes white
-- and lets go of a shard (raiseShard) that dives into the sand there over `seconds`; the body climbs out as it lands.
function Field.Shard(field: TField, from: Vector3, at: Vector3, seconds: number)
	local entry = nearestTo(field, from)
	if not entry then return end
	whiten(entry, Tune.SHARD_WHITE)
	for _, item in entry.Crystal.Prisms do
		item.Flash = math.max(item.Flash, Tune.SHARD_FLASH)
	end
	local middle = meteorPieces.MiddleOf(entry.Crystal)
	siegeFx.Glints(middle, Tune.SHARD_GLINTS, TutorialCore.VIOLET)
	raiseShard.Fly(middle, at, seconds, shardIn)
end

-- Crystal `index` hurt at `at` from `from`: it jolts and throws sparks, never a mark.
function Field.Blow(field: TField, index: number, at: Vector3, from: Vector3)
	local entry = field.Crystals[index]
	entry.HitAt = field.Clock
	meteorPieces.Strike(entry.Crystal, 0, at, from)
	meteorFx.Hit(entry.Spec.At, at)
end

-- A shot landed on `part` from `from`: a blow on its crystal, at most one every HIT_EVERY. Returns which of the field's
-- it was, or nil.
function Field.Strike(field: TField, part: BasePart, at: Vector3, from: Vector3): number?
	local entry = field.ByPart[part]
	if not entry then return nil end
	if field.Clock - entry.HitAt >= Tune.HIT_EVERY then Field.Blow(field, entry.Index, at, from) end
	return entry.Index
end

-- The crystal a line of sight from `from` along `way` lands on, and where, if it stands within `reach` of a body at
-- `body` (its foot not counted).
function Field.Under(field: TField, from: Vector3, way: Vector3, body: Vector3, reach: number): (number?, Vector3?)
	local hit = sightCast(from, way.Unit * (reach + (body - from).Magnitude + 20))
	local entry = if hit then field.ByPart[hit.Instance :: BasePart] else nil
	if not hit or not entry then return nil, nil end
	local away = ((hit.Position - body) * FLAT).Magnitude
	if away > reach then return nil, nil end
	return entry.Index, hit.Position
end

-- Crystal `index` beats white, a ring in `color` with each, until it is let go of (nil) or another is asked for (its
-- last beat settles): the one to shoot. `isLoud`: it calls again, a few beats close together.
function Field.Beckon(field: TField, index: number?, color: Color3?, isLoud: boolean?)
	field.Beckoned = if index then field.Crystals[index] else nil
	field.BeckonAt = field.Clock + (if isLoud then 0 else Tune.BECKON_IN)
	field.BeckonLoud = if isLoud then Tune.BECKON_LOUD else 0
	if color then field.BeckonColor = color end
end

-- Each crystal as it is chosen by (Pick), by its index.
function Field.Spots(field: TField): { { At: Vector3, Foot: number, Height: number } }
	local spots = table.create(#field.Crystals)
	for i, entry in field.Crystals do
		local at = entry.Spec.At
		spots[i] = {
			At = at,
			Foot = TutorialCore.CRYSTAL_FOOT * entry.Spec.Size,
			Height = meteorPieces.TopOf(entry.Crystal).Y - at.Y,
		}
	end
	return spots
end

function Field.MiddleOf(field: TField, index: number): Vector3
	return meteorPieces.MiddleOf(field.Crystals[index].Crystal)
end

-- Whether a shot from `head` lands on crystal `index`: nothing of the map, and no other crystal, before its middle or
-- the upper part of it.
function Field.CanReach(field: TField, index: number, head: Vector3): boolean
	local entry = field.Crystals[index]
	local middle = meteorPieces.MiddleOf(entry.Crystal)
	for _, aim in { middle, middle:Lerp(meteorPieces.TopOf(entry.Crystal), 0.6) } do
		local hit = sightCast(head, aim - head)
		if not hit or field.ByPart[hit.Instance :: BasePart] == entry then return true end
	end
	return false
end

-- The arena without the crystals, for what is laid on its floor (the arrows to one never climb another).
function Field.FloorParams(field: TField): RaycastParams?
	local arena = field.Folder.Parent
	if not arena then return nil end
	local kept = {}
	for _, child in arena:GetChildren() do
		if child ~= field.Folder then table.insert(kept, child) end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = kept
	return params
end

-- A shot at `at` stings the crystals round it, `share` (0 to 1) of the way to their anger: whiter each time.
function Field.Sting(field: TField, at: Vector3, share: number)
	local white = Tune.STING_WHITE[1] + (Tune.STING_WHITE[2] - Tune.STING_WHITE[1]) * share
	for _, entry in field.Crystals do
		local away = ((entry.Spec.At - at) * FLAT).Magnitude
		if entry.IsBravo or away > Tune.STING_REACH then continue end
		whiten(entry, white * (1 - 0.6 * away / Tune.STING_REACH))
	end
end

-- The anger of the crystal at `from` runs out over the field, each one it reaches going white, jolting and answering
-- with a pulse of its own (never Bravo's four).
function Field.Anger(field: TField, from: Vector3)
	for _, entry in field.Crystals do
		if entry.IsBravo then continue end
		entry.AngerAt = field.Clock + ((entry.Spec.At - from) * FLAT).Magnitude / Tune.ANGER_SPEED
	end
	siegeFx.Wave(from, Tune.ANGER_SPEED * 0.4, 0.45, Color3.new(1, 1, 1), 3)
	siegeFx.Wave(from, Tune.ANGER_SPEED * 1.25, 1.25, TutorialCore.VIOLET, 6, true)
end

-- The scan rings out from `from` to `reach` over `seconds` (Scan's wave): rings of light run over the floor with its
-- front, each crystal flickering as the front passes it.
function Field.Scan(field: TField, from: Vector3, reach: number, seconds: number)
	field.ScanFrom = from
	field.ScanAt = field.Clock
	field.ScanReach, field.ScanSeconds = reach, seconds
	siegeFx.Wave(from, reach, seconds, TutorialCore.VIOLET, 5, true)
	siegeFx.Wave(from, reach * 0.55, seconds * 0.55, Color3.new(1, 1, 1), 2.5, true)
end

-- `tutorial scene <n>` past the scan: every crystal as the scan leaves it (swept, Bravo's four lit from within), on the
-- next step, with none of its wave.
function Field.Reveal(field: TField, from: Vector3)
	field.ScanFrom = from
	field.ScanAt = field.Clock - 1
	field.ScanReach, field.ScanSeconds = 1e5, 1e-3
	field.IsPulsed = true
end

-- Trooper `entry`'s body made, and caught in its crystal once swept; kept
-- far under the floor until then (a Humanoid's model put back in the Workspace collides again).
local function standTrooper(field: TField, entry: TCrystal)
	local stand = entry.Body
	if not stand then return end
	local hidden = if entry.IsSwept then stand else stand - Vector3.new(0, HIDDEN_DEPTH, 0)
	if entry.Trooper then
		local root = entry.Trooper:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and root.CFrame ~= hidden then root.CFrame = hidden end
		return
	end
	if not bravoSquad.IsReady() then return end
	local trooper = bravoSquad.New(entry.Index, field.Folder, hidden, true)
	if not trooper then return end
	bravoShut.Shut(trooper)
	entry.Trooper = trooper.Model
	-- The face held still as the crystal took them.
	bravoFace.SetMood(entry.Index, bravoSquad.SHUT_MOODS[entry.Index])
	bravoFace.SetStill(entry.Index, true)
end

-- One of Bravo's four found: their crystal goes white, lit from within, and they are there, half out of it.
local function reveal(field: TField, entry: TCrystal)
	standTrooper(field, entry)
	entry.Flare = 1
	whiten(entry, 1)
	meteorFx.Burst(entry.Spec.At, meteorPieces.MiddleOf(entry.Crystal), 4)
end

-- A found trooper's light within settling from its flare, written in whole steps.
local function stepFlare(entry: TCrystal, dt: number)
	local inner = entry.Inner
	if not inner or not entry.IsSwept or (entry.Flare == 0 and entry.FlareShown == 0) then return end
	entry.Flare *= math.exp(-Tune.FLARE_RATE * dt)
	local stepped = math.round(entry.Flare * Tune.FLARE_STEPS) / Tune.FLARE_STEPS
	if stepped == 0 then entry.Flare = 0 end
	if stepped == entry.FlareShown then return end
	entry.FlareShown = stepped
	inner.Brightness = Tune.INNER + Tune.INNER_FLARE * stepped
end

-- The middle of the four on the floor.
local function middleOf(field: TField): Vector3
	local sum = Vector3.zero
	for index = 1, BRAVO do
		sum += field.Crystals[index].Spec.At
	end
	return sum / BRAVO
end

-- Whether the player's view has the four in it: well inside the screen, near enough, and nothing of the map before one of
-- them at least.
local function isSeeing(field: TField): boolean
	local camera = Workspace.CurrentCamera
	if not camera then return false end
	local middle = middleOf(field) + Vector3.new(0, 6, 0)
	local eye = camera.CFrame.Position
	if (middle - eye).Magnitude > Tune.SEEN_REACH then return false end
	local at = camera:WorldToViewportPoint(middle)
	if at.Z <= 0 then return false end
	local size = camera.ViewportSize
	local offX, offY = math.abs(at.X / math.max(size.X, 1) - 0.5), math.abs(at.Y / math.max(size.Y, 1) - 0.5)
	if math.max(offX, offY) > 0.5 - Tune.SEEN_MARGIN then return false end
	for index = 1, BRAVO do
		if Field.CanReach(field, index, eye) then return true end
	end
	return false
end

-- Whether all four are there to be shown.
local function isAllCaught(field: TField): boolean
	for index = 1, BRAVO do
		local entry = field.Crystals[index]
		if not entry.IsSwept or not entry.Trooper then return false end
	end
	return true
end

local function beginPulse(field: TField)
	field.PulseAt = field.Clock
	for index = 1, BRAVO do
		local entry = field.Crystals[index]
		local outline = Instance.new("Highlight")
		outline.OutlineColor = Tune.SHAPE_EDGE
		outline.FillColor = Tune.FLARE
		outline.FillTransparency, outline.OutlineTransparency = 1, 1
		outline.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		outline.Parent = entry.Trooper
		entry.Outline = outline
		entry.Flare = 1
		whiten(entry, Tune.PULSE_WHITE)
		siegeFx.Glints(meteorPieces.MiddleOf(entry.Crystal), Tune.SHARD_GLINTS, TutorialCore.VIOLET)
	end
	siegeFx.Wave(middleOf(field), Tune.PULSE_RING, Tune.PULSE_RING_SECONDS, TutorialCore.VIOLET, 3)
	SoundsCore.PlayFlatNamed("Station.Field", "BravoFound")
end

-- The pulse `age` seconds in.
local function drawPulse(field: TField, age: number)
	local lit = 1 - math.clamp((age - Tune.PULSE_IN) / (Tune.PULSE_DARK - Tune.PULSE_IN), 0, 1)
	local gone = math.clamp((age - Tune.PULSE_HOLD) / (Tune.PULSE_OUT - Tune.PULSE_HOLD), 0, 1)
	local shown = math.min(age / Tune.PULSE_IN, 1) * (1 - gone * gone)
	local fill = Tune.SHAPE:Lerp(Tune.FLARE, lit * lit)
	for index = 1, BRAVO do
		local outline = field.Crystals[index].Outline
		if not outline then continue end
		outline.FillColor = fill
		outline.FillTransparency = 1 - (1 - Tune.SHAPE_CLEAR) * shown
		outline.OutlineTransparency = 1 - shown
	end
end

local function endPulse(field: TField)
	field.IsPulsed = true
	for index = 1, BRAVO do
		local entry = field.Crystals[index]
		local outline = entry.Outline
		entry.Outline = nil
		if outline then outline:Destroy() end
	end
end

-- The pulse that shows the four the first time they are seen after the scan, and never again. `isPlay`: the view is the
-- player's own, no scene's; one that takes it ends the pulse at once.
local function stepPulse(field: TField, isPlay: boolean)
	if not field.IsFound or field.IsPulsed then return end
	local clock = field.Clock
	local pulseAt = field.PulseAt
	if pulseAt then
		local age = clock - pulseAt
		if isPlay and age < Tune.PULSE_OUT then
			drawPulse(field, age)
		else
			endPulse(field)
		end
		return
	end
	if clock < field.LookAt then return end
	field.LookAt = clock + Tune.SEEN_EVERY
	field.SeenFor = if isPlay and isAllCaught(field) and isSeeing(field) then field.SeenFor + Tune.SEEN_EVERY else 0
	if field.SeenFor >= Tune.SEEN_FOR then beginPulse(field) end
end

-- Where Bravo's four stood when the crystals took them, facing out from their middle.
function Field.Stands(field: TField): { CFrame }
	local stands = {}
	for _, entry in field.Crystals do
		if entry.Stand then table.insert(stands, entry.Stand) end
	end
	return stands
end

-- The top of the crystal standing at `at` (its feet), or nil with none there.
function Field.TopAt(field: TField, at: Vector3): Vector3?
	for _, entry in field.Crystals do
		if (entry.Spec.At - at).Magnitude < 1 then return meteorPieces.TopOf(entry.Crystal) end
	end
	return nil
end

-- Crystal `entry`'s burst heard from where it stands (Tune.BURST_HEARD): a take and a pitch of its own, the last
-- voice let go under it.
local function hear(field: TField, entry: TCrystal, middle: Vector3)
	if field.Clock - field.HeardAt < Tune.BURST_HEARD then return end
	local takes = SoundsCore.FindTakes("Events", "CrystalGrow")
	if not takes or #takes == 0 then return end
	field.HeardAt = field.Clock
	local index = math.random(#takes)
	if #takes > 1 and index == field.HeardTake then index = index % #takes + 1 end
	field.HeardTake = index
	local speed = math.clamp(
		Tune.SPEED_AT_1 - Tune.SPEED_BY_SIZE * (entry.Spec.Size - 1),
		Tune.SPEED_MIN,
		Tune.SPEED_MAX
	) + (math.random() * 2 - 1) * Tune.SPEED_JITTER
	if math.abs(speed - field.HeardSpeed) < Tune.SPEED_APART then
		speed += if speed < field.HeardSpeed then -Tune.SPEED_APART else Tune.SPEED_APART
	end
	field.HeardSpeed = speed
	-- The one still fading is let go now: never more than two at once, and the older on its way out.
	local fading = field.Fading
	if fading then fading.Volume = 0 end
	local last = field.Voice
	field.Fading = if last and last.Parent then last else nil
	if last then
		field.FadingFrom, field.FadingAt = last.Volume, field.Clock
	end
	local voice = SoundsCore.PlayWorldSound(takes[index], middle)
	voice.PlaybackSpeed *= speed
	field.Voice = voice
end

-- Crystal `entry` breaks the sand: its sparkle and ring, chips of it thrown, the floor shouldered up round it.
local function burst(field: TField, entry: TCrystal)
	local feet = entry.Spec.At
	local middle = meteorPieces.MiddleOf(entry.Crystal)
	meteorFx.Grow(feet, middle)
	siegeFx.Chips(feet + Vector3.new(0, 2, 0), math.ceil(Tune.BURST_CHIPS * entry.Spec.Size), TutorialCore.VIOLET)
	-- The floor's colour just past its foot (a ray at its feet would find the crystal itself: shots land on it).
	local past = Vector3.new(TutorialCore.CRYSTAL_FOOT * entry.Spec.Size + 1, 6, 0)
	local _, normal, color = trexFx.FloorUnder(feet + past)
	trexFx.Burrow(feet, normal, color, Vector3.new(math.sin(entry.Spec.Yaw), 0, math.cos(entry.Spec.Yaw)))
	for _, item in entry.Crystal.Prisms do
		item.Flash = 1
	end
	hear(field, entry, middle)
end

-- Crystal `entry` lets go of its dead: its breath, a ring out over the floor and every prism flashing, its tick heard
-- (one at a time, as the mission's crystal's raise).
local function raise(field: TField, entry: TCrystal)
	local crystal = entry.Crystal
	local middle = meteorPieces.MiddleOf(crystal)
	meteorFx.Breath(middle, crystal.Tint)
	meteorFx.Sparkle(middle, 6)
	-- Two beats: a white one tight round it, and its own running out past that.
	local ring = Tune.RAISE_RING * entry.Spec.Size
	siegeFx.Wave(entry.Spec.At, ring * 0.65, 0.3, Color3.new(1, 1, 1), ring * 0.07)
	siegeFx.Wave(entry.Spec.At, ring, 0.6, TutorialCore.VIOLET, ring * 0.1)
	siegeFx.Chips(middle, Tune.RAISE_CHIPS, TutorialCore.VIOLET)
	for _, item in crystal.Prisms do
		item.Flash = 1
	end
	whiten(entry, 1)
	if field.Clock - field.TickAt < Tune.RAISE_HEARD then return end
	field.TickAt = field.Clock
	SoundsCore.PlayWorldNamed("Events", "CrystalTick", middle)
end

-- The voice let go under the newest burst, fading out (Tune.VOICE_FADE).
local function stepFading(field: TField)
	local fading = field.Fading
	if not fading then return end
	local share = (field.Clock - field.FadingAt) / Tune.VOICE_FADE
	if share >= 1 or not fading.Parent then
		fading.Volume = 0
		field.Fading = nil
		return
	end
	fading.Volume = field.FadingFrom * (1 - share)
end

-- One frame of the field: each crystal's shine and jolts, the scan's ring passing, the four lighting.
-- `isScene`: a scene has the view, not the player.
function Field.Step(field: TField, dt: number, isScene: boolean?)
	field.Clock += dt
	local clock = field.Clock
	bravoFace.Step()
	buildSome(field)
	local beckoned = field.Beckoned
	if beckoned and clock >= field.BeckonAt then
		local isLoud = field.BeckonLoud > 0
		field.BeckonLoud = math.max(field.BeckonLoud - 1, 0)
		field.BeckonAt = clock + (if isLoud then Tune.LOUD_EVERY else Tune.BECKON_EVERY)
		whiten(beckoned, if isLoud then 1 else Tune.BECKON_WHITE)
		local foot = TutorialCore.CRYSTAL_FOOT * beckoned.Spec.Size
		local ring = foot * (if isLoud then Tune.LOUD_RING else Tune.BECKON_RING)
		SoundsCore.PlayFlatNamed("Station.Field", "Beckon")
		siegeFx.Wave(beckoned.Spec.At, ring, Tune.BECKON_SECONDS, field.BeckonColor, ring * 0.14)
		siegeFx.Glints(meteorPieces.MiddleOf(beckoned.Crystal), Tune.SHARD_GLINTS, TutorialCore.VIOLET)
	end
	local parts, frames = field.Parts, field.Frames
	table.clear(parts)
	table.clear(frames)
	local count = 0
	local hasStood = false
	local from = field.ScanFrom
	local scanned = clock - field.ScanAt
	local reach = Scan.ReachAt(field.ScanReach, field.ScanSeconds, scanned)
	meteorPieces.Watch(Workspace.CurrentCamera.CFrame)
	for _, entry in field.Crystals do
		if from and not entry.IsSwept and ((entry.Spec.At - from) * FLAT).Magnitude <= reach then
			entry.IsSwept = true
			for _, item in entry.Crystal.Prisms do
				item.Flash = math.max(item.Flash, if entry.IsBravo then 1 else 0.7)
			end
			if entry.IsBravo then
				reveal(field, entry)
				field.IsFound = true
			end
		end
		local burstAt = entry.BurstAt
		if burstAt and clock >= burstAt then
			entry.BurstAt = nil
			burst(field, entry)
		end
		local angerAt = entry.AngerAt
		if angerAt and clock >= angerAt then
			entry.AngerAt = nil
			local middle = meteorPieces.MiddleOf(entry.Crystal)
			whiten(entry, 1)
			meteorPieces.Strike(entry.Crystal, 0, middle, middle - Vector3.new(math.random() - 0.5, 0, 0.6))
			siegeFx.Wave(entry.Spec.At, Tune.ANGER_RING * entry.Spec.Size, 0.5, TutorialCore.VIOLET, 1.5)
			siegeFx.Chips(middle, Tune.ANGER_CHIPS, TutorialCore.VIOLET)
		end
		-- Made as soon as the bodies are (bravoSquad.Warm), hidden until the scan: never built on its beat. One a
		-- frame.
		if entry.IsBravo and not entry.Trooper and not hasStood then
			standTrooper(field, entry)
			hasStood = entry.Trooper ~= nil
		end
		stepFlare(entry, dt)
		-- Raising: its fuse run down toward its raise, let go on it.
		local left, fuse = Tune.FOREVER, Tune.FOREVER
		local raiseAt, chargeFrom = entry.RaiseAt, entry.ChargeFrom
		if raiseAt and chargeFrom then
			if clock >= raiseAt then
				entry.RaiseAt, entry.ChargeFrom = nil, nil
				raise(field, entry)
			else
				local share = (clock - chargeFrom) / math.max(raiseAt - chargeFrom, 1e-3)
				left, fuse = Tune.RAISE_FUSE - (Tune.RAISE_FUSE - Tune.RAISE_LEFT) * share, Tune.RAISE_FUSE
				whiten(entry, Tune.WHITE_CHARGE * share * share)
			end
		end
		stepWhite(entry, dt)
		count = meteorPieces.Step(entry.Crystal, clock, dt, left, fuse, parts, frames, count)
	end
	meteorPieces.Watch(nil)
	if count > 0 then Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged) end
	if from and scanned > field.ScanSeconds then field.ScanFrom = nil end
	stepPulse(field, not isScene)
	stepFading(field)
	raiseShard.Step(dt)
end

function Field.Destroy(field: TField)
	raiseShard.Clear()
	for _, entry in field.Crystals do
		meteorPieces.FreeCrystal(entry.Crystal)
	end
	field.Folder:Destroy()
	table.clear(field.Crystals)
	table.clear(field.ByPart)
end

return Field
