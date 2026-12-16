-- The sound of the crowd climbing out of the sand (Sounds.Horde.Rise): each type's own climb, its landings and its voice
-- in it, laid on its Spawn clip's frames (Assets/sounds/Review/Mummies/make_round5.py), so a changed clip needs its takes
-- made again. From a body's arrival, drawn or not, so one behind the camera is heard. A wave brings 20 bodies a second: a
-- few climbs are heard at once, each whole, the rest not at all.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
-- Up through PlayerScripts (this module runs there), the copy that runs (see HudController).
local GraphicsQualityController =
	require(script.Parent.Parent.Parent.GlobalClient.Controllers.GraphicsQualityController)
local bodyCues = require(script.Parent.bodyCues)

local riseCues = {}

local GROUP = "Horde.Rise"

local Tune = table.freeze({
	-- A climb this far from the camera's focus is not heard; one nearer than NEAR may take NEAR_VOICES more.
	REACH = 90,
	NEAR = 40,
	NEAR_VOICES = 1,
	-- The climbs heard at once on each graphics tier, and the least time between two starting.
	VOICES = table.freeze({ 1, 2, 3 }),
	GAP = 0.12,
})

-- The climbs heard now.
local climbs = bodyCues.New()
local lastStart = -math.huge

-- Body `instanceId` of clip set `set` begins its climb at `position`, at `now` on the enemy clock.
function riseCues.Start(instanceId: number, set: string, position: Vector3, now: number)
	if climbs.IsHeld or climbs.Live[instanceId] then return end
	-- The clock starts over with a match.
	if now < lastStart then lastStart = -math.huge end
	if now - lastStart < Tune.GAP then return end
	local distance = (position - Workspace.CurrentCamera.Focus.Position).Magnitude
	if distance > Tune.REACH then return end
	local voices = Tune.VOICES[GraphicsQualityController.Tier()]
		+ (if distance < Tune.NEAR then Tune.NEAR_VOICES else 0)
	if climbs.Count >= voices then return end

	-- None when the set has no climb of its own, or the Crowd's voices are all taken.
	local _, sound = SoundsCore.PlayWorldNamed(GROUP, set, position)
	if not sound then return end
	lastStart = now
	bodyCues.Start(climbs, instanceId, sound)
end

-- Body `instanceId` is gone: what is left of its climb with it.
function riseCues.Stop(instanceId: number)
	bodyCues.Stop(climbs, instanceId)
end

-- Once a frame: `dt` real seconds, `enemyDt` the enemies' (0 while the match is held).
function riseCues.Step(dt: number, enemyDt: number)
	bodyCues.Step(climbs, dt, enemyDt)
end

return riseCues
