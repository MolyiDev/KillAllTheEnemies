-- Break the Crystals (MissionsService/Kinds/Crystals) as this client draws it: each giant crystal's floor warning, what
-- brings it (a meteor out of the sky; under a rock roof nothing falls, and it bursts up out of the floor it is rooted in:
-- Utils/rootCrystalShow), the crystal coming up, beating faster toward each raise and throwing its light to every body it
-- wakes, its blows and the prisms breaking off it as its health goes, its breaking, and the last one's burst rolling out
-- over the map. Each that stands is asked for, as the tutorial asks for its own (goalGuide): arrows to it until it is
-- broken, and a white beat on it until they shoot one. Drawn with the meteor shower's pieces and effects (meteorPieces,
-- meteorFx), its cluster grown SCALE times: a stand-in until the giant crystal has a model of its own. The HUD reads
-- Bar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Signal = require(ReplicatedStorage.Packages.Signal)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local PieceEvents = require(script.Parent.Parent.PieceEvents)
local CoinsController = require(script.Parent.Parent.Parent.CoinsController)
local EdgeMarkController = require(script.Parent.Parent.Parent.EdgeMarkController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local DamageNumbersController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.DamageNumbersController)
local bore = require(script.Parent.Parent.Parent.Parent.Utils.bore)
local crystalWhite = require(script.Parent.Parent.Parent.Parent.Utils.crystalWhite)
local goalGuide = require(script.Parent.Parent.Parent.Parent.Utils.goalGuide)
local meteorFx = require(script.Parent.Parent.Parent.Parent.Utils.meteorFx)
local meteorPieces = require(script.Parent.Parent.Parent.Parent.Utils.meteorPieces)
local rootCrystalShow = require(script.Parent.Parent.Parent.Parent.Utils.rootCrystalShow)
local siegeFx = require(script.Parent.Parent.Parent.Parent.Utils.siegeFx)
local blasts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.blasts)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local targetHits = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.targetHits)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local ServerNetworkMissions = NetworkMeta.Server.Missions
local LocalPlayer = Players.LocalPlayer
local UP = Vector3.yAxis
local SOUND_GROUP = "Events"
local COLOR = meteorFx.CRYSTAL.Hue

local Tune = table.freeze({
	-- How many times the shower's crystal one is drawn (GiantCrystal's CollisionSize follows it), and its meteor.
	SCALE = 2,
	ROCK_SCALE = 1.8,
	-- Its meteor is seen for the last FALL_SHOWN seconds of its warning, along FALL_LENGTH studs of sky at ELEVATION
	-- degrees over the floor, out of a side its place picks (every client draws it alike).
	FALL_SHOWN = 1.4,
	FALL_LENGTH = 320,
	ELEVATION = 50,
	SMOKE_HOLD = 2.8,
	-- How long its crater stays: as long as its crystal, which ends it as it breaks (with its pedestal's sinking) or as
	-- the mission is taken away, so this is only a bound.
	CRATER = 600,
	GROW_DELAY = 0.12,
	GROW_FX_DELAY = 0.1,
	-- Out of the floor instead: its prisms are driven up DRIVE times as fast as a map's own crystal pushes, and its tallest,
	-- the last, is felt again.
	DRIVE = 2.3,
	DRIVE_REACH = 24,
	DRIVE_SHAKE = 1.5,
	DRIVE_SHAKE_SECONDS = 0.45,
	DRIVE_PUNCH = 3,
	-- The rumble under a floor about to break, its sound this long: one heard late comes in part way.
	RUMBLE = 2.6,
	-- Its rock goes back down its hole this long after it breaks.
	ROOT_HOLD = 0.3,
	-- Its raises (MissionsService/Kinds/Crystals' RAISE_SECONDS and FIRST_RAISE_SECONDS), which its beat quickens toward:
	-- meteorPieces draws it as a fuse of FUSE seconds that runs down to REST_LEFT and never into its last moment.
	RAISE_SECONDS = 6,
	FIRST_RAISE_SECONDS = 3,
	RAISE_LATE = 0.5,
	FUSE = 13,
	REST_LEFT = 3,
	-- A prism or more breaks off at each quarter of its health gone.
	STAGES = 4,
	HIT_FX_SECONDS = 0.1,
	PEDESTAL_HOLD = 1.4,
	BARREN_HOLD = 1,
	-- Asked for (goalGuide), it goes this white with each beat, all of it as it calls (its white copies this much
	-- bigger than its prisms); the arrows end STOP studs off it, and its rings run RING out.
	WHITE = 0.6,
	WHITE_GROW = 1.05,
	STOP = 12,
	RING = 18,
	-- A screen mark over it, past this many studs off the camera's focus.
	MARK_FROM = 40,
	-- The view's answer, full within NEAR studs and gone at REACH.
	SHAKE_NEAR = 24,
	SHAKE_REACH = 200,
	SHAKE_ROUGHNESS = 0.4,
	LAND_SHAKE = 2.4,
	LAND_SHAKE_SECONDS = 0.7,
	LAND_PUNCH = 4.5,
	RAISE_SHAKE = 0.5,
	BREAK_SHAKE = 2,
	BREAK_SHAKE_SECONDS = 0.6,
	BREAK_PUNCH = 4,
	LAST_SHAKE = 4,
	LAST_SHAKE_SECONDS = 1.4,
	LAST_PUNCH = 9,
	-- The last one's burst: waves of light this far out, this thick, each after the one before; and its pillar.
	BURST_REACH = 260,
	BURST_THICK = 4.5,
	BURST_WAVES = 3,
	BURST_GAP = 0.16,
	BREAK_REACH = 34,
	PILLAR = 110,
})

-- How a place of the pair stands.
local EPlace = table.freeze({
	Sky = 0,
	Standing = 1,
	Broken = 2,
})

type TFall = {
	At: Vector3,
	Radius: number,
	LandsAt: number,
	WarnSeconds: number,
	Way: Vector3,
	Warning: meteorFx.TWarning?,
	Rock: meteorPieces.TRock?,
	Carrier: meteorFx.TCarrier?,
	LandedAt: number?,
	-- It comes up out of the floor, not down: no meteor.
	IsRooted: boolean,
}

type TStanding = {
	InstanceId: number,
	Drawn: meteorPieces.TCrystal,
	GrowFxAt: number?,
	-- The clock its next raise comes at, and how long its beat climbs to it.
	RaisesAt: number,
	RaiseIn: number,
	HitFxAt: number,
	Stage: number,
	IsDone: boolean,
	-- Made as it is first asked for.
	White: crystalWhite.TGlow?,
}

-- A wave of the last burst still to be thrown.
type TWave = { At: number, Center: Vector3, Speed: number }

export type TPlace = { State: number, Health: number }

local Crystals = {}

Crystals.Name = "Crystals"
Crystals.EPlace = EPlace

-- What the HUD's plate draws of the pair on the map: whether one is (IsUp) and each of its two places.
Crystals.Bar = {
	IsUp = false,
	Places = { { State = EPlace.Sky, Health = 1 }, { State = EPlace.Sky, Health = 1 } } :: { TPlace },
}
-- (), as a pair is let go; and once both are broken (false: taken away).
Crystals.OnStarted = Signal.new()
Crystals.OnEnded = Signal.new()

local bar = Crystals.Bar
local falls: { [number]: TFall } = {}
local crystals: { [number]: TStanding } = {}
-- The crater each place's fall left, until its crystal is broken.
local craters: { [number]: meteorFx.TCrater } = {}
-- Under a rock roof, what is drawn round each place's crystal: its floor, its hole and its light.
local roots: { [number]: rootCrystalShow.TRoot } = {}
-- Bodies whose hits draw no flesh, each let go at an os.clock after its end.
local releaseAt: { [number]: number } = {}
local flashing: { { Warning: meteorFx.TWarning, At: Vector3, Radius: number } } = {}
local waves: { TWave } = {}
local lastFrameAt = os.clock()
local clock = 0
local random = Random.new()

local function markKey(slot: number): string
	return `GiantCrystal{slot}`
end

-- The two standing, as what the run asks of this player: arrows to both, both beating white until they shoot one.
local goal = goalGuide.New({
	Priority = goalGuide.EPriority.Mission,
	Until = "Struck",
	Beat = function(slot: number, isLoud: boolean)
		local crystal = crystals[slot]
		if not crystal or crystal.IsDone then return end
		local white = crystal.White or crystalWhite.Glow(crystal.Drawn, Tune.WHITE_GROW)
		crystal.White = white
		crystalWhite.Flash(white, if isLoud then 1 else Tune.WHITE)
		if isLoud then EdgeMarkController.Hit(markKey(slot)) end
	end,
})
local reusableParts: { BasePart } = {}
local reusableFrames: { CFrame } = {}

local function play(name: string, at: Vector3)
	SoundsCore.PlayWorldNamed(SOUND_GROUP, name, at)
end

-- The view's answer to a blow at `at`: shaken by distance, with a lens punch to match.
local function feel(at: Vector3, magnitude: number, seconds: number, punch: number?)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local distance = (camera.CFrame.Position - at).Magnitude
	local share = 1 - math.clamp((distance - Tune.SHAKE_NEAR) / (Tune.SHAKE_REACH - Tune.SHAKE_NEAR), 0, 1)
	if share <= 0 then return end
	CameraController.Shake(magnitude * share, Tune.SHAKE_ROUGHNESS, seconds)
	if punch then fovPunch.Punch(punch * share, seconds * 0.6) end
end

rootCrystalShow.OnFeel = feel

-- Its place in the pair, 1 or 2.
local function placeOf(slot: number): TPlace
	return bar.Places[(slot - 1) % #bar.Places + 1]
end

-- The way up the path of the meteor that brings place `slot`.
local function wayOf(slot: number): Vector3
	local own = Random.new(slot * 7 + 3)
	local yaw = own:NextNumber(0, 2 * math.pi)
	local elevation = math.rad(Tune.ELEVATION + own:NextNumber(-6, 6))
	return Vector3.new(math.cos(yaw) * math.cos(elevation), math.sin(elevation), math.sin(yaw) * math.cos(elevation))
end

-- Turned so it faces this client's camera, flat.
local function facing(at: Vector3): CFrame
	local camera = Workspace.CurrentCamera
	local toward = if camera then camera.CFrame.Position else at - Vector3.zAxis
	local flat = Vector3.new(toward.X - at.X, 0, toward.Z - at.Z)
	if flat.Magnitude < 1e-3 then return CFrame.identity end
	return CFrame.lookAt(Vector3.zero, flat)
end

local function dropFall(slot: number)
	local fall = falls[slot]
	if not fall then return end
	falls[slot] = nil
	local warning, rock, carrier = fall.Warning, fall.Rock, fall.Carrier
	if warning then meteorFx.FreeWarning(warning) end
	if rock then
		-- Pooled with the shower's: given back at their size.
		rock.Model:ScaleTo(1)
		meteorPieces.FreeRock(rock)
	end
	if carrier then meteorFx.FreeCarrier(carrier) end
end

local function endCrater(slot: number, delay: number)
	local crater = craters[slot]
	if not crater then return end
	craters[slot] = nil
	meteorFx.EndCrater(crater, delay)
end

local function dropRoot(slot: number)
	local root = roots[slot]
	if not root then return end
	roots[slot] = nil
	rootCrystalShow.Free(root)
end

-- What is drawn round the crystal of place `slot`, which stands or will at `at`.
local function rootOf(slot: number, at: Vector3): rootCrystalShow.TRoot
	local root = roots[slot] or rootCrystalShow.New(at)
	roots[slot] = root
	return root
end

local function release(instanceId: number)
	releaseAt[instanceId] = os.clock() + Tune.BARREN_HOLD
end

-- ============================== A crystal coming

local function land(slot: number, fall: TFall)
	if fall.LandedAt then return end
	fall.LandedAt = clock
	local warning = fall.Warning
	if warning then
		fall.Warning = nil
		meteorFx.WarningLanded(warning)
		table.insert(flashing, { Warning = warning, At = fall.At, Radius = fall.Radius })
	end
	if fall.IsRooted then
		rootCrystalShow.Erupt(rootOf(slot, fall.At))
		siegeFx.Wave(fall.At, Tune.BREAK_REACH, 0.5, COLOR, 2.5)
		play("RootBurst", fall.At)
		feel(fall.At, Tune.LAND_SHAKE, Tune.LAND_SHAKE_SECONDS, Tune.LAND_PUNCH)
		placeOf(slot).State = EPlace.Standing
		return
	end

	local rock = fall.Rock
	if rock then
		meteorPieces.BreakRock(rock, fall.At)
		rock.Model:ScaleTo(1)
		meteorPieces.FreeRock(rock)
		fall.Rock = nil
	end
	local carrier = fall.Carrier
	if carrier then meteorFx.Light(carrier, false, fall.At + UP * 2) end
	endCrater(slot, 0)
	craters[slot] = meteorFx.Land(fall.At, fall.Radius, true, Tune.CRATER)
	siegeFx.Wave(fall.At, Tune.BREAK_REACH, 0.5, COLOR, 2.5)
	play("MeteorLand", fall.At)
	feel(fall.At, Tune.LAND_SHAKE, Tune.LAND_SHAKE_SECONDS, Tune.LAND_PUNCH)
	placeOf(slot).State = EPlace.Standing
end

local function stepFall(slot: number, fall: TFall, now: number, dt: number)
	local landedAt = fall.LandedAt
	if landedAt then
		if clock - landedAt >= Tune.SMOKE_HOLD then dropFall(slot) end
		return
	end

	local left = fall.LandsAt - now
	local warning = fall.Warning
	if warning then
		local share = 1 - math.clamp(left / math.max(fall.WarnSeconds, 1e-3), 0, 1)
		meteorFx.DrawWarning(warning, fall.At, fall.Radius, share, left, dt)
	end
	if left <= 0 then
		land(slot, fall)
		return
	end
	if fall.IsRooted then
		rootCrystalShow.Rise(rootOf(slot, fall.At), left)
		return
	end
	if left > Tune.FALL_SHOWN then return end

	local at = fall.At + fall.Way * Tune.FALL_LENGTH * (left / Tune.FALL_SHOWN)
	local fallen = Tune.FALL_SHOWN - left
	local rock, carrier = fall.Rock, fall.Carrier
	if not rock or not carrier then
		local taken = meteorPieces.TakeRock(slot, true, meteorFx.Folder())
		taken.Model:ScaleTo(Tune.ROCK_SCALE)
		local lit = meteorFx.NewCarrier(taken.Color)
		fall.Rock, fall.Carrier = taken, lit
		meteorFx.Light(lit, true, at)
		play("MeteorFall", fall.At + fall.Way * Tune.FALL_LENGTH * 0.3)
		rock, carrier = taken, lit
	end
	meteorPieces.PlaceRock(rock :: meteorPieces.TRock, at, clock, fallen, fallen / Tune.FALL_SHOWN);
	(carrier :: meteorFx.TCarrier).Part.CFrame = CFrame.new(at)
end

-- ============================== A crystal standing

-- The prisms its health has cost it so far, broken off it (at once for a player who comes in on it).
local function mineTo(crystal: TStanding, health: number, isShown: boolean)
	local stage = math.clamp(math.floor((1 - health) * Tune.STAGES), 0, Tune.STAGES - 1)
	if stage <= crystal.Stage then return end
	crystal.Stage = stage
	local drawn = crystal.Drawn
	if not isShown then
		meteorPieces.MineTo(drawn, stage, nil)
		return
	end
	local middle = meteorPieces.MiddleOf(drawn)
	meteorPieces.MineTo(drawn, stage, function(at: Vector3, color: Color3)
		meteorFx.BreakOff(drawn.Feet, at, color)
		middle = at
	end, clock)
	play("CrystalStep", middle)
	feel(drawn.Feet, Tune.RAISE_SHAKE, 0.25)
end

local function addMark(slot: number, crystal: TStanding)
	EdgeMarkController.Add(markKey(slot), {
		Picture = EIcons.MeteorCrystal,
		Accent = COLOR,
		ShowFrom = Tune.MARK_FROM,
		Height = 4,
		Where = function(): Vector3?
			return if crystals[slot] == crystal then meteorPieces.TopOf(crystal.Drawn) else nil
		end,
	})
end

local function dropCrystal(slot: number)
	local crystal = crystals[slot]
	if not crystal then return end
	crystals[slot] = nil
	meteorPieces.FreeCrystal(crystal.Drawn)
	release(crystal.InstanceId)
end

local function stepCrystal(slot: number, crystal: TStanding, dt: number, count: number): number
	local drawn = crystal.Drawn
	-- Its beat quickens toward its next raise, and lets go as it comes, or rests when none did (a boss is up, or all it
	-- may raise are standing).
	local charge = if crystal.IsDone or TimeCore.GameClock > crystal.RaisesAt + Tune.RAISE_LATE
		then 0
		else 1 - math.clamp((crystal.RaisesAt - TimeCore.GameClock) / math.max(crystal.RaiseIn, 0.1), 0, 1)
	local left = Tune.FUSE - (Tune.FUSE - Tune.REST_LEFT) * charge
	local white = crystal.White
	if white then crystalWhite.Settle(white, dt) end
	local isGone
	count, isGone = meteorPieces.Step(drawn, clock, dt, left, Tune.FUSE, reusableParts, reusableFrames, count)
	if isGone then
		dropCrystal(slot)
		return count
	end
	local root = roots[slot]
	if root and not crystal.IsDone then
		-- None is coming once it is late: its light rests.
		local raisesIn = crystal.RaisesAt - TimeCore.GameClock
		rootCrystalShow.Hold(root, drawn, if raisesIn > 0 then raisesIn else math.huge)
	end
	local growFxAt = crystal.GrowFxAt
	if growFxAt and clock >= growFxAt then
		crystal.GrowFxAt = nil
		meteorFx.Grow(drawn.Feet, meteorPieces.MiddleOf(drawn))
		play("CrystalGrow", drawn.Feet)
	end

	return count
end

-- ============================== The frame

-- One of its prisms shoved up out of the floor at `at`: the last is the tallest, standing where it will.
local function shoved(slot: number, feet: Vector3, at: Vector3, way: Vector3, isLast: boolean)
	meteorFx.Shove(at, way, feet.Y)
	if not isLast then return end
	local crystal = crystals[slot]
	if crystal then meteorFx.Grow(feet, meteorPieces.MiddleOf(crystal.Drawn)) end
	siegeFx.Wave(feet, Tune.DRIVE_REACH, 0.4, COLOR, 2)
	feel(feet, Tune.DRIVE_SHAKE, Tune.DRIVE_SHAKE_SECONDS, Tune.DRIVE_PUNCH)
end

-- Once a frame from MissionsController's step (PreRender). meteorFx and siegeFx are stepped by the events' own kinds.
function Crystals.Step()
	local real = os.clock()
	local dt = math.min(real - lastFrameAt, 1 / 15) * TimeCore.TimeScale
	lastFrameAt = real
	clock += dt

	for index = #flashing, 1, -1 do
		local item = flashing[index]
		if meteorFx.DrawWarning(item.Warning, item.At, item.Radius, 1, 0, dt) then continue end
		meteorFx.FreeWarning(item.Warning)
		table.remove(flashing, index)
	end
	for slot, fall in falls do
		stepFall(slot, fall, TimeCore.GameClock, dt)
	end

	table.clear(reusableParts)
	table.clear(reusableFrames)
	local count = 0
	for slot, crystal in crystals do
		count = stepCrystal(slot, crystal, dt, count)
	end
	if count > 0 then Workspace:BulkMoveTo(reusableParts, reusableFrames, Enum.BulkMoveMode.FireCFrameChanged) end
	rootCrystalShow.Step(roots, dt, TimeCore.TimeScale)

	for index = #waves, 1, -1 do
		local wave = waves[index]
		if clock < wave.At then continue end
		table.remove(waves, index)
		-- Steady: the server kills each body as it reaches it.
		siegeFx.Wave(wave.Center, Tune.BURST_REACH, Tune.BURST_REACH / wave.Speed, COLOR, Tune.BURST_THICK, true)
	end
	for instanceId, at in releaseAt do
		if real < at then continue end
		releaseAt[instanceId] = nil
		targetHits.Barren[instanceId] = nil
	end
end

function Crystals.Clear()
	for slot in falls do
		dropFall(slot)
		goalGuide.Drop(goal, slot, false)
	end
	for slot in crystals do
		goalGuide.Drop(goal, slot, false)
		dropCrystal(slot)
		EdgeMarkController.End(markKey(slot), "Gone")
	end
	for slot in craters do
		endCrater(slot, 0)
	end
	for slot in roots do
		dropRoot(slot)
	end
	rootCrystalShow.Clear()
	table.clear(waves)
	if not bar.IsUp then return end
	bar.IsUp = false
	Crystals.OnEnded:Fire(false)
end

-- ============================== The server's word

-- The pair of place `slot` on the HUD's plate: new with its first.
local function showPair(slot: number)
	if bar.IsUp then return end
	bar.IsUp = true
	for index, place in bar.Places do
		place.State = EPlace.Sky
		place.Health = 1
		-- A player who comes in on the pair's second alone: the first is broken already.
		if index < (slot - 1) % #bar.Places + 1 then
			place.State = EPlace.Broken
			place.Health = 0
		end
	end
	Crystals.OnStarted:Fire()
end

ServerNetworkMissions.CrystalFalling.On(function(slot: number, at: Vector3, radius: number, seconds: number)
	dropFall(slot)
	showPair(slot)
	meteorFx.WantShards()
	local place = placeOf(slot)
	place.State, place.Health = EPlace.Sky, 1
	goalGuide.Expect(goal, slot, at)
	local isRooted = bore.HasRoof()
	falls[slot] = {
		At = at,
		Radius = radius,
		LandsAt = TimeCore.GameClock + seconds,
		WarnSeconds = seconds,
		Way = wayOf(slot),
		Warning = meteorFx.NewWarning(radius),
		Rock = nil,
		Carrier = nil,
		LandedAt = nil,
		IsRooted = isRooted,
	}
	if not isRooted then
		play("MeteorWarn", at)
		return
	end
	dropRoot(slot)
	rootOf(slot, at)
	local _, sound = SoundsCore.PlayWorldNamed(SOUND_GROUP, "RootRumble", at)
	if sound then sound.TimePosition = math.max(Tune.RUMBLE - seconds, 0) end
end)

ServerNetworkMissions.CrystalLanded.On(
	function(slot: number, instanceId: number, at: Vector3, maxHealth: number, health: number, isGrown: boolean)
		dropCrystal(slot)
		showPair(slot)
		-- For who came in with it standing: nothing told them it was coming.
		meteorFx.WantShards()
		local fall = falls[slot]
		-- The server lands it on its own clock: one this client has not drawn down yet lands now.
		local isJustDown = fall ~= nil and fall.LandedAt == nil
		if fall then land(slot, fall) end

		local drawn = meteorPieces.NewCrystal(instanceId, slot, at, facing(at), maxHealth, Tune.SCALE)
		drawn.Model.Parent = meteorFx.Folder()
		targetHits.Barren[instanceId] = true
		releaseAt[instanceId] = nil
		local crystal: TStanding = {
			InstanceId = instanceId,
			Drawn = drawn,
			GrowFxAt = nil,
			RaisesAt = TimeCore.GameClock + Tune.FIRST_RAISE_SECONDS,
			RaiseIn = Tune.FIRST_RAISE_SECONDS,
			HitFxAt = -math.huge,
			Stage = 0,
			IsDone = false,
			White = nil,
		}
		crystals[slot] = crystal
		addMark(slot, crystal)
		goalGuide.Stand(goal, slot, at, Tune.STOP, Tune.RING, meteorPieces.MiddleOf(drawn))
		local place = placeOf(slot)
		place.State, place.Health = EPlace.Standing, health
		mineTo(crystal, health, false)
		local isRooted = bore.HasRoof()
		if isGrown then
			meteorPieces.Show(drawn)
			if isRooted then rootCrystalShow.Stand(rootOf(slot, at)) end
			return
		end
		if isRooted then
			-- One this client was never warned of: its floor breaks all the same.
			if not fall then rootCrystalShow.Erupt(rootOf(slot, at)) end
			drawn.Light.Enabled = false
			meteorPieces.Drive(drawn, clock, Tune.DRIVE, function(from: Vector3, way: Vector3, _, isLast: boolean)
				shoved(slot, at, from, way, isLast)
			end)
			return
		end
		local growAt = clock + (if isJustDown then Tune.GROW_DELAY else 0)
		meteorPieces.Grow(drawn, growAt)
		crystal.GrowFxAt = growAt + Tune.GROW_FX_DELAY
	end
)

PieceEvents.OnHealth:Connect(function(slot: number, health: number)
	if PieceEvents.Mission ~= Crystals.Name then return end
	local place = placeOf(slot)
	place.Health = health
	local crystal = crystals[slot]
	if crystal and not crystal.IsDone then mineTo(crystal, health, true) end
end)

ServerNetworkMissions.CrystalRaised.On(function(slot: number, spots: { Vector3 })
	local crystal = crystals[slot]
	if not crystal or crystal.IsDone then return end
	crystal.RaisesAt = TimeCore.GameClock + Tune.RAISE_SECONDS
	crystal.RaiseIn = Tune.RAISE_SECONDS
	local drawn = crystal.Drawn
	local middle = meteorPieces.MiddleOf(drawn)
	meteorFx.Breath(middle, drawn.Tint)
	siegeFx.Wave(drawn.Feet, Tune.BREAK_REACH * 0.6, 0.45, COLOR, 1.4)
	for _, spot in spots do
		meteorFx.Sparkle(spot + UP * 1.5, 5)
		meteorFx.Twinkle(spot + UP * 3, drawn.Tint)
	end
	play("CrystalTick", middle)
	feel(drawn.Feet, Tune.RAISE_SHAKE, 0.25)
end)

PieceEvents.OnBroken:Connect(
	function(slot: number, at: Vector3, takers: { Player }, golds: { number }, isLast: boolean, speed: number)
		if speed <= 0 then return end
		dropFall(slot)
		local crystal = crystals[slot]
		local middle = if crystal then meteorPieces.MiddleOf(crystal.Drawn) else at + UP * 8
		local root = roots[slot]
		if crystal and not crystal.IsDone then
			crystal.IsDone = true
			meteorPieces.Shatter(crystal.Drawn, clock)
			meteorPieces.Sink(crystal.Drawn, clock + (if root then Tune.ROOT_HOLD else Tune.PEDESTAL_HOLD))
		end
		if root then
			rootCrystalShow.Break(root)
			play("RootPulled", at)
		end
		endCrater(slot, Tune.PEDESTAL_HOLD)
		EdgeMarkController.End(markKey(slot), "Done")
		goalGuide.Drop(goal, slot, true)
		local place = placeOf(slot)
		place.State, place.Health = EPlace.Broken, 0

		-- What it takes is thrown out of it as its edge gets there.
		blasts.Roll(at + UP * 2, speed, if isLast then Tune.BURST_REACH else Tune.BREAK_REACH)
		meteorFx.Mined(at, middle)
		meteorFx.Burst(at, middle, if isLast then 30 else 15)
		play("CrystalMined", middle)
		play("CrystalBurst", middle)
		if isLast then
			siegeFx.Pillar(at, COLOR, Tune.PILLAR)
			if root then
				rootCrystalShow.Last(at, speed)
				SoundsCore.PlayFlatNamed(SOUND_GROUP, "RootsDie")
			end
			for index = 1, Tune.BURST_WAVES do
				table.insert(waves, { At = clock + Tune.BURST_GAP * (index - 1), Center = at, Speed = speed })
			end
			-- The whole map feels it, however far.
			CameraController.Shake(Tune.LAST_SHAKE, Tune.SHAKE_ROUGHNESS, Tune.LAST_SHAKE_SECONDS)
			fovPunch.Punch(Tune.LAST_PUNCH, 0.6)
		else
			siegeFx.Wave(at, Tune.BREAK_REACH, 0.5, COLOR, 3)
			feel(at, Tune.BREAK_SHAKE, Tune.BREAK_SHAKE_SECONDS, Tune.BREAK_PUNCH)
		end

		for index, taker in takers do
			local gold = golds[index] or 0
			if gold <= 0 then continue end
			CoinsController.Throw(middle, gold, false, "Fountain", taker)
			if taker ~= LocalPlayer then continue end
			DamageNumbersController.ShowGold(middle, gold)
		end
		for _, other in bar.Places do
			if other.State ~= EPlace.Broken then return end
		end
		if not bar.IsUp then return end
		bar.IsUp = false
		Crystals.OnEnded:Fire(true)
	end
)

targetHits.Damaged:Connect(function(bodyId: number, attackerId: number, damage: number, chest: Vector3)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	for slot, crystal in crystals do
		if crystal.InstanceId ~= bodyId or crystal.IsDone then continue end
		goalGuide.Struck(goal, attackerId)
		local drawn = crystal.Drawn
		meteorPieces.Strike(drawn, damage, chest, camera.CFrame.Position)
		if clock - crystal.HitFxAt < Tune.HIT_FX_SECONDS then return end
		crystal.HitFxAt = clock
		EdgeMarkController.Hit(markKey(slot))
		local top = meteorPieces.TopOf(drawn)
		local hit = Vector3.new(chest.X, math.min(chest.Y, top.Y - 0.5), chest.Z)
		meteorFx.Hit(
			drawn.Feet,
			hit + Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-2, 3), random:NextNumber(-1, 1))
		)
		return
	end
end)

return Crystals
