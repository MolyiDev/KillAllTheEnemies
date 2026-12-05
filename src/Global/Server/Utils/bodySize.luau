-- A character's size, times an avatar's own (a class's TClass.BodySize): Model:ScaleTo on the server, which every
-- client sees. What a client hangs on the body itself (worn pieces, the pose's joints) follows the root's size there.
local bodySize = {}

local SAME = 1e-3

-- `character` at `size` times an avatar's own. Everything in it grows with it, a held Tool too.
-- **Only for a body that may be snapped back a step: as it loads, or as its class changes.** ScaleTo writes every
-- part's place from this side's copy of the body, a few frames old, and the body's own client takes that for a move:
-- scaled in steps through Frenzy's leap, the body never left the floor it was cast from, and a walking one went
-- backwards (measured in the range, 2026-12-05; scaling about the root, as here, changed nothing). A growth that
-- plays while the body moves is each client's own (GlobalClient/Utils/bodyScale).
-- Scaled about the root, so the body grows from its middle, and the walk and the jump are put back as they were:
-- ScaleTo grows those too, and they are the client's to set (TimeController).
function bodySize.Set(character: Model, size: number)
	if math.abs(character:GetScale() - size) < SAME then return end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	local walk = if humanoid then humanoid.WalkSpeed else 0
	local jumpPower = if humanoid then humanoid.JumpPower else 0
	local jumpHeight = if humanoid then humanoid.JumpHeight else 0
	local primary = character.PrimaryPart
	if root and root:IsA("BasePart") then character.PrimaryPart = root end

	character:ScaleTo(size)

	character.PrimaryPart = primary
	if not humanoid then return end
	humanoid.WalkSpeed = walk
	humanoid.JumpPower = jumpPower
	humanoid.JumpHeight = jumpHeight
end

function bodySize.Of(character: Model): number
	return character:GetScale()
end

-- `tool`, built for an avatar's own size, at the size of `character`, who is about to hold it: ScaleTo scales what is
-- in the model when it is called, never a child added after. A Tool's own scale is multiplied by its holder's, so it
-- is given back right when the body shrinks with it in hand.
function bodySize.Fit(character: Model, tool: Tool)
	local size = character:GetScale()
	if math.abs(size - 1) < SAME then return end
	tool:ScaleTo(tool:GetScale() * size)
end

return bodySize
