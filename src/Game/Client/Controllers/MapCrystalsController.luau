-- The crystals a map is built with, as this client shows them (MapCrystalsService; the drawing is Utils/mapCrystalsShow):
-- read off the map as it comes in, put up a few a frame, and moved by the server's word. A crystal it has never told of
-- is broken: its bare rock stands until it does. This owns what is this player's alone: the cues, the hum of the ones
-- near them, and the view's shake. The map's webs are stepped from here too (Utils/mapSilk).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local bore = require(script.Parent.Parent.Utils.bore)
local mapCrystalsShow = require(script.Parent.Parent.Utils.mapCrystalsShow)
local mapSilk = require(script.Parent.Parent.Utils.mapSilk)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local targetHits = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.targetHits)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local MapCrystalsCore = require(ReplicatedStorage.Shared.Core.MapCrystalsCore)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)

local ServerNetworkMapCrystals = NetworkMeta.Server.MapCrystals

local SOUND_GROUP = "Events"

local Tune = table.freeze({
	-- Built this many a frame as the map comes in: each is some forty parts and textures.
	BUILDS_A_FRAME = 1,
	-- And stood this many a frame: as a run starts, and at a rest, the server stands all of them in one packet (325 ms of a
	-- phone's opening).
	RAISES_A_FRAME = 1,
	-- The view shakes full within NEAR studs of a break and not at all past REACH.
	SHAKE_NEAR = 20,
	SHAKE_REACH = 120,
	SHAKE_ROUGHNESS = 0.4,
	-- A growth is heard within this far: a rest grows dozens at once.
	GROW_HEARD = 70,
	-- The nearest one standing within HUM_REACH hums, looked for every HUM_SECONDS, faded over HUM_FADE. Its cue is
	-- its own, far under an event crystal's (CrystalHum, a warning) and full only within 10 studs: most of the cave is
	-- in reach of one.
	HUM_REACH = 34,
	HUM_SECONDS = 0.4,
	HUM_FADE = 0.6,
	-- A fall's sound swells to the smash at its end, this long whole: a short fall comes in part way.
	FALL_SOUND = 1.2,
	-- A body's hits draw no flesh until this long after its end.
	BARREN_HOLD = 1,
	-- What one that stays keeps of its light once the living crystal has drunk from them all.
	DRAINED = 0.4,
})

-- What the server says of a slot: its body (nil: broken), as Stood gives it.
type TTold = { InstanceId: number, MaxHealth: number, Stage: number, IsShown: boolean }
type THum = { Slot: number, Sound: Sound, Volume: number, Share: number, IsEnding: boolean }

local MapCrystalsController = {}

-- The map's crystals by slot, once it is in; those not yet put up; and what was told of one before it was.
local spots: { [number]: MapCrystalsCore.TSpot } = {}
local waiting: { MapCrystalsCore.TSpot } = {}
local isUp: { [number]: boolean } = {}
local told: { [number]: TTold } = {}
-- The slots told to stand and not drawn so yet, in the order they were told (each at most once).
local rising: { number } = {}
-- What the living crystal has left each of its light, once it has drunk (Blue): one not put up yet is put up so.
local left: { [number]: number } = {}
local isRead = false
-- This player's body has come, and it comes after the whole map: the map's parts reach a client over several frames, and read
-- from the first of them it had no crystals, for the whole run (92 of 147 joins of the phone's).
local isMapWhole = false
local hasAskedForRoof = false
local arena: Instance?
local hums: { THum } = {}
local nextHumAt = 0
local releaseAt: { [number]: number } = {}
local lastFrameAt = os.clock()

mapCrystalsShow.OnCue = function(name: string, at: Vector3)
	if name == "MapCrystalGrow" then
		local camera = Workspace.CurrentCamera
		if camera and (camera.CFrame.Position - at).Magnitude > Tune.GROW_HEARD then return end
	end
	SoundsCore.PlayWorldNamed(SOUND_GROUP, name, at)
end

mapCrystalsShow.OnFall = function(riding: BasePart, seconds: number)
	local sound = SoundsCore.PlayNamedOnPart(SOUND_GROUP, "MapCrystalFall", riding)
	if sound then sound.TimePosition = math.max(Tune.FALL_SOUND - seconds, 0) end
end

mapCrystalsShow.OnFeel = function(at: Vector3, feel: Vector3)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local distance = (camera.CFrame.Position - at).Magnitude
	local share = 1 - math.clamp((distance - Tune.SHAKE_NEAR) / (Tune.SHAKE_REACH - Tune.SHAKE_NEAR), 0, 1)
	if share <= 0 then return end
	CameraController.Shake(feel.X * share, Tune.SHAKE_ROUGHNESS, feel.Y)
	if feel.Z > 0 then fovPunch.Punch(feel.Z * share, feel.Y * 0.6) end
end

local function raise(slot: number, crystal: TTold)
	mapCrystalsShow.Stand(slot, crystal.InstanceId, crystal.MaxHealth, crystal.Stage, crystal.IsShown)
end

-- One broken again meanwhile is told of no more, and one cracked stands as it is by now.
local function stepRising()
	for _ = 1, Tune.RAISES_A_FRAME do
		local slot = table.remove(rising, 1)
		if not slot then return end
		local crystal = told[slot]
		if crystal and isUp[slot] then raise(slot, crystal) end
	end
end

-- What a rock roof is drilled in through, fetched as soon as the roof is seen: the loading screen waits for it
-- (MatchController's isOpeningIn).
local function askForRoof()
	if not bore.HasRoof() then return end
	hasAskedForRoof = true
	warmAssets.Place("Cave")
	warmAssets.Place("RockRoof")
end

local function readMap()
	local map = Workspace:FindFirstChild("Arena")
	if not map then return end
	isRead, arena = true, map
	spots = MapCrystalsCore.Read(map)
	for _, spot in spots do
		table.insert(waiting, spot)
	end
end

local function build()
	for _ = 1, Tune.BUILDS_A_FRAME do
		local spot = table.remove(waiting)
		if not spot then return end
		local slot = spot.Slot
		mapCrystalsShow.Add(spot)
		isUp[slot] = true
		local crystal = told[slot]
		if crystal then
			-- It has stood since before it could be drawn.
			crystal.IsShown = true
			raise(slot, crystal)
		else
			mapCrystalsShow.Bare(slot)
		end
		local light = left[slot]
		if light and crystal then mapCrystalsShow.Drain(slot, light) end
		if light == 0 and not crystal then mapCrystalsShow.Crumble(slot) end
	end
end

-- The nearest one standing hums, the last one fading out under it.
local function stepHum(dt: number)
	local now = os.clock()
	if now >= nextHumAt then
		nextHumAt = now + Tune.HUM_SECONDS
		local camera = Workspace.CurrentCamera
		local from = if camera then camera.CFrame.Position else Vector3.zero
		local best, nearest = nil, Tune.HUM_REACH
		for slot, spot in spots do
			if not told[slot] or not isUp[slot] then continue end
			local away = (spot.Middle - from).Magnitude
			if away < nearest then
				best, nearest = slot, away
			end
		end
		local isHeard = false
		for _, hum in hums do
			hum.IsEnding = hum.Slot ~= best
			if not hum.IsEnding then isHeard = true end
		end
		if best and not isHeard then
			local _, sound = SoundsCore.PlayWorldNamed(SOUND_GROUP, "MapCrystalHum", spots[best].Middle)
			if sound then
				table.insert(hums, { Slot = best, Sound = sound, Volume = sound.Volume, Share = 0, IsEnding = false })
				sound.Volume = 0
			end
		end
	end

	for index = #hums, 1, -1 do
		local hum = hums[index]
		local share = math.clamp(hum.Share + (if hum.IsEnding then -dt else dt) / Tune.HUM_FADE, 0, 1)
		if hum.IsEnding and share <= 0 then
			table.remove(hums, index)
			local host: Instance = hum.Sound.Parent or hum.Sound
			host:Destroy()
			continue
		end
		if share == hum.Share then continue end
		hum.Share = share
		hum.Sound.Volume = hum.Volume * share
	end
end

local function step()
	local real = os.clock()
	local dt = math.min(real - lastFrameAt, 1 / 15)
	lastFrameAt = real
	if not isRead then
		if not hasAskedForRoof then askForRoof() end
		if isMapWhole then readMap() end
	end
	if next(spots) == nil then return end

	if #waiting > 0 then
		build()
		-- With the crystals all up the map is whole.
		if #waiting == 0 and arena then mapSilk.Take(arena) end
	end
	stepRising()
	mapSilk.Step(real)
	mapCrystalsShow.Step(dt * TimeCore.TimeScale, TimeCore.TimeScale)
	stepHum(dt)
	for instanceId, at in releaseAt do
		if real < at then continue end
		releaseAt[instanceId] = nil
		targetHits.Barren[instanceId] = nil
	end
end

-- What the ground after wave 20 does to them (DeepController, coreLava's Roots.Blue): each one's middle, the box it fills,
-- what puts it out (one that goes on hanging keeps some of its light), what takes the last of that (a later stage) and, for
-- those of `gone`, what breaks it once it is dark.
type TBlue = {
	At: Vector3,
	Frame: CFrame,
	Size: Vector3,
	Out: () -> (),
	Dark: () -> (),
	Break: ((isLate: boolean) -> ())?,
}

function MapCrystalsController.Blue(gone: { [number]: true }): { TBlue }
	if not isRead then readMap() end
	local blue: { TBlue } = {}
	for slot, spot in spots do
		table.insert(blue, {
			At = spot.Middle,
			Frame = spot.Anchor * CFrame.new(0, 5 * spot.Scale, 0),
			Size = Vector3.new(6, 10, 6) * spot.Scale,
			Out = function()
				local light = if gone[slot] or not spot.IsHung then 0 else Tune.DRAINED
				left[slot] = light
				if isUp[slot] then mapCrystalsShow.Drain(slot, light) end
			end,
			Dark = function()
				left[slot] = 0
				if isUp[slot] then mapCrystalsShow.Drain(slot, 0) end
			end,
			Break = if gone[slot]
				then function()
					told[slot] = nil
					if isUp[slot] then mapCrystalsShow.Crumble(slot) end
				end
				else nil,
		})
	end
	return blue
end

-- The ground is the map's own again: each is as the server says from here on.
function MapCrystalsController.Unblue()
	table.clear(left)
end

MapCrystalsController.OnSelfCharacterAdded = function()
	isMapWhole = true
end :: TCharacterEvents.OnCharacterAdded

MapCrystalsController.OnStart = function()
	RunService.PreRender:Connect(frameLabel("MapCrystalsController", step))
end

ServerNetworkMapCrystals.Stood.On(
	function(slot: number, instanceId: number, maxHealth: number, stage: number, isShown: boolean)
		local crystal = { InstanceId = instanceId, MaxHealth = maxHealth, Stage = stage, IsShown = isShown }
		told[slot] = crystal
		targetHits.Barren[instanceId] = true
		releaseAt[instanceId] = nil
		-- One not built yet stands as it is (build).
		if isUp[slot] and not table.find(rising, slot) then table.insert(rising, slot) end
	end
)

ServerNetworkMapCrystals.Cracked.On(function(slot: number, stage: number)
	local crystal = told[slot]
	if crystal then crystal.Stage = stage end
	if isUp[slot] then mapCrystalsShow.Crack(slot, stage) end
end)

ServerNetworkMapCrystals.Broken.On(function(slot: number, to: Vector3)
	local crystal = told[slot]
	told[slot] = nil
	if crystal then releaseAt[crystal.InstanceId] = os.clock() + Tune.BARREN_HOLD end
	if isUp[slot] then mapCrystalsShow.Break(slot, to) end
end)

targetHits.Damaged:Connect(function(bodyId: number, _, damage: number, chest: Vector3)
	if next(spots) == nil then return end
	local slot = mapCrystalsShow.SlotOf(bodyId)
	local camera = Workspace.CurrentCamera
	if slot and camera then mapCrystalsShow.Hit(slot, damage, chest, camera.CFrame.Position) end
end)

return Ignis.Register(MapCrystalsController)
