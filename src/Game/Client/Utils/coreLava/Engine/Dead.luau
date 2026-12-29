-- The core dead (stage 5): the light goes out from the middle of the map outward. Everything that glows on it, as it passes: the lava to a slow dark red, the
-- living crystal to grey stone, and with it the lamps, the embers and the bubbles (Air), the drift of the skins and the falls (Pour). Written on a few steps
-- each, once; after that there is nothing left to step.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local Air = require(script.Parent.Air)
local Flow = require(script.Parent.Flow)
local Glow = require(script.Parent.Glow)
local Pour = require(script.Parent.Pour)
local Sky = require(script.Parent.Sky)
local Tune = require(script.Parent.Tune)

local Dead = {}

-- It sets out this long after the stage does, goes this fast (studs a second), and a thing is out this many studs behind its front.
local FROM, PACE, BEHIND = 0.8, 34, 46
local STEPS = 6
-- What is left of the lamps, bubbles and embers, and how much of the lava's pace is lost.
local LIFE, SLOW = 0, 0.75
local STONE, DARK = Color3.fromRGB(104, 106, 118), Color3.fromRGB(70, 66, 84)
-- Frames before it looks.
local READ_AFTER = 3
-- The lava's own dark: hot from here down to there.
local COOL, WARM = Color3.fromRGB(34, 6, 3), Color3.fromRGB(74, 16, 5)

type TGlow = {
	Part: BasePart,
	Surface: SurfaceAppearance?,
	Color: Color3,
	To: Color3,
	Glow: number,
	Far: number,
	Step: number,
}

local glows: { TGlow } = {}
local far = 0
-- When the front sets out, how fast it goes, and how fast a whole of the map takes when that is asked for instead.
local from, pace = math.huge, PACE
local within: number? = nil
local bare: { { Surface: SurfaceAppearance, Part: BasePart, Color: Color3, Material: Enum.Material } } = {}
local unread: Instance? = nil
local middle = Vector3.zero
local waits = 0
-- The last embers in the air are gone too.
local isHushed = false

-- All of it that glows: read a moment after the rest was built, when the great pool is one slab again.
local function read(home: Instance, origin: Vector3)
	for _, thing in home:GetDescendants() do
		local glow: TGlow
		if thing:IsA("SurfaceAppearance") and (thing.Parent :: Instance):IsA("BasePart") then
			local part = thing.Parent :: BasePart
			glow = {
				Part = part,
				Surface = thing,
				Color = thing.Color,
				To = STONE,
				Glow = thing.EmissiveStrength,
				Far = (part.Position - origin).Magnitude,
				Step = 0,
			}
		elseif thing:IsA("BasePart") and thing.Material == Enum.Material.Neon then
			glow = {
				Part = thing,
				Surface = nil,
				Color = thing.Color,
				To = COOL:Lerp(WARM, math.clamp((thing.Color.G - 0.3) * 5, 0, 1)),
				Glow = 0,
				Far = (thing.Position - origin).Magnitude,
				Step = 0,
			}
		else
			continue
		end
		far = math.max(far, glow.Far)
		table.insert(glows, glow)
	end
end

function Dead.Start(field: coreField.TField, home: Instance)
	if Tune.Stage < 5 then return end
	unread, middle = home, field.Origin
	waits = READ_AFTER
	from, pace, within = Tune.LATER + FROM, PACE, nil
end

-- The map goes out now, as it stands: from `at` outward, all of it in `seconds` (the Core's end).
function Dead.Strike(clock: number, home: Instance, at: Vector3, seconds: number)
	Tune.Stage = 5
	unread, middle, waits = home, at, 0
	from, within = clock, math.max(seconds, 0.1)
end

-- Its paint is violet, and nothing laid over that makes it grey: the paint goes, once it is dark, and it stands in plain stone.
local function toStone(surface: SurfaceAppearance, part: BasePart)
	table.insert(bare, { Surface = surface, Part = part, Color = part.Color, Material = part.Material })
	surface.Parent = nil
	part.Material, part.Color = Enum.Material.Plastic, STONE:Lerp(Color3.new(), math.random() * 0.25)
end

-- One of the living crystals out by itself, at once.
function Dead.Quench(parts: { Instance })
	for _, part in parts do
		local surface = if part:IsA("BasePart") then part:FindFirstChildOfClass("SurfaceAppearance") else nil
		if surface then toStone(surface, part :: BasePart) end
	end
end

function Dead.Step(clock: number, dt: number)
	if Tune.Stage < 5 or clock < from then return end
	Air.Stop()
	if unread then
		waits -= 1
		if waits > 0 then return end
		read(unread, middle)
		unread = nil
		if within then pace = (far + BEHIND) / within end
	end
	local front = (clock - from) * pace
	local gone = math.clamp(front / math.max(far, 1), 0, 1)
	Pour.Lag(dt * SLOW * gone)
	Air.Life = 1 + (LIFE - 1) * gone
	Flow.Dim(gone)
	Glow.Dim(gone)
	if gone >= 1 and not isHushed then
		isHushed = true
		Air.Hush()
		Sky.Hush()
	end
	for index = #glows, 1, -1 do
		local glow = glows[index]
		local step = math.clamp(math.floor((front - glow.Far) / BEHIND * STEPS), 0, STEPS)
		if step == glow.Step then continue end
		glow.Step = step
		local u = step / STEPS
		if glow.Surface then
			glow.Surface.Color = glow.Color:Lerp(DARK, u)
			glow.Surface.EmissiveStrength = glow.Glow * (1 - u)
			if step == STEPS and glow.Surface.Parent then toStone(glow.Surface, glow.Part) end
		else
			glow.Part.Color = glow.Color:Lerp(glow.To, u)
		end
		Pour.Writes += 1
		if step < STEPS then continue end
		glows[index] = glows[#glows]
		glows[#glows] = nil
	end
end

function Dead.Clear()
	-- The shower's crystals are used again: their paint goes back.
	for _, row in bare do
		row.Part.Material, row.Part.Color = row.Material, row.Color
		row.Surface.Parent = row.Part
	end
	table.clear(bare)
	unread = nil
	table.clear(glows)
	far = 0
	isHushed = false
	from, pace, within = math.huge, PACE, nil
	Air.Life = 1
end

return Dead
