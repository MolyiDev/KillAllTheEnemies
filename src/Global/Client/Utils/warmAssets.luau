-- Fetches what a class's abilities and a gun draw and play (models, clips, effect kits, sounds) in the background as it
-- becomes someone's, each once: a mesh, a clip or a sound asked for the first time comes down late (a Big Bite's head
-- rose with no clip, a pod's level-up drew nothing for 0.2 s, 2026-12-09; a boss's intro cues a second late,
-- 2026-12-11). Fed every player's class and worn pieces (EquipmentWearController), the class asked for
-- (LobbyController), the lobby's guns (WeaponsController, RangeController), every player's run ladder
-- (WeaponRunController), the run's next boss (BossIntroController) and what each place plays whoever is in it
-- (MatchController, LobbyController).
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local BogCore = require(ReplicatedStorage.GlobalShared.Core.BogCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local GargoyleCore = require(ReplicatedStorage.GlobalShared.Core.GargoyleCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local LichCore = require(ReplicatedStorage.GlobalShared.Core.LichCore)
local TData = require(ReplicatedStorage.Types.TData)

-- What one class's abilities share: kits under ReplicatedStorage.Effects, model folders under Models, uploaded clips
-- (name -> id) and the sounds under Sounds.Abilities whose names start with one of `Sounds`. A cast of any of its kinds
-- can reach the whole set (the Spitter Pod's level-up throws bogFx's kit, the Giant Pod's clips are BogCore's).
type TFamily = {
	Effects: { string },
	Models: { string },
	Clips: { [string]: number }?,
	Sounds: { string },
}

-- A gun's own pieces past what its data names: the models its spell flies (in its rarity's folder), its kit when not
-- `<ModelName>Fx`, and the sound folders under Sounds.Guns not named after its ModelName.
type TGunExtra = {
	Models: { string }?,
	Effects: { string }?,
	Sounds: { string }?,
}

local warmAssets = {}

local FAMILIES = table.freeze({
	Human = { Effects = { "HumanFx" }, Models = {}, Sounds = { "Decoy", "Foam", "Orbital" } },
	Minotaur = { Effects = { "MinotaurFx" }, Models = {}, Sounds = { "BullRush", "GhostAxe", "Frenzy", "Horns" } },
	Lich = {
		Effects = { "LichFx" },
		Models = { "Lich" },
		Clips = LichCore.GUARD_CLIPS,
		Sounds = { "Lance", "Grasp", "Doom", "Guard" },
	},
	Witch = { Effects = { "WitchFx" }, Models = { "Witch" }, Sounds = { "Potion", "Cauldron", "Broom", "Ride" } },
	Gargoyle = {
		Effects = { "GargoyleFx" },
		Models = { "Gargoyle" },
		Clips = GargoyleCore.CLIPS,
		Sounds = { "Statue", "StoneWard", "Shatter", "Shard", "Awakening", "Plinth" },
	},
	Bog = {
		Effects = { "BogFx" },
		Models = { "Bog" },
		Clips = BogCore.CLIPS,
		Sounds = { "Pod", "Spitter", "Bite", "Giant", "Overgrowth" },
	},
} :: { [string]: TFamily })

-- Every ability kind and class passive kind (TAbility.Kind, TClassPassive.Kind), by the family it draws with. A kind
-- missing here fetches nothing ahead (said once).
local KIND_FAMILIES = table.freeze({
	Decoy = "Human",
	FoamCannon = "Human",
	OrbitalCannon = "Human",
	BullRush = "Minotaur",
	GhostAxe = "Minotaur",
	Frenzy = "Minotaur",
	Horns = "Minotaur",
	CorpseLance = "Lich",
	GraveGrasp = "Lich",
	Doomsday = "Lich",
	Doom = "Lich",
	PotionToss = "Witch",
	Cauldron = "Witch",
	MidnightRide = "Witch",
	StoneWard = "Gargoyle",
	Shatter = "Gargoyle",
	Awakening = "Gargoyle",
	StoneHeart = "Gargoyle",
	SpitterPod = "Bog",
	BigBite = "Bog",
	Overgrowth = "Bog",
} :: { [string]: string })

-- gunFx's plain families, which every gun without a kit of its own is drawn in.
local PLAIN_KITS = table.freeze({ "PistolFx", "RifleFx", "SniperFx", "ShotgunFx" })

-- By ModelName.
local GUN_EXTRAS = table.freeze({
	Boulder = { Models = { "BoulderSmall" }, Effects = { "GargoyleFx" } },
	DiceCup = { Effects = { "DiceFx" } },
	DoubleAxe = { Effects = { "AxeFx" } },
	ElectricGuitar = { Effects = { "GuitarFx" }, Sounds = { "Guitar" } },
	FlareGun = { Sounds = { "Flare" } },
	FreezeRay = { Sounds = { "Freeze" } },
	FrogLauncher = { Models = { "LeapFrog", "LeapFrogBull" }, Effects = { "FrogFx" }, Sounds = { "Frog" } },
	HarpoonGun = { Effects = { "HarpoonFx" } },
	PoisonFlask = { Effects = { "FlaskFx" } },
	SharkLauncher = { Models = { "SwimShark", "SwimSharkBlack" }, Effects = { "SharkFx" }, Sounds = { "Shark" } },
	SkullStaff = { Models = { "FlamingSkull" }, Effects = { "SkullFx" } },
} :: { [string]: TGunExtra })

-- Sounds fetched by a start (hearOnce): this many started a frame (about 70 us each), this many in flight, each given
-- up on past this many seconds.
local HEAR = table.freeze({
	PER_FRAME = 10,
	IN_FLIGHT = 24,
	GIVE_UP_SECONDS = 8,
})

-- What a place plays whoever is in it and whatever they carry: folders under Sounds and kits under Effects, folders
-- fetched whole (paths from ReplicatedStorage: bodies and clips textured without a SurfaceAppearance), and models
-- staged (paths from ReplicatedStorage; a folder's children each).
type TPlace = { Sounds: { string }, Effects: { string }, Fetched: { { string } }, Drawn: { { string } } }
local PLACES = table.freeze({
	Game = {
		Sounds = {
			"Enemies",
			"Coin",
			"Gem",
			"Impacts",
			"Casings",
			"Debris",
			"Footsteps",
			"Equip",
			"Revive",
			"Items",
			"Upgrades",
			"Executions",
			"Treasure",
			"Events",
		},
		Effects = {
			"EnemyFx",
			"TelegraphFx",
			"StepFx",
			"ClawFx",
			"GoldFx",
			"NukeFx",
			"HealFx",
			"HealthUpFx",
			"ReviveFx",
			"UpgradeFx",
			"LeaderboardFx",
		},
		-- The Crystal Siege's turret gun is no player's, so no loadout fetches its sounds.
		Fetched = {
			{ "Models", "Enemies" },
			{ "Animations", "Enemies" },
			{ "Sounds", "Guns", "SiegeShot" },
			{ "Sounds", "Guns", "SiegeRelease" },
		},
		Drawn = { { "Models", "Events" } },
	},
	-- The AFK world is the lobby's code.
	Lobby = {
		Sounds = { "Footsteps", "Equip", "Build", "Craft", "Weapons", "Enemies", "Impacts", "Casings", "Debris" },
		Effects = { "StepFx", "EnemyFx", "LeaderboardFx" },
		Fetched = {},
		Drawn = {},
	},
} :: { [string]: TPlace })

-- A boss's own pieces past its sound bank, by ModelName: the kits it throws (the Spider Queen's beats are thrown in
-- the T-Rex's kit too), models under Models staged, and sounds it borrows from another bank (spiderSounds.STAND_INS),
-- paths from ReplicatedStorage.
type TBossExtra = { Effects: { string }, Drawn: { string }?, Sounds: { { string } }? }
local BOSS_EXTRAS = table.freeze({
	TRex = { Effects = { "TRexFx" }, Drawn = { "Dynamite" } },
	SpiderQueen = {
		Effects = { "SpiderFx", "TRexFx" },
		Sounds = { { "Sounds", "Bosses", "TRex", "Collapse" }, { "Sounds", "Bosses", "TRex", "Fall" } },
	},
} :: { [string]: TBossExtra })

-- What a worn piece's trick plays, by TEquipment.Trick: its folder under Sounds.Equipment and the kits it throws.
type TTrickExtra = { Sounds: string, Effects: { string } }
local TYRANT: TTrickExtra = { Sounds = "Tyrant", Effects = { "TRexFx" } }
local BROOD: TTrickExtra = { Sounds = "Brood", Effects = { "SpiderFx", "TRexFx" } }
local TRICK_EXTRAS = table.freeze({
	Roar = TYRANT,
	BoneShield = TYRANT,
	Stomp = TYRANT,
	Bite = BROOD,
	SilkTrail = BROOD,
	Impale = BROOD,
	SoulJar = { Sounds = "Lich", Effects = { "SoulFx" } },
	Trophies = { Sounds = "Minotaur", Effects = { "TrophyFx" } },
} :: { [string]: TTrickExtra })

-- PreloadAsync alone does not ready a model: it skips SurfaceAppearance (every model of ours is textured by one), and
-- what it fetches for an instance outside the scene may be dropped from memory (ContentProvider's reference). So each
-- model also gets a copy in the scene: held just behind the camera while the engine loads it (out of the picture, near
-- enough that a mesh's finest level of detail is the one asked for), then parked far under the world for good, which
-- keeps its mesh and textures loaded as the pools' parked rigs keep theirs.
local STAGE = table.freeze({
	BEHIND = CFrame.new(0, 0, 8),
	SECONDS = 3,
	PARKED = CFrame.new(0, -4400, 0),
})

-- What has been asked for, so a second word for the same class or gun (every Worn, every Sync) costs nothing.
local warmedClasses: { [number]: boolean } = {}
local warmedGuns: { [number]: boolean } = {}
local warmedBosses: { [number]: boolean } = {}
local warmedPlaces: { [string]: boolean } = {}
local warmedTricks: { [string]: boolean } = {}
-- Instances already sent to PreloadAsync: families and kits are shared between classes and guns.
local sent: { [Instance]: boolean } = {}
local clips: { [number]: Animation } = {}
local warnedKinds: { [string]: boolean } = {}
-- The copies still held behind the camera, each in a Model of its own (an equipment look is a Folder), and the folder
-- every copy stands in.
local warming: { Model } = {}
local stage: Folder? = nil
local stageUntil = 0
local stageStep: RBXScriptConnection? = nil
-- Every Sound ever asked for (Refresh goes over them again), and the ones waiting or loading; the ones waiting, in
-- order from `hearNext`; the ones still loading and when each started.
local known: { [Sound]: boolean } = {}
local knownList: { Sound } = {}
local queued: { [Sound]: boolean } = {}
local hearQueue: { Sound } = {}
local hearNext = 1
local hearing: { Sound } = {}
local hearingSince: { number } = {}
local hearStep: RBXScriptConnection? = nil

local function folderAt(path: { string }): Instance?
	local at: Instance? = ReplicatedStorage
	for _, name in path do
		at = if at then at:FindFirstChild(name) else nil
	end
	return at
end

local function addOnce(instance: Instance?, into: { Instance })
	if not instance or sent[instance] then return end
	sent[instance] = true
	table.insert(into, instance)
end

-- A model fetched and staged: `copies` are the instances a copy of each is staged for (a family folder's children).
local function addDrawn(instance: Instance?, into: { Instance }, drawn: { Instance }, copies: { Instance }?)
	if not instance or sent[instance] then return end
	addOnce(instance, into)
	for _, copied in copies or { instance } do
		table.insert(drawn, copied)
	end
end

-- Every child of `folder` whose name starts with one of `prefixes`.
local function addPrefixed(folder: Instance, prefixes: { string }, into: { Instance })
	for _, child in folder:GetChildren() do
		local name = child.Name
		for _, prefix in prefixes do
			if string.sub(name, 1, #prefix) ~= prefix then continue end
			addOnce(child, into)
			break
		end
	end
end

-- The bags a gun's data names (Sound, CycleSound, FlightSound, ..., a Strike's Sound one table down).
local function addSoundFields(record: { [string]: any }, sounds: Instance, into: { Instance })
	for key, value in record do
		if type(key) ~= "string" then continue end
		if type(value) == "string" and string.sub(key, -5) == "Sound" then
			addOnce(sounds:FindFirstChild(value), into)
		elseif type(value) == "table" and key ~= "Skins" then
			for innerKey, innerValue in value do
				if
					type(innerKey) == "string"
					and type(innerValue) == "string"
					and string.sub(innerKey, -5) == "Sound"
				then
					addOnce(sounds:FindFirstChild(innerValue), into)
				end
			end
		end
	end
end

local function addEquipment(modelName: string, into: { Instance }, drawn: { Instance })
	if modelName == "" then return end
	local equipment = folderAt({ "Models", "Equipment" })
	addDrawn(if equipment then equipment:FindFirstChild(modelName) else nil, into, drawn)
end

local function addFamily(family: TFamily, into: { Instance }, drawn: { Instance })
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	for _, name in family.Effects do
		addOnce(if effects then effects:FindFirstChild(name) else nil, into)
	end
	local models = ReplicatedStorage:FindFirstChild("Models")
	for _, name in family.Models do
		local folder = if models then models:FindFirstChild(name) else nil
		if folder then addDrawn(folder, into, drawn, folder:GetChildren()) end
	end
	for _, id in family.Clips or {} do
		if id == 0 or clips[id] then continue end
		local clip = Instance.new("Animation")
		clip.AnimationId = `rbxassetid://{id}`
		clips[id] = clip
		table.insert(into, clip)
	end
	local sounds = folderAt({ "Sounds", "Abilities" })
	if sounds then addPrefixed(sounds, family.Sounds, into) end
end

-- A copy nothing touches, hears or sees lit: anchored, out of every query, no shadow, its emitters and lights off.
local function quiet(copy: Instance)
	local all = copy:GetDescendants()
	table.insert(all, copy)
	for _, descendant in all do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
			descendant.CastShadow = false
		elseif
			descendant:IsA("ParticleEmitter")
			or descendant:IsA("Light")
			or descendant:IsA("Beam")
			or descendant:IsA("Trail")
		then
			(descendant :: any).Enabled = false
		elseif descendant:IsA("Sound") then
			descendant.Volume = 0
		end
	end
end

local function stageFolder(): Folder
	local found = stage
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "WarmAssets"
	made.Parent = Workspace
	stage = made
	return made
end

local function stepStage()
	local camera = Workspace.CurrentCamera
	local isWarming = os.clock() < stageUntil and camera ~= nil
	local at = if isWarming then (camera :: Camera).CFrame * STAGE.BEHIND else STAGE.PARKED
	for _, holder in warming do
		holder:PivotTo(at)
	end

	if isWarming then return end
	table.clear(warming)
	local step = stageStep
	if step then step:Disconnect() end
	stageStep = nil
end

-- A copy of each of `drawn` put in the scene, held behind the camera for STAGE.SECONDS, then parked. Placed by
-- stepStage before the frame is drawn, so none is ever seen where its source stands.
local function stageCopies(drawn: { Instance })
	if #drawn == 0 then return end
	local folder = stageFolder()

	for _, source in drawn do
		local holder = Instance.new("Model")
		holder.Name = source.Name
		local copy = source:Clone()
		quiet(copy)
		copy.Parent = holder
		holder.WorldPivot = holder:GetBoundingBox()
		holder.Parent = folder
		table.insert(warming, holder)
	end

	stageUntil = os.clock() + STAGE.SECONDS
	stepStage()
	if not stageStep then stageStep = RunService.PreRender:Connect(stepStage) end
end

-- Lets go of the Sounds that have loaded (or been given up on), then starts and stops a few more: the start is what
-- fetches one, and it goes on loading stopped.
local function stepHear()
	local now = os.clock()
	for i = #hearing, 1, -1 do
		if not hearing[i].IsLoaded and now - hearingSince[i] < HEAR.GIVE_UP_SECONDS then continue end
		queued[hearing[i]] = nil
		local last = #hearing
		hearing[i] = hearing[last]
		hearingSince[i] = hearingSince[last]
		hearing[last] = nil
		hearingSince[last] = nil
	end

	local started = 0
	while started < HEAR.PER_FRAME and #hearing < HEAR.IN_FLIGHT and hearNext <= #hearQueue do
		local sound = hearQueue[hearNext]
		hearNext += 1
		if sound.IsLoaded or not sound.Parent then
			queued[sound] = nil
			continue
		end
		-- Muted and stopped in the same frame, so nothing is heard and nothing clones it playing or silent.
		local volume = sound.Volume
		sound.Volume = 0
		sound:Play()
		sound:Stop()
		sound.Volume = volume
		started += 1
		table.insert(hearing, sound)
		table.insert(hearingSince, now)
	end

	if #hearing > 0 or hearNext <= #hearQueue then return end
	table.clear(hearQueue)
	hearNext = 1
	local step = hearStep
	if step then step:Disconnect() end
	hearStep = nil
end

-- Queues `sound` for stepHear unless it is loaded or already waiting.
local function queueHear(sound: Sound)
	if queued[sound] or sound.IsLoaded then return end
	queued[sound] = true
	table.insert(hearQueue, sound)
	if not hearStep then hearStep = RunService.Heartbeat:Connect(stepHear) end
end

-- Every Sound in or under `assets`, fetched by a start of the Sound itself (stepHear). PreloadAsync fails on an audio
-- asset this client has not played yet (13 of 13 takes a bag, even one at a time, 2026-12-11). What a Sound loads is
-- kept only while a loaded Sound holds it (a muted copy started and destroyed had lost it 45 s later, the source
-- started where it stands had not), and even then not for good: a match's earliest fetches were unloaded again a
-- minute in (the boss bank, 20 gun takes), so Refresh fetches what has gone again.
local function hearOnce(assets: { Instance })
	for _, asset in assets do
		local all = asset:GetDescendants()
		table.insert(all, asset)
		for _, sound in all do
			if not sound:IsA("Sound") or known[sound] or sound.SoundId == "" then continue end
			known[sound] = true
			table.insert(knownList, sound)
			queueHear(sound)
		end
	end
end

-- Every sound among `assets` is fetched by hearOnce. PreloadAsync walks the rest's descendants for their content (a
-- model's meshes, a kit's particle textures), then the models in `drawn` (all among `assets`) are staged. It yields, so
-- it runs on its own thread; a failed fetch is only fetched again on first use.
local function fetch(assets: { Instance }, drawn: { Instance })
	if #assets == 0 then return end
	hearOnce(assets)
	local sounds = ReplicatedStorage:FindFirstChild("Sounds")
	local rest: { Instance } = {}
	for _, asset in assets do
		if asset:IsA("Sound") or (sounds and asset:IsDescendantOf(sounds)) then continue end
		table.insert(rest, asset)
	end

	task.spawn(function()
		if #rest > 0 then pcall(ContentProvider.PreloadAsync, ContentProvider, rest) end
		stageCopies(drawn)
	end)
end

-- Fetches the assets of class `classId` (an EClassesIds; an unknown one does nothing).
function warmAssets.Class(classId: number)
	if warmedClasses[classId] then return end
	local class = DataCore.Classes.ById[classId]
	if not class then return end
	warmedClasses[classId] = true

	local assets: { Instance } = {}
	local drawn: { Instance } = {}
	local families: { [string]: boolean } = {}
	local kinds = table.create(4)
	for _, ability in class.Abilities do
		table.insert(kinds, ability.Kind)
	end
	if class.Ultimate then table.insert(kinds, class.Ultimate.Kind) end
	if class.Passive and class.Passive.Kind then table.insert(kinds, class.Passive.Kind) end
	for _, kind in kinds do
		local family = KIND_FAMILIES[kind]
		if family then
			families[family] = true
		elseif not warnedKinds[kind] then
			warnedKinds[kind] = true
			warn(`[warmAssets] no family for the kind {kind}: its assets come down on first use`)
		end
	end

	for name in families do
		addFamily(FAMILIES[name], assets, drawn)
	end

	-- Its own parts and what its movement brings (the Stone Wings), which a cast lends to a body wearing none.
	for _, lookName in class.Looks or {} do
		local look = EquipmentCore.LookByName[lookName]
		if not look then continue end
		addEquipment(look.ModelName, assets, drawn)
		local brings = if look.Cosmetic then look.Cosmetic.Brings else nil
		local brought = if brings then EquipmentCore.LookByName[brings] else nil
		if brought then addEquipment(brought.ModelName, assets, drawn) end
	end

	fetch(assets, drawn)
end

-- Fetches the assets of gun `gunId` in every look it has (an unknown one does nothing).
function warmAssets.Gun(gunId: number)
	if warmedGuns[gunId] then return end
	local gun = DataCore.Weapons.ById[gunId]
	if not gun then return end
	warmedGuns[gunId] = true

	local assets: { Instance } = {}
	local drawn: { Instance } = {}
	local extra = GUN_EXTRAS[gun.ModelName]
	addDrawn(GunsCore.GetModel(gun), assets, drawn)
	for look in gun.Skins or {} do
		addDrawn(GunsCore.GetModel(GunsCore.Look(gun, look)), assets, drawn)
	end
	local guns = folderAt({ "Models", "Guns", gun.Rarity })
	if guns and extra and extra.Models then
		for _, name in extra.Models do
			addDrawn(guns:FindFirstChild(name), assets, drawn)
		end
	end

	local effects = ReplicatedStorage:FindFirstChild("Effects")
	if effects then
		-- gunFx draws a gun in one of the plain families or in a kit of its own (gunFx.FamilyOf).
		for _, name in PLAIN_KITS do
			addOnce(effects:FindFirstChild(name), assets)
		end
		addOnce(effects:FindFirstChild(`{gun.ModelName}Fx`), assets)
		for _, name in (if extra then extra.Effects else nil) or {} do
			addOnce(effects:FindFirstChild(name), assets)
		end
	end

	local sounds = folderAt({ "Sounds", "Guns" })
	if sounds then
		local prefixes = { gun.ModelName }
		for _, prefix in (if extra then extra.Sounds else nil) or {} do
			table.insert(prefixes, prefix)
		end
		addPrefixed(sounds, prefixes, assets)
		addSoundFields(gun :: any, sounds, assets)
	end

	fetch(assets, drawn)
end

-- Fetches what boss `enemyId` plays: its sound bank (its data's Sounds.Group) and BOSS_EXTRAS. Its body and clips
-- come with the Game place's (PLACES).
function warmAssets.Boss(enemyId: number)
	if warmedBosses[enemyId] then return end
	local enemy = DataCore.Enemies.ById[enemyId]
	if not enemy then return end
	warmedBosses[enemyId] = true

	local assets: { Instance } = {}
	local drawn: { Instance } = {}
	local group = if enemy.Sounds then enemy.Sounds.Group else nil
	if group then addOnce(folderAt(string.split(`Sounds.{group}`, ".")), assets) end

	local extra = BOSS_EXTRAS[enemy.ModelName]
	if extra then
		local effects = ReplicatedStorage:FindFirstChild("Effects")
		for _, name in extra.Effects do
			addOnce(if effects then effects:FindFirstChild(name) else nil, assets)
		end
		local models = ReplicatedStorage:FindFirstChild("Models")
		for _, name in extra.Drawn or {} do
			addDrawn(if models then models:FindFirstChild(name) else nil, assets, drawn)
		end
		for _, path in extra.Sounds or {} do
			addOnce(folderAt(path), assets)
		end
	end

	fetch(assets, drawn)
end

-- Fetches again every sound asked for so far that has been unloaded since: a few hundred property reads when nothing
-- has. Called each time a wave's countdown starts (MatchController), so what was fetched long ago is ready again
-- before the fighting.
function warmAssets.Refresh()
	for _, sound in knownList do
		if not sound.Parent then continue end
		queueHear(sound)
	end
end

-- Fetches what place `name` (a PLACES key) plays whoever is in it, once.
function warmAssets.Place(name: string)
	local place = PLACES[name]
	if not place or warmedPlaces[name] then return end
	warmedPlaces[name] = true

	local assets: { Instance } = {}
	local drawn: { Instance } = {}
	local sounds = ReplicatedStorage:FindFirstChild("Sounds")
	for _, folder in place.Sounds do
		addOnce(if sounds then sounds:FindFirstChild(folder) else nil, assets)
	end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	for _, kit in place.Effects do
		addOnce(if effects then effects:FindFirstChild(kit) else nil, assets)
	end
	for _, path in place.Fetched do
		addOnce(folderAt(path), assets)
	end
	for _, path in place.Drawn do
		local at = folderAt(path)
		if not at then continue end
		local copies = if at:IsA("Folder") then at:GetChildren() else nil
		addDrawn(at, assets, drawn, copies)
	end

	fetch(assets, drawn)
end

-- Fetches what `pieces` (worn equipment) play as their tricks go off (TRICK_EXTRAS).
function warmAssets.Pieces(pieces: { TData.TEquipment })
	local assets: { Instance } = {}
	local equipment = folderAt({ "Sounds", "Equipment" })
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	for _, piece in pieces do
		local trick = piece.Trick
		if not trick or warmedTricks[trick] then continue end
		local extra = TRICK_EXTRAS[trick]
		if not extra then continue end
		warmedTricks[trick] = true
		addOnce(if equipment then equipment:FindFirstChild(extra.Sounds) else nil, assets)
		for _, kit in extra.Effects do
			addOnce(if effects then effects:FindFirstChild(kit) else nil, assets)
		end
	end

	fetch(assets, {})
end

return warmAssets
