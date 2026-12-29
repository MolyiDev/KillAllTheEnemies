-- The roof open to the night (the cave's end): all that lies over the hole the core made in it, where its crystals hung, is gone with them on this client: the
-- hole's lid of the stage's own, and the shell the map is wrapped in. What is seen through it is a night of our own, the same on every screen: a sheet of deep blue
-- high over it, a paler band across that, stars in the game's own blocks, and what light falls from it on the edges of the hole.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local MapParts = require(script.Parent.Parent.MapParts)
local Pour = require(script.Parent.Pour)
local Tune = require(script.Parent.Tune)

local Roof = {}

-- What is this near to the middle of what hangs hangs there too.
local WIDE = 13
local out: { Instance } = {}
-- How high over the hole the night is, how wide, and how the paler band lies in it.
local HIGH, BROAD, BAND, BAND_TURN = 46, 420, 34, math.rad(38)
local NIGHT, BRIGHT = Color3.fromRGB(22, 36, 64), Color3.fromRGB(38, 58, 88)
local STAR, WARM_STAR = Color3.fromRGB(214, 230, 255), Color3.fromRGB(255, 226, 196)
-- So many stars over so wide a piece of it, near the band most of them; their sizes are whole pixels' of the world's (8 a stud).
local STARS, SPREAD = 64, 96
local SIZES = { 0.5, 0.5, 0.75, 0.75, 1, 1.5 }
local LAMP, LAMP_RANGE, LAMP_UNDER = 0.45, 60, 5
local STEPS = 14

type TGlow = { Part: Part, Color: Color3 }
local glows: { TGlow } = {}
local lamp: PointLight? = nil
local from, seconds, step = 0, 0, STEPS

local function lies(part: BasePart, at: Vector3): boolean
	local half = part.Size / 2
	if part.Position.Y < at.Y then return false end
	local off = part.CFrame:PointToObjectSpace(at)
	return math.abs(off.X) < half.X and math.abs(off.Z) < half.Z
end

local function newGlow(home: Instance, name: string, size: Vector3, at: CFrame, color: Color3)
	local part = Pour.NewPart(name, size)
	part.Material, part.Color, part.CFrame = Enum.Material.Neon, Color3.new(), at
	part.Parent = home
	table.insert(glows, { Part = part, Color = color })
end

local function layNight(home: Instance, at: Vector3)
	local high = CFrame.new(at + Vector3.yAxis * HIGH)
	newGlow(home, "Night", Vector3.new(BROAD, 1, BROAD), high, NIGHT)
	local band = high * CFrame.Angles(0, BAND_TURN, 0) * CFrame.new(3, -1, 0)
	newGlow(home, "Night", Vector3.new(BAND, 1, BROAD), band, BRIGHT)
	local random = Random.new(7)
	for index = 1, STARS do
		local size = SIZES[random:NextInteger(1, #SIZES)]
		local off = random:NextNumber(-1, 1)
		-- Two of three in the band.
		local across = if index % 3 == 0
			then random:NextNumber(-SPREAD, SPREAD) / 2
			else off * math.abs(off) * BAND * 0.7
		newGlow(
			home,
			"Star",
			Vector3.new(size, 0.2, size),
			band * CFrame.new(across, -1.2, random:NextNumber(-SPREAD, SPREAD) / 2),
			if index % 5 == 0 then WARM_STAR else STAR
		)
	end
	local part = Pour.NewPart("NightLamp", Vector3.one)
	part.Transparency, part.CFrame = 1, CFrame.new(at - Vector3.yAxis * LAMP_UNDER)
	local made = Instance.new("PointLight")
	made.Color, made.Range, made.Brightness, made.Shadows = Color3.fromRGB(150, 180, 255), LAMP_RANGE, 0, false
	made.Parent = part
	part.Parent = home
	lamp = made
end

-- `home`: the stage's own things. The night comes up in `lasts` seconds (0: it is there).
function Roof.Open(field: coreField.TField, home: Instance, clock: number, lasts: number)
	if #out > 0 then return end
	-- The newest of the holes, over the great pool.
	local newest: Vector3? = nil
	for _, hole in field.Holes do
		if not hole.IsOld then newest = hole.At end
	end
	if not newest then return end
	local at: Vector3 = newest
	for _, thing in home:GetChildren() do
		local isIn = false
		if thing:IsA("Model") then
			-- A crystal, hung by its rock.
			local off = thing:GetBoundingBox().Position - at
			isIn = Vector3.new(off.X, 0, off.Z).Magnitude < WIDE
		elseif thing:IsA("BasePart") then
			isIn = lies(thing, at)
		end
		if not isIn then continue end
		table.insert(out, thing)
		thing.Parent = nil
	end
	for _, part in MapParts.Of("Backdrop") do
		if lies(part, at) then MapParts.Out(Tune, part) end
	end
	layNight(home, at)
	from, seconds, step = clock, lasts, -1
	Roof.Step(clock)
end

function Roof.Step(clock: number)
	if step >= STEPS then return end
	local u = if seconds > 0 then math.clamp((clock - from) / seconds, 0, 1) else 1
	local now = math.floor(u * STEPS)
	if now == step then return end
	step = now
	for _, glow in glows do
		glow.Part.Color = Color3.new():Lerp(glow.Color, now / STEPS)
	end
	if lamp then lamp.Brightness = LAMP * now / STEPS end
	Pour.Writes += #glows + 1
end

function Roof.Clear()
	table.clear(glows)
	lamp, step = nil, STEPS
	for _, thing in out do
		thing:Destroy()
	end
	table.clear(out)
end

return Roof
