-- The treasure hunt (EventsService/Kinds/Hunt) as this client draws it: each dirt mound built up out of the floor as
-- the server raises it, a glint off the ones still to dig, blows squashing a mound and throwing its dirt, a layer
-- blowing off at each step, the gold light leaking out of one with a chest and the Wooden Chest coming up through it a
-- notch a step, a dug mound's last burst, the chest's rattle and pop with its Gold and Gems fountaining to whoever dug
-- it, a blow from too far answered with a word in its number's place, a dud where it landed and the edge of the
-- mound's reach lit on the floor nearest the player, the mounds sinking at the end, each on its patch of dug earth
-- (left lying a while where one was dug), and what the HUD's hunt panel (Bar) and the banners (OnStarted, OnEnded)
-- show of it. The mounds, patches and chests are Utils/huntPieces, the effects Utils/huntFx; the server's body is a
-- rig-less enemy (TEnemy.IsProp) that every gun and ability hits from within its HitReach.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local CoinsController = require(script.Parent.Parent.Parent.CoinsController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local DamageNumbersController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.DamageNumbersController)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)
local chestFx = require(script.Parent.Parent.Parent.Parent.Utils.chestFx)
local huntFx = require(script.Parent.Parent.Parent.Parent.Utils.huntFx)
local huntPieces = require(script.Parent.Parent.Parent.Parent.Utils.huntPieces)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local targetHits = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.targetHits)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)

local ServerNetworkEvents = Network.Server.Events
local LocalPlayer = Players.LocalPlayer

local MOUND = DataCore.Enemies.ById[EEnemiesIds.DirtMound]
local MOUND_SIZE = if MOUND then MOUND.CollisionSize else Vector3.new(9, 6.5, 9)
local UP = Vector3.yAxis
-- Its cues, each a clip or a bag of takes under ReplicatedStorage.Sounds.Events, silent until it is there.
local SOUND_GROUP = "Events"

-- How it ended (Events.HuntEnded), as EventsService/Kinds/Hunt numbers it.
local EOutcome = table.freeze({
	AllFound = 0,
	TimeUp = 1,
	Gone = 2,
})

local Tune = table.freeze({
	-- A mound sinking at the end puffs its dirt every SINK_PUFF_EVERY (sparse enough that its shaking shows through).
	SINK_PUFF_EVERY = 0.45,
	-- A glint off one mound still to dig every SPARKLE_EVERY.
	SPARKLE_EVERY = 0.18,
	-- The reach's edge is lit for a mound at most this often.
	REACH_SECONDS = 0.9,
	-- A body dug stays listed this long after its kill, so every Killed listener still finds it barren.
	BARREN_HOLD = 1,
	-- The view's answer to its chest's pop, within REACH studs, full within NEAR, and the opener's own lens punch.
	POP_SHAKE = 0.8,
	POP_SHAKE_SECONDS = 0.4,
	POP_PUNCH = 3,
	POP_PUNCH_SECONDS = 0.35,
	SHAKE_NEAR = 18,
	SHAKE_REACH = 90,
	SHAKE_ROUGHNESS = 0.35,
	-- The Gems' figure stands this far over the Gold's, which would cover it at the same height.
	GEMS_LIFT = 3.5,
	-- A dug-out mound's coins leave from this far over its floor.
	COINS_LIFT = 2,
	-- Each step of a mound (and each notch its chest comes up) plays this much faster than the last: closer to the prize.
	STAGE_CLIMB = 0.06,
	-- The chest's rattle is cut so its beat falls this far in: on its opening, EventsService/Kinds/Hunt's OPEN_SECONDS
	-- after the dig. A chest opening sooner than this (a late word) is not rattled; RATTLE_SLACK covers the wire's f32
	-- (1.3 arrives as 1.2999999).
	RATTLE_LEAD = 1.3,
	RATTLE_SLACK = 0.01,
})

-- The words a blow from too far shows in its number's place, in turn.
local TOO_FAR_WORDS = table.freeze({ "TOO FAR!", "GET CLOSER!", "MOVE IN!" })

local Hunt = {}

-- (as the hunt starts): the HUD's banner.
Hunt.OnStarted = Signal.new()
-- (outcome (EOutcome), the Gold and the Gems its chests paid this player), as it ends.
Hunt.OnEnded = Signal.new()
Hunt.EOutcome = EOutcome

-- What the HUD's hunt panel draws of it while it runs (never with a boss): whether it is on, its mounds and how many
-- are dug out, its chests and how many are found, the game clock it ends at, what its chests paid this player so far,
-- and once it is over, how (EOutcome; -1 while it runs).
Hunt.Bar = {
	IsUp = false,
	Mounds = 0,
	Dug = 0,
	Chests = 0,
	Found = 0,
	EndsAt = 0,
	OwnGold = 0,
	OwnGems = 0,
	Outcome = -1,
}

local bar = Hunt.Bar
local mounds: { [number]: huntPieces.TMound } = {}
local chests: { [number]: huntPieces.TChest } = {}
-- Dug earth left lying where its mound went.
local patches: { huntPieces.TPatch } = {}
-- Barren ids to let go of, each at an os.clock (BARREN_HOLD after its kill).
local releaseAt: { [number]: number } = {}
local lastFrameAt = os.clock()
-- What it draws moves on this: real seconds at the match's scale, so a stopped match holds everything where it is.
local huntClock = 0
local nextSparkleAt = 0
local tooFarWord = 0
local random = Random.new()
-- Reused for one BulkMoveTo a frame.
local reusableParts: { BasePart } = {}
local reusableFrames: { CFrame } = {}

local function play(name: string, at: Vector3)
	SoundsCore.PlayWorldNamed(SOUND_GROUP, name, at)
end

-- `name` at `at`, `stage` (1 for the first) climbing STAGE_CLIMB a stage.
local function playClimbing(name: string, at: Vector3, stage: number)
	SoundsCore.PlayWorldClimb(SOUND_GROUP, name, at, 1 + Tune.STAGE_CLIMB * math.max(stage - 1, 0))
end

local function shakeBy(at: Vector3, magnitude: number, seconds: number)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local distance = (camera.CFrame.Position - at).Magnitude
	local share = 1 - math.clamp((distance - Tune.SHAKE_NEAR) / (Tune.SHAKE_REACH - Tune.SHAKE_NEAR), 0, 1)
	if share <= 0 then return end
	CameraController.Shake(magnitude * share, Tune.SHAKE_ROUGHNESS, seconds)
end

-- This player's root, off their character entity: nil while it loads or once it is gone.
local function selfRoot(): BasePart?
	local entity = getCharacterEntityFromPlayer(LocalPlayer)
	return if entity then World:get(entity, Components.HumanoidRootPart) else nil
end

-- Turned so its front (-Z) looks at this client's player from `at`, flat; unturned with none.
local function facing(at: Vector3): CFrame
	local root = selfRoot()
	local camera = Workspace.CurrentCamera
	local toward = if root then root.Position elseif camera then camera.CFrame.Position else at - Vector3.zAxis
	local flat = Vector3.new(toward.X - at.X, 0, toward.Z - at.Z)
	if flat.Magnitude < 1e-3 then return CFrame.identity end
	return CFrame.lookAt(Vector3.zero, flat)
end

-- The chest under mound `instanceId` standing at `feet`, made the first time it is told one is there.
local function chestOf(instanceId: number, feet: Vector3): (huntPieces.TChest, boolean)
	local found = chests[instanceId]
	if found then return found, false end
	local made = huntPieces.NewChest(instanceId, feet, facing(feet), huntFx.Folder())
	chests[instanceId] = made
	return made, true
end

local function releaseMound(mound: huntPieces.TMound)
	table.insert(patches, huntPieces.TakePatch(mound, huntClock, huntFx.Folder()))
	mounds[mound.InstanceId] = nil
	releaseAt[mound.InstanceId] = os.clock() + Tune.BARREN_HOLD
	mound.Model:Destroy()
end

local function forgetAll()
	for _, mound in mounds do
		releaseAt[mound.InstanceId] = os.clock() + Tune.BARREN_HOLD
		mound.Model:Destroy()
	end
	table.clear(mounds)
	for _, chest in chests do
		chest.Drawn.Model:Destroy()
	end
	table.clear(chests)
	for _, patch in patches do
		patch.Part:Destroy()
	end
	table.clear(patches)
end

-- One glint off a random mound of the `standing` ones still to dig: what is left to find shimmers.
local function sparkle(standing: number)
	local pick = random:NextInteger(1, standing)
	for _, mound in mounds do
		if mound.SinkFrom or mound.BuiltFrom then continue end
		pick -= 1
		if pick > 0 then continue end
		huntFx.Sparkle(huntPieces.TopOf(mound))
		return
	end
end

-- Once a frame from EventsController's step (PreRender).
function Hunt.Step()
	local real = os.clock()
	local dt = math.min(real - lastFrameAt, 1 / 15) * TimeCore.TimeScale
	lastFrameAt = real
	huntClock += dt
	local clock = huntClock

	table.clear(reusableParts)
	table.clear(reusableFrames)
	local count = 0
	local standing = 0
	for _, mound in mounds do
		local sinkFrom = mound.SinkFrom
		if sinkFrom and clock - sinkFrom >= huntPieces.MOUND_SINK_SECONDS then
			releaseMound(mound)
			continue
		end
		if sinkFrom and clock >= mound.NextPuffAt then
			mound.NextPuffAt = clock + Tune.SINK_PUFF_EVERY
			huntFx.SinkPuff(mound.Feet)
		end
		huntPieces.StepPatch(mound.Patch, clock)
		count = huntPieces.StepMound(mound, clock, dt, reusableParts, reusableFrames, count)
		if not sinkFrom and not mound.BuiltFrom then
			standing += 1
		end
	end
	if count > 0 then Workspace:BulkMoveTo(reusableParts, reusableFrames, Enum.BulkMoveMode.FireCFrameChanged) end

	for i = #patches, 1, -1 do
		local patch = patches[i]
		if huntPieces.StepPatch(patch, clock) then continue end
		patch.Part:Destroy()
		table.remove(patches, i)
	end

	for instanceId, chest in chests do
		local isStanding, isSinkStart = huntPieces.StepChest(chest, clock, dt)
		if isSinkStart then play("HuntChestSink", chest.Feet) end
		if isStanding then continue end
		chests[instanceId] = nil
		chest.Drawn.Model:Destroy()
	end

	if clock >= nextSparkleAt and standing > 0 then
		nextSparkleAt = clock + Tune.SPARKLE_EVERY
		sparkle(standing)
	end

	for instanceId, at in releaseAt do
		if real < at then continue end
		releaseAt[instanceId] = nil
		if not mounds[instanceId] then targetHits.Barren[instanceId] = nil end
	end

	huntFx.StepFrame(TimeCore.TimeScale)
	chestFx.StepFrame(TimeCore.TimeScale)
end

-- ============================== The server's word

ServerNetworkEvents.HuntStarted.On(
	function(seconds: number, moundCount: number, chestCount: number, found: number, dug: number)
		forgetAll()
		bar.IsUp = true
		bar.Mounds = moundCount
		bar.Dug = dug
		bar.Chests = chestCount
		bar.Found = found
		bar.EndsAt = TimeCore.GameClock + seconds
		bar.OwnGold = 0
		bar.OwnGems = 0
		bar.Outcome = -1
		-- Its start's call, heard flat by everybody with its panel (a player who comes in on it hears it as the panel
		-- lands, as the meteor shower's).
		SoundsCore.PlayFlatNamed(SOUND_GROUP, "HuntStart")
		Hunt.OnStarted:Fire()
	end
)

ServerNetworkEvents.HuntMound.On(
	function(instanceId: number, at: Vector3, maxHealth: number, stage: number, hasChest: boolean, isRisen: boolean)
		local old = mounds[instanceId]
		if old then old.Model:Destroy() end
		local mound = huntPieces.NewMound(instanceId, at, maxHealth)
		mounds[instanceId] = mound
		targetHits.Barren[instanceId] = true
		releaseAt[instanceId] = nil
		huntPieces.DigTo(mound, stage, false)
		mound.HasChest = hasChest
		if isRisen then
			huntPieces.ShowPatch(mound)
		else
			huntPieces.Build(mound, huntClock)
			huntFx.Rise(at)
			play("HuntRise", at)
		end
		mound.Model.Parent = huntFx.Folder()
		if not hasChest then return end
		huntPieces.RiseTo((chestOf(instanceId, at)), stage, true)
	end
)

ServerNetworkEvents.HuntStep.On(function(instanceId: number, stage: number, hasChest: boolean)
	local mound = mounds[instanceId]
	if not mound or stage <= mound.Stage then return end
	mound.HasChest = hasChest
	local top = huntPieces.DigTo(mound, stage, true)
	huntFx.Step(mound.Feet, top, huntPieces.BRICKS, hasChest)
	playClimbing("HuntStep", top, stage)
	if not hasChest then return end

	-- The chest under it: its light on at the first step it is told, up a notch at each.
	local chest, isNew = chestOf(instanceId, mound.Feet)
	huntPieces.RiseTo(chest, stage, false)
	huntFx.Nudge(mound.Feet)
	if isNew then
		play("HuntReveal", top)
	else
		playClimbing("HuntChestRise", top, stage - 1)
	end
end)

ServerNetworkEvents.HuntDug.On(function(instanceId: number, at: Vector3, hasChest: boolean, opensIn: number)
	local mound = mounds[instanceId]
	local feet = if mound then mound.Feet else at
	bar.Dug = math.min(bar.Dug + 1, bar.Mounds)
	huntFx.Dug(feet, feet + UP * 2, huntPieces.BRICKS, hasChest)
	if mound then releaseMound(mound) end
	play(if hasChest then "HuntDig" else "HuntEmpty", feet)
	if not hasChest then
		DamageNumbersController.ShowWord(feet + UP * 2, "EMPTY!")
		return
	end

	bar.Found = math.min(bar.Found + 1, bar.Chests)
	-- Never told before (dug out in one blow), it comes up out of the floor from under it.
	local chest = chestOf(instanceId, feet)
	huntPieces.Dig(chest, huntClock, opensIn)
	-- Its shockwave throws the monsters round it out (the server's CHEST_THROW, at this moment).
	huntFx.Shock(feet)
	shakeBy(feet, Tune.POP_SHAKE * 0.75, 0.3)
	if opensIn >= Tune.RATTLE_LEAD - Tune.RATTLE_SLACK then
		play(huntPieces.GradeOf(chest).BuildCue, feet + UP * 1.5)
	end
end)

-- A step or a digging out paid `taker` `coins` coins (`gold` in all, already credited): thrown off the mound's top as a
-- handful, flying into them (this player's held back from the counter until they land), and their figure for this
-- player.
ServerNetworkEvents.HuntCoins.On(function(instanceId: number, at: Vector3, taker: Player, coins: number, gold: number)
	local mound = mounds[instanceId]
	local from = if mound then huntPieces.TopOf(mound) else at + UP * Tune.COINS_LIFT
	CoinsController.Throw(from, gold, false, "Spill", taker, coins)
	if taker ~= LocalPlayer then return end
	DamageNumbersController.ShowGold(from, gold)
end)

ServerNetworkEvents.HuntOpened.On(
	function(instanceId: number, at: Vector3, takers: { Player }, golds: { number }, gems: { number })
		local chest = chests[instanceId]
		local mouth = if chest then huntPieces.MouthOf(chest) else at + UP * 2.7
		if chest then
			huntPieces.Open(chest, huntClock)
		else
			huntFx.Open(mouth)
		end
		local grade = if chest then huntPieces.GradeOf(chest) else chestFx.GradeOf("WoodenChest")
		play(grade.OpenCue, mouth)
		shakeBy(at, Tune.POP_SHAKE * grade.Shake, Tune.POP_SHAKE_SECONDS)

		for i, taker in takers do
			local gold, gemCount = golds[i] or 0, gems[i] or 0
			if gold > 0 then CoinsController.Throw(mouth, gold, false, "Fountain", taker) end
			if gemCount > 0 then CoinsController.Throw(mouth, gemCount, true, "Fountain", taker) end
			if taker ~= LocalPlayer then continue end
			bar.OwnGold += gold
			bar.OwnGems += gemCount
			if gold > 0 then DamageNumbersController.ShowGold(mouth, gold) end
			if gemCount > 0 then DamageNumbersController.ShowGems(mouth + UP * Tune.GEMS_LIFT, gemCount) end
			fovPunch.Punch(Tune.POP_PUNCH + grade.Punch, Tune.POP_PUNCH_SECONDS)
		end
	end
)

ServerNetworkEvents.HuntTooFar.On(function(instanceId: number)
	local mound = mounds[instanceId]
	if not mound then return end
	tooFarWord = tooFarWord % #TOO_FAR_WORDS + 1
	DamageNumbersController.ShowWord(huntPieces.TopOf(mound), TOO_FAR_WORDS[tooFarWord])
	-- Flat: it answers this player's own blow, however far the mound stands.
	SoundsCore.PlayFlatNamed(SOUND_GROUP, "HuntTooFar")
	local root = selfRoot()
	if not root then return end
	local from = root.Position
	huntFx.Dud(mound.Feet, MOUND_SIZE, from, WeaponController.AimOnBody)
	if huntClock - mound.ReachAt < Tune.REACH_SECONDS then return end
	mound.ReachAt = huntClock
	huntFx.Reach(mound.Feet, from)
end)

ServerNetworkEvents.HuntEnded.On(function(outcome: number, gold: number, gems: number)
	bar.Outcome = outcome
	bar.OwnGold = gold
	bar.OwnGems = gems
	if outcome == EOutcome.Gone then
		forgetAll()
	else
		-- Flat: the mounds left stand all over the map and sink at once.
		if next(mounds) ~= nil then SoundsCore.PlayFlatNamed(SOUND_GROUP, "HuntSink") end
		for _, mound in mounds do
			huntPieces.Sink(mound, huntClock)
			huntPieces.FadePatch(mound.Patch, huntClock)
		end
	end
	Hunt.OnEnded:Fire(outcome, gold, gems)
end)

targetHits.Damaged:Connect(function(bodyId: number, _, damage: number, chest: Vector3)
	local mound = mounds[bodyId]
	local camera = Workspace.CurrentCamera
	if not mound or mound.SinkFrom or not camera then return end
	huntPieces.Strike(mound, chest, damage, camera.CFrame.Position, huntClock)
end)

return Hunt
