-- The special melee weapons (TGun.Spell and Hold "Special": the Yo-Yo, the Boxing Gloves, the Frying Pan, the Katana, the
-- Vacuum, the Lawn Mower, the Jackhammer, the Scythe, the Dragon Claw) in every hand, in the match and on the lobby's range: held and used on
-- their own motion (Client/Utils/meleeKinds/<ModelName>, on meleeMotion or one of its own), their moving pieces placed on
-- their Welds, the body turning and stepping with them (BodyPoseController.AddSwing), every blow drawn
-- (Client/Utils/meleeFx/<ModelName>) and heard. The shots come from WeaponController (SpellCasters.Special), own and
-- others'; who is hit is the server's (WeaponService's Spells/Special, the range's rangeSpecials, on the weapon's own rule in
-- Core/MeleeRules), and what a rule counts (a blade's souls, a full tank) comes back with SpecialMelee.Told. In first person
-- ViewmodelController draws them, posed from here (Posers.Special): its copy takes each piece's place, size and light off
-- the held tool's own.
-- The plain ones (the Knight Sword, the Mace, the Spear) are MeleeController's, on MeleeCore's shapes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local BodyPoseController = require(script.Parent.BodyPoseController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local GamepadController = require(script.Parent.GamepadController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local WeaponController = require(script.Parent.WeaponController)
local Utils = script.Parent.Parent.Utils
local bodyFit = require(Utils.bodyFit)
local floorMap = require(Utils.floorMap)
local frameLabel = require(Utils.frameLabel)
local gunGrips = require(Utils.gunGrips)
local jointWrites = require(Utils.jointWrites)
local launches = require(Utils.launches)
local meleeMotion = require(Utils.meleeMotion)
local swallows = require(Utils.swallows)
local targetHits = require(Utils.targetHits)
local viewPunch = require(Utils.viewPunch)
local wholeTool = require(Utils.wholeTool)
local worldParams = require(Utils.worldParams)
local wornEquipment = require(Utils.wornEquipment)
local wornLooks = require(Utils.wornLooks)
local glovesFx = require(Utils.meleeFx.BoxingGloves)
local clawFx = require(Utils.meleeFx.DragonClaw)
local panFx = require(Utils.meleeFx.FryingPan)
local jackhammerFx = require(Utils.meleeFx.Jackhammer)
local katanaFx = require(Utils.meleeFx.Katana)
local mowerFx = require(Utils.meleeFx.LawnMower)
local scytheFx = require(Utils.meleeFx.Scythe)
local vacuumFx = require(Utils.meleeFx.Vacuum)
local yoyoFx = require(Utils.meleeFx.YoYo)
local glovesKind = require(Utils.meleeKinds.BoxingGloves)
local clawKind = require(Utils.meleeKinds.DragonClaw)
local panKind = require(Utils.meleeKinds.FryingPan)
local jackhammerKind = require(Utils.meleeKinds.Jackhammer)
local katanaKind = require(Utils.meleeKinds.Katana)
local mowerKind = require(Utils.meleeKinds.LawnMower)
local scytheKind = require(Utils.meleeKinds.Scythe)
local vacuumKind = require(Utils.meleeKinds.Vacuum)
local yoyoKind = require(Utils.meleeKinds.YoYo)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local MeleeCore = require(ReplicatedStorage.GlobalShared.Core.MeleeCore)
local MeleeRules = require(ReplicatedStorage.GlobalShared.Core.MeleeRules)
local MeleeField = require(ReplicatedStorage.GlobalShared.Core.MeleeRules.MeleeField)
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorldRef = require(ReplicatedStorage.GlobalShared.ECS.References.EnemyWorldRef)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local TData = require(ReplicatedStorage.Types.TData)

local LocalPlayer = Players.LocalPlayer
local ServerNetworkMelee = NetworkMeta.Server.SpecialMelee
-- Every body drawn here, the match's and the range's dummies alike.
local DrawnBodiesQuery = EnemyWorld:query(Components.CFrame):with(Tags.Enemy):cached()
-- The baked frame of every piece (ahead -X, up +Y, the holder's right -Z) in the held one (the palm: -Z ahead, +Y up).
local AXES = CFrame.fromMatrix(Vector3.zero, Vector3.zAxis, Vector3.yAxis, -Vector3.xAxis)

local SpecialMeleeController = {}

type TKind = { Spec: any, Fx: any, Motion: any }
local function kindOf(spec: any, fx: any): TKind
	return table.freeze({ Spec = spec, Fx = fx, Motion = spec.Motion or meleeMotion })
end
-- By ModelName (which is also its folder under Sounds.Guns).
local KINDS: { [string]: TKind } = table.freeze({
	BoxingGloves = kindOf(glovesKind, glovesFx),
	DragonClaw = kindOf(clawKind, clawFx),
	FryingPan = kindOf(panKind, panFx),
	Jackhammer = kindOf(jackhammerKind, jackhammerFx),
	Katana = kindOf(katanaKind, katanaFx),
	LawnMower = kindOf(mowerKind, mowerFx),
	Scythe = kindOf(scytheKind, scytheFx),
	Vacuum = kindOf(vacuumKind, vacuumFx),
	YoYo = kindOf(yoyoKind, yoyoFx),
})

local Tune = table.freeze({
	SHAKE_ROUGHNESS = 0.07,
	SHAKE_SECONDS = 0.24,
	-- What a blow that met nobody keeps of its shake, and what third person keeps of a blow's throw of the view.
	MISS_SHAKE = 0.35,
	FAR_KICK = 0.25,
	RUMBLE = 0.45,
	FLOOR_RUMBLE = 0.8,
	RUMBLE_SECONDS = 0.1,
	BODY_RADIUS = 1,
	-- A blow looks for a body from this long before it lands: with no ping the server's kill is told before it is drawn.
	LOOKS_FOR = 0.09,
	-- A blow ahead of its holder: within this of straight ahead (a cosine).
	AHEAD = 0.3,
	-- What a rule tells late (a mark's echo, a jet's bricks) is still its shot's this long after.
	BITE_WINDOW = 3,
	EMPTY_HAND_RATE = 9,
	FLOOR_PROBE = 4,
	FLOOR_DROP = 14,
	FLOOR_COLOR = Color3.fromRGB(140, 132, 120),
	SOUND_VOICES = 3,
	SCALE_STEP = 0.01,
	-- A loop comes up and goes over this long, its speed from LOOP_SLOW to LOOP_FAST with its level.
	LOOP_IN = 0.08,
	LOOP_OUT = 0.18,
	LOOP_SLOW = 0.92,
	LOOP_FAST = 1.12,
	-- A turn of the body faster than this is a respawn or a teleport, not a turn (radians a second).
	TURN_MOST = 14,
	LEAST_DT = 1e-3,
	-- A holder's own stance is drawn within this many studs of the camera, and no further off the view than this.
	STANCE_RANGE = 130,
	STANCE_BESIDE = 9,
	-- Who burst last is forgotten this often.
	SWEEP_SECONDS = 20,
	-- A chest over its feet when only the feet are known.
	CHEST = 3.1,
})

-- A frame's seconds on the place's clock: the lobby's as they are, the match's scaled by its time scale
-- (WeaponRunController sets it).
SpecialMeleeController.GetDeltaTime = function(dt: number): number
	return dt
end

-- Where body `id`'s chest is now, in a place whose bodies are no enemies of EnemyWorldRef (the lobby's range: RangeController
-- sets it); nil: not here.
SpecialMeleeController.ChestOf = nil :: ((id: number) -> Vector3?)?

type TPiece = {
	Name: string,
	Weld: Weld?,
	Part: BasePart,
	Surface: SurfaceAppearance?,
	-- At an avatar's own size: its size, and its middle from its baked origin.
	Size: Vector3,
	Center: Vector3,
	Stretch: Vector3,
	IsShown: boolean,
	Glow: number,
}

type TLoop = {
	-- Seconds until it is heard (spec.Loops' After).
	Wait: number,
	Sound: Sound,
	Part: BasePart,
	Level: number,
	Share: number,
	IsOn: boolean,
	Volume: number,
	-- What its volume and speed were last written as.
	Heard: number,
	Pace: number,
}

-- `HasBody`: somebody stood in its reach as it came down, or has been hit by it: what it kills is gone before it is drawn.
type TShot = {
	Kind: string,
	At: number,
	Hit: number,
	IsLanded: boolean,
	HasBody: boolean,
	Sounded: { [number]: true },
}

type THeld = {
	Character: Model,
	InstanceId: number,
	Tool: Tool,
	Gun: TData.TGun,
	Kind: TKind,
	Rule: MeleeRules.TRule,
	State: any,
	Torso: BasePart?,
	Root: BasePart?,
	Humanoid: Humanoid?,
	RightShoulder: Motor6D?,
	LeftShoulder: Motor6D?,
	Grip: Weld?,
	-- How many times an avatar's own size the holder's body is; where the right palm closes in the Handle, how far behind it
	-- the left one is and how far ahead the tip, at an avatar's own size.
	Scale: number,
	Palm: Vector3,
	Apart: number,
	Tip: number,
	Pieces: { [string]: TPiece },
	Loops: { [string]: TLoop },
	-- When each spaced cue last played.
	PlayedAt: { [string]: number },
	-- Its effects, on an unseen part at the palm of the Handle that is drawn now: made anew when that changes.
	Fx: any,
	FxHost: BasePart?,
	FxPalm: BasePart?,
	-- Where the hand was as its pieces are to be laid this frame (nil: laid already).
	PiecesAt: CFrame?,
	Shot: TShot?,
	-- The last number its rule told (SpecialMelee.Told).
	Told: number,
	CastAt: number,
	Clock: number,
	StopUntil: number,
	Bitten: number,
	Empty: number,
	Yaw: number,
	Speed: number,
	Turn: number,
	IsPosed: boolean,
}

local helds: { [Model]: THeld } = {}
-- Tools seen that are none of these (weak: a tool is forgotten with it).
local otherTools: { [Tool]: true } = setmetatable({}, { __mode = "k" }) :: any
local throwRandom = Random.new()
local soundPools: { [string]: { SoundsCore.TSoundPool } } = {}
-- What a weapon's effects are told each frame, written anew for each.
local fxFrame = {
	Dt = 0,
	Clock = 0,
	SwingClock = 0,
	State = nil :: any,
	Held = CFrame.identity,
	Feet = Vector3.zero,
	Way = -Vector3.zAxis,
	Speed = 0,
	IsCutting = false,
	IsBehind = false,
}

local function isOwn(held: THeld): boolean
	return held.Character == LocalPlayer.Character
end

local function isOwnView(held: THeld): boolean
	return isOwn(held) and ViewmodelController.IsActive
end

local function drawnScale(held: THeld): number
	return if isOwnView(held) then held.Kind.Spec.Hold.Scale else held.Scale
end

local function feetOf(root: BasePart): Vector3
	return root.Position - Vector3.yAxis * MeleeCore.Tune.FEET_UNDER_ROOT
end

local function flatWay(root: BasePart): Vector3
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	return if flat.Magnitude > 1e-3 then flat.Unit else -Vector3.zAxis
end

-- ================================================================ Building

-- The model says where its palm is and where each piece's baked origin is (attachments `Palm` and `Origin`:
-- Assets/effects/melee/specials/game/build.luau), so a piece is placed where its motion has it whatever its rest was.
local function measure(held: THeld, handle: BasePart)
	local grips = gunGrips(held.Gun, handle, held.Tool)
	local scale = bodyFit.Of(held.Root)
	held.Scale = scale
	held.Palm = grips.Right / scale
	held.Apart = (grips.Left - grips.Right).Z / scale
	held.Tip = (1 - held.Gun.Hands.Right.X) * held.Gun.Length
	local marks: { [string]: Vector3 } = {}
	for _, item in wornLooks.ToolDescendants(held.Tool) do
		if not item:IsA("Attachment") then continue end
		if item.Name == "Palm" or item.Name == "PalmLeft" or item.Name == "Reach" then
			marks[item.Name] = handle.CFrame:PointToObjectSpace(item.WorldPosition) / scale
		end
	end
	-- The model's own word, over the shares its data gives.
	if marks.Palm then
		held.Palm = marks.Palm
		if marks.PalmLeft then held.Apart = (marks.PalmLeft - marks.Palm).Z end
		if marks.Reach then held.Tip = marks.Palm.Z - marks.Reach.Z end
	end

	table.clear(held.Pieces)
	for _, weld in handle:GetChildren() do
		local part = if weld:IsA("Weld") then weld.Part1 else nil
		local origin = if part then part:FindFirstChild("Origin") else nil
		-- One the model stores as a crumb says its own size.
		local whole = if part then part:FindFirstChild("Whole") else nil
		if not part or not part:IsA("BasePart") or not origin or not origin:IsA("Attachment") then continue end
		-- The Yo-Yo is all piece: its kind calls it the Body, the model its Disc (no gun's `Body` is a piece: GunsCore.PIECES).
		local name = if weld.Name == "Disc" then "Body" else weld.Name
		held.Pieces[name] = {
			Name = name,
			Weld = weld :: Weld,
			Part = part,
			Surface = part:FindFirstChildOfClass("SurfaceAppearance"),
			Size = (if whole and whole:IsA("Attachment") then whole.Position else part.Size) / scale,
			Center = -origin.Position / scale,
			-- Written once whatever its kind says first.
			Stretch = if whole then Vector3.zero else Vector3.one,
			IsShown = part.Transparency < 1,
			Glow = -1,
		}
	end
	for _, item in wornLooks.ToolDescendants(held.Tool) do
		-- A charge cell stays where it is: only shown and lit (chargeCells' names, the Scythe's souls).
		if item:IsA("MeshPart") and string.match(item.Name, "^Charge%d+$") and not held.Pieces[item.Name] then
			held.Pieces[item.Name] = {
				Name = item.Name,
				Weld = nil,
				Part = item,
				Surface = item:FindFirstChildOfClass("SurfaceAppearance"),
				Size = item.Size / scale,
				Center = Vector3.zero,
				Stretch = Vector3.one,
				IsShown = item.Transparency < 1,
				Glow = -1,
			}
		end
	end
end

local function newHeld(character: Model, tool: Tool, gun: TData.TGun): THeld?
	local kind = KINDS[gun.ModelName]
	local rule = MeleeRules.Of(gun)
	local handle = if kind and rule then wholeTool(tool) else nil
	if not handle then return nil end
	local player = Players:GetPlayerFromCharacter(character)
	local entity = if player then getCharacterEntityFromPlayer(player) else nil
	local instanceId = if entity then World:get(entity, Components.InstanceId) else nil
	if not instanceId then return nil end
	local torso = character:FindFirstChild("Torso") :: BasePart?
	local made: THeld = {
		Character = character,
		InstanceId = instanceId,
		Tool = tool,
		Gun = gun,
		Kind = kind,
		Rule = rule :: MeleeRules.TRule,
		State = kind.Motion.New(kind.Spec),
		Torso = torso,
		Root = character:FindFirstChild("HumanoidRootPart") :: BasePart?,
		Humanoid = character:FindFirstChildOfClass("Humanoid"),
		RightShoulder = if torso then torso:FindFirstChild("Right Shoulder") :: Motor6D? else nil,
		LeftShoulder = if torso then torso:FindFirstChild("Left Shoulder") :: Motor6D? else nil,
		Grip = nil,
		Scale = 1,
		Palm = Vector3.zero,
		Apart = 0,
		Tip = 0,
		Pieces = {},
		Loops = {},
		PlayedAt = {},
		Fx = nil,
		FxHost = nil,
		FxPalm = nil,
		PiecesAt = nil,
		Shot = nil,
		Told = 0,
		CastAt = -math.huge,
		Clock = 0,
		StopUntil = 0,
		Bitten = 0,
		Empty = 0,
		Yaw = 0,
		Speed = 0,
		Turn = 0,
		IsPosed = false,
	}
	measure(made, handle)
	return made
end

local function dropLoops(held: THeld)
	for _, loop in held.Loops do
		loop.Sound:Destroy()
	end
	table.clear(held.Loops)
end

local function dropFx(held: THeld)
	if held.Fx then held.Kind.Fx.Destroy(held.Fx) end
	if held.FxPalm then held.FxPalm:Destroy() end
	held.Fx, held.FxHost, held.FxPalm = nil, nil, nil
end

local function drop(character: Model)
	local held = helds[character]
	if not held then return end
	dropFx(held)
	dropLoops(held)
	helds[character] = nil
end

-- ================================================================ Reading

-- The Handle's frame where the weapon is drawn this frame and its part: first person's copy, else the held tool's own.
local function drawnHandle(held: THeld): (CFrame?, BasePart?)
	if isOwnView(held) then return ViewmodelController.GetHandle(), ViewmodelController.GetHandlePart() end
	local handle = held.Tool:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then return nil, nil end
	return handle.CFrame, handle
end

-- The floor under `at` and its colour, or `at` itself and a stone grey when there is none in reach.
local function floorUnder(at: Vector3): (Vector3, Color3)
	local floor, _, part = floorMap.Under(at + Vector3.yAxis * Tune.FLOOR_PROBE, Tune.FLOOR_DROP, worldParams())
	if not floor then return at, Tune.FLOOR_COLOR end
	return floor, if part and not part:IsA("Terrain") then part.Color else Tune.FLOOR_COLOR
end

local function chestOf(id: number): Vector3?
	local entity = EnemyWorldRef:Search(id)
	if entity then
		local cframe, health = EnemyWorld:get(entity, Components.CFrame, Components.CurrentHealth)
		if not cframe or (health and health <= 0) then return nil end
		return cframe.Position + Vector3.new(0, Tune.CHEST, 0)
	end
	local elsewhere = SpecialMeleeController.ChestOf
	return if elsewhere then elsewhere(id) else nil
end

-- The bricks the body `id` breaks into, nil for one with none or gone.
local function bricksOf(id: number): { Color3 }?
	local entity = EnemyWorldRef:Search(id)
	local data = if entity then EnemyWorld:get(entity, Components.Data) else nil
	local pieces = if data then data.Pieces else nil
	return if pieces then pieces.Bricks else nil
end

-- What a rule's Aim is asked on here: the bodies as this client draws them. It deals and moves nothing.
local seen: { MeleeField.TSeen } = {}
local function nothing() end
local lookField: MeleeField.TField = {
	Now = 0,
	Dt = 0,
	Feet = Vector3.zero,
	Way = -Vector3.zAxis,
	Speed = 0,
	Near = function(at: Vector3, radius: number): { MeleeField.TSeen }
		table.clear(seen)
		for _, cframe in DrawnBodiesQuery do
			local feet = (cframe :: CFrame).Position
			local dx, dz = feet.X - at.X, feet.Z - at.Z
			local far = radius + Tune.BODY_RADIUS
			if dx * dx + dz * dz > far * far or math.abs(feet.Y - at.Y) > MeleeCore.Tune.HEIGHT + 3 then continue end
			seen[#seen + 1] = {
				Id = #seen + 1,
				Feet = feet,
				Chest = feet + Vector3.new(0, Tune.CHEST, 0),
				Radius = Tune.BODY_RADIUS,
				Health = 1,
				MaxHealth = 1,
				IsBoss = false,
			}
		end
		return seen
	end,
	Find = function()
		return nil
	end,
	Deal = nothing,
	Push = nothing,
	Hop = nothing,
	Tell = nothing,
}

-- Whether a drawn body stands ahead of the holder in the weapon's reach: its blow bites as it lands. What it hits is the
-- server's; this only times the answer to the blow instead of a round trip after.
local function hasBodyAhead(held: THeld, feet: Vector3, way: Vector3): boolean
	for _, body in lookField.Near(feet, held.Rule.Reach(held.Gun)) do
		local flat = Vector3.new(body.Feet.X - feet.X, 0, body.Feet.Z - feet.Z)
		if flat.Magnitude < 0.5 or flat.Unit:Dot(way) > Tune.AHEAD then return true end
	end
	return false
end

-- ================================================================ Sounds

-- `take`: that one of its takes and no other (a cue whose takes are steps).
local function play(held: THeld, node: string, at: Vector3, take: number?)
	local group = held.Gun.ModelName
	-- A cue its spec spaces out (spec.Gaps).
	local gaps = held.Kind.Spec.Gaps
	local gap = if gaps then gaps[node] else nil
	if gap then
		if held.Clock - (held.PlayedAt[node] or -math.huge) < gap then return end
		held.PlayedAt[node] = held.Clock
	end
	-- The holder's own have pools of their own: SoundsCore merges a cue's repeats, and an ally's must never swallow theirs.
	local key = `{group}.{node}.{isOwn(held)}`
	local pools = soundPools[key]
	-- Asked again while empty: the bag may not be in the tree yet.
	if not pools or #pools == 0 then
		pools = SoundsCore.CreateVariantPools(`Guns.{group}`, node, Tune.SOUND_VOICES)
		-- By their number (Cell_3): a folder's children come in no set order, and some takes are steps.
		table.sort(pools, function(a: SoundsCore.TSoundPool, b: SoundsCore.TSoundPool): boolean
			local first, second = a.Sounds[1].Name, b.Sounds[1].Name
			local one, other = tonumber(string.match(first, "%d+$")) or 0, tonumber(string.match(second, "%d+$")) or 0
			return if one ~= other then one < other else first < second
		end)
		soundPools[key] = pools
	end
	if #pools == 0 then return end
	if take then
		-- A cue whose takes are steps has every step several times over (1 to 6, then 1 to 6 again): one of its own step's.
		local steps = if held.Kind.Spec.Steps then held.Kind.Spec.Steps[node] else nil
		local step = math.clamp(take, 1, math.min(steps or #pools, #pools))
		local stepKey = `{key}.{step}`
		local own = soundPools[stepKey]
		if not own then
			own = {}
			for index = step, #pools, steps or #pools do
				table.insert(own, pools[index])
			end
			soundPools[stepKey] = own
		end
		SoundsCore.PlayPooledRandom(own, at)
	else
		SoundsCore.PlayPooledRandom(pools, at)
	end
end

-- How a loop comes in and what its level does to it: its spec's own (spec.Loops) or the plain one.
local PLAIN_LOOP = table.freeze({
	After = 0,
	Over = Tune.LOOP_IN,
	Slow = Tune.LOOP_SLOW,
	Fast = Tune.LOOP_FAST,
	Least = 1,
	Beat = 0,
})
local function loopOf(held: THeld, node: string): typeof(PLAIN_LOOP)
	local loops = held.Kind.Spec.Loops
	return if loops and loops[node] then loops[node] else PLAIN_LOOP
end

-- A cue that goes on: `isOn` as it is asked each time, `level` (0 to 1) how hard it works.
local function setLoop(held: THeld, node: string, isOn: boolean, level: number?)
	local loop = held.Loops[node]
	if not loop then
		if not isOn or not held.Root then return end
		local source = SoundsCore.FindNamed(`Guns.{held.Gun.ModelName}`, node)
		if not source then return end
		local sound = SoundsCore.PlaySoundOnPart(source, held.Root, 0)
		sound.Looped = true
		local own = loopOf(held, node)
		-- It starts somewhere else in it each time, or its opening is the same at every press; one with a beat (the Jackhammer's
		-- pounds, `Beat` seconds apart) on one of its beats, so it stays with what is seen.
		local start, beat = throwRandom:NextNumber() * sound.TimeLength, own.Beat or 0
		sound.TimePosition = if beat > 0 then math.floor(start / beat) * beat else start
		loop = {
			Wait = own.After,
			Sound = sound,
			Part = held.Root,
			Level = 0,
			Share = 0,
			IsOn = true,
			Volume = source.Volume,
			Heard = 0,
			Pace = 1,
		}
		held.Loops[node] = loop
	end
	loop.IsOn = isOn
	loop.Level = level or loop.Level
end

local function stepLoops(held: THeld, dt: number)
	for node, loop in held.Loops do
		if not loop.Sound.Parent then
			held.Loops[node] = nil
			continue
		end
		local own = loopOf(held, node)
		if loop.IsOn and loop.Wait > 0 then
			loop.Wait -= dt
			continue
		end
		local share = if loop.IsOn
			then math.min(loop.Share + dt / own.Over, 1)
			else math.max(loop.Share - dt / Tune.LOOP_OUT, 0)
		loop.Share = share
		local level = math.clamp(loop.Level, 0, 1)
		local heard = share * (own.Least + (1 - own.Least) * level)
		if math.abs(heard - loop.Heard) > 0.01 or (heard == 0 and loop.Heard ~= 0) then
			loop.Heard = heard
			loop.Sound.Volume = loop.Volume * heard
		end
		if share == 0 and not loop.IsOn then
			loop.Sound:Destroy()
			held.Loops[node] = nil
			continue
		end
		local pace = own.Slow + (own.Fast - own.Slow) * level
		if math.abs(pace - loop.Pace) > 0.005 then
			loop.Pace = pace
			loop.Sound.PlaybackSpeed = pace
		end
	end
end

-- ================================================================ Stepping

-- The view's answer to its own blow (degrees thrown, the shake, the degrees it narrows).
local function answer(held: THeld, kick: Vector3, shake: number, zoom: number)
	if not isOwn(held) then return end
	viewPunch.Blow(kick * (if isOwnView(held) then 1 else Tune.FAR_KICK))
	if shake > 0 then CameraController.Shake(shake, Tune.SHAKE_ROUGHNESS, Tune.SHAKE_SECONDS) end
	if zoom <= 0 then return end
	WeaponController.PunchView(zoom)
	GamepadController.Rumble(if held.Kind.Spec.IsFloor then Tune.FLOOR_RUMBLE else Tune.RUMBLE, Tune.RUMBLE_SECONDS)
end

local function newFx(held: THeld, host: BasePart, isClose: boolean)
	local scale = drawnScale(held)
	local palm = Instance.new("Part")
	palm.Name = "MeleePalm"
	palm.Size = Vector3.one * 0.2
	palm.Transparency = 1
	palm.CanCollide, palm.CanQuery, palm.CanTouch, palm.CastShadow = false, false, false, false
	palm.Massless = true
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = host, palm
	weld.C0 = CFrame.new(held.Palm * scale)
	weld.Parent = palm
	palm.CFrame = host.CFrame * weld.C0
	palm.Parent = Workspace.Terrain
	held.FxHost, held.FxPalm = host, palm
	held.Fx = held.Kind.Fx.New({
		Host = palm,
		Palm = Vector3.zero,
		Tip = held.Tip * scale,
		Scale = scale,
		IsClose = isClose,
		Gun = held.Gun,
		Piece = function(name: string): BasePart?
			local piece = held.Pieces[name]
			if not isClose then
				if piece then return piece.Part end
				-- What never moves is no piece: by its own name in the model.
				for _, item in wornLooks.ToolDescendants(held.Tool) do
					if item:IsA("BasePart") and item.Name == name then return item end
				end
				return nil
			end
			local model = host.Parent
			local called = if name == "Body" and piece then "Disc" else name
			local found = if model then model:FindFirstChild(called, true) else nil
			if found and found:IsA("Model") then return found.PrimaryPart end
			return if found and found:IsA("BasePart") then found else nil
		end,
		Where = chestOf,
		FloorUnder = floorUnder,
		-- What its bricks land on and its slabs come out of: without it the lobby's floor is none to them.
		FloorParams = worldParams(),
		Sound = function(node: string, at: Vector3?, take: number?)
			play(held, node, at or palm.Position, take)
		end,
		Loop = function(node: string, isOn: boolean, level: number?)
			setLoop(held, node, isOn, level)
		end,
		Answer = function(kick: Vector3, shake: number, zoom: number)
			answer(held, kick, shake, zoom)
		end,
	})
end

-- Each moving piece where the motion has it (spec.Pieces), on its Weld off the held tool's Handle; first person's copy
-- follows it there. Written only when it moved.
local function layPieces(held: THeld, isClose: boolean, drawn: CFrame)
	local pieces = held.Kind.Spec.Pieces
	if not pieces then return end
	local scale = held.Scale
	for name, told in pieces(held.State, isClose, drawn) do
		local piece = held.Pieces[name]
		if not piece then continue end
		local stretch = told.Stretch or Vector3.one
		if stretch ~= piece.Stretch then
			piece.Stretch = stretch
			piece.Part.Size = piece.Size * stretch * scale
		end
		local isShown = told.IsShown ~= false
		if isShown ~= piece.IsShown then
			piece.IsShown = isShown
			piece.Part.Transparency = if isShown then 0 else 1
		end
		local glow = told.Glow
		if glow and piece.Surface and math.abs(glow - piece.Glow) > 0.02 then
			piece.Glow = glow
			piece.Surface.EmissiveStrength = glow
		end
		local weld, frame = piece.Weld, told.Frame
		if not weld or not frame then continue end
		local at = CFrame.new(held.Palm) * frame * AXES * CFrame.new(piece.Center * stretch)
		jointWrites.C0(weld, bodyFit.Sized(at, scale) * weld.C1)
	end
end

local function strike(held: THeld, shot: TShot, root: BasePart)
	shot.IsLanded = true
	held.Kind.Motion.Struck(held.State)
	local spec = held.Kind.Spec
	local feet, way = feetOf(root), flatWay(root)
	local hasBody = shot.HasBody or hasBodyAhead(held, feet, way)
	if held.Fx and held.FxPalm then
		held.Kind.Fx.Blow(held.Fx, {
			Kind = shot.Kind,
			Feet = feet,
			Way = way,
			HasBody = hasBody,
			Held = held.FxPalm.CFrame,
			FloorUnder = floorUnder,
		})
		local unbitten = spec.Unbitten
		if hasBody and not (unbitten and unbitten[shot.Kind]) then play(held, "Bite", held.FxPalm.Position) end
	end
	local feel = if spec.FeelOf then spec.FeelOf(shot.Kind) else spec.Feel
	local isMet = hasBody or spec.IsFloor == true
	if isMet then held.StopUntil = held.Clock + feel.Stop end
	local kick = if spec.KickOf then spec.KickOf(shot.Kind) else Vector3.zero
	answer(held, kick, feel.Shake * (if isMet then 1 else Tune.MISS_SHAKE), if isMet then feel.Zoom else 0)
end

local function stepShot(held: THeld, root: BasePart)
	local shot = held.Shot
	if not shot then return end
	local age = held.Clock - shot.At
	for index, sound in held.Kind.Spec.Sounds do
		if shot.Sounded[index] or age < sound.At or (sound.Kind and sound.Kind ~= shot.Kind) then continue end
		shot.Sounded[index] = true
		play(held, sound.Node, if held.FxPalm then held.FxPalm.Position else root.Position)
	end
	if shot.IsLanded then return end
	if not shot.HasBody and age >= shot.Hit - Tune.LOOKS_FOR then
		shot.HasBody = hasBodyAhead(held, feetOf(root), flatWay(root))
	end
	if age >= shot.Hit then strike(held, shot, root) end
end

-- The holder's walk and turn (radians a second, + left), read off their body.
local function readBody(held: THeld, root: BasePart, dt: number)
	local way = flatWay(root)
	local velocity = root.AssemblyLinearVelocity
	local speed = velocity.X * way.X + velocity.Z * way.Z
	held.Speed = if speed == speed then speed else 0
	local yaw = math.atan2(-way.X, -way.Z)
	-- Some players' frames report no time at all: a turn over none is not a number.
	if dt > Tune.LEAST_DT then
		local turned = (yaw - held.Yaw + math.pi) % (2 * math.pi) - math.pi
		held.Turn = if math.abs(turned / dt) < Tune.TURN_MOST then turned / dt else 0
	end
	held.Yaw = yaw
	held.State.Area = PassivesCore.Area(held.Gun)
	held.State.Root = CFrame.lookAt(feetOf(root), feetOf(root) + way)
end

local function readAim(held: THeld, root: BasePart)
	local aim = (held.Rule :: any).Aim
	if not aim then return end
	lookField.Feet, lookField.Way = feetOf(root), flatWay(root)
	local met = aim(lookField, held.Gun)
	local state = held.State
	state.Aim = if met then (state.Root :: CFrame):PointToObjectSpace(met.Feet) else nil
	state.AimRadius = if met then met.Radius else nil
	state.AimTall = if met then met.Chest.Y - met.Feet.Y else nil
end

-- Off the screen, or too far for what only moves about its pose to be seen (a motion skips that: State.IsUnseen).
local function isUnseen(at: Vector3): boolean
	local camera = Workspace.CurrentCamera
	local offset = at - camera.CFrame.Position
	local far = offset.Magnitude
	if far > Tune.STANCE_RANGE then return true end
	local size, tall = camera.ViewportSize, math.tan(math.rad(camera.FieldOfView) / 2)
	local wide = tall * size.X / math.max(size.Y, 1)
	return offset:Dot(camera.CFrame.LookVector) + Tune.STANCE_BESIDE < far / math.sqrt(1 + tall * tall + wide * wide)
end

local function stepHeld(held: THeld, frameDt: number)
	local root = held.Root
	if not root then return end
	local kind, state = held.Kind, held.State
	local spec, motion = kind.Spec, kind.Motion
	held.Clock += frameDt
	local isClose = isOwnView(held)
	held.IsPosed = not isClose
	readBody(held, root, frameDt)
	readAim(held, root)
	state.IsUnseen = not isClose and isUnseen(root.Position)
	-- The body goes on through a blow's stop: what reads how it moves off its root needs the frame's own seconds.
	state.FrameDt = frameDt
	state.IsCarried = BodyPoseController.IsRiding(held.Character)
	local look = if isOwn(held) then math.asin(math.clamp(CameraController.AimCFrame.LookVector.Y, -1, 1)) else 0
	motion.Step(
		state,
		if held.Clock < held.StopUntil then frameDt * spec.Feel.StopPace else frameDt,
		isClose,
		held.Speed,
		held.Turn,
		look
	)
	local isBusy = held.Shot ~= nil and held.Clock - (held.Shot :: TShot).At < 1
	held.Empty += ((if isBusy then 1 else 0) - held.Empty) * (1 - math.exp(-Tune.EMPTY_HAND_RATE * frameDt))

	local handle, host = drawnHandle(held)
	if not handle or not host then return end
	if held.FxHost ~= host then
		dropFx(held)
		newFx(held, host, isClose)
	end
	local palmFrame = handle * CFrame.new(held.Palm * drawnScale(held))
	-- On a body they are laid with its arms (animate): laid here they would hang off the hand of the frame before.
	held.PiecesAt = if isClose or not held.IsPosed then nil else palmFrame
	if not held.PiecesAt then layPieces(held, isClose, palmFrame) end
	stepShot(held, root)
	stepLoops(held, frameDt)
	fxFrame.Dt, fxFrame.Clock, fxFrame.SwingClock, fxFrame.State = frameDt, held.Clock, state.Clock, state
	fxFrame.Held, fxFrame.Feet, fxFrame.Way = palmFrame, feetOf(root), flatWay(root)
	fxFrame.Speed, fxFrame.IsCutting = held.Speed, motion.IsCutting(state)
	-- The body's arms and pieces are posed after this (animate): what is seen of them is the frame before's.
	fxFrame.IsBehind = held.PiecesAt ~= nil
	kind.Fx.Step(held.Fx, fxFrame)
end

-- Every character holding one gets one; one whose tool is gone, or whose holder is down, is dropped.
local function track()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if not character then continue end
		local tool = character:FindFirstChildOfClass("Tool")
		local held = helds[character]
		if held and held.Tool == tool then
			if math.abs(bodyFit.Of(held.Root) - held.Scale) < Tune.SCALE_STEP then continue end
			-- The tool is grown with its holder: measured again at its new size.
			local handle = (tool :: Tool):FindFirstChild("Handle")
			if not handle or not handle:IsA("BasePart") then continue end
			for _, piece in held.Pieces do
				piece.Part.Size = piece.Size * bodyFit.Of(held.Root)
			end
			measure(held, handle)
			dropFx(held)
			continue
		end
		if held then drop(character) end
		if not tool or otherTools[tool] then continue end
		local gun = GunsCore.FromToolName(tool.Name)
		if not gun or gun.Hold ~= "Special" then
			otherTools[tool] = true
			continue
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health <= 0 then continue end
		local made = newHeld(character, tool, wornEquipment.Shape(gun, player))
		if made then helds[character] = made end
	end

	for character, held in helds do
		local humanoid = held.Humanoid
		if not character.Parent or not held.Tool.Parent or (humanoid and humanoid.Health <= 0) then drop(character) end
	end
end

local wasAny = false
local function render(frameDt: number)
	track()
	local isAny = next(helds) ~= nil
	-- What is still in the air when the last one is put away goes on for the kits: they are told of one frame more.
	if not isAny and not wasAny then return end
	wasAny = isAny
	local dt = SpecialMeleeController.GetDeltaTime(frameDt)
	for _, held in helds do
		stepHeld(held, dt)
	end
	local timeScale = if frameDt > 0 then dt / frameDt else 1
	launches.StepBursts(dt)
	for _, kind in KINDS do
		kind.Fx.EndFrame(timeScale, dt)
	end
end

-- ================================================================ The body

-- The arm `shoulder` (its Motor6D) posed as `arm` (the arm part's frame in torso space) over the Animator, `share` of it.
local function setArm(shoulder: Motor6D?, arm: CFrame, share: number)
	if not shoulder then return end
	local pose = shoulder.C0:Inverse() * arm * shoulder.C1
	shoulder.Transform = if share >= 1 then pose else shoulder.Transform:Lerp(pose, share)
end

-- After the Animator: the arms on the weapon and the weapon in the right hand through the tool's grip weld.
local function animate()
	for character, held in helds do
		if not held.IsPosed or not held.Torso then continue end
		local state, scale, motion = held.State, held.Scale, held.Kind.Motion
		local frame = motion.Held(state)
		local now = state.Now
		-- A motion may say where each whole arm is (slid out of its shoulder in a punch), not only its hand.
		local ownRight, ownLeft = nil, nil
		if motion.ArmFrames then
			ownRight, ownLeft = motion.ArmFrames(state)
		end
		local rightArm = bodyFit.Sized(ownRight or meleeMotion.ArmFrame(1, now.Hand), scale)
		setArm(held.RightShoulder, rightArm, 1)
		if ownLeft then
			setArm(held.LeftShoulder, bodyFit.Sized(ownLeft, scale), 1)
		elseif held.Kind.Spec.Hands == 2 then
			local left = if motion.LeftHand
				then motion.LeftHand(state)
				else frame * Vector3.new(0, 0, held.Apart + now.Left)
			setArm(held.LeftShoulder, bodyFit.Sized(meleeMotion.ArmFrame(-1, left), scale), 1)
		elseif held.Empty > 0.01 then
			setArm(held.LeftShoulder, bodyFit.Sized(meleeMotion.ArmFrame(-1, now.Off), scale), held.Empty)
		end

		local grip = held.Grip
		if not grip or not grip.Parent then
			local arm = character:FindFirstChild("Right Arm")
			local found = if arm then arm:FindFirstChild("RightGrip") else nil
			grip = if found and found:IsA("Weld") then found else nil
			held.Grip = grip
		end
		if not grip then continue end
		jointWrites.Grip(grip, rightArm, bodyFit.Sized(frame, scale) * CFrame.new(-held.Palm * scale))
		if held.PiecesAt then layPieces(held, false, held.PiecesAt) end
	end
end

-- BodyPoseController's swing: how far the holder's body turns, leans, sinks, tilts and steps into the blow, and how far all
-- of it has spun over its feet (the Scythe's Harvest).
local function swingOf(model: Model): (number?, number?, number?, number?, number?, number?, number?, {
	Sway: number?,
	Legs: { CFrame }?,
	Head: CFrame?,
	IsLevel: boolean?,
	Stance: number?,
	Nod: number?,
}?)
	local held = helds[model]
	if not held then return nil end
	local now = held.State.Now
	-- A stance's own (the boxer's hips, legs and eyes): meleeMotion's Now carries them when its kind has them.
	if held.Kind.Spec.IsLevel then now.IsLevel = true end
	local more = if now.Sway or now.Legs or now.Head or now.IsLevel or now.Stance then now else nil
	return now.Twist, now.Chest, now.Drop, now.Tilt, now.Lunge, now.Stride, now.Spin, more
end

-- ViewmodelController's Poser for "Special": the Handle, both hands and both shoulders in the view's space, and the turn of
-- each arm the weapon is worn on.
local function pose(tool: Tool): (CFrame?, Vector3?, Vector3?, Vector3?, Vector3?, number?, number?)
	local character = tool.Parent
	local held = if character and character:IsA("Model") then helds[character] else nil
	if not held or held.Tool ~= tool then return nil end
	local state, spec, motion = held.State, held.Kind.Spec, held.Kind.Motion
	local scale = spec.Hold.Scale
	local now = motion.ViewNow(state)
	if not now then return nil end
	local right, left = motion.FirstPersonFists(state, held.Apart * scale)
	return motion.HeldFirstPerson(state) * CFrame.new(-held.Palm * scale),
		right,
		if spec.Hands == 2 then left else now.Off,
		now.Elbow,
		now.ElbowLeft,
		if motion.ArmRoll then motion.ArmRoll(state) else nil,
		if motion.ArmRollLeft then motion.ArmRollLeft(state) else nil
end

-- ================================================================ Shots and what comes back

local function heldOf(character: Model, gun: TData.TGun?): THeld?
	local held = helds[character]
	if held then return held end
	local tool = character:FindFirstChildOfClass("Tool")
	local shaped = gun or (if tool then GunsCore.FromToolName(tool.Name) else nil)
	local made = if tool and shaped then newHeld(character, tool, shaped) else nil
	if made then helds[character] = made end
	return made
end

-- Shot number `count` of `gun` by `shooter`: its motion begins, and its blow is drawn when it lands. `isAsked`: it was fired
-- as the weapon's big move (the holder's own client says so, the server grants it).
local function shoot(gun: TData.TGun, shooter: Model, _: Vector3, count: number, own: boolean, isAsked: boolean?)
	local held = heldOf(shooter, gun)
	local root = if held then held.Root else nil
	if not held or not root then return end
	local waiting = held.Shot
	-- A shot caught before the last one's blow landed lands that one now.
	if waiting and not waiting.IsLanded and waiting.Hit < math.huge then strike(held, waiting, root) end
	held.StopUntil = held.Clock
	held.Gun = gun
	held.CastAt = held.Clock
	held.Bitten = 0
	local kind = held.Rule.Pick(gun, count, isAsked == true)
	local rate = if own then 1 + WeaponController.GetFireRateBonus() else 1
	held.Kind.Motion.Swing(held.State, kind, gun.FireInterval / rate)
	held.Shot = {
		Kind = kind,
		At = held.Clock,
		Hit = held.Kind.Spec.HitAfter(kind),
		IsLanded = false,
		HasBody = false,
		Sounded = {},
	}
	if held.Fx then
		held.Kind.Fx.Swing(held.Fx, { Kind = kind, Count = count, Feet = feetOf(root), Way = flatWay(root) })
	end
end

-- Which of its moves a hit is told for: the last shot's, or what its spec says is landing now (the Dragon Claw's giant, down
-- after the next press).
local function kindNow(held: THeld): string
	local kind = if held.Shot then held.Shot.Kind else ""
	local now = held.Kind.Spec.KindNow
	return if now then now(held.State, kind) else kind
end

-- A blow by `attackerId` on body `id` whose chest is at `chest`: their weapon's mark on it.
local function bite(id: number, attackerId: number, damage: number, chest: Vector3, half: number?, isKill: boolean)
	local entity = CharacterCore.GetCharacterByInstanceId(attackerId)
	local character = if entity then World:get(entity, Components.Model) :: Model? else nil
	local held = if character then helds[character] else nil
	if not held or not held.Fx or not held.Root or held.Clock - held.CastAt > Tune.BITE_WINDOW then return end
	held.Bitten += 1
	if held.Shot then held.Shot.HasBody = true end
	held.Kind.Fx.Bite(held.Fx, {
		Id = id,
		At = chest,
		Feet = chest - Vector3.new(0, Tune.CHEST, 0),
		From = feetOf(held.Root),
		Kind = kindNow(held),
		Share = damage / math.max(held.Gun.Damage, 1e-3),
		Radius = half or Tune.BODY_RADIUS,
		IsKill = isKill,
		Index = held.Bitten,
		Bricks = bricksOf(id),
	})
end

-- How a body `killerId` killed with its feet at `feet` leaves (launches.Ask): the velocity its weapon throws it at, or that
-- it bursts on the spot; nil for a killer with none of these, and for a body on its way down a mouth.
local function corpseOf(killerId: number, feet: Vector3, damage: number): (launches.TLaunch?, boolean?, boolean?)
	local entity = CharacterCore.GetCharacterByInstanceId(killerId)
	local character = if entity then World:get(entity, Components.Model) :: Model? else nil
	local held = if character then helds[character] else nil
	if not held or not held.Root or held.Clock - held.CastAt > Tune.BITE_WINDOW then return nil, nil end
	local spec = held.Kind.Spec
	if swallows.Near(feet) then return nil, false, spec.IsQuietSwallow end
	local kind = kindNow(held)
	if spec.Breaks and spec.Breaks(kind, damage / math.max(held.Gun.Damage, 1e-3)) then
		-- Its own beat first (a body flat on the pan), then the burst.
		launches.BurstDelay = spec.BreaksAfter or 0
		return nil, true
	end
	if not spec.Corpse then return nil, nil end
	local velocity = spec.Corpse(kind, feet, feetOf(held.Root), flatWay(held.Root), throwRandom)
	if not velocity then return nil, nil end
	return launches.Thrown(feet, velocity), if spec.IsWhole then false else nil
end

-- Whether body `id` throws no bricks for this blow: one hurt many times a second hid the whole crowd from first person
-- (spec.HitGap, seconds between two bursts off one body; math.huge: it draws all of it itself).
local burstAt: { [number]: number } = {}
local sweptAt = 0
local function isQuiet(id: number, attackerId: number): boolean
	local entity = CharacterCore.GetCharacterByInstanceId(attackerId)
	local character = if entity then World:get(entity, Components.Model) :: Model? else nil
	local held = if character then helds[character] else nil
	local gap = if held then held.Kind.Spec.HitGap else nil
	if not gap then return false end
	if gap == math.huge then return true end
	local now = os.clock()
	if now - sweptAt > Tune.SWEEP_SECONDS then
		sweptAt = now
		table.clear(burstAt)
	end
	if now - (burstAt[id] or -math.huge) < gap then return true end
	burstAt[id] = now
	return false
end

SpecialMeleeController.OnCharacterRemoving = function(character: Model)
	drop(character)
end

SpecialMeleeController.OnStart = function()
	WeaponController.SpellCasters.Special = shoot
	-- One yo-yo out at a time: the next waits until it is home (the server's rule waits as long).
	WeaponController.SpellReady.Special = function(gun: TData.TGun): boolean
		local held = if LocalPlayer.Character then helds[LocalPlayer.Character] else nil
		if not held or not held.Rule.Wait then return true end
		return held.Clock - held.CastAt >= held.Rule.Wait(gun)
	end
	-- Whether the next shot is the big move, from what the rule last told.
	WeaponController.SpecialAsks = function(gun: TData.TGun): boolean
		local held = if LocalPlayer.Character then helds[LocalPlayer.Character] else nil
		return held ~= nil and held.Rule.Asks ~= nil and held.Rule.Asks(gun, held.Told)
	end
	ViewmodelController.Posers.Special = pose
	BodyPoseController.AddSwing(swingOf)
	launches.Ask = corpseOf
	launches.IsQuiet = isQuiet
	targetHits.Damaged:Connect(function(id: number, attackerId: number, damage: number, chest: Vector3, half: number?)
		bite(id, attackerId, damage, chest, half, false)
	end)
	targetHits.Killed:Connect(function(id: number, killerId: number, damage: number, _, chest: Vector3, half: number?)
		bite(id, killerId, damage, chest, half, true)
	end)
	ServerNetworkMelee.Told.On(function(characterId: number, code: number, value: number, spot: Vector3?)
		local entity = CharacterCore.GetCharacterByInstanceId(characterId)
		local character = if entity then World:get(entity, Components.Model) :: Model? else nil
		local held = if character then heldOf(character, nil) else nil
		if not held then return end
		held.Told = value
		local told = held.Kind.Spec.Told
		if told then told(held.State, code, value, spot) end
		if held.Fx then held.Kind.Fx.Told(held.Fx, code, value, spot) end
	end)
	-- After the camera's and WeaponController's PreRender: the view and the aim are this frame's.
	RunService.PreRender:Connect(frameLabel("SpecialMeleeController1", render))
	RunService.PreSimulation:Connect(frameLabel("SpecialMeleeController2", animate))
end

return Ignis.Register(SpecialMeleeController)
