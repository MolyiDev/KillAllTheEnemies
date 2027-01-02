-- The living crystal's lightning (stage 4): now and then a violet bolt between the pieces that hang in the air, or down from the dark onto one. DRAWN, a picture
-- of a bolt on a Beam, another at each of its flashes (VFX.md 13, 54), with the whole map a shade brighter for the instant. Far over the play, and it hits nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local Light = require(script.Parent.Parent.Light)
local Heard = require(script.Parent.Heard)
local Tune = require(script.Parent.Tune)
local fxBudget = require(script.Parent.Parent.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)

local Bolts = {}

-- Between two, and how many of it are told at once (a bolt and its fork).
local EVERY = NumberRange.new(3.5, 8)
local MOST = 2
-- A bolt's flashes: from when, which are lit, and how bright it leaves the map.
local FLASHES = table.freeze({
	table.freeze({ 0, 1 }),
	table.freeze({ 0.07, 0 }),
	table.freeze({ 0.13, 0.75 }),
	table.freeze({ 0.21, 0.35 }),
	table.freeze({ 0.3, 0 }),
}) :: { { number } }
local BLINK = 0.16
-- From this high over what it strikes, as wide as this share of its length.
local HIGH, WIDE = 95, 0.16
local WHITE, LILAC = Color3.fromRGB(255, 250, 255), Color3.fromRGB(190, 120, 255)

-- No bolt passes this near the player's eye (studs, over its own half width): one that did was a white sheet over the whole view, and hid the fight.
local CLEAR = 60
-- So many places are tried for one that keeps off it; with none only the light of it is seen.
local TRIES = 6

type TBolt = { Beam: Beam, From: Attachment, To: Attachment, At: number, Step: number }

local bolts: { TBolt } = {}
local ends: { Vector3 } = {}
local nextAt = 0
local random = Random.new()

function Bolts.Start(field: coreField.TField, clock: number)
	if Tune.Stage ~= 4 then return end
	for _, row in field.Lifted do
		local first = row.parts[1]
		if not first then continue end
		local rest = CFrame.new(unpack(row.rest, 1, 12))
		table.insert(ends, rest * Vector3.new(first.at[1], first.at[2], first.at[3]))
	end
	for _, row in field.Arches do
		table.insert(
			ends,
			Vector3.new((row.from[1] + row.to[1]) / 2, row.from[2] + row.high, (row.from[3] + row.to[3]) / 2)
		)
	end
	for index = 1, MOST do
		local from, to = Instance.new("Attachment"), Instance.new("Attachment")
		from.Parent, to.Parent = Workspace.Terrain, Workspace.Terrain
		local beam = Instance.new("Beam")
		beam.Name = "CoreBolt"
		beam.TextureMode, beam.TextureLength, beam.TextureSpeed = Enum.TextureMode.Stretch, 1, 0
		beam.FaceCamera, beam.Segments = true, 1
		beam.LightEmission, beam.LightInfluence, beam.Brightness = 1, 0, 2.4
		beam.Attachment0, beam.Attachment1, beam.Enabled = from, to, false
		beam.Parent = Workspace.Terrain
		bolts[index] = { Beam = beam, From = from, To = to, At = -10, Step = 0 }
	end
	nextAt = clock + 3
end

local function isClear(from: Vector3, to: Vector3): boolean
	local camera = Workspace.CurrentCamera
	if not camera then return true end
	local eye, way = camera.CFrame.Position, to - from
	local along = math.clamp((eye - from):Dot(way) / math.max(way:Dot(way), 1), 0, 1)
	return (from + way * along - eye).Magnitude > CLEAR + way.Magnitude * WIDE / 2
end

local function strike(clock: number)
	local to = ends[random:NextInteger(1, #ends)]
	for _ = 1, TRIES do
		if isClear(to + Vector3.yAxis * HIGH, to) then break end
		to = ends[random:NextInteger(1, #ends)]
	end
	Heard.Bolt(to)
	local other = ends[random:NextInteger(1, #ends)]
	for index, bolt in bolts do
		local from = if index == 2 and other ~= to
			then other
			else to + Vector3.new(random:NextNumber(-30, 30), HIGH, random:NextNumber(-30, 30))
		if index == 2 and random:NextNumber() < 0.4 or not isClear(from, to) then continue end
		bolt.From.WorldPosition, bolt.To.WorldPosition = from, to
		local wide = (from - to).Magnitude * WIDE
		bolt.Beam.Width0, bolt.Beam.Width1 = wide, wide
		bolt.At, bolt.Step = clock + (index - 1) * 0.1, 0
	end
end

function Bolts.Step(clock: number)
	if #bolts == 0 or #ends == 0 then return end
	if clock >= nextAt then
		nextAt = clock + random:NextNumber(EVERY.Min, EVERY.Max) / math.max(fxBudget.Scale(), 0.4)
		strike(clock)
	end
	for index, bolt in bolts do
		local flash = FLASHES[bolt.Step + 1]
		if not flash or clock < bolt.At + flash[1] or bolt.At < 0 then continue end
		bolt.Step += 1
		local lit = flash[2]
		bolt.Beam.Enabled = lit > 0
		if index == 1 then Light.Blink(BLINK * lit) end
		if lit == 0 then continue end
		local images = Tune.IMAGES.Bolts
		bolt.Beam.Texture = images[random:NextInteger(1, #images)]
		bolt.Beam.Color = ColorSequence.new(LILAC:Lerp(WHITE, lit))
		bolt.Beam.Transparency = NumberSequence.new(0.5 * (1 - lit))
	end
end

-- The one that is lit goes out.
function Bolts.Rest()
	if #bolts > 0 then Light.Blink(0) end
	for _, bolt in bolts do
		bolt.Beam.Enabled = false
		bolt.Step = #FLASHES
	end
end

function Bolts.Clear()
	if #bolts > 0 then Light.Blink(0) end
	for _, bolt in bolts do
		bolt.Beam:Destroy()
		bolt.From:Destroy()
		bolt.To:Destroy()
	end
	table.clear(bolts)
	table.clear(ends)
end

return Bolts
