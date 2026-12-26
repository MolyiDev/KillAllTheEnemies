-- The run's mission as this client shows it (MissionsService): what it is and how far it has got, for the HUD's goal
-- (HudController/MissionPanel), and one kind a mission (Kinds/*, answering Types.luau) that draws its pieces on the map.
-- What a mission or an event asks of this player is shown on the floor (Utils/goalGuide), told here when it may be.
-- GOOBER says its chapter's lines over the HUD as the run takes it on and as it is done (TMission.Brief, Debrief).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local DialogueController = require(script.Parent.DialogueController)
local MatchController = require(script.Parent.MatchController)
local PieceEvents = require(script.PieceEvents)
local Bravo = require(script.Kinds.Bravo)
local Crystals = require(script.Kinds.Crystals)
local Drill = require(script.Kinds.Drill)
local TRex = require(script.Kinds.TRex)
local Types = require(script.Types)
local bravoAllies = require(script.Parent.Parent.Utils.bravoAllies)
local goalGuide = require(script.Parent.Parent.Utils.goalGuide)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local CharacterController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CharacterController)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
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

-- (), after anything of State has changed.
MissionsController.OnChanged = Signal.new()
-- (), as the run takes a mission on, once its first wave is open (the server says it as the squad lands); and as it is done.
MissionsController.OnBegun = Signal.new()
MissionsController.OnDone = Signal.new()
-- (its TStageBar), as a stage comes on; and (its bar, whether it is done), as it ends.
MissionsController.OnStageStarted = Signal.new()
MissionsController.OnStageEnded = Signal.new()

-- (at): the last of Bravo's four is out, Kane and Doc's palms met there.
MissionsController.OnReunited = Bravo.OnReunited

local state = MissionsController.State
local KINDS: { Types.TMissionKind } = { Crystals, Drill, Bravo, TRex }
-- What the HUD's plate reads before a mission is told of (Goal).
local NO_GOAL = table.freeze({ Id = 0, Done = 0, NextRound = 0, IsDone = false, Gems = 0 })
-- A mission taken on and not told of yet.
local isTold = true
-- The stage the HUD's plate is on: the last to come, whichever mission's.
local stage: Types.TStageBar = KINDS[1].Bar
-- GOOBER's line still to say, until the HUD it stands over is up: a scene hides it, and has its letterbox for lines of
-- its own.
local line: TData.TMissionLine? = nil
-- He speaks this long after it is: his face and letters are built then, and the HUD's own return is a phone's long frame.
local SAY_AFTER = 0.35
local hudUpAt = math.huge

local function noBar(): number
	return 0
end

local function sayLine()
	local said = line
	if not said or UiFade.IsHidden() then
		hudUpAt = math.huge
		return
	end
	local now = os.clock()
	hudUpAt = math.min(hudUpAt, now)
	if now - hudUpAt < SAY_AFTER then return end
	line = nil
	DialogueController.Begin(noBar, true)
	DialogueController.Goober(said.Text, said.Mood :: any)
	uiSounds.Play("Radio")
end

-- The run's first wave is open, or a later one is counted down to.
local function isRunOpen(): boolean
	return MatchController.Round > 1 or (MatchController.Round == 1 and not MatchController.IsPreparing)
end

-- The mission is said as the first wave opens: the landing before it is the pods' and its opening scene's.
local function tellBegun()
	if isTold or not isRunOpen() then return end
	isTold = true
	local data = DataCore.Missions.ById[state.Id]
	line = if data then data.Brief else nil
	MissionsController.OnBegun:Fire()
end

local function step()
	tellBegun()
	for _, kind in KINDS do
		kind.Step()
	end
	sayLine()
end

function MissionsController.Stage(): Types.TStageBar
	return stage
end

-- The run's mission, nil for none.
function MissionsController.DataOf(): TData.TMission?
	return DataCore.Missions.ById[state.Id]
end

-- What the HUD's plate shows of it: State, once it has been told of.
function MissionsController.Goal(): typeof(state)
	return if isTold then state else NO_GOAL
end

-- What the missions stand on the map is out of sight (a story scene plays on its ground), or back.
function MissionsController.SetHidden(isHidden: boolean)
	for _, kind in KINDS do
		local hide = kind.SetHidden
		if hide then hide(isHidden) end
	end
end

-- Bravo's four, once out (Utils/bravoAllies), for the scenes that play with them: out of sight while a scene shows them
-- elsewhere, and back; each one's live body; stood where a scene leaves them; and gone home for good.
function MissionsController.SetBravoHidden(isHidden: boolean)
	bravoAllies.SetHidden(isHidden)
end

function MissionsController.BravoBody(who: number): Model?
	return bravoAllies.Live(who)
end

function MissionsController.StandBravo(who: number, feet: Vector3, yaw: number)
	bravoAllies.Stand(who, feet, yaw)
end

function MissionsController.ClearBravo()
	bravoAllies.Clear()
	bravoAllies.SetHidden(false)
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

-- This player's body while it stands: down, there is nowhere to go.
goalGuide.Context.RootOf = function(): BasePart?
	local entity = getCharacterEntityFromPlayer(Players.LocalPlayer)
	return if entity and World:has(entity, Tags.Alive) then World:get(entity, Components.HumanoidRootPart) else nil
end
-- Never over a scene, the results, a boss (he is the danger then, and the missions ease off) or a rest about to open.
goalGuide.Context.IsFree = function(): boolean
	return not UiFade.IsHidden()
		and MatchController.IsRunning
		and not MatchController.IsEnded
		and not MatchController.IsRestOwed
		and MatchController.BossDataId == 0
end
goalGuide.Context.IsSelf = function(attackerId: number): boolean
	return attackerId ~= 0 and attackerId == CharacterController.GetLocalCharacterId()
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
	PieceEvents.Mission = if data then data.Name else ""
	if isNew then
		-- Its pieces fetched before its first stage comes: one cloned for the first time is drawn late.
		warmAssets.Mission(if data and not isDone then data.Name else nil)
		for _, kind in KINDS do
			kind.Clear()
		end
		line = nil
		isTold = id == 0 or isDone
	elseif isDone and not wasDone then
		line = if data then data.Debrief else nil
		MissionsController.OnDone:Fire()
	end
	MissionsController.OnChanged:Fire()
end)

return Ignis.Register(MissionsController)
