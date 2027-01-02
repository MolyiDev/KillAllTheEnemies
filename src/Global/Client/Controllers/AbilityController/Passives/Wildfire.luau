-- Wildfire as every client sees it: a flame leaping from where each body burnt up onto the one beside it
-- (Utils/dragonFireFx, which draws the bodies alight too).
local StarterPlayer = game:GetService("StarterPlayer")
local NetworkClasses = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkClasses)
local dragonFireFx = require(script.Parent.Parent.Parent.Parent.Utils.dragonFireFx)
local Cues = require(script.Parent.Parent.Cues)
local Types = require(script.Parent.Parent.Types)

-- A chain is heard leap by leap, never more often than this.
local HEARD_GAP = 0.09

local Wildfire = {}

local heardAt = 0

NetworkClasses.Server.DragonFire.FireLeapt.On(function(froms: { Vector3 }, ids: { number })
	for index, id in ids do
		local from = froms[index]
		if from then dragonFireFx.Leap(from, id) end
	end
	local first = froms[1]
	if not first or os.clock() - heardAt < HEARD_GAP then return end
	heardAt = os.clock()
	Cues.Play("WildfireLeap", first)
end)

return Wildfire :: Types.TPassive
