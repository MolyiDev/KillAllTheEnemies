-- Tells a player, once a visit for each, that the class or a weapon they picked is switched off live and what they play
-- in its place (the lobby's line at the top): as the loading screen lifts, and as one is switched off while they are
-- here. Nothing of theirs is gone, so it says so plainly, and never as an error. It also has LobbyController follow the
-- switches, whose main chunk has no local left to hear them itself.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local LobbyController = require(script.Parent.LobbyController)
local WeaponsController = require(script.Parent.WeaponsController)

local Tune = table.freeze({
	-- After the loading screen lifts: the HUD is in by then.
	LIFT_DELAY = 3,
	-- How long each line stays up, and the pause before the next.
	SHOWN_SECONDS = 6,
	GAP_SECONDS = 0.6,
	-- How often a line waiting for the lobby to be clear looks again.
	RETRY_SECONDS = 1,
})

local SwitchNoticeController = {}

-- What has been told this visit, by name.
local told: { [string]: boolean } = {}
local hasLifted = false
local isTelling = false

-- The next line to say and the name it is about, nil with nothing left to tell.
local function nextLine(): (string?, string?)
	local class = LobbyController.PickedOff()
	if class and not told[class.Name] then
		local played = AbilitiesCore.PlayedClass(class.Id)
		return Translate.F(
			"{class} is off for now: you play as {played}.",
			{ class = Translate.T(class.Name), played = Translate.T(played.Name) }
		),
			class.Name
	end
	for _, gun in WeaponsController.PickedOff() do
		if told[gun.Name] then continue end
		return Translate.F(
			"{gun} is off for now: you hold the {starter}.",
			{ gun = Translate.T(gun.Name), starter = Translate.T(LoadoutCore.Starters[gun.Tier].Name) }
		),
			gun.Name
	end

	return nil, nil
end

-- One line after another, each once nothing covers the lobby.
local function tell()
	if isTelling or not hasLifted then return end
	isTelling = true
	while true do
		local line, name = nextLine()
		if not line or not name then break end
		if LobbyController.IsCovered() then
			task.wait(Tune.RETRY_SECONDS)
			continue
		end
		told[name] = true
		LobbyController.ShowToast(line, Tune.SHOWN_SECONDS)
		task.wait(Tune.SHOWN_SECONDS + Tune.GAP_SECONDS)
	end
	isTelling = false
end

SwitchNoticeController.OnStart = function()
	LoadingGate.OnLifted(function()
		task.delay(Tune.LIFT_DELAY, function()
			hasLifted = true
			tell()
		end)
	end)
end

SwitchesCore.ObserveHeld(function()
	LobbyController.FollowSwitches()
	tell()
end)

return Ignis.Register(SwitchNoticeController)
