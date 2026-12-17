-- A body's size as this client alone draws it, for a growth that plays while the body moves (an ultimate's): the
-- server's own scaling (GlobalServer/Utils/bodySize: a class's size, set as a body loads) writes every part's place
-- from its copy of the body, a few frames old, which pulls a moving body back. Here nothing leaves this client: each
-- client grows the body itself, the body's own client too, whose physics it is.
local wornLooks = require(script.Parent.wornLooks)

local bodyScale = {}

-- `character` at `size` (its Model scale: GetScale times what it should grow by). Scaled about its root, so the root
-- stays where the body's physics has it (a loaded avatar's own pivot is its Head). The walk and the jump are put back
-- as they were: ScaleTo grows those too, and TimeController is their one writer. A held tool's model drawn outside the
-- body (wornLooks) goes back in to be grown with it, for this write alone unless the body is Growing.
function bodyScale.Set(character: Model, size: number)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	local walk = if humanoid then humanoid.WalkSpeed else 0
	local jumpPower = if humanoid then humanoid.JumpPower else 0
	local jumpHeight = if humanoid then humanoid.JumpHeight else 0
	local primary = character.PrimaryPart
	if root and root:IsA("BasePart") then character.PrimaryPart = root end

	wornLooks.WithToolsIn(character, function()
		character:ScaleTo(size)
	end)

	character.PrimaryPart = primary
	if not humanoid then return end
	humanoid.WalkSpeed = walk
	humanoid.JumpPower = jumpPower
	humanoid.JumpHeight = jumpHeight
end

-- `character` grows over many frames while `isGrowing` (a Set at each step): its held tools' models stay in their Tools
-- until it is done, moved into the body once and out once instead of in and out at every step (each move puts a
-- model into a Humanoid's, whose parts are one FastCluster: performance/17).
function bodyScale.Growing(character: Model, isGrowing: boolean)
	wornLooks.KeepToolsIn(character, isGrowing)
end

return bodyScale
