-- The lava bursting up out of the middle of the great pool: a fountain of studded cubes, its foot as wide as the hole, pumped up in throbs and sinking
-- into the bowl as that fills. Gone with the eruption.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local Air = require(script.Parent.Air)
local Pour = require(script.Parent.Pour)
local Tune = require(script.Parent.Tune)
local fxBudget = require(script.Parent.Parent.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)

local Gush = {}

-- Its foot's width and its cubes' size; how high its tips are at its fullest.
local WIDE, CUBE, HIGH = 9, 3.2, 27
-- Up at once, throbbing THROBS a second, and down over LASTS; a pump of it every EVERY, COUNT cubes in its wall.
local LASTS = 2.5
local THROBS, THROB = 2.6, 0.24
-- (Half as often below High: bursts of one or two are never thinned.)
local EVERY, COUNT = 0.06, 7

local fountain: Air.TFountain? = nil
local pumpsAt = 0
local middle = Vector3.zero
local pool: coreField.TBox? = nil

function Gush.Start(field: coreField.TField, home: Instance, clock: number)
	middle = field.Origin
	if clock > Tune.BURST then return end
	for _, box in field.Lava do
		if box.IsFirst and middle.X > box.X0 and middle.X < box.X1 and middle.Z > box.Z0 and middle.Z < box.Z1 then
			pool = box
		end
	end
	if not pool then return end
	fountain = Air.NewFountain("Gush", home, WIDE, CUBE)
	pumpsAt = Tune.BURST
end

function Gush.Step(clock: number)
	local box = pool
	local made = fountain
	if not box or not made or clock < pumpsAt then return end
	local age = clock - Tune.BURST
	if age > LASTS then
		Gush.Clear()
		return
	end
	pumpsAt = clock + (if fxBudget.Share() < 1 then EVERY * 2 else EVERY)
	local down = 1 - (age / LASTS) ^ 1.3
	local power = down ^ 1.2 * (1 + THROB * math.sin(age * 2 * math.pi * THROBS))
	made.Part.Position = Vector3.new(middle.X, Pour.PoolTop(box, clock) - 0.4, middle.Z)
	Air.Pump(made, HIGH * power, COUNT * (0.45 + 0.55 * down))
end

-- (What it threw last still falls: its host goes after that.)
function Gush.Clear()
	if fountain then Debris:AddItem(fountain.Part, 2) end
	fountain = nil
	pool = nil
end

return Gush
