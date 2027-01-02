-- Squad Bravo in the mission that frees them, as this client draws them (MissionsController/Kinds/Bravo): each hung in
-- their crystal as it took them (bravoShut); as it bursts, their own scene out of it (bravoHome: Reyes, Mira, Doc, and
-- Kane with Doc), played on the spot with nobody's camera or controls taken; then the live body that takes over from
-- the acted one, walking with the squad and firing where the server says (MissionsService/Troopers: BravoMoves ten
-- times a second, BravoShots a volley). Its gun is held by the game's own hold (bravoSquad), its walk is
-- allyWalk's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local bravoFace = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.bravoFace)
local Acts = require(script.Parent.bravoHome.Acts)
local Doc = require(script.Parent.bravoHome.Doc)
local Handover = require(script.Parent.bravoHome.Handover)
local Kane = require(script.Parent.bravoHome.Kane)
local Mira = require(script.Parent.bravoHome.Mira)
local Reyes = require(script.Parent.bravoHome.Reyes)
local Stage = require(script.Parent.bravoHome.Stage)
local bravoShut = require(script.Parent.bravoShut)
local bravoSquad = require(script.Parent.bravoSquad)
local allyWalk = require(script.Parent.allyWalk)
local Signal = require(ReplicatedStorage.Packages.Signal)
local blasts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.blasts)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local fxLater = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxLater)
local BotsCore = require(ReplicatedStorage.GlobalShared.Core.BotsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local bravoOut = require(ReplicatedStorage.Shared.Utils.bravoOut)
local breakerTune = require(ReplicatedStorage.Shared.Utils.breakerTune)

local bravoAllies = {}

local UP = Vector3.yAxis
-- An R6 root's height over its feet.
local ROOT_UP = Vector3.new(0, 3, 0)
-- Out of sight, far under the map (moved there, never faded: a skinned body's Transparency is rebuilt every write).
local AWAY = Vector3.new(0, -600, 0)

local Tune = table.freeze({
	-- An acted body gives way to the live one over this long, its pose going over to that one's hold; the live one is
	-- made this long before. A live one is taken into a scene over TAKE_SECONDS.
	GIVE_SECONDS = 0.32,
	MAKE_SECONDS = 0.7,
	TAKE_SECONDS = 0.4,
	LOOK_SECONDS = 0.25,
	-- The longest frame that is stepped whole.
	CATCH_UP = 0.4,
	-- Fired at a body: how far up it.
	CHEST = 2.4,
})

type TAlly = { Trooper: bravoSquad.TTrooper, Walk: allyWalk.TWalk }

-- A scene out of a crystal being acted: the body each of its actors gives way to (made ahead, or the live one taken
-- into it), the pose the taken ones were in and the scene second they were taken at.
type TActing = {
	Stage: Stage.TStage,
	Live: { [number]: bravoSquad.TTrooper },
	Was: { [number]: { CFrame } },
	Began: number,
	-- Frames drawn: a body just posed is shown from its third (a joint's Transform reaches its part late), the live one
	-- meanwhile.
	Frames: number,
}

-- By number: their name in the scenes, and their scene.
local NAMES = bravoOut.NAMES
local SCENES = { Reyes, Kane, Mira, Doc }
local KANE, DOC = bravoOut.KANE, bravoOut.DOC
local ease = Acts.Curve.Ease

local allies: { [number]: TAlly } = {}
local acting: TActing? = nil
-- Bodies made ahead for the scene to come, by number (a dressed body is a long frame at the burst).
local spare: { [number]: bravoSquad.TTrooper } = {}
-- The clock a body made ahead is due at, and Kane's scene begins at (nil: not opening).
local sparesAt: number? = nil
local kaneAt: number? = nil
-- Whose crystal is being opened.
local nextOut = 1
local site: bravoOut.TSite? = nil
-- The last word of where one still in their scene stands.
local told: { [number]: { At: Vector3, Yaw: number } } = {}
-- Where the big one comes up for Doc, in the world, as the server said it.
local giantAt: Vector3? = nil
local shuts: { [number]: { Trooper: bravoSquad.TTrooper, Frame: CFrame } } = {}
-- Those to hang in their crystals once their bodies are made (bravoSquad.Warm fetches an avatar), and where.
local waiting: { [number]: CFrame } = {}
-- Theirs alone: a Humanoid's model put back in the Workspace collides again, so nothing takes it out of there.
local parent: Folder? = nil
local isHidden = false
local clock = 0
local later: fxLater.TCalls = {}
local random = Random.new()
-- Their legs' step, while any is out.
local legsConnection: RBXScriptConnection? = nil

-- (at): Kane and Doc's palms met there.
bravoAllies.OnDap = Signal.new()

-- Where a shot's body stands, from its owner: its feet, nil once gone.
bravoAllies.WhereIs = function(_instanceId: number): Vector3?
	return nil
end

local function folder(): Folder
	local found = parent
	if found then return found end
	local made = Instance.new("Folder")
	made.Name = "BravoSquad"
	made.Parent = Workspace
	parent = made
	return made
end

local function setMood(index: number, mood: string)
	bravoFace.SetMood(index, mood)
end

local function drop(trooper: bravoSquad.TTrooper)
	trooper.Model:Destroy()
end

-- The four caught in their crystals: `ground` where everything of theirs stands (bravoOut.Site), those still shut in
-- alone. Bodies come as they are made.
function bravoAllies.Hang(ground: bravoOut.TSite, shut: { [number]: boolean })
	bravoSquad.Warm()
	folder()
	site = ground
	for index, frame in ground.Bodies do
		if shut[index] and not shuts[index] and not allies[index] then waiting[index] = frame end
	end
end

local function hangWaiting()
	if next(waiting) == nil or not bravoSquad.IsReady() then return end
	-- One a frame: each is a dressed body.
	local index, frame = next(waiting)
	if not index or not frame then return end
	waiting[index] = nil
	local trooper = bravoSquad.New(index, folder(), if isHidden then frame + AWAY else frame, true)
	if not trooper then return end
	bravoShut.Shut(trooper)
	setMood(index, bravoSquad.SHUT_MOODS[index])
	bravoFace.SetStill(index, true)
	shuts[index] = { Trooper = trooper, Frame = frame }
end

-- Their legs as they walk, after the Animator (allyWalk.Swing).
local function swingLegs()
	if isHidden then return end
	for _, ally in allies do
		allyWalk.Swing(ally.Walk)
	end
end

local function newAlly(index: number, trooper: bravoSquad.TTrooper, feet: Vector3, yaw: number): TAlly
	local ally: TAlly = { Trooper = trooper, Walk = allyWalk.New(trooper.Model, feet, yaw, clock) }
	allies[index] = ally
	bravoFace.SetStill(index, false)
	setMood(index, BotsCore.BRAVO[index].Mood)
	bravoSquad.Place(trooper, CFrame.new(feet + ROOT_UP) * CFrame.Angles(0, yaw + math.pi, 0))
	if not legsConnection then legsConnection = RunService.PreSimulation:Connect(frameLabel("BravoLegs", swingLegs)) end
	return ally
end

-- One this client has not seen come out (a late joiner's): there, on their feet.
local function add(index: number, feet: Vector3, yaw: number)
	local trooper = bravoSquad.New(index, folder(), CFrame.new(feet + ROOT_UP), false)
	if trooper then newAlly(index, trooper, feet, yaw) end
end

-- ============================== Their scenes out of the crystals

-- Actor `index`'s last layer: out of the pose its live body was in as the scene took it, and into the live one's hold
-- as the scene gives it back.
local function handing(one: TActing, index: number): Acts.TLayer
	local name = NAMES[index]
	return {
		Before = function(body: any)
			-- Its eyes let go first: the live one's look is its aim.
			local left = one.Stage.Scene.Hands[name] - one.Stage.Clock
			if left < Tune.GIVE_SECONDS + Tune.LOOK_SECONDS then body.LookPoint = nil end
		end,
		After = function(body: any, parts: { CFrame })
			local stage = one.Stage
			local was = one.Was[index]
			local taken = ease((stage.Clock - one.Began) / Tune.TAKE_SECONDS)
			if was and taken < 1 then Handover.Take(body, parts, was, taken) end
			local given = ease(1 - (stage.Scene.Hands[name] - stage.Clock) / Tune.GIVE_SECONDS)
			local live = one.Live[index]
			local pose = if given > 0 and live then Handover.PoseOf(live.Model) else nil
			if not pose then return end
			Handover.Give(parts, pose, given)
			local mine, its = Handover.GripOf(body.Model), Handover.GripOf(live.Model)
			if mine and its then mine.C0 = mine.C0:Lerp(its.C0, given) end
		end,
	}
end

-- An acted body for trooper `index`: one made ahead, or one now.
local function bodyFor(index: number): bravoSquad.TTrooper?
	local made = spare[index]
	spare[index] = nil
	return made or bravoSquad.New(index, folder(), CFrame.new(AWAY), true)
end

-- The scene of trooper `who`'s coming out, from its second `from`. Those of it who are out already are taken into it.
local function act(who: number, from: number)
	local ground = site
	if not ground or acting or isHidden or not bravoSquad.IsReady() then return end
	local floor = ground.Crystals[1].Y
	local origin = CFrame.new(0, floor, 0)
	local live, was = {}, {}
	local one: TActing = { Stage = nil, Live = live, Was = was, Began = from, Frames = 0 }
	local giant = giantAt
	one.Stage = Stage.New(SCENES[who], {
		Origin = origin,
		Folder = folder(),
		Start = from,
		Site = bravoOut.Lowered(ground),
		Extra = {
			GiantAt = if giant then giant - Vector3.new(0, floor, 0) else nil,
			OnDap = function(at: Vector3)
				blasts.Roll(at, bravoOut.BLAST_SPEED, bravoOut.BLAST_REACH)
				bravoAllies.OnDap:Fire(at)
			end,
		},
		Body = function(name: string, spec: any)
			local index = table.find(NAMES, name) :: number
			local trooper = bodyFor(index)
			if not trooper then return nil, nil end
			spec.Settle = handing(one, index)
			local ally = allies[index]
			if ally then
				-- Its live body waits out of sight to be given back to.
				local pose = Handover.PoseOf(ally.Trooper.Model)
				if pose then
					pose[1] = origin:ToObjectSpace(ally.Trooper.Root.CFrame * pose[1])
					was[index] = pose
				end
				told[index] = { At = ally.Walk.To, Yaw = ally.Walk.Yaw }
				live[index] = ally.Trooper
				allies[index] = nil
			end
			return trooper.Model, trooper
		end,
	})
	acting = one
end

-- Actor `index` is the live one's again, where the scene leaves them.
local function giveBack(one: TActing, index: number)
	local actor = one.Stage.LetGo(NAMES[index])
	local trooper = one.Live[index] or bravoSquad.New(index, folder(), CFrame.new(AWAY), false)
	one.Live[index] = nil
	if actor then
		local frame = one.Stage.Origin * actor.Body.Frame
		local look = frame.LookVector
		if trooper then
			local ally = newAlly(index, trooper, frame.Position - ROOT_UP, math.atan2(look.X, look.Z))
			local last = told[index]
			if last then
				ally.Walk.To, ally.Walk.Yaw = last.At, last.Yaw
			end
		end
		actor.Model:Destroy()
	end
	told[index] = nil
end

local function stepActing(dt: number)
	local one = acting
	if not one then return end
	local stage = one.Stage
	-- Doc waits at Kane's crystal for as long as it takes: the burst is the server's word (Out).
	if not (stage.IsWaiting and stage.Clock + dt >= stage.Scene.Burst - 0.02) then stage.Step(dt) end
	if one.Frames < 3 then
		one.Frames += 1
		for index in one.Was do
			local actor = stage.Actors[NAMES[index]]
			local live = one.Live[index]
			if one.Frames < 3 and actor then
				actor.Body.Root.CFrame = CFrame.new(AWAY)
			elseif live then
				bravoSquad.Place(live, CFrame.new(AWAY))
			end
		end
	end
	for name, at in stage.Scene.Hands do
		local index = table.find(NAMES, name) :: number
		if not stage.Actors[name] then continue end
		if not one.Live[index] and stage.Clock >= at - Tune.MAKE_SECONDS then
			local made = bravoSquad.New(index, folder(), CFrame.new(AWAY), false)
			if made then one.Live[index] = made end
		end
		if stage.Clock >= at then giveBack(one, index) end
	end
	if stage.IsOver then
		stage.Destroy()
		acting = nil
	end
end

-- The scene playing is over now, whoever is in it on their feet where it would have left them.
local function endActing()
	local one = acting
	if not one then return end
	for name in one.Stage.Scene.Hands do
		giveBack(one, table.find(NAMES, name) :: number)
	end
	one.Stage.Destroy()
	acting = nil
end

-- Trooper `who`'s crystal is being opened since `since` seconds ago (Missions.BravoOpening).
function bravoAllies.Opening(who: number, since: number)
	local left = breakerTune.OPENS_AT - since
	-- Ready well before it, one a frame (stepAhead), and never while a scene still plays.
	sparesAt = clock + math.max(left - 5, 0)
	giantAt = nil
	kaneAt = if who == KANE then clock + math.max(left - bravoOut.WATCH, 0) else nil
	nextOut = who
end

local function stepAhead()
	local at = sparesAt
	if at and clock >= at and bravoSquad.IsReady() and not acting then
		local isMade = false
		for _, index in if nextOut == KANE then { KANE, DOC } else { nextOut } do
			if spare[index] or isMade then continue end
			spare[index] = bravoSquad.New(index, folder(), CFrame.new(AWAY), true)
			isMade = true
		end
		if not isMade then sparesAt = nil end
	end
	local begins = kaneAt
	if begins and clock >= begins then
		kaneAt = nil
		-- Doc is in it from here (without him here yet, a late joiner's, it begins with the burst).
		if allies[DOC] then act(KANE, 0) end
		if acting then acting.Stage.IsWaiting = true end
	end
end

-- The big one the crystal answers with comes up at `at` (Missions.BravoRaised).
function bravoAllies.Giant(at: Vector3)
	giantAt = at
end

-- Trooper `index`'s crystal flew apart: their scene out of it, theirs to be given back from (their first Moves).
function bravoAllies.Out(index: number)
	waiting[index] = nil
	kaneAt, sparesAt = nil, nil
	local shut = shuts[index]
	shuts[index] = nil
	if shut then drop(shut.Trooper) end
	bravoFace.SetStill(index, false)
	local one = acting
	if one and index == KANE and one.Stage.IsWaiting then
		one.Stage.IsWaiting = false
		one.Stage.Step(math.max(one.Stage.Scene.Burst - one.Stage.Clock, 0))
		return
	end
	endActing()
	if shut then act(index, bravoOut.WATCH) end
end

-- Where they stand now (Missions.BravoMoves): each one's feet and the way they face, a turn in 256.
function bravoAllies.Moves(who: { number }, feet: { Vector3 }, yaws: { number })
	if not bravoSquad.IsReady() then
		bravoSquad.Warm()
		return
	end
	for i, index in who do
		local at, yaw = feet[i], yaws[i] / 256 * 2 * math.pi
		local ally = allies[index]
		if not ally then
			-- The server says it by the frame, the crystal's burst by a word of its own that may be on its way still.
			if shuts[index] then continue end
			local one = acting
			if one and one.Stage.Actors[NAMES[index]] then
				told[index] = { At = at, Yaw = yaw }
				continue
			end
			add(index, at, yaw)
			continue
		end
		allyWalk.Told(ally.Walk, at, yaw, clock)
	end
end

-- Trooper `index` fires `rounds` at body `instanceId` (Missions.BravoShots).
function bravoAllies.Shots(index: number, instanceId: number, rounds: number)
	local ally = allies[index]
	if not ally then return end
	local every = bravoSquad.Every(ally.Trooper)
	for round = 1, rounds do
		fxLater.Add(later, clock + every * (round - 1), function()
			local target = bravoAllies.WhereIs(instanceId)
			if not target or allies[index] ~= ally or isHidden then return end
			bravoSquad.Fire(ally.Trooper, target + UP * Tune.CHEST, true, random)
		end)
	end
end

local function stepAlly(ally: TAlly, dt: number)
	if allyWalk.Step(ally.Walk, clock, dt) then bravoSquad.Place(ally.Trooper, allyWalk.Frame(ally.Walk)) end
end

-- Once a frame, with the real seconds since the last.
function bravoAllies.Step(realDt: number)
	-- A hitch is caught up with: the server's side of a scene (the dap's blast) waits for nobody.
	local dt = math.min(realDt, Tune.CATCH_UP) * TimeCore.TimeScale
	clock += dt
	hangWaiting()
	fxLater.Step(later, clock)
	stepAhead()
	if next(allies) == nil and next(shuts) == nil and not acting then return end
	stepActing(dt)
	bravoFace.Step()
	if isHidden then return end
	for _, ally in allies do
		stepAlly(ally, dt)
	end
end

-- Out of sight while a story scene plays on their ground, and back after.
function bravoAllies.SetHidden(isOn: boolean)
	if isHidden == isOn then return end
	if isOn then endActing() end
	isHidden = isOn
	for _, ally in allies do
		ally.Walk.IsStill = false
	end
	for _, shut in shuts do
		bravoSquad.Place(shut.Trooper, if isOn then shut.Frame + AWAY else shut.Frame)
	end
	if not isOn then return end
	for _, ally in allies do
		bravoSquad.Place(ally.Trooper, CFrame.new(ally.Walk.At + AWAY))
	end
end

-- Where trooper `index` stands, once out.
function bravoAllies.At(index: number): Vector3?
	local ally = allies[index]
	if ally then return ally.Walk.At end
	local one = acting
	local actor = if one then one.Stage.Actors[NAMES[index]] else nil
	return if one and actor then one.Stage.Origin * actor.Body.Frame.Position - ROOT_UP else nil
end

-- Trooper `index`'s live body, once out: whose pose a scene that shows them elsewhere takes them from and gives them
-- back in.
function bravoAllies.Live(index: number): Model?
	local ally = allies[index]
	return if ally then ally.Trooper.Model else nil
end

-- Trooper `index` stands at `feet` facing `yaw` from now on: a scene leaves them there, as the server has it by its
-- next word.
function bravoAllies.Stand(index: number, feet: Vector3, yaw: number)
	local ally = allies[index]
	if not ally then return end
	allyWalk.Stand(ally.Walk, feet, yaw, clock)
	if not isHidden then
		bravoSquad.Place(ally.Trooper, CFrame.new(feet + ROOT_UP) * CFrame.Angles(0, yaw + math.pi, 0))
	end
end

function bravoAllies.Clear()
	local one = acting
	acting = nil
	if one then
		one.Stage.Destroy()
		for _, live in one.Live do
			drop(live)
		end
	end
	for _, body in spare do
		drop(body)
	end
	table.clear(spare)
	table.clear(told)
	sparesAt, kaneAt, giantAt, site = nil, nil, nil, nil
	for _, shut in shuts do
		drop(shut.Trooper)
	end
	for _, ally in allies do
		drop(ally.Trooper)
	end
	if legsConnection then legsConnection:Disconnect() end
	legsConnection = nil
	table.clear(shuts)
	table.clear(allies)
	table.clear(waiting)
	table.clear(later)
	local held = parent
	parent = nil
	if held then held:Destroy() end
end

return bravoAllies
