-- The run's events as this client draws them (EventsService): one kind a module (Kinds/*, answering Types.luau), each
-- listening to its own network events. This owns their lifecycles and frame step, and hands each kind to the HUD by
-- name (EventsController.Treasure.Bar, EventsController.Meteor.OnEnded, ...).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local Boulder = require(script.Kinds.Boulder)
local Crusher = require(script.Kinds.Crusher)
local Drill = require(script.Kinds.Drill)
local Hunt = require(script.Kinds.Hunt)
local Meteor = require(script.Kinds.Meteor)
local Potato = require(script.Kinds.Potato)
local Siege = require(script.Kinds.Siege)
local Totem = require(script.Kinds.Totem)
local Treasure = require(script.Kinds.Treasure)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local Types = require(script.Types)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local ServerNetworkEvents = Network.Server.Events

local EventsController = {}

EventsController.Treasure = Treasure
EventsController.Totem = Totem
EventsController.Hunt = Hunt
EventsController.Meteor = Meteor
EventsController.Drill = Drill
EventsController.Crusher = Crusher
EventsController.Boulder = Boulder
EventsController.Potato = Potato
EventsController.Siege = Siege

local KINDS: { Types.TEventKind } = { Treasure, Totem, Hunt, Meteor, Drill, Potato, Boulder, Crusher, Siege }

local function step()
	for _, kind in KINDS do
		kind.Step()
	end
end

EventsController.OnStart = function()
	RunService.PreRender:Connect(frameLabel("EventsController", step))
end

-- The events running and coming next: only theirs are fetched and kept.
ServerNetworkEvents.InPlay.On(function(names: { string })
	warmAssets.Events(names)
end)

return Ignis.Register(EventsController)
