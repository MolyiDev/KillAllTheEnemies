-- The conch command console on the client: its lifecycle, and the open key once the server has granted a role.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Conch = require(ReplicatedStorage.Packages.conch)
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local ConsoleUI = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ConsoleUI)
-- Registers the server commands' argument types here too, so their replicated commands resolve.
require(ReplicatedStorage.Types.CommandTypes)

local ConsoleController = {}

-- What the server gave this player: nil for no console, else whether they hold the developer's permission (false: the
-- moderator's alone). OnAccess fires as it comes; the admin panel (AdminController) opens to the same players.
ConsoleController.IsDeveloper = nil :: boolean?
ConsoleController.OnAccess = Signal.new()

local OPEN_KEY = Enum.KeyCode.Backquote

local isBound = false

Conch.register_default_commands()
Conch.initiate_default_lifecycle()

-- Bound only for a player the server gave a role, so nobody else ever gets the open key.
NetworkMeta.Server.Console.AccessGranted.On(function(isDeveloper: boolean)
	if isBound then return end
	isBound = true
	ConsoleUI.bind_to(OPEN_KEY)
	ConsoleController.IsDeveloper = isDeveloper
	ConsoleController.OnAccess:Fire()
end)

return Ignis.Register(ConsoleController)
