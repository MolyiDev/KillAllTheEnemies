-- The aura a champion wears, each in its own style (Assets/effects/leaderboards: MOST KILLS's bloodlust, HIGHEST
-- WAVE's tide, #1 ON BOTH's ascension and the #1 donor's money rain), worn as a Lich wears its own (VFX.md 67): the kit's emitters in boxes
-- welded to the body's chest, hands, head and root, fed by its owner each frame it is to show (a statue while a player
-- is near, a crowned player: LeaderboardController, EquipmentWearController), and a flare thrown at a statue's loop's
-- peak (Pose.Cue): from the hand, or round the body for #1 ON BOTH. Any aura can be repainted, so they differ by shape,
-- motion and beat, never only by colour (VFX.md 77): each throws its own bursts on its own beat (BEATS) and a light on
-- its chest pulses with them. Worn on an R15 statue at rest or an R6 avatar in any pose. The kit is
-- ReplicatedStorage.Effects.LeaderboardFx, a place instance; until it is in the place nothing is worn.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local fxPaint = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxPaint)

local Aura = {}

-- Particles a second each layer, by template; a layer only a beat throws is not here (BEATS). The flare's counts once.
local RATES: { [string]: { [string]: number } } = table.freeze({
	KillsAura = { Haze = 4, Crackle = 44, Drops = 10 },
	KillsHand = { Glow = 6, Crackle = 14, Drips = 6 },
	KillsFeet = { Pool = 1.2, Splat = 6 },
	WaveAura = { Undertow = 5, Bubbles = 12, Spray = 14 },
	WaveHand = { Bubbles = 5, Spray = 6 },
	WaveFeet = { Pool = 0.8, Ripple = 0.6, Foam = 10 },
	BothAura = { Nebula = 5 },
	BothGather = { Gather = 20, Stars = 10, Runes = 1.5 },
	BothSurge = { Streaks = 10 },
	BothHalo = { Halo = 0.6, Stars = 3 },
	BothHand = { Orb = 8, Stars = 3 },
	BothFeet = { Seal = 0.45, Pool = 1, Pixels = 12 },
	DonationsAura = { Haze = 4, Motes = 16, Glints = 14 },
	DonationsRain = { Notes = 12, Coins = 4 },
	DonationsHand = { Toss = 1.1, Glint = 3 },
	DonationsFeet = { Pool = 1, Hop = 7 },
})
local FLARES = table.freeze({
	KillsFlare = { Core = 1, Bars = 9, Pixels = 18, Drops = 12, Crackle = 10, Ring = 1 },
	WaveFlare = { Core = 1, Rings = 4, Drops = 16, Spray = 12, Bubbles = 6 },
	BothFlare = { Core = 1, Ring = 1, Seal = 1, Bars = 14, Pixels = 26, Column = 16, Stars = 14 },
	DonationsFlare = { Core = 1, Notes = 16, Coins = 14, Glints = 10 },
})

-- What each aura does on its beat, every Period seconds: at each hit, At seconds into the period, the counts each
-- template's layers throw, and the light's pulse (1 its Peak). MOST KILLS beats as a heart (a thump and a lighter one
-- after it), HIGHEST WAVE comes in sets of three swells, #1 ON BOTH draws its light in faster and faster (its Swell
-- layers' rates grow through the period from SWELL_FROM to SWELL_TO of their own) and lets it all go at once, and the
-- money aura rings a till (cha: a fountain of coins, a coin flipped up behind the body, notes flung out; ching: the
-- gold glints all at once).
type THit = { At: number, Light: number, Bursts: { [string]: { [string]: number } } }
type TBeat = { Period: number, Hits: { THit }, Swell: { [string]: { [string]: boolean } }? }
local BEATS: { [string]: TBeat } = {
	Kills = {
		Period = 1.15,
		Hits = {
			{
				At = 0,
				Light = 1,
				Bursts = {
					KillsAura = { Lash = 16, Pixels = 8, Haze = 2 },
					KillsCore = { Heart = 1, Throb = 1 },
					KillsFeet = { Shock = 1, Spikes = 14 },
				},
			},
			{ At = 0.2, Light = 0.55, Bursts = { KillsAura = { Lash = 8 }, KillsCore = { Heart = 1, Throb = 1 } } },
		},
	},
	Wave = {
		Period = 2.6,
		Hits = {
			{
				At = 0,
				Light = 1,
				Bursts = {
					WaveRings = { Rings = 1, Sheet = 1 },
					WaveFeet = { Crown = 18, CrownDrops = 14, Splash = 1 },
				},
			},
			{ At = 0.32, Light = 0.5, Bursts = { WaveRings = { Rings = 1, Sheet = 1 } } },
			{
				At = 0.64,
				Light = 0.7,
				Bursts = { WaveRings = { Rings = 1, Sheet = 1 }, WaveFeet = { Crown = 8, CrownDrops = 6 } },
			},
		},
	},
	Both = {
		Period = 3.2,
		Swell = { BothGather = { Gather = true } },
		Hits = {
			{
				At = 0,
				Light = 1,
				Bursts = {
					BothCore = { Nova = 1, Rays = 8, Stars = 14 },
					BothSurge = { Streaks = 24 },
					BothHalo = { Flash = 1 },
					BothFeet = { Burst = 1, Ring = 1 },
				},
			},
		},
	},
	Donations = {
		Period = 2.4,
		Hits = {
			{
				At = 0,
				Light = 1,
				Bursts = {
					DonationsFountain = { Fountain = 18 },
					DonationsCore = { Flash = 1, Medal = 1 },
					DonationsAura = { Burst = 8 },
				},
			},
			{ At = 0.16, Light = 0.6, Bursts = { DonationsAura = { Glints = 14 }, DonationsFeet = { Sparks = 12 } } },
		},
	},
}
table.freeze(BEATS)
local SWELL_FROM = 0.25
local SWELL_TO = 2

-- The light on the chest: Base bright, rising by Swell over the beat's period, a hit adding its share of Peak that
-- fades at Fade a second; in the colour of the aura's first paint family (auraPaint's keys), so a repaint moves it.
type TLight = { Color: Color3, Base: number, Swell: number, Peak: number, Fade: number, Range: number }
local LIGHTS: { [string]: TLight } = table.freeze({
	Kills = { Color = Color3.fromRGB(255, 56, 72), Base = 0.125, Swell = 0, Peak = 0.225, Fade = 9, Range = 18 },
	Wave = { Color = Color3.fromRGB(56, 216, 255), Base = 0.16, Swell = 0, Peak = 0.19, Fade = 3, Range = 18 },
	Both = { Color = Color3.fromRGB(164, 84, 255), Base = 0.1, Swell = 0.1, Peak = 0.25, Fade = 5, Range = 20 },
	Donations = { Color = Color3.fromRGB(255, 196, 40), Base = 0.13, Swell = 0, Peak = 0.22, Fade = 6, Range = 18 },
})
-- A light is written only once it has moved this much.
local LIGHT_STEP = 0.03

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
	-- The beat's flash: a point in the chest's middle.
	Core = { Size = Vector3.new(0.2, 0.2, 0.2) },
	-- What #1 ON BOTH draws in is born on this box's shell round the chest; its halo stands Up over the head's top.
	Gather = { Size = Vector3.new(7.5, 6.5, 7.5) },
	Halo = { Size = Vector3.new(0.4, 0.1, 0.4), Up = 0.55 },
	-- The money aura's notes are let go round a ring Up over the head's top; its beat's coins thrown from the feet.
	Rain = { Size = Vector3.new(5.4, 0.2, 5.4), Up = 1.4 },
	Fountain = { Size = Vector3.new(0.6, 0.2, 0.6), Up = 0.2 },
})
local R6_DEPTH = 3
-- The parts a hand's box rides, right then left: an R6 arm's far end is its hand.
local HANDS = table.freeze({ "RightHand", "LeftHand" })
local R6_HANDS = table.freeze({ "Right Arm", "Left Arm" })

-- Grows: its layers whose rate swells through the beat (TBeat.Swell), nil for none.
type TRider = {
	Name: string,
	Box: BasePart,
	Emitters: { [string]: ParticleEmitter },
	Owed: { [string]: number },
	Rates: { [string]: number },
	Grows: { [string]: boolean }?,
}
-- Paint: its colours as its wearer painted it (auraPaint, the COLORS pass), nil for its own. Beat and Tune: its
-- BEATS and LIGHTS, nil for none. Clock: seconds into its beat (it starts at a random point of its period, so two
-- champions side by side never beat together). Pulse: the light's last hit, fading; Lit: its brightness as last written.
export type TAura = {
	Riders: { TRider },
	Flare: TRider?,
	Paint: fxPaint.TPaint?,
	Beat: TBeat?,
	Tune: TLight?,
	Light: PointLight?,
	Lit: number,
	Clock: number,
	Pulse: number,
}

local random = Random.new()

local function template(name: string): Instance?
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local kit = effects and effects:FindFirstChild("LeaderboardFx")
	return kit and kit:FindFirstChild(name)
end

local NO_RATES: { [string]: number } = table.freeze({})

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
	local emitters: { [string]: ParticleEmitter } = {}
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
	local rider: TRider = {
		Name = name,
		Box = box,
		Emitters = emitters,
		Owed = {},
		Rates = RATES[name] or NO_RATES,
		Grows = nil,
	}
	return rider
end

-- How far `root`'s middle stands over the feet of the body around it, at rest.
local function depthOf(model: Model, root: BasePart): number
	local lowest = root.Position.Y
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then lowest = math.min(lowest, part.Position.Y - part.Size.Y / 2) end
	end
	return root.Position.Y - lowest
end

-- The light `tune` on `chest`.
local function newLight(tune: TLight, chest: BasePart, scale: number): PointLight
	local light = Instance.new("PointLight")
	light.Name = "ChampionAura"
	light.Color = tune.Color
	light.Brightness = tune.Base
	light.Range = tune.Range * scale
	light.Shadows = false
	light.Parent = chest
	return light
end

-- `stat`'s aura on `model` (an R15 statue at rest or an R6 avatar, of `scale`), its boxes kept in `folder`.
function Aura.Wear(stat: string, model: Model, scale: number, folder: Instance): TAura
	local riders = {}
	local beat = BEATS[stat]
	local tune = LIGHTS[stat]
	local swell = if beat then beat.Swell else nil
	local made: TAura = {
		Riders = riders,
		Flare = nil,
		Paint = nil,
		Beat = beat,
		Tune = tune,
		Light = nil,
		Lit = 0,
		Clock = if beat then random:NextNumber(0, beat.Period) else 0,
		Pulse = 0,
	}
	local function add(name: string, host: BasePart, size: Vector3, at: CFrame): TRider?
		local rider = ride(name, host, size * scale, at, folder)
		if not rider then return nil end
		rider.Grows = if swell then swell[name] else nil
		table.insert(riders, rider)
		return rider
	end
	local function pastHand(hand: BasePart): CFrame
		return CFrame.new(0, -(hand.Size.Y / 2 + SPOTS.Hand.Past * scale), 0)
	end

	local root = model:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then return made end
	-- Round the middle of the torso (the root's height at rest), riding the chest so it leans with it. An R6 torso's
	-- middle is the root's at rest. The light rides the chest's box, so it goes with the kit.
	local isR6 = model:FindFirstChild("UpperTorso") == nil
	local chest = model:FindFirstChild(if isR6 then "Torso" else "UpperTorso")
	if chest and chest:IsA("BasePart") then
		local around = if isR6 then CFrame.identity else chest.CFrame:ToObjectSpace(root.CFrame)
		local body = add(`{stat}Aura`, chest, SPOTS.Aura.Size, around)
		if body and tune then made.Light = newLight(tune, body.Box, scale) end
		if stat ~= "Wave" then add(`{stat}Core`, chest, SPOTS.Core.Size, around) end
		if stat == "Both" then add("BothGather", chest, SPOTS.Gather.Size, around) end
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
		local head = model:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			add("BothHalo", head, SPOTS.Halo.Size, CFrame.new(0, head.Size.Y / 2 + SPOTS.Halo.Up * scale, 0))
		end
	elseif stat == "Donations" then
		add("DonationsFountain", root, SPOTS.Fountain.Size, CFrame.new(0, SPOTS.Fountain.Up * scale - depth, 0))
		local head = model:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			add("DonationsRain", head, SPOTS.Rain.Size, CFrame.new(0, head.Size.Y / 2 + SPOTS.Rain.Up * scale, 0))
		end
	end

	-- Only a statue flares (its pose's peak): an avatar carries no flare.
	if isR6 then return made end
	if stat == "Both" then
		-- Burst round the body, level, a little over its feet.
		made.Flare =
			ride("BothFlare", root, SPOTS.Burst.Size * scale, CFrame.new(0, SPOTS.Burst.Up * scale - depth, 0), folder)
		return made
	end
	local hand = model:FindFirstChild(hands[1])
	if hand and hand:IsA("BasePart") then
		-- Thrown out past the hand, the way the arm points (up for the punch, ahead for the point): +Y down the arm.
		made.Flare =
			ride(`{stat}Flare`, hand, Vector3.one * scale, pastHand(hand) * CFrame.Angles(math.pi, 0, 0), folder)
	end

	return made
end

-- Repaints the aura (nil: its own colours): what it throws from now on, and its light.
function Aura.Paint(aura: TAura, paint: fxPaint.TPaint?)
	if aura.Paint == paint then return end
	aura.Paint = paint
	for _, rider in aura.Riders do
		fxPaint.Apply(rider.Box, paint)
	end
	local flare = aura.Flare
	if flare then fxPaint.Apply(flare.Box, paint) end
	local light, tune = aura.Light, aura.Tune
	if light and tune then light.Color = fxPaint.Color(tune.Color, paint) end
end

-- What one hit of the beat throws.
local function strike(aura: TAura, hit: THit)
	for _, rider in aura.Riders do
		local counts = hit.Bursts[rider.Name]
		if not counts then continue end
		local at = rider.Box.Position
		for layer, count in counts do
			local emitter = rider.Emitters[layer]
			if emitter then fxBudget.Emit(emitter, count, at) end
		end
	end
	aura.Pulse = math.max(aura.Pulse, hit.Light)
end

-- Feeds the aura `dt` seconds: the hits of its beat it passes, its rates, and its light. A box's place is read only
-- for a frame it throws something (an engine read a rider a frame, on every crowned body, otherwise).
function Aura.Feed(aura: TAura, dt: number)
	local beat = aura.Beat
	local phase = 0
	local swell = 1
	if beat then
		-- A hit At into the period is passed when (time - At) / Period steps up a whole number between frames.
		local period = beat.Period
		local before = aura.Clock
		local now = before + dt
		for _, hit in beat.Hits do
			if math.floor((now - hit.At) / period) > math.floor((before - hit.At) / period) then strike(aura, hit) end
		end
		aura.Clock = now % period
		phase = aura.Clock / period
		swell = SWELL_FROM + (SWELL_TO - SWELL_FROM) * phase * phase
	end

	for _, rider in aura.Riders do
		local grows = rider.Grows
		local owedAll = rider.Owed
		for layer, rate in rider.Rates do
			local owed = (owedAll[layer] or 0) + rate * dt * (if grows and grows[layer] then swell else 1)
			local count = math.floor(owed)
			owedAll[layer] = owed - count
			if count == 0 then continue end
			local emitter = rider.Emitters[layer]
			if emitter then fxBudget.Emit(emitter, count, rider.Box.Position) end
		end
	end

	local light, tune = aura.Light, aura.Tune
	if not light or not tune then return end
	aura.Pulse *= math.exp(-tune.Fade * dt)
	local brightness = tune.Base + tune.Swell * phase + tune.Peak * aura.Pulse
	if math.abs(brightness - aura.Lit) < LIGHT_STEP then return end
	aura.Lit = brightness
	light.Brightness = brightness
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

-- Takes the aura off: what it threw lives out its life first; its light goes at once.
function Aura.Shed(aura: TAura)
	local light = aura.Light
	if light then light:Destroy() end
	for _, rider in aura.Riders do
		task.delay(2.5, rider.Box.Destroy, rider.Box)
	end
	local flare = aura.Flare
	if flare then task.delay(2.5, flare.Box.Destroy, flare.Box) end
end

return Aura
