-- What the eruption takes away of the map (the field's Hide), each thing in its own way: what the roof held shakes loose
-- and drops, a lantern and the crane go over, a tree chars and goes over after, and all of it flies into bricks of its own
-- colours where it lands; rock too big for that goes down into the ground it stood on, whole, leaning to the pool. What nobody sees any more just goes. The map's own parts are taken out on this client
-- and copies of them move, so nothing solid ever does. The blue crystals are not here: their owner puts them out (Roots.Blue).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local Bin = require(script.Parent.Bin)
local Air = require(script.Parent.Air)
local Pace = require(script.Parent.Pace)
local Tune = require(script.Parent.Tune)
local MapParts = require(script.Parent.Parent.MapParts)

local Topple = {}

local UP = Vector3.yAxis
local CHAR = Color3.fromRGB(38, 24, 24)
-- Parts are matched by where they are, this near.
local NEAR = 0.06
-- Two things this near on the floor are one (a lantern on its post).
local JOIN = 6
-- Parts copied a frame, through the quiet.
local COPIED = 10
-- One goes as the lava's front comes within REACH of its foot, or as the blow gets there, at BLOW studs a second.
local REACH = 12
local BLOW = 34
-- Shaken this long before the roof lets it go, and how it falls.
local SHAKEN = 0.5
local SHAKE = 0.22
local GRAVITY = 120
-- Going over: a hair to start with, faster and faster, slower the taller it is.
local LEAN = 0.02
local PACE = 38
-- A tree chars this long before it goes.
local CHARS = 1.3
-- What lay in the great pool is thrown up this fast by the burst, and comes down this hard.
local THROWN, THROWN_PULL = 25, 42
-- Its ground carries it till here: that falls in under it, it does not.
local RELEASED = 2.96
-- Rock going down: it lets go in this many drops, leans by up to SUNK_LEAN, shakes by SUNK_SHAKE, and grinds dust and bricks
-- off its foot this often.
local DROPS = 5
local SUNK_LEAN, SUNK_SHAKE, GRINDS = 0.24, 0.1, 0.16
local CHAR_STEPS = 6
-- Bricks off each, a third of its parts, at least and at most.
local BRICKS = NumberRange.new(4, 22)

type TThing = {
	Way: string,
	Originals: { BasePart },
	Copies: { BasePart },
	Offs: { CFrame },
	Colors: { Color3 },
	Foot: Vector3,
	Tall: number,
	Low: number,
	Toward: Vector3,
	At: number,
	Floor: number,
	Charred: number,
	-- It lies in the great pool: up with its ground, then thrown clear by the burst.
	Rides: boolean,
	-- How long the ground takes it (sunk).
	Lasts: number,
	GroundAt: number,
	State: "Waiting" | "Going" | "Gone",
}

local folder: Instance? = nil
local of: coreField.TField? = nil
local things: { TThing } = {}
local copying = 1
local reusableParts: { BasePart } = {}
local reusableFrames: { CFrame } = {}

-- Taken out of this client's world, its pictures and lights with it. Ground is only hidden: this player's own body stands on this client's copy of it.
-- Under this Tune's name, which every stage has its own of.
local function hide(part: BasePart, isGround: boolean)
	if not isGround then
		MapParts.Out(Tune, part)
		return
	end
	MapParts.Hide(Tune, part)
	for _, child in part:GetChildren() do
		if child:IsA("Decal") then MapParts.Out(Tune, child) end
	end
end

-- The outermost model a part belongs to (inside the arena's own folders), or itself.
local function wholeOf(part: BasePart): Instance
	local whole: Instance = part
	local parent = part.Parent
	while parent and parent.Parent and parent.Parent.Name ~= "Arena" do
		if parent:IsA("Model") then whole = parent end
		parent = parent.Parent
	end
	return whole
end

-- What only goes, in one frame: nobody sees it, or what takes its place stands there by then.
local WHOLE: { [string]: boolean } = { unseen = true, cut = true, plate = true }

type TKept = { Why: string, Thing: string?, Parts: { BasePart }, IsOld: boolean }

-- The map's parts of the field's rows, by the whole they belong to; what nobody sees hidden there and then.
local function gather(field: coreField.TField): { [any]: TKept }
	local wanted: { [string]: { [number]: { coreField.TRow } } } = {}
	for _, row in field.Hide do
		-- Of what sinks only the rock is seen: the rest is walls nobody sees, the server's.
		if row.why == "drained" or (row.why == "sunk" and row.folder ~= "Island") then continue end
		local byX = wanted[row.folder] or {}
		wanted[row.folder] = byX
		local key = math.floor(row.at[1])
		byX[key] = byX[key] or {}
		table.insert(byX[key], row)
	end
	local wholes: { [any]: TKept } = {}
	for name, byX in wanted do
		for _, part in MapParts.Of(name) do
			Pace.Wait()
			local at = part.Position
			local found = nil
			for key = math.floor(at.X - NEAR), math.floor(at.X + NEAR) do
				for _, row in (byX[key] or {}) :: { coreField.TRow } do
					if row.name ~= part.Name then continue end
					if (Vector3.new(row.at[1], row.at[2], row.at[3]) - at).Magnitude < NEAR then found = row end
				end
			end
			if not found then continue end
			local whole: any = if found.why == "sunk"
				then found.thing
				elseif WHOLE[found.why] then part
				else wholeOf(part)
			local kept = wholes[whole]
			if not kept then
				kept = { Why = found.why, Thing = found.thing, Parts = {}, IsOld = found.IsNew == false }
				wholes[whole] = kept
			end
			table.insert(kept.Parts, part)
		end
	end
	return wholes
end

local function newThing(why: string, parts: { BasePart }, field: coreField.TField, isOld: boolean): TThing
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, part in parts do
		local half = part.ExtentsSize / 2
		low, high = low:Min(part.Position - half), high:Max(part.Position + half)
	end
	local foot = Vector3.new((low.X + high.X) / 2, low.Y, (low.Z + high.Z) / 2)
	local isRoof = why == "shaken down"
	if not isRoof then
		-- It stands on its lowest part, which a jib or a branch is far from.
		local lowest = parts[1]
		for _, part in parts do
			if part.Position.Y < lowest.Position.Y then lowest = part end
		end
		foot = Vector3.new(lowest.Position.X, low.Y, lowest.Position.Z)
	end
	local off = (field.Origin - foot) * Vector3.new(1, 0, 1)
	local at, near = Tune.BURST + 0.25 + off.Magnitude / BLOW, REACH
	if Tune.Stage > 1 then
		at += Tune.LATER
	end
	for _, box in field.Lava do
		-- What was there before takes nothing now.
		if Tune.Stage > 1 and box.At < Tune.LATER then continue end
		local x, z = math.clamp(foot.X, box.X0, box.X1), math.clamp(foot.Z, box.Z0, box.Z1)
		local far = (Vector3.new(x, foot.Y, z) - foot).Magnitude
		if isRoof or far >= near then continue end
		near = far
		at = coreField.FrontAt(box, x, z) + 0.2
	end
	-- What is never seen goes once all of it is over; a block that splits, as its halves take its place (Landmark).
	if why == "unseen" then at = field.Full + 1 end
	if why == "cut" or why == "plate" then at = math.huge end
	if why == "cut" then at = coreField.SplitAt(field) end
	for _, plate in if why == "plate" then field.Plates else {} do
		if not plate.IsOld then at = math.min(at, plate.At) end
	end
	if isOld then at = 0 end
	local floor = coreField.PoolFloor(field, foot.X, foot.Z)
	local rides = why == "fell" and floor ~= nil and foot.Y < field.Origin.Y - 1
	if rides then at = Tune.BURST + 0.02 end
	return {
		Way = why,
		Originals = parts,
		Copies = {},
		Offs = {},
		Colors = {},
		Foot = foot,
		Tall = math.max(high.Y - low.Y, 4),
		Low = low.Y,
		-- Over toward where it all comes from.
		Toward = if off.Magnitude > 1 then off.Unit else Vector3.xAxis,
		At = at,
		Floor = if isRoof then field.Origin.Y - coreField.DEEP elseif rides then field.Origin.Y else foot.Y,
		Charred = 0,
		Rides = rides,
		Lasts = 0,
		GroundAt = 0,
		State = "Waiting",
	}
end

local function newSunk(row: coreField.TRow, parts: { BasePart }): TThing
	local turn = math.rad(row.turn)
	return {
		Way = "sunk",
		Originals = parts,
		Copies = {},
		Offs = {},
		Colors = {},
		Foot = Vector3.new(row.x, row.foot, row.z),
		Tall = row.top - row.foot,
		Low = row.foot,
		Toward = Vector3.new(math.sin(turn), 0, math.cos(turn)),
		At = row.at,
		Floor = row.foot,
		Charred = 0,
		Rides = false,
		Lasts = row.gone - row.at,
		GroundAt = 0,
		State = "Waiting",
	}
end

function Topple.Start(field: coreField.TField, home: Instance, clock: number)
	folder, of = home, field
	local singles: { TKept } = {}
	for _, kept in gather(field) do
		Pace.Wait()
		if kept.Why == "sunk" then
			for _, row in field.Sunk do
				if row.thing == kept.Thing then table.insert(things, newSunk(row, kept.Parts)) end
			end
		elseif #kept.Parts == 1 and not WHOLE[kept.Why] and not kept.IsOld then
			table.insert(singles, kept)
		else
			table.insert(things, newThing(kept.Why, kept.Parts, field, kept.IsOld))
		end
	end
	for _, kept in singles do
		Pace.Wait()
		local part = kept.Parts[1]
		local isJoined = false
		for _, thing in things do
			local off = (part.Position - thing.Foot) * Vector3.new(1, 0, 1)
			if thing.Way ~= kept.Why or thing.At <= 0 or thing.Way == "shaken down" or off.Magnitude > JOIN then
				continue
			end
			table.insert(thing.Originals, part)
			isJoined = true
			break
		end
		if not isJoined then table.insert(things, newThing(kept.Why, kept.Parts, field, kept.IsOld)) end
	end
	for _, thing in things do
		Pace.Wait()
		if clock < thing.At then continue end
		thing.State = "Gone"
		for _, part in thing.Originals do
			hide(part, thing.Way == "unseen")
		end
	end
end

-- Up to `most` of its parts copied. How many more this frame may.
local function copy(thing: TThing, most: number): number
	while #thing.Copies < #thing.Originals and most > 0 do
		most -= 1
		local original = thing.Originals[#thing.Copies + 1]
		local made = original:Clone()
		for _, child in made:GetDescendants() do
			if child:IsA("Light") or child:IsA("ParticleEmitter") then child:Destroy() end
		end
		made.Anchored = true
		made.CanCollide = false
		made.CanQuery = false
		made.CanTouch = false
		made.CastShadow = false
		table.insert(thing.Copies, made)
		table.insert(thing.Offs, CFrame.new(thing.Foot):ToObjectSpace(original.CFrame))
		table.insert(thing.Colors, original.Color)
	end
	return most
end

local function begin(thing: TThing)
	if WHOLE[thing.Way] then
		thing.State = "Gone"
	else
		thing.State = "Going"
		copy(thing, math.huge)
	end
	for index, original in thing.Originals do
		hide(original, thing.Way == "unseen")
		local made = thing.Copies[index]
		if made then made.Parent = folder end
	end
end

-- It is where it falls to: bricks of its own colours off the length of it, and it is gone.
local function smash(thing: TThing, frame: CFrame)
	thing.State = "Gone"
	local count = math.clamp(math.ceil(#thing.Copies / 3), BRICKS.Min, BRICKS.Max)
	for index = 1, count do
		local which = math.ceil(index / count * #thing.Copies)
		local at = (frame * thing.Offs[which]).Position
		Air.Brick(thing.Copies[which].Color, Vector3.new(at.X, math.max(at.Y, thing.Floor + 1), at.Z), thing.Floor)
		if index % 4 == 1 then Air.Dust(Vector3.new(at.X, thing.Floor + 0.5, at.Z), 5) end
	end
	local far = if thing.Way == "shaken down" then 0 else thing.Tall / 2
	Air.OnFeel(thing.Foot + thing.Toward * far, math.clamp(thing.Tall / 14, 0.5, 2.6), 0.45)
	for _, made in thing.Copies do
		made:Destroy()
	end
	table.clear(thing.Copies)
end

-- Where its foot's frame is at `clock`; nil once it has come down.
local function frameOf(thing: TThing, clock: number): CFrame?
	local age = clock - thing.At
	local stood = CFrame.new(thing.Foot)
	if thing.Rides and of then
		stood += UP * coreField.CapAt(of, thing.Foot.X, thing.Foot.Z, math.min(clock, RELEASED))
		if age < 0 then return stood end
		stood += UP * (THROWN * age - THROWN_PULL / 2 * age * age)
	end
	if thing.Way == "shaken down" then
		if age < SHAKEN then
			local size = SHAKE * age / SHAKEN
			return stood + Vector3.new(math.sin(clock * 61), 0, math.sin(clock * 47 + 1)) * size
		end
		local fall = 0.5 * GRAVITY * (age - SHAKEN) ^ 2
		return if thing.Low - fall <= thing.Floor then nil else stood - UP * fall
	end
	if thing.Way == "sunk" then
		local u = age / thing.Lasts
		if u >= 1 then return nil end
		-- It gives a little, holds, gives more: each drop longer than the last, one running into the next.
		local gone = u ^ 1.5
		gone += 0.055 * math.sin(u * DROPS * 2 * math.pi) * (1 - u)
		local shake = SUNK_SHAKE * math.min(u * 6, 1)
		local lean = SUNK_LEAN * u * u * (3 - 2 * u)
		return (
			stood
			- UP * (thing.Tall + 3) * math.max(gone, 0)
			+ Vector3.new(math.sin(clock * 53) * shake, 0, math.sin(clock * 41 + 2) * shake)
		) * CFrame.fromAxisAngle(UP:Cross(thing.Toward), lean)
	end
	if thing.Way == "burnt" then
		local charred = math.floor(math.clamp(age / CHARS, 0, 1) * CHAR_STEPS)
		if charred ~= thing.Charred then
			thing.Charred = charred
			for index, made in thing.Copies do
				made.Color = thing.Colors[index]:Lerp(CHAR, charred / CHAR_STEPS)
			end
			Air.Flame(thing.Foot + UP * thing.Tall * (0.15 + 0.1 * charred), 5)
		end
		age = math.max(age - CHARS * 0.7, 0)
	end
	-- As anything tall goes over: hardly at first, then all at once.
	local lean = LEAN * (math.cosh(age * math.sqrt(PACE * 4 / thing.Tall)) - 1)
	if lean >= math.pi / 2 - 0.06 then return nil end
	return stood * CFrame.fromAxisAngle(UP:Cross(thing.Toward), lean)
end

function Topple.Step(clock: number)
	if clock > Tune.Beats.Over then return end
	local most = COPIED
	while most > 0 and things[copying] do
		local thing = things[copying]
		if thing.State == "Waiting" and not WHOLE[thing.Way] then most = copy(thing, most) end
		if most > 0 then
			copying += 1
		end
	end

	table.clear(reusableParts)
	table.clear(reusableFrames)
	for _, thing in things do
		local from = if thing.Rides then coreField.HEAVES_FROM else thing.At
		if thing.State == "Waiting" and clock >= from then begin(thing) end
		if thing.State ~= "Going" then continue end
		local frame = frameOf(thing, clock)
		if thing.Way == "sunk" and clock > thing.GroundAt then
			thing.GroundAt = clock + GRINDS
			local wide = math.min(thing.Tall * 0.25, 7)
			local turn = clock * 7
			local at = thing.Foot + Vector3.new(math.cos(turn), 0, math.sin(turn)) * wide
			Air.Dust(at + UP * 0.6, 4)
			if frame then Air.Brick(thing.Copies[1].Color, at + UP * 0.8, thing.Floor) end
			Air.OnFeel(thing.Foot, thing.Tall / 60, 0.3)
		end
		if not frame and thing.Way == "sunk" then
			-- All of it is under the floor.
			thing.State = "Gone"
			for _, made in thing.Copies do
				made:Destroy()
			end
			table.clear(thing.Copies)
			continue
		end
		if not frame then
			local lain = CFrame.new(thing.Foot.X, if thing.Rides then thing.Floor else thing.Foot.Y, thing.Foot.Z)
			smash(
				thing,
				if thing.Way == "shaken down"
					then lain - UP * (thing.Low - thing.Floor)
					else lain * CFrame.fromAxisAngle(UP:Cross(thing.Toward), math.pi / 2 - 0.06)
			)
			continue
		end
		for index, made in thing.Copies do
			table.insert(reusableParts, made)
			table.insert(reusableFrames, frame * thing.Offs[index])
		end
	end
	if #reusableParts > 0 then
		Workspace:BulkMoveTo(reusableParts, reusableFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- The map's own whole again.
function Topple.Clear()
	for _, thing in things do
		for _, made in thing.Copies do
			Bin.Throw(made)
		end
	end
	table.clear(things)
	copying = 1
	folder, of = nil, nil
end

return Topple
