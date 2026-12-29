-- The Potion Flask in every hand, in the match and the lobby's range (PlanWeapons.md, the Witch's tier 1 Mythic): held
-- up in the right hand and thrown (Client/Utils/flaskMotion), the potion in it breathing light and fuming, the flask
-- gone from the hand from its release until the next comes up from the hip, and every throw drawn
-- (Client/Utils/flaskFx): the flask flying its lob, breaking, the puddle it leaves. The flask in the hand is the next
-- throw's potion (FlaskCore.PotionOf, from the holder's throws counted as the server counts them and their character's
-- InstanceId), drawn as its look (the model's `Body<Potion>` twins, one shown at a time) and grown for the big one. The
-- throws come from WeaponController (SpellCasters.Flask), own and others'; each is traced here as the server traces it
-- (WeaponController.TraceLob, FlaskCore), so the break and the puddle are drawn where its damage is dealt
-- (WeaponService's Spells/Flask, RangeService). In first person ViewmodelController draws it, posed from here
-- (Posers.Throw), its copy following the held tool's transparency and glow. The arm and the grip are written after the
-- Animator, on each client, for every flask it sees. Its sounds are played here (Sounds.Guns.PoisonFlask,
-- Assets/sounds/Review/PoisonFlask; the big one's play over them, BigPotion): the throw and the next flask on the thrower,
-- the flight riding the flask, the break, the smog and the cork where they happen; a body stirring the smog and one it
-- melts are EnemiesController's, once a volley.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local WeaponController = require(script.Parent.WeaponController)
local flaskFx = require(script.Parent.Parent.Utils.flaskFx)
local flaskMotion = require(script.Parent.Parent.Utils.flaskMotion)
local bodyFit = require(script.Parent.Parent.Utils.bodyFit)
local jointWrites = require(script.Parent.Parent.Utils.jointWrites)
local gunGrips = require(script.Parent.Parent.Utils.gunGrips)
local wholeTool = require(script.Parent.Parent.Utils.wholeTool)
local wornLooks = require(script.Parent.Parent.Utils.wornLooks)
local FlaskCore = require(ReplicatedStorage.GlobalShared.Core.FlaskCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TData = require(ReplicatedStorage.Types.TData)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local LocalPlayer = Players.LocalPlayer
local MotionTune = flaskMotion.Tune

local FlaskController = {}

-- A frame's seconds on the place's clock: the lobby's as they are, the match's scaled by its time scale
-- (WeaponRunController sets it).
FlaskController.GetDeltaTime = function(dt: number): number
	return dt
end

local Tune = table.freeze({
	-- The potion's light is written when it moves this much; the big one's is this many times as bright.
	GLOW_STEP = 0.04,
	BIG_GLOW = 1.8,
	-- The view's answer to a break: a shake fading to nothing BREAK_SHAKE_REACH studs off (the holder's own breaks
	-- and anybody's near).
	BREAK_SHAKE = 0.9,
	BREAK_SHAKE_REACH = 45,
	-- The big potion's break shakes this many times as hard, from this many times as far.
	BIG_SHAKE = 2.2,
	BIG_SHAKE_REACH = 1.6,
	SHAKE_ROUGHNESS = 0.08,
	SHAKE_SECONDS = 0.2,
	-- First person's left hand, hanging out of the view (view space).
	FIRST_PERSON_LEFT = Vector3.new(-1.6, -3.6, -0.8),
	-- The flight's sound goes over this long as the flask breaks (the break covers it).
	FLIGHT_FADE = 0.05,
})

local SOUND_GROUP = "Guns.PoisonFlask"

-- Each potion's look in the model (make_poisonflask.py's POTIONS, BlockyPack's variants): the poison's is `Body`.
local BODY_NAMES: { [FlaskCore.TPotion]: string } = table.freeze({
	Poison = "Body",
	Frost = "BodyFrost",
	Fire = "BodyFire",
	Shock = "BodyShock",
	Curse = "BodyCurse",
} :: { [FlaskCore.TPotion]: string })

local HAND_END = CFrame.new(0, -1, 0)

-- A throw asked and not yet out of the hand: its gun, its count and numbers (FlaskCore.Throw), its lob (traced as the
-- server traces it, at the ask), the floor its puddle lies on, and the throw's flat way.
type TThrow = {
	Gun: TData.TGun,
	Count: number,
	Stats: FlaskCore.TThrow,
	Path: GunsCore.TLobPath,
	Floor: Vector3?,
	Normal: Vector3?,
	Way: Vector3,
}

type THeld = {
	Character: Model,
	Tool: Tool,
	Handle: BasePart,
	Gun: TData.TGun,
	State: flaskMotion.TState,
	Torso: BasePart?,
	Root: BasePart?,
	Humanoid: Humanoid?,
	RightShoulder: Motor6D?,
	Grip: Weld?,
	-- Each potion's look (a mesh of the flask, one shown at a time: what a throw copies to fly), its surface, whose
	-- potion this lights, and its size as built; the look shown now (nil while the flask is out of the hand). Every
	-- look's Transparency as built (the rainbow `BodyMix`, the look at rest everywhere else, is hidden in the hand),
	-- put back when the flask is put away.
	Bodies: { [FlaskCore.TPotion]: BasePart },
	Rests: { [BasePart]: number },
	Surfaces: { [BasePart]: SurfaceAppearance },
	Sizes: { [BasePart]: Vector3 },
	Shown: BasePart?,
	Glow: number,
	-- The throws counted as the server counts them (the last let go of) and the holder's character's InstanceId: the
	-- flask in the hand is throw Count + 1's potion, and grown by Grow while it is the big one.
	Count: number,
	Seed: number,
	Potion: FlaskCore.TPotion,
	IsBig: boolean,
	Grow: number,
	-- The looks' middle in the Handle's space at the tool's unit size: the big one grows about the palm, so the hand
	-- holds its belly, and the Handle is drawn off by what that moves its middle.
	Middle: Vector3,
	-- Where the palm closes, in its Handle's space at the tool's unit size, and how many times an avatar's own size
	-- the holder's body is this frame (bodyFit: the motion is keyed for an avatar, and grown as it is written).
	Palm: Vector3,
	Scale: number,
	Throw: TThrow?,
}

local helds: { [Model]: THeld } = {}
-- Scratch: each third-person holder's torso frame this frame, for the arm written after the Animator.
local torsoFrames: { [Model]: CFrame } = {}
-- A flight's sound and the throwaway Attachment PlayWorldNamed plays it on: gone when the take ends on its own, and
-- destroyed here once faded, since a stopped Sound never fires the Ended that frees it.
type TVoice = { Sound: Sound, Holder: Attachment, FadeAt: number, Volume: number }

-- Each flask in the air's flight sound, by its flying copy, and those fading as their flask broke.
local flightVoices: { [BasePart]: TVoice } = {}
local fadingVoices: { TVoice } = {}

-- ================================================================ Building

local function newHeld(character: Model, tool: Tool, gun: TData.TGun): THeld?
	local handle = wholeTool(tool)
	if not handle then return nil end
	local torso = character:FindFirstChild("Torso") :: BasePart?
	local byName: { [string]: BasePart } = {}
	local rests: { [BasePart]: number } = {}
	for _, descendant in wornLooks.ToolDescendants(tool) do
		if not descendant:IsA("MeshPart") then continue end
		byName[descendant.Name] = descendant
		if string.sub(descendant.Name, 1, 4) == "Body" then rests[descendant] = descendant.Transparency end
	end
	local bodies, surfaces, sizes = {}, {}, {}
	for potion, name in BODY_NAMES do
		-- A model built before the potions' looks has the poison's alone: every potion is drawn in it.
		local body = byName[name] or byName.Body
		if not body then continue end
		bodies[potion] = body
		sizes[body] = body.Size
		local surface = body:FindFirstChildOfClass("SurfaceAppearance")
		if surface then surfaces[body] = surface end
	end
	local poison = bodies.Poison
	if not poison then return nil end
	-- A look that is no potion's (the rainbow) is never in the hand.
	for look in rests do
		if not sizes[look] then look.Transparency = 1 end
	end
	local unit = bodyFit.Unit(tool)
	local player = Players:GetPlayerFromCharacter(character)
	local entity = if player then getCharacterEntityFromPlayer(player) else nil
	return {
		Character = character,
		Tool = tool,
		Handle = handle,
		Gun = gun,
		State = flaskMotion.New(),
		Torso = torso,
		Root = character:FindFirstChild("HumanoidRootPart") :: BasePart?,
		Humanoid = character:FindFirstChildOfClass("Humanoid"),
		RightShoulder = if torso then torso:FindFirstChild("Right Shoulder") :: Motor6D? else nil,
		Grip = nil,
		Bodies = bodies,
		Rests = rests,
		Surfaces = surfaces,
		Sizes = sizes,
		Shown = nil,
		Glow = -1,
		Count = 0,
		Seed = if entity then World:get(entity, Components.InstanceId) or 0 else 0,
		Potion = "Poison",
		IsBig = false,
		Grow = 1,
		Middle = handle.CFrame:ToObjectSpace(poison.CFrame).Position / unit,
		Palm = gunGrips(gun, handle, tool).Right / unit,
		Scale = 1,
		Throw = nil,
	}
end

local function drop(character: Model)
	local held = helds[character]
	if not held then return end
	helds[character] = nil
	torsoFrames[character] = nil
	-- A tool handed back (a revive, the range) shows its looks as built again, at their own size.
	for look, transparency in held.Rests do
		look.Transparency = transparency
	end
	for _, body in held.Bodies do
		body.Size = held.Sizes[body]
	end
	flaskFx.Drop(character)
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

-- The Handle's frame where the flask is drawn this frame and its part: first person's copy (`isOwn`), else the held
-- tool's own.
local function drawnHandle(held: THeld, isOwn: boolean): (CFrame?, BasePart?)
	if isOwn then return ViewmodelController.GetHandle(), ViewmodelController.GetHandlePart() end
	return held.Handle.CFrame, held.Handle
end

-- The look in the hand lit as the motion has it (none out of the hand: the next is lit afresh as it comes up).
local function setGlow(held: THeld)
	local shown = held.Shown
	local surface = if shown then held.Surfaces[shown] else nil
	if not surface then return end
	local glow = flaskMotion.Glow(held.State) * (if held.IsBig then Tune.BIG_GLOW else 1)
	if math.abs(glow - held.Glow) < Tune.GLOW_STEP then return end
	held.Glow = glow
	surface.EmissiveStrength = glow
end

-- The next throw's potion for the flask out of the hand: its look, grown when it is the big one. Only while hidden,
-- so a look never changes in the hand.
local function readyNext(held: THeld)
	local count = held.Count + 1
	local potion = FlaskCore.PotionOf(count, held.Seed)
	local isBig = FlaskCore.IsBig(count, held.Gun)
	held.Potion = potion
	held.IsBig = isBig
	held.Grow = if isBig then FlaskCore.Tune.BIG_SIZE else 1
	local body = held.Bodies[potion]
	local size = held.Sizes[body] * held.Grow
	if body.Size ~= size then body.Size = size end
end

-- `character`'s flask in `tool` taken up, the first throw's potion ready.
local function hold(character: Model, tool: Tool, gun: TData.TGun): THeld?
	local made = newHeld(character, tool, gun)
	if not made then return nil end
	helds[character] = made
	readyNext(made)
	return made
end

-- The flask in the hand or not, the next throw's look: first person's copy takes the held parts' Transparency and Size
-- (ViewmodelController's mirrors).
local function setShown(held: THeld, isShown: boolean)
	local body = if isShown then held.Bodies[held.Potion] else nil
	if held.Shown == body then return end
	local wasShown = held.Shown ~= nil
	for _, look in held.Bodies do
		local transparency = if look == body then 0 else 1
		if look.Transparency ~= transparency then look.Transparency = transparency end
	end
	held.Shown = body
	held.Glow = -1
	-- The next flask comes up into the hand. A flask held from the start never was hidden, so nothing sounds on load.
	local root = held.Root
	if not isShown or wasShown or held.Count == 0 or not root then return end
	SoundsCore.PlayNamedOnPart(SOUND_GROUP, "Ready", root)
	if held.IsBig then SoundsCore.PlayNamedOnPart(SOUND_GROUP, "ReadyBig", root) end
end

-- The flask leaves the hand: drawn flying from where it is drawn now (its Handle at `handle`) on the lob traced at the
-- ask, and the next potion readied out of sight.
local function release(held: THeld, handle: CFrame, isOwn: boolean)
	local throw = held.Throw
	held.Throw = nil
	local body = held.Shown or held.Bodies[held.Potion]
	if not throw or not body then return end
	-- The body's place off the held Handle is the grown tool's: first person's copy is at its unit size.
	local offset = held.Handle.CFrame:ToObjectSpace(body.CFrame)
	local bodyFrame = handle * (if isOwn then bodyFit.Sized(offset, 1 / held.Scale) else offset)
	local flying = flaskFx.Throw(body, bodyFrame, throw.Path, throw.Floor, throw.Normal, throw.Stats, throw.Way, isOwn)
	held.Count = throw.Count
	setShown(held, false)
	readyNext(held)
	local _, sound = SoundsCore.PlayWorldNamed(SOUND_GROUP, "Flight", flying.Position)
	local holder = if sound then sound.Parent else nil
	if sound and holder and holder:IsA("Attachment") then
		flightVoices[flying] = { Sound = sound, Holder = holder, FadeAt = 0, Volume = sound.Volume }
	end
end

local function stepHeld(held: THeld, dt: number)
	held.Scale = bodyFit.Of(held.Root)
	local state = held.State
	local isReleased = flaskMotion.Step(state, dt)
	setGlow(held)

	local isOwn = isOwnView(held)
	local torsoFrame = torsoFrameOf(held)
	torsoFrames[held.Character] = if torsoFrame and not isOwn then torsoFrame else nil
	local handle, host = drawnHandle(held, isOwn)
	if handle and host then
		if isReleased then release(held, handle, isOwn) end
		-- First person's copy is drawn at the flask's unit size.
		local top = handle
			* ((held.Palm - Vector3.zAxis * MotionTune.TOP * held.Grow) * (if isOwn then 1 else held.Scale))
		-- The stopper is the Handle's -Z: up the flask.
		flaskFx.Held(held.Character, host, top, handle.LookVector, state.IsHolding, isOwn, held.Potion, held.IsBig)
	end
	setShown(held, state.IsHolding)
end

-- Every character holding a flask gets one; one whose tool is gone, or whose holder is down, is dropped.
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
		if not held and tool and gun and gun.Hold == "Throw" then hold(character, tool, gun) end
	end

	for character, held in helds do
		local humanoid = held.Humanoid
		if not character.Parent or not held.Tool.Parent or (humanoid and humanoid.Health <= 0) then drop(character) end
	end
end

-- Each flight's sound where its flask is now, and the broken ones' fading out.
local function stepVoices(now: number)
	for flying, voice in flightVoices do
		if voice.Holder.Parent then
			voice.Holder.WorldPosition = flying.Position
		else
			flightVoices[flying] = nil
		end
	end

	for index = #fadingVoices, 1, -1 do
		local voice = fadingVoices[index]
		local share = 1 - (now - voice.FadeAt) / Tune.FLIGHT_FADE
		if share > 0 and voice.Holder.Parent then
			voice.Sound.Volume = voice.Volume * share
			continue
		end
		voice.Holder:Destroy()
		fadingVoices[index] = fadingVoices[#fadingVoices]
		fadingVoices[#fadingVoices] = nil
	end
end

local function render(frameDt: number)
	track()
	local dt = FlaskController.GetDeltaTime(frameDt)
	for _, held in helds do
		stepHeld(held, dt)
	end
	flaskFx.Step(dt)
	stepVoices(os.clock())
end

-- The palm's place off the Handle as the flask is drawn, at the tool's unit size: the big one is grown about its own
-- middle, so the Handle is set off by what that moved the palm.
local function palmOf(held: THeld): Vector3
	return held.Palm + (held.Palm - held.Middle) * (held.Grow - 1)
end

-- After the Animator: the right arm on the palm and the flask in its hand, through the tool's grip weld, turned as
-- the motion has it.
local function animate()
	for character, torsoFrame in torsoFrames do
		local held = helds[character]
		local torso, shoulder = if held then held.Torso else nil, if held then held.RightShoulder else nil
		if not held or not torso or not shoulder then continue end
		local scale = held.Scale
		local handEnd = bodyFit.Sized(HAND_END, scale)
		local heldFrame = torsoFrame * bodyFit.Sized(flaskMotion.Held(held.State), scale)
		local arm = bodyFit.ReachArm(torso, shoulder, heldFrame.Position, handEnd)

		local grip = held.Grip
		if not grip or not grip.Parent then
			local rightArm = character:FindFirstChild("Right Arm")
			local found = if rightArm then rightArm:FindFirstChild("RightGrip") else nil
			grip = if found and found:IsA("Weld") then found else nil
			held.Grip = grip
		end
		if not grip then continue end
		-- The palm is where the arm's hand is, so the flask never floats off it.
		local handle = CFrame.new((arm * handEnd).Position) * heldFrame.Rotation * CFrame.new(-palmOf(held) * scale)
		jointWrites.Grip(grip, arm, handle)
	end
end

-- ViewmodelController's Poser for "Throw": the held flask's Handle and both hands as first person draws them, in the
-- view's space.
local function pose(tool: Tool): (CFrame?, Vector3?, Vector3?)
	local character = tool.Parent
	local held = if character and character:IsA("Model") then helds[character] else nil
	if not held or held.Tool ~= tool then return nil, nil, nil end
	local palm = flaskMotion.HeldFirstPerson(held.State)
	return palm * CFrame.new(-palmOf(held)), palm.Position, Tune.FIRST_PERSON_LEFT
end

local function floorCast(origin: Vector3, direction: Vector3): (RaycastResult?, number)
	return sightCast(origin, direction, WeaponController.SightParams)
end

-- Throw number `count` of `gun` by `shooter` onto `target`: traced now from the head, as the server traces it, and
-- drawn from the hand when the motion lets it go.
local function cast(gun: TData.TGun, shooter: Model, target: Vector3, count: number, _: boolean)
	local held: THeld? = helds[shooter]
	if not held then
		local tool = shooter:FindFirstChildOfClass("Tool")
		held = if tool then hold(shooter, tool, gun) else nil
	end
	if not held then return end
	-- As its holder holds it (their Charge brings the big one sooner), for the next flask readied.
	held.Gun = gun
	local root = held.Root
	if not root then return end

	-- A throw caught before the last left the hand lets that one go now.
	if held.Throw then
		local isOwn = isOwnView(held)
		local handle = drawnHandle(held, isOwn)
		if handle then release(held, handle, isOwn) end
	end
	local head = root.Position + Vector3.yAxis * GunsCore.Tune.EYE_HEIGHT
	local path = WeaponController.TraceLob(gun, head, target)
	local floor, normal = FlaskCore.Floor(path, floorCast)
	local toTarget = target - head
	local flat = Vector3.new(toTarget.X, 0, toTarget.Z)
	local stats = FlaskCore.Throw(gun, count, held.Seed)
	held.Throw = {
		Gun = gun,
		Count = count,
		Stats = stats,
		Path = path,
		Floor = floor,
		Normal = normal,
		Way = if flat.Magnitude > 1e-3 then flat.Unit else root.CFrame.LookVector,
	}
	flaskMotion.Throw(held.State)
	SoundsCore.PlayNamedOnPart(SOUND_GROUP, "Throw", root)
	if stats.IsBig then SoundsCore.PlayNamedOnPart(SOUND_GROUP, "ThrowBig", root) end
end

-- A break: its sound and its smog's where they are, its flight's sound faded out, and the view shaken by how near it is
-- (the big potion's harder and from further).
local function broke(at: Vector3, smog: Vector3?, flying: BasePart, throw: FlaskCore.TThrow)
	local isBig = throw.IsBig
	SoundsCore.PlayWorldNamed(SOUND_GROUP, "Break", at)
	if isBig then SoundsCore.PlayWorldNamed(SOUND_GROUP, `BreakBig{throw.Potion}`, at) end
	if smog then
		SoundsCore.PlayWorldNamed(SOUND_GROUP, "Smog", smog)
		if isBig then SoundsCore.PlayWorldNamed(SOUND_GROUP, `PuddleBig{throw.Potion}`, smog) end
	end

	local voice = flightVoices[flying]
	if voice then
		flightVoices[flying] = nil
		voice.FadeAt = os.clock()
		fadingVoices[#fadingVoices + 1] = voice
	end

	local distance = (Workspace.CurrentCamera.CFrame.Position - at).Magnitude
	local share = 1 - distance / (Tune.BREAK_SHAKE_REACH * (if isBig then Tune.BIG_SHAKE_REACH else 1))
	if share <= 0 then return end
	local shake = Tune.BREAK_SHAKE * (if isBig then Tune.BIG_SHAKE else 1)
	CameraController.Shake(shake * share * share, Tune.SHAKE_ROUGHNESS, Tune.SHAKE_SECONDS)
end

local function corkLanded(at: Vector3)
	SoundsCore.PlayWorldNamed(SOUND_GROUP, "Cork", at)
end

FlaskController.OnCharacterRemoving = function(character: Model)
	drop(character)
end

FlaskController.OnStart = function()
	WeaponController.SpellCasters.Flask = cast
	ViewmodelController.Posers.Throw = pose
	flaskFx.OnBroke = broke
	flaskFx.OnCorkLanded = corkLanded
	-- After the camera's and WeaponController's PreRender: the view and the aim are this frame's.
	RunService.PreRender:Connect(frameLabel("FlaskController1", render))
	RunService.PreSimulation:Connect(frameLabel("FlaskController2", animate))
end

return Ignis.Register(FlaskController)
