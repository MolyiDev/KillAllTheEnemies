-- One of Bravo's scenes as it plays (bravoHome): its bodies acted (Acts), its beats, lines and sounds on one clock. A
-- scene is a table of keys (Assets/cinematics/bravo_home/README.md, "How a scene is made"), told in a space of its own
-- whose floor is at 0: `Origin` puts that in the world. What the game does for it (shakes, lines, who is near) comes
-- through Context, which its controller fills and a film fakes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Acts = require(script.Parent.Acts)
local Kit = require(script.Parent.Kit)
local bravoFace = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.bravoFace)
local bravoSquad = require(script.Parent.Parent.bravoSquad)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local bravoOut = require(ReplicatedStorage.Shared.Utils.bravoOut)

local Stage = {}

local Tune = table.freeze({
	-- A blow in play is felt whole within NEAR studs of the lens, and by nobody past FAR.
	NEAR = 34,
	FAR = 110,
	ROUGHNESS = 0.4,
	-- A long frame is acted through in steps of so much (Commander takes no longer one: its bodies would fall behind
	-- their own ways), up to MOST of it a frame.
	STEP = 1 / 30,
	MOST = 0.4,
})

-- The group of the bank their sounds are in (Sounds.txt).
local GROUP = "BravoHome"
-- The middle of a boot's underside, in its leg's frame.
local SOLE = Vector3.new(0, -1, 0)

Stage.Context = {
	Shake = function(_size: number, _roughness: number, _seconds: number) end,
	Punch = function(_degrees: number, _seconds: number) end,
	-- Trooper `who` (1 Reyes to 4 Doc; 0 GOOBER) says `text`, their face in `mood`; `isAlone`: in a cutscene, whose
	-- letterbox has the line (its controller began it).
	Say = function(_who: number, _text: string, _mood: string?, _isAlone: boolean?) end,
	-- The heads of the players standing, in the world.
	Heads = function(): { Vector3 }
		return {}
	end,
}

export type TTrooper = bravoSquad.TTrooper
export type TOptions = {
	Origin: CFrame,
	Folder: Instance,
	-- The scene's clock as it begins.
	Start: number?,
	-- Bravo's crystals (bravoOut.Lowered), for a scene played on their ground.
	Site: bravoOut.TSite?,
	-- The body of actor `name`: a trooper's (bravoSquad.New, still) or a player's copy; nil leaves them out.
	Body: (name: string, spec: any) -> (Model?, TTrooper?),
	-- A scene with the picture to itself: its blows are felt whole.
	IsAlone: boolean?,
	-- Anything more a scene's functions read.
	Extra: { [string]: any }?,
}

export type TStage = any

local function due(list: { any }, at: number, t: number): any
	local entry = list[at]
	return if entry and entry[1] <= t then entry else nil
end

local function sorted(list: { any }?): { any }
	local out = table.clone(list or {})
	table.sort(out, function(a, b)
		return a[1] < b[1]
	end)
	return out
end

-- `make` is a scene's module: a scene of its own each time it plays.
function Stage.New(make: () -> any, options: TOptions): TStage
	local origin = options.Origin
	local site = options.Site
	local Context = Stage.Context
	local folder = Instance.new("Folder")
	folder.Name = "Scene"
	folder.Parent = options.Folder
	local stage: TStage = {
		Clock = options.Start or 0,
		-- The seconds played, whatever Rate: what a scene that stands still for a while (IsReal: a photo held) has its
		-- lines, its sounds and its end on.
		Real = options.Start or 0,
		Rate = 1,
		Origin = origin,
		-- Its own: whatever it builds goes with it.
		Folder = folder,
		Actors = {},
		Order = {},
		Steps = {},
		KitRuns = nil,
		Eye = Vector3.zero,
		Random = Random.new(),
		Site = site,
		Shut = if site then site.Bodies else nil,
		Places = if site then site.Places else nil,
		Crystals = if site then site.Crystals else nil,
		Breaker = if site then site.Breaker else nil,
		IsOver = false,
		SetMood = bravoFace.SetMood,
	}
	for key, value in options.Extra or {} do
		stage[key] = value
	end

	function stage.Lens(): Vector3
		local camera = Workspace.CurrentCamera
		return if camera then camera.CFrame.Position else Vector3.zero
	end
	-- `at`: where the blow is, in the world; nil, wherever the first body is.
	local function felt(at: Vector3?): number
		if options.IsAlone then return 1 end
		local first = stage.Order[1]
		local from = at or (if first then origin * first.Body.Frame.Position else nil)
		if not from then return 0 end
		return 1 - math.clamp(((stage.Lens() - from).Magnitude - Tune.NEAR) / (Tune.FAR - Tune.NEAR), 0, 1)
	end
	function stage.Shake(size: number, seconds: number, at: Vector3?)
		local share = felt(at)
		if share > 0 then Context.Shake(size * share, Tune.ROUGHNESS, seconds) end
	end
	function stage.Punch(degrees: number, seconds: number, at: Vector3?)
		local share = felt(at)
		if share > 0 then Context.Punch(degrees * share, seconds) end
	end
	-- Sand off a foot or a landing.
	function stage.Puff(at: Vector3, size: number)
		Kit.Skid(stage, Vector3.new(at.X, 0, at.Z), Vector3.zero, math.clamp(size * 2.5, 0.2, 1))
	end
	stage.OnFloor = function(at: Vector3)
		stage.Puff(at, 0.1)
	end
	-- A runner's sole comes down.
	stage.OnBoot = function(at: Vector3, _actor: any)
		stage.Puff(at, 0.08)
	end
	-- A shot of a trooper's gun at a place in the scene.
	function stage.Fire(name: string, at: Vector3)
		local actor = stage.Actors[name]
		local trooper = actor and actor.Trooper
		if not trooper or not actor.Shown then return end
		bravoSquad.Fire(trooper, origin * at, false, stage.Random)
		Acts.Commander.Kick(actor.Body, Acts.Channel.ARM_R, 3.2)
		Acts.Commander.Kick(actor.Body, Acts.Channel.TORSO + 3, 0.7)
	end
	-- `name` of their bank: on `who` (an actor) or at a place in the scene, or flat with neither.
	function stage.Sound(name: string, who: string?, at: Vector3?)
		local actor = if who then stage.Actors[who] else nil
		if actor and actor.Shown then
			SoundsCore.PlayNamedOnPart(GROUP, name, actor.Body.Parts[1])
		elseif at then
			SoundsCore.PlayWorldNamed(GROUP, name, origin * at)
		elseif not who then
			SoundsCore.PlayFlatNamed(GROUP, name)
		end
	end

	local scene = make()
	stage.Scene = scene
	stage.Length = scene.Length
	local specs = if type(scene.Actors) == "function" then scene.Actors(stage) else scene.Actors
	for name, spec in specs do
		local model, trooper = options.Body(name, spec)
		if model then stage.Actors[name] = Acts.New(stage, name, model, spec, trooper) end
	end
	-- One who is held or looked at by the others is stepped before them, the rest after.
	for _, name in scene.Order or {} do
		if stage.Actors[name] then table.insert(stage.Order, stage.Actors[name]) end
	end
	for _, actor in stage.Actors do
		if not table.find(stage.Order, actor) then table.insert(stage.Order, actor) end
		actor.Body.OnStep = function(foot: string)
			if actor.Mode ~= "Run" and actor.Mode ~= "Jog" then return end
			stage.OnBoot(Acts.Commander.PartNow(actor.Body, if foot == "Right" then 5 else 6) * SOLE, actor)
		end
	end
	local owed = table.clone(scene.Cues or {})
	-- For a Setup: `act` at second `at`, beside the scene's own Cues.
	function stage.Cue(at: number, act: (stage: any) -> ())
		table.insert(owed, { at, act })
	end
	if scene.Setup then scene.Setup(stage) end
	local cues, lines, sounds = sorted(owed), sorted(scene.Lines), sorted(scene.Sounds)
	local cued, said, heard = 1, 1, 1

	-- Anything of the scene's before its first second here is not owed.
	local start = stage.Clock - 1e-3
	while due(lines, said, start) do
		said += 1
	end
	while due(sounds, heard, start) do
		heard += 1
	end
	while due(cues, cued, start) do
		cued += 1
	end

	-- `name`'s body is somebody else's from here on (the live one's): it is acted no more, and is the caller's to
	-- destroy.
	function stage.LetGo(name: string): any
		local actor = stage.Actors[name]
		if not actor then return nil end
		stage.Actors[name] = nil
		table.remove(stage.Order, table.find(stage.Order, actor))
		return actor
	end

	local function step(dt: number)
		stage.Real += dt
		dt *= stage.Rate
		stage.Clock += dt
		local t = stage.Clock
		local heardAt = if scene.IsReal then stage.Real else t
		stage.Eye = origin:PointToObjectSpace(stage.Lens())
		while due(cues, cued, t) do
			local act = cues[cued][2]
			cued += 1
			act(stage)
		end
		for _, actor in stage.Order do
			-- Holds: a body stopped dead on a blow while everything else goes on; it takes up where it was, that much
			-- later.
			local own, gives = t, dt
			for _, hold in actor.Spec.Holds or {} do
				local gone = math.clamp(t - hold[1], 0, hold[2])
				own -= gone
				if gone > 0 and gone < hold[2] then gives = 0 end
			end
			if gives > 0 or not actor.Shown then Acts.Step(stage, actor, own, gives) end
		end
		for _, run in stage.Steps do
			run(t, dt)
		end
		while due(lines, said, heardAt) do
			local line = lines[said]
			said += 1
			Context.Say(line[2], line[3], line[4], options.IsAlone)
		end
		while due(sounds, heard, heardAt) do
			local sound = sounds[heard]
			heard += 1
			stage.Sound(sound[2], sound[3], sound[4])
		end
		if heardAt >= stage.Length then stage.IsOver = true end
	end

	-- `dt` real seconds on.
	function stage.Step(dt: number)
		dt = math.min(dt, Tune.MOST)
		local steps = math.max(math.ceil(dt / Tune.STEP - 1e-3), 1)
		for _ = 1, steps do
			step(dt / steps)
		end
	end

	-- The nearest standing player's head, in the scene, for a look (Near.Nearest).
	function stage.Heads(): { Vector3 }
		local out = {}
		for i, head in Context.Heads() do
			out[i] = origin:PointToObjectSpace(head)
		end
		return out
	end

	function stage.Destroy()
		for _, actor in stage.Actors do
			actor.Model:Destroy()
		end
		table.clear(stage.Actors)
		table.clear(stage.Order)
		if scene.Clear then scene.Clear(stage) end
		folder:Destroy()
	end

	return stage
end

return Stage
