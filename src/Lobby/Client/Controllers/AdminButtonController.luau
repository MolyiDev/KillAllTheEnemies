-- The admin panel in the lobby (GlobalClient's AdminController): one of the lobby's screens, opened in place of the one
-- up and covering the HUD as they do, its button alone on the top bar's left, stepping aside with the bar's others. The
-- level plate stops short of it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local AdminController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AdminController)
local LobbyController = require(script.Parent.LobbyController)
local panelTop = require(script.Parent.Parent.Utils.panelTop)

local AdminButtonController = {}

AdminButtonController.OnStart = function()
	LobbyController.AddScreen({ IsOpen = AdminController.IsOpen, Close = AdminController.Close })
	AdminController.SetPlace({
		IsIconShown = LobbyController.IsTopbarShown,
		Open = function()
			LobbyController.SwapTo(AdminController.Open, AdminController.IsOpen)
		end,
		TopReach = panelTop.Reach,
	})

	-- The button comes with the server's word, before or after this.
	local function clearPlate()
		LobbyController.SetTopbarLeft(AdminController.IconRight())
	end
	AdminController.IconMoved:Connect(clearPlate)
	clearPlate()
end

return Ignis.Register(AdminButtonController)
