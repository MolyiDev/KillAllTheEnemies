-- A potion on its way into whoever took it: flicked off its pad into their left hand, its stopper bitten out and spat on the
-- floor, drunk and thrown away (potionDrink has the motion, potionDrinkFx what it throws about, OpenBottle its two halves),
-- over whatever they hold, on every client. On a body the bottle hangs from the torso the arm is posed in, so the two never
-- part; in first person it stands before the view. BodyPoseController and ViewmodelController ask it for the arm (Pose).
-- Plain functions over the drinks they keep.
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local GlobalClient = StarterPlayer.StarterPlayerScripts.GlobalClient
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local ViewmodelController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.ViewmodelController)
local bodyFit = require(GlobalClient.Utils.bodyFit)
local OpenBottle = require(script.Parent.OpenBottle)
local potionDrink = require(script.Parent.Parent.Parent.Utils.potionDrink)
local potionDrinkFx = require(script.Parent.Parent.Parent.Utils.potionDrinkFx)

local Drink = {}

local LocalPlayer = Players.LocalPlayer
local Beats = potionDrink.Beats
local UP = Vector3.yAxis

local Tune = table.freeze({
	-- Thrown away, it breaks where the drinker's floor is, or goes after this long over a drop.
	FALL_SECONDS = 1.4,
	-- A drawn bottle's size is written in this many steps on its way to the hand: each write of a mesh's Size rebuilds it.
	SIZE_STEPS = 12,
})

-- What the body's pose is asked for (BodyPoseController's TDrink).
type TPose = { Head: number, Turn: number, Chest: number, Palm: Vector3, Share: number }
type TMode = "Pad" | "Air" | "Hand" | "Thrown"
-- What stopped it: in its mouth, in the teeth, or spat.
type TStop = "In" | "Teeth" | "Spat"

-- Hears each beat of every drink, for its sound: its name, where, whose, the count of its kind (a gulp's, a knock's) and the
-- bottle's name. Set by StallController.
Drink.OnBeat = nil :: ((beat: string, at: Vector3, player: Player, count: number, name: string) -> ())?

type TDrinking = {
	Player: Player,
	Character: Model,
	Root: BasePart,
	Torso: BasePart,
	Bottle: BasePart,
	-- Its frame and size on the pad, and the size last written against it.
	Rest: CFrame,
	Size: Vector3,
	Scale: number,
	-- It stands in for the good that was on the pad (this player's own); another's copy shows once it leaves.
	IsOnPad: boolean,
	Color: Color3,
	Name: string,
	Open: OpenBottle.TOpen?,
	Grip: potionDrink.TGrip,
	Stop: TStop,
	-- The stopper in the teeth: its frame on the head (or in the view), its Weld to the torso; and as it was spat, how fast,
	-- over which floor, how often it has struck it.
	Bitten: CFrame,
	StopWeld: Weld?,
	SpatFrom: CFrame,
	SpatAt: number,
	SpatSpeed: Vector3,
	Floor: number,
	Knocks: number,
	Gulps: number,
	Tail: ParticleEmitter?,
	Weld: Weld?,
	State: potionDrink.TState,
	Mode: TMode,
	ThrownFrom: CFrame,
	OnPower: (() -> ())?,
	-- Written over every frame.
	Pose: TPose,
}

local drinks: { TDrinking } = {}

local function isOwnView(drink: TDrinking): boolean
	return drink.Player == LocalPlayer and ViewmodelController.IsActive
end

local function floorOf(drink: TDrinking): number
	return drink.Root.Position.Y - 3 * bodyFit.Of(drink.Root)
end

local function heard(drink: TDrinking, beat: string, at: Vector3, count: number?)
	local onBeat = Drink.OnBeat
	if onBeat then onBeat(beat, at, drink.Player, count or 1, drink.Name) end
end

local function release(drink: TDrinking)
	drink.Bottle:Destroy()
	if drink.Player == LocalPlayer then CameraController.Tip = 0 end
end

-- `player` drinks `bottle` (a part of its caller's making, standing on its pad), `name`'s model at `scale` of its size, in
-- `color`; `onPower` as it takes hold. False when they have no body to drink with (the bottle is then gone).
function Drink.Start(
	player: Player,
	bottle: BasePart,
	name: string,
	scale: number,
	isOnPad: boolean,
	color: Color3,
	onPower: (() -> ())?
): boolean
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local torso = if character then character:FindFirstChild("Torso") else nil
	local isWhole = character and root and torso and root:IsA("BasePart") and torso:IsA("BasePart")
	if not isWhole then
		bottle:Destroy()
		return false
	end
	bottle.Name = "Potion"
	bottle.CastShadow = false
	if not isOnPad then bottle.Transparency = 1 end
	bottle.Parent = Workspace.CurrentCamera
	local open = OpenBottle.New(name, bottle, scale)
	local own = potionDrink.Tune.IN_HAND
	local grip: potionDrink.TGrip = if open
		then { Mouth = open.Mouth * own, Way = open.Way, Teeth = open.Teeth * own }
		else { Mouth = UP * (bottle.Size.Y * own / 2), Way = UP, Teeth = 0 }
	table.insert(drinks, {
		Player = player,
		Character = character :: Model,
		Root = root :: BasePart,
		Torso = torso :: BasePart,
		Bottle = bottle,
		Rest = bottle.CFrame,
		Size = bottle.Size,
		Scale = 1,
		IsOnPad = isOnPad,
		Color = color,
		Name = name,
		Open = open,
		Grip = grip,
		Stop = "In",
		Bitten = CFrame.identity,
		StopWeld = nil,
		SpatFrom = CFrame.identity,
		SpatAt = 0,
		SpatSpeed = Vector3.zero,
		Floor = 0,
		Knocks = 0,
		Gulps = 0,
		Tail = nil,
		Weld = nil,
		State = potionDrink.New(),
		Mode = "Pad",
		ThrownFrom = bottle.CFrame,
		OnPower = onPower,
		Pose = { Head = 0, Turn = 0, Chest = 0, Palm = Vector3.zero, Share = 0 },
	})
	return true
end

-- What `model` is doing with its drink, nil for none.
function Drink.HoldOf(model: Model): TPose?
	for _, drink in drinks do
		if drink.Character == model then return drink.Pose end
	end

	return nil
end

-- This player's own in the view's space.
function Drink.ViewOf(): (Vector3?, Vector3?, number)
	for _, drink in drinks do
		if drink.Player ~= LocalPlayer then continue end
		local _, palm = potionDrink.HeldInView(drink.State, drink.Grip)
		return palm, potionDrink.Tune.VIEW_SHOULDER, potionDrink.Share(drink.State)
	end

	return nil, nil, 0
end

-- A bottle's opened model by its name, to be fetched before it is drunk; and all that opened bottles wear, kept drawn out of
-- sight at `at` while `parent` stands.
Drink.OpenedOf = OpenBottle.Of
Drink.Keep = OpenBottle.Keep

-- Has the body and first person ask it for the drinker's arm.
function Drink.Pose()
	BodyPoseController.DrinkOf = Drink.HoldOf
	ViewmodelController.DrinkOf = Drink.ViewOf
end

-- How many times an avatar's own size whoever holds it is drawn: the body's, or 1 in first person.
local function holderSize(drink: TDrinking, isView: boolean): number
	return if isView then 1 else bodyFit.Of(drink.Root)
end

-- How big the hand holds it against its size on the pad.
local function sizeInHand(drink: TDrinking, isView: boolean): number
	return potionDrink.Tune.IN_HAND * holderSize(drink, isView)
end

-- `part` hung from the torso at `at`: it goes with the body whatever moves that later in the frame.
local function hang(drink: TDrinking, part: BasePart, at: CFrame): Weld
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = drink.Torso, part
	weld.C0 = at
	weld.Parent = part
	part.Massless = true
	part.Anchored = false
	return weld
end

local function setSize(drink: TDrinking, scale: number)
	local stepped = math.round(scale * Tune.SIZE_STEPS * 2) / (Tune.SIZE_STEPS * 2)
	if stepped == drink.Scale then return end
	drink.Scale = stepped
	drink.Bottle.Size = drink.Size * stepped
	-- Its halves only once the hand has it: unseen till then.
	local open = drink.Open
	if open and drink.Mode == "Hand" then OpenBottle.Resize(open, stepped) end
end

-- Where the hand has or will have it: off the torso, or in the view.
local function inHand(drink: TDrinking, isView: boolean): CFrame
	if isView then return (potionDrink.HeldInView(drink.State, drink.Grip)) end
	return bodyFit.Sized(potionDrink.Held(drink.State, drink.Grip), bodyFit.Of(drink.Root))
end

-- The same in the world.
local function handFrame(drink: TDrinking, isView: boolean): CFrame
	local holder = if isView then Workspace.CurrentCamera.CFrame else drink.Torso.CFrame
	return holder * inHand(drink, isView)
end

-- The bottle put where the hand has it: hung from the torso, or stood before the view.
local function hold(drink: TDrinking, isView: boolean)
	local bottle, weld = drink.Bottle, drink.Weld
	if not isView then
		local at = inHand(drink, false)
		if weld then
			weld.C0 = at
		else
			drink.Weld = hang(drink, bottle, at)
		end
		return
	end
	if weld then
		weld:Destroy()
		drink.Weld = nil
		bottle.Anchored = true
	end
	bottle.CFrame = handFrame(drink, true)
end

-- Out of the bottle and into the teeth, where it is.
local function bitten(drink: TDrinking, bottleFrame: CFrame, isView: boolean)
	local open = drink.Open
	if not open then return end
	local stopper = open.Stopper
	local now = bottleFrame * open.StopperWeld.C0
	open.StopperWeld:Destroy()
	drink.Stop = "Teeth"
	if isView then
		stopper.Anchored = true
		drink.Bitten = Workspace.CurrentCamera.CFrame:ToObjectSpace(now)
		return
	end
	local onTorso = drink.Torso.CFrame:ToObjectSpace(now)
	drink.Bitten = potionDrink.Head(drink.State):ToObjectSpace(bodyFit.Sized(onTorso, 1 / bodyFit.Of(drink.Root)))
	drink.StopWeld = hang(drink, stopper, onTorso)
end

-- Let go of, from wherever it is.
local function spat(drink: TDrinking)
	local open = drink.Open
	if not open or drink.Stop ~= "Teeth" then return end
	local stopper, weld = open.Stopper, drink.StopWeld
	drink.SpatFrom = stopper.CFrame
	drink.SpatSpeed = if weld
		then drink.Torso.CFrame:VectorToWorldSpace(potionDrink.Tune.SPIT)
		else Workspace.CurrentCamera.CFrame:VectorToWorldSpace(potionDrink.Tune.VIEW_SPIT)
	drink.SpatAt = drink.State.At
	drink.Floor = floorOf(drink)
	if weld then weld:Destroy() end
	drink.StopWeld = nil
	stopper.Anchored = true
	drink.Stop = "Spat"
end

-- The stopper this frame: creeping out of the mouth, in the teeth (hung from the torso the head is posed in; in first person
-- under the view), or spat and bouncing.
local function stepStopper(drink: TDrinking, isView: boolean)
	local open = drink.Open
	if not open then return end
	local state, stopper, stop = drink.State, open.Stopper, drink.Stop
	if stop == "In" then
		local creep = potionDrink.Creep(state) / potionDrink.Tune.IN_HAND * drink.Scale
		if creep > 0 then open.StopperWeld.C0 = CFrame.new(open.StopperOff * drink.Scale + open.Way * creep) end
		return
	end
	if stop == "Teeth" then
		local weld = drink.StopWeld
		-- The view went in or out of first person with it in the teeth: it is let go there.
		if isView ~= (weld == nil) then
			spat(drink)
			return
		end
		if not weld then
			stopper.CFrame = Workspace.CurrentCamera.CFrame * potionDrink.TeethInView(state) * drink.Bitten
			return
		end
		weld.C0 = bodyFit.Sized(potionDrink.Head(state) * drink.Bitten, bodyFit.Of(drink.Root))
		return
	end
	local since = state.At - drink.SpatAt
	local size = stopper.Size
	local half = math.min(size.X, size.Y, size.Z) / 2
	local frame, knocks = potionDrink.Spat(since, drink.SpatFrom, drink.SpatSpeed, drink.Floor, half)
	stopper.CFrame = frame
	if knocks <= drink.Knocks then return end
	drink.Knocks = knocks
	local at = frame.Position - UP * half
	if knocks < potionDrink.Tune.BOUNCES then potionDrinkFx.Throw("Knock", at, UP, drink.Color) end
	heard(drink, "Knock", at, knocks)
end

local function pass(drink: TDrinking, beat: potionDrink.TBeat, isView: boolean)
	local bottle, color, open = drink.Bottle, drink.Color, drink.Open
	if beat == "Launch" then
		drink.Mode = "Air"
		bottle.Transparency = 0
		bottle.Size = drink.Size
		drink.Tail = potionDrinkFx.Tail(bottle, color)
		potionDrinkFx.Throw("Flick", drink.Rest.Position - UP * (drink.Size.Y / 2), UP, color)
		heard(drink, beat, drink.Rest.Position)
		return
	end
	local frame = handFrame(drink, isView)
	local mouth = frame * (drink.Grip.Mouth * holderSize(drink, isView))
	if beat == "Catch" then
		drink.Mode = "Hand"
		if drink.Tail then drink.Tail.Enabled = false end
		if open then OpenBottle.Resize(open, drink.Scale) end
		potionDrinkFx.Throw("Catch", frame.Position, UP, color, isView)
	elseif beat == "Bite" then
		if open then OpenBottle.Show(open, bottle) end
	elseif beat == "Pop" then
		bitten(drink, frame, isView)
		potionDrinkFx.Throw("Pop", mouth, frame:VectorToWorldSpace(drink.Grip.Way), color, isView)
	elseif beat == "Spit" then
		spat(drink)
		if open then potionDrinkFx.Throw("Spit", drink.SpatFrom.Position, drink.SpatSpeed.Unit, color, isView) end
	elseif beat == "Gulp" then
		drink.Gulps += 1
		potionDrinkFx.Throw("Gulp", mouth, -UP, color)
		if open and drink.Gulps == 1 then OpenBottle.Wear(open, open.Half) end
		if open and drink.Gulps == #Beats.Gulps then OpenBottle.Wear(open, open.Empty) end
		heard(drink, beat, mouth, drink.Gulps)
		return
	elseif beat == "Power" then
		potionDrinkFx.Power(drink.Root, color, isView)
		local onPower = drink.OnPower
		if onPower then onPower() end
	elseif beat == "Away" then
		drink.Mode, drink.ThrownFrom = "Thrown", frame
		if drink.Weld then drink.Weld:Destroy() end
		drink.Weld = nil
		bottle.Anchored = true
	end
	heard(drink, beat, frame.Position)
end

-- One frame of `drink`: false once it is over.
local function stepOne(drink: TDrinking, dt: number): boolean
	if not drink.Torso:IsDescendantOf(Workspace) then return false end
	local humanoid = drink.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then return false end
	local state = drink.State
	local isView = isOwnView(drink)
	local passed = potionDrink.Step(state, dt)
	for _, beat in passed or {} do
		pass(drink, beat, isView)
	end

	local pose = drink.Pose
	pose.Head, pose.Turn, pose.Chest = potionDrink.Body(state)
	local _, palm = potionDrink.Held(state, drink.Grip)
	pose.Palm, pose.Share = palm, potionDrink.Share(state)
	if drink.Player == LocalPlayer then CameraController.Tip = if isView then potionDrink.View(state) else 0 end

	local bottle, mode = drink.Bottle, drink.Mode
	if mode == "Pad" then
		if not drink.IsOnPad then return true end
		local tall = potionDrink.Squash(state)
		bottle.Size = drink.Size * Vector3.new(2 - tall, tall, 2 - tall)
		bottle.CFrame = drink.Rest - UP * (drink.Size.Y * (1 - tall) / 2)
	elseif mode == "Air" then
		local frame, scale = potionDrink.Flight(state, drink.Rest, handFrame(drink, isView))
		-- It lands in the hand at the size the hand holds it: a bigger body's is bigger.
		local own = potionDrink.Tune.IN_HAND
		setSize(drink, scale + (sizeInHand(drink, isView) - own) * (1 - scale) / (1 - own))
		bottle.CFrame = frame
	elseif mode == "Hand" then
		setSize(drink, sizeInHand(drink, isView))
		hold(drink, isView)
	else
		local frame = potionDrink.Thrown(state, drink.ThrownFrom, drink.Torso.CFrame)
		bottle.CFrame = frame
		local floor = floorOf(drink)
		local shown = if drink.Open then drink.Open.Vessel else bottle
		if frame.Position.Y <= floor + 0.3 and shown.Transparency < 1 then
			shown.Transparency = 1
			local at = Vector3.new(frame.Position.X, floor, frame.Position.Z)
			potionDrinkFx.Smash(at, drink.Color)
			heard(drink, "Smash", at)
		end
	end
	stepStopper(drink, isView)
	return state.At < math.max(Beats.Done, Beats.Away + Tune.FALL_SECONDS)
end

-- One frame, `dt` on the match's clock.
function Drink.Step(dt: number)
	for i = #drinks, 1, -1 do
		local drink = drinks[i]
		if stepOne(drink, dt) then continue end
		release(drink)
		table.remove(drinks, i)
	end
	potionDrinkFx.Step(dt)
end

return Drink
