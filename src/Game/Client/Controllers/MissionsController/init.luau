-- The run's mission as this client shows it (MissionsService): what it is and how far it has got, for the HUD's goal
-- (HudController/MissionPanel), and one kind a mission (Kinds/*, answering Types.luau) that draws its pieces on the map.
-- GOOBER says its chapter's lines over the HUD as the run takes it on and as it is done (TMission.Brief, Debrief).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local DialogueController = require(script.Parent.DialogueController)
local Crystals = require(script.Kinds.Crystals)
local Drill = require(script.Kinds.Drill)
local Types = require(script.Types)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local TData = require(ReplicatedStorage.Types.TData)

local ServerNetworkMissions = NetworkMeta.Server.Missions

local MissionsController = {}

-- What the server last said: the mission's data Id (0 for none), how many are done of its Count, the wave its next stage
-- comes on at the earliest (0 while one is on or none is left), whether it is done, and the Gems it pays whoever a pod
-- takes home with it done.
MissionsController.State = {
	Id = 0,
	Done = 0,
	NextRound = 0,
	IsDone = false,
	Gems = 0,
}

-- (), as the run takes a mission on; and as it is done.
MissionsController.OnBegun = Signal.new()
MissionsController.OnDone = Signal.new()
-- (its TStageBar), as a stage comes on; and (its bar, whether it is done), as it ends.
MissionsController.OnStageStarted = Signal.new()
MissionsController.OnStageEnded = Signal.new()

local state = MissionsController.State
local KINDS: { Types.TMissionKind } = { Crystals, Drill }
-- The stage the HUD's plate is on: the last to come, whichever mission's.
local stage: Types.TStageBar = KINDS[1].Bar
-- GOOBER's line still to say, until the HUD it stands over is up: a scene hides it, and has its letterbox for lines of
-- its own.
local line: TData.TMissionLine? = nil

local function noBar(): number
	return 0
end

local function sayLine()
	local said = line
	if not said or UiFade.IsHidden() then return end
	line = nil
	DialogueController.Begin(noBar, true)
	DialogueController.Goober(said.Text, said.Mood :: any)
	uiSounds.Play("Radio")
end

local function step()
	for _, kind in KINDS do
		kind.Step()
	end
	sayLine()
end

function MissionsController.Stage(): Types.TStageBar
	return stage
end

-- Whether the run has a mission still to do: a pod taking this player home now leaves its prize behind.
function MissionsController.IsUndone(): boolean
	return state.Id ~= 0 and not state.IsDone
end

for _, kind in KINDS do
	kind.OnStarted:Connect(function()
		stage = kind.Bar
		MissionsController.OnStageStarted:Fire(stage)
	end)
	kind.OnEnded:Connect(function(isDone: boolean)
		MissionsController.OnStageEnded:Fire(kind.Bar, isDone)
	end)
end

MissionsController.OnStart = function()
	RunService.PreRender:Connect(frameLabel("MissionsController", step))
end

ServerNetworkMissions.State.On(function(id: number, done: number, nextRound: number, isDone: boolean, gems: number)
	local isNew = id ~= state.Id or done < state.Done
	local wasDone = state.IsDone
	state.Id = id
	state.Done = done
	state.NextRound = nextRound
	state.IsDone = isDone
	state.Gems = gems
	local data = DataCore.Missions.ById[id]
	if isNew then
		-- Its pieces fetched before its first stage comes: one cloned for the first time is drawn late.
		warmAssets.Mission(if data and not isDone then data.Name else nil)
		for _, kind in KINDS do
			kind.Clear()
		end
		local isBegun = id ~= 0 and not isDone
		line = if data and isBegun then data.Brief else nil
		if isBegun then MissionsController.OnBegun:Fire() end
	elseif isDone and not wasDone then
		line = if data then data.Debrief else nil
		MissionsController.OnDone:Fire()
	end
end)

return Ignis.Register(MissionsController)
