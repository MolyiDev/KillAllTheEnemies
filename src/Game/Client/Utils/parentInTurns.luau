-- A set brought into the world a part of it a frame: whole, a few hundred parts and their pictures were 60 to 90 ms of
-- one phone's frame, on the cut they were for.

-- Instances given their place a frame. A model with more is taken apart and put back together where it stands.
local MOST = 70

-- One that is animated goes in whole: out of its model, its joints and its tracks are lost.
local function isRig(item: Instance): boolean
	return item:FindFirstChildOfClass("Humanoid") ~= nil or item:FindFirstChildOfClass("AnimationController") ~= nil
end

-- Puts `root` under `parent`, `pause` called between two parts of it (coroutine.yield, from a job stepped a frame).
local function parentInTurns(root: Instance, parent: Instance, pause: () -> ())
	local placed = 0
	local function place(item: Instance, into: Instance)
		local size = #item:GetDescendants() + 1
		if size > MOST and not isRig(item) then
			local primary = if item:IsA("Model") then item.PrimaryPart else nil
			local pieces = item:GetChildren()
			for _, piece in pieces do
				piece.Parent = nil
			end
			item.Parent = into
			for _, piece in pieces do
				place(piece, item)
			end
			if primary then (item :: Model).PrimaryPart = primary end
			return
		end
		if placed > 0 and placed + size > MOST then
			pause()
			placed = 0
		end
		item.Parent = into
		placed += size
	end
	place(root, parent)
end

return parentInTurns
