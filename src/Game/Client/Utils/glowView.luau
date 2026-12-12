-- Whether a light standing in the world is seen this frame (after BCL's GroundGlow): within NEAR of the eye whichever
-- way it faces (turning round would show it at once), or within FAR (by the graphics scale) and inside the view, taken
-- MARGIN degrees past the screen's corner. One that is not seen writes nothing and births nothing (relicDrops,
-- relicShow). Read the camera once a frame with Frame, then ask IsSeen per light; the view is one table, filled again
-- by each Frame.
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)

local glowView = {}

local Tune = table.freeze({
	NEAR = 18,
	FAR = 110,
	MARGIN = 12,
})

export type TView = {
	Eye: Vector3,
	Look: Vector3,
	-- The view cone's cosine, squared, and the squared distances, so asking takes no root.
	CosSquared: number,
	NearSquared: number,
	FarSquared: number,
}

local current: TView = {
	Eye = Vector3.zero,
	Look = -Vector3.zAxis,
	CosSquared = 1,
	NearSquared = Tune.NEAR * Tune.NEAR,
	FarSquared = 0,
}

-- This frame's view through `camera`.
function glowView.Frame(camera: Camera): TView
	local frame = camera.CFrame
	local cos = math.cos(math.rad(camera.DiagonalFieldOfView * 0.5 + Tune.MARGIN))
	local far = Tune.FAR * fxBudget.Scale()
	current.Eye = frame.Position
	current.Look = frame.LookVector
	current.CosSquared = cos * cos
	current.FarSquared = far * far
	return current
end

-- Whether a light standing at `at` is seen in `view`.
function glowView.IsSeen(view: TView, at: Vector3): boolean
	local away = at - view.Eye
	local squared = away:Dot(away)
	if squared < view.NearSquared then return true end
	if squared >= view.FarSquared then return false end
	local along = away:Dot(view.Look)
	return along > 0 and along * along > view.CosSquared * squared
end

return glowView
