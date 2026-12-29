-- Which map this server plays. A reserved server runs one match, so the map its party queued for is moved once from
-- ServerStorage.Maps (a Model per MapsCore name) to Workspace.Arena, where ArenaCore bakes it. The maps live in
-- ServerStorage, not ReplicatedStorage, so a client never downloads the maps it is not playing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")
local MapCrystalsCore = require(ReplicatedStorage.Shared.Core.MapCrystalsCore)
local mapLight = require(script.Parent.mapLight)
local mapRoom = require(script.Parent.mapRoom)
local ESoundGroups = require(ReplicatedStorage.Types.Enums.Sounds.ESoundGroups)

local arenaMap = {}

local isPlaced = false
-- The map that stands (MapsCore), nil with none placed or none of its name.
local placedName: string? = nil
local waiting: { thread } = {}
-- Where the map puts the trader robot's stall: each piece's pivot by its name (StallCore.PIECES), nil for a map that
-- places none.
local stallPieces: { [string]: CFrame }? = nil

-- The places the map keeps for what comes down to it (tools/maps/places.luau): each one's middle on the floor, turned as what
-- stands there, by its name. Empty on a map that keeps none.
local places: { [string]: CFrame } = {}
-- Those of the upgrade pod's given up: the ground is no longer there (DeepService).
local givenUp: { [string]: true } = {}
-- How far from there the stall and the pods before it are set up now (MoveStall).
local stallBy = Vector3.zero
-- Whether what comes to them drills in through a roof and out through the floor (tools/maps/bores.luau).
local isRoofed = false
-- The floor held for good, so nothing is ever set down on it: round each of the upgrade pod's places and, as one, round all
-- the pods' (PODS past the furthest pod's middle), with their prompts' reach past that.
local UPGRADE_RADIUS, UPGRADE_REACH = 12, 18
local PODS_RADIUS, PODS_REACH = 8, 16
local STALL_RADIUS = 26

-- A map's own Sounds (PirateCove's cicadas) are ambience built in Studio with no bus: one with none plays straight to
-- the output, past the volume settings (Sounds.md section 8, "What is heard first").
local function busSounds(map: Instance)
	local beds = SoundService:FindFirstChild(ESoundGroups.Beds, true)
	if not beds or not beds:IsA("SoundGroup") then return end
	for _, descendant in map:GetDescendants() do
		if descendant:IsA("Sound") and not descendant.SoundGroup then descendant.SoundGroup = beds end
	end
end

-- Nothing listens for a touch on the map, and a part left able to be touched is one more pair the physics looks at for
-- every body moving by it, at each of a phone's 16 steps a frame (1,270 of the Spider Cave's, 2026-12-25).
local function stopTouches(map: Instance)
	for _, descendant in map:GetDescendants() do
		if descendant:IsA("BasePart") then descendant.CanTouch = false end
	end
end

local function hold(key: string, at: Vector3, radius: number, reach: number?)
	mapRoom.Hold(key, vector.create(at.X, at.Y, at.Z), radius, reach)
end

local function isPod(name: string): boolean
	return string.match(name, "^%a+") == "Pod"
end

-- The floor under all the pods' places, as one.
local function holdPods()
	local pods: { Vector3 } = {}
	local podsAt = Vector3.zero
	for name, frame in places do
		if not isPod(name) then continue end
		table.insert(pods, frame.Position)
		podsAt += frame.Position
	end
	if #pods == 0 then return end
	podsAt /= #pods
	local furthest = 0
	for _, at in pods do
		furthest = math.max(furthest, (at - podsAt).Magnitude)
	end
	hold("PlacePods", podsAt + stallBy, furthest + PODS_RADIUS, furthest + PODS_REACH)
end

local function readPlaces(map: Instance)
	isRoofed = map:FindFirstChild("Bores") ~= nil
	local folder = map:FindFirstChild("Places")
	if not folder then return end
	for _, place in folder:GetChildren() do
		if not place:IsA("PVInstance") then continue end
		local frame = place:GetPivot()
		places[place.Name] = frame
		if string.match(place.Name, "^%a+") == "Upgrade" then
			hold(`Place{place.Name}`, frame.Position, UPGRADE_RADIUS, UPGRADE_REACH)
		end
	end
	holdPods()
	-- Under a roof the squad lands facing the stall's ground: a weapon pad straight ahead of them came up in the middle of
	-- the shop.
	local counter = if stallPieces then stallPieces.Counter else nil
	local shredder = if stallPieces then stallPieces.Shredder else nil
	if isRoofed and counter and shredder then
		hold("StallGround", (counter.Position + shredder.Position) / 2, STALL_RADIUS)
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
		stopTouches(map)
		mapLight.Apply(mapName)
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
		readPlaces(map)
		-- Its crystals' look is for who opens the map in Studio: every client draws its own at their Anchors
		-- (MapCrystalsController).
		local crystals = map:FindFirstChild(MapCrystalsCore.FOLDER)
		for _, piece in if crystals then crystals:GetDescendants() else {} do
			if piece:IsA("BasePart") and piece.Name ~= "Anchor" then piece:Destroy() end
			if piece:IsA("Attachment") then piece:Destroy() end
		end

		map.Name = "Arena"
		placedName = mapName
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
	local own = stallPieces
	if not own or stallBy == Vector3.zero then return own end
	local moved = {}
	for name, frame in own do
		moved[name] = frame + stallBy
	end
	return moved
end

-- From the next rest on the stall and the pods before it are set up `by` studs from the map's own places: something else
-- stands there (Rescue Bravo's crystals). Zero: at them again.
function arenaMap.MoveStall(by: Vector3)
	if by == stallBy then return end
	stallBy = by
	holdPods()
end

-- The place the map keeps by this name ("Pod3_1": the first of three pods; "Upgrade1" on; "Robot"), nil when it keeps none.
function arenaMap.PlaceOf(name: string): CFrame?
	local frame = places[name]
	return if frame and isPod(name) then frame + stallBy else frame
end

-- The upgrade pod's places of these names are given up from now on, and all others open again (none: every one is).
function arenaMap.GiveUp(names: { string })
	for name in givenUp do
		if table.find(names, name) then continue end
		givenUp[name] = nil
		local frame = places[name]
		if frame then hold(`Place{name}`, frame.Position, UPGRADE_RADIUS, UPGRADE_REACH) end
	end
	for _, name in names do
		givenUp[name] = true
		mapRoom.Free(`Place{name}`)
	end
end

function arenaMap.IsGivenUp(name: string): boolean
	return givenUp[name] == true
end

-- Whether what comes to the map's places drills through its roof: it can come nowhere else.
function arenaMap.IsRoofed(): boolean
	return isRoofed
end

-- The name of the map that stands (MapsCore), nil for the flat floor.
function arenaMap.Placed(): string?
	return placedName
end

-- Yields until a map is placed: a character loaded sooner would miss the map's SpawnLocations.
function arenaMap.WaitAsync()
	if isPlaced then return end
	table.insert(waiting, coroutine.running())
	coroutine.yield()
end

return arenaMap
