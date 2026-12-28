-- The meteors coming down all over the planet in the tutorial's fall, seen from space: each the meteor event's own violet
-- rock (ReplicatedStorage.Models.Events.Meteor), falling from its own side of the sky onto its place (Planet.Impacts)
-- as the crystals' light starts there. A tail of light tapers behind it, dark at its edge; where it hits, a flash, the
-- house's square ring and its echo, and pixels, at a planet's size.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Planet = require(script.Parent.Planet)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local voxels = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.voxels)

local Rain = {}

-- The house sprites (VFX.md 30).
local Sprites = table.freeze({
	SOFT = "rbxassetid://131076345923453",
	BLOCK = "rbxassetid://89149759592651",
	FATFRAME = "rbxassetid://75984748419851",
})
local Tune = table.freeze({
	-- Rocks made between two pauses, each with three tails: some 2 ms on a phone.
	ROCKS_A_TURN = 3,
	-- Each rock's size (times the model's) and how far out it starts, how long its tail is, its fall's seconds (times
	-- the rain's) and its tumble (radians a second).
	SIZE_MIN = 5,
	SIZE_MAX = 9,
	FAR_MIN = 900,
	FAR_MAX = 1500,
	LONG_MIN = 170,
	LONG_MAX = 300,
	SECONDS_MIN = 0.85,
	SECONDS_MAX = 1.2,
	SPIN_MIN = 2,
	SPIN_MAX = 5,
	-- Its tail grows out behind it over this share of its fall, and runs on into the ground after it this long.
	TAIL_GROW = 6,
	TAIL_LAG = 0.3,
	-- Bursts kept, each taken in turn: an emitter moved and fired twice in one frame draws one of the bursts.
	BURSTS = 14,
	PIXELS = 16,
	SEED = 61,
})
-- The tail's layers: a wide dark edge, the hot middle, a white core.
local TAILS = table.freeze({
	table.freeze({
		Wide = 1.9,
		Long = 1,
		Lift = 0,
		Clear = 0.25,
		Emission = 0.1,
		Color = ColorSequence.new(Color3.fromRGB(170, 50, 110), Color3.fromRGB(58, 18, 120)),
	}),
	table.freeze({
		Wide = 1.25,
		Long = 0.8,
		Lift = 2,
		Clear = 0.05,
		Emission = 0.7,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 190, 110)),
			ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 96, 130)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 60, 255)),
		}),
	}),
	table.freeze({
		Wide = 0.6,
		Long = 0.5,
		Lift = 4,
		Clear = 0,
		Emission = 1,
		Color = ColorSequence.new(Color3.fromRGB(255, 255, 240), Color3.fromRGB(255, 170, 120)),
	}),
})
local AWAY = CFrame.new(0, -1e5, 0)

type TTail = { Beam: Beam, Head: Attachment, Back: Attachment, Long: number }
type TRock = {
	Impact: Planet.TImpact,
	Part: BasePart,
	Offset: CFrame,
	Tails: { TTail },
	Way: Vector3,
	Far: number,
	Long: number,
	Size: number,
	Seconds: number,
	Spin: number,
	Lag: number,
	IsDown: boolean,
	IsSeen: boolean,
}
type TBurst = {
	Part: BasePart,
	Flash: ParticleEmitter,
	Ring: ParticleEmitter,
	Echo: ParticleEmitter,
	Pixels: ParticleEmitter,
}
export type TRain = { Folder: Folder, Rocks: { TRock }, Bursts: { TBurst }, Next: number, Clock: number }

local function grow(from: number, to: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, from),
		NumberSequenceKeypoint.new(0.3, from + (to - from) * 0.7),
		NumberSequenceKeypoint.new(1, to),
	})
end

local function fade(from: number, to: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.12, from),
		NumberSequenceKeypoint.new(0.6, (from + to) / 2),
		NumberSequenceKeypoint.new(1, 1),
	})
end

local function emitter(parent: Instance, texture: string, props: { [string]: any }): ParticleEmitter
	local made = Instance.new("ParticleEmitter")
	made.Texture = texture
	made.Rate = 0
	made.Enabled = false
	made.LightInfluence = 0
	made.Rotation = NumberRange.new(0)
	for name, value in props do
		(made :: any)[name] = value
	end
	if texture == Sprites.BLOCK then voxels.Dress(made) end
	made.Parent = parent
	return made
end

local function holder(folder: Instance): Part
	local part = Instance.new("Part")
	part.Size = Vector3.one
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CFrame = AWAY
	part.Parent = folder
	return part
end

local function burst(folder: Instance): TBurst
	local part = holder(folder)
	-- A ring lying on the planet's ground: flat to its burst's up, barely moving.
	local function flat(props: { [string]: any }): { [string]: any }
		props.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		props.EmissionDirection = Enum.NormalId.Top
		props.Speed = NumberRange.new(0.02)
		return props
	end
	return {
		Part = part,
		Flash = emitter(part, Sprites.SOFT, {
			Lifetime = NumberRange.new(0.32, 0.4),
			Speed = NumberRange.new(0),
			Size = grow(120, 30),
			Transparency = fade(0, 0.5),
			Color = ColorSequence.new(Color3.fromRGB(255, 236, 255)),
			LightEmission = 1,
			ZOffset = 30,
		}),
		Ring = emitter(
			part,
			Sprites.FATFRAME,
			flat({
				Lifetime = NumberRange.new(0.6, 0.7),
				Size = grow(20, 190),
				Transparency = fade(0, 0.55),
				Color = ColorSequence.new(Color3.fromRGB(255, 210, 255), Color3.fromRGB(150, 60, 255)),
				LightEmission = 0.8,
				ZOffset = 24,
			})
		),
		Echo = emitter(
			part,
			Sprites.FATFRAME,
			flat({
				Lifetime = NumberRange.new(0.8, 0.9),
				Size = grow(10, 120),
				Transparency = fade(0.1, 0.6),
				Color = ColorSequence.new(Color3.fromRGB(120, 40, 220)),
				ZOffset = 20,
			})
		),
		Pixels = emitter(part, Sprites.BLOCK, {
			Lifetime = NumberRange.new(0.5, 1),
			Speed = NumberRange.new(60, 190),
			SpreadAngle = Vector2.new(60, 60),
			EmissionDirection = Enum.NormalId.Top,
			Drag = 2.2,
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 11),
				NumberSequenceKeypoint.new(0.6, 7),
				NumberSequenceKeypoint.new(1, 0),
			}),
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 244, 255)),
				ColorSequenceKeypoint.new(0.3, Color3.fromRGB(255, 130, 220)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(96, 30, 190)),
			}),
			LightEmission = 0.6,
			ZOffset = 26,
		}),
	}
end

local function attachment(): Attachment
	local made = Instance.new("Attachment")
	made.Parent = Workspace.Terrain
	return made
end

-- The rain over `planet`, its rocks `seconds` in the air (times their own); nil with no meteor model in the place.
-- `pause` is called between a few of its pieces (made at once, they held the drop's first frame).
function Rain.New(parent: Instance, planet: Planet.TPlanet, seconds: number, pause: () -> ()): TRain?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local events = if models then models:FindFirstChild("Events") else nil
	local meteor = if events then events:FindFirstChild("Meteor") else nil
	local colourway = if meteor then meteor:FindFirstChild("violet") else nil
	local source = if colourway then colourway:FindFirstChildWhichIsA("BasePart") else nil
	if not source then return nil end

	local folder = Instance.new("Folder")
	folder.Name = "Rain"
	folder.Parent = parent
	local rng = Random.new(Tune.SEED)
	local rocks: { TRock } = {}
	for i, impact in Planet.Impacts(planet) do
		-- The dig's came down long before.
		if i == 1 then continue end
		local size = rng:NextNumber(Tune.SIZE_MIN, Tune.SIZE_MAX)
		-- The middle alone reads at this distance.
		local part = source:Clone()
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CastShadow = false
		part.Size = source.Size * size
		part.CFrame = AWAY
		part.Parent = folder
		local joint = source:FindFirstChildWhichIsA("Attachment")
		-- Its own way down: from over it to nearly along the ground, from any side.
		local side = impact.Out:Cross(rng:NextUnitVector()).Unit
		local way = (impact.Out * rng:NextNumber(0.45, 1.1) + side * rng:NextNumber(0.2, 1)).Unit
		local tails: { TTail } = {}
		for k, tail in TAILS do
			local head, back = attachment(), attachment()
			local beam = Instance.new("Beam")
			beam.Attachment0, beam.Attachment1 = head, back
			beam.Width0, beam.Width1 = tail.Wide * size * 2.4, 0
			beam.Color = tail.Color
			beam.LightEmission, beam.LightInfluence = tail.Emission, 0
			beam.FaceCamera = true
			beam.Segments = 1
			beam.ZOffset = tail.Lift
			beam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, tail.Clear),
				NumberSequenceKeypoint.new(0.5, tail.Clear + 0.1),
				NumberSequenceKeypoint.new(1, 1),
			})
			beam.Enabled = false
			beam.Parent = folder
			tails[k] = { Beam = beam, Head = head, Back = back, Long = tail.Long }
		end
		table.insert(rocks, {
			Impact = impact,
			Part = part,
			Offset = CFrame.new((if joint then joint.Position else Vector3.zero) * size),
			Tails = tails,
			Way = way,
			Far = rng:NextNumber(Tune.FAR_MIN, Tune.FAR_MAX),
			Long = rng:NextNumber(Tune.LONG_MIN, Tune.LONG_MAX),
			Size = size,
			Seconds = seconds * rng:NextNumber(Tune.SECONDS_MIN, Tune.SECONDS_MAX),
			Spin = rng:NextNumber(Tune.SPIN_MIN, Tune.SPIN_MAX),
			Lag = 0,
			IsDown = false,
			IsSeen = false,
		})
		if #rocks % Tune.ROCKS_A_TURN == 0 then pause() end
	end
	local bursts = table.create(Tune.BURSTS)
	for i = 1, Tune.BURSTS do
		bursts[i] = burst(folder)
		pause()
	end
	return { Folder = folder, Rocks = rocks, Bursts = bursts, Next = 1, Clock = 0 }
end

-- A frame with the spread at `share`, running out at `rate` a second: each rock lands as its own share comes. `focus`
-- is where the bursts count as drawn for the budget (they are scenery far off, VFX.md 67). `onHit` hears each landing,
-- `onSight` each rock as it comes into sight (its size, where it lands and the seconds it has left).
function Rain.Step(
	rain: TRain,
	dt: number,
	share: number,
	rate: number,
	focus: Vector3,
	onHit: ((size: number, at: Vector3) -> ())?,
	onSight: ((size: number, at: Vector3, left: number) -> ())?
)
	rain.Clock += dt
	for _, rock in rain.Rocks do
		if rock.IsDown then
			-- Its tail runs on into the ground after it.
			if rock.Lag >= 1 then continue end
			rock.Lag = math.min(1, rock.Lag + dt / Tune.TAIL_LAG)
			for _, tail in rock.Tails do
				tail.Back.WorldPosition = rock.Impact.At + rock.Way * rock.Long * tail.Long * (1 - rock.Lag)
				if rock.Lag >= 1 then tail.Beam.Enabled = false end
			end
			continue
		end
		local left = (rock.Impact.When - share) / rate
		if left > rock.Seconds then continue end
		if left <= 0 then
			rock.IsDown = true
			rock.Part.CFrame = AWAY
			-- Landed before the fall got here: nothing to see.
			if not rock.IsSeen then
				rock.Lag = 1
				continue
			end
			local made = rain.Bursts[rain.Next]
			rain.Next = rain.Next % #rain.Bursts + 1
			local out = rock.Impact.Out
			made.Part.CFrame = CFrame.lookAt(rock.Impact.At + out * 8, rock.Impact.At + out * 9)
				* CFrame.Angles(-math.pi / 2, 0, 0)
			fxBudget.Emit(made.Flash, 1, focus)
			fxBudget.Emit(made.Ring, 1, focus)
			fxBudget.Emit(made.Echo, 1, focus)
			fxBudget.Emit(made.Pixels, Tune.PIXELS, focus)
			if onHit then onHit(rock.Size, rock.Impact.At) end
			continue
		end
		if not rock.IsSeen and onSight then onSight(rock.Size, rock.Impact.At, left) end
		rock.IsSeen = true
		local u = left / rock.Seconds
		local at = rock.Impact.At + rock.Way * rock.Far * u
		local turn = rain.Clock * rock.Spin
		rock.Part.CFrame = CFrame.new(at) * CFrame.Angles(turn, turn * 0.7, 0) * rock.Offset
		local grown = math.min(1, (1 - u) * Tune.TAIL_GROW)
		for _, tail in rock.Tails do
			tail.Beam.Enabled = true
			tail.Head.WorldPosition = at - rock.Way * rock.Size
			tail.Back.WorldPosition = at + rock.Way * rock.Long * tail.Long * grown
		end
	end
end

function Rain.Destroy(rain: TRain)
	for _, rock in rain.Rocks do
		for _, tail in rock.Tails do
			tail.Head:Destroy()
			tail.Back:Destroy()
		end
	end
	rain.Folder:Destroy()
end

return Rain
