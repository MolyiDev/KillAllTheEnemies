-- The Dice Cup in every hand, in the match and the lobby's range (PlanWeapons.md, the tier 2 Mythic): the cup's motion
-- (Client/Utils/diceMotion) on the right arm, written after the Animator on each client for every cup it sees, and in
-- first person through ViewmodelController (Posers.Cup); every throw, own and others', traced as the server traces it
-- (DiceCore.Throw on the shot's count and seed, from WeaponController's SpellCasters.Dice) and drawn by diceFx, so each
-- blow lands where its damage is dealt. The cup's luck is the server's count's, so every client shows the same.
-- Its sounds (Sounds.Guns.DiceCup) are played here on diceFx's moments: a spell's shot plays none of its gun's Sound.
-- The idle clatter is silent (no pick, 2026-12-03).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local WeaponController = require(script.Parent.WeaponController)
local diceFx = require(script.Parent.Parent.Utils.diceFx)
local diceMotion = require(script.Parent.Parent.Utils.diceMotion)
local bodyFit = require(script.Parent.Parent.Utils.bodyFit)
local jointWrites = require(script.Parent.Parent.Utils.jointWrites)
local gunGrips = require(script.Parent.Parent.Utils.gunGrips)
local wholeTool = require(script.Parent.Parent.Utils.wholeTool)
local wornEquipment = require(script.Parent.Parent.Utils.wornEquipment)
local wornLooks = require(script.Parent.Parent.Utils.wornLooks)
local DiceCore = require(ReplicatedStorage.GlobalShared.Core.DiceCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local TData = require(ReplicatedStorage.Types.TData)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local LocalPlayer = Players.LocalPlayer

local DiceController = {}

-- A frame's seconds on the place's clock: the lobby's as they are, the match's scaled by its time scale
-- (WeaponRunController sets it).
DiceController.GetDeltaTime = function(dt: number): number
	return dt
end

local Tune = table.freeze({
	-- The gold's light is written when it moves this much. Luck lights it more, a throw at a time (LUCK_GLOW at the
	-- lucky throw's ready), and once ready it throbs (LUCK_THROB, LUCK_RATE a second).
	GLOW_STEP = 0.04,
	LUCK_GLOW = 1.1,
	LUCK_THROB = 0.5,
	LUCK_RATE = 2.2,
	-- The lucky throw's release kicks one's own view (the mega throw's harder); a lucky throw's blows shake harder, and
	-- a jackpot (fused sixes, three of a kind) hardest of all, over longer.
	LUCKY_KICK = 0.35,
	MEGA_KICK = 0.8,
	LUCKY_SHAKE = 1.25,
	JACKPOT_SHAKE = 3.6,
	JACKPOT_SHAKE_SECONDS = 0.7,
	-- The view's answer to a blow: a shake by its face (BLOW_SHAKE a 1, BLOW_SHAKE_SIX a 6, GIANT_SHAKE the giant die)
	-- fading to nothing BLOW_SHAKE_REACH studs off, half in first person, where the eye is the hand.
	BLOW_SHAKE = 0.45,
	BLOW_SHAKE_SIX = 1.2,
	GIANT_SHAKE = 2.2,
	BLOW_SHAKE_REACH = 60,
	BLOW_SHAKE_CLOSE = 0.5,
	SHAKE_ROUGHNESS = 0.08,
	SHAKE_SECONDS = 0.25,
	GIANT_SHAKE_SECONDS = 0.45,
	-- First person's left hand, hanging out of the view (view space).
	FIRST_PERSON_LEFT = Vector3.new(-1.6, -3.6, -0.8),
	-- A cup taken out reaches the arm from wherever the walk had it over this long: written straight on, the arm jumped
	-- to the cup in a frame.
	ARM_IN_SECONDS = 0.25,
	-- Pooled voices a take: the throw (one's own and everybody else's apart, as WeaponController keeps a gun's), and
	-- the dice's clacks, ticks, locks and blows, several of each a throw.
	THROW_VOICES = 2,
	DIE_VOICES = 3,
	-- A clack's level from a slap's share (0 as the roll ends) up to the landing's 1.
	CLACK_LEAST = 0.35,
	-- A number's tick and lock rise this much a face above a 1 (PlaybackSpeed).
	FACE_PITCH = 0.05,
	-- The mega throw's lucky sweetener: louder and lower than a lucky throw's.
	MEGA_LUCKY_VOLUME = 1.41,
	MEGA_LUCKY_SPEED = 0.9,
})

local SOUND_GROUP = "Guns.DiceCup"
-- Each face's blow, a bag a face. Its takes lead the blow by DiceCore SETTLE (the die swelling), so they play at the
-- stop.
local BLOW_NODES = table.freeze({ "Blow1", "Blow2", "Blow3", "Blow4", "Blow5", "Blow6" })

local HAND_END = CFrame.new(0, -1, 0)

-- One die in the cup: its part, its Weld off the Handle and that Weld's rest, and its piece's name.
-- A die in the cup: its Weld off the Handle and that Weld's rest, and its seat off the Handle, both at the tool's unit
-- size (the tool is grown with the body that holds it, bodyFit).
type TCupDie = { Part: BasePart, Weld: Weld, Rest: CFrame, Seat: CFrame, Name: string }

type THeld = {
	Character: Model,
	Tool: Tool,
	Handle: BasePart,
	Gun: TData.TGun,
	State: diceMotion.TState,
	Torso: BasePart?,
	Root: BasePart?,
	Humanoid: Humanoid?,
	RightShoulder: Motor6D?,
	Grip: Weld?,
	Dice: { TCupDie },
	Look: diceFx.TCupLook,
	-- The gold's surfaces, which this lights, and the strength last written.
	Surfaces: { SurfaceAppearance },
	Glow: number,
	IsShown: boolean,
	-- Where the hand closes (the cup's middle line at its grip) and the cup's mouth is, in its Handle's space at the
	-- tool's unit size; how many times an avatar's own size the holder's body is this frame (bodyFit: the motion is
	-- keyed for an avatar, and grown as it is written), and the size Look was last written for (the body's, or 1 for
	-- first person's copy).
	Palm: Vector3,
	Mouth: Vector3,
	Scale: number,
	Drawn: number,
	-- A throw asked and not yet out of the cup, traced at the ask, and its count.
	Pending: DiceCore.TThrow?,
	PendingCount: number,
	-- The count of the last throw out of the cup, whose luck it shows (DiceCore.Luck, MegaLuck).
	LuckCount: number,
}

local helds: { [Model]: THeld } = {}
-- Pooled voices by bag (one's own throws apart as "OwnThrow"), made on first play; an empty answer is asked again.
local pools: { [string]: { SoundsCore.TSoundPool } } = {}
-- Scratch: each third-person holder's torso frame this frame, for the arm written after the Animator.
local torsoFrames: { [Model]: CFrame } = {}

-- ================================================================ Sounds

local function poolsOf(key: string, bag: string, voices: number): { SoundsCore.TSoundPool }
	local found = pools[key]
	if found then return found end
	local made = SoundsCore.CreateVariantPools(SOUND_GROUP, bag, voices)
	if #made > 0 then pools[key] = made end
	return made
end

local function playDie(bag: string, at: Vector3, playbackSpeed: number?, volumeScale: number?)
	SoundsCore.PlayPooledRandom(poolsOf(bag, bag, Tune.DIE_VOICES), at, playbackSpeed, volumeScale)
end

-- A number's tick or lock, a step higher a face.
local function facePitch(face: number): number
	return 1 + Tune.FACE_PITCH * (face - 1)
end

-- ================================================================ Building

local function newHeld(character: Model, tool: Tool, gun: TData.TGun): THeld?
	local handle = wholeTool(tool)
	if not handle then return nil end
	local torso = character:FindFirstChild("Torso") :: BasePart?
	local surfaces = {}
	for _, descendant in wornLooks.ToolDescendants(tool) do
		if descendant:IsA("SurfaceAppearance") then surfaces[#surfaces + 1] = descendant end
	end

	local unit = bodyFit.Unit(tool)
	local dice, looks = {}, {}
	for _, name in { "Die1", "Die2" } do
		local weld = handle:FindFirstChild(name)
		local part = if weld and weld:IsA("Weld") then weld.Part1 else nil
		if not weld or not part then continue end
		local rest = (weld :: Weld).C0
		local seat = rest * (weld :: Weld).C1:Inverse()
		dice[#dice + 1] = {
			Part = part,
			Weld = weld :: Weld,
			Rest = bodyFit.Sized(rest, 1 / unit),
			Seat = bodyFit.Sized(seat, 1 / unit),
			Name = name,
		}
		looks[#looks + 1] = { Part = part, Seat = seat, Name = name }
	end
	local tip = handle:FindFirstChild("Tip")
	local mouth = if tip and tip:IsA("Attachment") then tip.Position else Vector3.zero

	return {
		Character = character,
		Tool = tool,
		Handle = handle,
		Gun = gun,
		State = diceMotion.New(),
		Torso = torso,
		Root = character:FindFirstChild("HumanoidRootPart") :: BasePart?,
		Humanoid = character:FindFirstChildOfClass("Humanoid"),
		RightShoulder = if torso then torso:FindFirstChild("Right Shoulder") :: Motor6D? else nil,
		Grip = nil,
		Dice = dice,
		Look = { Dice = looks, Handle = handle, Mouth = mouth },
		Surfaces = surfaces,
		Glow = -1,
		IsShown = true,
		Palm = gunGrips(gun, handle, tool).Right / unit,
		Mouth = mouth / unit,
		Scale = 1,
		Drawn = unit,
		Pending = nil,
		PendingCount = 0,
		LuckCount = 0,
	}
end

local function drop(character: Model)
	local held = helds[character]
	if not held then return end
	helds[character] = nil
	torsoFrames[character] = nil
	-- A tool handed back (a revive, the range) shows its dice again, at rest.
	for _, die in held.Dice do
		if die.Weld.Parent then jointWrites.C0(die.Weld, bodyFit.Sized(die.Rest, bodyFit.Unit(held.Tool))) end
		die.Part.Transparency = 0
	end
	diceFx.Drop(character)
end

-- ================================================================ Posing

-- The torso's frame the motion is written in: the torso's place, the body's facing (it faces the aim while armed).
local function torsoFrameOf(held: THeld): CFrame?
	local torso, root = held.Torso, held.Root
	if not torso or not root then return nil end
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-3 then flat = -Vector3.zAxis end
	return CFrame.lookAt(torso.Position, torso.Position + flat)
end

local function isOwnView(held: THeld): boolean
	return held.Character == LocalPlayer.Character and ViewmodelController.IsActive
end

-- The Handle's frame where the cup is drawn this frame and its part: first person's copy (`isOwn`), else the held
-- tool's own.
local function drawnHandle(held: THeld, isOwn: boolean): (CFrame?, BasePart?)
	if isOwn then return ViewmodelController.GetHandle(), ViewmodelController.GetHandlePart() end
	return held.Handle.CFrame, held.Handle
end

local function setGlow(held: THeld)
	local glow = diceMotion.Glow(held.State)
	local luck = DiceCore.Luck(held.LuckCount, held.Gun) / (DiceCore.Tune.LUCKY_EVERY - 1)
	glow += Tune.LUCK_GLOW * luck
	if luck >= 1 then
		glow += Tune.LUCK_THROB * (0.5 + 0.5 * math.sin(held.State.Clock * Tune.LUCK_RATE * 2 * math.pi))
	end
	if math.abs(glow - held.Glow) < Tune.GLOW_STEP then return end
	held.Glow = glow
	for _, surface in held.Surfaces do
		surface.EmissiveStrength = glow
	end
end

-- The dice in the cup or not: first person's copy takes the held parts' Transparency (ViewmodelController's mirrors).
local function setShown(held: THeld, isShown: boolean)
	if held.IsShown == isShown then return end
	held.IsShown = isShown
	for _, die in held.Dice do
		die.Part.Transparency = if isShown then 0 else 1
	end
end

-- The dice rattling in the cup on their Welds (the viewmodel's copy rides the same Welds).
local function rattle(held: THeld)
	-- A Weld written at the size it was measured at stays there as the tool grows: written at the tool's size now.
	local grown = bodyFit.Unit(held.Tool)
	for index, die in held.Dice do
		if not die.Weld.Parent then continue end
		local knock, turn = diceMotion.Rattle(held.State, index)
		-- Still between shakes: written only when a die moved.
		jointWrites.C0(
			die.Weld,
			CFrame.new((die.Rest.Position + knock) * grown) * CFrame.Angles(turn.X, turn.Y, turn.Z) * die.Rest.Rotation
		)
	end
end

-- The cup's mouth and its dice's seats, as the effects read them (Look), for the size the cup is drawn at: the body's,
-- or 1 for first person's copy. Written only when that changes.
local function fitLook(held: THeld, drawn: number)
	if drawn == held.Drawn then return end
	held.Drawn = drawn
	local look = held.Look
	look.Mouth = held.Mouth * drawn
	for index, die in held.Dice do
		look.Dice[index].Seat = bodyFit.Sized(die.Seat, drawn)
	end
end

-- The dice of `pending` leave the cup drawn at `handle`, taking the luck with them on a lucky throw.
local function release(held: THeld, pending: DiceCore.TThrow, handle: CFrame, isOwn: boolean)
	held.Pending = nil
	held.LuckCount = held.PendingCount
	diceFx.Throw(held.Look, held.Handle.CFrame, handle, pending, isOwn)
	local root = held.Root
	if root then
		local lucky = if pending.IsLucky then SoundsCore.FindRandom(SOUND_GROUP, "Lucky") else nil
		if lucky then
			local isMega = pending.IsMega
			SoundsCore.PlaySoundOnPart(
				lucky,
				root,
				if isMega then Tune.MEGA_LUCKY_VOLUME else 1,
				if isMega then Tune.MEGA_LUCKY_SPEED else 1
			)
		end
		-- The throw out leaves the luck full: the next is lucky.
		if DiceCore.Luck(held.LuckCount, held.Gun) == DiceCore.Tune.LUCKY_EVERY - 1 then
			SoundsCore.PlayNamedOnPart(SOUND_GROUP, "Ready", root)
		end
	end
	if not pending.IsLucky or not isOwn then return end
	local kick = if pending.IsMega then Tune.MEGA_KICK else Tune.LUCKY_KICK
	CameraController.Shake(kick, Tune.SHAKE_ROUGHNESS, Tune.SHAKE_SECONDS)
end

local function stepHeld(held: THeld, dt: number)
	held.Scale = bodyFit.Of(held.Root)
	local state = held.State
	local isReleased, isWhole = diceMotion.Step(state, dt)
	setGlow(held)
	rattle(held)

	local isOwn = isOwnView(held)
	fitLook(held, if isOwn then 1 else held.Scale)
	local torsoFrame = torsoFrameOf(held)
	torsoFrames[held.Character] = if torsoFrame and not isOwn then torsoFrame else nil
	local handle, host = drawnHandle(held, isOwn)
	if handle and host then
		local pending = held.Pending
		if isReleased and pending then release(held, pending, handle, isOwn) end
		local mouth = handle * held.Look.Mouth
		-- +Y out of the mouth (the Handle's -Z), turned with the cup: its luck turns only as the cup does.
		local mouthFrame = CFrame.fromMatrix(mouth, handle.RightVector, handle.LookVector)
		diceFx.Held(held.Character, host, mouthFrame, state.IsHolding, held.LuckCount, held.Gun)
		diceFx.Refill(
			held.Character,
			held.Look,
			host,
			handle,
			state.IsHolding,
			state.Grown,
			diceMotion.Drop(state.Grown)
		)
		if isWhole then
			diceFx.Refilled(mouth, handle.LookVector, isOwn)
			if held.Root then SoundsCore.PlayNamedOnPart(SOUND_GROUP, "Refill", held.Root) end
		end
	end
	setShown(held, state.IsHolding)
end

-- Every character holding a dice cup gets one; one whose tool is gone, or whose holder is down, is dropped.
local function track()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if not character then continue end
		local tool = character:FindFirstChildOfClass("Tool")
		local gun = if tool then GunsCore.FromToolName(tool.Name) else nil
		local held = helds[character]
		if held and held.Tool ~= tool then
			drop(character)
			held = nil
		end
		if not held and tool and gun and gun.Hold == "Cup" then
			local made = newHeld(character, tool, wornEquipment.Shape(gun, player))
			if made then helds[character] = made end
		end
	end

	for character, held in helds do
		local humanoid = held.Humanoid
		if not character.Parent or not held.Tool.Parent or (humanoid and humanoid.Health <= 0) then drop(character) end
	end
end

local function render(frameDt: number)
	track()
	local dt = DiceController.GetDeltaTime(frameDt)
	for _, held in helds do
		stepHeld(held, dt)
	end
	diceFx.Step(dt)
end

-- A shoulder turned so its arm's hand end (`handEnd`, in the arm's space) points at `target` (world), `weight` of the
-- way from the Animator's pose; returns the arm's frame.
local function reachArm(torso: BasePart, joint: Motor6D, target: Vector3, weight: number, handEnd: CFrame): CFrame
	local jointWorld = torso.CFrame * joint.C0
	local c1Inverse = joint.C1:Inverse()
	local rest = (c1Inverse * handEnd).Position
	local to = jointWorld:PointToObjectSpace(target)
	local rotation = CFrame.identity
	if rest.Magnitude > 1e-3 and to.Magnitude > 1e-3 then
		local axis = rest.Unit:Cross(to.Unit)
		local angle = math.acos(math.clamp(rest.Unit:Dot(to.Unit), -1, 1))
		if axis.Magnitude > 1e-5 then rotation = CFrame.fromAxisAngle(axis.Unit, angle) end
	end
	if weight < 1 then rotation = joint.Transform:Lerp(rotation, weight) end
	joint.Transform = rotation
	return jointWorld * rotation * c1Inverse
end

-- After the Animator: the right arm reaching for the cup's wall and the cup on its fist, through the tool's grip weld,
-- turned as the motion has it. A rigid arm cannot reach every point, so the cup goes where the fist ends up.
local function animate()
	for character, torsoFrame in torsoFrames do
		local held = helds[character]
		local torso, shoulder = if held then held.Torso else nil, if held then held.RightShoulder else nil
		if not held or not torso or not shoulder then continue end
		local scale = held.Scale
		local handEnd = bodyFit.Sized(HAND_END, scale)
		local heldFrame = torsoFrame * bodyFit.Sized(diceMotion.Held(held.State), scale)
		local fist = heldFrame.Position + (diceMotion.Fist(heldFrame) - heldFrame.Position) * scale
		local armIn = math.min(held.State.Clock / Tune.ARM_IN_SECONDS, 1)
		local arm = reachArm(torso, shoulder, fist, armIn * armIn * (3 - 2 * armIn), handEnd)

		local grip = held.Grip
		if not grip or not grip.Parent then
			local rightArm = character:FindFirstChild("Right Arm")
			local found = if rightArm then rightArm:FindFirstChild("RightGrip") else nil
			grip = if found and found:IsA("Weld") then found else nil
			held.Grip = grip
		end
		if not grip then continue end
		local middle = (arm * handEnd).Position + (heldFrame.Position - fist)
		local handle = CFrame.new(middle) * heldFrame.Rotation * CFrame.new(-held.Palm * scale)
		jointWrites.Grip(grip, arm, handle)
	end
end

-- ViewmodelController's Poser for "Cup": the held cup's Handle and both hands as first person draws them, in the
-- view's space.
local function pose(tool: Tool): (CFrame?, Vector3?, Vector3?)
	local character = tool.Parent
	local held = if character and character:IsA("Model") then helds[character] else nil
	if not held or held.Tool ~= tool then return nil, nil, nil end
	local palm = diceMotion.HeldFirstPerson(held.State)
	return palm * CFrame.new(-held.Palm), diceMotion.FistFirstPerson(palm), Tune.FIRST_PERSON_LEFT
end

local function cast(origin: Vector3, direction: Vector3): RaycastResult?
	local hit = sightCast(origin, direction, WeaponController.SightParams)
	return hit
end

-- A throw of `gun` by `shooter` toward `target`, shot number `count`: traced now from the head on its seed, as the
-- server traces it, and drawn from the cup when the slam lets the dice go.
local function throw(gun: TData.TGun, shooter: Model, target: Vector3, count: number, isLocalShot: boolean)
	local held = helds[shooter]
	if not held then
		local tool = shooter:FindFirstChildOfClass("Tool")
		local made = if tool then newHeld(shooter, tool, gun) else nil
		if not made then return end
		held = made
		helds[shooter] = made
	end
	local root = held.Root
	if not root then return end
	local player = Players:GetPlayerFromCharacter(shooter)
	local entity = if player then getCharacterEntityFromPlayer(player) else nil
	local throwerId = if entity then World:get(entity, Components.InstanceId) or 0 else 0

	-- A throw caught before the last left the cup lets that one go now.
	local pending = held.Pending
	if pending then
		local isOwn = isOwnView(held)
		local handle = drawnHandle(held, isOwn)
		if handle then release(held, pending, handle, isOwn) end
	end
	local head = root.Position + Vector3.yAxis * GunsCore.Tune.EYE_HEIGHT
	held.Gun = gun
	held.Pending = DiceCore.Throw(gun.Range, head, target, DiceCore.Seed(count, throwerId), count, cast, gun)
	held.PendingCount = count
	diceMotion.Shoot(held.State)
	-- The shake and the slam, the slam on the release: one take from the press.
	local key = if isLocalShot then "OwnThrow" else "Throw"
	SoundsCore.PlayPooledRandom(poolsOf(key, "Throw", Tune.THROW_VOICES), head)
end

-- A die stopped: its number locks, and unless it fuses its blow starts, led by the die's swell.
local function stop(at: Vector3, face: number, isFused: boolean)
	playDie("Lock", at, facePitch(face))
	if not isFused then playDie(BLOW_NODES[face], at) end
end

local function clack(at: Vector3, share: number)
	playDie("Clack", at, nil, Tune.CLACK_LEAST + (1 - Tune.CLACK_LEAST) * share)
end

local function tick(at: Vector3, face: number)
	playDie("Tick", at, facePitch(face))
end

local function fuse(spot: Vector3)
	SoundsCore.PlayWorldNamed(SOUND_GROUP, "Fuse", spot)
end

-- A blow: the view shaken by its face and how near it is, a lucky throw's harder. A die's own blow sounded from its
-- stop; the giant's crush sounds here, and its jackpot (fused sixes, three of a kind) with it.
local function blow(at: Vector3, face: number, isGiant: boolean, isLucky: boolean, isJackpot: boolean)
	if isGiant then
		SoundsCore.PlayWorldNamed(SOUND_GROUP, "Crush", at)
		if isJackpot then SoundsCore.PlayWorldNamed(SOUND_GROUP, "Jackpot", at) end
	end

	local distance = (Workspace.CurrentCamera.CFrame.Position - at).Magnitude
	local share = 1 - distance / Tune.BLOW_SHAKE_REACH
	if share <= 0 then return end
	local isSixes = isGiant and face == 6
	local strength = if isSixes
		then Tune.JACKPOT_SHAKE
		elseif isGiant then Tune.GIANT_SHAKE
		else Tune.BLOW_SHAKE + (Tune.BLOW_SHAKE_SIX - Tune.BLOW_SHAKE) * (face - 1) / 5
	local shake = strength * share * share * (if isLucky then Tune.LUCKY_SHAKE else 1)
	if ViewmodelController.IsActive then
		shake *= Tune.BLOW_SHAKE_CLOSE
	end
	CameraController.Shake(
		shake,
		Tune.SHAKE_ROUGHNESS,
		if isSixes then Tune.JACKPOT_SHAKE_SECONDS elseif isGiant then Tune.GIANT_SHAKE_SECONDS else Tune.SHAKE_SECONDS
	)
end

DiceController.OnCharacterRemoving = function(character: Model)
	drop(character)
end

DiceController.OnStart = function()
	WeaponController.SpellCasters.Dice = throw
	ViewmodelController.Posers.Cup = pose
	diceFx.OnBlow = blow
	diceFx.OnStop = stop
	diceFx.OnClack = clack
	diceFx.OnTick = tick
	diceFx.OnFuse = fuse
	-- After the camera's and WeaponController's PreRender: the view and the aim are this frame's.
	RunService.PreRender:Connect(frameLabel("DiceController1", render))
	RunService.PreSimulation:Connect(frameLabel("DiceController2", animate))
end

return Ignis.Register(DiceController)
