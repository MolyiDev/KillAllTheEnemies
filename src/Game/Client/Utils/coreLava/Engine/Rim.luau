-- What the great pool's edge ends as (Rims, a map's own, dealt once so that it is the same for everybody): the ground round it in bricks of the floor's
-- own studs, scorched toward the lava; steps broken down into the pool, the lava round their feet; and loose bricks thrown out of the burst, which come
-- down on the crest, ride it as it falls back and lie where it leaves them. Round the other lava the map's own floor is scorched a brick at a time (one
-- picture laid over it, so its studs and colour stay its own). Nothing of it is stepped once it lies there.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local Bin = require(script.Parent.Bin)
local Air = require(script.Parent.Air)
local MapParts = require(script.Parent.Parent.MapParts)
local Pour = require(script.Parent.Pour)
local Swell = require(script.Parent.Swell)
local Pace = require(script.Parent.Pace)
local Tune = require(script.Parent.Tune)
local fxBudget = require(script.Parent.Parent.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)

local Rim = {}

local UP = Vector3.yAxis
-- The floor's own look, both maps'.
local MATERIAL, VARIANT = Enum.Material.Plastic, "Studs"
-- Made a frame, through the quiet.
local MADE = 4
-- The steps and the floor under the pool change places while the crest covers them, from this long after the burst.
local COVERED = 1.35
-- A brick scorches from the lava out: the nearest at once, at this many studs a second, over SCORCH in so many steps.
local SCORCH_PACE, SCORCH, SCORCH_STEPS = 14, 1.8, 6
local NEAREST = 10
-- A loose brick leaves the burst within LEAVES of it, is FLIES in the air at most and no longer than the crest is up, thrown this high; turns this much
-- on its way, less and less; and bobs on what it lies on by BOBS until that is still.
local LEAVES, FLIES, HIGH = 0.4, NumberRange.new(0.85, 1.3), NumberRange.new(9, 19)
local TURNS = NumberRange.new(3, 9)
local BOBS, BOB_PACE = 0.16, 5
-- The scorch comes over a part of the floor from this long after the lava's front got near it, over this long.
local FLOOR_AFTER, FLOOR_SECONDS, FLOOR_STEPS = 0.5, 1.8, 6
-- A part of the map's floor is scorched where lava is this near, its top this near the lava's own floor; below High where it is this near.
local NEAR, LEAN_NEAR, LEVEL = 4, 2, 0.4
-- Where a part taken by name is looked for.
local HAIR = 0.06

type TBrick = { Part: Part, From: Color3, To: Color3, At: number, Shown: number }
type TLoose = {
	Part: Part,
	Rest: CFrame,
	Leaves: number,
	Lands: number,
	From: Vector3,
	High: number,
	Axis: Vector3,
	Turn: number,
	Phase: number,
	HasLanded: boolean,
}
type TScorch = { Part: BasePart, Skin: Texture?, At: number, Shown: number }

local folder: Instance? = nil
local rim: coreField.TRim? = nil
local pool: coreField.TBox? = nil
local origin = Vector3.zero
local image = ""
local queue: { () -> () } = {}
local queued = 1
local bricks: { TBrick } = {}
local steps: { Part } = {}
local floors: { Part } = {}
local gone: { BasePart } = {}
local scorching: { TBrick } = {}
local loose: { TLoose } = {}
local flying = 0
local scorches: { TScorch } = {}
local skins: { Texture } = {}
local isLaid, isBroken = false, false
local random = Random.new()
local reusableParts: { BasePart } = {}
local reusableFrames: { CFrame } = {}

local function newBrick(name: string, size: Vector3, frame: CFrame, color: Color3): Part
	local part = Pour.NewPart(name, size)
	part.Material, part.MaterialVariant, part.Color = MATERIAL, VARIANT, color
	part.CFrame = frame
	return part
end

-- The scorched floor's picture over a part, laid by the world round the pool's middle: `clear` see-through.
-- What is laid on the map's own floor waits till this stage is seen: the one before has its own there.
local isSeen = false
local unseen: { { Skin: Texture, Part: BasePart } } = {}

local function scorch(part: BasePart, corner: Vector3, clear: number): Texture?
	local laid = rim
	if not laid then return nil end
	local wide = laid.Ground
	local skin = Instance.new("Texture")
	skin.Name, skin.Face, skin.Texture = "Scorch", Enum.NormalId.Top, image
	skin.StudsPerTileU, skin.StudsPerTileV = wide.X, wide.Y
	skin.OffsetStudsU, skin.OffsetStudsV = origin.X + wide.X / 2 - corner.X, origin.Z + wide.Y / 2 - corner.Z
	skin.Transparency = clear
	if isSeen then
		skin.Parent = part
	else
		table.insert(unseen, { Skin = skin, Part = part })
	end
	table.insert(skins, skin)
	return skin
end

local function readBricks(laid: coreField.TRim, clock: number)
	local floor = Color3.fromRGB(laid.Floor[1], laid.Floor[2], laid.Floor[3])
	for _, row in laid.Bricks do
		table.insert(queue, function()
			local x, y, z, wide, high, deep, r, g, b, isLit = unpack(row, 1, 10)
			local to = Color3.fromRGB(r, g, b)
			local part = newBrick("Shelf", Vector3.new(wide, high, deep), CFrame.new(x, y, z), floor)
			-- Below High their own colours do: they are scorched already.
			if isLit and fxBudget.Share() >= 1 then
				local skin = scorch(part, part.Position + part.Size / 2, if isLaid then 0 else 1)
				if skin and not isLaid then
					table.insert(scorches, { Part = part :: BasePart, Skin = skin, At = Tune.BURST + 0.8, Shown = 0 })
				end
			end
			local far = Vector3.new(x - origin.X, 0, z - origin.Z).Magnitude
			table.insert(bricks, {
				Part = part,
				From = floor,
				To = to,
				At = math.max(far - NEAREST, 0) / SCORCH_PACE,
				Shown = 0,
			})
		end)
	end
	for _, row in laid.Steps do
		table.insert(queue, function()
			local x, y, z, wide, high, deep, r, g, b = unpack(row, 1, 9)
			table.insert(
				steps,
				newBrick("Step", Vector3.new(wide, high, deep), CFrame.new(x, y, z), Color3.fromRGB(r, g, b))
			)
		end)
	end
	-- As high as the floor it takes the place of: what lies on that (a warning) lies on this.
	for _, row in laid.Floors do
		table.insert(queue, function()
			local x, z, wide, deep = unpack(row, 1, 4)
			table.insert(
				floors,
				newBrick("Floor", Vector3.new(wide, 0.6, deep), CFrame.new(x, laid.Gone[1][3], z), floor)
			)
		end)
	end
	for _, row in laid.Loose do
		table.insert(queue, function()
			local x, y, z, wide, high, deep = unpack(row, 1, 6)
			local rest = CFrame.new(x, y, z, unpack(row, 7, 15))
			local r, g, b, isBare = unpack(row, 16, 19)
			local part = newBrick("Loose", Vector3.new(wide, high, deep), rest, Color3.fromRGB(r, g, b))
			if isBare then part.MaterialVariant = "" end
			local out = Vector3.new(x - origin.X, 0, z - origin.Z)
			local leaves = Tune.BURST + random:NextNumber(0, LEAVES)
			table.insert(loose, {
				Part = part,
				Rest = rest,
				Leaves = leaves,
				Lands = leaves + random:NextNumber(FLIES.Min, FLIES.Max),
				-- Up out of the middle, each on its own side of it.
				From = Vector3.new(origin.X, laid.Lava - 1, origin.Z) + out.Unit * random:NextNumber(1, 5),
				High = random:NextNumber(HIGH.Min, HIGH.Max),
				Axis = (out.Unit:Cross(UP) * -1 + out.Unit * random:NextNumber(-0.7, 0.7)).Unit,
				Turn = random:NextNumber(TURNS.Min, TURNS.Max),
				Phase = random:NextNumber(0, 2 * math.pi),
				HasLanded = false,
			})
			flying += 1
		end)
	end
	if clock > Tune.BURST then
		for _, make in queue do
			make()
		end
		table.clear(queue)
	end
end

-- The map's own floor round the other lava, each part as the first front gets to it.
local function readFloors(field: coreField.TField, clock: number)
	local near = if fxBudget.Share() < 1 then LEAN_NEAR else NEAR
	for _, part in MapParts.All() do
		Pace.Wait()
		if part.Parent == nil or part.Transparency >= 1 or part.LocalTransparencyModifier >= 1 then continue end
		local frame = part.CFrame
		if frame.UpVector.Y < 0.999 or frame.RightVector.X < 0.999 then continue end
		local corner = part.Position + part.Size / 2
		local x0, z0 = corner.X - part.Size.X, corner.Z - part.Size.Z
		local at = math.huge
		for _, box in field.Lava do
			if box.IsFirst or math.abs(corner.Y - box.Floor) > LEVEL then continue end
			if box.X0 - near > corner.X or box.X1 + near < x0 or box.Z0 - near > corner.Z or box.Z1 + near < z0 then
				continue
			end
			at = math.min(at, box.At)
		end
		if at == math.huge then continue end
		table.insert(scorches, { Part = part, Skin = nil, At = at + FLOOR_AFTER, Shown = 0 })
	end
	-- Those long done, there and then.
	for index = #scorches, 1, -1 do
		Pace.Wait()
		local row = scorches[index]
		if clock < row.At + FLOOR_SECONDS then continue end
		scorch(row.Part, row.Part.Position + row.Part.Size / 2, 0)
		scorches[index] = scorches[#scorches]
		scorches[#scorches] = nil
	end
end

local function findGone(laid: coreField.TRim)
	for _, part in MapParts.All() do
		Pace.Wait()
		if part.Parent == nil then continue end
		for _, row in laid.Gone do
			if part.Name ~= row[1] then continue end
			if (part.Position - Vector3.new(row[2], row[3], row[4])).Magnitude < HAIR then table.insert(gone, part) end
		end
	end
end

-- The bricks in the ground's place: one frame, the same colour and level.
local function lay()
	isLaid = true
	for _, brick in bricks do
		brick.Part.Parent = folder
	end
	Swell.LetGo()
end

-- The steps in the place of the floor under the pool, all of it covered.
local function breakFloor()
	isBroken = true
	for _, part in steps do
		part.Parent = folder
	end
	for _, part in floors do
		part.Parent = folder
	end
	-- Hidden and no more: this player's own body stands on it.
	for _, part in gone do
		MapParts.Hide(Tune, part)
	end
	Pour.IsRimLaid = true
end

function Rim.Start(mapName: string, laid: coreField.TRim?, field: coreField.TField, home: Instance, clock: number)
	folder, rim, origin = home, laid, field.Origin
	if not laid then
		Pour.IsRimLaid = true
		return
	end
	image = Tune.PicturesOf("Ground", mapName) or ""
	for _, box in field.Lava do
		Pace.Wait()
		if box.IsFirst then
			pool = box
			break
		end
	end
	findGone(laid)
	readFloors(field, clock)
	local isOver = clock > coreField.EBBED
	isLaid = isOver
	readBricks(laid, clock)
	if not isOver then return end
	for _, brick in bricks do
		Pace.Wait()
		brick.Part.Color = brick.To
	end
	lay()
	breakFloor()
	for _, brick in loose do
		Pace.Wait()
		brick.Part.CFrame = brick.Rest
		brick.Part.Parent = home
	end
	flying = 0
	table.clear(loose)
end

-- One loose brick at `clock`, the lava `over` its own level.
local function placeLoose(brick: TLoose, clock: number, over: number): CFrame
	local rest = brick.Rest
	local u = math.clamp((clock - brick.Leaves) / (brick.Lands - brick.Leaves), 0, 1)
	-- It turns less and less, and is as it will lie when it comes down.
	local turned = CFrame.fromAxisAngle(brick.Axis, -brick.Turn * (1 - u) ^ 1.6) * rest.Rotation
	if u < 1 then
		local flat = brick.From:Lerp(rest.Position + UP * over, u)
		return CFrame.new(flat + UP * brick.High * 4 * u * (1 - u)) * turned
	end
	-- Afloat: it dips as it comes down, and rocks until the lava has let go of it.
	local since = clock - brick.Lands
	local float = math.min(over, 1)
	local dip = -0.7 * math.exp(-5 * since) * math.sin(math.min(since * 9, math.pi))
	local bob = BOBS * float * math.sin(since * BOB_PACE + brick.Phase) * math.min(since * 2, 1)
	return CFrame.new(rest.Position + UP * (over + dip + bob)) * CFrame.fromAxisAngle(brick.Axis, bob * 0.5) * turned
end

local function stepLoose(clock: number)
	local box = pool
	if flying == 0 or not box or clock < Tune.BURST then return end
	table.clear(reusableParts)
	table.clear(reusableFrames)
	local over = math.max(Pour.PoolTop(box, clock) - box.Y, 0)
	local splashes = 0
	for index = #loose, 1, -1 do
		local brick = loose[index]
		if clock < brick.Leaves then continue end
		if brick.Part.Parent == nil then brick.Part.Parent = folder end
		if not brick.HasLanded and clock >= brick.Lands then
			brick.HasLanded = true
			if splashes < 3 then
				splashes += 1
				Air.Flame(brick.Rest.Position + UP * (over + 0.4), 3)
			end
		end
		if over <= 0 and brick.HasLanded and clock > brick.Lands + 1 then
			brick.Part.CFrame = brick.Rest
			loose[index] = loose[#loose]
			loose[#loose] = nil
			flying -= 1
			continue
		end
		table.insert(reusableParts, brick.Part)
		table.insert(reusableFrames, placeLoose(brick, clock, over))
	end
	if #reusableParts > 0 then
		Workspace:BulkMoveTo(reusableParts, reusableFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function stepScorch(clock: number)
	for index = #scorching, 1, -1 do
		local brick = scorching[index]
		local step = math.floor(math.clamp((clock - brick.At) / SCORCH, 0, 1) * SCORCH_STEPS)
		if step == brick.Shown then continue end
		brick.Shown = step
		brick.Part.Color = brick.From:Lerp(brick.To, step / SCORCH_STEPS)
		if step < SCORCH_STEPS then continue end
		scorching[index] = scorching[#scorching]
		scorching[#scorching] = nil
	end
	for index = #scorches, 1, -1 do
		local row = scorches[index]
		local step = math.floor(math.clamp((clock - row.At) / FLOOR_SECONDS, 0, 1) * FLOOR_STEPS)
		if step == row.Shown then continue end
		row.Shown = step
		local skin = row.Skin or scorch(row.Part, row.Part.Position + row.Part.Size / 2, 1)
		row.Skin = skin
		if skin then skin.Transparency = 1 - step / FLOOR_STEPS end
		if step < FLOOR_STEPS then continue end
		scorches[index] = scorches[#scorches]
		scorches[#scorches] = nil
	end
end

function Rim.Step(clock: number)
	if not rim then return end
	for _ = 1, MADE do
		local make = queue[queued]
		if not make then break end
		queued += 1
		make()
	end
	local isReady = queued > #queue
	if not isLaid and isReady and Swell.IsOver() then
		lay()
		for _, brick in bricks do
			brick.At += clock
			table.insert(scorching, brick)
		end
	end
	if isLaid and not isBroken and clock > Tune.BURST + COVERED then breakFloor() end
	if #scorching > 0 or #scorches > 0 then stepScorch(clock) end
	stepLoose(clock)
end

function Rim.Show()
	isSeen = true
	for _, row in unseen do
		row.Skin.Parent = row.Part
	end
	table.clear(unseen)
end

function Rim.Clear()
	isSeen = false
	table.clear(unseen)
	for _, skin in skins do
		Bin.Throw(skin)
	end
	for _, list in { bricks, loose } :: { { any } } do
		for _, brick in list do
			Bin.Throw(brick.Part)
		end
	end
	for _, list in { steps, floors } do
		for _, part in list do
			Bin.Throw(part)
		end
	end
	for _, list in { queue, bricks, steps, floors, gone, scorching, loose, scorches, skins } :: { { any } } do
		table.clear(list)
	end
	queued, flying = 1, 0
	isLaid, isBroken = false, false
	folder, rim, pool = nil, nil, nil
end

return Rim
