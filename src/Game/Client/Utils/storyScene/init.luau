-- Plays a mission's story scene (EStoryScenes) on this client as its film was made: its lens, light, cover and sounds,
-- his body, the crystals, the floor, the game's own effects, all off one real-time clock and one data module a scene
-- (Scenes/, exported from the films: Assets/cinematics/trex_story/game/export.py, queen_story/game/export.py).
-- Its caller (StoryScenesController) puts the match out of the picture round it: the HUD, the crowd, the squad, the
-- music, the skip.
--
-- Everything it draws is made ahead (Warm), a little a frame, and stands far under the map until it plays. Whatever it
-- changes it gives back in one call, at its end or on Stop.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
-- Through PlayerScripts, the copies that run (see HudController).
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local StoryScenesCore = require(ReplicatedStorage.Shared.Core.StoryScenesCore)
local boreFx = require(script.Parent.boreFx)
local boreHoles = require(script.Parent.boreHoles)
local clearView = require(script.Parent.clearView)
local Air = require(script.Air)
local Arrivals = require(script.Arrivals)
local Body = require(script.Body)
local Chunks = require(script.Chunks)
local Cover = require(script.Cover)
local Crew = require(script.Crew)
local Effects = require(script.Effects)
local Floor = require(script.Floor)
local Grains = require(script.Grains)
local Lens = require(script.Lens)
local Light = require(script.Light)
local Live = require(script.Live)
local Piece = require(script.Piece)
local Props = require(script.Props)
local Rock = require(script.Rock)
local Silk = require(script.Silk)
local Track = require(script.Track)
local Types = require(script.Types)
local Under = require(script.Under)
local Voice = require(script.Voice)

local Tune = table.freeze({
	-- A scene is made ahead this much of a frame at a time.
	BUILD_SECONDS = 0.002,
	-- And under the loading screen, which hides a long frame and waits for it.
	COVERED_SECONDS = 0.012,
	-- What is fetched stands in view (warmAssets' stage) this long before it counts as painted.
	PAINT_SECONDS = 0.6,
	-- One that lost the lens to another scene for this long is over.
	LOST_SECONDS = 0.5,
	-- What it still plays as it is let go of before its end goes out over this long.
	HUSH_SECONDS = 0.25,
	-- Run out, its last sounds ring on as they are for this share of the black after it, and are gone this long before
	-- the black lifts.
	RING_WHOLE = 0.35,
	RING_CLEAR = 0.15,
	-- A cue later than this (a hitch, a scene joined part way) joins where it would be by now, if this much of it is left.
	CUE_LATE = 0.35,
	CUE_LEFT = 0.3,
	-- Past, its parts go this many a frame.
	SWEEP = 14,
	-- The pictures drawn once ahead are put on their crystals this many a frame.
	PICTURES = 6,
	-- A scene with no map in it plays here, far over any.
	AWAY = CFrame.new(0, 4000, 0),
	-- What stands this near him (a chest, a pod) is out of the picture whether it is in the way or not.
	CLEAR_REACH = 22,
})

export type TOptions = {
	Stage: CFrame,
	-- An entrance's boss: his model and his InstanceId.
	Boss: Model?,
	InstanceId: number?,
	-- os.clock the match was held from; now without it.
	StartedAt: number?,
	-- Where the squad's pods come down in it, one a player (nil: the film's own).
	Pods: { CFrame }?,
	-- Who sits in them, in the pods' order.
	Riders: { Player }?,
	-- What the player's own view looks at as the camera is given back.
	LookAt: Vector3?,
	-- Once, on its last frame and before anything is given back; never after Stop.
	OnEnded: (() -> ())?,
}
-- All of a scene, made and not yet played.
type TBuilt = {
	Id: number,
	Data: Types.TScene,
	Holder: Folder,
	Lens: Lens.TLens,
	Light: Light.TLight,
	Cover: Cover.TCover,
	Body: Body.TBody,
	Bodies: { Body.TBody },
	Chunks: Chunks.TChunks,
	Rock: Rock.TRock,
	Under: Under.TUnder,
	Props: Props.TProps,
	Floor: Floor.TFloor,
	Grains: Grains.TGrains,
	Effects: Effects.TEffects,
	Arrivals: Arrivals.TArrivals,
	Silk: Silk.TSilk,
	Crew: Crew.TCrew,
	Air: Air.TAir,
	Voice: Voice.TVoices,
}
type TPlaying = {
	Built: TBuilt,
	Options: TOptions,
	Stage: CFrame,
	StartedAt: number,
	-- The scene's second last drawn, and os.clock it was.
	Clock: number,
	SteppedAt: number,
	NextSound: number,
	Heard: { Sound },
	-- Skipped: what it plays is going out, and nothing more of it starts.
	IsHushed: boolean,
	Holes: { { Data: Types.THole, At: Vector3, IsOpen: boolean, IsShut: boolean } },
	HasSwept: boolean,
	View: clearView.TView,
	Shot: clearView.TShot,
	Watch: RBXScriptConnection?,
}

local PARK = Piece.PARK

local storyScene = {}

local playing: TPlaying? = nil
-- The scene made ahead, or being made: one at a time, the next to come.
local built: TBuilt? = nil
-- The kits under ReplicatedStorage.Effects that the T-Rex's scenes throw, and the Spider Queen's.
local HIS_KITS = table.freeze({ "TRexFx" })
local HER_KITS = table.freeze({ "TRexFx", "SpiderFx" })
-- When each scene's models and pictures were all in (Warm).
local drawnAt: { [number]: number } = {}
local building: { Id: number, Thread: thread, IsRushed: boolean, Until: number }? = nil

local function dataOf(sceneId: number): Types.TScene?
	local name = StoryScenesCore.NameOf(sceneId)
	local module = if name then script.Scenes:FindFirstChild(name) else nil
	if not module or not module:IsA("ModuleScript") then return nil end
	return (require :: any)(module)
end

-- The folder its models and clips are under.
local function storyOf(data: Types.TScene): string
	return data.Story or Types.HIS
end

-- Scene `sceneId`'s data, nil for a number that is no scene: for what it leaves on the map (storyRemains).
function storyScene.DataOf(sceneId: number): Types.TScene?
	return dataOf(sceneId)
end

-- Its own stage on this map, nil on another.
local function stageOf(sceneId: number): CFrame?
	local arena = Workspace:FindFirstChild("Arena")
	if not arena then return nil end
	for _, map in MapsCore.LIST do
		local stage = StoryScenesCore.StageOf(sceneId, map.Name)
		if stage then return stage end
	end
	return nil
end

-- ============================== Made ahead ==============================

-- Out of the picture at once, and gone a few a frame: hundreds of parts destroyed together hold the very frame the match
-- is given back in.
local function drop(made: TBuilt)
	Cover.Destroy(made.Cover)
	Rock.End(made.Rock)
	local holder = made.Holder
	local parts, frames = {}, {}
	for _, item in holder:GetChildren() do
		if item:IsA("Model") then
			item:PivotTo(PARK)
		elseif item:IsA("BasePart") then
			table.insert(parts, item)
			table.insert(frames, PARK)
			-- What its bursts have in the air would hang there without it.
			for _, emitter in item:GetChildren() do
				if emitter:IsA("ParticleEmitter") then emitter:Clear() end
			end
		end
	end
	if #parts > 0 then Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged) end

	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(frameLabel("StorySceneSweep", function()
		local left = holder:GetChildren()
		for i = 1, math.min(#left, Tune.SWEEP) do
			left[i]:Destroy()
		end
		if #left > Tune.SWEEP then return end
		connection:Disconnect()
		holder:Destroy()
	end))
end

local function make(sceneId: number, data: Types.TScene, pace: () -> ()): TBuilt
	local holder = Instance.new("Folder")
	holder.Name = `StoryScene{sceneId}`
	holder.Parent = Workspace
	local isFew = GraphicsQualityController.Tier() ~= GraphicsQualityController.HIGH
	local lens = Lens.New(data)
	pace()
	local light, cover = Light.New(data.Light, data.HasDusk ~= false), Cover.New(data)
	pace()
	local story = storyOf(data)
	local body = Body.New(data.Body, story, holder, isFew, pace)
	local bodies = {}
	for i, one in data.Bodies or {} do
		bodies[i] = Body.New(one, story, holder, isFew, pace)
	end
	local chunks = Chunks.New(data, holder, pace)
	local rock = Rock.New(data, stageOf(sceneId), pace)
	local floor = Floor.New(data, holder, pace)
	local props = Props.New(data, holder, pace)
	local grains = Grains.New(data.Grains or {}, data.HasMap and data.HasDusk ~= false, holder, pace)
	local effects = Effects.New(data, holder, pace)
	local arrivals = Arrivals.New(data, holder, pace)
	local silk, crew = Silk.New(data, holder, pace), Crew.New(data, holder, pace)
	local air, voice = Air.New(data, holder, pace), Voice.New(data, holder, pace)
	return {
		Id = sceneId,
		Data = data,
		Holder = holder,
		Lens = lens,
		Light = light,
		Cover = cover,
		Body = body,
		Bodies = bodies,
		Chunks = chunks,
		Rock = rock,
		Under = Under.New(data),
		Props = props,
		Floor = floor,
		Grains = grains,
		Effects = effects,
		Arrivals = arrivals,
		Silk = silk,
		Crew = crew,
		Air = air,
		Voice = voice,
	}
end

-- Starts (or goes on with) making `sceneId`; `isRushed`: all of it now.
local function build(sceneId: number, isRushed: boolean): TBuilt?
	local found = built
	if found and found.Id == sceneId then return found end
	local job = building
	if not job or job.Id ~= sceneId then
		local data = dataOf(sceneId)
		if not data then return nil end
		if found then
			drop(found)
			built = nil
		end
		local new = { Id = sceneId, Thread = nil :: any, IsRushed = isRushed, Until = 0 }
		new.Thread = coroutine.create(function()
			local made = make(sceneId, data, function()
				if not new.IsRushed and os.clock() >= new.Until then coroutine.yield() end
			end)
			if building ~= new then
				-- Another was asked for meanwhile.
				drop(made)
				return
			end
			built, building = made, nil
		end)
		building = new
		job = new
	end
	local at = job :: any
	at.IsRushed = isRushed
	at.Until = os.clock() + (if LoadingGate.IsLifted then Tune.BUILD_SECONDS else Tune.COVERED_SECONDS)
	local isFine, problem = coroutine.resume(at.Thread)
	if not isFine then
		building = nil
		warn(`[storyScene] {StoryScenesCore.NameOf(sceneId)} could not be made: {problem}`)
	end
	return built
end

-- Every body of the scene, the first its own.
local function bodiesOf(data: Types.TScene): { Types.TBody }
	local list = { data.Body }
	for _, one in data.Bodies or {} do
		table.insert(list, one)
	end
	return list
end

-- The small mesh a picture is worn by to be drawn ahead: any loose one of the story's.
local function moldOf(story: Instance?): MeshPart?
	if not story then return nil end
	local sliver = story:FindFirstChild("Sliver") or story:FindFirstChildWhichIsA("MeshPart")
	if sliver and sliver:IsA("MeshPart") then return sliver end
	return nil
end

local function childrenOf(folder: Instance?, names: { [string]: boolean }, into: { Instance })
	if not folder then return end
	for _, child in folder:GetChildren() do
		if names[child.Name] then table.insert(into, child) end
	end
end

-- Every picture `data` puts on a mesh in the middle of the scene, each worn by a small crystal to be drawn once ahead of
-- it (warmAssets): one never drawn is blank white until its texture has come, however long ago it was fetched. It yields.
local function picturesOf(data: Types.TScene, story: Instance?): { Instance }
	local mold = moldOf(story)
	if not story or not mold or not mold:IsA("MeshPart") then return {} end
	local worn: { Instance } = {}
	local function wear(surface: Instance?)
		if not surface or not surface:IsA("SurfaceAppearance") then return end
		local part = mold:Clone()
		part:ClearAllChildren()
		surface:Clone().Parent = part
		part.Transparency = 0
		table.insert(worn, part)
		if #worn % Tune.PICTURES == 0 then task.wait() end
	end

	local floods = story:FindFirstChild("Floods")
	local function wearFlood(mesh: string, picture: string)
		local folder = if floods then floods:FindFirstChild(mesh) else nil
		wear(if folder then folder:FindFirstChild(picture) else nil)
	end
	-- A picture several meshes wear is drawn once.
	local drawn: { [string]: boolean } = {}
	local function wearOwn(surface: Instance?)
		if not surface or not surface:IsA("SurfaceAppearance") then return end
		-- Not ColorMap: a game's script may not read that one.
		local key = `{surface.ColorMapContent.Uri or ""}{surface.EmissiveMaskContent.Uri or ""}`
		if drawn[key] then return end
		drawn[key] = true
		wear(surface)
	end
	local isHis = storyOf(data) == Types.HIS
	for _, body in bodiesOf(data) do
		for _, name in body.Rigs do
			local rig = story:FindFirstChild(name)
			if not rig then continue end
			for _, part in rig:GetDescendants() do
				local looks = if body.Shown then body.Shown[part.Name] else nil
				if not looks or not part:IsA("MeshPart") then continue end
				local own = part:FindFirstChildOfClass("SurfaceAppearance")
				if isHis then
					wear(own)
				else
					wearOwn(own)
				end
				for _, entry in looks do
					if type(entry.Look) == "string" then wearFlood(part.Name, entry.Look) end
				end
			end
		end
	end
	local hearts = if data.Body.Shown then data.Body.Shown.Heart else nil
	for _, entry in hearts or {} do
		if type(entry.Look) == "string" then wearFlood("Heart", entry.Look) end
	end
	if hearts then
		for _, name in { "Heart", "HeartDark" } do
			local heart = story:FindFirstChild(name)
			wear(if heart then heart:FindFirstChildOfClass("SurfaceAppearance") else nil)
		end
	end
	for _, prop in data.Props or {} do
		for _, look in prop.Looks do
			if look.Picture then wearFlood(look.Model, look.Picture) end
		end
	end
	return worn
end

-- The match's own monsters in it, and her young: their rigs and their clips, among what is fetched.
local function crewOf(data: Types.TScene, models: { Instance }, clips: { string })
	local sets: { [string]: { [string]: boolean } } = {}
	local seen: { [string]: boolean } = {}
	local function add(kind: string, set: string, list: { { Name: string } })
		if not seen[kind] then
			seen[kind] = true
			local model = EnemiesCore.GetModelNamed(kind)
			if model then table.insert(models, model) end
		end
		sets[set] = sets[set] or {}
		for _, clip in list do
			sets[set][clip.Name] = true
		end
	end
	for _, one in data.Crew or {} do
		add(one.Kind, one.Set, one.Clips)
	end
	for _, one in data.Young or {} do
		add("Spiderling", "Spiderling", one.Clips)
	end
	for set, names in sets do
		for name in names do
			local clip = Body.ClipOf(set, name)
			if clip then table.insert(clips, clip.AnimationId) end
		end
	end
end

-- Reads scene `sceneId`'s data ahead (its module is a hundred kilobytes): a frame of its own, before its Warm.
function storyScene.Load(sceneId: number)
	dataOf(sceneId)
end

-- The sparks alive in the world gone at once: a burst hanging in a held match stands in a scene's picture. Never the
-- map's own or a body's.
function storyScene.ClearSparks()
	Grains.Sweep(nil)
end

-- What scene `data` is fetched as: a Set's name (warmAssets), whose group is "Set <it>".
local function setOf(data: Types.TScene): string
	return `Story {data.Body.Clip}`
end

-- Whether `sceneId` can play whole from its first frame: made, what Warm fetched for it in and in view long enough to be
-- painted, and its sounds here.
function storyScene.IsReady(sceneId: number): boolean
	local at, made = drawnAt[sceneId], built
	if not at or not made or made.Id ~= sceneId then return false end
	return os.clock() - at >= Tune.PAINT_SECONDS and warmAssets.IsHeard(`Set {setOf(made.Data)}`)
end

-- The sounds of `sceneId`, the next to play, that the client has let go of since Warm: fetched again, before any other.
function storyScene.Refresh(sceneId: number)
	local data = dataOf(sceneId)
	if data then warmAssets.Next(`Set {setOf(data)}`) end
end

-- The pictures of the kits scene `data` throws (Effects): its boss's own fetch may come long after an opening.
local function kitPictures(data: Types.TScene): { string }
	local kits = ReplicatedStorage:FindFirstChild("Effects")
	local pictures: { string } = {}
	local seen: { [string]: boolean } = {}
	for _, name in if storyOf(data) == Types.HIS then HIS_KITS else HER_KITS do
		local kit = if kits then kits:FindFirstChild(name) else nil
		for _, one in if kit then kit:GetDescendants() else {} do
			if not (one:IsA("ParticleEmitter") or one:IsA("Beam") or one:IsA("Trail")) then continue end
			if one.Texture == "" or seen[one.Texture] then continue end
			seen[one.Texture] = true
			table.insert(pictures, one.Texture)
		end
	end
	return pictures
end

-- Fetches and makes scene `sceneId` ahead of its time, a little a frame. Asked again it does nothing.
function storyScene.Warm(sceneId: number)
	local data = dataOf(sceneId)
	if not data then return end
	if (built and built.Id == sceneId) or (building and building.Id == sceneId) or playing then return end

	local models = ReplicatedStorage:FindFirstChild("Models")
	local storyName = storyOf(data)
	local story = if models then models:FindFirstChild(storyName) else nil
	local wanted: { [string]: boolean } = {}
	local clips: { string } = {}
	for _, body in bodiesOf(data) do
		for _, rig in body.Rigs do
			wanted[rig] = true
		end
		local clip = Body.ClipOf(storyName, body.Clip)
		if clip then table.insert(clips, clip.AnimationId) end
	end
	for _, prop in data.Props or {} do
		for _, look in prop.Looks do
			wanted[look.Model] = true
		end
	end
	for _, still in data.Still or {} do
		wanted[still.Model] = true
	end
	local drawn: { Instance } = {}
	childrenOf(story, wanted, drawn)
	local events: { [string]: boolean } = {}
	if data.Field then events.MeteorCrystal = true end
	for _, hole in data.Holes or {} do
		events[if string.find(hole.Kind, "^DenGem") then "BoreHoleDenGem" else "BoreHoleDen"] = true
	end
	childrenOf(if models then models:FindFirstChild("Events") else nil, events, drawn)
	crewOf(data, drawn, clips)
	local sounds = {}
	local folder = ReplicatedStorage:FindFirstChild("Sounds")
	for _, cue in data.Sounds do
		local at: Instance? = folder
		for _, name in string.split(cue.Group, ".") do
			at = if at then at:FindFirstChild(name) else nil
		end
		local sound = if at then at:FindFirstChild(cue.Name) else nil
		if sound and not table.find(sounds, sound) then table.insert(sounds, sound) end
	end
	local function done()
		drawnAt[sceneId] = os.clock()
	end
	task.spawn(function()
		for _, worn in picturesOf(data, story) do
			table.insert(drawn, worn)
		end
		warmAssets.Set(setOf(data), drawn, clips, kitPictures(data), done, sounds)
	end)

	local connection: RBXScriptConnection
	connection = RunService.PreRender:Connect(frameLabel("StorySceneBuild", function()
		local job = building
		if job and job.Id == sceneId then
			build(sceneId, false)
			return
		end
		connection:Disconnect()
		-- The pictures it changes between, fetched before the first of them is shown.
		local made = built
		if made and made.Id == sceneId then
			task.spawn(function()
				ContentProvider:PreloadAsync({ made.Holder })
			end)
		end
	end))
	build(sceneId, false)
end

-- ============================== Played ==============================

-- What the scene started and is still heard goes out over `seconds`, after `wait` as it is.
local function hush(now: TPlaying, seconds: number, wait: number)
	if now.IsHushed then return end
	now.IsHushed = true
	-- Slowly at first: a tail thins out into the black rather than being taken away.
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 0, false, wait)
	for _, sound in now.Heard do
		if sound.Parent then TweenService:Create(sound, info, { Volume = 0 }):Play() end
	end
end

-- Everything it changed given back at once, his body where an entrance leaves him. `isOut`: it ran to its end, and its last
-- sounds ring on into the black its caller holds after it (StoryScenesCore.Ring).
local function giveBack(now: TPlaying, isOut: boolean)
	playing = nil
	Live.IsOn = false
	local made = now.Built
	built = nil
	if now.Watch then now.Watch:Disconnect() end
	-- His eyes put back the light they dimmed before the scene puts back the place's.
	Effects.End(made.Effects)
	Light.End(made.Light)
	Arrivals.End(made.Arrivals)
	Silk.End(made.Silk)
	Crew.End(made.Crew)
	Air.End(made.Air)
	Voice.End(made.Voice)
	Rock.End(made.Rock)
	Under.End(made.Under)
	for _, hole in now.Holes do
		boreHoles.Drop(hole.At)
	end
	boreFx.RunFree(false)
	clearView.Release(now.View, true)
	local settle = Body.HandBack(made.Body, made.Data.EndsAt, made.Data.IdleAt)
	if settle then
		local connection: RBXScriptConnection
		connection = RunService.Heartbeat:Connect(frameLabel("StorySceneSettle", function()
			if settle() then connection:Disconnect() end
		end))
	end
	if isOut then
		local ring = StoryScenesCore.Ring(made.Id)
		local whole = ring * Tune.RING_WHOLE
		hush(now, math.max(ring - whole - Tune.RING_CLEAR, Tune.HUSH_SECONDS), whole)
	else
		hush(now, Tune.HUSH_SECONDS, 0)
	end
	drop(made)
	CameraController.Script(nil, now.Options.LookAt)
end

local function openHoles(now: TPlaying)
	local stage = now.Stage
	for _, data in now.Built.Data.Holes or {} do
		local at = stage * data.At
		local isOld = data.T < 0
		local isMade = if isOld
			then boreHoles.Stand(data.Kind, at, stage:VectorToWorldSpace(data.Look), false)
			else boreHoles.Make(data.Kind, at, false, true)
		if not isMade then
			warn(`[storyScene] no hole {data.Kind} at {at}`)
			continue
		end
		table.insert(now.Holes, { Data = data, At = at, IsOpen = isOld, IsShut = false })
	end
	if #now.Holes > 0 then boreFx.RunFree(true) end
end

local function stepHoles(now: TPlaying, t: number)
	if #now.Holes == 0 then return end
	for _, hole in now.Holes do
		local data = hole.Data
		if not hole.IsOpen and t >= data.T then
			hole.IsOpen = true
			boreHoles.BreakFloor(hole.At, now.Stage:VectorToWorldSpace(data.Look), true, data.Kind)
		end
		if hole.IsOpen and data.Hot and t < data.Hot then boreHoles.Rub(hole.At, false) end
		if data.Shut and not hole.IsShut and t >= data.Shut then
			hole.IsShut = true
			boreHoles.Leave(hole.At)
		end
	end
	boreFx.Step(1)
end

local function stepSounds(now: TPlaying, t: number)
	if now.IsHushed then return end
	local list = now.Built.Data.Sounds
	while true do
		local cue = list[now.NextSound]
		if not cue or t < cue.At then break end
		now.NextSound += 1
		local late = t - cue.At
		local joinsAt = 0
		if late >= Tune.CUE_LATE then
			-- Dropped, one long frame took the whole of a five-second sound with it.
			local source = SoundsCore.FindNamed(cue.Group, cue.Name)
			joinsAt = if source then late * source.PlaybackSpeed else 0
			if not source or source.TimeLength - joinsAt < Tune.CUE_LEFT then continue end
		end
		local sound = SoundsCore.PlayFlatNamed(cue.Group, cue.Name)
		if not sound then continue end
		if joinsAt > 0 then sound.TimePosition = joinsAt end
		table.insert(now.Heard, sound)
	end
end

-- The scene drawn at its second `t`; answers its picture.
local function draw(now: TPlaying, t: number, dt: number): (CFrame, number)
	local made, stage = now.Built, now.Stage
	local frame, fov, look, isCut = Lens.At(made.Lens, t)
	frame = stage * frame
	-- What every kit throws is thinned by how far it is from the focus, and the player stands somewhere else.
	Workspace.CurrentCamera.Focus = CFrame.new(stage * look)

	Light.Step(made.Light, t, Effects.HasFire(made.Effects))
	Cover.Step(made.Cover, t)
	Rock.Step(made.Rock, t)
	Under.Step(made.Under, t)
	Body.Step(made.Body, t)
	for _, body in made.Bodies do
		Body.Step(body, t)
	end
	Chunks.Step(made.Chunks, t)
	Props.Step(made.Props, t)
	Floor.Step(made.Floor, t, dt)
	Grains.Step(made.Grains, t)
	stepHoles(now, t)
	Arrivals.Step(made.Arrivals, t, dt)
	Silk.Step(made.Silk, t, dt)
	Crew.Step(made.Crew, t, dt)
	Air.Step(made.Air, t, dt)
	Voice.Step(made.Voice, t, dt)
	Effects.Step(made.Effects, t, dt, Body.Skull(made.Body), frame)
	local sweep = made.Data.Sweep
	if sweep and not now.HasSwept and t >= sweep then
		now.HasSwept = true
		Grains.Sweep(made.Holder)
	end
	stepSounds(now, t)

	if made.Data.HasMap then
		local shot = now.Shot
		shot.Eye = frame.Position
		shot.Subjects[1] = stage * look
		clearView.Step(now.View, shot, dt, isCut)
	end
	return frame, fov
end

local function step(): (CFrame, number)
	local now = playing
	if not now then return Workspace.CurrentCamera.CFrame, Workspace.CurrentCamera.FieldOfView end
	local clock = os.clock()
	local seconds = now.Built.Data.Seconds
	local t = math.min(clock - now.StartedAt, seconds)
	local dt = math.max(t - now.Clock, 0)
	now.Clock, now.SteppedAt = t, clock
	local frame, fov = draw(now, t, dt)
	if t < seconds then return frame, fov end

	local onEnded = now.Options.OnEnded
	if onEnded then onEnded() end
	-- Its caller may have stopped it, or started another.
	if playing == now then giveBack(now, true) end
	return frame, fov
end

-- Plays scene `sceneId` from now. False, and nothing changed, when it cannot (no such scene, another on, no camera).
function storyScene.Play(sceneId: number, options: TOptions): boolean
	if playing then return false end
	local made = build(sceneId, true)
	if not made then return false end
	local data = made.Data
	local startedAt = options.StartedAt or os.clock()
	local t = math.max(os.clock() - startedAt, 0)
	if t >= data.Seconds then return false end

	local stage = if data.HasMap then options.Stage else Tune.AWAY
	local now: TPlaying = {
		Built = made,
		Options = options,
		Stage = stage,
		StartedAt = startedAt,
		Clock = t,
		SteppedAt = os.clock(),
		NextSound = 1,
		Heard = {},
		IsHushed = false,
		Holes = {},
		HasSwept = false,
		View = clearView.new(options.InstanceId or 0, true, false),
		Shot = {
			Eye = stage.Position,
			Subjects = { stage.Position },
			Reaches = { Tune.CLEAR_REACH },
			FloorY = stage.Position.Y,
			KeepsArena = StoryScenesCore.IsOwnStage(sceneId, stage),
			HasNobody = true,
		},
		Watch = nil,
	}
	playing = now
	Live.IsOn = true
	openHoles(now)
	Light.Begin(made.Light)
	Cover.Begin(made.Cover)
	Rock.Begin(made.Rock, stage)
	Under.Begin(made.Under)
	Body.Begin(made.Body, stage, t, options.Boss, options.InstanceId)
	for _, body in made.Bodies do
		Body.Begin(body, stage, t)
	end
	Chunks.Begin(made.Chunks, stage, made.Body)
	Props.Begin(made.Props, stage)
	Floor.Begin(made.Floor, stage)
	Grains.Begin(made.Grains, stage, t)
	Effects.Begin(made.Effects, stage, t)
	Arrivals.Begin(made.Arrivals, stage, t, options.Pods, options.Riders)
	for i, pod in data.Pods or {} do
		if options.Pods and not options.Pods[i] then
			Lens.Hush(made.Lens, pod.T, i)
			Props.Hush(made.Props, i)
		end
	end
	Silk.Begin(made.Silk, stage, t)
	Crew.Begin(made.Crew, stage, t)
	Air.Begin(made.Air, stage, t)
	Voice.Begin(made.Voice, stage, t)
	CameraController.Script(step)
	-- Another scene took the lens: this one is over where it is. Asked of the lens, never of the time alone: one frame
	-- longer than LOST_SECONDS ended the scene for whoever had it.
	now.Watch = RunService.Heartbeat:Connect(frameLabel("StorySceneWatch", function()
		if playing ~= now or os.clock() - now.SteppedAt <= Tune.LOST_SECONDS then return end
		if CameraController.IsScripted() and not CameraController.IsScripted(step) then storyScene.Stop() end
	end))
	return true
end

-- Ends it where it is, everything given back at once.
function storyScene.Stop()
	local now = playing
	if now then giveBack(now, false) end
end

-- What it plays goes out over `seconds` and nothing more of it is heard: it is skipped, and fading to black.
function storyScene.Hush(seconds: number)
	local now = playing
	if now then hush(now, seconds, 0) end
end

function storyScene.IsPlaying(): boolean
	return playing ~= nil
end

-- How tall scene `sceneId`'s letterbox stands, a share of the screen's height, for the skip plate on its bottom bar.
-- Off the film, never the bar as drawn: the plate is up from before the scene begins, when there is none yet.
function storyScene.BarShare(sceneId: number): number
	local data = dataOf(sceneId)
	return if data then math.max(0, table.unpack(Track.Read(data.Bars).Values)) else 0
end

-- Where the rig of scene `sceneId` stands through it, in the stage's frame.
function storyScene.RootOf(sceneId: number): CFrame?
	local data = dataOf(sceneId)
	return if data then data.Body.Root else nil
end

return storyScene
