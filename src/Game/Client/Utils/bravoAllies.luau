-- Squad Bravo in the mission that frees them, as this client draws them (MissionsController/Kinds/Bravo): each hung in
-- their crystal as it took them (bravoShut), and once it is open out of it in a leap, up on their feet on a tell of
-- their own (Bravo.md), then walking with the squad and firing where the server says (MissionsService/Troopers:
-- BravoMoves ten times a second, BravoShots a volley). Their gun is held by the game's own hold (bravoSquad), their legs
-- swung here off the ground they cover.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local bravoFace = require(script.Parent.bravoFace)
local bravoShut = require(script.Parent.bravoShut)
local bravoSquad = require(script.Parent.bravoSquad)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local fxLater = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxLater)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)

local bravoAllies = {}

local UP = Vector3.yAxis
-- An R6 root's height over its feet.
local ROOT_UP = Vector3.new(0, 3, 0)
-- Out of sight, far under the map (moved there, never faded: a skinned body's Transparency is rebuilt every write).
local AWAY = Vector3.new(0, -600, 0)

local Tune = table.freeze({
	-- Out of the crystal: a leap LEAP_UP studs over the way, over LEAP seconds, then down on their knees and up.
	LEAP = 0.6,
	LEAP_UP = 3.4,
	LAND_SECONDS = 0.45,
	-- Their feet drawn between the server's last two words, SPACING apart; past JUMP studs they are simply there.
	SPACING = 0.1,
	JUMP = 14,
	TURN_RATE = 14,
	-- The legs: a stride's studs for both feet, how far each swings (radians) at WALK_SPEED, how the body dips; eased in
	-- and out at GAIT_RATE. Slower than STILL studs a second they stand.
	STRIDE = 7.2,
	SWING = 0.72,
	WALK_SPEED = 18,
	DIP = 0.13,
	GAIT_RATE = 11,
	STILL = 1.2,
	-- Fired at a body: how far up it.
	CHEST = 2.4,
	-- What each does as they are out (Bravo.md's tells): their chest back (+) or forward, their head up (+) or down, for so
	-- many seconds, and the face they wear.
	TELLS = table.freeze({
		{ Chest = 0.05, Nod = 0.05, Seconds = 1.4, Mood = "Determined", After = "Aim", Arm = true },
		{ Chest = 0.3, Nod = 0.22, Seconds = 1.6, Mood = "Laugh", After = "Determined", Arm = false },
		{ Chest = -0.14, Nod = -0.45, Seconds = 1.5, Mood = "Grin", After = "Aim", Arm = false },
		{ Chest = -0.4, Nod = -0.1, Seconds = 1.2, Mood = "Relieved", After = "Determined", Arm = false },
	}),
	-- Reyes's arm out to his people.
	ARM_OUT = CFrame.Angles(0, 0, -1.35),
})

type TAlly = {
	Trooper: bravoSquad.TTrooper,
	Hips: { { Joint: Motor6D, Rotation: CFrame, Side: number } },
	-- The server's last two words of their feet, when the last came, and the way it says they face.
	From: Vector3,
	To: Vector3,
	ToldAt: number,
	Yaw: number,
	-- As drawn.
	At: Vector3,
	Facing: number,
	Phase: number,
	Gait: number,
	-- Leaping out of the crystal from here since then; nil once down.
	LeapFrom: CFrame?,
	LeapAt: number,
	IsLanded: boolean,
	Settles: number,
}

local allies: { [number]: TAlly } = {}
local shuts: { [number]: { Trooper: bravoSquad.TTrooper, Frame: CFrame } } = {}
-- Those to hang in their crystals once their bodies are made (bravoSquad.Warm fetches an avatar), and where.
local waiting: { [number]: CFrame } = {}
-- Those out whose first place has come, or whose crystal just opened.
local leaps: { [number]: CFrame } = {}
-- Theirs alone: a Humanoid's model put back in the Workspace collides again, so nothing takes it out of there.
local parent: Folder? = nil
local isHidden = false
local clock = 0
local later: fxLater.TCalls = {}
local random = Random.new()
-- Their legs' step, while any is out.
local legsConnection: RBXScriptConnection? = nil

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

local function hipsOf(model: Model): { { Joint: Motor6D, Rotation: CFrame, Side: number } }
	local torso = model:FindFirstChild("Torso")
	local hips = {}
	for _, name in { "Right Hip", "Left Hip" } do
		local joint = if torso then torso:FindFirstChild(name) else nil
		if not joint or not joint:IsA("Motor6D") then continue end
		table.insert(hips, {
			Joint = joint,
			Rotation = joint.C0.Rotation,
			Side = if name == "Right Hip" then 1 else -1,
		})
	end
	return hips
end

-- The four caught in their crystals: `places` where each comes out of theirs, on the floor, facing the way they do, by
-- number (TutorialCore.BravoCaught), those still shut in alone. Bodies come as they are made.
function bravoAllies.Hang(places: { [number]: CFrame }, shut: { [number]: boolean })
	bravoSquad.Warm()
	folder()
	for index, frame in bravoShut.Bodies(places) do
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

-- Trooper `index`'s crystal flew apart: they leap out of it to where the server stands them (their first Moves).
function bravoAllies.Out(index: number)
	waiting[index] = nil
	local shut = shuts[index]
	shuts[index] = nil
	if not shut then return end
	leaps[index] = shut.Frame
	drop(shut.Trooper)
end

local function stepLegs(ally: TAlly, covered: number, speed: number, dt: number)
	local want = if speed > Tune.STILL then math.min(speed / Tune.WALK_SPEED, 1.15) else 0
	local gait = ally.Gait + (want - ally.Gait) * (1 - math.exp(-Tune.GAIT_RATE * dt))
	if gait < 0.01 then gait = 0 end
	if gait == 0 and ally.Gait == 0 then return end
	ally.Gait = gait
	ally.Phase = (ally.Phase + covered / Tune.STRIDE * 2 * math.pi) % (2 * math.pi)
end

-- Their legs as they walk, straight from the hip, ahead of it and behind it by turns, in the torso's frame. Written after
-- the Animator, which puts every joint of theirs back at rest (none of its clips plays), and before the joints are solved.
local function swingLegs()
	if isHidden then return end
	for _, ally in allies do
		if ally.Gait == 0 then continue end
		for _, hip in ally.Hips do
			local swing = math.sin(ally.Phase) * hip.Side * Tune.SWING * ally.Gait
			local rotation = hip.Rotation
			hip.Joint.Transform = rotation:Inverse() * CFrame.Angles(swing, 0, 0) * rotation
		end
	end
end

local function add(index: number, feet: Vector3, yaw: number): TAlly?
	local leap = leaps[index]
	leaps[index] = nil
	local frame = leap or (CFrame.new(feet + ROOT_UP) * CFrame.Angles(0, yaw + math.pi, 0))
	local trooper = bravoSquad.New(index, folder(), frame, false)
	if not trooper then return nil end
	bravoFace.SetStill(index, false)
	setMood(index, Tune.TELLS[index].Mood)
	local ally: TAlly = {
		Trooper = trooper,
		Hips = hipsOf(trooper.Model),
		From = feet,
		To = feet,
		ToldAt = clock,
		Yaw = yaw,
		At = if leap then leap.Position - ROOT_UP else feet,
		Facing = yaw,
		Phase = 0,
		Gait = 0,
		LeapFrom = leap,
		LeapAt = clock,
		IsLanded = leap == nil,
		Settles = -math.huge,
	}
	allies[index] = ally
	if not legsConnection then legsConnection = RunService.PreSimulation:Connect(frameLabel("BravoLegs", swingLegs)) end
	return ally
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
			add(index, at, yaw)
			continue
		end
		-- From where they are drawn now, so a late word never throws them back.
		ally.From = if (at - ally.At).Magnitude > Tune.JUMP then at else ally.At
		ally.To = at
		ally.ToldAt = clock
		ally.Yaw = yaw
	end
end

-- Trooper `index` fires `rounds` at body `instanceId` (Missions.BravoShots).
function bravoAllies.Shots(index: number, instanceId: number, rounds: number)
	local ally = allies[index]
	if not ally or not ally.IsLanded then return end
	local every = bravoSquad.Every(ally.Trooper)
	for round = 1, rounds do
		fxLater.Add(later, clock + every * (round - 1), function()
			local target = bravoAllies.WhereIs(instanceId)
			if not target or allies[index] ~= ally or isHidden then return end
			bravoSquad.Fire(ally.Trooper, target + UP * Tune.CHEST, true, random)
		end)
	end
end

-- Down out of the crystal: knees bent, then up into their tell, and off with the squad.
local function land(index: number, ally: TAlly)
	ally.IsLanded = true
	ally.LeapFrom = nil
	local model = ally.Trooper.Model
	local tell = Tune.TELLS[index]
	BodyPoseController.Stance(model, -0.35, 0.8, -0.3)
	fxLater.Add(later, clock + Tune.LAND_SECONDS, function()
		if allies[index] ~= ally then return end
		BodyPoseController.Stance(model, tell.Chest, 0, tell.Nod)
		if tell.Arm then BodyPoseController.Act(model, Tune.ARM_OUT, nil) end
	end)
	fxLater.Add(later, clock + Tune.LAND_SECONDS + tell.Seconds, function()
		if allies[index] ~= ally then return end
		BodyPoseController.Stance(model, 0, 0, 0)
		if tell.Arm then BodyPoseController.Act(model, nil, nil) end
		setMood(index, tell.After)
	end)
end

local function stepAlly(index: number, ally: TAlly, dt: number)
	local leap = ally.LeapFrom
	if leap then
		local t = (clock - ally.LeapAt) / Tune.LEAP
		if t < 1 then
			local from = leap.Position
			local at = from:Lerp(ally.To + ROOT_UP, t) + UP * Tune.LEAP_UP * 4 * t * (1 - t)
			local faced = CFrame.new(at) * CFrame.Angles(0, ally.Yaw + math.pi, 0)
			ally.At = at - ROOT_UP
			bravoSquad.Place(ally.Trooper, CFrame.new(at) * leap.Rotation:Lerp(faced.Rotation, math.min(t * 1.6, 1)))
			return
		end
		ally.At = ally.To
		ally.From = ally.To
		land(index, ally)
	end

	local share = math.clamp((clock - ally.ToldAt) / Tune.SPACING, 0, 1)
	local at = ally.From:Lerp(ally.To, share)
	local moved = (at - ally.At) * Vector3.new(1, 0, 1)
	local covered = moved.Magnitude
	-- A frame with no time in it moves nobody.
	local speed = if dt > 0 then covered / dt else 0
	ally.At = at
	local turn = (ally.Yaw - ally.Facing + math.pi) % (2 * math.pi) - math.pi
	ally.Facing += turn * (1 - math.exp(-Tune.TURN_RATE * dt))
	-- Walking backwards or sideways off the way they face, their legs go the way they go.
	local ahead = Vector3.new(math.sin(ally.Facing), 0, math.cos(ally.Facing))
	stepLegs(ally, if moved:Dot(ahead) < 0 then -covered else covered, speed, dt)
	local dip = -Tune.DIP * ally.Gait * (0.5 - 0.5 * math.cos(2 * ally.Phase))
	bravoSquad.Place(ally.Trooper, CFrame.new(at + ROOT_UP + UP * dip) * CFrame.Angles(0, ally.Facing + math.pi, 0))
end

-- Once a frame, with the real seconds since the last.
function bravoAllies.Step(realDt: number)
	local dt = math.min(realDt, 1 / 15) * TimeCore.TimeScale
	clock += dt
	hangWaiting()
	fxLater.Step(later, clock)
	if next(allies) == nil and next(shuts) == nil then return end
	bravoFace.Step()
	if isHidden then return end
	for index, ally in allies do
		stepAlly(index, ally, dt)
	end
end

-- Out of sight while a story scene plays on their ground, and back after.
function bravoAllies.SetHidden(isOn: boolean)
	if isHidden == isOn then return end
	isHidden = isOn
	for _, shut in shuts do
		bravoSquad.Place(shut.Trooper, if isOn then shut.Frame + AWAY else shut.Frame)
	end
	if not isOn then return end
	for _, ally in allies do
		bravoSquad.Place(ally.Trooper, CFrame.new(ally.At + AWAY))
	end
end

-- Where trooper `index` stands, once out.
function bravoAllies.At(index: number): Vector3?
	local ally = allies[index]
	return if ally then ally.At else nil
end

function bravoAllies.Clear()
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
	table.clear(leaps)
	table.clear(later)
	local held = parent
	parent = nil
	if held then held:Destroy() end
end

return bravoAllies
