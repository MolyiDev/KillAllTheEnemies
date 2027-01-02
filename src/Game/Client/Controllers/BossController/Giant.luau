-- The giants of the great pool as this client plays them (BossController routes every move of a boss with `Boss.Giant` here):
-- their clips and turns as the server times them (Shared/Core/GiantCore is the contract), their body kept on its pool, out of
-- sight while it is under, their lit and dark parts, and what each move owes told to who draws it (Utils/coreGiantShow). They
-- never leave the pool: one stands at a time, and what he left behind goes as the ground's next stage comes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BossIntroController = require(script.Parent.Parent.BossIntroController)
local DeepController = require(script.Parent.Parent.DeepController)
local EnemiesController = require(script.Parent.Parent.EnemiesController)
local MatchController = require(script.Parent.Parent.MatchController)
local coreGiantCrack = require(script.Parent.Parent.Parent.Utils.coreGiantCrack)
local coreGiantFx = require(script.Parent.Parent.Parent.Utils.coreGiantFx)
local coreGiantPool = require(script.Parent.Parent.Parent.Utils.coreGiantPool)
local coreGiantShow = require(script.Parent.Parent.Parent.Utils.coreGiantShow)
local coreLava = require(script.Parent.Parent.Parent.Utils.coreLava)
local Sight = require(script.Parent.Parent.Parent.Utils.coreLava.Engine.Sight)
local coreSafe = require(script.Parent.Parent.Parent.Utils.coreSafe)
local creatureFx = require(script.Parent.Parent.Parent.Utils.creatureFx)
local giantEnding = require(script.Parent.Parent.Parent.Utils.giantEnding)
local giantLens = require(script.Parent.Parent.Parent.Utils.giantLens)
local giantSounds = require(script.Parent.Parent.Parent.Utils.giantSounds)
local lavaTouch = require(script.Parent.Parent.Parent.Utils.lavaTouch)
local trexFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.trexFx)
local DeepCore = require(ReplicatedStorage.Shared.Core.DeepCore)
local GiantCore = require(ReplicatedStorage.Shared.Core.GiantCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local giantScenes = require(ReplicatedStorage.Shared.Utils.giantScenes)
local GiantClips = require(script.Parent.GiantClips)
local GiantCrystal = require(script.Parent.GiantCrystal)
local GiantHands = require(script.Parent.GiantHands)
local GiantMolten = require(script.Parent.GiantMolten)
local GiantShattered = require(script.Parent.GiantShattered)
local GiantTypes = require(script.Parent.GiantTypes)
local EBossMoves = require(ReplicatedStorage.Types.Enums.EBossMoves)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Types)

type TBoss = Types.TBoss
type TApi = Types.TApi
type TGiant = GiantTypes.TGiant
type TKind = GiantTypes.TKind

local Giant = {}

local UP = Vector3.yAxis

-- By TEnemyBoss.Giant.
local KINDS: { [string]: TKind } = {
	Crystal = GiantCrystal,
	Molten = GiantMolten,
	Shattered = GiantShattered.Shattered,
	Core = GiantShattered.Core,
}

local Tune = table.freeze({
	-- A move's clip comes in over this long; what comes up from under starts on its own first frame.
	FADE = 0.12,
	-- One nobody saw arrive stands there whole once no entrance has begun for this long (real seconds).
	STANDS_AFTER = 0.6,
	-- An entrance cut this long before its end had more to show: he is stood there as it would have left him.
	RISE_LEFT = 0.7,
	-- His lava's top under the height his hands rest on, where no map of the lava says.
	LAVA_UNDER = 0.3,
	-- A strip of lava opens end to end in this long.
	STRIP_OPENS = 0.45,
	-- What one cleared away had lit or in the air is stepped on this long.
	FADES = 3,
	BLOW_OUT = 22,
	SHAKE_HURT = { 3, 0.4, 0.3 },
	SHAKE_BARE = { 1.4, 0.3 },
	SHAKE_KILLED = { 4, 0.6, 0.5 },
	SHAKE_FALLS = { 4.6, 0.7, 0.6 },
	-- Where his weight comes down in the scene of his death: so far ahead of him.
	FALLS_AHEAD = 14,
	CHEST = 20,
})

local giants: { [number]: TGiant } = {}
-- The one the effects are drawn on.
local shown: TGiant? = nil
-- The strips of lava lying, by the server's number for them; the wells are the giant's own (TGiant.Lava).
local strips: { [number]: coreGiantShow.TStrip } = {}
-- The kind cleared away last, while what it drew still goes out (its lamps, its bricks, the dark of its scenes).
local fading: { Kind: TKind, Until: number }? = nil
-- How each rig's parts are shown now ("Body", "Heart", "Eyes", "Crystal"): a write to one rebuilds the whole of him, so only a change is
-- written, and a rig goes from one fight to the next.
local looks: { [Model]: { [string]: boolean } } = setmetatable({}, { __mode = "k" }) :: any
local spear: BasePart? = nil
-- Names asked for that no bone of his has, told once each.
local missing: { [string]: boolean } = {}

function Giant.Is(boss: TBoss): boolean
	return boss.Kit.Giant ~= nil
end

-- ============================== His body ==============================

local function boneOf(giant: TGiant, name: string): CFrame?
	local model = giant.Model
	if not model then return nil end
	local bone = giant.Bones[name]
	if not bone then
		-- Under his bones alone: his Heart's and his lens's meshes have their bones' names.
		local root = model.PrimaryPart and model.PrimaryPart:FindFirstChild("Root")
		local found = if not root or name == "Root" then root else root:FindFirstChild(name, true)
		if not found or not found:IsA("Bone") then
			-- What stands there would be drawn nowhere, and nothing else says so.
			if not missing[name] then
				missing[name] = true
				warn(`[Giant] {giant.Kind.Name} has no bone {name}`)
			end
			return nil
		end
		bone = found
		giant.Bones[name] = found
	end
	return bone.TransformedWorldCFrame
end

local function yawAt(giant: TGiant, now: number): number
	local turn = giant.Turn
	if not turn then return giant.Yaw + (if giant.Kind.Turned then giant.Kind.Turned(now) else 0) end
	local seconds = (now - turn.At) / turn.Tempo
	local share = GiantCore.TurnShare(turn.Degrees, seconds, giant.Kind.Name)
	return giant.Yaw - turn.By * (1 - share)
end

local function groundOf(giant: TGiant): CFrame
	return CFrame.new(giant.Root) * CFrame.Angles(0, yawAt(giant, TimeCore.EnemyClock), 0)
end

-- The bare core as it cools after THE END, one look at a time, each a mesh beside his Heart's dark one: gold, black with red cracks, black
-- with one last seam, black.
local COOLS = table.freeze({ "HeartGold", "HeartRed", "HeartSeam", "HeartBlack" })
local function showCool(model: Model, shows: Instance?)
	for _, name in COOLS do
		local mesh = model:FindFirstChild(name) :: BasePart?
		if mesh then mesh.Transparency = if mesh == shows then 0 else 1 end
	end
end

local PARTS = table.freeze({ "", "ArmL", "ArmR" })
local function setLook(giant: TGiant, part: string, isLit: boolean)
	local model = giant.Model
	if not model then return end
	local look = looks[model]
	if not look then
		look = {}
		looks[model] = look
	end
	-- As it is built, all of him is lit.
	if (look[part] ~= false) == isLit then return end
	look[part] = isLit
	if part == "Heart" then showCool(model) end
	-- All of him: his arms with it.
	if part == "Body" then look.Arms = isLit end
	local meshes: { string } = giant.Kind.Looks[part] or {}
	for _, name in meshes do
		-- His arms are meshes of their own.
		for _, of in PARTS do
			if part == "Arms" and of == "" then continue end
			local own = model:FindFirstChild(name .. of) :: BasePart?
			local dark = model:FindFirstChild(`{if name == "Bone" then "Body" else name}{of}Dark`) :: BasePart?
			if own then own.Transparency = if isLit then giant.Kind.Glass[name] or 0 else 1 end
			if dark then dark.Transparency = if isLit then 1 else 0 end
		end
	end
end

-- False where his model has no such look.
local function cool(giant: TGiant, step: number): boolean
	local model = giant.Model
	local shows = if model then model:FindFirstChild(COOLS[step]) else nil
	if not model or not shows then return false end
	setLook(giant, "Heart", false)
	local dark = model:FindFirstChild("HeartDark") :: BasePart?
	if dark then dark.Transparency = 1 end
	showCool(model, shows)
	return true
end

local function hide(id: number, giant: TGiant, isHidden: boolean)
	if giant.IsHidden == isHidden then return end
	giant.IsHidden = isHidden
	EnemiesController.Hide(id, isHidden)
	EnemiesController.SetBuried(id, isHidden)
end

GiantClips.Bind(boneOf, groundOf, function(id: number): TGiant?
	return giants[id]
end)

-- ============================== Who draws him ==============================

local function newPool(root: Vector3): coreGiantPool.TPool
	local known = DeepCore.PoolOf(MatchController.MapName)
	local top = coreLava.TopAt(root.X, root.Z) or (root.Y - Tune.LAVA_UNDER)
	return coreGiantPool.New(Vector3.new(root.X, top, root.Z), if known then known.Radius else GiantCore.POOL_RADIUS)
end

-- `boss` is the one the effects are drawn on from now on.
local function host(api: TApi, boss: TBoss, giant: TGiant)
	shown = giant
	giant.Kind.Host({
		Bone = function(name: string): CFrame?
			return if giant.IsHidden then nil else boneOf(giant, name)
		end,
		Ground = function(): CFrame
			return groundOf(giant)
		end,
		Hurt = function(): number
			return 1 - (api.HealthShare(boss) or 1)
		end,
		OnLook = function(part: string, isLit: boolean)
			setLook(giant, part, isLit)
		end,
		Cool = function(step: number): boolean
			return cool(giant, step)
		end,
		-- His Heart's light is a lamp's (coreGiantFx): a glow written on a skinned mesh rebuilds all of him.
		OnGlow = function() end,
		Spear = function(): BasePart?
			local stone = spear
			if stone then return stone end
			local models = ReplicatedStorage.Models:FindFirstChild("CoreGiant")
			stone = if models then models:FindFirstChild("CrystalSpear") :: BasePart? else nil
			spear = stone
			return stone
		end,
	}, giant.Pool)
	lavaTouch.SetHost(
		giant.Kind.Name,
		function(name: string): CFrame?
			return if giant.IsHidden then nil else boneOf(giant, name)
		end,
		if giant.Kind.Name == "Shattered" or giant.Kind.Name == "Core" then GiantHands.Bone :: any else nil,
		giant.Pool.At.Y,
		{
			Flash = coreGiantFx.Flash,
			Sound = giantSounds.Lava,
			Lens = function(): number?
				return if giantLens.IsOn() then giantLens.Clear else nil
			end,
		}
	)
	giantSounds.Host(giant.Kind.Name, boss.InstanceId, function(name: string): Vector3?
		if name == "Pool" then return giant.Root end
		local where = giant.Kind.Where
		local other = if where then where(giant, name) else nil
		if other ~= nil then return if other then other :: Vector3 else nil end
		local bone = boneOf(giant, name)
		return if bone then bone.Position else nil
	end)
end

local function find(api: TApi, boss: TBoss): TGiant?
	local known = giants[boss.InstanceId]
	if known then return known end
	local here = EnemiesController.GetCFrame(boss.InstanceId)
	local kind = KINDS[boss.Kit.Giant or ""]
	if not here or not kind then return nil end
	local pool = DeepCore.PoolOf(MatchController.MapName)
	local root = if pool then pool.Center else here.Position
	local facing = here.ZVector
	local old = shown
	if old then
		old.Kind.Clear()
		coreGiantPool.Free(old.Pool)
	end

	local giant: TGiant = {
		Kind = kind,
		Model = nil,
		Bones = {},
		Root = root,
		Yaw = math.atan2(facing.X, facing.Z),
		Driver = nil :: any,
		Turn = nil,
		Pool = newPool(root),
		Order = {},
		Looped = nil,
		IsHidden = false,
		SeenAt = os.clock(),
		IsShown = false,
		RiseClock = nil,
		Lava = {},
		DeadAt = nil,
	}
	giant.Driver = function(now: number): CFrame?
		return CFrame.new(giant.Root) * CFrame.Angles(0, yawAt(giant, now), 0)
	end
	giants[boss.InstanceId] = giant
	host(api, boss, giant)
	return giant
end

-- He is here whole, as one who missed his coming finds him.
local function stand(giant: TGiant)
	giant.IsShown = true
	giant.RiseClock = nil
	giant.Kind.Play("")
	giant.Kind.Stand()
end

-- ============================== Moves ==============================

local function stopLoop(id: number, giant: TGiant)
	local looped = giant.Looped
	if not looped then return end
	giant.Looped = nil
	EnemiesController.StopClip(id, looped, Tune.FADE)
end

local function onAttack(
	api: TApi,
	boss: TBoss,
	giant: TGiant,
	index: number,
	from: Vector3,
	to: Vector3,
	yaw: number,
	tempo: number
)
	local attack = boss.Data.Attacks[index]
	local clip = if attack then attack.AnimationName else nil
	if not clip then return end
	local id = boss.InstanceId
	giant.Turn = nil
	giant.Yaw = yaw
	if giant.IsHidden then hide(id, giant, false) end
	-- (The loop his own lead-in went on into is on him already.)
	if giant.Looped ~= clip then
		stopLoop(id, giant)
		GiantClips.Play(api, boss, giant, clip, tempo)
	end

	local order = {}
	giant.Kind.Attack(api, boss, giant, clip, from, to, yaw, tempo, order)
	if clip == "Up" then
		boss.IsBuried = false
		EnemiesController.SetBuried(id, false)
	end
	giant.Order = order
	giant.Kind.Play(clip, 1 / tempo, order)
	-- Where what he brings down lands, on the floor of his edge.
	local along = (to - from) * Vector3.new(1, 0, 1)
	local way = if along.Magnitude > 0.1 then along.Unit else Vector3.new(math.sin(yaw), 0, math.cos(yaw))
	local blow = from + way * Tune.BLOW_OUT
	giantSounds.Clip(clip, 1 / tempo, { Middle = from:Lerp(to, 0.5), Blow = blow })
end

local function onTurn(boss: TBoss, giant: TGiant, value: number, tempo: number)
	local degrees = math.round(math.deg(value))
	local size = math.abs(degrees)
	giant.Yaw = yawAt(giant, TimeCore.EnemyClock) + value
	giant.Turn = { At = TimeCore.EnemyClock, By = value, Degrees = size, Tempo = tempo }
	local clip = `Turn{if degrees > 0 then "L" else "R"}{size}`
	local id = boss.InstanceId
	GiantClips.Begin(id, giant, clip, tempo)
	giantSounds.Clip(clip, 1 / tempo)
end

-- Lava burns where the server says and nowhere else: a move never draws it (one may be left out, or cooled early, where it would
-- shut a player in).
local cooling: { [number]: any } = {}
local function onLavaLies(giant: TGiant, number: number, from: Vector3, to: Vector3, seconds: number, size: number)
	local along = (to - from) * Vector3.new(1, 0, 1)
	giantSounds.Drop(cooling[number])
	cooling[number] = giantSounds.At("LavaCools", from:Lerp(to, 0.5), seconds)
	if along.Magnitude < 0.1 then
		strips[number] = nil
		giant.Lava[number] = coreGiantShow.Well(to, size, seconds)
		if giant.Kind.OnWell then giant.Kind.OnWell(giant, number, to) end
		return
	end
	strips[number] =
		coreGiantShow.Strip(from, along.Unit, along.Magnitude, size, Tune.STRIP_OPENS, seconds - Tune.STRIP_OPENS)
end

local function onLavaCools(giant: TGiant, number: number, seconds: number)
	giantSounds.Hasten(cooling[number])
	cooling[number] = nil
	local strip = strips[number]
	if strip then
		strips[number] = nil
		coreGiantShow.CoolStrip(strip, seconds)
		return
	end
	coreGiantCrack.Cool(giant.Lava[number], seconds)
	giant.Lava[number] = nil
	if giant.Kind.OnWell then giant.Kind.OnWell(giant, number, nil) end
end

function Giant.OnMove(
	api: TApi,
	boss: TBoss,
	move: number,
	index: number,
	from: Vector3,
	to: Vector3,
	value: number,
	tempo: number
)
	local giant = find(api, boss)
	if not giant then return end
	-- Told of a fight already on: he stands before what he does.
	if not giant.IsShown and not BossIntroController.IsPlaying() then stand(giant) end

	if move == EBossMoves.Attack then
		onAttack(api, boss, giant, index, from, to, value, tempo)
	elseif move == EBossMoves.Turn then
		onTurn(boss, giant, value, tempo)
	elseif move == EBossMoves.BreakOff then
		table.clear(boss.Timeline)
		giant.Turn = nil
		giant.Yaw = value
		GiantClips.BreakOff(boss.InstanceId, giant, if giant.Kind.Struck then giant.Kind.Struck() else nil)
		giant.Kind.Play("")
		giantSounds.Cut()
		giant.Kind.Move(api, boss, giant, move, index, from, to, value, tempo)
	elseif move == EBossMoves.LavaLies then
		onLavaLies(giant, index, from, to, value, tempo)
	elseif move == EBossMoves.LavaCools then
		onLavaCools(giant, index, value)
	elseif move == EBossMoves.HandOff then
		local hand = boneOf(giant, if index == 1 then "HandL" else "HandR")
		if not hand then return end
		coreGiantFx.Burst(hand.Position, UP, 1)
		api.Shake(hand.Position, Tune.SHAKE_HURT)
	elseif move == EBossMoves.HeartBare then
		local heart = boneOf(giant, "Heart")
		if heart then api.Shake(heart.Position, Tune.SHAKE_BARE) end
	else
		giant.Kind.Move(api, boss, giant, move, index, from, to, value, tempo)
	end
end

-- ============================== The fight ==============================

-- A quarter of his health gone: the crystal on him breaks where he was hit.
function Giant.Hurt(api: TApi, boss: TBoss, at: Vector3)
	local giant = giants[boss.InstanceId]
	if not giant or giant.IsHidden then return end
	local out = (at - giant.Root) * Vector3.new(1, 0, 1)
	coreGiantFx.Shatter(at, if out.Magnitude > 0.1 then out.Unit else UP, 1.4)
	api.Shake(at, Tune.SHAKE_HURT)
end

-- Once a frame while he lives. `isIntro`: his entrance is on, and the match held for it.
function Giant.Step(api: TApi, boss: TBoss, dt: number, isIntro: boolean)
	local id = boss.InstanceId
	local giant = find(api, boss)
	if not giant then return end
	local model = EnemiesController.GetModel(id)
	if model ~= giant.Model then
		giant.Model = model
		table.clear(giant.Bones)
	end
	if isIntro then
		-- Its own clip is on him by then (BossIntroController's begin).
		local track = EnemiesController.GetTrack(id, "Rise")
		if not giant.RiseClock and track and track.IsPlaying then
			giant.IsShown = true
			giant.RiseClock = track.TimePosition
			GiantClips.MeetIdle(id, track)
			giant.Kind.Play("Rise")
			giantSounds.Clip("Rise", 1)
		elseif giant.RiseClock then
			giant.RiseClock += dt
		end
		return
	end

	local rise = giant.RiseClock
	if rise then
		giant.RiseClock = nil
		if rise < giant.Kind.Rise - Tune.RISE_LEFT then
			stand(giant)
			-- Skipped: what he was saying as he came goes with it.
			giantSounds.Cut(true)
		end
	elseif not giant.IsShown and giant.Model and os.clock() - giant.SeenAt > Tune.STANDS_AFTER then
		stand(giant)
	end
	-- Every frame: the entrance takes its own driver off him as it ends.
	EnemiesController.Drive(id, giant.Driver)
	if giant.Kind.StepBody then giant.Kind.StepBody(api, boss, giant, dt) end
end

-- Once a frame, whoever stands: what is drawn of them, `dt` of the enemies' time, or real time through an entrance.
function Giant.StepShared(dt: number, isIntro: boolean, pace: number?)
	local giant = shown
	creatureFx.SetEntrance(isIntro and giant ~= nil, pace)
	if not giant then
		local last = fading
		if not last then return end
		last.Kind.Step(dt)
		lavaTouch.Step(dt)
		Sight.Step(dt)
		if os.clock() > last.Until then fading = nil end
		return
	end
	-- CreaturesController steps it on the enemies' clock, which an entrance holds.
	if isIntro then creatureFx.Step(dt) end
	giant.Kind.Step(dt)
	lavaTouch.Step(dt)
	giantSounds.Step(dt)
	Sight.Step(dt)
	local deadAt = giant.DeadAt
	-- A scene of his death goes slower than its clip: he is let go of once it is over.
	if deadAt and TimeCore.GameClock - deadAt > giant.Kind.Death and not giantLens.IsOn() then
		-- His rig is the next one's from here on.
		giant.Model = nil
		table.clear(giant.Bones)
	end
end

-- ============================== His end ==============================

-- Dead, or cleared away. Killed, OnKilled comes right after.
function Giant.Release(boss: TBoss)
	local giant = giants[boss.InstanceId]
	if not giant then return end
	giants[boss.InstanceId] = nil
	giant.Turn = nil
	giant.DeadAt = TimeCore.GameClock
	giant.Kind.Play("")
	giantSounds.Cut(true)
	if giant.Kind.Gone then giant.Kind.Gone() end
end

function Giant.OnKilled(api: TApi, boss: TBoss, chest: Vector3)
	local giant = shown
	if not giant or not giant.DeadAt then return end
	coreGiantFx.Shatter(chest, UP, 1.6)
	api.Shake(chest, Tune.SHAKE_KILLED)
	-- (His fall was begun in this same frame, from whatever he was at.)
	GiantClips.SoftenDeath(giant)
	giant.Kind.Play("Death")
	giantSounds.Clip("Death", 1)
	api.Later(boss.Kit.DeathDown, function()
		api.Shake(giant.Root, Tune.SHAKE_FALLS)
	end)
end

-- His death as a scene (Utils/giantEnding), on his body where it stands, turned as `stage` is: from its first frame it is his Death to all
-- that is drawn of him, the lens is the scene's, and the platforms under him go with him as he comes down. `onEnded` once it is over here,
-- under its black. False, and nothing begun, where he has no body here.
function Giant.End(boss: TBoss, name: string, stage: CFrame, onEnded: () -> ()): boolean
	local id = boss.InstanceId
	local giant = giants[id]
	local scene = giantScenes.Fall[name]
	if not giant or not scene or giantEnding.IsPlaying() or not EnemiesController.GetModel(id) then return false end
	if giant.IsHidden then hide(id, giant, false) end
	giant.Model = EnemiesController.GetModel(id)
	-- His fight is over, and his kill, which comes after it, draws nothing (BossController lets go of him by this).
	EnemiesController.TakeBody(id, true)
	local under = if scene.Under then scene.Under[MatchController.MapName] else nil
	giantEnding.Play(name, {
		Frame = stage,
		InstanceId = id,
		Bone = function(bone: string): CFrame?
			return boneOf(giant, bone)
		end,
		Bodies = BossIntroController.SquadOf(),
		StartedAt = os.clock(),
		OnFall = function()
			for index, number in under or {} do
				local late = giantScenes.BREAKS[math.min(index, #giantScenes.BREAKS)]
				coreLava.Break(number, stage * Vector3.new(0, 0, Tune.FALLS_AHEAD), late)
			end
		end,
		OnEnded = function()
			-- (His kill may have taken it first.)
			if EnemiesController.GetModel(id) then
				EnemiesController.Hide(id, true)
				EnemiesController.Drive(id, nil)
			end
			-- His rig is the next one's from here on, and his hands go with him.
			giant.Model = nil
			table.clear(giant.Bones)
			if shown == giant and giant.Kind.Gone then giant.Kind.Gone() end
			onEnded()
		end,
	})
	coreGiantFx.Shatter(stage.Position + UP * Tune.CHEST, UP, 1.6)
	giant.Kind.Play("Death")
	giantSounds.Clip("Death", 1)
	return true
end

local function clear()
	local giant = shown
	if not giant then return end
	shown = nil
	giantSounds.Clear()
	table.clear(cooling)
	giant.Kind.Clear()
	lavaTouch.Clear()
	fading = { Kind = giant.Kind, Until = os.clock() + Tune.FADES }
	coreGiantPool.Free(giant.Pool)
	table.clear(giants)
	table.clear(strips)
end

-- Built a little a frame while the run's way leads to him; true once all of it is.
function Giant.Warm(data: TData.TEnemy): boolean
	local kind = if data.Boss then KINDS[data.Boss.Giant or ""] else nil
	return kind == nil or (trexFx.WarmFloor() and creatureFx.WarmFloor() and lavaTouch.Warm() and kind.Warm())
end

-- ============================== Wiring ==============================

coreSafe.BindPlatforms(DeepController.Platforms)

-- The ground has moved on under what he left, or the map is itself again.
DeepController.OnStage:Connect(function()
	local giant = shown
	if giant and giant.DeadAt then clear() end
end)

return Giant
