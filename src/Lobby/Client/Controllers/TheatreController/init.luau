--!nonstrict
-- The SHOP's theatre (Workspace.Lobby.Map.Buildings.SHOP.Theatre, Maps.md section 14), on this client only: the glass
-- case where the shop's featured things play their scenes in the world, one this player does not own picked at
-- random, with the game's own effects, sounds and zombies (a class bundle's show through the shop's own scene code,
-- ShopController/Stage/Show; the Shark Launcher's through SharkShow), switched, bought and heard through the hologram on
-- the glass (Screens: its sound is off until the player turns it on). A show runs only while the camera is near
-- enough to see it (a screen's show room takes it down, and the same show starts over behind the frost as the camera
-- comes back), and stands still behind the frost while a screen covers the lobby; between two, the glass frosts over
-- and clears off the next. A place without the theatre (the AFK world) has none of it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local BlurController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BlurController)
local enemyImpacts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.enemyImpacts)
local stepFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.stepFx)
local thrownPieces = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.thrownPieces)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local RangeController = require(script.Parent.RangeController)
local ShopController = require(script.Parent.ShopController)
local Parts = require(script.Parent.ShopController.Parts)
local Show = require(script.Parent.ShopController.Stage.Show)
local Zombies = require(script.Parent.ShopController.Stage.Show.Zombies)
local BogMonsterCase = require(script.Parent.ShopController.Stage.Show.BogMonsterCase)
local GargoyleCase = require(script.Parent.ShopController.Stage.Show.GargoyleCase)
local LichCase = require(script.Parent.ShopController.Stage.Show.LichCase)
local MinotaurCase = require(script.Parent.ShopController.Stage.Show.MinotaurCase)
local WitchCase = require(script.Parent.ShopController.Stage.Show.WitchCase)
local RangeCore = require(ReplicatedStorage.Shared.Core.RangeCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local UiClock = require(game:GetService("StarterPlayer").StarterPlayerScripts.GlobalClient.UI.UiClock)
local Case = require(script.Case)
local Screens = require(script.Screens)
local SharkShow = require(script.SharkShow)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local LocalPlayer = Players.LocalPlayer

local TheatreController = {}

local Tune = table.freeze({
	-- How long to look for the theatre as the lobby streams in.
	FIND_SECONDS = 30,
	-- A show starts while the camera is within RUN_DISTANCE of the case, and is taken down once it is past
	-- STOP_DISTANCE, wherever the body is: a screen's show room or the lobby's entrance takes the camera far off with
	-- the body still at the glass, and a show run on unseen cost 1.2 ms a frame (profiled 2026-12-08).
	RUN_DISTANCE = 110,
	STOP_DISTANCE = 130,
	-- Nor while the case is off the screen for longer than this (seconds), and the hologram stands still: the lobby's
	-- spawn faces away from the shop, 39 studs from it, and the two ran on behind the camera at 1 ms a frame in Studio
	-- and most of the phone's 10 ms of client scripts (performance/phone). The grace keeps a look round from
	-- restarting the show.
	UNSEEN_GRACE = 1.5,
	-- Unseen, the show stands still where it is; past this many seconds it is taken down, to start again when next seen.
	REST_SECONDS = 45,
	BOUNDS_SECONDS = 3,
	-- A show that could not be set up (no body to copy yet, the zombies not in) is tried again this much later.
	RETRY_SECONDS = 1,
	-- The shark's show plays this long past its closing pose's start, then the next comes on; a class's show this long
	-- past its ending's (scene.Loop.From): it stood on looking out for 11 s (the user's, 2026-12-09: "change like 3s
	-- after it finished the show").
	AFTER_LOOP = 5,
	AFTER_ENDING = 3,
	-- The frost over the glass between two shows: how long it stays thick while the next is set up.
	FROST_HOLD = 0.25,
	-- The landing dust's colour: the case's floor.
	FLOOR_COLOR = Color3.fromRGB(62, 64, 72),
	-- The hero's footsteps as FootstepsController plays a body's: each take's own Volume jittered down to STEP_LEAST of
	-- it, a run's a gait louder and a hoof's scrape (a skid's takes) quieter; the floor under the foot looked for
	-- STEP_PROBE down from STEP_PROBE / 2 over it.
	STEP_LEAST = 0.82,
	STEP_RUN = 1.2,
	STEP_SKID = 0.79,
	STEP_PROBE = 4,
	-- The zombies voiced as the match voices its bodies (EnemiesController's Tune): a body's hit at most once in
	-- HIT_SOUND_DEBOUNCE, a groan from one of them every IDLE_GROAN_MIN to MAX seconds, a swing's snarl at most once
	-- in ATTACK_SNARL_GAP; one hit and one death cry a frame however many a blow strikes (a volley is one sound).
	HIT_SOUND_DEBOUNCE = 0.5,
	IDLE_GROAN_MIN = 1.6,
	IDLE_GROAN_MAX = 3.4,
	ATTACK_SNARL_GAP = 0.25,
})

-- A floor's footsteps (Sounds.Footsteps.<Set>), as FootstepsController maps a material: soft, gritty, or hard (anything
-- else).
local STEP_SETS: { [Enum.Material]: string } = {
	[Enum.Material.Grass] = "Footsteps.Grass",
	[Enum.Material.LeafyGrass] = "Footsteps.Grass",
	[Enum.Material.Mud] = "Footsteps.Grass",
	[Enum.Material.Fabric] = "Footsteps.Grass",
	[Enum.Material.Sand] = "Footsteps.Sand",
	[Enum.Material.Sandstone] = "Footsteps.Sand",
	[Enum.Material.Ground] = "Footsteps.Sand",
	[Enum.Material.Pebble] = "Footsteps.Sand",
	[Enum.Material.Snow] = "Footsteps.Sand",
}
local STEP_SET = "Footsteps.Stone"

-- What the scene's hero is built from (Show/Hero): a body still replicating, or falling out of the world, lacks some.
local HERO_PARTS = table.freeze({
	"HumanoidRootPart",
	"Torso",
	"Head",
	"Left Arm",
	"Right Arm",
	"Left Leg",
	"Right Leg",
})

-- The shows, by offer: what plays it (Bundle: a class bundle's scene, through Show.InWorld; Shark: SharkShow).
local ALL_SHOWS = {
	{ Offer = "LichBundle", Kind = "Bundle", Scene = LichCase },
	{ Offer = "MinotaurBundle", Kind = "Bundle", Scene = MinotaurCase },
	{ Offer = "GargoyleBundle", Kind = "Bundle", Scene = GargoyleCase },
	{ Offer = "BogMonsterBundle", Kind = "Bundle", Scene = BogMonsterCase },
	{ Offer = "WitchBundle", Kind = "Bundle", Scene = WitchCase },
	{ Offer = "SharkLauncher", Kind = "Shark" },
}
-- Those of offers on sale: one whose pass is not created yet plays only on the shop's bench (Parts.IsShown).
local SHOWS = {}
for _, entry in ALL_SHOWS do
	if Parts.IsShown(ShopCore.ByName[entry.Offer]) then table.insert(SHOWS, entry) end
end
table.freeze(SHOWS)

-- The stage's frame: its Stage part on the floor, turned so the scene's +Z (its lens's side) faces the glass.
local TURN = CFrame.Angles(0, math.pi, 0)

local case: Case.TCase? = nil
local castFolder: Folder? = nil
-- What the surfaces show (Screens), the sound's toggle among it: off until the player turns it on.
local screens = Screens.NewState(#SHOWS)
-- The stage's walls (flat): what the shows throw stays inside them.
local room: thrownPieces.TRoom? = nil
-- The show on: its entry, its step and end, its world, the hatches it still opens (sorted by when) and when it ends.
local current = nil
local lastOffer: string? = nil
-- The show the hologram's arrows asked for, which comes on next instead of a pick.
local asked = nil
-- What the case is doing: "Off" (no show), "Playing", "Leaving" (frosting over before the next).
local phase = "Off"
-- The show being set up, a part of it a frame (begin): its entry and the thread doing it.
local settingUp: { Entry: any, Thread: thread }? = nil
-- The zombies' voices: the bodies of the show on (landed, so heard), each body's last hit sound, when the next groan
-- and snarl may come, and the frame each of a hit and a death cry was last voiced in.
local voiced = {}
local hitSoundAt: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any
local nextGroanAt, nextSnarlAt = 0, 0
local voiceFrame, hitFrame, deathFrame = 0, -1, -1
local phaseAt = 0
local retryAt = 0
-- The case's bounding sphere, when it is next measured, and when the case was last in the camera's view.
local caseCentre = Vector3.zero
local caseRadius = 0
local boundsAt = 0
local inViewAt = -math.huge
-- Whether a screen covers the lobby, and when that last changed.
local isCovered = false
local coveredAt = 0
-- Since when the show on stands still with nobody looking, or nil.
local restingFrom: number? = nil

-- The local body's copy as the scene's hero: the character as the lobby dresses it, less what it holds and wears
-- from the equipment screen (ShopController's avatarCopy). None until the body's appearance is in: a copy taken just
-- after a spawn stayed bare for the whole show (no clothes, the default face), so the show is tried again later. Nor
-- until every part is: the appearance can be in before them, and a hero without its root threw half set up, its body
-- left standing in the lobby.
local function avatarCopy(): Model?
	local character = LocalPlayer.Character
	if not character or not LocalPlayer:HasAppearanceLoaded() then return nil end
	for _, name in HERO_PARTS do
		if not character:FindFirstChild(name) then return nil end
	end

	local wasArchivable = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = wasArchivable
	if not copy then return nil end
	for _, child in copy:GetChildren() do
		-- A hat whose Handle has not replicated: the scene reads every accessory's.
		local isEmptyHat = child:IsA("Accessory") and not child:FindFirstChild("Handle")
		if isEmptyHat or child:IsA("Tool") or child:IsA("BaseScript") or child.Name == "Equipment" then
			child:Destroy()
		end
	end
	return copy
end

-- The next show in ALL_SHOWS' order after the one just shown that this player has not bought; the very next one when
-- they own them all. Never picked at random: a random pick read as a broken order (the user's, 2026-12-09).
local function pickShow(): any
	local count = #SHOWS
	local last = 0
	for index, entry in SHOWS do
		if entry.Offer == lastOffer then last = index end
	end
	local nextOne = nil
	for step = 1, count do
		local entry = SHOWS[(last + step - 1) % count + 1]
		nextOne = nextOne or entry
		if not ShopController.Owns(entry.Offer) then return entry end
	end
	return nextOne
end

-- The neon and the surfaces for `entry`'s offer.
local function dressFor(entry, now: number)
	local look = ShopController.LookOf(entry.Offer)
	local color = if look then look.Accent else Color3.new(1, 1, 1)
	Case.SetAccent(case, color, now)
	Case.Glint(case, now)
	screens.Offer(entry.Offer)
	screens.Accent(color)
	screens.ChangedAt(UiClock.Now())
	screens.IsOwned(ShopController.Owns(entry.Offer))
	screens.Index(table.find(SHOWS, entry) or 1)
end

-- Whether the show's sound is to be heard.
local function isHeard(): boolean
	return not isCovered and not restingFrom and not screens.IsMuted()
end

-- The sound's toggle told to what plays the shows' sounds outside this module: the shark's hooks and the bricks'
-- landings (the shared pools play them, so the case's room hushes them).
local function applyHeard()
	SharkShow.SetHeard(isHeard())
	if room then room.IsHushed = not isHeard() end
end

-- The sounds of what `offerName` gives (its class's abilities, its weapons'), fetched as its show comes on: looked up
-- only as a cue plays, the first of each would start late once the player turns the sound on.
local function warmOffer(offerName: string)
	local offer = ShopCore.ByName[offerName]
	if not offer then return end
	local gunIds = {}
	for _, content in offer.Contents do
		local gun = if content.Kind == "Gun" and content.Name then LoadoutCore.ByName[content.Name] else nil
		if gun then table.insert(gunIds, gun.Id) end
	end
	warmAssets.ShowSounds(offerName, offer.Class, gunIds)
end

-- The show settingUp names set up on the stage, a part of it a frame: in one, it was a frame of 94 to 126 ms on a phone at
-- every change of show (LOOP.md, 2026-12-30). Run as a thread, resumed each frame with the time alone (stepSetUp); returns
-- whether the show is on.
local function begin(now: number): boolean
	local entry = (settingUp :: any).Entry
	warmOffer(entry.Offer)
	local stage = case.Stage
	local frame = CFrame.new(stage.Position.X, stage.Position.Y - stage.Size.Y / 2, stage.Position.Z) * TURN
	local world = Instance.new("Folder")
	world.Name = "TheatreShow"
	world.Parent = castFolder
	local floorParams = RangeCore.SightParams()
	local cue = function(kind: string, name: string, at: Vector3, volume: number?)
		if not isHeard() then return end
		if kind == "Ability" then
			SoundsCore.PlayWorldNamed("Abilities", name, at, volume)
		elseif kind == "Flask" then
			SoundsCore.PlayWorldNamed("Guns.PoisonFlask", name, at, volume)
		elseif volume then
			local take = SoundsCore.FindRandom("Guns.DoubleAxe", name)
			if take then SoundsCore.PlayWorldSound(take, at, volume) end
		else
			SoundsCore.PlayWorldRandom("Guns.DoubleAxe", name, at)
		end
	end
	-- A foot of the hero's down: the floor's dust kicked back from its way and, heard, a take of its floor's gait.
	local stepped = function(at: Vector3, gait: string, way: Vector3)
		local down = Vector3.yAxis * Tune.STEP_PROBE
		-- With no params a cast would find the hero's own legs: the case's floor is only looked for among the SHOP's.
		local floor = if floorParams then Workspace:Raycast(at + down / 2, -down, floorParams) else nil
		local foot = if floor then floor.Position else at
		stepFx.Step(foot, Vector3.yAxis, Tune.FLOOR_COLOR, -way, gait == "Run")
		if not isHeard() then return end
		local set = (if floor then STEP_SETS[floor.Material] else nil) or STEP_SET
		local takes = SoundsCore.FindTakes(set, if gait == "Run" then "Walk" else gait)
		if not takes then return end
		local scale = if gait == "Run" then Tune.STEP_RUN elseif gait == "Skid" then Tune.STEP_SKID else 1
		local jitter = Tune.STEP_LEAST + math.random() * (1 - Tune.STEP_LEAST)
		SoundsCore.PlayWorldSound(SoundsCore.RollTake(takes), foot, scale * jitter)
	end
	-- A loop of Sounds.Abilities' on a part of the show's (its moves fade, mute and destroy it).
	local loop = function(name: string, part: BasePart): Sound?
		local source = SoundsCore.FindNamed("Abilities", name)
		if not source then return nil end
		local sound = source:Clone()
		sound.Parent = part
		sound:Play()
		return sound
	end
	local landed = function(at: Vector3, size: number)
		stepFx.Land(at, Vector3.yAxis, Tune.FLOOR_COLOR, math.clamp(size / 2, 0.3, 1))
		if isHeard() then SoundsCore.PlayWorldNamed("Abilities", "FrenzyStep", at) end
		Case.Flash(case, 0.35, os.clock())
	end
	table.clear(voiced)
	local zombieLanded = function(zombie)
		table.insert(voiced, zombie)
		stepFx.Land(zombie.Feet, Vector3.yAxis, Tune.FLOOR_COLOR, 0.55)
		if isHeard() then SoundsCore.PlayWorldRandom("Build", "Land", zombie.Feet) end
	end
	-- A blow's hit and a kill's death cry and its gore, as the match plays them (EnemyImpacts).
	local struck = function(zombie, isKilled: boolean)
		if not isHeard() then return end
		local at = zombie.Feet + Vector3.yAxis * 3
		if isKilled then
			enemyImpacts.AddKills(1, at)
			if deathFrame == voiceFrame then return end
			deathFrame = voiceFrame
			enemyImpacts.PlayHit(zombie.Data, at, at)
			enemyImpacts.PlayDeath(zombie.Data, at, at, false)
			return
		end
		local clock = os.clock()
		if hitFrame == voiceFrame or clock - (hitSoundAt[zombie] or -math.huge) < Tune.HIT_SOUND_DEBOUNCE then
			return
		end
		hitFrame = voiceFrame
		hitSoundAt[zombie] = clock
		enemyImpacts.PlayHit(zombie.Data, at, at)
	end
	-- The snarl on a swing's wind-up (its data's Attack).
	local swung = function(zombie)
		local clock = os.clock()
		local sounds = if zombie.Data then zombie.Data.Sounds else nil
		if not isHeard() or not sounds or not sounds.Attack or clock < nextSnarlAt then return end
		nextSnarlAt = clock + Tune.ATTACK_SNARL_GAP
		SoundsCore.PlayWorldNamed(sounds.Group, sounds.Attack, zombie.Feet + Vector3.yAxis * 3)
	end

	-- leaveAt: when the next show comes on (the scene's clock).
	local show, step, stop, leaveAt, hatches = nil, nil, nil, 0, {}
	if entry.Kind == "Bundle" then
		local avatar = avatarCopy()
		if not avatar then
			world:Destroy()
			return false
		end
		coroutine.yield()
		Show.Dress(avatar, entry.Scene.Worn)
		coroutine.yield()
		local scene = Show.Placed(entry.Scene, frame)
		show, step, stop = Show.InWorld({
			Scene = scene,
			World = world,
			Avatar = avatar,
			FloorParams = floorParams,
			Cue = cue,
			Landed = landed,
			Stepped = stepped,
			Loop = loop,
			ZombieLanded = zombieLanded,
			Struck = struck,
			Swung = swung,
			Room = room,
			IsHeard = isHeard,
		})
		if not show then
			world:Destroy()
			return false
		end
		leaveAt = scene.Loop.From + Tune.AFTER_ENDING
		-- Every body's way in through its hatch, opened as it drops: the hero's first.
		for _, beat in scene.Beats do
			if beat.Move == "Drop" or beat.Move == "Descend" then
				table.insert(hatches, { At = beat.At, Where = scene.Hero.At })
			end
			-- A statue falls through the hatch it lands under (the Gargoyle's Stone Ward), opened as it comes.
			if beat.Move == "Ward" then table.insert(hatches, { At = beat.At + 0.2, Where = beat.Spot }) end
		end
		for _, zombie in scene.Zombies do
			if zombie.Delay and zombie.Delay > 0 then
				table.insert(hatches, { At = zombie.Delay, Where = zombie.At })
			end
		end
		table.sort(hatches, function(a, b)
			return a.At < b.At
		end)
	else
		local seconds = 0
		show, step, stop, seconds = SharkShow.New({
			Frame = frame,
			World = world,
			FloorParams = floorParams,
			Struck = struck,
			Swung = swung,
			ZombieLanded = zombieLanded,
			Room = room,
		})
		if not show then
			world:Destroy()
			return false
		end
		hatches = SharkShow.Hatches(show)
		leaveAt = seconds + Tune.AFTER_LOOP
	end
	now = coroutine.yield()

	current = {
		Entry = entry,
		Show = show,
		Step = step,
		Stop = stop,
		World = world,
		Hatches = hatches,
		LeaveAt = leaveAt,
	}
	lastOffer = entry.Offer
	dressFor(entry, now)
	-- Come on as a screen opens, it stays behind the frost.
	Case.Frost(case, isCovered, now)
	phase, phaseAt = "Playing", now
	return true
end

-- The show on taken down at once.
local function finish()
	if not current then return end
	local ending = current
	current = nil
	ending.Stop()
	ending.World:Destroy()
end

-- The case let go: no show, its glass clear, its marquee dark.
local function goDark(now: number)
	finish()
	phase, phaseAt = "Off", now
	Case.Frost(case, false, now)
	screens.Offer(nil)
end

-- The next part of the show being set up. One that could not be is tried again a while later, the case dark until then.
local function stepSetUp(now: number)
	local setUp = settingUp
	if not setUp then return end
	local isFine, isOn = coroutine.resume(setUp.Thread, now)
	if coroutine.status(setUp.Thread) ~= "dead" then return end

	settingUp = nil
	if isFine and isOn then
		asked = nil
		return
	end
	asked = setUp.Entry
	if phase == "Leaving" then goDark(now) end
	retryAt = now + Tune.RETRY_SECONDS
	if isFine then return end
	-- What it had stood on the stage by then, or every try would leave another.
	if castFolder then castFolder:ClearAllChildren() end
	error(isOn)
end

-- The show on ends: the glass frosts over, and the next (`nextEntry`, or a pick) comes on behind it.
local function leave(now: number, nextEntry: any?)
	if phase ~= "Playing" then return end
	asked = nextEntry
	phase, phaseAt = "Leaving", now
	Case.Frost(case, true, now)
	Case.Flash(case, 0.6, now)
end

-- Now and then one of the show's standing bodies groans (its data's Idle), as a match's crowd does.
local function groan(now: number)
	if now < nextGroanAt or not isHeard() then return end
	nextGroanAt = now + Tune.IDLE_GROAN_MIN + math.random() * (Tune.IDLE_GROAN_MAX - Tune.IDLE_GROAN_MIN)
	local count = #voiced
	if count == 0 then return end
	local start = math.random(count)
	for offset = 0, count - 1 do
		local zombie = voiced[(start + offset - 1) % count + 1]
		local sounds = if zombie.Data then zombie.Data.Sounds else nil
		if not Zombies.IsUp(zombie) or not sounds or not sounds.Idle then continue end
		SoundsCore.PlayWorldNamed(sounds.Group, sounds.Idle, zombie.Feet + Vector3.yAxis * 3)
		return
	end
end

-- Whether the case's bounding sphere is inside a cone round the camera's view. The sphere is measured again every
-- BOUNDS_SECONDS: the case is still streaming in when it is set up, and its box then came out twice its size.
local function isInView(camera: Camera, eye: Vector3, now: number): boolean
	if now >= boundsAt and case then
		boundsAt = now + Tune.BOUNDS_SECONDS
		local box, size = case.Model:GetBoundingBox()
		caseCentre, caseRadius = box.Position, size.Magnitude / 2
	end
	local offset = caseCentre - eye
	local distance = offset.Magnitude
	if distance <= caseRadius then return true end
	local viewport = camera.ViewportSize
	local tanY = math.tan(math.rad(camera.FieldOfView) / 2)
	local tanX = tanY * viewport.X / math.max(viewport.Y, 1)
	local reach = math.atan(math.sqrt(tanX * tanX + tanY * tanY)) + math.asin(caseRadius / distance)
	return camera.CFrame.LookVector:Dot(offset / distance) >= math.cos(reach)
end

-- A screen over the lobby frosts the glass and, once it is thick, holds the show where it is: ran on, it cost a phone
-- 2 ms of every frame of every screen. Held, never taken down: setting it up again would hitch as the screen shuts.
-- Returns whether it is held.
local function isHeld(now: number): boolean
	-- Not every screen blurs what is behind it (the settings, the donations).
	if (RangeController.IsCovered() or BlurController.IsBlurred()) ~= isCovered then
		isCovered = not isCovered
		coveredAt = now
		if phase == "Playing" then Case.Frost(case, isCovered, now) end
		applyHeard()
	end
	return isCovered and now - coveredAt > Case.FROST_ON + Tune.FROST_HOLD
end

local function step()
	local now = os.clock()
	if isHeld(now) then return end
	voiceFrame += 1

	local camera = Workspace.CurrentCamera
	local eye = camera.CFrame.Position
	local distance = (eye - case.Stage.Position).Magnitude
	if distance <= Tune.STOP_DISTANCE and isInView(camera, eye, now) then inViewAt = now end
	local isLooked = now - inViewAt <= Tune.UNSEEN_GRACE
	local isNear = distance <= Tune.RUN_DISTANCE and isLooked
	local isSeen = distance <= Tune.STOP_DISTANCE and isLooked

	if isSeen and restingFrom then
		restingFrom = nil
		applyHeard()
	end
	if isNear ~= screens.IsActive() then screens.IsActive(isNear) end
	Screens.Step(screens)
	if settingUp then
		stepSetUp(now)
	elseif phase == "Off" then
		if not isNear or isCovered or now < retryAt then return end
		settingUp = { Entry = asked or pickShow(), Thread = coroutine.create(begin) }
	elseif not isSeen then
		-- Nothing of a show runs unseen. A look round the plaza finds it again where it was: set up at every look back, it
		-- was a frame of 75 ms on a phone each time.
		if not restingFrom then
			restingFrom = now
			applyHeard()
		end
		if now - restingFrom < Tune.REST_SECONDS then return end
		restingFrom = nil
		applyHeard()
		if phase == "Playing" and current then asked = current.Entry end
		goDark(now)
		Case.Frost(case, true, now)
		return
	elseif phase == "Playing" and current then
		current.Step()
		groan(now)
		-- Each hatch flares as its body drops through it.
		local clock = current.Show.Clock
		local hatches = current.Hatches
		while hatches[1] and hatches[1].At <= clock do
			local index = Case.HatchNear(case, table.remove(hatches, 1).Where)
			if index then Case.Open(case, index, now) end
		end
		if clock >= current.LeaveAt then leave(now) end
	elseif phase == "Leaving" then
		if current then current.Step() end
		if now - phaseAt >= Case.FROST_ON + Tune.FROST_HOLD then
			finish()
			settingUp = { Entry = asked or pickShow(), Thread = coroutine.create(begin) }
		end
	end
	Case.Step(case, now)
end

-- What the hologram's presses do: the arrows switch to the show before or after this one (frosting over first), BUY
-- opens the offer's card, the toggle turns the show's sound on or off.
local actions: Screens.TActions = {
	Previous = function()
		local index = (screens.Index() - 2) % #SHOWS + 1
		leave(os.clock(), SHOWS[index])
	end,
	Next = function()
		local index = screens.Index() % #SHOWS + 1
		leave(os.clock(), SHOWS[index])
	end,
	Buy = function()
		local offer = screens.Offer()
		if offer and not screens.IsOwned() then ShopController.ShowOffer(offer) end
	end,
	ToggleSound = function()
		screens.IsMuted(not screens.IsMuted())
		applyHeard()
	end,
}

local function setUp(found: Model)
	local caseModel = found:FindFirstChild("Case")
	if not caseModel then return end
	local playerGui = LocalPlayer:WaitForChild("PlayerGui")
	case = Case.New(caseModel)
	if not case then return end
	Screens.Mount(
		caseModel,
		playerGui,
		screens,
		actions,
		{ Face = ShopController.Face, LookOf = ShopController.LookOf }
	)
	castFolder = Instance.new("Folder")
	castFolder.Name = "Theatre"
	castFolder.Parent = Workspace
	-- The bricks the shows' blows throw stay behind the glass: the stage, from the sill's back to the back wall.
	local sill, left, right, back =
		caseModel:FindFirstChild("Sill"),
		caseModel:FindFirstChild("AccentFloorLeft"),
		caseModel:FindFirstChild("AccentFloorRight"),
		caseModel:FindFirstChild("AccentFloorBack")
	if sill and left and right and back then
		room = {
			Min = Vector2.new(left.Position.X - left.Size.X / 2, sill.Position.Z + sill.Size.Z / 2),
			Max = Vector2.new(right.Position.X + right.Size.X / 2, back.Position.Z + back.Size.Z / 2),
		}
		table.insert(thrownPieces.Rooms, room)
	end
	applyHeard()
	-- The lobby's effects find their floor through the range's params, made before the theatre streamed in: asked
	-- again, the shared params take the SHOP's room in.
	RangeCore.SightParams()
	RunService.Heartbeat:Connect(frameLabel("TheatreController", step))
end

TheatreController.OnStart = function()
	task.spawn(function()
		local lobby = Workspace:WaitForChild("Lobby", Tune.FIND_SECONDS)
		local map = if lobby then lobby:WaitForChild("Map", Tune.FIND_SECONDS) else nil
		local buildings = if map then map:WaitForChild("Buildings", Tune.FIND_SECONDS) else nil
		local shop = if buildings then buildings:WaitForChild("SHOP", Tune.FIND_SECONDS) else nil
		local found = if shop then shop:WaitForChild("Theatre", Tune.FIND_SECONDS) else nil
		if found and found:IsA("Model") then setUp(found) end
	end)
end

return Ignis.Register(TheatreController)
