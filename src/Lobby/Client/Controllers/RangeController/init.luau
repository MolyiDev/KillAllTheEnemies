-- The lobby's shooting range on this client (RangeCore). The shooting is the match's own (WeaponController and the
-- rest of GlobalClient: the first person, the recoil and shake, the body's jolt, the crosshair and its markers, the
-- damage numbers); this adds what only the range has:
--   - its dummies drawn where the server has them as a match's zombies are (Rigs: the stand-in monster's skinned rig and
--     clips over the place's dummy, which is hidden), some swaying side to side, its biters striking at whoever comes
--     up to them (Biters), each an EnemyWorld row the guns aim at, answering every blow (RangeService's Range.Hit) as
--     an enemy does: the white flash, the jolt away from the shooter, the stand-in monster's bursts and sounds, and a
--     killed one ragdolled as a match's corpse (thrown on the Spatula's flight, launches), the dummy rising back up
--     through its stand once it is up again; a trick's shove knocks it flat and back up whole; the debuffs on it
--     (Range.Debuffed) tint its Flash as DebuffsController tints a match's body, a burning one carrying flareFx's
--     flames, and a shock's strike and a fire caught or passed on are drawn as the match draws them;
--   - the strip of the guns the range offers across the bottom while the player stands in it and no lobby screen is up
--     (Strip): their loadout, or only the gun TRY brought;
--   - the weapons screen's TRY: the screen covers over, the player is stood in a booth facing the targets with that gun.
--
-- The engine draws at most 255 Highlights; the lobby has no enemies, so the dummies' flashes (36: the twelve in lanes,
-- the three hordes at the back, tools/lobby/range_hordes.py, and the three biters, range_biters.py) and their corpses'
-- are its only ones.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local jecs = require(ReplicatedStorage.Packages.jecs)
local vide = require(ReplicatedStorage.Packages.vide)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local AbilityController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AbilityController)
local Bodies = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AbilityController.Bodies)
local Steer = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AbilityController.Steer)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local CharacterController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CharacterController)
local EquipmentTricksController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentTricksController)
local KeybindsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.KeybindsController)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)
local EnemyImpacts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.enemyImpacts)
local gunFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.gunFx)
local blasts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.blasts)
local boltFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.boltFx)
local flareFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.flareFx)
local freezeFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.freezeFx)
local decoyFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.decoyFx)
local foamFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.foamFx)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local lichFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.lichFx)
local minotaurFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.minotaurFx)
local gargoyleFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.gargoyleFx)
local bogFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.bogFx)
local orbitalFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.orbitalFx)
local giantSlimeFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.giantSlimeFx)
local witchFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.witchFx)
local laserFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.laserFx)
local lightningFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.lightningFx)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local launches = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.launches)
local SpecialMeleeController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.SpecialMeleeController)
local targetHits = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.targetHits)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local DebuffsCore = require(ReplicatedStorage.GlobalShared.Core.DebuffsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local RangeCore = require(ReplicatedStorage.Shared.Core.RangeCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local EnemyWorldRef = require(ReplicatedStorage.GlobalShared.ECS.References.EnemyWorldRef)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local EKeybinds = require(ReplicatedStorage.Types.Enums.EKeybinds)
local EKeybindsPlatform = require(ReplicatedStorage.Types.Enums.EKeybindsPlatform)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local TData = require(ReplicatedStorage.Types.TData)
local bodyWalk = require(script.Parent.Parent.Utils.bodyWalk)
local Abilities = require(script.Abilities)
local Biters = require(script.Biters)
local Rigs = require(script.Rigs)
local Strip = require(script.Strip)
local Types = require(script.Types)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local ServerNetworkRange = Network.Server.Range
local ClientNetworkRange = Network.Client.Range
local LocalPlayer = Players.LocalPlayer
local source = vide.source

local TAU = math.pi * 2
local V3_YAXIS = Vector3.yAxis
local FLAT_XZ = Vector3.new(1, 0, 1)
-- Called per dummy every frame, so hoisted out of its module.
local feetOf = RangeCore.Feet

local Tune = table.freeze({
	-- A corpse whose torso is this near a body's feet (across the floor and up or down) is the one whose head is taken to
	-- be eaten (takeHead; EnemiesController's CORPSE_TAKE_REACH).
	TAKE_REACH = 4.5,
	-- A killed dummy comes back up through its stand over the last this long of its time down, from its whole height and
	-- this much more under it. Never a fade: a skinned body's Transparency rebuilds every rig near it (performance/17).
	ARRIVAL_TIME = 0.5,
	ARRIVAL_MARGIN = 0.3,
	-- A frame longer than this steps the corpses this far only.
	LONGEST_FRAME = 0.1,
	-- Seconds between two looks for debuffs run out (DebuffsController's): a tint a tenth of a second late is not seen.
	DEBUFF_CHECK_SECONDS = 0.1,
	-- The dummies are drawn while the camera is this close to the range's middle.
	DRAW_DISTANCE = 320,
	-- Out of the view of a player outside the range they are placed only this often (seconds), and at once as they come in it.
	-- VIEW_MARGIN: studs round the dummies' own reach that still count as seen (a body's height, what bites and falls).
	UNSEEN_SECONDS = 0.1,
	VIEW_MARGIN = 16,
	-- Looked for again this often until the range has streamed in.
	GATHER_RETRY_SECONDS = 1,
	-- The hit flash (EnemiesController's): white, gone in this long.
	FLASH_COLOR = Color3.new(1, 1, 1),
	FLASH_TIME = 0.12,
	-- A dummy set in foam (Bodies.SetStiff) rests lit this much (EnemiesController's STIFF_TRANSPARENCY).
	STIFF_TRANSPARENCY = 0.35,
	-- The jolt of a hit, as an enemy's (EnemiesController): a lean away from the shooter on the feet, a push and a
	-- sideways shake. A hit inside RETRIGGER of the last does not restart it.
	FLINCH_ANGLE = math.rad(24),
	FLINCH_PUSH = 0.8,
	FLINCH_SPEED = 24,
	FLINCH_DAMPER = 0.32,
	FLINCH_SHAKE_TIME = 0.22,
	FLINCH_SHAKE_SPEED = 95,
	FLINCH_SHAKE_STUDS = 0.45,
	FLINCH_RETRIGGER = 0.22,
	-- A body's hit sound plays at most once in this long; the flash shows every hit.
	HIT_SOUND_DEBOUNCE = 0.5,
	-- A trick's shove knocks it flat on its back this far over; it lands with a bounce this high (share of the way back
	-- up) that dies at this rate, ringing this fast.
	FLAT = math.rad(88),
	BOUNCE = 0.14,
	BOUNCE_SPEED = 26,
	BOUNCE_DAMPER = 9,
	-- A pick (or TRY) the server has not answered in this long gives way to the gun really in hand: a pick it let go
	-- (RangeService's PICK_SECONDS) must not leave the strip showing another gun.
	PICK_ANSWER_SECONDS = 0.6,
	-- TRY waits this long for the player to stand in a booth before it opens the cover anyway; a player this close to
	-- one stands in it.
	TRY_TIMEOUT = 2,
	TRY_BOOTH_STUDS = 4,
	-- The camera put behind the player as TRY lands: this far back and up, looking this far down the range.
	TRY_CAMERA_BACK = 11,
	TRY_CAMERA_UP = 4,
	TRY_CAMERA_AHEAD = 30,
	DISPLAY_ORDER = 4,
	COVER_DISPLAY_ORDER = 20,
})

type TBody = {
	Dummy: RangeCore.TDummy,
	Entity: jecs.Entity<any>,
	Look: TData.TEnemy,
	-- What its rigs are made from (one of its monster's looks, picked as it is gathered), and the rig it is drawn as:
	-- out of the place from a kill until it arrives back (its corpse is the old one).
	Kit: Rigs.TKit,
	Rig: Rigs.TRig,
	FlashEndsAt: number,
	-- The Flash is lit, so the frame fades it rather than reading it back off the Highlight.
	IsFlashing: boolean,
	-- Where it is drawn instead of on its stand (Bodies.Fly): one flung into the air.
	Driver: (() -> (CFrame?, CFrame?))?,
	-- Set in foam (Bodies.SetStiff): the colour its Flash rests lit in, over a debuff's tint (DebuffsCore.TINTS).
	Stiff: Color3?,
	Tint: Color3?,
	-- The fill its tint rests at (a chill's deepens as it builds: DebuffsCore.ChillTint).
	TintFill: number,
	FlinchAt: number,
	Away: Vector3,
	DownAt: number,
	-- Down from a kill (its rig a corpse), not a trick's shove (knocked flat and back up whole).
	IsKilled: boolean,
	IsAiming: boolean,
	HitSoundAt: number,
	-- Drawn at rest last frame: a still dummy is not moved again until something moves it.
	IsAtRest: boolean,
	-- One of RangeCore.BITERS: what it is doing.
	Biter: Biters.TBiter?,
}

local RangeController = {}

-- What picks each slot of the strip, left to right; the strip holds at most one gun a tier.
local SLOT_ACTIONS = table.freeze({ EKeybinds.GunOne, EKeybinds.GunTwo, EKeybinds.GunThree, EKeybinds.GunFour })
local slotKeys = table.create(#SLOT_ACTIONS)
for index, action in SLOT_ACTIONS do
	slotKeys[index] = KeybindsController.Key(action, EKeybindsPlatform.PC)
end

local state: Types.TRangeState = {
	Scale = source(1),
	Now = source(UiClock.Now()),
	IsInside = source(false),
	IsUp = source(false),
	UpAt = source(-math.huge),
	Shown = source({} :: { number }),
	Held = source(0),
	HeldAt = source(-math.huge),
	CoverAt = source(-math.huge),
	UncoverAt = source(-math.huge),
	BoardBottom = source(0),
	SlotKeys = slotKeys,
}
local stir = UiClock.Motion(state.Now)
-- The class's abilities' cards (Abilities), on the same clock.
local abilityColumn = Abilities.New(state)

local bodies: { [number]: TBody } = {}
-- Each debuffed dummy's debuffs, by name, and the os.clock each runs out at; and when they were last looked at.
local debuffsOn: { [number]: { [TData.TDebuff]: number } } = {}
-- Each chilled dummy's level as last told (DebuffsCore.ChillLevel, THROUGH frozen), for its tint.
local chillLevels: { [number]: number } = {}
local nextDebuffCheckAt = 0
-- What the rigs are made from, a kit a look (each built as a dummy first wears it), the dummies killed into ragdolls,
-- whether the range is drawn (its rigs' clips play), and when the last frame was.
local kits: { [string]: Rigs.TKit } = {}
local corpses: { Rigs.TCorpse } = {}
local isDrawingBodies = false
-- The ball the dummies stand in, whether it was in the view this frame, and when the bodies are next placed out of it.
local rangeMiddle, rangeReach = Vector3.zero, 0
local isRangeSeen = true
local nextUnseenAt = 0
local lastFrameAt = os.clock()
local nextGatherAt = 0
-- The last FieldOfView written (frame); nil while another holds the camera, so it is written again once given back.
local fovWritten: number? = nil
local selfRoot: BasePart? = nil
-- The gun WeaponController last said is in hand, so the strip follows the server's word, and when the strip last
-- showed one in hand ahead of it.
local lastGun: TData.TGun? = nil
local heldAheadAt = -math.huge
-- TRY's trip while one runs (tryGun 0 between trips): the gun, when to ask for it (the cover closed), whether it was
-- asked for, and when to stop waiting for the player to stand in a booth.
local tryGun = 0
local tryLook = 0
local tryAskAt = 0
local hasAskedTry = false
local tryGiveUpAt = 0
-- The server took its offer back; the strip lets it go once it has dropped away.
local isOfferWithdrawn = false
-- A lobby screen is up (LobbyController's word, through SetCovered).
local isCovered = false
-- Scratch for one BulkMoveTo a frame.
local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}

-- How far down the screen the lobby's player board reaches, folded at the top right (screen px; PlayerListController
-- folds it in the range): the abilities' column stands under it.
function RangeController.SetBoardBottom(bottom: number)
	state.BoardBottom(bottom)
end

-- Whether the local player stands in the range. Reads a vide source, so a view that calls it follows it.
function RangeController.IsInside(): boolean
	return state.IsInside()
end

local function stamp(at: Types.Source<number>, moment: number)
	at(moment)
	stir(moment + Strip.SETTLED)
end

-- The strip is up while the player stands in the range and no lobby screen covers it, so a screen shut after walking
-- out does not bring it back.
local function updateUp(now: number)
	local isUp = state.IsInside() and not isCovered
	if isUp == state.IsUp() then return end
	vide.batch(function()
		state.IsUp(isUp)
		stamp(state.UpAt, now)
	end)
end

-- A lobby screen opened or shut: the strip drops away under it as the lobby HUD does, and rises again as it shuts.
function RangeController.SetCovered(isCoveredNow: boolean)
	isCovered = isCoveredNow
	updateUp(UiClock.Now())
end

-- Whether a lobby screen is up (SetCovered).
function RangeController.IsCovered(): boolean
	return isCovered
end

local function hold(gunId: number)
	if state.Held() == gunId then return end
	vide.batch(function()
		state.Held(gunId)
		stamp(state.HeldAt, UiClock.Now())
	end)
end

-- Shows `gunId` in hand before the server's Weapons.Equipped says so.
local function holdAhead(gunId: number)
	heldAheadAt = os.clock()
	hold(gunId)
end

-- Takes the local player to a free booth of the range holding `gunId`, any gun, in its look number `look`, owned or
-- not (GunsCore.Look; its own without one). RangeService decides.
function RangeController.Try(gunId: number, look: number?)
	local now = UiClock.Now()
	tryGun = gunId
	tryLook = look or 0
	tryAskAt = now + Strip.COVER_IN
	hasAskedTry = false
	stamp(state.CoverAt, now)
end

-- Picks a gun off the strip: shown in hand at once, held as soon as the server hands it over.
local function pick(gunId: number)
	if state.Held() == gunId or not table.find(state.Shown(), gunId) then return end
	SoundsCore.PlayClick()
	holdAhead(gunId)
	ClientNetworkRange.Pick.Fire(gunId)
end

local function step(by: number)
	local shown = state.Shown()
	if #shown < 2 then return end
	local index = table.find(shown, state.Held()) or 1
	pick(shown[(index - 1 + by) % #shown + 1])
end

local function pickSlot(index: number)
	local gunId = state.Shown()[index]
	if gunId then pick(gunId) end
end

local actions: Types.TRangeActions = {
	Pick = pick,
}

-- ============================== Dummies ==============================

-- The fill the dummy's Flash rests at between hits: lit in foam's colour, a debuff's tint, or unseen.
local function restOf(body: TBody): number
	return if body.Stiff then Tune.STIFF_TRANSPARENCY elseif body.Tint then body.TintFill else 1
end

-- A debuff's tint on the dummy's own Flash (DebuffsCore.TINTS: no new Highlight), resting lit in it under foam's
-- colour, or taken off with nil.
local function setTint(body: TBody, color: Color3?, fill: number?)
	local rest = fill or DebuffsCore.TINT_TRANSPARENCY
	if body.Tint == color and body.TintFill == rest then return end
	body.Tint = color
	body.TintFill = rest
	if body.Stiff then return end
	local flash = body.Rig.Flash
	flash.FillColor = color or Tune.FLASH_COLOR
	if not body.IsFlashing then flash.FillTransparency = restOf(body) end
end

-- The tint of the debuffs on the dummy of `index` now (the first of DebuffsCore.TINTS on it), and those run out let go.
local function refreshTint(index: number, now: number)
	local body = bodies[index]
	local debuffs = debuffsOn[index]
	if not body or not debuffs then
		debuffsOn[index] = nil
		return
	end
	local color, fill = nil, nil
	for _, tint in DebuffsCore.TINTS do
		local untilAt = debuffs[tint.Debuff]
		if untilAt and untilAt > now then
			color = tint.Color
			-- A chill deepens as it builds (DebuffsCore.ChillTint).
			local level = chillLevels[index]
			if tint.Debuff == "Chill" and level then
				color, fill = DebuffsCore.ChillTint(level, tint.Color)
			end
			break
		end
	end
	if not color then
		debuffsOn[index] = nil
		chillLevels[index] = nil
	end
	setTint(body, color, fill)
end

-- The chest of the dummy of `index` as it is drawn now; nil while it is down.
local function chestOf(index: number): lightningFx.TPointOf
	return function(): Vector3?
		local body = bodies[index]
		if not body or body.IsKilled then return nil end
		local feet = EnemyWorld:get(body.Entity, Components.CFrame)
		return if feet then feet.Position + V3_YAXIS * body.Dummy.Aim.x else nil
	end
end

-- The kit of a look of `enemy`: one of its looks at random (TEnemy.Looks), each client its own pick, as the dummies
-- are made; nil until that rig is in the place.
local function kitFor(enemy: TData.TEnemy): Rigs.TKit?
	local looks = enemy.Looks
	local look = if looks then looks[math.random(#looks)] else enemy.ModelName
	local made = kits[look] or Rigs.Kit(enemy, look)
	if made then kits[look] = made end
	return made
end

local function gather()
	local dummies = RangeCore.GatherDummies()
	if not next(dummies) then return end
	-- Every rig in the place first, or none: a range half drawn is worse than one drawn a beat later.
	local picked: { [number]: Rigs.TKit } = {}
	for index, dummy in dummies do
		local made = kitFor(dummy.Enemy)
		if not made then return end
		picked[index] = made
	end

	local low, high, sway = Vector3.one * math.huge, Vector3.one * -math.huge, 0
	for _, dummy in dummies do
		local home = dummy.Home.Position
		low, high, sway = low:Min(home), high:Max(home), math.max(sway, dummy.SwayStuds)
	end
	rangeMiddle = (low + high) / 2
	rangeReach = (high - low).Magnitude / 2 + sway + Tune.VIEW_MARGIN

	for index, dummy in dummies do
		local made = picked[index]
		local rig = Rigs.Take(made)
		Rigs.Place(made, rig, dummy.Home)
		Rigs.Show(made, rig, isDrawingBodies)

		local entity = EnemyWorld:entity()
		EnemyWorld:set(entity, Components.CFrame, dummy.Home)
		EnemyWorld:set(entity, Components.AimShape, dummy.Aim)
		EnemyWorld:add(entity, Tags.Enemy)
		-- By its index, the id the range's server names it by (Weapons.Chained's arcs find it so).
		EnemyWorldRef:List(dummy.Index, entity)

		bodies[dummy.Index] = {
			Dummy = dummy,
			Entity = entity,
			Look = dummy.Enemy,
			Kit = made,
			Rig = rig,
			FlashEndsAt = -math.huge,
			IsFlashing = false,
			Stiff = nil,
			Tint = nil,
			TintFill = DebuffsCore.TINT_TRANSPARENCY,
			FlinchAt = -math.huge,
			Away = Vector3.zero,
			DownAt = -math.huge,
			IsKilled = false,
			IsAiming = true,
			HitSoundAt = -math.huge,
			IsAtRest = false,
			Biter = if dummy.IsBiter then Biters.New() else nil,
		}
	end

	-- The lobby has no arena: a shot, its bricks and a burst's pieces stop on the range's hall.
	local params = RangeCore.SightParams()
	WeaponController.SightParams = params
	gunFx.FloorParams = params
	boltFx.FloorParams = params
	flareFx.FloorParams = params
	freezeFx.FloorParams = params
	laserFx.SightParams = params
	EnemyImpacts.SetFloorParams(params)
	decoyFx.SetFloorParams(params)
	foamFx.SetFloorParams(params)
	lichFx.SetFloorParams(params)
	minotaurFx.SetFloorParams(params)
	orbitalFx.SetFloorParams(params)
	witchFx.SetFloorParams(params)
	giantSlimeFx.SetFloorParams(params)
	gargoyleFx.SetFloorParams(params)
	bogFx.SetFloorParams(params)
end

-- How far over a dummy a trick's shove knocked down is (0 standing, 1 flat on its back, a little under 0 as it rocks
-- forward getting up), or nil once it is up again.
local function overOf(body: TBody, now: number): number?
	local since = now - body.DownAt
	if since >= RangeCore.DOWN_SECONDS then return nil end
	local fall = RangeCore.FALL_SECONDS
	if since < fall then
		local t = since / fall
		return t * t
	end

	local rest = RangeCore.FALL_SECONDS + RangeCore.HOLD_SECONDS
	if since < rest then
		local landed = since - fall
		local bounce = math.abs(math.sin(landed * Tune.BOUNCE_SPEED)) * math.exp(-landed * Tune.BOUNCE_DAMPER)
		return 1 - Tune.BOUNCE * bounce
	end

	-- Up on easeOutBack: it swings a little past upright, onto its toes, and settles.
	local s = 1.70158
	local u = (since - rest) / RangeCore.RISE_SECONDS - 1
	return -((s + 1) * u * u * u + s * u * u)
end

-- A reeling dummy as drawn (EnemiesController's flinched): leaned away from the shooter on its feet and shaken
-- sideways, the lean outlasting the shake. nil once it has settled.
local function flinched(body: TBody, cframe: CFrame, elapsed: number): CFrame?
	local phase = elapsed * Tune.FLINCH_SPEED
	if phase >= TAU then return nil end

	local lean = math.sin(phase) * math.exp(-phase * Tune.FLINCH_DAMPER)
	local shake = if elapsed < Tune.FLINCH_SHAKE_TIME
		then math.sin(elapsed * Tune.FLINCH_SHAKE_SPEED) * (1 - elapsed / Tune.FLINCH_SHAKE_TIME) * Tune.FLINCH_SHAKE_STUDS
		else 0
	local away = body.Away
	local side = V3_YAXIS:Cross(away)
	return CFrame.new(cframe.Position + away * (lean * Tune.FLINCH_PUSH) + side * shake)
		* CFrame.fromAxisAngle(side, lean * Tune.FLINCH_ANGLE)
		* cframe.Rotation
end

local function setAiming(body: TBody, isAiming: boolean)
	if body.IsAiming == isAiming then return end
	body.IsAiming = isAiming
	if isAiming then
		EnemyWorld:add(body.Entity, Tags.Enemy)
	else
		EnemyWorld:remove(body.Entity, Tags.Enemy)
	end
end

-- A killed dummy's way back: (whether its rig is drawn, how far it still has to rise through its stand as a share of
-- the arrival, 0 once it is up).
local function arrivalOf(body: TBody, now: number): (boolean, number)
	if not body.IsKilled then return true, 0 end
	local left = (body.DownAt + RangeCore.DOWN_SECONDS - now) / Tune.ARRIVAL_TIME
	if left > 1 then return false, 1 end
	if left > 0 then return true, left end
	body.IsKilled = false
	return true, 0
end

local function drawBodies(now: number)
	local serverTime = Workspace:GetServerTimeNow()
	local count = 0
	for _, body in bodies do
		local rig = body.Rig
		if body.IsFlashing then
			local remaining = body.FlashEndsAt - now
			body.IsFlashing = remaining > 0
			rig.Flash.FillTransparency = math.min(1 - math.max(remaining, 0) / Tune.FLASH_TIME, restOf(body))
		end

		local dummy = body.Dummy
		local isDrawn, left = arrivalOf(body, now)
		local over = if body.IsKilled then nil else overOf(body, now)
		setAiming(body, not body.IsKilled and over == nil)
		local feet = feetOf(dummy, serverTime)
		local pose = flinched(body, feet, now - body.FlinchAt)
		local upright = pose or feet
		local biter = body.Biter
		local isBiting = false
		if biter then
			local biterPose
			biterPose, isBiting = Biters.Step(
				biter,
				feet,
				now,
				over == nil and not body.IsKilled,
				body.DownAt,
				if rig.IsShown then rig.Flash else nil,
				body.IsFlashing,
				body.Stiff or body.Tint,
				restOf(body)
			)
			upright *= biterPose
		end
		-- Flung off its stand: `flown` is its feet there, `tumbled` how it is drawn.
		local flown: CFrame?, tumbled: CFrame? = nil, nil
		if body.Driver then
			if not body.IsKilled then
				flown, tumbled = body.Driver()
			end
			if not flown then body.Driver = nil end
		end
		-- The rig is placed every frame (a clip may key its Root); a still dummy's row is left alone.
		local isAtRest = dummy.SwayStuds == 0
			and over == nil
			and pose == nil
			and not isBiting
			and not body.IsKilled
			and not flown
		local wasAtRest = body.IsAtRest
		body.IsAtRest = isAtRest
		if not (isAtRest and wasAtRest) then EnemyWorld:set(body.Entity, Components.CFrame, flown or feet) end
		if dummy.SwayStuds > 0 then
			count += 1
			moveParts[count] = dummy.Stand
			moveFrames[count] = feet * dummy.StandOffset
		end

		if not isDrawn then continue end
		local made = body.Kit
		if not rig.IsShown then Rigs.Show(made, rig, isDrawingBodies) end
		local frame = if tumbled
			then tumbled
			elseif over then upright * CFrame.Angles(over * Tune.FLAT, 0, 0)
			else upright
		-- Fast out from under the stand, slowing as its feet come up onto it.
		if left > 0 then
			frame -= V3_YAXIS * ((made.Height + Tune.ARRIVAL_MARGIN) * left * left)
		end
		Rigs.Place(made, rig, frame)
	end

	for index = count + 1, #moveParts do
		moveParts[index] = nil
		moveFrames[index] = nil
	end
	if count > 0 then Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged) end
end

-- The corpses falling, lying and sinking.
local function stepCorpses(dt: number)
	for index = #corpses, 1, -1 do
		local corpse = corpses[index]
		if not Rigs.StepCorpse(corpse.Kit, corpse, dt) then continue end
		corpses[index] = corpses[#corpses]
		corpses[#corpses] = nil
	end
end

-- Whether any of the dummies' ball is inside the cone round `camera`'s picture, corners and all.
local function isInView(camera: Camera): boolean
	local view = camera.CFrame
	local toward = rangeMiddle - view.Position
	local distance = toward.Magnitude
	if distance <= rangeReach then return true end
	local size = camera.ViewportSize
	local aspect = size.X / math.max(size.Y, 1)
	local corner = math.atan(math.tan(math.rad(camera.FieldOfView) / 2) * math.sqrt(1 + aspect * aspect))
	local off = math.acos(math.clamp(view.LookVector:Dot(toward) / distance, -1, 1))
	return off - math.asin(rangeReach / distance) < corner
end

-- Every rig's idle on while the range is drawn, off past it.
local function setDrawing(isDrawing: boolean)
	if isDrawing == isDrawingBodies then return end
	isDrawingBodies = isDrawing
	for _, body in bodies do
		Rigs.Animate(body.Rig, isDrawing)
	end
end

-- The shooter's root, when this client knows the character.
local function attackerPosition(attackerId: number): Vector3?
	local entity = CharacterCore.GetCharacterByInstanceId(attackerId)
	local root = if entity then World:get(entity, Components.HumanoidRootPart) else nil
	return if root then root.Position else nil
end

-- ============================== The trip and the strip ==============================

local function updateInside(now: number, realNow: number)
	local root = selfRoot
	local isInside = root ~= nil and root.Parent ~= nil and RangeCore.IsInside(root.Position)
	if isInside ~= state.IsInside() then
		state.IsInside(isInside)
		updateUp(now)
	end

	-- The strip shows the gun the server put in hand, as soon as it changes, and once a pick shown ahead of it has gone
	-- unanswered.
	local gun = WeaponController.Gun
	if not isInside or not gun then return end
	local isStale = state.Held() ~= gun.Id and realNow - heldAheadAt >= Tune.PICK_ANSWER_SECONDS
	if gun ~= lastGun or isStale then hold(gun.Id) end
	lastGun = gun
end

local function isAtBooth(position: Vector3): boolean
	for _, booth in RangeCore.BOOTHS do
		if (booth.Position - position).Magnitude < Tune.TRY_BOOTH_STUDS then return true end
	end

	return false
end

local function updateTrip(now: number, realNow: number)
	if tryGun == 0 then return end
	if not hasAskedTry then
		if now < tryAskAt then return end
		hasAskedTry = true
		tryGiveUpAt = realNow + Tune.TRY_TIMEOUT
		-- The server offers only the tried gun too (Range.Offer); shown at once so the strip rises with it.
		state.Shown({ tryGun })
		holdAhead(tryGun)
		warmAssets.Gun(tryGun)
		ClientNetworkRange.Try.Fire(tryGun, tryLook)
		return
	end

	local root = selfRoot
	local hasArrived = root ~= nil and isAtBooth(root.Position)
	if not hasArrived and realNow < tryGiveUpAt then return end
	tryGun = 0

	-- The view behind the player, down the range, as the cover opens.
	if hasArrived and root then
		local camera = Workspace.CurrentCamera
		local ahead = root.CFrame.LookVector * FLAT_XZ
		local eye = root.Position - ahead * Tune.TRY_CAMERA_BACK + V3_YAXIS * Tune.TRY_CAMERA_UP
		camera.CFrame = CFrame.lookAt(eye, root.Position + ahead * Tune.TRY_CAMERA_AHEAD)
	end
	stamp(state.UncoverAt, now)
end

local function frame()
	local now = os.clock()
	local uiNow = UiClock.Now()
	EnemyImpacts.BeginFrame()
	updateTrip(uiNow, now)
	updateInside(uiNow, now)

	local dt = math.min(now - lastFrameAt, Tune.LONGEST_FRAME)
	lastFrameAt = now
	local anyBody = next(bodies)
	if not anyBody and now >= nextGatherAt then
		nextGatherAt = now + Tune.GATHER_RETRY_SECONDS
		gather()
		anyBody = next(bodies)
	end
	local camera = Workspace.CurrentCamera
	local isDrawing = anyBody ~= nil
		and (camera.CFrame.Position - bodies[anyBody].Dummy.Home.Position).Magnitude < Tune.DRAW_DISTANCE
	setDrawing(isDrawing)
	isRangeSeen = isDrawing and (state.IsInside() or isInView(camera))
	if isRangeSeen or (isDrawing and now >= nextUnseenAt) then
		nextUnseenAt = now + Tune.UNSEEN_SECONDS
		drawBodies(now)
	end
	if next(debuffsOn) and now >= nextDebuffCheckAt then
		nextDebuffCheckAt = now + Tune.DEBUFF_CHECK_SECONDS
		for index in debuffsOn do
			refreshTint(index, now)
		end
	end
	if next(corpses) then stepCorpses(dt) end

	-- The view pushes in while the aim is held and on each heavy shot (WeaponController's focus and ShotFov), and out on
	-- a punch (fovPunch: an ability, the disco's every bar). Only on the player's own camera: written over a screen's
	-- room or a scene, which hold it Scriptable at a FOV of their own, a punch threw the view out to the player's and
	-- back.
	local fov = CameraController.BaseFov + fovPunch.Step(dt) - WeaponController.FocusFov() - WeaponController.ShotFov()
	if camera.CameraType ~= Enum.CameraType.Custom then
		fovWritten = nil
	elseif fov ~= fovWritten then
		fovWritten = fov
		camera.FieldOfView = fov
	end

	-- The abilities' cards are written while they can be seen: a full ultimate's card breathes every frame.
	if Abilities.IsAllowed() and (state.IsUp() or uiNow - state.UpAt() < Strip.SETTLED) then
		Abilities.Update(abilityColumn, uiNow, TimeCore.GameClock, stir)
	end

	-- An ability running the body (a charge) walks it at its pace.
	bodyWalk.SetPace(Steer.Pace)

	if isOfferWithdrawn and not state.IsUp() and uiNow - state.UpAt() >= Strip.SETTLED then
		isOfferWithdrawn = false
		state.Shown({})
	end
end

-- The design's 1080 tall to the screen's height, and never wider than the screen.
local function updateScale()
	local viewport = Workspace.CurrentCamera.ViewportSize
	-- The lobby HUD's scale (LobbyController), so the strip keeps its place over the HUD's bottom row.
	local byHeight = Theme.HudScale(viewport.Y)
	local byWidth = (viewport.X - 2 * Theme.EDGE) / Strip.WIDTH
	state.Scale(math.max(math.min(byHeight, byWidth), 0.01))
end

-- ============================== The abilities' bodies ==============================

-- The bodies the abilities set are the dummies, named by their index (AbilityController/Bodies): where one stands
-- while it is up, and its shape.
local function bodyCFrame(index: number): CFrame?
	local body = bodies[index]
	if not body or body.IsKilled then return nil end
	return EnemyWorld:get(body.Entity, Components.CFrame)
end

local function bodiesNear(center: Vector3, radius: number): { number }
	local found = {}
	for index in bodies do
		local cframe = bodyCFrame(index)
		local away = if cframe then (cframe.Position - center) * Vector3.new(1, 0, 1) else nil
		if away and away.Magnitude <= radius then table.insert(found, index) end
	end
	return found
end

local function bodyShape(index: number): (vector?, boolean)
	local body = bodies[index]
	return if body then body.Dummy.Aim else nil, false
end

-- Foam's tint on the dummy's own Flash, which rests lit in it (drawBodies) until it is let go with nil.
local function setStiff(index: number, color: Color3?)
	local body = bodies[index]
	if not body then return end
	body.Stiff = color
	local flash = body.Rig.Flash
	flash.FillColor = color or body.Tint or Tune.FLASH_COLOR
	if not body.IsFlashing then flash.FillTransparency = restOf(body) end
end

-- Draws the dummy where `driver` says, or with nil on its stand again.
local function fly(index: number, driver: (() -> (CFrame?, CFrame?))?)
	local body = bodies[index]
	if body then body.Driver = driver end
end

-- The dummy went down (killed or knocked flat): what an ability set on it goes, as with a body that dies.
local function bodyDown(index: number, body: TBody, at: Vector3)
	if body.Stiff then setStiff(index, nil) end
	Bodies.Killed:Fire(index, at)
end

-- ============================== Wiring ==============================

-- Where a dummy's chest is, for what a special melee weapon leaves on it (a katana's marks); nil while it is down.
SpecialMeleeController.ChestOf = function(index: number): Vector3?
	local body = bodies[index]
	if not body or body.IsKilled then return nil end
	local feet = EnemyWorld:get(body.Entity, Components.CFrame) or body.Dummy.Home
	return feet.Position + V3_YAXIS * body.Dummy.Aim.x
end

-- Every blow on a dummy, anybody's: what an enemy shows of it, and the crosshair's and the numbers' share.
ServerNetworkRange.Hit.On(function(index: number, attackerId: number, damage: number, outcome: number, isCrit: boolean)
	local body = bodies[index]
	if not body then return end
	local now = os.clock()
	local dummy = body.Dummy
	local aim = dummy.Aim
	local feet = EnemyWorld:get(body.Entity, Components.CFrame) or dummy.Home
	local chest = feet.Position + V3_YAXIS * aim.x
	local from = attackerPosition(attackerId)
	local isOwn = attackerId ~= 0 and attackerId == CharacterController.GetLocalCharacterId()
	local heard = if isOwn then Workspace.CurrentCamera.CFrame.Position else chest

	if body.IsKilled then return end
	body.FlashEndsAt = now + Tune.FLASH_TIME
	body.IsFlashing = true
	body.IsAtRest = false
	if now - body.FlinchAt >= Tune.FLINCH_RETRIGGER then
		-- Away from the shooter; back off the firing line when there is none (feet face it, level).
		local away = if from then (chest - from) * FLAT_XZ else Vector3.zero
		body.Away = if away.Magnitude > 0.1 then away.Unit else -feet.LookVector
		body.FlinchAt = now
	end

	if outcome == 3 then
		-- Knocked flat by a trick's shove: it goes over away from them and gets up whole.
		EnemyImpacts.EmitHit(body.Look, chest, aim, from)
		EnemyImpacts.PlayHit(body.Look, chest, heard)
		body.HitSoundAt = now
		body.DownAt = now
		setAiming(body, false)
		bodyDown(index, body, feet.Position)
		return
	end
	if outcome == 0 then
		if isCrit then
			EnemyImpacts.EmitCrit(body.Look, chest, aim, from)
		else
			EnemyImpacts.EmitHit(body.Look, chest, aim, from)
		end
		if now - body.HitSoundAt >= Tune.HIT_SOUND_DEBOUNCE then
			body.HitSoundAt = now
			EnemyImpacts.PlayHit(body.Look, chest, heard)
		end
		targetHits.Damaged:Fire(index, attackerId, damage, chest, nil, isCrit)
		return
	end

	-- A dummy the Spatula batted flies whole, however hard the blow was; an overkill bursts and leaves no body.
	launches.KillDamage = damage
	local thrown, breaks = launches.AskOf(attackerId, feet.Position)
	local launch = launches.Take(feet.Position) or (if breaks then nil else thrown)
	-- One killed frozen through comes apart in ice, however light the blow (freezeFx).
	local isShattered = not launch and freezeFx.IsFrozen(index, TimeCore.EnemyClock)
	local isOverkill = (outcome == 2 or isShattered or breaks == true) and not launch
	local made = body.Kit
	local rig = body.Rig
	bodyDown(index, body, feet.Position)
	if rig.IsShown then
		if isOverkill then
			Rigs.Park(made, rig)
		else
			blasts.Dying = index
			table.insert(corpses, Rigs.Fall(made, rig, from, feet, launch))
			blasts.Dying = nil
		end
		body.Rig = Rigs.Take(made)
		body.IsFlashing = false
	end
	if isShattered then freezeFx.Shatter(index) end
	-- Its debuffs died with it (RangeService): it stands back up clean.
	debuffsOn[index] = nil
	chillLevels[index] = nil
	setTint(body, nil)
	if isOverkill then
		EnemyImpacts.EmitOverkill(body.Look, chest, aim, from, made.Template.Name)
	else
		EnemyImpacts.EmitKill(body.Look, chest, aim, from, made.Template.Name)
	end
	EnemyImpacts.PlayHit(body.Look, chest, heard)
	EnemyImpacts.PlayDeath(body.Look, chest, heard, isOverkill)
	EnemyImpacts.AddKills(1, heard)
	body.DownAt = now
	body.IsKilled = true
	setAiming(body, false)
	targetHits.Killed:Fire(index, attackerId, damage, isOverkill, chest, nil, isCrit)
end)

-- A debuff laid on these dummies, or kept up, for `seconds` more: their tint, and a burning one's flames (flareFx, on
-- the enemy clock its flames run on).
ServerNetworkRange.Debuffed.On(function(indices: { number }, debuffId: number, level: number, seconds: number)
	local debuff = DebuffsCore.NAMES[debuffId]
	if not debuff then return end
	local now = os.clock()
	local isThrough = debuff == "Chill" and level >= DebuffsCore.THROUGH
	for _, index in indices do
		local body = bodies[index]
		if not body or body.IsKilled then continue end
		local debuffs = debuffsOn[index]
		if not debuffs then
			debuffs = {}
			debuffsOn[index] = debuffs
		end
		-- Frozen through, the chill's time is the brittle's (DebuffsController's).
		debuffs[debuff] = if isThrough then now + seconds else math.max(debuffs[debuff] or 0, now + seconds)
		if debuff == "Chill" then
			chillLevels[index] = level
			local enemyNow = TimeCore.EnemyClock
			freezeFx.Chilled(index, DebuffsCore.LevelShare(level), enemyNow + seconds, isThrough, enemyNow)
		end
		refreshTint(index, now)
		if debuff == "Burn" then flareFx.Burning(index, TimeCore.EnemyClock + seconds) end
	end
end)

-- A full shock struck from one dummy to others (arcs between their chests), or a fire caught or passed on from it to
-- them (a ball of flame leaping onto each), or a frozen one shattered into them (shards of ice), as DebuffsController
-- draws a match's.
ServerNetworkRange.DebuffBurst.On(function(debuffId: number, from: number, indices: { number })
	local debuff = DebuffsCore.NAMES[debuffId]
	-- A fire caught by dummies round a burning one comes several at once; one passed on comes alone.
	if debuff == "Burn" then
		flareFx.Leap(from, indices, #indices > 1)
		return
	end
	if debuff == "Chill" then
		freezeFx.Shards(from, indices)
		return
	end
	if debuff ~= "Shock" then return end
	local fromChest = chestOf(from)
	for _, index in indices do
		lightningFx.Chain({ fromChest, chestOf(index) }, 0, nil)
	end
end)

-- A biter winds up at a character or a statue: it snarls and rears back (Biters), its arms coming down as the server
-- lands it.
ServerNetworkRange.Swing.On(function(index: number, targetId: number, spot: Vector3)
	local body = bodies[index]
	local biter = if body then body.Biter else nil
	if not body or not biter then return end
	local dummy = body.Dummy
	Biters.Swing(biter, targetId, spot, dummy.Home.Position + V3_YAXIS * dummy.Aim.x, body.Look)
	if not body.IsKilled then Rigs.Attack(body.Rig, RangeCore.BITE.WINDUP) end
	body.IsAtRest = false
end)

-- A biter's blow on the local player.
ServerNetworkRange.Struck.On(Biters.Struck)

-- What the strip holds. A withdrawn offer (the player walked out) is let go only once the strip has dropped away, so
-- its slots leave rather than vanish.
ServerNetworkRange.Offer.On(function(gunIds: { number })
	if #gunIds == 0 then
		isOfferWithdrawn = true
		return
	end
	isOfferWithdrawn = false
	state.Shown(gunIds)
end)

RangeController.OnSelfCharacterAdded = function(character)
	selfRoot = character.HumanoidRootPart
end :: TCharacterEvents.OnCharacterAdded

RangeController.OnSelfCharacterRemoving = function()
	selfRoot = nil
end :: TCharacterEvents.OnCharacterRemoving

-- The corpse whose torso is nearest `at` (a body's feet as the server had them), within TAKE_REACH, to be spun in silk
-- and eaten (the Queen's Fangs: EquipmentTricksController) as a match's is; nil when none is near.
local function takeBody(at: Vector3)
	local reach = Tune.TAKE_REACH
	local best, found = reach * reach, nil
	for _, corpse in corpses do
		local offset = Rigs.CenterOf(corpse) - at
		local distance = offset.X * offset.X + offset.Z * offset.Z
		if distance > best or math.abs(offset.Y) > reach then continue end
		best, found = distance, corpse
	end
	local corpse = found
	if not corpse then return nil end

	return Rigs.BodyOf(corpse.Kit, corpse, function()
		local index = table.find(corpses, corpse)
		if not index then return end
		Rigs.Park(corpse.Kit, corpse.Rig)
		table.remove(corpses, index)
	end)
end

RangeController.OnStart = function()
	EquipmentTricksController.SetBodyTaker(takeBody)
	EquipmentTricksController.SetBodyFinder(bodyCFrame)
	EquipmentTricksController.SetBodiesNear(bodiesNear)
	-- The class's abilities are cast in the range for free, each back a moment after it is done (the server's word), by
	-- admins and developers alone (RangeAbilitiesService).
	AbilityController.SetField({
		CanCast = function(): boolean
			return state.IsInside() and Abilities.IsAllowed()
		end,
		Gold = nil,
		Stat = function(): number
			return 0
		end,
		IsQuick = true,
	})
	Bodies.GetCFrame = bodyCFrame
	Bodies.IdsNear = bodiesNear
	Bodies.Shape = bodyShape
	Bodies.SetStiff = setStiff
	Bodies.Fly = fly
	vide.mount(function()
		local isDrawn = vide.derive(function(): boolean
			return state.IsUp() or state.Now() - state.UpAt() < Strip.SETTLED
		end)
		-- The cover's ScreenGui is on from TRY's press until the cover has lifted, and off with nothing in it.
		local isCoverDrawn = vide.derive(function(): boolean
			return state.CoverAt() > state.UncoverAt() or state.Now() - state.UncoverAt() < Strip.SETTLED
		end)

		return {
			vide.create("ScreenGui")({
				Name = "Range",
				ResetOnSpawn = false,
				IgnoreGuiInset = true,
				ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
				ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
				DisplayOrder = Tune.DISPLAY_ORDER,
				Enabled = isDrawn,
				vide.create("Frame")({
					Name = "Root",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					vide.create("Frame")({
						Name = "Design",
						AnchorPoint = Vector2.new(0.5, 1),
						Position = UDim2.fromScale(0.5, 1),
						Size = function()
							local scale = state.Scale()
							return UDim2.fromScale(1 / scale, 1 / scale)
						end,
						BackgroundTransparency = 1,
						vide.create("UIScale")({ Scale = state.Scale }),
						Strip.Build(state, actions),
						Abilities.Build(abilityColumn, state),
					}),
				}),
			}),
			vide.create("ScreenGui")({
				Name = "RangeCover",
				ResetOnSpawn = false,
				IgnoreGuiInset = true,
				DisplayOrder = Tune.COVER_DISPLAY_ORDER,
				Enabled = isCoverDrawn,
				Strip.Cover(state),
			}),
		}
	end, LocalPlayer:WaitForChild("PlayerGui"))

	for index, action in SLOT_ACTIONS do
		KeybindsController.Bind(action, function(isDown: boolean)
			if isDown and state.IsUp() then pickSlot(index) end
		end)
	end
	KeybindsController.Bind(EKeybinds.PreviousGun, function(isDown: boolean)
		if isDown and state.IsUp() then step(-1) end
	end)
	KeybindsController.Bind(EKeybinds.NextGun, function(isDown: boolean)
		if isDown and state.IsUp() then step(1) end
	end)

	Theme.OnScreenChanged(updateScale)
	updateScale()
	RunService.PreRender:Connect(frameLabel("RangeController", frame))
	-- The rigs' Roots last, after the Animator (Rigs.Hold), as a match writes its enemies' (EnemiesController).
	RunService.PreSimulation:Connect(frameLabel("RangeRigs", function()
		if not isRangeSeen then return end
		for _, body in bodies do
			local rig = body.Rig
			if not rig.IsShown then continue end
			Rigs.Hold(body.Kit, rig)
			if rig.IsIdleOwed then Rigs.Settle(rig) end
		end
	end))
end

return Ignis.Register(RangeController)
