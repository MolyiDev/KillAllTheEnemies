-- The local body's walk speed in the lobby, and the only one to write it for the lobby's two reasons to change it: an
-- ability running the body at a pace of its own (RangeController lays Steer.Pace here) and a body held still, on a pad
-- or behind a screen (LobbyController). Each is laid on the walk the body had before either, never on what is written now:
-- a pace of 0 (a dragon or a giant slime before its first step) would leave nothing to bring back. The walk before either is
-- what an ability works its pace out from (Steer.Walk).
local Players = game:GetService("Players")
local Steer = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AbilityController.Steer)

local bodyWalk = {}

local humanoid: Humanoid? = nil
-- The body's own walk, read each time neither is on it: the server may have set another meanwhile.
local own = 0
local pace = 1
local isHeld = false

local function setOwn(walk: number)
	own = walk
	Steer.Walk = walk
end

local function change(nextPace: number, nextHeld: boolean)
	local body = humanoid
	if body and pace == 1 and not isHeld then setOwn(body.WalkSpeed) end
	if nextPace == pace and nextHeld == isHeld then return end
	pace, isHeld = nextPace, nextHeld
	if body then body.WalkSpeed = if isHeld then 0 else own * pace end
end

-- The body's walk is `body`'s from now on, as it comes: a new body, or nil as it goes.
function bodyWalk.SetBody(body: Humanoid?)
	humanoid = body
	setOwn(if body then body.WalkSpeed else 0)
	pace, isHeld = 1, false
end

-- What the walk is multiplied by while an ability runs the body: 1 for none, 0 stands it still. Told every frame.
function bodyWalk.SetPace(nextPace: number)
	change(nextPace, isHeld)
end

-- Whether the body cannot walk whatever key is down. It stops for real, so the default Animate hears it stop and goes to idle
-- before the server anchors it: anchored still walking, the walk clip never ends.
function bodyWalk.Hold(nextHeld: boolean)
	change(pace, nextHeld)
end

return bodyWalk
