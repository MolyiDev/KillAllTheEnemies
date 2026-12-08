-- A gun model's charge windows (BlockyPack's `cells`: plain Neon parts named Charge<n>, unseen until lit), by n.
local wornLooks = require(script.Parent.wornLooks)

local chargeCells = {}

local function collect(instances: { Instance }): ({ BasePart }, number)
	local cells: { BasePart } = {}
	local found = 0
	for _, instance in instances do
		local index = tonumber(string.match(instance.Name, "^Charge(%d+)$"))
		if not index or not instance:IsA("BasePart") then continue end
		cells[index] = instance
		found += 1
	end
	return cells, found
end

-- `tool`'s cells, its model's wherever it is drawn (wornLooks), as many as are there.
function chargeCells.Of(tool: Tool): { BasePart }
	return (collect(wornLooks.ToolDescendants(tool)))
end

-- `tool`'s cells once all `count` of them are there (its model may arrive after the tool), else nil.
function chargeCells.All(tool: Tool, count: number): { BasePart }?
	local cells, found = collect(wornLooks.ToolDescendants(tool))
	return if found >= count then cells else nil
end

-- The cells under `root` (a copy of a gun's model).
function chargeCells.Under(root: Instance): { BasePart }
	return (collect(root:GetDescendants()))
end

return chargeCells
