-- What the pieces that move on their own (the Dragon's wings, tail and chest, the Slime Hat) share: how often each is
-- moved, by how far off it is seen.
local Workspace = game:GetService("Workspace")
local fxBudget = require(script.Parent.Parent.Parent.Utils.fxBudget)

-- Nearer the camera than NEAR studs (times the graphics scale) every frame; past it MIDDLE_EVERY seconds apart, past FAR
-- FAR_EVERY: a joint there moves less than a pixel in between.
local NEAR = 45
local FAR = 90
local MIDDLE_EVERY = 1 / 30
local FAR_EVERY = 1 / 15

local Living = {}

-- The seconds to move a piece by this frame, 0 to leave it as it is. `waited`: what the last calls left it owed; returns
-- what it is owed now after them.
function Living.Due(waited: number, dt: number, at: Vector3): (number, number)
	waited += dt
	local away = (at - Workspace.CurrentCamera.CFrame.Position).Magnitude
	local scale = math.max(fxBudget.Scale(), 0.5)
	local every = if away < NEAR * scale then 0 elseif away < FAR * scale then MIDDLE_EVERY else FAR_EVERY
	if waited < every then return 0, waited end
	return waited, 0
end

return Living
