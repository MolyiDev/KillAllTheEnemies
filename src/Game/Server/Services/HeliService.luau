-- The extraction aircraft on the server (HeliCore, HeliController): it brings the squad in as a run starts, and takes
-- whoever extracts out after a boss. Each scene holds the match while it plays (CutsceneService) and is drawn on every
-- client with copies of the bodies in it, so the bodies themselves only have to stand where the scene leaves them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(ServerScriptService.GlobalServer.Network)
local CutsceneService = require(script.Parent.CutsceneService)
local HeliCore = require(ReplicatedStorage.Shared.Core.HeliCore)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkCutscenes = Network.Server.Cutscenes

local HeliService = {}

-- (players), as the extraction's scene lets the match go, run out or skipped: those of them still here.
HeliService.OnExtractionDone = Signal.new()

-- The players the extraction playing is for; nil with none playing.
local extracting: { Player }? = nil

-- The landing frame on the placed map's helipad; nil on a map without one.
function HeliService.Landing(): CFrame?
	return HeliCore.FindLanding(Workspace:FindFirstChild("Arena"))
end

-- Brings `players` in (in their slots' order): each body is stood where its slot's walk off the ramp ends, and the
-- arrival plays for everybody. False on a map with no helipad, where they spawn as they are.
function HeliService.Arrive(players: { Player }): boolean
	local landing = HeliService.Landing()
	if not landing or #players == 0 then return false end
	for i, player in players do
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if not character or not root or not root:IsA("BasePart") then continue end
		-- By the root: a body loaded from a description pivots on its Head.
		local fromRoot = root.CFrame:ToObjectSpace(character:GetPivot())
		character:PivotTo(HeliCore.StandFrame(landing, i, #players) * fromRoot)
	end

	ServerNetworkCutscenes.Arrival.FireAll(players)
	CutsceneService.Play(HeliCore.ARRIVAL_SECONDS)
	return true
end

-- Lands for `players` (in their slots' order) and takes them out: the scene plays for everybody, and once it lets the
-- match go OnExtractionDone tells who went. With no helipad there is no scene: they go at once.
function HeliService.Extract(players: { Player })
	if #players == 0 then return end
	if not HeliService.Landing() then
		HeliService.OnExtractionDone:Fire(players)
		return
	end

	ServerNetworkCutscenes.Extraction.FireAll(players)
	CutsceneService.Play(HeliCore.EXTRACTION_SECONDS)
	-- After Play: a scene it ended settles before this one is marked as playing.
	extracting = players
end

HeliService.OnPlayerDisconnected = function(player: Player)
	local list = extracting
	if not list then return end
	local index = table.find(list, player)
	if index then table.remove(list, index) end
end :: TPlayerEvents.OnPlayerDisconnected

CutsceneService.OnEnded:Connect(function()
	local list = extracting
	if not list then return end
	extracting = nil
	local here = table.create(#list)
	for _, player in list do
		if player.Parent == Players then here[#here + 1] = player end
	end

	HeliService.OnExtractionDone:Fire(here)
end)

return Ignis.Register(HeliService)
