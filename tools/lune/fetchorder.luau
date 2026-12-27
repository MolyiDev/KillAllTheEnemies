-- In what order a client fetches the tutorial and a match (warmAssets.InOrder, as StationController and MatchController
-- ask for it), the real module on a clock and a line of its own: PreloadAsync shares one slow line among all that is asked for at once,
-- so what the loading screen waits for must have it to itself, and each scene must be in before the one after it.
--   lune run tools/lune/fetchorder.luau "$PWD"
local fs = require("@lune/fs")
local process = require("@lune/process")
local ROOT = process.args[1]
local H = require("./harness")(ROOT)

local STATION = `{ROOT}/src/Game/Client/Controllers/StationController/init.luau`
local MATCH = `{ROOT}/src/Game/Client/Controllers/MatchController.luau`
local UTILS = "StarterPlayer/StarterPlayerScripts/GlobalClient/Utils/"
local UI = "StarterPlayer/StarterPlayerScripts/GlobalClient/UI/"
-- Pictures and models the line brings a second.
local LINE = 4
-- A Sound comes by itself this long after it is given its id (SoundsCore.Wake).
local SOUND_SECONDS = 0.3

local problems = 0
local function check(isRight: any, what: string)
	print(if isRight then "  ok  " else "  FAIL", what)
	if not isRight then
		problems += 1
	end
end

-- ============================== The clock

local now = 0
local sleeping: { { At: number, Thread: thread } } = {}
local function resume(thread: thread, ...: any)
	local ok, err = coroutine.resume(thread, ...)
	if not ok then error(debug.traceback(thread, tostring(err)), 0) end
end
H.Task = {
	spawn = function(fn: any, ...: any)
		resume(if type(fn) == "thread" then fn else coroutine.create(fn), ...)
	end,
	wait = function(seconds: number?): number
		local from = now
		table.insert(sleeping, { At = now + math.max(seconds or 0, 1 / 60), Thread = coroutine.running() })
		coroutine.yield()
		return now - from
	end,
	delay = function() end,
}
H.Os = {
	clock = function()
		return now
	end,
}
H.Env.time = H.Os.clock
H.Env.warn = function() end

-- ============================== The place: every folder asked for is there, one asset or Sound in it

type TNode = { [string]: any }
local function node(name: string, parent: TNode?, class: string): TNode
	local made: TNode = { Name = name, Parent = parent, Made = {}, IsLoaded = false, Volume = 1, SoundId = "" }
	local isSounds = parent ~= nil and (parent.Name == "Sounds" or parent.IsSounds == true)
	made.IsSounds = isSounds
	function made:FindFirstChild(child: string): TNode
		local found = self.Made[child]
		if not found then
			found = node(child, self, "Folder")
			self.Made[child] = found
		end
		return found
	end
	function made:IsA(asked: string): boolean
		return class == asked
	end
	function made:GetChildren(): { TNode }
		return {}
	end
	function made:GetDescendants(): { TNode }
		if not isSounds or class == "Sound" then return {} end
		self.Clip = self.Clip or node("Clip", self, "Sound")
		return { self.Clip }
	end
	function made:IsDescendantOf(other: TNode): boolean
		local at = self.Parent
		while at do
			if at == other then return true end
			at = at.Parent
		end
		return false
	end
	function made:Clone(): TNode
		return node(self.Name, nil, class)
	end
	return made
end

local function path(at: string): any
	return setmetatable({ __path = at }, {
		__index = function(_, key)
			return path(`{at}/{key}`)
		end,
	})
end
local storage: any
local function newStorage()
	local root = node("ReplicatedStorage", nil, "Folder")
	storage = setmetatable({
		FindFirstChild = function(_, name)
			return root:FindFirstChild(name)
		end,
	}, {
		__index = function(_, key)
			return path(`ReplicatedStorage/{key}`)
		end,
	})
	H.StubService("ReplicatedStorage", storage)
end

-- ============================== The line

type TAsked = { Name: string, Left: number, Thread: thread, IsStuck: boolean }
local asked: { TAsked } = {}
local inAt: { [string]: number } = {}
local stuck: string? = nil
H.StubService("ContentProvider", {
	PreloadAsync = function(_, list)
		local one = list[1]
		local name = if type(one) == "table" and one.Image then one.Image else one.Name
		table.insert(asked, { Name = name, Left = 1, Thread = coroutine.running(), IsStuck = name == stuck })
		coroutine.yield()
	end,
})
H.StubService("Workspace", {})
H.Env.Instance = {
	new = function(class: string)
		local made: any = node(class, nil, class)
		made.GetBoundingBox = function()
			return nil, { Magnitude = 1 }
		end
		made.PivotTo = function() end
		return made
	end,
}

local coming: { [any]: number } = {}
local function step(seconds: number)
	local untilAt = now + seconds
	while now < untilAt do
		now += 1 / 60
		for sound, at in coming do
			if now < at then continue end
			sound.IsLoaded = true
			coming[sound] = nil
		end
		local share = LINE / 60 / math.max(#asked, 1)
		for index = #asked, 1, -1 do
			local one = asked[index]
			if one.IsStuck then continue end
			one.Left -= share
			if one.Left > 0 then continue end
			table.remove(asked, index)
			inAt[one.Name] = inAt[one.Name] or now
			resume(one.Thread)
		end
		H.step(1 / 60)
		local due = {}
		for index = #sleeping, 1, -1 do
			if sleeping[index].At <= now then table.insert(due, table.remove(sleeping, index)) end
		end
		for index = #due, 1, -1 do
			resume((due[index] :: any).Thread)
		end
	end
end

-- ============================== What stands round the module

H.Stub("StarterPlayer/StarterPlayerScripts/GlobalClient/Controllers/GraphicsQualityController", {
	Tier = function()
		return 3
	end,
})
H.Stub(UI .. "Translate", {
	Mark = function(text)
		return text
	end,
})
H.Stub(UTILS .. "builtAhead", { Want = function() end })
H.Stub(UTILS .. "frameLabel", function(_, fn)
	return fn
end)
local CORE = "ReplicatedStorage/GlobalShared/Core/"
for _, name in { "BogCore", "GargoyleCore", "LichCore", "EquipmentCore", "GunsCore", "LoadoutCore" } do
	H.Stub(CORE .. name, {})
end
H.Stub(CORE .. "DataCore", {
	Classes = { ById = { { Name = "Human", Abilities = { { Kind = "Decoy" } } } } },
	Enemies = { All = {}, ById = { [101] = { Name = "T-Rex", ModelName = "TRex", Sounds = { Group = "TRex" } } } },
	Weapons = { ById = {} },
})
H.Stub(CORE .. "SoundsCore", {
	Wake = function(sound)
		if sound.SoundId ~= "" then return false end
		sound.SoundId = "rbxassetid://1"
		coming[sound] = now + SOUND_SECONDS
		return true
	end,
})
H.Stub("ReplicatedStorage/GlobalShared/Utils/podClips", {
	CLIPS = setmetatable({}, {
		__index = function(_, name)
			return { Id = name }
		end,
	}),
})

-- The lists `file` asks with.
local function listOf(file: string, name: string): { string }
	local body = string.match(fs.readFile(file), `local {name} = table%.freeze%((%b\{\})%)`)
	assert(body, `no {name} in {file}`)
	local list = {}
	for word in string.gmatch(body, '"([^"]+)"') do
		table.insert(list, word)
	end
	return list
end
local OPENING, ORDER = listOf(STATION, "OPENING_GROUPS"), listOf(STATION, "FETCH_ORDER")
local PLACES = listOf(STATION, "INTRO_PLACES")
local MATCH_OPENING, MATCH_ORDER = listOf(MATCH, "OPENING_GROUPS"), listOf(MATCH, "FETCH_ORDER")

local warm: any, gate: any
local function newClient()
	H.Forget()
	newStorage()
	now = 0
	table.clear(sleeping)
	table.clear(asked)
	table.clear(inAt)
	warm = H.require(UTILS .. "warmAssets")
	gate = H.require(UI .. "LoadingGate")
end

local function join(isInOrder: boolean)
	newClient()
	gate.IsHeld = true
	if isInOrder then warm.InOrder(OPENING, ORDER) end
	-- The match's own is asked for in the middle of it all, squad Bravo's as their bodies come.
	warm.Place("Game")
	warm.Place("Tutorial")
	for _, name in PLACES do
		warm.Place(name)
	end
	step(0.5)
	warm.Set("BravoSquad", {}, {}, { "BravoPaint" })
	-- The T-Rex's heap once the map is in, and Bravo's hands once their meshes are made.
	warm.Set("DigHeap", {}, {}, { "HeapPaint" })
	warm.Set("DigHands", {}, {}, { "Hands" })
	warm.Class(1)
end

-- Seconds until the loading screen has what it waits for.
local function lift(): number
	local function isWhole(): boolean
		for _, name in OPENING do
			if not (warm.IsIn(name) and warm.IsDrawn(name)) then return false end
		end
		return true
	end
	while not isWhole() and now < 200 do
		step(0.1)
	end
	gate.IsHeld = false
	gate.MarkLifted()
	return now
end

-- ============================== The checks

stuck = nil
join(false)
local together = lift()
join(true)
local alone = lift()
print(string.format("The loading screen's wait: all at once %.1f s, in order %.1f s", together, alone))
check(alone < together / 2, "what it waits for has the line to itself")
check(inAt.HeapPaint and inAt.Hands and inAt.BravoPaint and inAt.green, "the heap, the hands, Bravo and the meteor are")
check(not inAt.SkyPieces and not inAt.Relics and not inAt.Satellite, "nothing of what comes after is in yet")

print("The rest, as the intro plays")
step(120)
local function isBefore(first: string, second: string)
	local a, b = inAt[first], inAt[second]
	check(a and b and a < b, string.format("%s (%.1f s) before %s (%.1f s)", first, a or -1, second, b or -1))
end
isBefore("violet", "Mummy")
isBefore("MummyCat", "SkyPieces")
isBefore("SkyPieces", "PlanetSpread")
isBefore("PlanetSpread", "Decoy")
isBefore("Decoy", "Relics")
isBefore("Relics", "Satellite")
check(#asked == 0, "all of it is in")

print("The intro skipped as the station comes in")
join(true)
lift()
warm.SkipTo("Place Landing")
step(120)
isBefore("Decoy", "PlanetSpread")
isBefore("Relics", "PlanetSpread")
check(inAt.PlanetSpread, "and what was skipped comes last")

print("One picture never comes")
stuck = "SkyPieces"
join(true)
lift()
step(120)
check(not inAt.SkyPieces and inAt.Satellite, "the rest goes on without it")

print("Past it all, a fetch goes at once")
stuck = nil
warm.Set("Stall", {}, {}, { "StallPicture" })
step(1)
check(inAt.StallPicture, "in within a second")

-- A match under a rock roof with a story scene to open on, asked for as its controllers do: the boss, the mission and the
-- hands as the client starts, the scene a moment later, the rest of the place as the opening is in. Seconds until it is.
local function openMatch(isInOrder: boolean): number
	newClient()
	if isInOrder then
		gate.IsOpeningOwed = true
		warm.InOrder(MATCH_OPENING, MATCH_ORDER)
	end
	warm.Boss(101)
	warm.Mission("Crystals")
	warm.Events({ "Siege", "Crusher", "Boulder" })
	warm.Class(1)
	warm.Place("Arrival")
	warm.Place("Cave")
	step(0.3)
	warm.Set("Story QueenOpening", {}, {}, { "Opening1", "Opening2", "Opening3" })
	while
		not (warm.IsIn("Set Story QueenOpening") and warm.IsIn("Place Arrival") and warm.IsIn("Place Cave"))
		and now < 200
	do
		step(0.1)
	end
	gate.IsOpeningOwed = false
	warm.Place("Game")
	return now
end

print("A match with an opening")
local before = openMatch(false)
local after = openMatch(true)
print(string.format("  its opening is in: all at once %.1f s, first %.1f s", before, after))
check(after < before, "sooner with the line to itself")
check(not inAt.CrystalSiege and not inAt.BoreHoleRoot and not inAt.Decoy, "nothing of the rest is in yet")
step(120)
isBefore("Opening3", "Decoy")
isBefore("Decoy", "Relics")
isBefore("Relics", "BoreHoleRoot")
isBefore("BoreHoleRoot", "CrystalSiege")
isBefore("CrystalSiege", "Dynamite")
check(#asked == 0, "all of it is in")

print(`{problems} problems`)
process.exit(if problems > 0 then 1 else 0)
