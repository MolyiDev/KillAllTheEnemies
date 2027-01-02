-- The missions' story scenes on this client (Missions.StoryScene, StoryScenesService): each is played by
-- Utils/storyScene, which draws all that is in it and has the lens, the light and the sounds; this is what goes round
-- one. The match is out of the picture while it plays (the crowd, everybody's bodies, the HUD, the music), the squad's
-- hold skips it, and it is handed on under black: a run's opening to the arrival's last beat (PodController), the
-- others back to the player's own view.
--
-- An ending comes before its boss's kill: his body is taken as it starts (EnemiesController.TakeBody), so the kill that
-- follows it shows nothing. The Crystal T-Rex's leaves his bones where he fell until he comes back.
--
-- A giant of the great pool falls on his own body (Utils/giantEnding, begun by BossController), with a lens, bars, a black and
-- a music of its own: only what goes round it is done here, and the squad stays in its picture.
--
-- And the sunset of a mission that has one (TMission.Sunset, Utils/missionDusk): as far along as the way to its boss, all
-- of it while he is up.
--
-- And the bone Queen's shell (Utils/hungShell), which hangs in the cave through the mission after hers until the red Queen
-- comes: out of the picture under every scene, whose own it is meanwhile.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local BossController = require(script.Parent.BossController)
local CutsceneController = require(script.Parent.CutsceneController)
local EnemiesController = require(script.Parent.EnemiesController)
local MatchController = require(script.Parent.MatchController)
local MissionsController = require(script.Parent.MissionsController)
local PodController = require(script.Parent.PodController)
-- Through PlayerScripts, the copy that runs (see HudController).
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local MusicController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.MusicController)
local giantEnding = require(script.Parent.Parent.Utils.giantEnding)
local hungShell = require(script.Parent.Parent.Utils.hungShell)
local missionDusk = require(script.Parent.Parent.Utils.missionDusk)
local nextBoss = require(script.Parent.Parent.Utils.nextBoss)
local nukeFx = require(script.Parent.Parent.Utils.nukeFx)
local saidWords = require(script.Parent.Parent.Utils.saidWords)
local storyRemains = require(script.Parent.Parent.Utils.storyRemains)
local storyScene = require(script.Parent.Parent.Utils.storyScene)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local hiddenBodies = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.hiddenBodies)
local thrownPieces = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.thrownPieces)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local StoryScenesCore = require(ReplicatedStorage.Shared.Core.StoryScenesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local EStoryScenes = require(ReplicatedStorage.Types.Enums.EStoryScenes)
local TData = require(ReplicatedStorage.Types.TData)

local ServerNetworkMissions = NetworkMeta.Server.Missions
local ClientNetworkMissions = NetworkMeta.Client.Missions

local create = vide.create
local source = vide.source

local Tune = table.freeze({
	-- An entrance waits this long for its boss's rig, under black.
	RIG_WAIT = 1.5,
	-- The black off the player's own view after a scene.
	FADE_BACK = 0.8,
	-- The music under a scene, which has sounds of its own: down to this share, and back.
	MUSIC_DUCK = 0.2,
	MUSIC_DOWN_SECONDS = 0.6,
	MUSIC_UP_SECONDS = 2.5,
	-- The view handed back looks this high over where the scene's boss is.
	LOOK_HEIGHT = 6,
	-- The whole of the sunset takes this long at its fastest (a nuke fills the way in one blow), and the day this long to
	-- come back where no scene brings it.
	DUSK_SECONDS = 20,
	DAY_SECONDS = 6,
	-- The arrival comes within this of the run's start, an opening before it included.
	LANDS_WITHIN = 40,
	-- After a scene or a landing the next one is fetched and made this much later: not in the frame the match is given back.
	WARM_AFTER = 1.5,
	-- The next scene is looked at this often until it is ready, and then for any sound the client has let go of.
	READY_EVERY = 0.1,
	REFRESH_EVERY = 10,
	-- A scene never told to start (the run was reset under its wait) is let go of after this long.
	GIVE_UP = StoryScenesCore.READY_SECONDS + 4,
	-- Over the scene's own black and white, under the skip plate (CutsceneSkip, 60).
	ORDER = 56,
})

-- The achievement (its Name) whose word a scene ends on (Utils/saidWords).
local SAYS: { [number]: string } = table.freeze({ [EStoryScenes.CrystalDeath] = "Extinct" })
-- What a scene leaves lying until its boss comes back: a model of Models.TRexStory, on its body's own frame.
local LEAVES: { [number]: string } = table.freeze({ [EStoryScenes.CrystalDeath] = "CrystalBones" })
-- The scenes whose ground is left as they leave it: marks, lifted floor, holes.
local MARKS: { [number]: boolean } = table.freeze({
	[EStoryScenes.BrokenOpening] = true,
	[EStoryScenes.BrokenEntrance] = true,
	[EStoryScenes.BrokenEnding] = true,
	[EStoryScenes.CrystalOpening] = true,
	[EStoryScenes.CrystalEntrance] = true,
})
-- The scenes that end in the day, whatever their mission lay in.
local ENDS_IN_DAY: { [number]: boolean } = table.freeze({ [EStoryScenes.CrystalDeath] = true })

type TPlaying = {
	Scene: number,
	Kind: StoryScenesCore.TKind,
	-- The boss's body it is about, 0 for none (an opening, the console's).
	InstanceId: number,
	Stage: CFrame,
	-- The squad's pods in it, one a player (nil: the film's own).
	Pods: { CFrame }?,
	-- Who sits in them, in the pods' order.
	Riders: { Player },
	-- os.clock it was sent at, and from the word to start on, that word's.
	StartedAt: number,
	-- The server's word to start has not come: somebody's client has not got it all yet (StoryGo).
	IsHeld: boolean,
	-- Whether it is on screen yet (an entrance waits for its rig).
	HasBegun: boolean,
	-- os.clock the squad skipped it at.
	SkippedAt: number?,
}

local StoryScenesController = {}

-- A scene is on screen, its hand over's black left out.
StoryScenesController.IsPlaying = source(false)

local playing: TPlaying? = nil
local black = source(0)
-- os.clock the hand over's black began to lift at; nil while there is none.
local liftedAt: number? = nil
-- os.clock the music comes back up at after a scene, once its last sound has rung out; nil with none owed.
local musicAt: number? = nil
local remains: Instance? = nil
-- Whose they are (its InstanceId).
local remainsOf = 0
-- Whether this run's squad has come down, and os.clock the run began here (none yet: never). An opening before then is
-- followed by its arrival; one who joined in the middle sees neither, and has landed once theirs is out of the question.
local hasLanded = false
local begunAt = math.huge
-- A scene that is no story's plays on bare ground too (SetBare).
local isBare = false
-- Which boss of the run (MatchController.BossWayNumber) last ended in a scene here.
local goneOn: number? = nil
-- The ending of the boss who is up (he came in his entrance here), and the scene last made ahead.
local endingNext: number? = nil
-- A boss has come in this run: the red Queen's old shell hangs no more, and the T-Rex is out of his hole.
local hasBossCome = false
-- What the T-Rex's scenes played in this run have left (storyRemains), the oldest first.
local marks: { storyRemains.TLeft } = {}
local warmed: number? = nil
-- The scene the server was last told is ready here (StoryReady), and os.clock `warmed` is next looked at.
local told: number? = nil
local looksAt = 0
-- os.clock nothing is warmed before.
local warmsFrom = 0
-- The results are up: a run played again opens on its scene at once, with nothing in between to make it in.
local isBetweenRuns = false
-- The scenes whose data is read (storyScene.Load) or owed, and the ones still owed.
local loaded: { [number]: boolean } = {}
local toLoad: { number } = {}

-- ============================== The sun, what stays ==============================

-- How far the day has gone: with the way to its boss, all of it once he is up, and as low as the mission has it once he
-- is gone (TMission.Sunset).
local function duskShare(): number
	local mission = MissionsController.DataOf()
	local low = if mission then mission.Sunset else nil
	if not low or low == 0 and (MissionsController.State.IsDone or goneOn) then return 0 end
	if endingNext then return 1 end

	local number, needed = MatchController.BossWayNumber, MatchController.BossWayNeeded
	-- His way still reads full for a moment after he is gone.
	local isGone = goneOn == number
	local way = if needed > 0 and not isGone then math.clamp(MatchController.BossWayKills / needed, 0, 1) else 0
	return if isGone or number > 1 then low + (1 - low) * way else way
end

-- `isUnseen`: under a black, so all at once. Never under a scene, which gives the light back as it found it: its own end
-- asks again.
local function setDusk(isUnseen: boolean)
	if playing then return end
	local share = duskShare()
	missionDusk.Set(share, if isUnseen then 0 elseif share > 0 then Tune.DUSK_SECONDS else Tune.DAY_SECONDS)
end

local function followRun()
	setDusk(PodController.IsPlaying() or not hasLanded)
end

local function clearRemains()
	if remains then remains:Destroy() end
	remains = nil
end

local function leaveRemains(scene: TPlaying)
	if MARKS[scene.Scene] then table.insert(marks, { Scene = scene.Scene, Stage = scene.Stage, IsOpen = false }) end
	local name = LEAVES[scene.Scene]
	local root = if name then storyScene.RootOf(scene.Scene) else nil
	local models = ReplicatedStorage:FindFirstChild("Models")
	local folder = if models then models:FindFirstChild("TRexStory") else nil
	local model = if folder and name then folder:FindFirstChild(name) else nil
	if not root or not model or not model:IsA("PVInstance") then return end

	local laid = model:Clone()
	-- One still thing nobody walks into, shoots or stands on.
	for _, part in if laid:IsA("BasePart") then { laid } else laid:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CastShadow = GraphicsQualityController.Tier() >= GraphicsQualityController.HIGH
	end
	laid:PivotTo(scene.Stage * root)
	laid.Parent = Workspace
	remains = laid
	remainsOf = scene.InstanceId
end

-- Where her shell hangs now, nil for nowhere: through a mission that opens on it, until its boss comes.
local function shellStage(): CFrame?
	if playing or hasBossCome or MatchController.BossWayNumber > 1 then return nil end
	local mission = MissionsController.DataOf()
	if not mission or mission.OpeningScene ~= EStoryScenes.RedOpening then return nil end
	return StoryScenesCore.StageOf(EStoryScenes.RedOpening, MatchController.MapName)
end

local function followShell()
	hungShell.Hang(shellStage())
end

-- ============================== A scene ==============================

local function hideBodies()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character then hiddenBodies.Hide(character) end
	end
end

local function showBodies()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character and hiddenBodies.Is(character) then hiddenBodies.Show(character) end
	end
end

-- The scene the run opens in, nil for none on this map.
local function openingOf(): number?
	local mission = MissionsController.DataOf()
	local scene = if mission then mission.OpeningScene else nil
	return if scene and StoryScenesCore.PlaysOn(scene, MatchController.MapName) then scene else nil
end

-- What the T-Rex's scenes leave on the ground (storyRemains), none of it under a scene: where he fell and hid, from the
-- landing on, the hole it leaves open so until he comes back out of the sand; then each scene's of him that has played.
local function followMarks()
	local list: { storyRemains.TLeft } = {}
	if playing or isBare or not hasLanded then
		storyRemains.Set(list)
		return
	end
	local opening = openingOf()
	local stage = if opening then StoryScenesCore.StageOf(opening, MatchController.MapName) else nil
	if opening and stage and MARKS[opening] then
		local isLeftOpen = StoryScenesCore.HoleOn(opening, MatchController.MapName) ~= nil
		local isOpen = isLeftOpen and not hasBossCome and MatchController.BossWayNumber <= 1
		table.insert(list, { Scene = opening, Stage = stage, IsOpen = isOpen })
	end
	for _, left in marks do
		table.insert(list, left)
	end
	storyRemains.Set(list)
end

-- What the T-Rex's scenes left on the ground out of the world under another's (ReunionController: the hug stands where he
-- fell), or back.
function StoryScenesController.SetBare(isOn: boolean)
	if isBare == isOn then return end
	isBare = isOn
	followMarks()
end

-- The scenes of the boss on the way, as the server will have them (BossIntroService, StoryScenesService): past the first of
-- the run it has come and fallen before.
local function entranceOf(kit: TData.TEnemyBoss?): number?
	return StoryScenesCore.EntranceOf(kit, MatchController.MapName, MatchController.BossWayNumber > 1)
end

local function endingOf(kit: TData.TEnemyBoss?): number?
	local scene = StoryScenesCore.EndingOf(kit, MatchController.MapName, MatchController.BossWayNumber > 1)
	-- A giant's is on his own body: nothing of it is fetched or made ahead.
	return if scene and not StoryScenesCore.GiantFall(scene) then scene else nil
end

-- The scene that comes next, fetched and made while there is time (one is kept made at a time): the opening until the
-- squad has landed, then the entrance of the boss the way leads to, and once he is up his ending.
local function nextScene(): number?
	if (not hasLanded and not MatchController.IsBehind) or isBetweenRuns then return openingOf() end
	if endingNext then return endingNext end
	local boss = nextBoss.Of()
	local kit = if boss then boss.Boss else nil
	return entranceOf(kit) or endingOf(kit)
end

local function owe(scene: number?)
	if not scene or loaded[scene] then return end
	loaded[scene] = true
	table.insert(toLoad, scene)
end

-- The scenes this run may play, their data owed a read (one a frame: step), from its loading screen on.
local function oweScenes()
	if not hasLanded then owe(openingOf()) end
	local boss = nextBoss.Of()
	local kit = if boss then boss.Boss else nil
	if not kit then return end
	owe(entranceOf(kit))
	owe(endingOf(kit))
end

-- `scene` is the next to play here (nil: none), fetched and made from now on.
local function prepare(scene: number?)
	if scene == warmed then return end
	warmed, told = scene, nil
	looksAt = 0
	if not scene then return end
	storyScene.Warm(scene)
	local stage = if MARKS[scene] then StoryScenesCore.StageOf(scene, MatchController.MapName) else nil
	if stage then storyRemains.Prepare(scene, stage) end
end

local function warm()
	oweScenes()
	-- A scene the run opens on has none of the UI in it: its images come in behind it. A run already on has no opening.
	-- Nor has one that began without this player.
	if openingOf() and not MatchController.IsRunning and not MatchController.IsBehind then
		LoadingGate.NeedsImages = false
	end
	local isOver = MatchController.IsEnded
	if isBetweenRuns and not isOver then
		-- Revived, or another run: the opening made for it is dropped for neither before its word has come.
		warmsFrom = os.clock() + Tune.WARM_AFTER
	end
	isBetweenRuns = isOver
	if playing or os.clock() < warmsFrom then return end
	prepare(nextScene())
end

-- The server told once the scene made ahead could play here, and its sounds kept until it does.
local function stepReady()
	local scene, now = warmed, os.clock()
	if not scene or now < looksAt then return end
	storyScene.Refresh(scene)
	if told ~= scene and storyScene.IsReady(scene) then
		told = scene
		ClientNetworkMissions.StoryReady.Fire(scene)
	end
	looksAt = now + (if told == scene then Tune.REFRESH_EVERY else Tune.READY_EVERY)
end

local function land()
	hasLanded = true
	followMarks()
	warmsFrom = os.clock() + Tune.WARM_AFTER
end

-- The scene is over here, under black: run out (`isOut`: the player gives the lens and the light back as this returns),
-- or let go of before its end.
local function finish(scene: TPlaying, isOut: boolean)
	if playing ~= scene then return end
	playing = nil
	-- A skipped death is a death; one that never got on screen says and leaves nothing.
	local isOfBoss = scene.InstanceId ~= 0
	if scene.HasBegun and isOfBoss then leaveRemains(scene) end
	if scene.HasBegun and not scene.SkippedAt then saidWords.Say(SAYS[scene.Scene]) end
	if not isOut then storyScene.Stop() end

	followShell()
	followMarks()
	EnemiesController.HideCrowd(false)
	showBodies()
	local ring = if isOut then StoryScenesCore.Ring(scene.Scene) else 0
	if ring > 0 then
		musicAt = os.clock() + ring
	else
		MusicController.Duck(1, Tune.MUSIC_UP_SECONDS)
	end
	StoryScenesController.IsPlaying(false)
	MissionsController.SetHidden(false)
	CutsceneController.End()
	-- He is up, or down, even when it was skipped before it began.
	if isOfBoss and scene.Kind == "Entrance" then
		local boss = nextBoss.Of()
		local kit = if boss then boss.Boss else nil
		endingNext = endingOf(kit)
	elseif isOfBoss then
		endingNext = nil
		goneOn = MatchController.BossWayNumber
	end
	-- Played, it is no longer kept.
	warmed = nil
	warmsFrom = os.clock() + Tune.WARM_AFTER
	if isOut then
		task.defer(setDusk, true)
	else
		setDusk(true)
	end

	-- The arrival is on its way: its black, and the HUD away, until it comes.
	if scene.Kind == "Opening" and not hasLanded and os.clock() - begunAt < Tune.LANDS_WITHIN then
		PodController.HoldBlack()
		black(0)
		return
	end
	-- For as long as the match is still held: its last sound rings on into it.
	black(1)
	liftedAt = os.clock() + ring
	-- Under the black, which lifts off it, and a frame after the scene is put away: both in one were a phone's 0.36 s.
	-- (task.delay(0) runs in this same frame's Heartbeat).
	RunService.PreRender:Once(function()
		if not StoryScenesController.IsPlaying() then UiFade.Cut(false) end
	end)
end

local function lookAtOf(scene: TPlaying): Vector3
	local at = StoryScenesCore.EndsAt(scene.Scene)
	return (if at then scene.Stage * at else scene.Stage).Position + Vector3.yAxis * Tune.LOOK_HEIGHT
end

-- What is alive of the blow that killed him, which would hang in the held match all through the scene (a nuke's fills the sky).
local function clearBlow()
	nukeFx.Stop()
	thrownPieces.ClearAll()
	storyScene.ClearSparks()
end

-- On screen now. One that cannot be drawn here leaves the match as it is: held, then on with it.
local function begin(scene: TPlaying)
	local boss = if scene.Kind == "Entrance" then EnemiesController.GetModel(scene.InstanceId) else nil
	-- An emitter with a Rate throws on by itself.
	if scene.Kind == "Ending" then clearBlow() end
	-- What the scene gives back as it ends is what it finds.
	if ENDS_IN_DAY[scene.Scene] then missionDusk.Set(0, 0) end
	scene.HasBegun = storyScene.Play(scene.Scene, {
		Stage = scene.Stage,
		Boss = boss,
		InstanceId = if boss then scene.InstanceId else nil,
		StartedAt = scene.StartedAt,
		Pods = scene.Pods,
		Riders = scene.Riders,
		LookAt = lookAtOf(scene),
		OnEnded = function()
			finish(scene, true)
		end,
	})
	if not scene.HasBegun then
		warn(`[StoryScenesController] scene {scene.Scene} could not be played`)
		finish(scene, false)
		return
	end

	if scene.Kind == "Ending" and scene.InstanceId ~= 0 then EnemiesController.TakeBody(scene.InstanceId) end
	black(0)
end

-- It is over here, under its black, which this one goes on from.
local function finishGiant()
	MissionsController.SetHidden(false)
	EnemiesController.HideCrowd(false)
	StoryScenesController.IsPlaying(false)
	black(1)
	liftedAt = os.clock()
	-- A frame after the scene is put away (finish has the why).
	RunService.PreRender:Once(function()
		if not StoryScenesController.IsPlaying() then UiFade.Cut(false) end
	end)
end

-- A giant's fall, `name`, on his body: from this frame, as the server's has begun. Where he is not drawn here the match is only held.
local function takeGiant(name: string, instanceId: number, stage: CFrame)
	clearBlow()
	if not BossController.PlayEnding(instanceId, name, stage, finishGiant) then
		warn(`[StoryScenesController] {name} could not fall in his scene here`)
		return
	end
	black(0)
	liftedAt = nil
	StoryScenesController.IsPlaying(true)
	MissionsController.SetHidden(true)
	EnemiesController.HideCrowd(true)
	UiFade.Cut(true)
end

local function take(sceneId: number, instanceId: number, stage: CFrame, pods: { CFrame }?, riders: { Player })
	local kind = StoryScenesCore.Kind(sceneId)
	if not kind then return end
	if playing then finish(playing, false) end
	local giant = StoryScenesCore.GiantFall(sceneId)
	if giant then
		takeGiant(giant, instanceId, stage)
		return
	end
	local scene: TPlaying = {
		Scene = sceneId,
		Kind = kind :: StoryScenesCore.TKind,
		InstanceId = instanceId,
		Stage = stage,
		Pods = pods,
		Riders = riders,
		StartedAt = os.clock(),
		IsHeld = true,
		HasBegun = false,
		SkippedAt = nil,
	}
	playing = scene
	if kind == "Entrance" and instanceId ~= 0 then hasBossCome = true end
	followShell()
	followMarks()
	liftedAt = nil
	-- What the client let go of since its fetch, once more; and one nobody foresaw (the console's, a run joined in the
	-- middle) is made now.
	warmAssets.Refresh()
	prepare(sceneId)
	looksAt = 0
	-- The black the arrival would have come out of is this scene's.
	PodController.EndHold()
	StoryScenesController.IsPlaying(true)
	-- A run's opening plays round what the mission stands there (Bravo's crystals); the rest were filmed on bare ground.
	if kind ~= "Opening" or hasLanded then MissionsController.SetHidden(true) end
	UiFade.Cut(true)
	musicAt = nil
	MusicController.Duck(Tune.MUSIC_DUCK, Tune.MUSIC_DOWN_SECONDS)
	EnemiesController.HideCrowd(true)
	hideBodies()
	local bar = storyScene.BarShare(sceneId)
	CutsceneController.Begin(function(): number
		return bar
	end)
	-- Until the server's word (go).
	black(1)
end

-- An entrance plays on the boss's own rig, which comes off the renderer's queue a frame or two after he does.
local function beginOnRig(scene: TPlaying)
	local hasRig = scene.Kind ~= "Entrance"
		or scene.InstanceId == 0
		or EnemiesController.GetModel(scene.InstanceId) ~= nil
	if hasRig or os.clock() - scene.StartedAt >= Tune.RIG_WAIT then begin(scene) end
end

-- Everybody has it: it starts here and on the server now.
local function go()
	local scene = playing
	if not scene or not scene.IsHeld or scene.SkippedAt then return end
	scene.IsHeld = false
	scene.StartedAt = os.clock()
	beginOnRig(scene)
end

local function step(dt: number)
	stepReady()
	if musicAt and os.clock() >= musicAt then
		musicAt = nil
		MusicController.Duck(1, Tune.MUSIC_UP_SECONDS)
	end
	local scene = playing
	if not scene then
		missionDusk.Step(dt)
		-- One has come with no entrance (the scenes switched off, somebody joining its fight).
		if not hasBossCome and next(EnemiesController.Bosses) then
			hasBossCome = true
			followShell()
			followMarks()
		end
		-- He is back, and no bones: his body stays told of for a moment after the scene he died in.
		if remains and next(EnemiesController.Bosses) and not EnemiesController.Bosses[remainsOf] then
			clearRemains()
		end
		storyRemains.Step(TimeCore.TimeScale)
		if not hasLanded and os.clock() - begunAt >= Tune.LANDS_WITHIN then land() end
		local owed = table.remove(toLoad)
		if owed then storyScene.Load(owed) end
		if warmsFrom > 0 and os.clock() >= warmsFrom then
			warmsFrom = 0
			warm()
		end
		local since = liftedAt
		if not since then return end
		local left = 1 - (os.clock() - since) / Tune.FADE_BACK
		black(math.clamp(left, 0, 1))
		if left <= 0 then liftedAt = nil end
		return
	end

	-- A body that loads, or a piece put on, under the scene.
	hideBodies()
	if not scene.HasBegun then
		local isLost = scene.IsHeld and os.clock() - scene.StartedAt >= Tune.GIVE_UP
		-- Skipped before it began: it is black already.
		if scene.SkippedAt or isLost then
			finish(scene, false)
		elseif not scene.IsHeld then
			beginOnRig(scene)
		end
		return
	end
	local skippedAt = scene.SkippedAt
	if not skippedAt then return end
	local gone = (os.clock() - skippedAt) / PodCore.SKIP_FADE_SECONDS
	black(math.clamp(gone, 0, 1))
	if gone >= 1 then finish(scene, false) end
end

local function overlay()
	return create("ScreenGui")({
		Name = "StorySceneBlack",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None,
		DisplayOrder = Tune.ORDER,
		Enabled = function()
			return black() > 0
		end,
		create("Frame")({
			Name = "Black",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = function()
				return 1 - black()
			end,
			BorderSizePixel = 0,
		}),
	})
end

-- ============================== Wiring ==============================

ServerNetworkMissions.StoryScene.On(
	function(
		sceneId: number,
		instanceId: number,
		at: Vector3,
		yaw: number,
		pods: { { At: Vector3, Yaw: number } },
		riders: { Player }
	)
		local frames = table.create(#pods)
		for i, pod in pods do
			frames[i] = PodCore.Frame(pod.At, pod.Yaw)
		end
		local stage = CFrame.new(at) * CFrame.Angles(0, yaw, 0)
		take(sceneId, instanceId, stage, if #frames > 0 then frames else nil, riders)
	end
)

ServerNetworkMissions.StoryGo.On(go)

CutsceneController.OnSkipped:Connect(function()
	giantEnding.Skip()
	local scene = playing
	if not scene or scene.SkippedAt then return end
	scene.SkippedAt = os.clock()
	storyScene.Hush(PodCore.SKIP_FADE_SECONDS)
end)

-- The pods' word may beat an opening's last frame here. The screen is theirs from now on.
PodController.OnTaking:Connect(function()
	if playing then finish(playing, false) end
	giantEnding.Cut()
	black(0)
	liftedAt = nil
	land()
end)

MissionsController.OnChanged:Connect(function()
	if not MissionsController.DataOf() then goneOn = nil end
	followRun()
end)

MatchController.OnMatchStarted:Connect(function()
	if playing then finish(playing, false) end
	giantEnding.Cut()
	hasLanded = MatchController.IsBehind
	endingNext = nil
	begunAt = os.clock()
	goneOn = nil
	hasBossCome = false
	table.clear(marks)
	clearRemains()
	followShell()
	followMarks()
	setDusk(true)
end)

MatchController.IsOpeningReady = function(): boolean
	local scene = if hasLanded then nil else nextScene()
	return scene == nil or storyScene.IsReady(scene)
end

StoryScenesController.OnStart = function()
	vide.mount(overlay, Players.LocalPlayer:WaitForChild("PlayerGui"))
	MatchController.OnChanged:Connect(warm)
	MatchController.OnChanged:Connect(followRun)
	MatchController.OnChanged:Connect(followShell)
	MissionsController.OnChanged:Connect(warm)
	MissionsController.OnChanged:Connect(followShell)
	MissionsController.OnChanged:Connect(followMarks)
	RunService.PreRender:Connect(frameLabel("StoryScenesController", step))
end

return Ignis.Register(StoryScenesController)
