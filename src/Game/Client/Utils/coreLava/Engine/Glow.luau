-- Light seen in the air: from stage 2 the violet that falls through a hole in the roof with the living crystal in it (a crystal of the field's that hangs), and the
-- light of the core standing up out of the lava (stage 4): over the hottest of it a soft upright sheet of white gold, turned to the camera, fading out as it
-- goes up. Beams with nothing on them, laid once: nothing is written after they have come.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local deepLamps = require(script.Parent.Parent.Parent.deepLamps)
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local Air = require(script.Parent.Air)
local Pour = require(script.Parent.Pour)
local Tune = require(script.Parent.Tune)
local fxBudget = require(script.Parent.Parent.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)

local Glow = {}

local UP = Vector3.yAxis
-- As many, no two nearer than APART, over lava this wide at least.
local MOST, APART, WIDE = 16, 26, 6
local HIGH = NumberRange.new(20, 38)
-- How much is seen of it at its foot.
local SEEN = 0.24
-- The hole's: from the crystal down to under the floor, so wide there and as wide again below.
local FALLS, HUNG, SPREAD, SEEN_VIOLET = 92, 22, 1.7, 0.55
local VIOLET, DEEP = Color3.fromRGB(206, 130, 255), Color3.fromRGB(120, 50, 255)
local LAMP, LAMP_RANGE, LAMP_UNDER = 0.35, 60, 20
-- The one right over the core hangs in its shaft, half way to white from the gold under it, stronger.
local CORE_LAMP, CORE_UNDER = 0.9, 7
local FOOT, TOP = Color3.fromRGB(255, 208, 150), Color3.fromRGB(255, 120, 90)
-- It comes over this long, in so many steps.
local COMES, STEPS = 2.4, 12

type TSheet = { Beam: Beam, At: number, Shown: number, Seen: number, Lamp: PointLight?, Bright: number }

local sheets: { TSheet } = {}
local coming: { TSheet } = {}
local held: { Attachment } = {}

local function newAttachment(at: Vector3): Attachment
	local attachment = Instance.new("Attachment")
	attachment.WorldCFrame = CFrame.fromMatrix(at, UP, Vector3.zAxis)
	attachment.Parent = Workspace.Terrain
	table.insert(held, attachment)
	return attachment
end

-- The giants' lamps have taken all but these (deepLamps): the lava's go first, then these.
local function hasRoom(): boolean
	return deepLamps.Held() + Air.Given <= deepLamps.MOST
end

local function giveLamps()
	local isOn = hasRoom()
	for _, sheet in sheets do
		local lamp = sheet.Lamp
		if not lamp then continue end
		local wants = isOn and sheet.Shown > 0 and sheet.Seen > 0
		if lamp.Enabled ~= wants then lamp.Enabled = wants end
	end
end

local function show(sheet: TSheet, share: number)
	local step = math.floor(math.clamp(share, 0, 1) * STEPS)
	if step == sheet.Shown then return end
	sheet.Shown = step
	local clear = 1 - sheet.Seen * step / STEPS
	sheet.Beam.Enabled = step > 0
	local lamp = sheet.Lamp
	if lamp then
		lamp.Enabled, lamp.Brightness = step > 0 and sheet.Seen > 0 and hasRoom(), sheet.Bright * step / STEPS
	end
	sheet.Beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.07, clear),
		NumberSequenceKeypoint.new(0.4, 1 - (1 - clear) * 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- One from `at`, `tall` up (down: under 0), so wide at each end.
local function lay(
	at: Vector3,
	tall: number,
	wide: number,
	broad: number,
	from: Color3,
	to: Color3,
	when: number,
	seen: number
): TSheet
	local beam = Instance.new("Beam")
	beam.Name = "CoreGlow"
	-- A Beam's Transparency is read at the ends of its segments alone: with one, both ends clear, nothing was seen of it.
	beam.FaceCamera, beam.Segments = true, 12
	beam.Texture, beam.TextureMode, beam.TextureSpeed = Tune.IMAGES.Veil, Enum.TextureMode.Stretch, 0
	beam.LightEmission, beam.LightInfluence = 0.8, 0
	beam.Color = ColorSequence.new(from, to)
	beam.Width0, beam.Width1 = wide, broad
	beam.Attachment0, beam.Attachment1 = newAttachment(at), newAttachment(at + UP * tall)
	beam.Enabled = false
	local sheet = { Beam = beam, At = when, Shown = -1, Seen = seen, Lamp = nil, Bright = LAMP }
	table.insert(sheets, sheet)
	table.insert(coming, sheet)
	return sheet
end

local function standUp(field: coreField.TField)
	local boxes = {}
	for _, box in field.Lava do
		if math.min(box.X1 - box.X0, box.Z1 - box.Z0) >= WIDE then table.insert(boxes, box) end
	end
	table.sort(boxes, function(a, b)
		return a.Heat * (a.X1 - a.X0) * (a.Z1 - a.Z0) > b.Heat * (b.X1 - b.X0) * (b.Z1 - b.Z0)
	end)
	local random = Random.new(11)
	local taken: { Vector3 } = {}
	for _, box in boxes do
		if #taken >= MOST * fxBudget.Share() then break end
		local at = Vector3.new((box.X0 + box.X1) / 2, box.Y, (box.Z0 + box.Z1) / 2)
		local isNear = false
		for _, other in taken do
			if (other - at).Magnitude < APART then
				isNear = true
				break
			end
		end
		if isNear then continue end
		table.insert(taken, at)
		local wide = math.max(box.X1 - box.X0, box.Z1 - box.Z0)
		lay(
			at,
			random:NextNumber(HIGH.Min, HIGH.Max),
			wide * 0.8,
			wide * 1.3,
			FOOT,
			TOP,
			math.max(box.At, Tune.Beats.LightFrom) + 1,
			SEEN
		)
	end
end

-- The hole's own light, in place of one of the lava's (Air): the edges of it and what fell from it catch it.
local function lampUnder(home: Instance, at: Vector3, isPlain: boolean): PointLight
	local part = Pour.NewPart("CoreGlowLamp", Vector3.one)
	part.Transparency, part.CFrame = 1, CFrame.new(at - UP * if isPlain then LAMP_UNDER else CORE_UNDER)
	local lamp = Instance.new("PointLight")
	lamp.Color = if isPlain then VIOLET else VIOLET:Lerp(Color3.new(1, 1, 1), 0.45)
	lamp.Range, lamp.Shadows, lamp.Enabled = LAMP_RANGE, false, false
	lamp.Parent = part
	part.Parent = home
	return lamp
end

function Glow.Start(field: coreField.TField, home: Instance, clock: number)
	if Tune.Stage > 1 and Tune.Stage < 5 then
		for _, hole in field.Holes do
			local sheet = lay(hole.At, -FALLS, HUNG, HUNG * SPREAD, VIOLET, DEEP, hole.When + 0.6, SEEN_VIOLET)
			-- Each in the place of one of the lava's.
			sheet.Lamp = lampUnder(home, hole.At, hole.IsOld or Tune.Stage < 4)
			if not hole.IsOld and Tune.Stage == 4 then sheet.Bright = CORE_LAMP end
			Air.Given += 1
		end
	end
	if Tune.Stage == 4 then standUp(field) end
	deepLamps.SetGiver(Glow, giveLamps)
	Glow.Step(clock)
end

function Glow.Step(clock: number)
	if Air.Given > 0 then giveLamps() end
	for index = #coming, 1, -1 do
		local sheet = coming[index]
		show(sheet, (clock - sheet.At) / COMES)
		if sheet.Shown < STEPS then continue end
		coming[index] = coming[#coming]
		coming[#coming] = nil
	end
end

-- The one that falls from a crystal at `at` is gone.
function Glow.Out(at: Vector3)
	for index = #sheets, 1, -1 do
		local sheet = sheets[index]
		local from = sheet.Beam.Attachment0
		if not from or (from.WorldPosition - at).Magnitude > 1 then continue end
		sheet.Beam.Enabled = false
		sheet.Seen = 0
		if sheet.Lamp then sheet.Lamp.Enabled = false end
	end
end

-- `share` of it gone out.
function Glow.Dim(share: number)
	if #sheets == 0 then return end
	table.clear(coming)
	for _, sheet in sheets do
		show(sheet, 1 - share)
	end
end

-- As bright as `share` of its own (Dim).
function Glow.Shine(share: number)
	for _, sheet in sheets do
		sheet.Beam.Brightness = share
	end
end

-- Seen from here on: till then the stage before stands, with its own.
function Glow.Show()
	for _, sheet in sheets do
		sheet.Beam.Parent = Workspace.Terrain
	end
end

function Glow.Clear()
	deepLamps.SetGiver(Glow, nil)
	for _, sheet in sheets do
		sheet.Beam:Destroy()
	end
	for _, attachment in held do
		attachment:Destroy()
	end
	table.clear(sheets)
	table.clear(coming)
	table.clear(held)
	Air.Given = 0
end

return Glow
