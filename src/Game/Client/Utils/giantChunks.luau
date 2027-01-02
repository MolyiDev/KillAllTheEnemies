-- What a giant's scene throws in pieces (Shared's giantScenes, Chunks): stones of him and of the floor, big enough to be seen turning, past the lens and down round
-- him. Every one's way is known from the start and drawn on the scene's own clock, so they hang with him while it is slow; where they come down they lie, and
-- on lava they go under.
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local coreGather = require(script.Parent.coreGather)
local coreLava = require(script.Parent.coreLava)
local giantScenes = require(game:GetService("ReplicatedStorage").Shared.Utils.giantScenes)
local Ground = require(script.Parent.storyScene.Ground)
local Piece = require(script.Parent.storyScene.Piece)

local giantChunks = {}

local rgb = Color3.fromRGB
local LOOKS = table.freeze({
	-- His own rock; the pool's crust; the map's floor (its blocks' tones).
	Rock = table.freeze({ rgb(98, 88, 112), rgb(120, 108, 134), rgb(78, 70, 92) }),
	Crust = table.freeze({ rgb(74, 54, 56), rgb(96, 68, 64), rgb(60, 46, 52) }),
	Crystal = table.freeze({ rgb(140, 70, 230), rgb(176, 104, 255) }),
	-- Bits of the lava itself: they glow, and cool as they fly.
	Ember = table.freeze({ rgb(255, 186, 76), rgb(255, 140, 34), rgb(255, 104, 20) }),
})
local Tune = table.freeze({
	-- How many of them, by tier.
	SHARE = table.freeze({ 0.28, 0.55, 1 }),
	FALL = 62,
	TURNS = 7,
	-- What it keeps of its fall as it strikes the floor, and of its way.
	HOP = 0.26,
	HOP_ALONG = 0.12,
	-- One that comes down on lava is gone in this many seconds, so deep.
	SINKS = 0.9,
	DEEP = 3,
	-- None is seen bigger than so much of how far off it is, as it comes by the lens: a hand of his in the picture is more. (The lens comes nearer while they fly.)
	SEEN = 0.085,
	LEAST = 0.35,
	-- The floor is looked for no further off than this.
	OVER = 6,
	UNDER = 7,
	-- An ember goes dark over so many seconds, in so many steps.
	COOLS = 2.2,
	COOL_STEPS = 8,
})
local COLD = rgb(58, 34, 34)

type TPiece = {
	Part: Part,
	At: number,
	From: Vector3,
	Speed: Vector3,
	Axis: Vector3,
	Turn: number,
	Lies: CFrame,
	Half: number,
	Down: number?,
	Floor: number,
	-- How long its one hop lasts.
	Hops: number,
	IsLava: boolean,
	IsStill: boolean,
	-- Where it was before it is thrown (coreGather), and whether it is parked under the pool meanwhile.
	Way: coreGather.TWay?,
	IsAway: boolean,
	Color: Color3?,
	Cooled: number,
}
export type TChunks = {
	Pieces: { TPiece },
	Frame: CFrame,
	Parts: { BasePart },
	Frames: { CFrame },
}

function giantChunks.New(list: { giantScenes.TChunks }, frame: CFrame, holder: Folder): TChunks
	local tier = GraphicsQualityController.Tier()
	local pieces = {}
	-- The same for everybody, every time.
	local random = Random.new(41)
	for _, group in list do
		local colors = LOOKS[group.Like]
		local count = math.max(math.round(group.Count * Tune.SHARE[tier]), 1)
		for _ = 1, count do
			local size = random:NextNumber(group.Size[1], group.Size[2])
			local shape = Vector3.new(size, size * random:NextNumber(0.55, 0.9), size * random:NextNumber(0.7, 1.15))
			local part = Piece.New("Chunk", shape, holder)
			-- (Neon goes white in the burst's own light: a bare white slab.)
			part.Material = if group.Like == "Crystal"
				then Enum.Material.SmoothPlastic
				elseif group.Like == "Ember" then Enum.Material.Neon
				else Enum.Material.Plastic
			part.Color = colors[random:NextInteger(1, #colors)]
			part.CastShadow = tier == GraphicsQualityController.HIGH and size > 0.9
			local box = group.Box
			local off = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1))
			local spread = random:NextUnitVector() * group.Spread
			table.insert(pieces, {
				Part = part,
				At = group.At + random:NextNumber(0, group.Over or 0.06),
				From = group.Place + off * box / 2,
				Speed = (group.Way.Unit + spread).Unit * random:NextNumber(group.Speed[1], group.Speed[2]),
				Axis = random:NextUnitVector(),
				Turn = random:NextNumber(-Tune.TURNS, Tune.TURNS),
				Lies = CFrame.Angles(0, random:NextNumber(0, 6.2), 0)
					* CFrame.Angles(random:NextNumber(-0.2, 0.2), 0, 0),
				Half = shape.Y / 2,
				Down = nil,
				Floor = 0,
				Hops = 0,
				IsLava = false,
				IsStill = false,
				Way = if group.Gather then coreGather.Way(group.Gather, size, frame, random) else nil,
				IsAway = true,
				Color = if group.Like == "Ember" then part.Color else nil,
				Cooled = 0,
			})
		end
	end
	return { Pieces = pieces, Frame = frame, Parts = {}, Frames = {} }
end

-- How long until one is down on `floor`; nil where it never flies as high as that.
local function fallTo(piece: TPiece, floor: number): number?
	local up = piece.Speed.Y
	local under = up * up + 2 * Tune.FALL * (piece.From.Y - floor - piece.Half)
	return if under < 0 then nil else (up + math.sqrt(under)) / Tune.FALL
end

-- Where the way of one ends: asked once, as it leaves.
local function land(chunks: TChunks, piece: TPiece)
	local up, from = piece.Speed.Y, piece.From
	-- Twice: on the level of where he stands, and then on what is really there.
	local floor, isLava = 0, false
	local down = 0
	for _ = 1, 2 do
		down = fallTo(piece, floor) or 2 * math.max(up, 0) / Tune.FALL
		local at = chunks.Frame * (from + piece.Speed * Vector3.new(1, 0, 1) * down)
		local base = Ground.At(CFrame.new(at.X, chunks.Frame.Position.Y, at.Z), 0, 0)
		local lava = coreLava.TopAt(at.X, at.Z)
		local over = if lava then lava - chunks.Frame.Position.Y else nil
		floor = if base and base < Tune.OVER and base > -Tune.UNDER then base else 0
		isLava = over ~= nil and over >= floor - 0.2
		if over and isLava then floor = over end
	end
	-- And that is when it is down: on another floor than the one first asked for it would be put there in one frame.
	local last = fallTo(piece, floor)
	if not last then
		-- A ledge higher than it ever flies: it goes on into the side of it, and out of sight in there. (Set on its top it went up there in one frame.)
		floor, isLava = 0, false
		last = fallTo(piece, floor)
	end
	down = last or down
	piece.Down, piece.Floor, piece.IsLava = down, floor, isLava
	piece.Hops = if isLava then 0 else 2 * Tune.HOP * math.max(Tune.FALL * down - up, 0) / Tune.FALL
end

-- Made smaller as it leaves if it would come by the lens too big: once, by where the lens stands now.
local function fit(chunks: TChunks, piece: TPiece)
	local eye = chunks.Frame:PointToObjectSpace(Workspace.CurrentCamera.CFrame.Position)
	local down = piece.Down :: number
	local nearest = math.huge
	for step = 0, 16 do
		local flown = down * step / 16
		local at = piece.From + piece.Speed * flown - Vector3.yAxis * (Tune.FALL / 2 * flown * flown)
		nearest = math.min(nearest, (at - eye).Magnitude)
	end
	local size = piece.Part.Size
	local share = nearest * Tune.SEEN / math.max(size.X, size.Y, size.Z)
	if share >= 1 then return end
	piece.Part.Size = size * math.max(share, Tune.LEAST / size.X)
	piece.Half = piece.Part.Size.Y / 2
end

-- Gone round the middle with the rest, till the pool has it: then it is out of the picture until it is thrown.
local function gather(piece: TPiece, clock: number): CFrame?
	local way = piece.Way
	local at = if way then coreGather.At(way, clock) else nil
	if at then
		piece.IsAway = false
		return CFrame.new(at) * CFrame.fromAxisAngle(piece.Axis, clock * piece.Turn * 0.35) * piece.Lies
	end
	if piece.IsAway then return nil end
	piece.IsAway = true
	return Piece.PARK
end

local function cool(piece: TPiece, since: number)
	local own = piece.Color
	if not own then return end
	local step = math.round(math.clamp(since / Tune.COOLS, 0, 1) * Tune.COOL_STEPS)
	if step == piece.Cooled then return end
	piece.Cooled = step
	piece.Part.Color = own:Lerp(COLD, step / Tune.COOL_STEPS)
end

function giantChunks.Step(chunks: TChunks, clock: number)
	local parts, frames, count = chunks.Parts, chunks.Frames, 0
	for _, piece in chunks.Pieces do
		local since = clock - piece.At
		if piece.IsStill then continue end
		if since < 0 then
			local place = gather(piece, clock)
			if not place then continue end
			count += 1
			parts[count], frames[count] = piece.Part, if place == Piece.PARK then place else chunks.Frame * place
			continue
		end
		cool(piece, since)
		if not piece.Down then
			land(chunks, piece)
			fit(chunks, piece)
		end
		local down = piece.Down :: number
		local place: CFrame
		local flown = math.min(since, down)
		local at = piece.From + piece.Speed * flown - Vector3.yAxis * (Tune.FALL / 2 * flown * flown)
		if since < down then
			place = CFrame.new(at)
				* CFrame.fromAxisAngle(piece.Axis, (since - down - piece.Hops) * piece.Turn)
				* piece.Lies
		elseif not piece.IsLava and since < down + piece.Hops then
			-- One hop, with what is left of its fall: hardly on its way, so that it comes down on what it struck.
			local on = since - down
			local up = piece.Hops * Tune.FALL / 2
			local along = piece.Speed * Vector3.new(1, 0, 1) * Tune.HOP_ALONG * on
			place = CFrame.new(
				at.X + along.X,
				piece.Floor + piece.Half + up * on - Tune.FALL / 2 * on * on,
				at.Z + along.Z
			) * CFrame.fromAxisAngle(piece.Axis, (on - piece.Hops) * piece.Turn) * piece.Lies
		else
			if not piece.IsLava then
				at += piece.Speed * Vector3.new(1, 0, 1) * Tune.HOP_ALONG * piece.Hops
			end
			local under = 0
			if piece.IsLava then under = Tune.DEEP * math.min((since - down) / Tune.SINKS, 1) ^ 1.4 end
			place = CFrame.new(at.X, piece.Floor + piece.Half - under, at.Z) * piece.Lies
			piece.IsStill = not piece.IsLava or since - down > Tune.SINKS
			if piece.IsStill and piece.IsLava then place = Piece.PARK end
		end
		count += 1
		parts[count], frames[count] = piece.Part, if place == Piece.PARK then place else chunks.Frame * place
	end
	if count == 0 then return end
	for index = #parts, count + 1, -1 do
		parts[index], frames[index] = nil :: any, nil :: any
	end
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

return giantChunks
