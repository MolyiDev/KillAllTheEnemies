-- The lava bursting up out of the middle of the great pool: a stepped column of it, the narrowest highest, its sides running
-- with the falls' streaks, pumped up in throbs and sinking into the bowl as that fills. Gone with the eruption.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local Bin = require(script.Parent.Bin)
local Pour = require(script.Parent.Pour)
local Tune = require(script.Parent.Tune)

local Gush = {}

-- Each step of it: how wide, how high over the lava, how long after the first, and how far off the middle.
local STEPS = table.freeze({
	table.freeze({ 14, 2.6, 0, Vector3.zero }),
	table.freeze({ 10, 6.4, 0.03, Vector3.new(0.5, 0, -0.25) }),
	table.freeze({ 6.5, 11, 0.07, Vector3.new(-0.5, 0, 0.5) }),
	table.freeze({ 3.5, 17, 0.12, Vector3.new(0.25, 0, -0.25) }),
}) :: { { any } }
-- Up in RISE, throbbing THROBS a second, and down over the rest of LASTS.
local RISE, LASTS = 0.2, 2.5
local THROBS, THROB = 2.6, 0.17
-- Its sides run down this fast; how long and wide their picture is.
local RUNS, LONG, WIDE = 26, 16, 6
local SIDES = { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right }

type TStep = { Part: Part, Skins: { Texture } }

local folder: Instance? = nil
local steps: { TStep } = {}
local middle = Vector3.zero
local pool: coreField.TBox? = nil

function Gush.Start(field: coreField.TField, home: Instance, clock: number)
	folder, middle = home, field.Origin
	if clock > Tune.BURST then return end
	for _, box in field.Lava do
		if box.IsFirst and middle.X > box.X0 and middle.X < box.X1 and middle.Z > box.Z0 and middle.Z < box.Z1 then
			pool = box
		end
	end
	if not pool then return end
	for index in STEPS do
		local part = Pour.NewPart("Gush", Vector3.one)
		part.Material, part.Color = Enum.Material.Neon, Tune.HOT
		local skins = {}
		for _, face in SIDES do
			local skin = Instance.new("Texture")
			skin.Face, skin.Texture = face, Tune.IMAGES.Fall
			skin.StudsPerTileU, skin.StudsPerTileV = WIDE, LONG
			skin.Parent = part
			table.insert(skins, skin)
		end
		local top = Instance.new("Texture")
		top.Face, top.Texture = Enum.NormalId.Top, Tune.IMAGES.Grow1
		top.StudsPerTileU, top.StudsPerTileV = Pour.SKIN, Pour.SKIN
		top.Parent = part
		steps[index] = { Part = part, Skins = skins }
	end
end

function Gush.Step(clock: number)
	local box = pool
	if not box or clock < Tune.BURST then return end
	local age = clock - Tune.BURST
	if age > LASTS then
		Gush.Clear()
		return
	end
	local level = Pour.PoolTop(box, clock)
	for index, step in steps do
		local spec = STEPS[index]
		local own = age - spec[3]
		if own <= 0 then continue end
		local u = math.min(own / RISE, 1)
		local down = math.clamp((own - RISE) / (LASTS - RISE - spec[3]), 0, 1)
		-- Shot up a little past itself, then lower with every throb.
		local high = spec[2] * (1 - (1 - u) ^ 3) * (1 - down ^ 1.3) ^ 1.2
		high *= 1 + THROB * math.sin(own * 2 * math.pi * THROBS - index * 0.7)
		local wide = spec[1] * (0.75 + 0.25 * u) * (1 - 0.25 * down)
		wide = math.floor(wide * 4 + 0.5) / 4
		local top = level + high
		local foot = box.Floor
		step.Part.Size = Vector3.new(wide, math.max(top - foot, 0.2), wide)
		step.Part.CFrame = CFrame.new(Vector3.new(middle.X, (top + foot) / 2, middle.Z) + spec[4])
		if step.Part.Parent == nil then step.Part.Parent = folder end
		local run = math.floor(-clock * RUNS * (0.8 + 0.15 * index) * 8) / 8 % LONG
		for _, skin in step.Skins do
			skin.OffsetStudsV = run
		end
	end
end

function Gush.Clear()
	for _, step in steps do
		Bin.Throw(step.Part)
	end
	table.clear(steps)
	pool = nil
end

return Gush
