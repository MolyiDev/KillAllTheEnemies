-- The floor over the lava's way as it breaks: cut into blocks in its own material, lying where they were, cracked open by a
-- front that runs out ahead of the lava, knocked up and turned out by each blow with the light coming up between them,
-- then shoved over by the lava and swallowed; and the blocks that stay, tilted, as the crust on its banks. The warning is
-- told by the floor itself, never by lines on it (VFX.md 125). All of it is over with the eruption but the crust.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local Pour = require(script.Parent.Pour)
local Pace = require(script.Parent.Pace)
local Tune = require(script.Parent.Tune)
local fxBudget = require(script.Parent.Parent.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local Ground = {}

local UP = Vector3.yAxis
-- The most blocks lifted at once, and none past REACH: farther ones are not missed.
local MOST = 230
-- A box over this many square studs is cut coarser.
local BIG = 160
-- A bed is laid once this share of the blocks over it could be made: something may lie on the rest.
local HIDDEN = 0.7
local REACH = 170
local THICK = 1.3
-- Their tops over the floor as they lie waiting, and the glowing bed under them.
local LAID, BED = 0.05, 0.025
-- Floors asked for a frame, and blocks made.
local MADE = 14
-- They come up by CRACKED as the crack passes and stand LIFTED up as the lava comes, turned out by up to TILT.
local CRACKED, LIFTED = 0.5, 1.25
local TILT = 0.26
local KNOCK = 0.8
local KNOCK_SECONDS = 0.24
-- Shoved along and swallowed over this long.
local SWALLOW = 1.15
local SHOVE = 1.9
local CHAR = Color3.fromRGB(34, 18, 18)
-- The crust stands up over this long, over by OVER, and cools over CRUST_COOLS.
local CRUST_UP = 0.5
local CRUST_COOLS = 2.4
local CRUST_STEPS = 6

type TTile = {
	Part: Part,
	Patch: any,
	Rest: Vector3,
	Way: Vector3,
	Axis: Vector3,
	CrackAt: number,
	-- Not there before (the shelf it is of is still coming up), and whether it is the great pool's: carried up, then let fall.
	From: number,
	IsCap: boolean,
	At: number,
	Own: number,
	Phase: number,
	Loose: CFrame,
	Color: Color3,
	Charred: number,
}
-- From: its light is not shown before (the shelf it lies on is still coming up).
type TPatch = {
	From: number,
	Box: coreField.TBox,
	Rects: { { number } },
	IsWhole: boolean,
	Bed: Part?,
	Glow: number,
	Tiles: number,
	-- How many of its blocks are up off the floor, and since when all are: its bed is not seen before.
	Up: number,
	UpAt: number,
}
type TBlock = {
	Part: Part,
	Rest: CFrame,
	Down: CFrame,
	High: number,
	CrackAt: number,
	At: number,
	Color: Color3,
	Cooled: number,
	Own: number,
}

local folder: Instance? = nil
local of: coreField.TField? = nil
local patches: { TPatch } = {}
local queue: { { Patch: TPatch, Rect: { number } } } = {}
local queued = 1
local tiles: { TTile } = {}
local blocks: { TBlock } = {}
local random = Random.new()
local reusableParts: { BasePart } = {}
local reusableFrames: { CFrame } = {}

-- A stretch cut into blocks of one to two `unit`s on the floor's own studs, no two rows alike (x, z, wide, deep each).
function Ground.CutUp(x0: number, x1: number, z0: number, z1: number, unit: number): { { number } }
	local wide, deep = math.ceil((x1 - x0) / unit), math.ceil((z1 - z0) / unit)
	local taken: { boolean } = {}
	local rects = {}
	local function isFree(x: number, z: number): boolean
		return x < wide and z < deep and not taken[z * wide + x]
	end
	for z = 0, deep - 1 do
		for x = 0, wide - 1 do
			if taken[z * wide + x] then continue end
			local luck = random:NextNumber()
			local w, d = 1, 1
			if luck < 0.66 and isFree(x + 1, z) then w = 2 end
			if (luck < 0.36 or luck > 0.8) and isFree(x, z + 1) and (w == 1 or isFree(x + 1, z + 1)) then d = 2 end
			for i = 0, w - 1 do
				for j = 0, d - 1 do
					taken[(z + j) * wide + x + i] = true
				end
			end
			local fromX, fromZ = x0 + x * unit, z0 + z * unit
			table.insert(rects, { fromX, fromZ, math.min(w * unit, x1 - fromX), math.min(d * unit, z1 - fromZ) })
		end
	end
	return rects
end

-- The floor's look under a point: nil where none lies `near` `y`.
local function floorAt(x: number, y: number, z: number, near: number): BasePart?
	local result = sightCast(Vector3.new(x, y + 1.5, z), -UP * 3)
	if not result or math.abs(result.Position.Y - y) > near then return nil end
	return result.Instance :: BasePart
end

-- A box's floor, a whole pit's in bigger ones.
local function cutUp(box: coreField.TBox): { { number } }
	local isBig = box.IsFirst or (box.X1 - box.X0) * (box.Z1 - box.Z0) > BIG
	return Ground.CutUp(box.X0, box.X1, box.Z0, box.Z1, if isBig then 4 else 2)
end

local function makeTile(patch: TPatch, rect: { number })
	local field = of
	if not field then return end
	local box = patch.Box
	local x, z = rect[1] + rect[3] / 2, rect[2] + rect[4] / 2
	local floor = if box.IsFirst then coreField.PoolFloor(field, x, z) or box.Floor else box.Floor
	-- Where the shelf comes up there is nothing yet: a slab of what it will be.
	local shelf = coreField.ShelfAt(field, x, z)
	local like = if shelf then floorAt(x, floor, z, 9) else floorAt(x, floor, z, 0.4)
	if not like then return end
	local part = Pour.NewPart("Lifted", Vector3.new(rect[3], THICK, rect[4]))
	part.Material, part.MaterialVariant, part.Color = like.Material, like.MaterialVariant, like.Color
	local rest = Vector3.new(x, floor + LAID - THICK / 2, z)
	part.CFrame = CFrame.new(rest)
	patch.Tiles += 1
	local way = box.Way
	if way == Vector3.zero then
		local off = Vector3.new(x - (box.X0 + box.X1) / 2, 0, z - (box.Z0 + box.Z1) / 2)
		way = if off.Magnitude > 0.1 then off.Unit else Vector3.xAxis
	end
	local at = coreField.FrontAt(box, x, z)
	local side = way:Cross(UP)
	table.insert(tiles, {
		Part = part,
		Patch = patch,
		Rest = rest,
		Way = way,
		-- Tipped over away from what pushes it, and a little to its own side.
		Axis = (UP:Cross(way) + way * random:NextNumber(-0.8, 0.8)).Unit,
		CrackAt = math.max(Tune.CrackAt(at), if shelf then shelf.At else 0) + random:NextNumber(0, 0.08),
		From = if shelf then shelf.At else 0,
		IsCap = box.IsFirst and coreField.PoolFloor(field, x, z) ~= nil,
		At = at,
		Own = random:NextNumber(0.35, 1.25),
		Phase = random:NextNumber(0, 2 * math.pi),
		Loose = CFrame.fromAxisAngle((side + UP * random:NextNumber(-1, 1)).Unit, random:NextNumber(-0.14, 0.14)),
		Color = like.Color,
		Charred = 0,
	})
end

-- The blow's lift at `clock`: how much of KNOCK the floor is thrown up by, over by itself.
local function knockAt(clock: number): number
	local lift = 0
	for _, knock in Tune.Beats.Knocks do
		local u = (clock - knock[1]) / KNOCK_SECONDS
		if u > 0 and u < 1 then
			lift += knock[2] * math.sin(math.pi * u ^ 0.55) * (1 - u)
		end
	end
	return lift
end

local function layBed(patch: TPatch)
	local box = patch.Box
	local bed = Pour.NewPart("Bed", Vector3.new(box.X1 - box.X0, 0.2, box.Z1 - box.Z0))
	bed.Material, bed.Color = Enum.Material.Neon, Color3.new()
	bed.CFrame = CFrame.new((box.X0 + box.X1) / 2, box.Floor + BED - 0.1, (box.Z0 + box.Z1) / 2)
	patch.Bed = bed
end

-- Made ready through the quiet, a few a frame.
local function stepQueue(clock: number)
	for _ = 1, MADE do
		local job = queue[queued]
		if not job then return end
		queued += 1
		if clock > Tune.CrackAt(job.Patch.Box.At) then continue end
		makeTile(job.Patch, job.Rect)
		-- The bed only once its blocks hide it.
		local nextJob = queue[queued]
		if
			(not nextJob or nextJob.Patch ~= job.Patch)
			and job.Patch.IsWhole
			and job.Patch.Tiles >= #job.Patch.Rects * HIDDEN
		then
			layBed(job.Patch)
		end
	end
end

local function stepBeds(clock: number)
	local knock = knockAt(clock)
	for index = #patches, 1, -1 do
		local patch = patches[index]
		local bed = patch.Bed
		local at = patch.Box.At
		if clock > at + patch.Box.Fill then
			if bed then bed:Destroy() end
			patches[index] = patches[#patches]
			patches[#patches] = nil
			continue
		end
		if not bed or clock < patch.From or clock < patch.UpAt then continue end
		local cracked = math.max(Tune.CrackAt(at), patch.UpAt)
		local glow = math.clamp((clock - cracked) / math.max(at - cracked, 0.3), 0, 1)
		-- Each blow shows a breath of it, cracked yet or not.
		local step = math.floor(math.max(glow, math.min(knock * 0.5, 0.45)) * 12)
		if step == patch.Glow then continue end
		patch.Glow = step
		if bed.Parent == nil then bed.Parent = folder end
		bed.Color = Color3.new():Lerp(Tune.EMBER, math.min(step / 2, 1)):Lerp(Tune.HOT, math.max(step - 2, 0) / 10)
	end
end

local function stepTiles(clock: number)
	local field = of
	local knock = knockAt(clock)
	for index = #tiles, 1, -1 do
		local tile = tiles[index]
		local since = clock - tile.CrackAt
		local age = clock - tile.At
		if clock < tile.From then continue end
		local cap = 0
		if tile.IsCap and field then cap = coreField.CapAt(field, tile.Rest.X, tile.Rest.Z, clock) end
		if since < 0 and knock <= 0 and cap <= 0 then continue end
		-- Not there until it moves: lying still it would only draw its own edges on a whole floor.
		if tile.Part.Parent == nil then
			tile.Part.Parent = folder
			local patch: TPatch = tile.Patch
			patch.Up += 1
			if patch.Up >= patch.Tiles then patch.UpAt = clock end
		end
		if age > SWALLOW then
			tile.Part:Destroy()
			tiles[index] = tiles[#tiles]
			tiles[#tiles] = nil
			continue
		end

		local own = tile.Own
		local up, tilt, push = 0, 0, 0
		if since > 0 then
			-- It snaps up as the crack passes, over and back, then is lifted on by what comes up under it.
			local snap = 1 - math.exp(-14 * since) * math.cos(20 * since)
			local rise = math.clamp(since / math.max(tile.At - tile.CrackAt, 0.2), 0, 1)
			up = (CRACKED * snap + (LIFTED - CRACKED) * rise * rise) * own
			up += 0.035 * math.sin(clock * 46 + tile.Phase) * rise
			tilt = TILT * (0.35 * snap + 0.65 * rise) * own
			up += knock * KNOCK * own
		else
			-- Not cracked yet: the whole floor there jumps by a hair.
			up = knock * KNOCK * 0.5 * own
		end
		if cap > 0 then
			-- Broken up on the root's back, and tipping as it goes down.
			up += cap
			tilt += TILT * 1.3 * own * math.min(cap / 5, 1)
		end
		if age > 0 then
			-- Heaved over on the front, carried along with it, and let down into it.
			local u = age / SWALLOW
			up += 0.75 * math.sin(math.pi * math.min(u * 1.9, 1)) - 3.4 * math.max(u - 0.28, 0) ^ 1.7
			tilt += (0.75 * own) * (1 - (1 - u) ^ 2)
			push = SHOVE * own * (1 - (1 - u) ^ 2)
			local charred = math.floor(math.min(u * 1.6, 1) * 4)
			if charred ~= tile.Charred then
				tile.Charred = charred
				tile.Part.Color = tile.Color:Lerp(CHAR, charred / 4)
			end
		end
		table.insert(reusableParts, tile.Part)
		table.insert(
			reusableFrames,
			CFrame.new(tile.Rest + UP * up + tile.Way * push)
				* CFrame.fromAxisAngle(tile.Axis, tilt)
				* CFrame.identity:Lerp(tile.Loose, math.clamp(since * 6, 0, 1))
		)
	end
end

local function stepBlocks(clock: number)
	for index = #blocks, 1, -1 do
		local block = blocks[index]
		local since = clock - block.CrackAt
		if since < 0 then continue end
		if block.Part.Parent == nil then block.Part.Parent = folder end
		local u = math.min(since / CRUST_UP, 1)
		-- Pushed up with a jolt, held half way until the lava leans on it, then shouldered to where it stays.
		local first = 1 - (1 - u) ^ 3
		local lean = math.clamp((clock - block.At) / 0.45, 0, 1)
		local over = math.sin(math.pi * lean) * 0.32
		local share = 0.55 * first + 0.45 * lean * lean * (3 - 2 * lean) + over
		local cooled = math.floor(math.clamp((clock - block.At) / CRUST_COOLS, 0, 1) * CRUST_STEPS)
		if cooled ~= block.Cooled then
			block.Cooled = cooled
			block.Part.Color = block.Color:Lerp(Ground.CrustColor(block.Own), cooled / CRUST_STEPS)
		end
		if lean >= 1 and cooled >= CRUST_STEPS then
			block.Part.CFrame = block.Rest
			blocks[index] = blocks[#blocks]
			blocks[#blocks] = nil
			continue
		end
		local rest = block.Rest
		local turned = block.Down.Rotation:Lerp(rest.Rotation, math.min(share, 1.25))
		table.insert(reusableParts, block.Part)
		table.insert(
			reusableFrames,
			CFrame.new(rest.Position - UP * block.High * (1 - share) + UP * knockAt(clock) * 0.3) * turned
		)
	end
end

-- The cooled rock's colour: no two blocks quite alike.
function Ground.CrustColor(own: number): Color3
	return Tune.CRUST:Lerp(Color3.fromRGB(86, 66, 70), own * 0.55)
end

-- Every block of the crust `clock` has reached stood at its place, the rest to come up in their time.
local function readCrust(field: coreField.TField, clock: number)
	for _, row in field.Crust do
		Pace.Wait()
		local rest = CFrame.new(row.x, row.y, row.z)
			* CFrame.Angles(0, math.rad(row.yaw), 0)
			* CFrame.Angles(math.rad(row.tilt), 0, 0)
		local part = Pour.NewPart("Crust", Vector3.new(row.w, row.h, row.d))
		local like = floorAt(row.x, row.y, row.z, 1.5)
		part.Material = if like then like.Material else Enum.Material.Plastic
		part.MaterialVariant = if like then like.MaterialVariant else "Studs"
		local own = random:NextNumber()
		local shelf = coreField.ShelfAt(field, row.x, row.z)
		if clock > row.at + CRUST_COOLS then
			part.Color, part.CFrame = Ground.CrustColor(own), rest
			part.Parent = folder
			continue
		end
		part.Color = if like then like.Color else Ground.CrustColor(own)
		-- Off the shelf only once that stands.
		local least = if shelf then shelf.At + 0.05 else 0
		table.insert(blocks, {
			Part = part,
			Rest = rest,
			Down = CFrame.new(rest.Position) * CFrame.Angles(0, math.rad(math.round(row.yaw / 90) * 90), 0),
			High = row.h + 0.3,
			CrackAt = math.max(Tune.CrackAt(row.at), least) + random:NextNumber(0, 0.12),
			At = row.at,
			Color = part.Color,
			Cooled = 0,
			Own = own,
		})
	end
end

-- `rects` without those the stage before's lava still lies over: it takes nothing to break there.
local function bareOf(rects: { { number } }, left: { coreField.TBox }): { { number } }
	local bare = {}
	for _, rect in rects do
		local x, z = rect[1] + rect[3] / 2, rect[2] + rect[4] / 2
		local isUnder = false
		for _, box in left do
			if x > box.X0 and x < box.X1 and z > box.Z0 and z < box.Z1 then
				isUnder = true
				break
			end
		end
		if not isUnder then table.insert(bare, rect) end
	end
	return bare
end

-- `left`: the lava of the stage before that lies there yet.
function Ground.Start(field: coreField.TField, home: Instance, clock: number, left: { coreField.TBox })
	folder, of = home, field
	readCrust(field, clock)
	if clock > (if Tune.Stage > 1 then Tune.LATER + 1 else Tune.CRACK) then return end
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else field.Origin
	local near: { { Far: number, Patch: TPatch } } = {}
	for _, box in field.Lava do
		Pace.Wait()
		local far = (Vector3.new((box.X0 + box.X1) / 2, box.Y, (box.Z0 + box.Z1) / 2) - eye).Magnitude
		if far > REACH or clock > box.At then continue end
		local shelf = coreField.ShelfAt(field, (box.X0 + box.X1) / 2, (box.Z0 + box.Z1) / 2)
		local all = cutUp(box)
		local bare = if #left > 0 then bareOf(all, left) else all
		-- Where it breaks out is never without them, however few are drawn.
		table.insert(near, {
			Far = if box.IsFirst then 0 else far,
			Patch = {
				From = if shelf then shelf.At else 0,
				Box = box,
				Rects = bare,
				IsWhole = #bare == #all,
				Bed = nil,
				Glow = 0,
				Tiles = 0,
				Up = 0,
				UpAt = math.huge,
			},
		})
	end
	table.sort(near, function(a, b)
		return a.Far < b.Far
	end)
	local most, count = MOST * fxBudget.Share(), 0
	for _, item in near do
		Pace.Wait()
		count += #item.Patch.Rects
		if count > most then break end
		table.insert(patches, item.Patch)
		for _, rect in item.Patch.Rects do
			table.insert(queue, { Patch = item.Patch, Rect = rect })
		end
	end
end

function Ground.Step(clock: number)
	if #queue >= queued then stepQueue(clock) end
	if #patches == 0 and #tiles == 0 and #blocks == 0 then return end
	table.clear(reusableParts)
	table.clear(reusableFrames)
	stepBeds(clock)
	stepTiles(clock)
	stepBlocks(clock)
	if #reusableParts > 0 then
		Workspace:BulkMoveTo(reusableParts, reusableFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function Ground.Clear()
	table.clear(patches)
	table.clear(queue)
	table.clear(tiles)
	table.clear(blocks)
	queued = 1
	folder, of = nil, nil
end

return Ground
