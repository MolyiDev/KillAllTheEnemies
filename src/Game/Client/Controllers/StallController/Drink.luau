-- A potion on its way into whoever took it: flicked off its pad into their left hand, drunk and thrown away (potionDrink has
-- the motion, potionDrinkFx what it throws about), over whatever they hold, on every client. On a body the bottle hangs from
-- the torso the arm is posed in, so the two never part; in first person it stands before the view. BodyPoseController and
-- ViewmodelController ask it for the arm (Pose). Plain functions over the drinks they keep.
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local GlobalClient = StarterPlayer.StarterPlayerScripts.GlobalClient
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local ViewmodelController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.ViewmodelController)
local bodyFit = require(GlobalClient.Utils.bodyFit)
local potionDrink = require(script.Parent.Parent.Parent.Utils.potionDrink)
local potionDrinkFx = require(script.Parent.Parent.Parent.Utils.potionDrinkFx)

local Drink = {}

local LocalPlayer = Players.LocalPlayer
local Beats = potionDrink.Beats
local UP = Vector3.yAxis
local WHITE = Color3.new(1, 1, 1)

local Tune = table.freeze({
	-- An empty bottle's colour over its own paint.
	EMPTY = Color3.fromRGB(150, 158, 172),
	-- Thrown away, it breaks where the drinker's floor is, or goes after this long over a drop.
	FALL_SECONDS = 1.4,
	-- A drawn bottle's size is written in this many steps on its way to the hand: each write of a mesh's Size rebuilds it.
	SIZE_STEPS = 12,
})

type TMode = "Pad" | "Air" | "Hand" | "Thrown"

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
	Surface: SurfaceAppearance?,
	Tail: ParticleEmitter?,
	Weld: Weld?,
	State: potionDrink.TState,
	Mode: TMode,
	ThrownFrom: CFrame,
	OnPower: (() -> ())?,
	-- What the body's pose is asked for, written over every frame.
	Pose: { Head: number, Chest: number, Palm: Vector3, Share: number },
}

local drinks: { TDrinking } = {}

local function isOwnView(drink: TDrinking): boolean
	return drink.Player == LocalPlayer and ViewmodelController.IsActive
end

local function halfOf(drink: TDrinking): number
	return drink.Size.Y * potionDrink.Tune.IN_HAND / 2
end

local function release(drink: TDrinking)
	drink.Bottle:Destroy()
	if drink.Player == LocalPlayer then CameraController.Tip = 0 end
end

-- `player` drinks `bottle` (a part of its caller's making, standing on its pad), in `color`; `onPower` as it takes hold. False
-- when they have no body to drink with (the bottle is then gone).
function Drink.Start(player: Player, bottle: BasePart, isOnPad: boolean, color: Color3, onPower: (() -> ())?): boolean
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
		Surface = bottle:FindFirstChildOfClass("SurfaceAppearance"),
		Tail = nil,
		Weld = nil,
		State = potionDrink.New(),
		Mode = "Pad",
		ThrownFrom = bottle.CFrame,
		OnPower = onPower,
		Pose = { Head = 0, Chest = 0, Palm = Vector3.zero, Share = 0 },
	})
	return true
end

-- What `model` is doing with its drink, nil for none.
function Drink.HoldOf(model: Model): { Head: number, Chest: number, Palm: Vector3, Share: number }?
	for _, drink in drinks do
		if drink.Character == model then return drink.Pose end
	end

	return nil
end

-- This player's own in the view's space.
function Drink.ViewOf(): (Vector3?, Vector3?, number)
	for _, drink in drinks do
		if drink.Player ~= LocalPlayer then continue end
		local _, palm = potionDrink.HeldInView(drink.State, halfOf(drink))
		return palm, potionDrink.Tune.VIEW_SHOULDER, potionDrink.Share(drink.State)
	end

	return nil, nil, 0
end

-- Has the body and first person ask it for the drinker's arm.
function Drink.Pose()
	BodyPoseController.DrinkOf = Drink.HoldOf
	ViewmodelController.DrinkOf = Drink.ViewOf
end

-- How big the hand holds it against its size on the pad.
local function sizeInHand(drink: TDrinking, isView: boolean): number
	return potionDrink.Tune.IN_HAND * (if isView then 1 else bodyFit.Of(drink.Root))
end

local function setSize(drink: TDrinking, scale: number)
	local stepped = math.round(scale * Tune.SIZE_STEPS * 2) / (Tune.SIZE_STEPS * 2)
	if stepped == drink.Scale then return end
	drink.Scale = stepped
	drink.Bottle.Size = drink.Size * stepped
end

-- The bottle where the hand has it: hung from the torso, or stood before the view. Its frame in the world.
local function hold(drink: TDrinking, isView: boolean): CFrame
	local bottle, torso = drink.Bottle, drink.Torso
	local weld = drink.Weld
	if isView then
		if weld then
			weld:Destroy()
			drink.Weld = nil
			bottle.Anchored = true
		end
		local frame = Workspace.CurrentCamera.CFrame * potionDrink.HeldInView(drink.State, halfOf(drink))
		bottle.CFrame = frame
		return frame
	end

	local held = bodyFit.Sized(potionDrink.Held(drink.State, halfOf(drink)), bodyFit.Of(drink.Root))
	if not weld then
		local made = Instance.new("Weld")
		made.Part0, made.Part1 = torso, bottle
		made.C0 = held
		made.Parent = bottle
		bottle.Massless = true
		bottle.Anchored = false
		drink.Weld = made
	else
		weld.C0 = held
	end
	return torso.CFrame * held
end

-- Where the hand has or will have it, without moving it there.
local function handFrame(drink: TDrinking, isView: boolean): CFrame
	if isView then return Workspace.CurrentCamera.CFrame * potionDrink.HeldInView(drink.State, halfOf(drink)) end
	return drink.Torso.CFrame * bodyFit.Sized(potionDrink.Held(drink.State, halfOf(drink)), bodyFit.Of(drink.Root))
end

local function pass(drink: TDrinking, beat: potionDrink.TBeat, isView: boolean)
	local bottle, color = drink.Bottle, drink.Color
	if beat == "Launch" then
		drink.Mode = "Air"
		bottle.Transparency = 0
		bottle.Size = drink.Size
		drink.Tail = potionDrinkFx.Tail(bottle, color)
		potionDrinkFx.Throw("Flick", drink.Rest.Position - UP * (drink.Size.Y / 2), UP, color)
		return
	end
	local frame = handFrame(drink, isView)
	local mouth = frame * Vector3.new(0, halfOf(drink), 0)
	if beat == "Catch" then
		drink.Mode = "Hand"
		if drink.Tail then drink.Tail.Enabled = false end
		potionDrinkFx.Throw("Catch", frame.Position, UP, color, isView)
	elseif beat == "Open" then
		potionDrinkFx.Throw("Open", mouth, frame.UpVector, color, isView)
	elseif beat == "Gulp" then
		potionDrinkFx.Throw("Gulp", mouth, -UP, color)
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
	pose.Head, pose.Chest = potionDrink.Body(state)
	local _, palm = potionDrink.Held(state, halfOf(drink))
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
		local inHand = potionDrink.Tune.IN_HAND
		local flown = (1 - scale) / (1 - inHand)
		setSize(drink, scale + (sizeInHand(drink, isView) - inHand) * flown)
		bottle.CFrame = frame
	elseif mode == "Hand" then
		setSize(drink, sizeInHand(drink, isView))
		hold(drink, isView)
		local surface = drink.Surface
		if surface then surface.Color = WHITE:Lerp(Tune.EMPTY, potionDrink.Drained(state)) end
	else
		local frame = potionDrink.Thrown(state, drink.ThrownFrom, drink.Torso.CFrame)
		bottle.CFrame = frame
		local floor = drink.Root.Position.Y - 3 * bodyFit.Of(drink.Root)
		local isDown = frame.Position.Y <= floor + 0.3
		if isDown and bottle.Transparency < 1 then
			bottle.Transparency = 1
			local at = frame.Position
			potionDrinkFx.Smash(Vector3.new(at.X, floor, at.Z), drink.Color)
		end
	end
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
