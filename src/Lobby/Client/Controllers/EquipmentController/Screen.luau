--!nonstrict
-- The equipment pages on his 1920 x 1080, inside the classes screen's root: the avatar's stage (Stage) under both,
-- EQUIPMENT's grid on the left (Grid), WEARING beside the avatar and the picked piece on the right (Info), and
-- COSMETICS' locker (Locker). Drawn only while on show or leaving.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local Grid = require(script.Parent.Grid)
local HowToGear = require(script.Parent.HowToGear)
local Info = require(script.Parent.Info)
local Locker = require(script.Parent.Locker)
local Parts = require(script.Parent.Parts)
local Stage = require(script.Parent.Stage)
local Types = require(script.Parent.Types)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)

local create = vide.create
local source = vide.source

local Screen = {}

function Screen.Build(state: Types.TEquipmentState, actions: Types.TEquipmentActions): { Instance }
	local isDrawn = Parts.IsDrawn(state)
	-- Each tab's panels on a clock that runs only while they are drawn (Parts.ForMode).
	local equipmentState, isEquipmentDrawn = Parts.ForMode(state, "Equipment")
	local lockerState, isLockerDrawn = Parts.ForMode(state, "Cosmetics")

	-- The preview's own clock: seconds since the page came up, written every frame only while EQUIPMENT is drawn, for
	-- the sway of the piece on show. Its own, so the sway never keeps the gestures' clock ticking.
	local sway = source(0)
	local ticker: RBXScriptConnection? = nil
	vide.effect(function()
		local isShown = isEquipmentDrawn()
		vide.untrack(function()
			if isShown and not ticker then
				local from = UiClock.Now()
				ticker = RunService.PreRender:Connect(frameLabel("EquipmentController.Screen", function()
					sway(UiClock.Now() - from)
				end))
			elseif not isShown and ticker then
				ticker:Disconnect()
				ticker = nil
			end
		end)
	end)
	vide.cleanup(function()
		if ticker then ticker:Disconnect() end
	end)

	local function isLockerUp(): boolean
		return isDrawn() and isLockerDrawn()
	end
	local function isEquipmentUp(): boolean
		return isDrawn() and isEquipmentDrawn()
	end

	return {
		create("Frame")({
			Name = "Equipment",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = isDrawn,
			Kept.Later(function(): any
				return Stage.Build(state, actions)
			end, isDrawn),
			Kept.Later(function(): Instance
				return Grid.Build(equipmentState, actions)
			end, isEquipmentUp),
			Kept.Later(function(): Instance
				return Info.Build(equipmentState, actions, sway)
			end, isEquipmentUp),
			Kept.Later(function(): Instance
				return Locker.Build(lockerState, actions, isLockerUp)
			end, isLockerUp),
			HowToGear.Button(state, actions),
		}),
	}
end

return Screen
