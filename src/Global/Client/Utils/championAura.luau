-- The aura a champion wears, each in its own style (Assets/effects/leaderboards: MOST KILLS's blood fire, HIGHEST
-- WAVE's tide, and #1 ON BOTH's purple overlord's aura), worn as a Lich wears its own (VFX.md 67): the kit's emitters
-- in boxes welded to the body's chest, hands and root, fed by its owner each frame it is to show (a statue while a
-- player is near, a crowned player: LeaderboardController, EquipmentWearController), and a flare thrown at a statue's
-- loop's peak (Pose.Cue): from the hand, or round the body for #1 ON BOTH. Worn on an R15 statue at rest or an R6
-- avatar in any pose. The kit is ReplicatedStorage.Effects.LeaderboardFx, a place instance; until it is in the place
-- nothing is worn.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local fxPaint = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxPaint)

local Aura = {}

-- Particles a second each layer, by template; the flare's counts once.
local RATES = table.freeze({
	KillsAura = { Shade = 6, Wisps = 14, Flames = 38, Embers = 12 },
	KillsHand = { Flames = 22, Embers = 5 },
	KillsFeet = { Mist = 4, Embers = 5 },
	WaveAura = { Shade = 6, Wisps = 12, Spray = 16 },
	WaveRings = { Rings = 1.6 },
	WaveHand = { Spray = 7, Wisps = 8 },
	WaveFeet = { Ripple = 0.9, Foam = 10 },
	BothAura = { Shade = 7, Wisps = 16, Flames = 46, Motes = 16, Runes = 1.5 },
	BothSurge = { Streaks = 9 },
	BothHand = { Flames = 10, Motes = 4 },
	BothFeet = { Seal = 0.45, Pool = 1, Pixels = 12 },
})
local FLARES = table.freeze({
	KillsFlare = { Core = 1, Bars = 9, Pixels = 18, Embers = 14, Ring = 1 },
	WaveFlare = { Core = 1, Rings = 4, Drops = 16, Spray = 12 },
	BothFlare = { Core = 1, Ring = 1, Seal = 1, Bars = 14, Pixels = 26, Column = 16, Motes = 18 },
})

-- Each box's size, and how far a hand's stands past its hand and the feet's and rings' over the floor, at a body's own
-- size (its scale grows them). Where each rides is read off an R15 body as it lands, at rest; an R6 body's is its rig's
-- own (R6_DEPTH: its root's middle over its feet), as it may be in any pose when the aura goes on.
local SPOTS = table.freeze({
	Aura = { Size = Vector3.new(4.2, 4, 3) },
	Hand = { Size = Vector3.new(0.8, 0.5, 0.8), Past = 0.05 },
	Feet = { Size = Vector3.new(4.5, 0.2, 4.5), Up = 0.1 },
	Rings = { Size = Vector3.new(0.2, 0.2, 0.2), Up = 0.2 },
	Surge = { Size = Vector3.new(3.4, 0.2, 3.4), Up = 0.15 },
	Burst = { Size = Vector3.new(1, 1, 1), Up = 1.6 },
})
local R6_DEPTH = 3
-- The parts a hand's box rides, right then left: an R6 arm's far end is its hand.
local HANDS = table.freeze({ "RightHand", "LeftHand" })
local R6_HANDS = table.freeze({ "Right Arm", "Left Arm" })

type TRider = { Box: BasePart, Emitters: { [string]: ParticleEmitter }, Owed: { [string]: number }, Rates: any }
-- Paint: its colours as its wearer painted it (auraPaint, the COLORS pass), nil for its own.
export type TAura = { Riders: { TRider }, Flare: TRider?, Paint: fxPaint.TPaint? }

local function template(name: string): Instance?
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local kit = effects and effects:FindFirstChild("LeaderboardFx")
	return kit and kit:FindFirstChild(name)
end

local function ride(name: string, host: BasePart, size: Vector3, at: CFrame, folder: Instance): TRider?
	local found = template(name)
	if not found then return nil end
	local box = Instance.new("Part")
	box.Name = name
	box.Size = size
	box.Transparency = 1
	box.CanCollide = false
	box.CanQuery = false
	box.CanTouch = false
	box.CastShadow = false
	box.Massless = true
	local emitters = {}
	for _, child in found:GetChildren() do
		if not child:IsA("ParticleEmitter") then continue end
		local copy = child:Clone()
		copy.Parent = box
		emitters[copy.Name] = copy
	end
	box.CFrame = host.CFrame * at
	local weld = Instance.new("Weld")
	weld.Part0 = host
	weld.Part1 = box
	weld.C0 = at
	weld.Parent = box
	box.Parent = folder
	return { Box = box, Emitters = emitters, Owed = {}, Rates = RATES[name] or {} }
end

-- How far `root`'s middle stands over the feet of the body around it, at rest.
local function depthOf(model: Model, root: BasePart): number
	local lowest = root.Position.Y
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then lowest = math.min(lowest, part.Position.Y - part.Size.Y / 2) end
	end
	return root.Position.Y - lowest
end

-- `stat`'s aura on `model` (an R15 statue at rest or an R6 avatar, of `scale`), its boxes kept in `folder`.
function Aura.Wear(stat: string, model: Model, scale: number, folder: Instance): TAura
	local riders = {}
	local function add(name: string, host: BasePart, size: Vector3, at: CFrame)
		local rider = ride(name, host, size * scale, at, folder)
		if rider then table.insert(riders, rider) end
	end
	local function pastHand(hand: BasePart): CFrame
		return CFrame.new(0, -(hand.Size.Y / 2 + SPOTS.Hand.Past * scale), 0)
	end

	local root = model:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then return { Riders = riders, Flare = nil, Paint = nil } end
	-- Round the middle of the torso (the root's height at rest), riding the chest so it leans with it. An R6 torso's
	-- middle is the root's at rest.
	local isR6 = model:FindFirstChild("UpperTorso") == nil
	local chest = model:FindFirstChild(if isR6 then "Torso" else "UpperTorso")
	if chest and chest:IsA("BasePart") then
		local around = if isR6 then CFrame.identity else chest.CFrame:ToObjectSpace(root.CFrame)
		add(`{stat}Aura`, chest, SPOTS.Aura.Size, around)
	end
	local depth = if isR6 then R6_DEPTH * scale else depthOf(model, root)
	add(`{stat}Feet`, root, SPOTS.Feet.Size, CFrame.new(0, SPOTS.Feet.Up * scale - depth, 0))
	local hands = if isR6 then R6_HANDS else HANDS
	for _, name in hands do
		local hand = model:FindFirstChild(name)
		if hand and hand:IsA("BasePart") then add(`{stat}Hand`, hand, SPOTS.Hand.Size, pastHand(hand)) end
	end
	if stat == "Wave" then
		add("WaveRings", root, SPOTS.Rings.Size, CFrame.new(0, SPOTS.Rings.Up * scale - depth, 0))
	elseif stat == "Both" then
		add("BothSurge", root, SPOTS.Surge.Size, CFrame.new(0, SPOTS.Surge.Up * scale - depth, 0))
	end

	-- Only a statue flares (its pose's peak): an avatar carries no flare.
	if isR6 then return { Riders = riders, Flare = nil, Paint = nil } end
	if stat == "Both" then
		-- Burst round the body, level, a little over its feet.
		local burst =
			ride("BothFlare", root, SPOTS.Burst.Size * scale, CFrame.new(0, SPOTS.Burst.Up * scale - depth, 0), folder)
		return { Riders = riders, Flare = burst, Paint = nil }
	end
	local flare = nil
	local hand = model:FindFirstChild(hands[1])
	if hand and hand:IsA("BasePart") then
		-- Thrown out past the hand, the way the arm points (up for the punch, ahead for the point): +Y down the arm.
		flare = ride(`{stat}Flare`, hand, Vector3.one * scale, pastHand(hand) * CFrame.Angles(math.pi, 0, 0), folder)
	end

	return { Riders = riders, Flare = flare, Paint = nil }
end

-- Repaints the aura (nil: its own colours): what it throws from now on.
function Aura.Paint(aura: TAura, paint: fxPaint.TPaint?)
	if aura.Paint == paint then return end
	aura.Paint = paint
	for _, rider in aura.Riders do
		fxPaint.Apply(rider.Box, paint)
	end
	local flare = aura.Flare
	if flare then fxPaint.Apply(flare.Box, paint) end
end

-- Feeds the aura `dt` seconds of its rates.
function Aura.Feed(aura: TAura, dt: number)
	for _, rider in aura.Riders do
		local at = rider.Box.Position
		for layer, rate in rider.Rates do
			local emitter = rider.Emitters[layer]
			if not emitter then continue end
			local owed = (rider.Owed[layer] or 0) + rate * dt
			local count = math.floor(owed)
			rider.Owed[layer] = owed - count
			if count > 0 then fxBudget.Emit(emitter, count, at) end
		end
	end
end

-- The flare at the hand.
function Aura.Flare(aura: TAura, stat: string)
	local flare = aura.Flare
	local counts = FLARES[`{stat}Flare`]
	if not flare or not counts then return end
	local at = flare.Box.Position
	for layer, count in counts do
		local emitter = flare.Emitters[layer]
		if emitter then fxBudget.Emit(emitter, count, at) end
	end
end

-- Takes the aura off: what it threw lives out its life first.
function Aura.Shed(aura: TAura)
	for _, rider in aura.Riders do
		task.delay(2.5, rider.Box.Destroy, rider.Box)
	end
	local flare = aura.Flare
	if flare then task.delay(2.5, flare.Box.Destroy, flare.Box) end
end

return Aura
