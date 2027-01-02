-- Plays the clips under ReplicatedStorage.Sounds (sounds/Sounds.rbxmx, built by tools/sounds/build.luau). A cue is
-- named by its folder: ("Enemies.Kills", "Kill") is Sounds.Enemies.Kills.Kill. Every lookup is nil-safe, so a cue can
-- be wired before its clips are in the tree and stays silent until they are.
--
-- A folder of Sounds is a bag of takes, and one is rolled per play. A Sound's level is its Volume in the tree, so the
-- mix is tuned there.
--
-- Every Sound in the tree comes with no SoundId (a Sound in the DataModel fetches its audio on its own, so a client took
-- all of them at the join: performance/load-2026-12-13). A client fills a Sound's id in from soundIds as it is woken:
-- warmed (warmAssets), looked up (FindNamed, FindTakes, CreatePool: what a caller holds may be played or cloned any
-- time) or played here. The server never plays one, so it never writes one, which would replicate.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local soundIds = require(ReplicatedStorage.GlobalShared.Utils.soundIds)
local ESoundGroups = require(ReplicatedStorage.Types.Enums.Sounds.ESoundGroups)
local ESoundsIds = require(ReplicatedStorage.Types.Enums.Sounds.ESoundsIds)

local SoundsFolder = ReplicatedStorage:WaitForChild("Sounds")

-- A Crowd clip with no length yet (not loaded) is counted as playing this long (admits).
local CROWD_UNKNOWN_SECONDS = 0.6

-- The bus of each top folder; anything else is a world cue, routed by busFor. A model file cannot point at a SoundGroup
-- outside itself, so the buses are set here rather than in the tree.
local BUS_BY_FOLDER: { [string]: string } = {
	UI = ESoundGroups.UI,
	Voices = ESoundGroups.Voice,
	Music = ESoundGroups.Music,
}
-- What is heard first (Sounds.md section 8, "What is heard first"): every world cue is Focus (a moment: a shot, a
-- blow, an event, a boss) or Crowd (a stream the fight makes many of a second: coins, Gems, hits, kills, the crowd's
-- own cries, casings, debris, steps, a squadmate hurt), and Crowd ducks while Focus plays. These top folders are all
-- Crowd, and so is all of Enemies but its Attacks (a threat's blow), and an ability's hits (a folder ending in Hit) and
-- streams (CROWD_ABILITIES).
local CROWD_FOLDERS: { [string]: true } = {
	Coin = true,
	Gem = true,
	Casings = true,
	Debris = true,
	Impacts = true,
	Footsteps = true,
	Horde = true,
	Squad = true,
	-- What the Animal Box's looks do: paws, wing beats, a snore.
	Cosmetics = true,
}
-- An event's streams (Sounds.Events.<name>): the Gem Drill's bites (a crowd bites many a second) and its motor's chugs,
-- the Crystal Siege's souls and bites, the Crusher's button hit (each shot on it, as the enemies' hits are).
-- And the hum of a map's own crystals: dozens stand there all match, so it goes under whatever happens.
local CROWD_EVENTS: { [string]: true } = {
	DrillBite = true,
	DrillChug = true,
	SiegeSoul = true,
	SiegeBite = true,
	CrusherButtonHit = true,
	MapCrystalGrow = true,
	MapCrystalHum = true,
}
-- An ability's streams (Sounds.Abilities.<name>), many a second out of one cast: the Slime's thrown monsters coming down,
-- what its giant swallows and digests, its little ones.
local CROWD_ABILITIES: { [string]: true } = {
	BouncePadCatch = true,
	BouncePadSplat1 = true,
	BouncePadSplat2 = true,
	BouncePadSplat3 = true,
	GiantSlimeGulp = true,
	GiantSlimeDigest = true,
	GiantSlimeLittleHop = true,
	GiantSlimeLittlePop = true,
}
-- An enemy's own moves that ask the player for an answer, or pay them for one: Focus among the crowd's cries, so a held
-- trigger's bed ducks under them and a phone's few Crowd voices never drop one. By type, then cue.
local FOCUS_ENEMY_CUES: { [string]: { [string]: true } } = {
	CrystalEye = { Beam = true },
	SkullCrawler = { Pounce = true },
	BentMiner = { Silk = true, Caught = true, Snap = true },
	BurstTick = { Attack = true, Blow = true },
	CartCrab = { Ambush = true },
	RockWorm = { Burst = true, Strike = true, Lunge = true, TearOut = true },
	NestWalker = { Stomp = true, Crush = true, EggPop = true, Hatch = true },
	WebSpinner = { Cast = true, ThreadSnap = true },
	Pterodactyl = { Attack = true, DeathStuck = true },
	LongNeck = { NeckSlam = true, TailSpin = true, Boulder = true, TearOut = true },
}
-- Heard clear through the match's slow motion (SetDulled leaves this bus alone; Crowd ducks under it as under Focus):
-- what the slow motion is for, the story's Cannon and the prompts' own. By top folder, then the start of a cue's path.
local CLEAR_PATHS: { [string]: { string } } = {
	Station = {
		"Station/Cannon/",
		"Station/Field/TimeSlows",
		"Station/Field/PromptTaken",
	},
	Abilities = {
		"Abilities/OrbitalMark",
		"Abilities/OrbitalFire",
		"Abilities/OrbitalBurnStart",
		"Abilities/OrbitalEnd",
	},
}
-- The ducks, a CompressorSoundEffect on Crowd for each of these buses that keys it. Their law, measured in a playtest
-- (2026-12-11, Sounds.md section 8): Crowd goes down (level - Threshold) * (1 - 1 / Ratio) dB, the level reading about
-- a cue's in-game dB (section 3) once its Volume and distance are in. So a held trigger (-17.5) takes Crowd down about
-- 3 dB, an event's cue (-12) about 6, the biggest moments (-4) about 10, and anything under -24 not at all.
local DUCKING_BUSES = table.freeze({ ESoundGroups.Focus, ESoundGroups.Clear, ESoundGroups.Voice })
local DUCK = table.freeze({ Threshold = -24, Ratio = 2, Attack = 0.01, Release = 0.25 })

-- Past this a pooled play is not heard at all, and inside it fades linearly with distance.
local POOLED_MAX_DIST = 150
local POOLED_MAX_DIST_SQ = POOLED_MAX_DIST * POOLED_MAX_DIST
-- A cue asked for again this soon after it played is dropped: a volley's kills, a crowd's cries or coins landing on
-- neighbouring frames are heard as one hit, not stacked into a blast. Under the fastest gun's FireInterval (0.05 s),
-- so a held trigger never loses a shot.
local MERGE_SECONDS = 0.035
-- What a muffle does to the world's buses (SetMuffled), and how it comes and goes: going under is quick and settles
-- in, coming up starts slow and breaks the surface.
local MUFFLED_BUSES = table.freeze({ ESoundGroups.Effects, ESoundGroups.Music })
-- Every bus but the UI, Voice and Clear: they are named one by one because an effect on Effects takes all it holds.
local DULLED_BUSES = table.freeze({ ESoundGroups.Beds, ESoundGroups.Focus, ESoundGroups.Crowd, ESoundGroups.Music })
local MUFFLED = table.freeze({ HighGain = -80, MidGain = -15, LowGain = -3 })
local CLEAR = table.freeze({ HighGain = 0, MidGain = 0, LowGain = 0 })
local MUFFLE_IN = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local MUFFLE_OUT = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
-- The world's buses at their dullest under slow motion (SetDulled 1): the top gone, a little quieter, never under
-- water (an execution's slow beats, a boss's fall; the previews they were picked from, 2026-11-28).
local DULLED = table.freeze({ HighGain = -20, MidGain = -4, LowGain = -2 })
-- Every world cue out under a screen that has the picture to itself (SetHushed), slow to leave and quick back.
local HUSHED = table.freeze({ HighGain = -80, MidGain = -80, LowGain = -80 })
local HUSH_IN = TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local HUSH_OUT = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

export type TSoundPool = {
	Sounds: { Sound },
	Index: number,
	Size: number,
	BaseVolume: number,
	BaseSpeed: number,
}

local SoundsCore = {}

local soundsById: { [number]: Sound } = {}
-- Client only: the id of every Sound in the tree not woken yet.
local dormantIds: { [Instance]: string } = {}
-- Hits only, both: a folder or take added later starts working the moment it is there, and one that exists is
-- walked once for the session.
local groupFolders: { [string]: Instance } = {}
local bagTakes: { [Instance]: { Sound } } = {}
-- Per bag, the one take its pitch runs play (resolveRunTake).
local runTakes: { [Instance]: Sound } = {}
-- Per bag (its takes list), the weight of each take (rollIndex).
local takeWeights: { [{ Sound }]: { number } } = {}
-- Per cue (a pool, a list of pools, a tree node or a UI id): when it last played and how far from the camera (claim).
local playedAt: { [unknown]: number } = {}
local playedDistSq: { [unknown]: number } = {}
local muffleReasons: { [string]: true } = {}
local muffles: { EqualizerSoundEffect }? = nil
local isMuffled = false
local dulls: { EqualizerSoundEffect }? = nil
local dulledShare = 0
local hushReasons: { [string]: true } = {}
local hush: EqualizerSoundEffect? = nil
local isHushed = false

-- Every bus by name, nested ones too.
local buses: { [string]: SoundGroup } = {}

-- The bus a clip plays on, from its top folder and what sits under it (the bag, or the clip itself). A loop is a bed,
-- not a moment: on Beds, it neither ducks Crowd nor is ducked (the totem's hum would hold Crowd down for the whole
-- event). But the Crowd folders' own (the horde's feet), a CROWD_EVENTS one and a monster's (the Burst Tick's pulse,
-- the Rock Worm's trail): the crowd is what a moment takes down.
local function busFor(sound: Sound, path: string, top: Instance, second: Instance?): string
	local bus = BUS_BY_FOLDER[top.Name]
	if bus then return bus end
	local clearPaths = CLEAR_PATHS[top.Name]
	if clearPaths then
		for _, start in clearPaths do
			if string.sub(path, 1, #start) == start then return ESoundGroups.Clear end
		end
	end
	if CROWD_FOLDERS[top.Name] then return ESoundGroups.Crowd end
	local secondName = if second then second.Name else ""
	if top.Name == "Events" and CROWD_EVENTS[secondName] then return ESoundGroups.Crowd end
	if top.Name == "Enemies" and secondName ~= "Attacks" then
		local focused = FOCUS_ENEMY_CUES[secondName]
		local cue = if focused then string.match(path, "^[^/]+/[^/]+/([^/]+)") else nil
		return if focused and cue and focused[cue] then ESoundGroups.Focus else ESoundGroups.Crowd
	end
	if sound.Looped then return ESoundGroups.Beds end
	if top.Name == "Abilities" and (CROWD_ABILITIES[secondName] or string.sub(secondName, -3) == "Hit") then
		return ESoundGroups.Crowd
	end

	return ESoundGroups.Focus
end

do
	for _, child in SoundService:GetDescendants() do
		if child:IsA("SoundGroup") then buses[child.Name] = child end
	end

	-- Only a client wakes a Sound (the server's id would replicate), so only it keeps their ids.
	local isClient = RunService:IsClient()
	for _, child in SoundsFolder:GetDescendants() do
		if not child:IsA("Sound") then continue end
		local top = child
		local second: Instance? = nil
		local path = child.Name
		while top.Parent ~= SoundsFolder do
			second = top
			top = top.Parent :: Instance
			path = `{top.Name}/{path}`
		end

		child.SoundGroup = buses[busFor(child, path, top, second)] or buses[ESoundGroups.Effects]
		local id = (ESoundsIds :: { [string]: number })[child.Name]
		if id then soundsById[id] = child end
		local assetId = if isClient and child.SoundId == "" then soundIds[path] else nil
		if assetId then dormantIds[child] = `rbxassetid://{assetId}` end
	end

	-- Client only: the server hears nothing, and an effect it made would replicate beside the client's.
	local crowd = buses[ESoundGroups.Crowd]
	if isClient and crowd then
		for _, name in DUCKING_BUSES do
			local key = buses[name]
			if not key then continue end
			local duck = Instance.new("CompressorSoundEffect")
			duck.Name = `Duck{name}`
			duck.SideChain = key
			duck.Threshold = DUCK.Threshold
			duck.Ratio = DUCK.Ratio
			duck.Attack = DUCK.Attack
			duck.Release = DUCK.Release
			duck.Parent = crowd
		end
	end
end

-- The bus a stream of cues plays on (busFor): the one the voice cap and the kept voices are for.
local crowdBus: SoundGroup? = buses[ESoundGroups.Crowd]

-- ============================== Waking ==============================
-- Fills in `instance`'s SoundId when it is one of the tree's Sounds not woken yet: it starts fetching its audio then.
-- Anything else is left be, so a caller may hand it every descendant of a folder. Returns whether it was woken now.
local function wake(instance: Instance): boolean
	local id = dormantIds[instance]
	if not id then return false end
	dormantIds[instance] = nil
	(instance :: Sound).SoundId = id
	return true
end

-- For a fetch ahead of any play (warmAssets, the loading screen).
SoundsCore.Wake = wake

-- ============================== Lookup ==============================
local function resolveGroup(group: string): Instance?
	local cached = groupFolders[group]
	if cached then return cached end

	local node: Instance = SoundsFolder
	for segment in string.gmatch(group, "[^.]+") do
		local child = node:FindFirstChild(segment)
		if not child then return nil end
		node = child
	end

	groupFolders[group] = node
	return node
end

-- The Sounds directly under a bag, or nil when it has none. Woken together the first time: any of them may be rolled.
local function getTakes(bag: Instance): { Sound }?
	local cached = bagTakes[bag]
	if cached then return cached end

	local takes: { Sound } = {}
	local count = 0
	for _, child in bag:GetChildren() do
		if not child:IsA("Sound") then continue end
		count += 1
		takes[count] = child
		wake(child)
	end
	if count == 0 then return nil end

	bagTakes[bag] = takes
	return takes
end

-- One take out of a bag, never the one just played and rarely the one before: a repeat is heard as the game having
-- one clip. Each take weighs one point per draw it has sat out, up to count - 1, and the one played drops to 0, so it
-- comes back over a few draws instead of under a hard ban, which at three or four takes turns into a fixed rotation.
local function rollIndex(bag: { any }): number
	local count = #bag
	if count <= 1 then return 1 end

	local fullWeight = count - 1
	local weights = takeWeights[bag]
	if not weights then
		weights = table.create(count, fullWeight)
		takeWeights[bag] = weights
	end

	local total = 0
	for _, weight in weights do
		total += weight
	end

	local roll = math.random(total)
	local picked = count
	local sum = 0
	for i, weight in weights do
		sum += weight
		if roll <= sum then
			picked = i
			break
		end
	end

	for i, weight in weights do
		weights[i] = math.min(fullWeight, weight + 1)
	end
	weights[picked] = 0

	return picked
end

-- ============================== Crowd voices ==============================
-- The Crowd voices allowed at once (SetCrowdVoices: below High) and when each playing one ends. A fight on a phone had
-- 21-57 sounds playing, most of them coins, casings, debris and hits, and FMOD's mixer took 6.4 ms a frame of its own
-- thread; held to 10, 4.3 (performance/phone, rounds 6-8). A moment (Focus), the UI and music always play.
local crowdVoices = math.huge
local crowdEnds: { number } = {}

-- Whether `sound` may start now: anything off the Crowd bus may; a Crowd one while fewer than crowdVoices play, and it
-- is then counted until its clip ends (a clip not loaded yet, its length 0, counts for CROWD_UNKNOWN_SECONDS).
local function admits(sound: Sound, playbackSpeed: number?): boolean
	if crowdVoices == math.huge or sound.SoundGroup ~= crowdBus then return true end
	local now = os.clock()
	local live = 0
	for index = #crowdEnds, 1, -1 do
		if crowdEnds[index] <= now then
			table.remove(crowdEnds, index)
		else
			live += 1
		end
	end
	if live >= crowdVoices then return false end
	-- A loop is stopped by whoever plays it, never at its clip's end: counted, each would hold a place long after it went.
	if sound.Looped then return true end

	local length = sound.TimeLength
	local speed = sound.PlaybackSpeed * (playbackSpeed or 1)
	local seconds = if length > 0 and speed > 0 then length / speed else CROWD_UNKNOWN_SECONDS
	table.insert(crowdEnds, now + seconds)
	return true
end

-- At most `count` Crowd voices at once (math.huge: no limit). Set by the client's graphics tier
-- (GraphicsQualityController). Returns what it was.
function SoundsCore.SetCrowdVoices(count: number): number
	local before = crowdVoices
	crowdVoices = count
	return before
end

-- ============================== Merging ==============================
-- Whether a play of `cue` this far from the camera is heard (MERGE_SECONDS). A nearer one still plays inside the
-- window, so a far body's cue never swallows the one at the player's feet.
local function claim(cue: unknown, distSq: number): boolean
	local now = os.clock()
	local last = playedAt[cue]
	if last and now - last < MERGE_SECONDS and distSq >= playedDistSq[cue] then return false end

	playedAt[cue] = now
	playedDistSq[cue] = distSq
	return true
end

local function distSqFromCamera(position: Vector3): number
	local offset = position - Workspace.CurrentCamera.CFrame.Position
	return offset:Dot(offset)
end

-- One named clip: ("Weapons.Revolver", "Holster") when it is a Sound. nil for a bag.
function SoundsCore.FindNamed(group: string, name: string): Sound?
	local folder = resolveGroup(group)
	local source = if folder then folder:FindFirstChild(name) else nil
	if not source or not source:IsA("Sound") then return nil end
	wake(source)
	return source
end

-- The takes of a bag folder, for a caller that resolves its bags once and rolls with RollTake. nil for a single clip,
-- or a bag with no takes.
function SoundsCore.FindTakes(group: string, node: string): { Sound }?
	local folder = resolveGroup(group)
	local bag = if folder then folder:FindFirstChild(node) else nil
	return if bag then getTakes(bag) else nil
end

-- One take out of a list FindTakes gave.
function SoundsCore.RollTake(takes: { Sound }): Sound
	return takes[rollIndex(takes)]
end

-- One take rolled out of a bag folder. nil for a single clip, or a bag with no takes.
function SoundsCore.FindRandom(group: string, node: string): Sound?
	local takes = SoundsCore.FindTakes(group, node)
	return if takes then takes[rollIndex(takes)] else nil
end

-- ============================== Pools ==============================
-- For cues fired many times a frame, where a clone per play would cost too much. The voices sit in SoundService, so
-- they play flat (no panning) and are faded by distance here instead. The pool cycles, so `size` is also the voice
-- limit: the next overlapping play restarts the oldest voice rather than stacking a wall of one clip. `bus` moves the
-- voices off the clip's own bus (ESoundGroups: a teammate's gun is Crowd, the player's own is Focus).
function SoundsCore.CreatePool(source: Sound, size: number, bus: string?): TSoundPool
	wake(source)
	local group = if bus then buses[bus] else nil
	local sounds: { Sound } = table.create(size)
	for i = 1, size do
		local sound = source:Clone()
		if group then sound.SoundGroup = group end
		sound.Parent = SoundService
		sounds[i] = sound
	end

	return { Sounds = sounds, Index = 0, Size = size, BaseVolume = source.Volume, BaseSpeed = source.PlaybackSpeed }
end

-- One pool per take in a folder, each with the take's own Volume. Empty when the folder is missing.
function SoundsCore.CreateVariantPools(group: string, node: string, sizeEach: number, bus: string?): { TSoundPool }
	local takes = SoundsCore.FindTakes(group, node)
	if not takes then return {} end

	local pools: { TSoundPool } = table.create(#takes)
	for i, take in takes do
		pools[i] = SoundsCore.CreatePool(take, sizeEach, bus)
	end

	return pools
end

local function playVoice(pool: TSoundPool, distSq: number, playbackSpeed: number?, volumeScale: number?)
	pool.Index = pool.Index % pool.Size + 1
	local sound = pool.Sounds[pool.Index]
	sound.Volume = pool.BaseVolume * (1 - math.sqrt(distSq) / POOLED_MAX_DIST) * (volumeScale or 1)
	sound.PlaybackSpeed = pool.BaseSpeed * (playbackSpeed or 1)
	sound:Play()
end

-- `playbackSpeed` scales the take's own pitch (a rising run of pickups).
function SoundsCore.PlayPooled(pool: TSoundPool, position: Vector3, playbackSpeed: number?)
	local distSq = distSqFromCamera(position)
	if distSq > POOLED_MAX_DIST_SQ or not claim(pool, distSq) then return end
	if not admits(pool.Sounds[1], playbackSpeed) then return end

	playVoice(pool, distSq, playbackSpeed)
end

-- The pools of one bag merge as one cue: two takes on one frame are still one hit heard twice. `volumeScale` scales
-- the take's own Volume (a softer knock of the same thing).
function SoundsCore.PlayPooledRandom(
	pools: { TSoundPool },
	position: Vector3,
	playbackSpeed: number?,
	volumeScale: number?
)
	if #pools == 0 then return end
	local distSq = distSqFromCamera(position)
	if distSq > POOLED_MAX_DIST_SQ or not claim(pools, distSq) then return end
	local pool = pools[rollIndex(pools)]
	if not admits(pool.Sounds[1], playbackSpeed) then return end

	playVoice(pool, distSq, playbackSpeed, volumeScale)
end

-- ============================== One-shots ==============================
-- The voices each Crowd clip plays its one-shots on, kept and placed again rather than cloned for every play: a Sound
-- made and played at once loads its audio afresh, and on a phone, which keeps little audio loaded, a fight made 4 new
-- channels a frame, and the engine's sound step took 5-6 ms of it, 0.4 ms after (performance/phone). A voice is taken again only once it
-- has stopped; at CROWD_VOICES_EACH all playing, the oldest starts over.
local CROWD_VOICES_EACH = 3
local crowdVoicesOf: { [Sound]: { Sound } } = {}

local function crowdVoice(source: Sound): Sound
	local voices = crowdVoicesOf[source]
	if not voices then
		voices = {}
		crowdVoicesOf[source] = voices
	end
	for index = #voices, 1, -1 do
		local voice = voices[index]
		if not voice.Parent or not voice.Parent.Parent then
			table.remove(voices, index)
		elseif not voice.IsPlaying then
			return voice
		end
	end
	if #voices >= CROWD_VOICES_EACH then
		local oldest = table.remove(voices, 1) :: Sound
		table.insert(voices, oldest)
		return oldest
	end

	local attachment = Instance.new("Attachment")
	attachment.Name = "CrowdVoice"
	attachment.Parent = Workspace.Terrain
	local voice = source:Clone()
	voice.Parent = attachment
	table.insert(voices, voice)
	return voice
end

-- A positional one-shot at a fixed point, panned and attenuated, on a throwaway Attachment that goes when it ends; a
-- Crowd clip's on one of its kept voices (crowdVoice).
function SoundsCore.PlayWorldSound(source: Sound, position: Vector3, volumeScale: number?): Sound
	wake(source)
	if crowdBus and source.SoundGroup == crowdBus and not source.Looped then
		local voice = crowdVoice(source)
		local holder = voice.Parent :: Attachment
		holder.WorldPosition = position
		-- A kept voice carries the last play's level and pitch, and a voice taken while still playing starts over.
		voice.Volume = source.Volume * (volumeScale or 1)
		voice.PlaybackSpeed = source.PlaybackSpeed
		voice.TimePosition = 0
		voice:Play()
		return voice
	end

	local attachment = Instance.new("Attachment")
	attachment.Parent = Workspace.Terrain
	attachment.WorldPosition = position

	local sound = source:Clone()
	-- A UI clip placed in the world: the attachment going as it ends would play it again.
	sound.PlayOnRemove = false
	sound.Volume = source.Volume * (volumeScale or 1)
	sound.Parent = attachment
	sound.Ended:Once(function()
		attachment:Destroy()
	end)
	sound:Play()
	return sound
end

-- A clone of `source` played once under `parent` and destroyed when it ends: positional under a part, flat under
-- SoundService.
local function playClone(source: Sound, parent: Instance, volumeScale: number?, playbackSpeed: number?): Sound
	wake(source)
	local sound = source:Clone()
	sound.Volume = source.Volume * (volumeScale or 1)
	sound.PlaybackSpeed = source.PlaybackSpeed * (playbackSpeed or 1)
	sound.Parent = parent
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
	return sound
end

-- A one-shot riding a moving part, for anything a character does: a fixed point is left behind as he moves, and his
-- own swing slides into one ear. `playbackSpeed` multiplies the clip's own.
function SoundsCore.PlaySoundOnPart(source: Sound, part: BasePart, volumeScale: number?, playbackSpeed: number?): Sound
	return playClone(source, part, volumeScale, playbackSpeed)
end

-- The clip to play for `name` (itself, or a take rolled from its bag) and its tree node, the merge's key. Both nil
-- when it is not in the tree.
local function resolveNamed(group: string, name: string): (Sound?, Instance?)
	local folder = resolveGroup(group)
	local node = if folder then folder:FindFirstChild(name) else nil
	if not node then return nil, nil end
	if node:IsA("Sound") then
		wake(node)
		return node, node
	end
	local takes = getTakes(node)
	if not takes then return nil, nil end

	return takes[rollIndex(takes)], node
end

-- A pitch run's clip for `name` and its node, the merge's key: always one take (the first by name), as the takes of a bag
-- differ in pitch by as much as a step or more and a rolled one buries the climb (Sounds.md, "Pitch runs"). Both nil
-- when it is not in the tree.
local function resolveRunTake(group: string, name: string): (Sound?, Instance?)
	local folder = resolveGroup(group)
	local node = if folder then folder:FindFirstChild(name) else nil
	if not node then return nil, nil end
	if node:IsA("Sound") then
		wake(node)
		return node, node
	end
	local cached = runTakes[node]
	if cached then return cached, node end
	local takes = getTakes(node)
	if not takes then return nil, nil end

	local first = takes[1]
	for _, take in takes do
		if take.Name < first.Name then first = take end
	end
	runTakes[node] = first
	return first, node
end

-- `name` is one clip, or a bag of takes to roll. False when it is not in the tree, so a caller can fall back to
-- another; true when it is, even when merged into the one that just played (a fallback would stack a second sound).
-- The Sound comes second when one started, for a caller that may have to fade it.
function SoundsCore.PlayWorldNamed(
	group: string,
	name: string,
	position: Vector3,
	volumeScale: number?
): (boolean, Sound?)
	local source, node = resolveNamed(group, name)
	if not source then return false, nil end
	if not claim(node, distSqFromCamera(position)) or not admits(source) then return true, nil end

	return true, SoundsCore.PlayWorldSound(source, position, volumeScale)
end

-- One step of a pitch run (a gauge filling, a count climbing): `name` at `playbackSpeed` times its pitch, always on the
-- same take so the steps are heard.
function SoundsCore.PlayWorldClimb(group: string, name: string, position: Vector3, playbackSpeed: number)
	local source, node = resolveRunTake(group, name)
	if not source or not claim(node, distSqFromCamera(position)) or not admits(source, playbackSpeed) then return end

	local sound = SoundsCore.PlayWorldSound(source, position)
	sound.PlaybackSpeed *= playbackSpeed
end

-- PlayWorldNamed riding `part`: anything a body does that rings on while it moves (Sounds.md, "Where a one-shot is
-- heard from"). The Sound, for a caller that starts it part way (nil when it was turned down).
function SoundsCore.PlayNamedOnPart(group: string, name: string, part: BasePart): Sound?
	local source, node = resolveNamed(group, name)
	if not source or not claim(node, distSqFromCamera(part.Position)) or not admits(source) then return nil end

	return playClone(source, part)
end

-- No position: heard the same wherever the listener stands or faces, on the clip's own bus, so a muffle still takes
-- it. For a moment that belongs to the whole squad rather than to a place (the nuke, a heal for everybody).
function SoundsCore.PlayFlatNamed(group: string, name: string): Sound?
	local source, node = resolveNamed(group, name)
	if not source or not claim(node, 0) then return nil end
	return playClone(source, SoundService)
end

-- For infrequent cues; a cue fired many times a frame wants a pool.
function SoundsCore.PlayWorldRandom(group: string, node: string, position: Vector3)
	local folder = resolveGroup(group)
	local bag = if folder then folder:FindFirstChild(node) else nil
	local takes = if bag then getTakes(bag) else nil
	if not takes or not claim(takes, distSqFromCamera(position)) then return end
	local take = takes[rollIndex(takes)]
	if not admits(take) then return end

	SoundsCore.PlayWorldSound(take, position)
end

function SoundsCore.PlayRandomOnPart(group: string, node: string, part: BasePart)
	local source = SoundsCore.FindRandom(group, node)
	if source and admits(source) then SoundsCore.PlaySoundOnPart(source, part) end
end

-- ============================== UI ==============================
-- Flat, on the UI bus. Never played: every UI clip is authored PlayOnRemove, so parenting the clone and destroying it
-- IS the play, and nothing is left to clean up.
local function playFlat(source: Sound, playbackSpeed: number?, volumeScale: number?)
	wake(source)
	local sound = source:Clone()
	if playbackSpeed then sound.PlaybackSpeed = source.PlaybackSpeed * playbackSpeed end
	if volumeScale then sound.Volume = source.Volume * volumeScale end
	sound.Parent = SoundService
	sound:Destroy()
end

function SoundsCore.PlayUISound(soundId: number)
	local source = soundsById[soundId]
	if not source or not claim(soundId, 0) then return end
	playFlat(source)
end

-- A UI clip by name: `name` is a clip, or a bag of takes to roll. Silent when it is not in the tree.
-- `playbackSpeed` scales the take's own pitch (one cue's own pitch; a rising run is PlayUIClimb), `volumeScale` its
-- Volume.
function SoundsCore.PlayUINamed(group: string, name: string, playbackSpeed: number?, volumeScale: number?)
	local folder = resolveGroup(group)
	local node = if folder then folder:FindFirstChild(name) else nil
	if not node then return end
	local isClip = node:IsA("Sound")
	local takes = if isClip then nil else getTakes(node)
	if not takes and not isClip then return end
	if not claim(node, 0) then return end

	playFlat(if takes then takes[rollIndex(takes)] else node :: Sound, playbackSpeed, volumeScale)
end

-- PlayWorldClimb on the UI bus: one step of a pitch run, always on the same take.
function SoundsCore.PlayUIClimb(group: string, name: string, playbackSpeed: number, volumeScale: number?)
	local source, node = resolveRunTake(group, name)
	if not source or not claim(node, 0) then return end
	playFlat(source, playbackSpeed, volumeScale)
end

-- PlayUIClimb on one kept voice, each play cutting the last off: steps that come faster than the clip is long.
local cutVoices: { [Sound]: Sound } = {}

function SoundsCore.PlayUICut(group: string, name: string, playbackSpeed: number, volumeScale: number?)
	local source = resolveRunTake(group, name)
	if not source then return end
	local voice = cutVoices[source]
	if not voice then
		voice = source:Clone()
		voice.PlayOnRemove = false
		voice.Parent = SoundService
		cutVoices[source] = voice
	end
	voice.PlaybackSpeed = source.PlaybackSpeed * playbackSpeed
	voice.Volume = source.Volume * (volumeScale or 1)
	voice.TimePosition = 0
	voice:Play()
end

-- Every UI's hover and click (bags under Sounds.UI), named once here for all their callers.
function SoundsCore.PlayHover()
	SoundsCore.PlayUINamed("UI", "HoverHud")
end

function SoundsCore.PlayClick()
	SoundsCore.PlayUINamed("UI", "ClickHud")
end

-- ============================== Muffle ==============================
-- Under water: the world's buses lose their top and most of their middle and dip a little while anything asks, by a
-- named reason so two askers never undo each other. The UI bus stays clear, so the menu that asked is heard over the
-- world it muffles. Each bus gets its own EqualizerSoundEffect, made on first use: the volume settings write the
-- buses' Volume. Client only.
local function getMuffles(): { EqualizerSoundEffect }
	if muffles then return muffles end
	local made = {}
	for _, name in MUFFLED_BUSES do
		local bus = SoundService:FindFirstChild(name)
		if not bus then continue end
		local equalizer = Instance.new("EqualizerSoundEffect")
		equalizer.Name = "Muffle"
		equalizer.HighGain = 0
		equalizer.MidGain = 0
		equalizer.LowGain = 0
		equalizer.Parent = bus
		made[#made + 1] = equalizer
	end

	muffles = made
	return made
end

function SoundsCore.SetMuffled(reason: string, isOn: boolean)
	muffleReasons[reason] = if isOn then true else nil
	local shouldMuffle = next(muffleReasons) ~= nil
	if shouldMuffle == isMuffled then return end
	isMuffled = shouldMuffle

	local info = if shouldMuffle then MUFFLE_IN else MUFFLE_OUT
	local goal = if shouldMuffle then MUFFLED else CLEAR
	for _, equalizer in getMuffles() do
		TweenService:Create(equalizer, info, goal):Play()
	end
end

-- ============================== Hush ==============================
-- The world unheard under a screen that covers it whole (EXTRACTED, the results, a teleport's cover): every world cue
-- eases out while anything asks, by a named reason as the muffle's, whatever plays or starts meanwhile (a body hovering
-- behind the black, a loop somewhere). The UI, the music and the voices go on. An effect of its own, as the settings
-- write the bus's Volume. Client only.
function SoundsCore.SetHushed(reason: string, isOn: boolean)
	hushReasons[reason] = if isOn then true else nil
	local shouldHush = next(hushReasons) ~= nil
	if shouldHush == isHushed then return end
	isHushed = shouldHush

	local equalizer = hush
	if not equalizer then
		local bus = buses[ESoundGroups.Effects]
		if not bus then return end
		equalizer = Instance.new("EqualizerSoundEffect")
		equalizer.Name = "Hush"
		equalizer.HighGain, equalizer.MidGain, equalizer.LowGain = 0, 0, 0
		equalizer.Parent = bus
		hush = equalizer
	end
	TweenService:Create(
		equalizer :: EqualizerSoundEffect,
		if shouldHush then HUSH_IN else HUSH_OUT,
		if shouldHush then HUSHED else CLEAR
	):Play()
end

-- ============================== Dull ==============================
-- The world's buses but Clear dulled by `share` (0 clear, 1 DULLED), every frame of an ease of the match's slow motion
-- (TimeController): an equalizer of their own beside the muffle's, so neither undoes the other. Client only.
function SoundsCore.SetDulled(share: number)
	if share == dulledShare then return end
	dulledShare = share
	local made = dulls
	if not made then
		made = {}
		for _, name in DULLED_BUSES do
			local bus = buses[name]
			if not bus then continue end
			local equalizer = Instance.new("EqualizerSoundEffect")
			equalizer.Name = "Dull"
			equalizer.Parent = bus
			made[#made + 1] = equalizer
		end
		dulls = made
	end

	for _, equalizer in made do
		equalizer.HighGain = DULLED.HighGain * share
		equalizer.MidGain = DULLED.MidGain * share
		equalizer.LowGain = DULLED.LowGain * share
	end
end

return SoundsCore
