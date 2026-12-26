-- The ground of a story scene, as this client alone sees it: the floor's own studded blocks lifted by what goes under
-- them (a pool of them, the first lifted taken back when it runs out), and what stands still (his print in the sand, the
-- hollow he is remade in), a mesh a colour.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController =
	require(game:GetService("Players").LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local Ground = require(script.Parent.Ground)
local Piece = require(script.Parent.Piece)
local Track = require(script.Parent.Track)
local Types = require(script.Parent.Types)

local Floor = {}

local PARK = Piece.PARK

-- The film's own numbers (kit.py, `heave`: change both) but the pool's.
local Tune = table.freeze({
	TILE = Vector3.new(2, 5, 2),
	-- A block at rest stands this far under the floor by its middle.
	SUNK = 2.52,
	-- How fast it is taken up (of what is left, a 60th of a second), and falls once let go.
	TAKE = 0.6,
	GRAVITY = 46,
	-- One lifted over PROUD never lies quite flat again.
	PROUD = 1,
	LOOSE = 5,
	TURN = 9,
	OWN = NumberRange.new(0.8, 1.18),
	SHIVER = 0.08,
	-- A block is a part of its own from this high on.
	LIFTED = 0.04,
	-- How many stand out of the floor at once, by tier.
	POOL = table.freeze({ 49, 96, 300 }),
	-- What is left of it on the map (Leave): how many blocks, by tier, none lying lower than LEFT_LEAST, their way looked at every
	-- LEFT_STEP seconds.
	LEFT = table.freeze({ 24, 48, 120 }),
	LEFT_LEAST = 0.12,
	LEFT_STEP = 0.1,
	-- What is shoved up out of the sand (his marks in it) takes this long.
	RISE_SECONDS = 0.12,
	-- Floor no more than this over the stage's own is its floor still, and down to this under it: the dig's pit goes down
	-- by steps, and what runs under the sand goes down them.
	OVER = 1,
	UNDER = 7,
	-- The floor's look where none is found under the stage.
	COLOR = Color3.fromRGB(168, 165, 148),
})

type TCell = {
	X: number,
	Z: number,
	-- The floor there over the stage's own.
	-- How far its floor is over the stage, nil until it is first lifted (hasFloor).
	Base: number?,
	HasNoFloor: boolean,
	Own: number,
	Rest: number,
	LooseX: number,
	LooseZ: number,
	Turn: number,
	Y: number,
	Speed: number,
	Top: number,
	Part: number,
	IsStill: boolean,
}
type THeave = {
	Data: Types.THeave,
	Bumps: { Track.TTrack },
	Along: Vector3,
	Cells: { TCell },
	-- The cells with a part, in the order they got it, from First on.
	Worn: { TCell },
	First: number,
	IsGone: boolean,
}
export type TFloor = {
	Heaves: { THeave },
	Parts: { BasePart },
	Used: number,
	Still: { { Part: BasePart, Rest: CFrame, At: number, Rise: number } },
	Stage: CFrame,
	MoveParts: { BasePart },
	MoveFrames: { CFrame },
}

local random = Random.new()

local function newCells(data: Types.THeave): { TCell }
	local packed = Track.Numbers(data.Cells)
	local cells = table.create(data.Count)
	for i = 1, data.Count do
		cells[i] = {
			X = packed[i * 2 - 1] / 10 - 512,
			Z = packed[i * 2] / 10 - 512,
			Base = nil,
			HasNoFloor = false,
			Own = random:NextNumber(Tune.OWN.Min, Tune.OWN.Max),
			Rest = random:NextNumber(0, data.Left),
			LooseX = random:NextNumber(-Tune.LOOSE, Tune.LOOSE),
			LooseZ = random:NextNumber(-Tune.LOOSE, Tune.LOOSE),
			Turn = random:NextNumber(-Tune.TURN, Tune.TURN),
			Y = 0,
			Speed = 0,
			Top = 0,
			Part = 0,
			IsStill = true,
		}
	end
	return cells
end

local function newStill(data: Types.TStill, holder: Folder, floor: TFloor)
	local models = ReplicatedStorage:FindFirstChild("Models")
	local story = if models then models:FindFirstChild(Types.HIS) else nil
	local source = if story then story:FindFirstChild(data.Model) else nil
	if not source then
		warn(`[storyScene] no ReplicatedStorage.Models.TRexStory.{data.Model}`)
		return
	end
	local turn = CFrame.Angles(0, data.Turn or 0, 0)
	for _, one in data.Parts do
		local template = source:FindFirstChild(one.Name)
		if not template or not template:IsA("BasePart") then continue end
		local part = template:Clone()
		Piece.Loosen(part)
		part.Material, part.MaterialVariant = Enum.Material.Plastic, one.Variant or ""
		part.Color, part.Size = one.Color, one.Size
		part.CastShadow = one.HasShadow == true
		part.CFrame = PARK
		part.Parent = holder
		table.insert(floor.Still, {
			Part = part,
			Rest = turn * CFrame.new(one.Middle),
			At = data.At or -math.huge,
			Rise = data.Rise or 0,
		})
	end
end

function Floor.New(data: Types.TScene, holder: Folder, pace: () -> ()): TFloor
	local floor: TFloor = {
		Heaves = {},
		Parts = {},
		Used = 0,
		Still = {},
		Stage = CFrame.identity,
		MoveParts = {},
		MoveFrames = {},
	}
	local most = 0
	for _, one in data.Heaves or {} do
		local bumps = table.create(#one.Bumps)
		for i, raw in one.Bumps do
			bumps[i] = Track.Read(raw)
		end
		table.insert(floor.Heaves, {
			Data = one,
			Bumps = bumps,
			Along = one.Way or Vector3.xAxis,
			Cells = newCells(one),
			Worn = {},
			First = 1,
			IsGone = false,
		})
		most += one.Count
		pace()
	end

	local tier = GraphicsQualityController.Tier()
	for i = 1, math.min(most, Tune.POOL[tier]) do
		local part = Piece.New("Block", Tune.TILE, holder)
		part.CastShadow = tier == GraphicsQualityController.HIGH
		floor.Parts[i] = part
		if i % 24 == 0 then pace() end
	end
	for _, one in data.Still or {} do
		if not one.IsLeft then newStill(one, holder, floor) end
	end
	pace()
	return floor
end

-- What goes under `data`'s floor, every LEFT_STEP seconds of it: where, how high and how far it reaches ahead, behind and to
-- the sides, six numbers a time each.
local function liftsOf(data: Types.THeave): { number }
	local lifts = {}
	for _, raw in data.Bumps do
		local bump = Track.Read(raw)
		for t = data.At, data.Till, Tune.LEFT_STEP do
			if Track.At(bump, t, 3) <= 0 then continue end
			for channel = 1, 6 do
				table.insert(lifts, Track.At(bump, t, channel))
			end
		end
	end
	return lifts
end

-- How high over the floor `lifts` (liftsOf) ever take `cell`, going `along`.
local function highestOf(lifts: { number }, along: Vector3, cell: TCell): number
	local x, z, alongX, alongZ = cell.X, cell.Z, along.X, along.Z
	local most = 0
	for i = 1, #lifts, 6 do
		local high = lifts[i + 2]
		if high <= most then continue end
		local dx, dz = x - lifts[i], z - lifts[i + 1]
		local u, q = dx * alongX + dz * alongZ, dx * alongZ - dz * alongX
		local eu, eq = u / (if u > 0 then lifts[i + 3] else lifts[i + 4]), q / lifts[i + 5]
		local r = eu * eu + eq * eq
		if r < 1 then most = math.max(most, high * (1 - r ^ 0.85)) end
	end
	return most * cell.Own
end

-- What `data`'s floor leaves behind once it is over, on `stage` into `holder`: all that stood still on it, and the blocks that
-- never lay flat again (a heave taken away before its scene's end left none), fewer below High. `pace`: called between its
-- pieces.
function Floor.Leave(data: Types.TScene, stage: CFrame, holder: Folder, tier: number, pace: () -> ())
	local stood = { Still = {} } :: any
	for _, one in data.Still or {} do
		if one.IsSceneOnly then continue end
		newStill(one, holder, stood)
		pace()
	end
	for _, one in stood.Still do
		one.Part.CFrame = stage * one.Rest
	end

	local left = Tune.LEFT[tier]
	for _, heave in data.Heaves or {} do
		if heave.Till < data.Seconds - 0.1 then continue end
		local lifts, along = liftsOf(heave), heave.Way or Vector3.xAxis
		for _, cell in newCells(heave) do
			if left <= 0 then return end
			if cell.Rest < Tune.LEFT_LEAST then continue end
			pace()
			local base, ground = Ground.At(stage, cell.X, cell.Z)
			if not base or not ground or base > Tune.OVER or base < -Tune.UNDER then continue end
			local top = highestOf(lifts, along, cell)
			if top <= Tune.PROUD then continue end
			left -= 1
			local y = math.min(cell.Rest, top)
			local settled = math.min(1, top / 2) * math.min(1, y * 4)
			local part = Piece.New("Block", Tune.TILE, holder)
			part.Material, part.MaterialVariant, part.Color = ground.Material, ground.MaterialVariant, ground.Color
			part.CastShadow = tier == GraphicsQualityController.HIGH
			part.CFrame = stage
				* CFrame.new(cell.X, base + y - Tune.SUNK, cell.Z)
				* CFrame.fromEulerAnglesYXZ(
					math.rad(cell.LooseX * settled),
					math.rad(cell.Turn * math.min(1, top / 3) * math.min(1, y * 3)),
					math.rad(cell.LooseZ * settled)
				)
		end
	end
end

-- Whether there is a floor to lift at `cell`, and how high: over a hole, or under something standing there, there is
-- none. Asked once, as it is first lifted: every cell of a scene asked as it started was 9 ms of that frame on a PC and 220 on
-- a phone (654 of them, 2026-12-25).
local function hasFloor(stage: CFrame, cell: TCell): (boolean, BasePart?)
	if cell.Base then return true, nil end
	if cell.HasNoFloor then return false, nil end
	local base, part = Ground.At(stage, cell.X, cell.Z)
	if not base or base > Tune.OVER or base < -Tune.UNDER then
		cell.HasNoFloor = true
		return false, nil
	end
	cell.Base = base
	return true, part
end

-- The floor the blocks are lifted out of, for their look: the first cell's that has one.
local function groundOf(floor: TFloor, stage: CFrame): BasePart?
	for _, heave in floor.Heaves do
		for _, cell in heave.Cells do
			local _, part = hasFloor(stage, cell)
			if part then return part end
		end
	end
	return nil
end

-- On its stage from now: what stands still stands, and the blocks take the look of the floor they are lifted out of.
function Floor.Begin(floor: TFloor, stage: CFrame)
	floor.Stage = stage
	for i = #floor.Still, 1, -1 do
		local one = floor.Still[i]
		if one.At >= 0 then continue end
		one.Part.CFrame = stage * one.Rest
		table.remove(floor.Still, i)
	end
	local ground = groundOf(floor, stage)
	for _, part in floor.Parts do
		if ground then
			part.Material, part.MaterialVariant, part.Color = ground.Material, ground.MaterialVariant, ground.Color
		else
			part.Material, part.Color = Enum.Material.Plastic, Tune.COLOR
		end
	end
end

-- A part for `cell`: a free one, or the one the first cell lifted has had longest and no longer moves. False with none.
local function wear(floor: TFloor, heave: THeave, cell: TCell): boolean
	if floor.Used < #floor.Parts then
		floor.Used += 1
		cell.Part = floor.Used
	else
		local worn = heave.Worn
		local first = worn[heave.First]
		if not first or not first.IsStill then return false end
		heave.First += 1
		cell.Part = first.Part
		first.Part = 0
	end
	table.insert(heave.Worn, cell)
	return true
end

local function stepHeave(floor: TFloor, heave: THeave, t: number, dt: number, count: number): number
	local alongX, alongZ = heave.Along.X, heave.Along.Z
	-- What lifts it now: where, how high and how far it reaches each way.
	local xs, zs, highs, aheads, behinds, sides = {}, {}, {}, {}, {}, {}
	local n = 0
	for _, bump in heave.Bumps do
		local high = Track.At(bump, t, 3)
		if high < 0.02 then continue end
		n += 1
		xs[n], zs[n], highs[n] = Track.At(bump, t, 1), Track.At(bump, t, 2), high
		aheads[n], behinds[n], sides[n] = Track.At(bump, t, 4), Track.At(bump, t, 5), Track.At(bump, t, 6)
	end

	local take, tilt = 1 - (1 - Tune.TAKE) ^ (dt * 60), heave.Data.Tilt
	local parts, moveParts, moveFrames, stage = floor.Parts, floor.MoveParts, floor.MoveFrames, floor.Stage
	for index, cell in heave.Cells do
		local x, z = cell.X, cell.Z
		local high, slopeX, slopeZ = 0, 0, 0
		for i = 1, n do
			local dx, dz = x - xs[i], z - zs[i]
			local u, q = dx * alongX + dz * alongZ, dx * alongZ - dz * alongX
			local long, wide = if u > 0 then aheads[i] else behinds[i], sides[i]
			local eu, eq = u / long, q / wide
			local r = eu * eu + eq * eq
			if r >= 1 then continue end
			local h = highs[i] * (1 - r ^ 0.85)
			if h <= high then continue end
			high = h
			-- How it falls away from there, along each axis.
			local fall = if r > 1e-4 then -1.7 * highs[i] * r ^ -0.15 else 0
			local du, dq = fall * eu / long, fall * eq / wide
			slopeX, slopeZ = du * alongX + dq * alongZ, du * alongZ - dq * alongX
		end
		if high <= 0 and cell.IsStill then continue end

		high *= cell.Own
		cell.Top = math.max(cell.Top, high)
		local rest = if cell.Top > Tune.PROUD then cell.Rest else 0
		if high >= cell.Y then
			cell.Y += (high - cell.Y) * take
			cell.Speed = 0
		else
			cell.Speed -= Tune.GRAVITY * dt
			cell.Y = math.max(high, rest, cell.Y + cell.Speed * dt)
		end
		local y = cell.Y
		cell.IsStill = high <= 0 and y <= rest
		if cell.Part == 0 and (y < Tune.LIFTED or not hasFloor(stage, cell) or not wear(floor, heave, cell)) then
			continue
		end

		local k = math.min(1, y)
		local settled = math.min(1, cell.Top / 2) * math.min(1, y * 4)
		local shiver = if high > 0.3 then Tune.SHIVER * math.sin(t * 70 + index * 1.7) * k else 0
		count += 1
		moveParts[count] = parts[cell.Part]
		moveFrames[count] = stage
			* CFrame.new(x, (cell.Base or 0) + y - Tune.SUNK + shiver, z)
			* CFrame.fromEulerAnglesYXZ(
				math.rad(tilt * math.tanh(slopeZ) * k + cell.LooseX * settled),
				math.rad(cell.Turn * math.min(1, cell.Top / 3) * math.min(1, y * 3)),
				math.rad(tilt * math.tanh(slopeX) * k + cell.LooseZ * settled)
			)
	end
	return count
end

function Floor.Step(floor: TFloor, t: number, dt: number)
	for i = #floor.Still, 1, -1 do
		local one = floor.Still[i]
		if t < one.At then continue end
		-- Up through the sand, and then still for good.
		local up = math.min((t - one.At) / Tune.RISE_SECONDS, 1)
		local under = (1 - up * up * (3 - 2 * up)) * one.Rise
		one.Part.CFrame = floor.Stage * CFrame.new(0, -under, 0) * one.Rest
		if up >= 1 then table.remove(floor.Still, i) end
	end

	local count = 0
	for _, heave in floor.Heaves do
		if heave.IsGone or t < heave.Data.At then continue end
		if t < heave.Data.Till then
			count = stepHeave(floor, heave, t, dt, count)
			continue
		end
		heave.IsGone = true
		for i = heave.First, #heave.Worn do
			count += 1
			floor.MoveParts[count], floor.MoveFrames[count] = floor.Parts[heave.Worn[i].Part], PARK
		end
	end
	if count == 0 then return end
	for i = #floor.MoveParts, count + 1, -1 do
		floor.MoveParts[i], floor.MoveFrames[i] = nil :: any, nil :: any
	end
	Workspace:BulkMoveTo(floor.MoveParts, floor.MoveFrames, Enum.BulkMoveMode.FireCFrameChanged)
end

return Floor
