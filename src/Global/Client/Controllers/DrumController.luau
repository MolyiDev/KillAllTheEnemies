-- The Drum Sticks' kit in every holder's hands, in the match and the lobby's range (PlanWeapons.md, The pairs): an unseen drum kit
-- stands round the player; each stroke a stick comes down on another drum of it, the part it struck lights up and goes out slowly
-- (Utils/drumFx), and a wave leaves from it as the server's does (WeaponService's Spells/Drum, rangeDrums), on DrumCore's numbers.
-- The hands are PairController's (Utils/drumMotion); the groove is Utils/drumSounds'. The strokes come from WeaponController
-- (SpellCasters.Drum), own and others', with the server's count, so every client strikes the same drum.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local PairController = require(script.Parent.PairController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local WeaponController = require(script.Parent.WeaponController)
local Utils = script.Parent.Parent.Utils
local bodyFit = require(Utils.bodyFit)
local drumFx = require(Utils.drumFx)
local drumLit = require(Utils.drumLit)
local drumMotion = require(Utils.drumMotion)
local drumSounds = require(Utils.drumSounds)
local viewPunch = require(Utils.viewPunch)
local targetHits = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.targetHits)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local DrumCore = require(ReplicatedStorage.GlobalShared.Core.DrumCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TData = require(ReplicatedStorage.Types.TData)

local LocalPlayer = Players.LocalPlayer
local BEATS = DrumCore.Tune.BEATS

local DrumController = {}

local Tune = table.freeze({
	-- Degrees the holder's own view goes down with each beat in first person, and how hard it shakes (less there), for how long.
	PUNCH = { 2.2, 2.2, 1.8, 1.8, 1.2, 1.2, 4 },
	PUNCH_SIDE = 0.35,
	PUNCH_TIP = 0.5,
	SHAKE = 0.12,
	SHAKE_SKULL = 1.1,
	SHAKE_CLOSE = 0.5,
	SHAKE_ROUGHNESS = 0.07,
	SHAKE_SECONDS = 0.12,
	SHAKE_SKULL_SECONDS = 0.28,
	-- A tip's spark: on a body it is drawn this much bigger than in the view.
	BODY_TIP = 2.4,
	SKULL_TIP = 1.5,
	-- A body hit this long after its holder's stroke is struck by it (the wave's run, and the server's word a round trip later).
	STRUCK_WINDOW = 0.9,
	-- The sounds' beats: the roll starts this long before the skull is met, the fill this long after, and the catch this long before
	-- the hands close.
	LIFT_LEAD = 0.32,
	FILL_AFTER = 0.137,
	CATCH_LEAD = 0.02,
})

-- A stroke on its way down: which way its wave will go, and for which gun.
type TStroke = { Beat: number, Way: Vector3, Gun: TData.TGun }

type TDrummer = {
	Character: Model,
	Root: BasePart,
	State: any,
	Kit: drumFx.TKit?,
	Stroke: TStroke?,
	-- A stick met its drum on the body: its joints take this pose only after this frame, so the drum waits for the one past `Poses`.
	Met: { { Hand: any, Beat: number, Poses: number } },
	StrokeAt: number,
	-- Bodies this stroke's wave is known to have struck (drumFx.Struck holds them to a few).
	Struck: number,
	LastClick: number?,
	-- When each of the sounds that are not a stroke is due, on the motion's clock.
	LiftAt: number,
	FillAt: number,
	CatchAt: number,
	SpinAt: number,
}

local drummers: { [Model]: TDrummer } = {}
-- The place's clock, as PairController steps.
local clock = 0
local isBuilt = false
-- Where first person drew the Handle in the view last frame: this one's is laid after this runs.
local lastCamera: CFrame? = nil
local sway: CFrame? = nil

-- The drums' lit parts (Assets/effects/pairs/drums/make_lit.py), beside the sticks' own model.
local function findModels(): Instance?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local guns = if models then models:FindFirstChild("Guns") else nil
	local legendary = if guns then guns:FindFirstChild("Legendary") else nil
	return if legendary then legendary:FindFirstChild("LitDrums") else nil
end

local function isOwnView(character: Model): boolean
	return character == LocalPlayer.Character and ViewmodelController.IsActive
end

local function newDrummer(character: Model): TDrummer?
	local held = PairController.HeldOf(character)
	if not held or held.Gun.Spell ~= "Drum" then return nil end
	if not isBuilt then
		isBuilt = true
		drumFx.Build()
	end
	return {
		Character = character,
		Root = held.Root,
		State = held.State,
		Kit = nil,
		Stroke = nil,
		Met = {},
		StrokeAt = -math.huge,
		Struck = 0,
		LastClick = held.State.ClickedAt,
		LiftAt = math.huge,
		FillAt = math.huge,
		CatchAt = math.huge,
		SpinAt = math.huge,
	}
end

local function drummerOf(character: Model): TDrummer?
	local drummer = drummers[character]
	if drummer then return drummer end
	local made = newDrummer(character)
	if made then drummers[character] = made end
	return made
end

local function drop(character: Model)
	local drummer = drummers[character]
	if not drummer then return end
	drummers[character] = nil
	if drummer.Kit then drumFx.Drop(drummer.Kit) end
	drumSounds.Stop(character)
end

-- The space a drummer's drums stand in: the view's (where the hands are laid), or the body's own.
local function frameOf(drummer: TDrummer, isClose: boolean): CFrame
	if not isClose then return drummer.Root.CFrame end
	local hold = drummer.State.Spec.Hold
	return Workspace.CurrentCamera.CFrame * (sway or CFrame.new(hold.Grip)) * CFrame.new(-hold.Grip)
end

local function tipOf(drummer: TDrummer, side: number): Vector3?
	local muzzle = PairController.Muzzle(drummer.Character, side)
	return if muzzle then muzzle.WorldPosition else nil
end

-- The sticks' tips in the view's own space.
local function closeTip(state: any, hand: any): Vector3
	return hand.Palm * Vector3.new(0, 0, -state.Spec.Grip.X * state.Spec.Hold.Scale)
end

local function shake(beat: number, isClose: boolean)
	local isSkull = beat == BEATS
	CameraController.Shake(
		(if isSkull then Tune.SHAKE_SKULL else Tune.SHAKE) * (if isClose then Tune.SHAKE_CLOSE else 1),
		Tune.SHAKE_ROUGHNESS,
		if isSkull then Tune.SHAKE_SKULL_SECONDS else Tune.SHAKE_SECONDS
	)
end

-- The drums of `drummer`, made as the first is met; nil while their models are not in.
local function kitOf(drummer: TDrummer): drumFx.TKit?
	if drummer.Kit then return drummer.Kit end
	local models = findModels()
	if models then drummer.Kit = drumFx.New(models, drumLit, drummer.State.Spec) end
	return drummer.Kit
end

-- `beat`'s drum is met with the tip at `tip` in `frame`: lit there, its wave let go and the view's answer.
local function meet(drummer: TDrummer, beat: number, side: number, tip: Vector3, frame: CFrame, isClose: boolean)
	local kit, spec = kitOf(drummer), drummer.State.Spec
	if not kit then return end
	local scale = bodyFit.Of(drummer.Root)
	local drum = spec.Kit[beat]
	local at = drumFx.Hit(
		kit,
		beat,
		tip,
		frame,
		if isClose then drum.Size else drum.Body[3] * scale,
		if isClose then spec.Hold.Scale else scale
	)
	local isSkull = beat == BEATS
	drumFx.Tip(frame * tip, if not isClose then Tune.BODY_TIP elseif isSkull then Tune.SKULL_TIP else 1)

	local stroke = drummer.Stroke
	drummer.Stroke = nil
	if stroke then
		drumFx.FloorParams = WeaponController.SightParams
		drumFx.Wave(stroke.Beat, at, stroke.Way, PassivesCore.Area(stroke.Gun))
	end
	if drummer.Character ~= LocalPlayer.Character then return end
	shake(beat, isClose)
	if not isClose then return end
	local across = if isSkull then 0 else side
	viewPunch.Blow(Vector3.new(-Tune.PUNCH[beat], Tune.PUNCH_SIDE * across, Tune.PUNCH_TIP * across))
end

-- drumMotion's word that `hand` met `beat`'s drum.
local function onStrike(state: any, hand: any, beat: number)
	if beat == BEATS and hand.Side < 0 then return end
	for _, drummer in drummers do
		if drummer.State ~= state then continue end
		if not isOwnView(drummer.Character) then
			drummer.Met[#drummer.Met + 1] = { Hand = hand, Beat = beat, Poses = PairController.Poses }
			return
		end
		local tip = closeTip(state, hand)
		if beat == BEATS then tip = (tip + closeTip(state, state.Left)) / 2 end
		meet(drummer, beat, hand.Side, tip, frameOf(drummer, true), true)
		return
	end
end

-- The drums met on a body last step, its sticks now where they met them: before the motion goes on, or a drum lights where the tip was.
local function meetWaiting(drummer: TDrummer)
	local first = drummer.Met[1]
	if not first or first.Poses == PairController.Poses then return end
	for _, met in drummer.Met do
		local tip = tipOf(drummer, met.Hand.Side)
		if met.Beat == BEATS then
			local other = tipOf(drummer, -met.Hand.Side)
			tip = if tip and other then (tip + other) / 2 else tip
		end
		if not tip then continue end
		local frame = frameOf(drummer, false)
		meet(drummer, met.Beat, met.Hand.Side, frame:PointToObjectSpace(tip), frame, false)
	end
	table.clear(drummer.Met)
end

-- The sounds that are not a stroke, each on its beat of the motion.
local function stepSounds(drummer: TDrummer)
	local state, key = drummer.State, drummer.Character
	local now, at = state.Clock, drummer.Root.Position
	if now >= drummer.LiftAt then
		drummer.LiftAt = math.huge
		if state.IsHeld then drumSounds.Fill(key, "Lift", at) end
	end
	if now >= drummer.FillAt then
		drummer.FillAt = math.huge
		drumSounds.Fill(key, if state.IsHeld then "Twirl" else "TwirlTwice", at)
	end
	-- Let go of in the rest: the fill has nothing to lead back into.
	if state.Beat == BEATS and not state.IsHeld and drummer.CatchAt < math.huge and drummer.StrokeAt > -math.huge then
		drummer.StrokeAt = -math.huge
		if now > state.LastShot + DrumCore.Tune.HIT + Tune.FILL_AFTER + 0.05 then drumSounds.CutFill(key) end
	end
	-- A twirl set off: the catch is known from it, and one after a bar left in the middle is heard from its start.
	local spinAt = state.Right.SpinAt
	if spinAt ~= drummer.SpinAt then
		drummer.SpinAt = spinAt
		-- The raise's own turn is in its sound.
		drummer.CatchAt = if spinAt < math.huge and state.Beat > 0
			then spinAt + state.Right.SpinSeconds - Tune.CATCH_LEAD
			else math.huge
		local isLoose = spinAt < math.huge and state.Beat ~= BEATS and state.Beat > 0 and not state.IsHeld
		if isLoose then drumSounds.Fill(key, "TwirlTwice", at) end
	end
	if now >= drummer.CatchAt then
		drummer.CatchAt = math.huge
		drumSounds.Play("Catch", at)
	end
end

local function stepDrummer(drummer: TDrummer)
	local state = drummer.State
	local isClose = isOwnView(drummer.Character)
	stepSounds(drummer)
	if state.ClickedAt and state.ClickedAt ~= drummer.LastClick then
		drummer.LastClick = state.ClickedAt
		local right, left = tipOf(drummer, 1), tipOf(drummer, -1)
		if right and left then drumFx.Tip((right + left) / 2, if isClose then 0.9 else Tune.BODY_TIP * 0.9) end
	end
	local kit = drummer.Kit
	if kit then drumFx.StepKit(kit, frameOf(drummer, isClose)) end
end

local function step(dt: number)
	clock += dt
	-- Nobody has held the sticks yet.
	if not isBuilt then return end
	local handle = ViewmodelController.GetHandlePart()
	sway = if handle then (if lastCamera then lastCamera:ToObjectSpace(handle.CFrame) else sway) else nil
	lastCamera = Workspace.CurrentCamera.CFrame
	drumFx.Step(clock)
	for _, drummer in drummers do
		stepDrummer(drummer)
	end
end

-- Stroke number `count` of `gun` by `shooter` toward `target`.
local function strike(gun: TData.TGun, shooter: Model, target: Vector3, count: number, _: boolean)
	local drummer = drummerOf(shooter)
	if not drummer then return end
	local root = drummer.Root
	local beat, _, bar = DrumCore.BeatOf(count, gun)
	local head = root.Position + Vector3.yAxis * GunsCore.Tune.EYE_HEIGHT
	drummer.Stroke = {
		Beat = beat,
		Way = DrumCore.Way(head, target, root.CFrame.LookVector),
		Gun = gun,
	}
	PairController.Shot(shooter, count, 1, target)
	local state = drummer.State
	local now = state.Clock
	drummer.StrokeAt, drummer.Struck = clock, 0
	drummer.LiftAt = if beat == BEATS - 1 then now + state.Interval + DrumCore.Tune.HIT - Tune.LIFT_LEAD else math.huge
	drummer.FillAt = if beat == BEATS then now + DrumCore.Tune.HIT + Tune.FILL_AFTER else math.huge
	drumSounds.Stroke(shooter, bar, beat, root.Position)
end

-- A blow by character `attackerId` landed on a body whose chest is at `at`: bits off it, if a stroke's wave is out.
local function struck(attackerId: number, at: Vector3)
	local entity = CharacterCore.GetCharacterByInstanceId(attackerId)
	local character = if entity then World:get(entity, Components.Model) :: Model? else nil
	local drummer = if character then drummers[character] else nil
	if not drummer or clock - drummer.StrokeAt > Tune.STRUCK_WINDOW then return end
	drummer.Struck += 1
	drumFx.Struck(at, drummer.Struck)
end

DrumController.OnStart = function()
	WeaponController.SpellCasters.Drum = strike
	drumMotion.OnStrike = onStrike
	PairController.OnStepping = function()
		for _, drummer in drummers do
			meetWaiting(drummer)
		end
	end
	PairController.OnStepped = step
	PairController.OnDropped = drop
	PairController.OnRaised = function(held: PairController.THeld, isHeard: boolean)
		if held.Gun.Spell ~= "Drum" then return end
		drummerOf(held.Character)
		if isHeard then drumSounds.Play("Raise", held.Root.Position) end
	end
	targetHits.Damaged:Connect(function(_, attackerId: number, _, chest: Vector3)
		struck(attackerId, chest)
	end)
	targetHits.Killed:Connect(function(_, killerId: number, _, _, chest: Vector3)
		struck(killerId, chest)
	end)
end

return Ignis.Register(DrumController)
