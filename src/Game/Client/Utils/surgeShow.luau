-- A surge (RoundService's director): the floor rumbles under a player for the seconds before the bodies round them
-- climb out together, the camera shaking with it for whoever stands near. The climbing out throws its own sand
-- (EnemiesController's arrivals).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local surgeShow = {}

local Tune = table.freeze({
	-- The shake at its full at the surge's player, nothing from FAR studs off; held past the climb by TAIL seconds.
	SHAKE = 1.8,
	ROUGHNESS = 0.08,
	FAR = 70,
	TAIL = 0.4,
})

-- The rumble at `feet`, and the shake for this client by its distance, over the `seconds` to the climb.
function surgeShow.Play(feet: Vector3, seconds: number)
	SoundsCore.PlayWorldNamed("Events", "BoulderRumble", feet)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local share = 1 - (camera.Focus.Position - feet).Magnitude / Tune.FAR
	if share <= 0 then return end
	CameraController.Shake(Tune.SHAKE * share, Tune.ROUGHNESS, seconds + Tune.TAIL)
end

return table.freeze(surgeShow)
