-- Where to stand as a giant's tide comes: the platforms' own tops say it all over the map (coreLava's Platforms), and the NEAREST few to this player wear
-- coreSafe's rim and arrow, till the lava is by.
local Workspace = game:GetService("Workspace")
local coreLava = require(script.Parent.coreLava)
local coreSafe = require(script.Parent.coreSafe)

local tideSafe = {}

local NEAREST = 4
-- Looked for so often; one that has it keeps it till another is this much nearer.
local LOOKS, KEEPS = 0.25, 6

local worn: { [any]: true } = {}
local nextAt, clock = 0, 0

function tideSafe.Clear()
	for group in worn do
		coreSafe.Hide(group)
	end
	table.clear(worn)
end

-- Once a frame before coreSafe.Step.
function tideSafe.Step(dt: number)
	clock += dt
	if clock < nextAt then return end
	nextAt = clock + LOOKS
	local groups, left = coreLava.Staying()
	if not groups then
		if next(worn) then tideSafe.Clear() end
		return
	end
	local camera = Workspace.CurrentCamera
	local player = if camera then camera.Focus.Position else Vector3.zero
	local rows = {}
	for _, group in groups do
		local far = ((group.At - player) * Vector3.new(1, 0, 1)).Magnitude - group.Reach
		table.insert(rows, { Group = group, Far = far - (if worn[group] then KEEPS else 0) })
	end
	table.sort(rows, function(a, b)
		return a.Far < b.Far
	end)
	local wants = {}
	for index = 1, math.min(NEAREST, #rows) do
		wants[rows[index].Group] = true
	end
	for group in worn do
		if wants[group] then continue end
		worn[group] = nil
		coreSafe.Hide(group)
	end
	for group in wants do
		if worn[group] then continue end
		worn[group] = true
		coreSafe.Show(
			group,
			{ Kind = "Platforms", Slabs = (group :: any).Slabs },
			CFrame.new((group :: any).At),
			nil,
			left
		)
	end
end

return tideSafe
