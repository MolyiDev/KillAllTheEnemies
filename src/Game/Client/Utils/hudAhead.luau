-- The HUD's pictures made ready while an opening scene hides it (UI/HeldPictures): the gun in hand, the next boss's face,
-- the mission's mark and GOOBER's own came blurred 8 to 10 s after the HUD on a phone, whose cave was loading just then.
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local GooberFace = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GooberFace)
local HeldPictures = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HeldPictures)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local MatchController = require(Players.LocalPlayer.PlayerScripts.Client.Controllers.MatchController)

local hudAhead = {}

-- HudController's ScreenGuis start with this. The squad's screen is not on the first look.
local PREFIX = "Hud"
local NOT_SHOWN = "HudSquad"
-- Not Visible, but about to be: the group a hidden HUD's pieces stand in (UiFade.Group), and the next boss's bar, which
-- a countdown keeps away until the first wave.
local SOON: { [string]: boolean } = { FadeFading = true, BossWindow = true }
-- The HUD is looked over this often (what the run writes on it changes meanwhile), for this long at most, and its pictures
-- are let go this long after it is up and its first wave open: it draws them itself by then.
local LOOK_EVERY = 1
local LONGEST = 90
local KEPT = 2

-- Adds the pictures `piece` draws to `images`, its hidden pieces left out but those in SOON.
local function gather(piece: Instance, images: { string }, seen: { [string]: boolean })
	for _, child in piece:GetChildren() do
		if not child:IsA("GuiObject") or (not child.Visible and not SOON[child.Name]) then continue end
		if child:IsA("ImageLabel") and child.Image ~= "" and not seen[child.Image] then
			seen[child.Image] = true
			table.insert(images, child.Image)
		end
		gather(child, images, seen)
	end
end

local function run()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local held: { ImageLabel } = {}
	local seen: { [string]: boolean } = {}
	local from = os.clock()
	local first = GooberFace.Pictures()
	while (not LoadingGate.IsLifted or UiFade.IsHidden() or not UiFade.IsUp()) and os.clock() - from < LONGEST do
		local images = first
		first = {}
		for _, screen in playerGui:GetChildren() do
			if string.sub(screen.Name, 1, #PREFIX) ~= PREFIX or screen.Name == NOT_SHOWN then continue end
			gather(screen, images, seen)
		end
		table.move(HeldPictures.Hold(images, HeldPictures.HUD), 1, #images, #held + 1, held)
		task.wait(LOOK_EVERY)
	end

	while MatchController.IsPreparing and os.clock() - from < LONGEST do
		task.wait(LOOK_EVERY)
	end
	task.wait(KEPT)
	HeldPictures.LetGo(held)
end

function hudAhead.Start()
	LoadingGate.OnLoaded(run)
end

return hudAhead
