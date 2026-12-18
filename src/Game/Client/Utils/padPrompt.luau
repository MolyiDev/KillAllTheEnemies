-- The weapon pad's prompt beside the pods' (the upgrade pod's, this player's rest pod), which may come down within its
-- reach: every prompt is OneGlobally on one key and the engine picks which one shows, so while a pod stands near, the
-- pad's prompt reaches only WeaponPadCore.NEAR_REACH, and in that reach the pods' prompts are off. State alone: the
-- pods write where they stand, WeaponPadController whether this player is in the pad's reach.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WeaponPadCore = require(ReplicatedStorage.Shared.Core.WeaponPadCore)

local padPrompt = {}

-- Whether this player stands in the reach of their pad's prompt, it up to be pressed: the pods' prompts are off.
padPrompt.IsInReach = false

-- Each pod's middle and how far (flat) its prompts are pressed from it, by its key.
local pods: { [string]: { At: Vector3, Reach: number } } = {}

function padPrompt.SetPod(key: string, at: Vector3, reach: number)
	pods[key] = { At = at, Reach = reach }
end

function padPrompt.ClearPod(key: string)
	pods[key] = nil
end

-- How far the pad's prompt on `spot` reaches: NEAR_REACH with a pod's prompts reaching into its whole reach.
function padPrompt.ReachAt(spot: Vector3): number
	for _, pod in pods do
		local away = pod.Reach + WeaponPadCore.REACH
		local dx, dz = pod.At.X - spot.X, pod.At.Z - spot.Z
		if dx * dx + dz * dz < away * away then return WeaponPadCore.NEAR_REACH end
	end
	return WeaponPadCore.REACH
end

return padPrompt
