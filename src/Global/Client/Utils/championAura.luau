-- The aura a champion wears, each in its own style (Assets/effects/leaderboards: MOST KILLS's rage, HIGHEST
-- WAVE's tide, #1 ON BOTH's ascension and the #1 donor's money rain), worn as a Lich wears its own (VFX.md 67): the kit's emitters in boxes
-- welded to the body's chest, hands, head and root, fed by its owner each frame it is to show (a statue while a player
-- is near, a crowned player: LeaderboardController, EquipmentWearController), and a flare thrown at a statue's loop's
-- peak (Pose.Cue): from the hand, or round the body for #1 ON BOTH. Any aura can be repainted, so they differ by shape,
-- motion and beat, never only by colour (VFX.md 77): each throws its own bursts on its own beat (BEATS) and a light on
-- its chest pulses with them. Worn on an R15 statue at rest or an R6 avatar in any pose. The kit is
-- ReplicatedStorage.Effects.LeaderboardFx, a place instance; until it is in the place nothing is worn.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local fxPaint = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxPaint)

local Aura = {}

-- Particles a second each layer, by template; a layer only a beat throws is not here (BEATS). The flare's counts once.
local RATES: { [string]: { [string]: number } } = table.freeze({
	KillsAura = { Crackle = 44 },
	KillsCore = { Haze = 3.7 },
	KillsHand = { Glow = 6, Crackle = 14 },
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
	KillsFlare = { Core = 1, Bars = 9, Pixels = 24, Crackle = 10, Ring = 1 },
	WaveFlare = { Core = 1, Rings = 4, Drops = 16, Spray = 12, Bubbles = 6 },
	BothFlare = { Core = 1, Ring = 1, Seal = 1, Bars = 14, Pixels = 26, Column = 16, Stars = 14 },
	DonationsFlare = { Core = 1, Notes = 16, Coins = 14, Glints = 10 },
})

-- MOST KILLS' voxels: the places round the head and shoulders each hangs at, its way out of the chest and how many
-- studs off it, its size, and whether it is one of the deep ones. Spread evenly over the shell, any first few of them
-- too (a lower graphics tier's), so the crown is never bunched on one side; turned SITE_TURN about the body a beat, so
-- no two beats are alike. LEAST_SITES of them for a body past SITES_FAR studs from the camera's focus, or with the
-- particle budget spent.
type TSite = { Way: Vector3, Out: number, Size: number, IsDeep: boolean }
local SITES: { TSite } = table.freeze({
	{ Way = Vector3.new(0.35, 0.57, -0.74), Out = 3.7, Size = 1.1, IsDeep = false },
	{ Way = Vector3.new(-0.74, -0.02, 0.68), Out = 3.3, Size = 0.85, IsDeep = false },
	{ Way = Vector3.new(0.6, 0.11, 0.79), Out = 4, Size = 1.15, IsDeep = true },
	{ Way = Vector3.new(-0.62, 0.7, -0.36), Out = 3.5, Size = 1, IsDeep = false },
	{ Way = Vector3.new(1, -0.09, 0), Out = 3.7, Size = 0.9, IsDeep = false },
	{ Way = Vector3.new(-0.32, 0.83, 0.45), Out = 3.3, Size = 0.8, IsDeep = true },
	{ Way = Vector3.new(0.63, 0.77, -0.14), Out = 4, Size = 0.85, IsDeep = false },
	{ Way = Vector3.new(-0.97, 0.18, -0.17), Out = 3.5, Size = 1.15, IsDeep = false },
	{ Way = Vector3.new(0.23, 0.63, 0.74), Out = 3.7, Size = 1.05, IsDeep = true },
	{ Way = Vector3.new(0.09, 0.04, -1), Out = 3.3, Size = 1, IsDeep = false },
	{ Way = Vector3.new(0.82, 0.24, -0.52), Out = 4, Size = 1.1, IsDeep = false },
	{ Way = Vector3.new(-0.25, 0.31, 0.92), Out = 3.5, Size = 0.9, IsDeep = true },
	{ Way = Vector3.new(-0.43, 0.37, -0.82), Out = 3.7, Size = 0.8, IsDeep = false },
	{ Way = Vector3.new(-0.06, 0.9, -0.44), Out = 3.3, Size = 1, IsDeep = false },
	{ Way = Vector3.new(0.84, 0.44, 0.31), Out = 4, Size = 0.95, IsDeep = true },
})
local SITE_TURN = math.rad(137.5)
-- How far of the way out they are born (the generator's OUT_FROM): at the body's edge, so they are seen with the flash.
local SITE_FROM = 0.6
local LEAST_SITES = 8
local SITES_FAR = 60
-- The corners of the shock's square its embers are kicked up at, the first two across from each other, how far out of
-- the feet's box they are and how far they lean out.
local CORNERS =
	table.freeze({ Vector3.new(1, 0, 1), Vector3.new(-1, 0, -1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, 1) })
local KICK_OUT = 0.85
local KICK_LEAN = 0.25
-- They are thrown a third at a time, this one first: the smallest, as the frame it goes in also turns them all.
local FIRST_THIRD = 2
-- How they come back, as a spring drawn and let go: over the last WIND_OUT + WIND_IN seconds of its life each is drawn
-- WIND_FAR of its way further out, slowing to a stop, then snapped in, faster and faster, to WIND_HEART of its way, and
-- is gone. They go up to WIND_LATE apart, so the ring never moves as one plate. Not looked at before WIND_FROM into the
-- beat.
local WIND_OUT, WIND_IN, WIND_LATE = 0.15, 0.24, 0.05
local WIND_FAR, WIND_HEART = 0.2, 0.08
local WIND_ALL = WIND_OUT + WIND_IN
local WIND_FROM = 0.5
-- Its holder is put back this long after it is gone, for the next throw.
local PARK_AFTER = 0.04
-- When a voxel that is back in its place was thrown (THung.Thrown).
local NOT_OUT = math.huge

-- What each aura does on its beat, every Period seconds: at each hit, At seconds into the period (in order), the counts
-- each template's layers throw, and the light's pulse (1 its Peak). MOST KILLS beats as a heart (a thump and a lighter
-- one after it), its voxels thrown out to their SITES by the first and snapped back in before the next, HIGHEST WAVE
-- comes in sets of three swells, #1 ON BOTH draws its light in faster and faster (its Swell layers' rates grow through
-- the period from SWELL_FROM to SWELL_TO of their own) and lets it all go at once, and the money aura rings a till
-- (cha: a fountain of coins, a coin flipped up behind the body, notes flung out; ching: the gold glints all at once).
type THit = {
	At: number,
	Light: number,
	Bursts: { [string]: { [string]: number } },
	-- The voxels it throws: every third of SITES from Third on.
	Third: number?,
	-- Left out for a body whose voxels are thinned (far off, or the particle budget spent).
	IsNear: boolean?,
}
type TBeat = {
	Period: number,
	Hits: { THit },
	Swell: { [string]: { [string]: boolean } }?,
	-- Its rated layers are fed this often (seconds), not each frame, where nobody sees the difference.
	Every: number?,
}
local BEATS: { [string]: TBeat } = {
	Kills = {
		Period = 1.15,
		Every = 1 / 21,
		Hits = {
			{
				At = 0,
				Light = 1,
				Bursts = {
					KillsAura = { Lash = 16, DeepLash = 4 },
					KillsCore = { Heart = 1 },
					KillsFeet = { Shock = 2 },
				},
			},
			-- With the flash, a third of them a frame: the beat is never empty, and never one frame's work.
			{ At = 0.01, Light = 0, Third = FIRST_THIRD, Bursts = {} },
			{ At = 0.027, Light = 0, Third = 1, Bursts = {} },
			{ At = 0.044, Light = 0, Third = 3, Bursts = {} },
			{
				At = 0.061,
				Light = 0,
				IsNear = true,
				Bursts = { KillsFeet = { Kick1 = 2, Kick2 = 2, Kick3 = 2, Kick4 = 2 } },
			},
			{ At = 0.2, Light = 0.55, Bursts = { KillsAura = { Lash = 8 }, KillsCore = { Heart = 1 } } },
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
-- What marks the floor is thrown only where there is one: up to FLOOR_REACH studs under the feet (a statue hovers over
-- its plinth), looked for on the beat, its box laid on it when that moved FLOOR_STEP.
local FLOOR_REACH = 0.9
local FLOOR_STEP = 0.03
-- A statue's plinth is 5 studs across: MOST KILLS' shock and its embers are this much closer in on it, or they hang
-- over the edge.
local ON_PLINTH = 0.62
-- The parts a hand's box rides, right then left: an R6 arm's far end is its hand.
local HANDS = table.freeze({ "RightHand", "LeftHand" })
local R6_HANDS = table.freeze({ "Right Arm", "Left Arm" })

-- Grows: its layers whose rate swells through the beat (TBeat.Swell), nil for none.
type TRider = {
	Name: string,
	Box: BasePart,
	Weld: Weld,
	Emitters: { [string]: ParticleEmitter },
	Owed: { [string]: number },
	Rates: { [string]: number },
	Grows: { [string]: boolean }?,
}
-- Paint: its colours as its wearer painted it (auraPaint, the COLORS pass), nil for its own. Beat and Tune: its BEATS
-- and LIGHTS, nil for none. Clock: seconds into its beat (it starts at a random point of its period, so two champions
-- side by side never beat together). Depth, Scale: how far its root stands over its feet, its size. Ground: its layers
-- on the floor. Hung: MOST KILLS' voxels. Pulse: the light's last hit, fading; Lit: its brightness as last written.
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
	-- Seconds since its rated layers were last fed (TBeat.Every).
	Unfed: number,
	Depth: number,
	Scale: number,
	Ground: TGround?,
	Hung: THung?,
}
-- What an aura throws off the floor: from which box, the root it hangs from, what looks for the floor under it, where
-- the box was last laid (from the root), and whether there was a floor at the last beat.
type TGround = { Rider: TRider, Root: BasePart, Params: RaycastParams, At: number, IsThere: boolean }
-- MOST KILLS' voxels, by SITES: what throws each (Out), the attachment it rides, its whole way out of the chest, how
-- long after its throw it starts back, and when that throw was (Clock seconds, or NOT_OUT). The weld they all turn on,
-- how it rests and the turn of this beat; how many of them it threw, and whether any is still out.
type THung = {
	Out: { ParticleEmitter },
	Holders: { Attachment },
	Ways: { Vector3 },
	Waits: { number },
	Thrown: { number },
	Weld: Weld,
	Rest: CFrame,
	Turn: number,
	Count: number,
	IsOut: boolean,
}

local random = Random.new()

local function template(name: string): Instance?
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local kit = effects and effects:FindFirstChild("LeaderboardFx")
	return kit and kit:FindFirstChild(name)
end

-- `size` with every width in it `share` as wide.
local function sized(size: NumberSequence, share: number): NumberSequence
	local keys = table.clone(size.Keypoints)
	for index, key in keys do
		keys[index] = NumberSequenceKeypoint.new(key.Time, key.Value * share, key.Envelope * share)
	end
	return NumberSequence.new(keys)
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
		Weld = weld,
		Emitters = emitters,
		Owed = {},
		Rates = RATES[name] or NO_RATES,
		Grows = nil,
	}
	return rider
end

-- How many of SITES this graphics tier shows.
local function siteCount(): number
	return math.clamp(math.round(#SITES * fxBudget.Share()), LEAST_SITES, #SITES)
end

-- `rider`'s emitters are the patterns of MOST KILLS' voxels: one of them at every site the tier shows, at a body
-- `scale` times its own size.
local function hangSites(rider: TRider, scale: number): THung
	local patterns = rider.Emitters
	local hung: THung = {
		Out = {},
		Holders = {},
		Ways = {},
		Waits = {},
		Thrown = {},
		Weld = rider.Weld,
		Rest = rider.Weld.C0,
		Turn = random:NextNumber(0, 2 * math.pi),
		Count = 0,
		IsOut = false,
	}
	for index = 1, siteCount() do
		local site = SITES[index]
		local pattern = patterns[if site.IsDeep then "OutDeep" else "Out"]
		if not pattern then break end
		local way = site.Way.Unit
		local side = if math.abs(way.Y) < 0.95 then Vector3.yAxis else Vector3.xAxis
		local reach = way * site.Out * scale
		local holder = Instance.new("Attachment")
		holder.CFrame = CFrame.fromMatrix(reach * SITE_FROM, way:Cross(side).Unit, way)
		local emitter = pattern:Clone()
		-- Golden steps through LATE, so neighbours never go together.
		local life = emitter.Lifetime.Min + index * 0.618 % 1 * WIND_LATE
		emitter.Lifetime = NumberRange.new(life)
		emitter.Size = sized(emitter.Size, site.Size)
		emitter.Speed = NumberRange.new(emitter.Speed.Min * site.Out * scale)
		emitter.Parent = holder
		holder.Parent = rider.Box
		hung.Out[index], hung.Holders[index], hung.Ways[index] = emitter, holder, reach
		hung.Waits[index], hung.Thrown[index] = life - WIND_ALL, NOT_OUT
	end
	for _, pattern in patterns do
		pattern:Destroy()
	end
	table.clear(patterns)
	return hung
end

-- `feet`'s Kick is the pattern of the embers MOST KILLS' beat kicks up off the floor: one at each corner of the shock's
-- square as it opens, `out` studs off the middle each way, leaning out; on the lowest graphics tier at two corners
-- across from each other.
local function kickCorners(feet: TRider, out: number)
	local pattern = feet.Emitters.Kick
	if not pattern then return end
	(feet.Emitters :: { [string]: ParticleEmitter? }).Kick = nil
	for index = 1, if siteCount() > LEAST_SITES then 4 else 2 do
		local way = CORNERS[index]
		local up = Vector3.new(way.X * KICK_LEAN, 1, way.Z * KICK_LEAN).Unit
		local corner = Instance.new("Attachment")
		corner.CFrame = CFrame.fromMatrix(way * out * KICK_OUT, up:Cross(Vector3.zAxis).Unit, up)
		local emitter = pattern:Clone()
		emitter.Parent = corner
		corner.Parent = feet.Box
		feet.Emitters[`Kick{index}`] = emitter
	end
	pattern:Destroy()
end

-- MOST KILLS' floor: its shock opened from between the feet, not from anywhere in their box, and its embers kicked up
-- at the shock's corners. `size` is the box's, `at` how far it hangs under `root`.
local function killsGround(
	feet: TRider,
	root: BasePart,
	model: Model,
	size: Vector3,
	at: number,
	isStatue: boolean
): TGround
	local shock = feet.Emitters.Shock
	if shock then
		local middle = Instance.new("Attachment")
		middle.Parent = feet.Box
		if isStatue then shock.Size = sized(shock.Size, ON_PLINTH) end
		shock.Parent = middle
	end
	kickCorners(feet, size.X / 2)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { model }
	params.RespectCanCollide = true
	return { Rider = feet, Root = root, Params = params, At = at, IsThere = false }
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
		Unfed = 0,
		Depth = 0,
		Scale = scale,
		Ground = nil,
		Hung = nil,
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
		if stat == "Kills" then
			local burst = add("KillsBurst", chest, SPOTS.Core.Size, around)
			if burst then made.Hung = hangSites(burst, scale) end
		end
	end
	local depth = if isR6 then R6_DEPTH * scale else depthOf(model, root)
	made.Depth = depth
	-- MOST KILLS' embers are kicked up on a statue's plinth, never past its edge.
	local across = if stat == "Kills" and not isR6 then SPOTS.Feet.Size * ON_PLINTH else SPOTS.Feet.Size
	local floorAt = SPOTS.Feet.Up * scale - depth
	local feet = add(`{stat}Feet`, root, across, CFrame.new(0, floorAt, 0))
	if feet and stat == "Kills" then made.Ground = killsGround(feet, root, model, across * scale, floorAt, not isR6) end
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

-- Lays the aura's floor box on the floor under the body; false when there is none (the body is in the air). A body
-- stood up by a screen or a statue is held where it is, whatever is under it, so its floor is always there.
local function layOnFloor(aura: TAura, ground: TGround): boolean
	local root = ground.Root
	local reach = aura.Depth + FLOOR_REACH * aura.Scale
	local hit = Workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), ground.Params)
	if not hit then return root.Anchored end
	local at = SPOTS.Feet.Up * aura.Scale - hit.Distance
	if math.abs(at - ground.At) < FLOOR_STEP then return true end
	ground.At = at
	ground.Rider.Weld.C0 = CFrame.new(0, at, 0)
	return true
end

-- How many of SITES a body at `at` shows: none out of view, the fewest far off or with no room for more, else the
-- tier's.
local function sitesAt(at: Vector3): number
	if not fxBudget.IsDrawn(at) then return 0 end
	local camera = Workspace.CurrentCamera
	if camera and (camera.Focus.Position - at).Magnitude > SITES_FAR then return LEAST_SITES end
	if not fxBudget.HasRoom(#SITES) then return LEAST_SITES end
	return siteCount()
end

-- MOST KILLS' voxels thrown out to their sites, every third of them from `third` on, `now` into the beat.
local function throwSites(hung: THung, third: number, now: number)
	local at = (hung.Weld.Part1 :: BasePart).Position
	if third == FIRST_THIRD then
		-- Everything thrown the beat before is gone, so nothing is seen to turn.
		hung.Turn = (hung.Turn + SITE_TURN) % (2 * math.pi)
		hung.Weld.C0 = hung.Rest * CFrame.Angles(0, hung.Turn, 0)
		hung.Count = sitesAt(at)
	end
	if hung.Count == 0 then return end

	hung.IsOut = true
	for index = third, math.min(hung.Count, #hung.Out), 3 do
		-- Already back in its place, unless the aura was not fed as it came in.
		if hung.Thrown[index] ~= NOT_OUT then hung.Holders[index].Position = hung.Ways[index] * SITE_FROM end
		hung.Thrown[index] = now
		fxBudget.Emit(hung.Out[index], 1, at)
	end
end

-- Draws the hanging voxels out and snaps them in, `now` into the beat: each rides its holder rigidly.
local function windSites(hung: THung, now: number)
	local holders, ways, waits, thrown = hung.Holders, hung.Ways, hung.Waits, hung.Thrown
	local isOut = false
	for index = 1, math.min(hung.Count, #holders) do
		local since = now - thrown[index] - waits[index]
		if since <= 0 then
			if thrown[index] ~= NOT_OUT then isOut = true end
			continue
		end
		local far = 1
		if since < WIND_OUT then
			local x = since / WIND_OUT
			far += WIND_FAR * x * x * (3 - 2 * x)
		elseif since < WIND_ALL then
			local x = (since - WIND_OUT) / WIND_IN
			far += WIND_FAR - (1 + WIND_FAR - WIND_HEART) * x * x
		elseif since < WIND_ALL + PARK_AFTER then
			isOut = true
			continue
		else
			thrown[index] = NOT_OUT
		end
		isOut = true
		-- It hangs 1 - SITE_FROM of its way past its holder.
		holders[index].Position = ways[index] * (far + SITE_FROM - 1)
	end
	hung.IsOut = isOut
end

-- What one hit of the beat throws.
local function strike(aura: TAura, hit: THit, now: number)
	local hung = aura.Hung
	if hung and hit.Third then throwSites(hung, hit.Third, now) end
	if hit.IsNear and hung and hung.Count < math.min(siteCount(), #hung.Out) then return end
	local ground = aura.Ground
	for _, rider in aura.Riders do
		local counts = hit.Bursts[rider.Name]
		if not counts then continue end
		if ground and ground.Rider == rider then
			-- Looked for once a beat, as it starts.
			if hit.At == 0 then ground.IsThere = layOnFloor(aura, ground) end
			if not ground.IsThere then continue end
		end
		local at = rider.Box.Position
		for layer, count in counts do
			local emitter = rider.Emitters[layer]
			if emitter then fxBudget.Emit(emitter, count, at) end
		end
	end
	aura.Pulse = math.max(aura.Pulse, hit.Light)
end

-- What the aura's rated layers owe for `dt` seconds, its swelling ones at `swell` of their rate.
local function feedLayers(aura: TAura, dt: number, swell: number)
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
end

-- Feeds the aura `dt` seconds: the hits of its beat it passes, its rates, and its light. A box's place is read only
-- for a frame it throws something (an engine read a rider a frame, on every crowned body, otherwise).
function Aura.Feed(aura: TAura, dt: number)
	local beat = aura.Beat
	local phase = 0
	local swell = 1
	if beat then
		-- A hit is passed on the frame that reaches its At, in this period or (past its end) the next.
		local period = beat.Period
		local before = aura.Clock
		local now = before + dt
		local wrapped = now - period
		for _, hit in beat.Hits do
			local at = hit.At
			-- They are in order: none past this one has come.
			if at > now then break end
			if before < at or at <= wrapped then strike(aura, hit, now % period) end
		end
		aura.Clock = now % period
		local hung = aura.Hung
		if hung and hung.IsOut and aura.Clock > WIND_FROM then windSites(hung, aura.Clock) end
		phase = aura.Clock / period
		swell = SWELL_FROM + (SWELL_TO - SWELL_FROM) * phase * phase
	end

	local unfed = aura.Unfed + dt
	local isFed = not beat or not beat.Every or unfed >= beat.Every
	aura.Unfed = if isFed then 0 else unfed
	if isFed then feedLayers(aura, unfed, swell) end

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
