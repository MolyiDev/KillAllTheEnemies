-- Which map this server plays. A reserved server runs one match, so the map its party queued for is moved once from
-- ServerStorage.Maps (a Model per MapsCore name) to Workspace.Arena, where ArenaCore bakes it. The maps live in
-- ServerStorage, not ReplicatedStorage, so a client never downloads the maps it is not playing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")
local ESoundGroups = require(ReplicatedStorage.Types.Enums.Sounds.ESoundGroups)

local arenaMap = {}

local isPlaced = false
local waiting: { thread } = {}
-- Where the map puts the trader robot's stall: each piece's pivot by its name (StallCore.PIECES), nil for a map that
-- places none.
local stallPieces: { [string]: CFrame }? = nil

-- A map's own Sounds (PirateCove's cicadas) are ambience built in Studio with no bus: one with none plays straight to
-- the output, past the volume settings (Sounds.md section 8, "What is heard first").
local function busSounds(map: Instance)
	local effects = SoundService:FindFirstChild(ESoundGroups.Effects)
	if not effects or not effects:IsA("SoundGroup") then return end
	for _, descendant in map:GetDescendants() do
		if descendant:IsA("Sound") and not descendant.SoundGroup then descendant.SoundGroup = effects end
	end
end

-- Only the first call places anything. With no such map there is no Workspace.Arena, which ArenaCore plays as a
-- flat floor.
function arenaMap.Place(mapName: string)
	if isPlaced then return end
	isPlaced = true

	local maps = ServerStorage:FindFirstChild("Maps")
	local map = if maps then maps:FindFirstChild(mapName) else nil
	if map then
		busSounds(map)
		-- Scenery outside the play area (the sea, far islands): out of the arena, so the bake's grid (the arena's
		-- bounding box) and every ray at the arena skip it, and nothing walks or stands on it.
		local backdrop = map:FindFirstChild("Backdrop")
		if backdrop then backdrop.Parent = Workspace end
		-- The trader robot's stall, placed by hand in Studio (StallCore.PIECES): only its pivots are kept, and it never
		-- stands in the arena (StallService sets it up at each rest).
		local stall = map:FindFirstChild("Stall")
		if stall then
			local pieces = {}
			for _, piece in stall:GetChildren() do
				if piece:IsA("PVInstance") then pieces[piece.Name] = piece:GetPivot() end
			end
			stallPieces = pieces
			stall:Destroy()
		end
		map.Name = "Arena"
		-- Whole on every client and never streamed out: each client bakes its own nav grid from it (TelegraphController).
		map.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		map.Parent = Workspace
	else
		warn(`[arenaMap] no ServerStorage.Maps.{mapName}: the arena is a flat floor`)
	end

	for _, thread in waiting do
		task.spawn(thread)
	end
	table.clear(waiting)
end

-- The map's own place for the trader robot's stall: each piece's pivot by its name, nil when it places none.
function arenaMap.StallPieces(): { [string]: CFrame }?
	return stallPieces
end

-- Yields until a map is placed: a character loaded sooner would miss the map's SpawnLocations.
function arenaMap.WaitAsync()
	if isPlaced then return end
	table.insert(waiting, coroutine.running())
	coroutine.yield()
end

return arenaMap
