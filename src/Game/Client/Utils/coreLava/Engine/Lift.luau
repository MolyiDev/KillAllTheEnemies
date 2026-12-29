-- Pieces of the map that come off and stay in the air (the field's Lifted, stage 4): each trembles, breaks loose with its dust and crumbs, goes up slowly
-- with a turn, past its height and back, and hangs there on a long breath. Each is one body: its pieces on welds to the biggest, so it is one write a frame.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local Bin = require(script.Parent.Bin)
local Air = require(script.Parent.Air)
local Pour = require(script.Parent.Pour)
local Landmark = require(script.Parent.Landmark)
local MapParts = require(script.Parent.Parent.MapParts)
local Pace = require(script.Parent.Pace)
local fxBudget = require(script.Parent.Parent.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local Tune = require(script.Parent.Tune)

local Lift = {}

local UP = Vector3.yAxis
-- It trembles in its place this long, by so much, and is up this long after.
local TREMBLES, TREMBLE = 1.1, 0.09
local RISES = 5.2
-- Past its height by this share of its way, and back.
local OVER = 0.06
-- It hangs: up and down by HEAVE, leaning by LEAN (radians), each at its own pace (seconds a breath).
local HEAVE, LEAN, BREATH = 0.9, 0.035, NumberRange.new(8, 13)
-- Its breath is stepped this often a second near the view, and not at all past FAR.
local BREATHS, FAR = 30, 260
-- Crumbs off it, one every so long, as it goes.
local CRUMBS = 0.14

type TLift = {
	Parts: { BasePart },
	Originals: { BasePart },
	Heart: BasePart,
	Off: CFrame,
	-- From where to where, by the middle of it, and the turn it makes on the way.
	Middle: Vector3,
	Drop: Vector3,
	Axis: Vector3,
	Angle: number,
	At: number,
	-- Its pieces stand in the world from here: from the first where it lies already, as the block they were is changed for them, or as it goes.
	From: number,
	Pace: number,
	Phase: number,
	CrumbAt: number,
	State: "Waiting" | "Loose" | "Up",
	IsOff: boolean,
}

local folder: Instance? = nil
local lifts: { TLift } = {}
local nextBreath = 0
local floor = 0
-- When the blocks some of them are cut from are changed for their pieces.
local splits = math.huge

local function frameFrom(row: { number }): CFrame
	return CFrame.new(unpack(row, 1, 12))
end

-- Where it lies as this stage begins, over where the map has it: the field's own word, or where the stage before let it fall.
local function lyingAt(row: coreField.TRow, before: coreField.TField?): CFrame
	if row.from then return frameFrom(row.from) end
	for _, fall in if before then before.Fall else {} do
		if fall.thing == row.thing then return frameFrom(fall.rest) end
	end
	return CFrame.identity
end

local function read(row: coreField.TRow, index: number, before: coreField.TField?): TLift?
	local originals = MapParts.Find(row.parts or {})
	local lies = lyingAt(row, before)
	local parts: { BasePart } = {}
	for _, original in originals do
		local part = MapParts.Copy(original)
		part.CFrame = lies * original.CFrame
		table.insert(parts, part)
	end
	for _, block in row.blocks or {} do
		local part = Landmark.NewBlock(block)
		part.CFrame = lies * part.CFrame
		table.insert(parts, part)
	end
	if #parts == 0 then return nil end
	local anchor, most = parts[1], 0
	local middle, all = Vector3.zero, 0
	for _, part in parts do
		local bulk = part.Size.X * part.Size.Y * part.Size.Z
		middle += part.Position * bulk
		all += bulk
		if bulk > most then
			anchor, most = part, bulk
		end
	end
	middle /= all
	for _, part in parts do
		if part == anchor then continue end
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1 = anchor, part
		weld.C0 = anchor.CFrame:ToObjectSpace(part.CFrame)
		weld.Parent = part
		part.Anchored, part.Massless = false, true
	end
	local rest = frameFrom(row.rest) * lies:Inverse()
	local axis, angle = rest.Rotation:ToAxisAngle()
	local random = Random.new(index * 31 + 7)
	return {
		Parts = parts,
		Originals = originals,
		Heart = anchor,
		Off = CFrame.new(-middle) * anchor.CFrame,
		Middle = middle,
		Drop = rest * middle - middle,
		Axis = if axis.Magnitude > 0.5 then axis else UP,
		Angle = angle,
		At = row.at,
		From = if #(row.blocks or {}) > 0 then splits elseif lies ~= CFrame.identity then 0 else row.at,
		Pace = 2 * math.pi / random:NextNumber(BREATH.Min, BREATH.Max),
		Phase = random:NextNumber(0, 2 * math.pi),
		CrumbAt = 0,
		State = "Waiting",
		IsOff = false,
	}
end

local function frameOf(lift: TLift, clock: number): CFrame
	local age = clock - lift.At
	if age < TREMBLES then
		local u = math.max(age / TREMBLES, 0)
		local shake = Vector3.new(math.sin(clock * 61 + lift.Phase), math.sin(clock * 47), math.sin(clock * 53))
			* TREMBLE
			* u
		return CFrame.new(lift.Middle + shake) * lift.Off
	end
	local u = math.min((age - TREMBLES) / RISES, 1)
	-- Slow off the ground, over its height and back onto it.
	local share = u * u * (3 - 2 * u) + OVER * math.sin(math.pi * u) * u * u
	-- The breath comes on as it gets there.
	local on = u * u
	local breath = (clock - lift.At) * lift.Pace + lift.Phase
	local heave = UP * (HEAVE * math.sin(breath) * on)
	local lean = CFrame.Angles(math.sin(breath * 0.7) * LEAN * on, 0, math.cos(breath * 0.55) * LEAN * on)
	return CFrame.new(lift.Middle + lift.Drop * share + heave)
		* lean
		* CFrame.fromAxisAngle(lift.Axis, lift.Angle * share)
		* lift.Off
end

local function show(lift: TLift)
	if lift.Heart.Parent == folder then return end
	for _, original in lift.Originals do
		MapParts.Out(Tune, original)
	end
	for _, part in lift.Parts do
		part.Parent = folder
	end
end

-- `before`: the stage before this one, where it is known.
function Lift.Start(field: coreField.TField, home: Instance, clock: number, before: coreField.TField?)
	folder, floor, splits = home, field.Origin.Y, coreField.SplitAt(field)
	for index, row in field.Lifted do
		Pace.Wait()
		local lift = read(row, index, before)
		if not lift then continue end
		table.insert(lifts, lift)
		if clock >= lift.From then show(lift) end
		if clock < lift.At + TREMBLES + RISES then continue end
		show(lift)
		lift.State, lift.IsOff = "Up", true
		lift.Heart.CFrame = frameOf(lift, clock)
	end
end

local function rise(lift: TLift, clock: number)
	lift.Heart.CFrame = frameOf(lift, clock)
	local age = clock - lift.At
	if not lift.IsOff and age >= TREMBLES then
		lift.IsOff = true
		Air.Dust(lift.Middle, 14)
		Air.OnFeel(lift.Middle, 1, 0.5)
	end
	if clock >= lift.CrumbAt and age < TREMBLES + RISES * 0.7 then
		lift.CrumbAt = clock + CRUMBS
		local part = lift.Parts[math.random(#lift.Parts)]
		Air.Crumb(part.Color, part.Position - UP * part.Size.Y / 2, floor)
	end
	if age >= TREMBLES + RISES then lift.State = "Up" end
end

function Lift.Step(clock: number)
	if #lifts == 0 then return end
	local isBreath = clock >= nextBreath and fxBudget.Share() >= 1
	if isBreath then nextBreath = clock + 1 / BREATHS end
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	for _, lift in lifts do
		if lift.State == "Waiting" then
			if clock >= lift.From then show(lift) end
			if clock < lift.At then continue end
			show(lift)
			lift.State = "Loose"
		end
		if lift.State == "Loose" then
			rise(lift, clock)
			continue
		end
		if not isBreath or (lift.Middle + lift.Drop - eye).Magnitude > FAR then continue end
		lift.Heart.CFrame = frameOf(lift, clock)
		Pour.Writes += 1
	end
end

function Lift.Clear()
	for _, lift in lifts do
		for _, part in lift.Parts do
			Bin.Throw(part)
		end
	end
	table.clear(lifts)
	nextBreath, folder = 0, nil
end

return Lift
