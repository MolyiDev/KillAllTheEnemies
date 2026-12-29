-- The map's own sea become lava (the field's Sea, stage 4): one sheet in the water's place. A black crust sets over it, then its cracks light up from under,
-- and it lies there darker and slower than any lava on land, so what burns is still told from what is only far away.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local MapParts = require(script.Parent.Parent.MapParts)
local Pour = require(script.Parent.Pour)
local Tune = require(script.Parent.Tune)

local Sea = {}

-- Over the water while it comes; how thick it is.
local OVER, DEEP = 0.04, 0.4
-- The crust sets in the first of these, its cracks light up in the second, on so many steps each.
local SETS, LIGHTS, STEPS = 2, 3.4, 14
local BLACK = Color3.fromRGB(12, 6, 7)
-- How far from cold to the lava's own glow it stays.
local GLOWS = 0.3
-- Its picture this much larger than the lava's on land: nobody is nearer than the shore.
local WIDE = 3
-- It slides this many studs a second, a pixel of it at a time.
local SLIDES, PIXEL = 0.5, 0.25

local sheet: Part? = nil
local skin: Texture? = nil
local home: Instance? = nil
local at = 0
local step = -1
local slid = 0

function Sea.Start(field: coreField.TField, folder: Instance, clock: number)
	local row = field.Sea
	if not row then return end
	home, at, step, slid = folder, row.At, -1, 0
	local part = Pour.NewPart("CoreSea", Vector3.new(row.Size, DEEP, row.Size))
	part.CFrame = CFrame.new(row.Middle.X, row.Top + OVER - DEEP / 2, row.Middle.Z)
	part.Material, part.Color, part.Transparency = Enum.Material.Neon, BLACK, 1
	local made = Instance.new("Texture")
	made.Name, made.Face, made.Texture, made.Transparency = "Skin", Enum.NormalId.Top, Tune.IMAGES.Low, 1
	made.StudsPerTileU, made.StudsPerTileV = Pour.SKIN * WIDE, Pour.SKIN * WIDE
	made.Parent = part
	sheet, skin = part, made
	Sea.Step(clock)
end

local function takeWater()
	for _, part in MapParts.Of("Backdrop") do
		if part.Name == "Water" then MapParts.Out(Tune, part) end
	end
end

function Sea.Step(clock: number)
	local part, laid = sheet, skin
	if not part or not laid or clock < at then return end
	if step < STEPS * 2 then
		local set = math.clamp((clock - at) / SETS, 0, 1)
		local lit = math.clamp((clock - at - SETS) / LIGHTS, 0, 1)
		local now = math.floor(set * STEPS) + math.floor(lit * lit * STEPS)
		if now == step then return end
		step = now
		if not part.Parent then part.Parent = home end
		local clear = 1 - math.floor(set * STEPS) / STEPS
		part.Transparency, laid.Transparency = clear, clear
		part.Color = BLACK:Lerp(Tune.EMBER:Lerp(Tune.WARM, GLOWS), math.floor(lit * lit * STEPS) / STEPS)
		if set >= 1 then takeWater() end
		return
	end
	-- Dead lava slides no more.
	if Tune.Stage > 4 then return end
	local now = math.floor((clock - at) * SLIDES / PIXEL)
	if now == slid then return end
	slid = now
	laid.OffsetStudsV = now * PIXEL % (Pour.SKIN * WIDE)
	Pour.Writes += 1
end

function Sea.Clear()
	sheet, skin, home = nil, nil, nil
end

return Sea
