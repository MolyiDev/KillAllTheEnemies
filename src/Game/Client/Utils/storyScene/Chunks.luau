-- The loose pieces of a story scene that no emitter can throw: plain parts on ways of their own (stones of the floor, what
-- pushes from inside her shell), the fire that rides her chest, grains drawn in to her, and what glitters on her torn web.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local Body = require(script.Parent.Body)
local Piece = require(script.Parent.Piece)
local Track = require(script.Parent.Track)
local Types = require(script.Parent.Types)

local Chunks = {}

local PARK = Piece.PARK
local UP = Vector3.yAxis

local Tune = table.freeze({
	-- The numbers of a pulled grain's key: from, to, from when, till when, how big, how high it hops.
	PULL_FIELDS = 10,
	-- How fast one turns as it goes (radians, the whole way).
	PULL_TURN = 9,
	-- A shred is this thick.
	SHRED = 0.12,
	-- A glitter is lit this share of its beat, which takes this long.
	GLITTER_LIT = 0.39,
	GLITTER_BEAT = NumberRange.new(0.62, 1.4),
	-- Below High one in so many of the pulled and the glittering is drawn.
	FEWER = table.freeze({ 3, 2, 1 }),
	-- The rock a stone is of is looked for this far from the stage's floor.
	ROOF_REACH = 90,
})

type TChunk = {
	Data: Types.TChunk,
	Part: Part,
	Way: Track.TTrack?,
	Ride: (() -> CFrame)?,
	IsOut: boolean,
	IsStill: boolean,
}
type TGrain = {
	Part: Part,
	From: Vector3,
	To: Vector3,
	At: number,
	Till: number,
	Hop: number,
	Turn: number,
	IsOut: boolean,
}
type TPull = { Data: Types.TPull, Grains: { TGrain } }
type TSpot = { Part: Part, Place: CFrame, At: number, Beat: number, Phase: number, IsOut: boolean }
export type TChunks = {
	Chunks: { TChunk },
	Pulls: { TPull },
	Spots: { TSpot },
	Stage: CFrame,
	MoveParts: { BasePart },
	MoveFrames: { CFrame },
}

local random = Random.new()

local function newPull(data: Types.TPull, fewer: number, holder: Folder): TPull
	local rows = Track.Read(data.Grains)
	local values, long = rows.Values, data.Long
	local grains = {}
	for i = 1, rows.N, fewer do
		local a = (i - 1) * Tune.PULL_FIELDS
		local size = values[a + 9]
		local part =
			Piece.New("Pulled", if long then Vector3.new(Tune.SHRED, Tune.SHRED, long) else Vector3.one * size, holder)
		part.Material = if data.IsLit then Enum.Material.Neon else Enum.Material.Plastic
		part.Color = data.Color
		table.insert(grains, {
			Part = part,
			From = Vector3.new(values[a + 1], values[a + 2], values[a + 3]),
			To = Vector3.new(values[a + 4], values[a + 5], values[a + 6]),
			At = values[a + 7],
			Till = values[a + 8],
			Hop = values[a + 10],
			Turn = random:NextNumber(-Tune.PULL_TURN, Tune.PULL_TURN),
			IsOut = false,
		})
	end
	return { Data = data, Grains = grains }
end

function Chunks.New(data: Types.TScene, holder: Folder, pace: () -> ()): TChunks
	local chunks: TChunks = {
		Chunks = {},
		Pulls = {},
		Spots = {},
		Stage = CFrame.identity,
		MoveParts = {},
		MoveFrames = {},
	}
	local tier = GraphicsQualityController.Tier()
	local isHigh = tier == GraphicsQualityController.HIGH
	local fewer = Tune.FEWER[tier]
	for i, one in data.Chunks or {} do
		if one.IsSpare and not isHigh then continue end
		local part = Piece.New("Chunk", one.Size, holder)
		part.Material = if one.IsLit then Enum.Material.Neon else Enum.Material.Plastic
		if one.Color then part.Color = one.Color end
		part.CastShadow = isHigh and one.HasShadow == true
		table.insert(chunks.Chunks, {
			Data = one,
			Part = part,
			Way = if one.Way then Track.Read(one.Way) else nil,
			Ride = nil,
			IsOut = false,
			IsStill = false,
		})
		if i % 8 == 0 then pace() end
	end
	for _, one in data.Pulls or {} do
		table.insert(chunks.Pulls, newPull(one, fewer, holder))
		pace()
	end
	for _, one in data.Glitter or {} do
		local rows = Track.Read(one.Spots)
		local values = rows.Values
		for i = 1, rows.N, fewer do
			local a = (i - 1) * 5
			local part = Piece.New("Glitter", Vector3.one * values[a + 5], holder)
			part.Material, part.Color = Enum.Material.Neon, one.Color
			table.insert(chunks.Spots, {
				Part = part,
				Place = CFrame.new(values[a + 1], values[a + 2], values[a + 3])
					* CFrame.Angles(math.rad(45), math.rad(45), 0),
				At = values[a + 4],
				Beat = random:NextNumber(Tune.GLITTER_BEAT.Min, Tune.GLITTER_BEAT.Max),
				Phase = random:NextNumber(),
				IsOut = false,
			})
		end
		pace()
	end
	return chunks
end

-- The map's rock over or under the stage's middle: what a stone knocked off it looks like.
local function rockAt(stage: CFrame, way: Vector3): BasePart?
	local arena = Workspace:FindFirstChild("Arena")
	if not arena then return nil end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { arena }
	local hit = Workspace:Raycast(stage.Position + UP * 4, way * Tune.ROOF_REACH, params)
	local part = if hit then hit.Instance else nil
	return if part and part:IsA("BasePart") and not part:IsA("Terrain") then part else nil
end

-- On its stage from now; `body`: the scene's first, for what rides it.
function Chunks.Begin(chunks: TChunks, stage: CFrame, body: Body.TBody)
	chunks.Stage = stage
	if #chunks.Chunks == 0 then return end
	local rocks = { Floor = rockAt(stage, -UP), Roof = rockAt(stage, UP) } :: { [string]: BasePart? }
	for _, one in chunks.Chunks do
		local data, part = one.Data, one.Part
		local rock = if data.Like then rocks[data.Like] else nil
		if rock then
			local dark, color = data.Dark or 1, rock.Color
			part.Material, part.MaterialVariant = rock.Material, rock.MaterialVariant
			part.Color =
				Color3.new(math.min(color.R * dark, 1), math.min(color.G * dark, 1), math.min(color.B * dark, 1))
		end
		if data.Bone then one.Ride = Body.Ride(body, data.Bone) end
	end
end

function Chunks.Step(chunks: TChunks, t: number)
	local parts, frames, stage = chunks.MoveParts, chunks.MoveFrames, chunks.Stage
	local count = 0
	local function move(part: BasePart, at: CFrame)
		count += 1
		parts[count], frames[count] = part, at
	end

	for _, one in chunks.Chunks do
		local data = one.Data
		local isOut = t >= data.At and not (data.Till and t >= data.Till)
		if not isOut then
			if one.IsOut then
				one.IsOut = false
				move(one.Part, PARK)
			end
			continue
		end
		if one.IsStill then continue end
		one.IsOut = true
		local way, ride = one.Way, one.Ride
		if way then
			move(one.Part, stage * Track.FrameAt(way, t))
			one.IsStill = not data.Till and t >= Track.EndsAt(way)
		elseif ride then
			move(one.Part, ride() * (data.Rest or CFrame.identity))
		end
	end

	for _, pull in chunks.Pulls do
		local linear, power, isLong = pull.Data.Linear, pull.Data.Power, pull.Data.Long ~= nil
		for _, grain in pull.Grains do
			if t < grain.At or t >= grain.Till then
				if grain.IsOut then
					grain.IsOut = false
					move(grain.Part, PARK)
				end
				continue
			end
			grain.IsOut = true
			local u = (t - grain.At) / (grain.Till - grain.At)
			local gone = linear * u + (1 - linear) * u ^ power
			local at = grain.From:Lerp(grain.To, gone) + UP * (grain.Hop * math.abs(math.sin(math.pi * u)))
			local flat = (grain.To - grain.From) * Vector3.new(1, 0, 1)
			if isLong and flat.Magnitude > 0.1 then
				move(grain.Part, stage * CFrame.lookAlong(at, flat))
			else
				move(grain.Part, stage * CFrame.new(at) * CFrame.Angles(0.6 * grain.Turn * u, grain.Turn * u, 0))
			end
		end
	end

	for _, spot in chunks.Spots do
		local isOut = t >= spot.At and (t / spot.Beat + spot.Phase) % 1 < Tune.GLITTER_LIT
		if isOut == spot.IsOut then continue end
		spot.IsOut = isOut
		move(spot.Part, if isOut then stage * spot.Place else PARK)
	end

	if count == 0 then return end
	for i = #parts, count + 1, -1 do
		parts[i], frames[i] = nil :: any, nil :: any
	end
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

return Chunks
