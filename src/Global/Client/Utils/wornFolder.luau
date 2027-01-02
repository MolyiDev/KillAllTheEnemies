-- The folder a copy of a body hangs its worn pieces in: beside the copy, never in it, as a player's are (wornLooks, whose
-- folder it is, so whatever covers a body's worn looks covers it). Every part of a model holding a Humanoid is one
-- FastCluster: in the copy, the Phylactery's flame (a Size write a frame) rebuilt the whole dressed avatar every frame
-- the stage was up (2.2 ms each, LibMP, 2026-12-08; performance/17). It follows the copy's Parent and goes with it.
local Players = game:GetService("Players")
local wornLooks = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wornLooks)

-- As copyCharacter names the one it brings over.
local NAME = "Equipment"

return function(copy: Model): Folder
	local found = wornLooks.Of(copy)
	if found then return found end
	local made = Instance.new("Folder")
	made.Name = NAME
	made.Parent = copy.Parent
	wornLooks.Set(copy, made)

	local isGone = false
	local follow = copy:GetPropertyChangedSignal("Parent"):Connect(function()
		if not isGone then made.Parent = copy.Parent end
	end)
	copy.Destroying:Once(function()
		isGone = true
		follow:Disconnect()
		wornLooks.Set(copy, nil)
		made:Destroy()
	end)

	return made
end
