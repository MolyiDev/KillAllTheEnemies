-- The conch command console on the client: its lifecycle, and the open key once the server has granted a role.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local Conch = require(ReplicatedStorage.Packages.conch)
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local ConsoleUI = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ConsoleUI)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
-- Registers the server commands' argument types here too, so their replicated commands resolve.
require(ReplicatedStorage.Types.CommandTypes)

local ConsoleController = {}

-- What the server gave this player: nil for no console, else whether they hold the developer's permission (false: the
-- moderator's alone). OnAccess fires as it comes; the admin panel (AdminController) opens to the same players.
ConsoleController.IsDeveloper = nil :: boolean?
ConsoleController.OnAccess = Signal.new()

local OPEN_KEY = Enum.KeyCode.Backquote

local isBound = false
local stopPseudo: (() -> ())? = nil

Conch.register_default_commands()
Conch.initiate_default_lifecycle()

-- Every screen in the pseudo-language, the engine's own translation rewritten as it would draw it (UI.md, "Words in
-- every language"). Screens built before it keep their measures: open them again.
Conch.register("pseudo", {
	permissions = {},
	description = "Show every word in the pseudo-language (40% longer, accented), to see what leaves its space.",
	arguments = function()
		return Conch.args.overload({
			{ description = "On", arguments = { Conch.args.literal("on") } },
			{
				description = "Off: the real language again (rejoin to set words already rewritten back)",
				arguments = { Conch.args.literal("off") },
			},
		})
	end,
	callback = function(word: string)
		local isOn = word == "on"
		Translate.SetPseudo(isOn)
		if stopPseudo then
			stopPseudo()
			stopPseudo = nil
		end
		if isOn then stopPseudo = Translate.SimulateEngine(Players.LocalPlayer:WaitForChild("PlayerGui")) end
		Conch.log("normal", if isOn then "Pseudo-language on." else "Pseudo-language off.")
	end,
})

-- Bound only for a player the server gave a role, so nobody else ever gets the open key.
NetworkMeta.Server.Console.AccessGranted.On(function(isDeveloper: boolean)
	if isBound then return end
	isBound = true
	ConsoleUI.bind_to(OPEN_KEY)
	ConsoleController.IsDeveloper = isDeveloper
	ConsoleController.OnAccess:Fire()
end)

return Ignis.Register(ConsoleController)
