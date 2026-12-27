-- The Web Spinner as this client draws it: hung from the roof on the one thread out of its top, dropping in on it,
-- climbing along hand over hand on two more; its threads thrown at two monsters and tied to their heads and hands, taut
-- and lit on every pull of its Tend clip; and all of it coming down when it is killed: the threads crack one after the
-- other and what it held falls on its face. Every thread runs from the bone as posed this frame.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EnemiesController = require(script.Parent.Parent.Parent.EnemiesController)
local creatureFx = require(script.Parent.Parent.Parent.Parent.Utils.creatureFx)
local mummyFx = require(script.Parent.Parent.Parent.Parent.Utils.mummyFx)
local silkLine = require(script.Parent.Parent.Parent.Parent.Utils.silkLine)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local viewEdges = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.viewEdges)
local targetHits = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.targetHits)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Types = require(script.Parent.Parent.Types)
local ECreatureActs = require(ReplicatedStorage.Types.Enums.ECreatureActs)
local TData = require(ReplicatedStorage.Types.TData)

local UP = Vector3.yAxis
local SOUNDS = "Enemies.WebSpinner"

-- Where its threads leave it (clips/WebSpinner.json, places): a bone and a spot on it; and over its feet as it hangs,
-- for a body with no posed rig.
type TPlace = { Bone: string, At: Vector3, Rest: Vector3 }
local function place(bone: string, at: Vector3, rest: Vector3): TPlace
	return table.freeze({ Bone = bone, At = at, Rest = rest })
end
local TOP = place("Body", Vector3.new(0, 0.05, 0), Vector3.new(0, 15.5, 0))
local GRIPS = table.freeze({
	place("ForeL", Vector3.new(1.2, -1.5875, 0.5), Vector3.new(5.7, 13.1, 0.9)),
	place("ForeR", Vector3.new(-1.2, -1.5875, 0.5), Vector3.new(-5.7, 13.1, 0.9)),
})
local HANDS = table.freeze({
	place("LowL", Vector3.new(3.0625, -2.35, 1.95), Vector3.new(4, 8.6, 1.9)),
	place("LowR", Vector3.new(-3.0625, -2.35, 1.95), Vector3.new(-4, 8.6, 1.9)),
})

local Tune = table.freeze({
	-- Its own thread runs this far over it: into the roof's rock, 45 to 66 studs up.
	SKY = 70,
	SKY_LENGTHS = 5,
	-- Its long hands reach this far out from under its thread (studs), and a little over.
	REACH = 12,
	SKY_THICK = 0.1,
	-- A hand's thread to the roof as it climbs along: on it for this share of the Walk clip, the right hand's half a
	-- stride after the left's.
	HOLD_SHARE = 0.56,
	-- Its Spawn clip: the frames it is kept out of sight for its clip to have it, and the thread taking its weight.
	HIDDEN_FRAMES = 2,
	SPAWN = 1.8,
	CAUGHT = 0.56,
	-- Its Cast clip: silk gathered between its short hands from GATHER, thrown down at THROW; the hooking up after.
	GATHER = 0.3,
	THROW = 0.8,
	CAST = 1.6,
	-- A puppet's thread: its lengths, how thick, how slack; the knot over its head, and the cords to its head and hands.
	LENGTHS = 8,
	THICK = 0.085,
	CORD = 0.05,
	SLACK = 0.03,
	KNOT_UP = 1.5,
	-- Hands on a miner's arm bones, and over its feet with no posed rig.
	HAND = Vector3.new(0, -1.55, 0),
	-- The Tend clip's pulls: when, whose hand, how hard.
	TEND = 2.4,
	PULLS = table.freeze({
		table.freeze({ At = 0.16, Hand = 1, Size = 1 }),
		table.freeze({ At = 0.92, Hand = 2, Size = 1 }),
		table.freeze({ At = 1.48, Hand = 1, Size = 0.6 }),
		table.freeze({ At = 1.92, Hand = 2, Size = 0.65 }),
	}),
	-- It hangs and tends under this speed (studs a second, as drawn), and is climbing along over it.
	HANGING = 2.2,
	-- A thread nobody has spoken of for this long is let go: its word was lost.
	SILENT = 5.5,
	-- Dropped monsters: they fall in FALL seconds after swaying SWAY, bounce once, lie LIE over the floor (half their
	-- depth) and get up over RISE. The second falls STAGGER after the first.
	SWAY = 0.1,
	FALL = 0.34,
	BOUNCE = 0.16,
	BOUNCE_DEG = 9,
	RISE = 0.45,
	LIE = 0.75,
	STAGGER = 0.12,
	-- Its death felt, the middle of its ribs under its top, and when its Death clip lands it; a puppet's fall felt.
	DEATH_SHAKE = 1.2,
	HEART_DOWN = 2.6,
	LANDS = 0.54,
	FALL_SHAKE = 0.8,
	-- Past this from the camera's focus only what must be seen is laid: the thread it hangs from and the puppets'.
	NEAR = 95,
})

type TTie = {
	Prey: number,
	Line: silkLine.TLine?,
	Cords: { silkLine.TLine },
	-- The hand it leaves, seconds since it was thrown (under 0: not yet), how long since the server last spoke of it.
	Hand: number,
	Age: number,
	Flight: number,
	Told: number,
	HasLanded: boolean,
	-- Where its two ends were last.
	From: Vector3,
	Knot: Vector3,
	-- Whether its prey was ever here to be tied.
	HasPrey: boolean,
}

type TSpinner = {
	Sky: silkLine.TLine?,
	-- The thread each long hand holds as it climbs along, and the silk between its short ones as it casts.
	Holds: { [number]: silkLine.TLine },
	Cradle: silkLine.TLine?,
	Ties: { [number]: TTie },
	-- Seconds into its arrival (nil: here already), the frames it is still kept hidden.
	Arriving: number?,
	Hidden: number,
	HasCaught: boolean,
	-- Seconds into its Cast (nil: none).
	Cast: number?,
	IsTending: boolean,
	TendAt: number,
	Pulls: number,
	-- Where it was last, and how fast it goes, smoothed.
	Last: Vector3?,
	Speed: number,
	Top: Vector3,
	-- Its own threads to the roof are off the screen, and not laid.
	IsOff: boolean,
	-- Seconds not stepped yet: past NEAR it is stepped one frame in two.
	Owed: number,
}

-- A monster falling on its face (its spinner dead) and getting up `Seconds` later.
type TFallen = { At: CFrame, StartAt: number, Seconds: number, HasLanded: boolean, Lean: number }

local spinners: { [number]: TSpinner } = {}
local fallen: { [number]: TFallen } = {}
local clock = 0
local steps = 0

local WebSpinner: Types.TCreatureKind = {}

-- The ground frame of a body turned the way it faces (EnemiesController's rigs look down their +Z).
local function frameOf(id: number): CFrame?
	local cframe = EnemiesController.GetCFrame(id)
	if cframe then return cframe end
	local at = EnemiesController.GetPosition(id)
	return if at then CFrame.new(at) else nil
end

-- Each body's bones this frame (false: its clips do not play), looked up once for all that is tied to it: a spinner and
-- its two puppets ask for a dozen.
local frameBones: { [number]: { [string]: Bone } | false } = {}
local function boneOf(id: number, name: string): CFrame?
	local bones = frameBones[id]
	if bones == nil then
		bones = EnemiesController.BonesOf(id) or false
		frameBones[id] = bones
	end
	local bone = if bones then bones[name] else nil
	return if bone then bone.TransformedWorldCFrame else nil
end

local function placeOf(id: number, spot: TPlace): Vector3?
	local bone = boneOf(id, spot.Bone)
	if bone then return bone * spot.At end
	local frame = frameOf(id)
	return if frame then frame * spot.Rest else nil
end

local function isNear(at: Vector3): boolean
	return creatureFx.IsNear(at, Tune.NEAR)
end

local function freeLine(line: silkLine.TLine?)
	if line then silkLine.Free(line) end
end

-- ============================== A thread to a puppet ==============================

-- Where a puppet's thread divides, off its head toward the hand at `from` (nil: straight up), and its head and two
-- hands: nil once it is not here.
local function tiedPlaces(prey: number, from: Vector3?): (Vector3?, Vector3?, Vector3?, Vector3?)
	local frame = frameOf(prey)
	if not frame then return nil, nil, nil, nil end
	local head = boneOf(prey, "Head")
	local left = boneOf(prey, "ArmLeft")
	local right = boneOf(prey, "ArmRight")
	local crown = if head then head.Position + UP * 1.3 else frame.Position + UP * 5
	local way = if from then from - crown else UP
	return crown + (if way.Magnitude > 1e-3 then way.Unit else UP) * math.min(Tune.KNOT_UP, way.Magnitude * 0.5),
		crown,
		if left then left * Tune.HAND else nil,
		if right then right * Tune.HAND else nil
end

local function freeTie(tie: TTie)
	freeLine(tie.Line)
	tie.Line = nil
	for _, cord in tie.Cords do
		silkLine.Free(cord)
	end
	table.clear(tie.Cords)
end

-- A hand's thread snapped `share` of the way up from the puppet: both ends whip back, the cords fall off it.
local function snapTie(id: number, spinner: TSpinner, tie: TTie, share: number, hasHand: boolean, size: number)
	local line = tie.Line
	tie.Line = nil
	local along = tie.Knot - tie.From
	if line and tie.HasPrey and tie.HasLanded then
		local hand = HANDS[tie.Hand]
		local prey = tie.Prey
		local broke = silkLine.Cut(
			line,
			1 - share,
			if hasHand
				then function()
					return placeOf(id, hand)
				end
				else nil,
			function()
				local _, crown = tiedPlaces(prey)
				return crown
			end,
			tie.Knot.Y - 6.5
		)
		silkLine.Burst(broke, along, size)
	else
		freeLine(line)
	end
	freeTie(tie)
	spinner.Ties[tie.Hand] = nil
end

local function tieOf(id: number, spinner: TSpinner, hand: number, prey: number, wait: number)
	local tie = spinner.Ties[hand]
	if tie and tie.Prey == prey then
		tie.Told = 0
		return
	end
	if tie then freeTie(tie) end
	local from = placeOf(id, HANDS[hand]) or Vector3.zero
	-- Its flight ends when the server has it on.
	local flight = if wait > 0 then math.max(wait - Tune.THROW, 0.05) else 0
	spinner.Ties[hand] = {
		Prey = prey,
		Line = silkLine.New(silkLine.LengthsAt(from, Tune.LENGTHS), Tune.THICK),
		Cords = {},
		Hand = hand,
		Age = flight - wait,
		Flight = flight,
		Told = 0,
		HasLanded = wait <= 0,
		From = from,
		Knot = from,
		HasPrey = false,
	}
end

local function stepTie(id: number, spinner: TSpinner, tie: TTie, dt: number)
	tie.Age += dt
	tie.Told += dt
	if tie.Age < 0 then return end
	local line = tie.Line
	local from = placeOf(id, HANDS[tie.Hand])
	local knot, crown, left, right = tiedPlaces(tie.Prey, from)
	if not from then return end
	if not knot or not crown then
		-- Its puppet is dead or out of sight: the thread goes slack off nothing.
		if tie.HasPrey then snapTie(id, spinner, tie, 0.5, true, 0.5) end
		if tie.Told > Tune.SILENT then
			freeTie(tie)
			spinner.Ties[tie.Hand] = nil
		end
		return
	end
	if tie.Told > Tune.SILENT then
		snapTie(id, spinner, tie, 0.5, true, 0.5)
		return
	end

	tie.HasPrey = true
	tie.From = from
	if not tie.HasLanded then
		local share = if tie.Flight > 0 then math.min(tie.Age / tie.Flight, 1) else 1
		tie.Knot = from:Lerp(knot, share)
		if line then silkLine.Fly(line, from, tie.Knot, 0.7 * share, dt) end
		if share < 1 then return end
		tie.HasLanded = true
		silkLine.Burst(crown, UP, 0.8)
		if line then
			silkLine.Pluck(line, 0.8)
			silkLine.Slacken(line, Tune.SLACK, 14)
		end
	end
	tie.Knot = knot
	if line then silkLine.Lay(line, from, knot, dt) end

	-- Its cords: near ones only, and gone again with distance.
	local wanted = if not line or not isNear(knot) or fxBudget.Share() < 0.5 then 0 elseif left and right then 3 else 1
	local cords = tie.Cords
	while #cords > wanted do
		silkLine.Free(table.remove(cords) :: silkLine.TLine)
	end
	while #cords < wanted do
		local cord = silkLine.New(1, Tune.CORD)
		if not cord then break end
		cords[#cords + 1] = cord
	end
	for n, cord in cords do
		local to = if n == 1 then crown elseif n == 2 then left else right
		if to then silkLine.Lay(cord, knot, to, dt) end
	end
end

-- ============================== The one it hangs from ==============================

local function skyOver(top: Vector3): Vector3
	return top + UP * Tune.SKY
end

local function stepSky(id: number, spinner: TSpinner, dt: number)
	local top = placeOf(id, TOP)
	if not top then return end
	spinner.Top = top
	local sky = spinner.Sky or silkLine.New(silkLine.LengthsAt(top, Tune.SKY_LENGTHS), Tune.SKY_THICK)
	spinner.Sky = sky
	if sky then silkLine.Lay(sky, top, skyOver(top), dt) end
end

-- Hand over hand: each long hand on a thread of its own to the roof for its share of the stride.
local function stepHolds(id: number, spinner: TSpinner, dt: number)
	local track = if spinner.Speed > Tune.HANGING and isNear(spinner.Top)
		then EnemiesController.GetTrack(id, "Walk")
		else nil
	local stride = if track and track.IsPlaying and track.Length > 0 then track.TimePosition / track.Length else nil
	for hand = 1, 2 do
		local line = spinner.Holds[hand]
		local isHolding = stride ~= nil and (stride + (hand - 1) * 0.5) % 1 < Tune.HOLD_SHARE
		local grip = if isHolding then placeOf(id, GRIPS[hand]) else nil
		if not grip then
			if line then
				silkLine.Free(line)
				spinner.Holds[hand] = nil
			end
			continue
		end
		local held = line or silkLine.New(3, Tune.SKY_THICK * 0.8)
		if not held then continue end
		if not line then
			spinner.Holds[hand] = held
			silkLine.Pluck(held, 0.35)
		end
		silkLine.Lay(held, grip, skyOver(grip), dt)
	end
end

-- ============================== Its moves ==============================

local function endCradle(spinner: TSpinner)
	freeLine(spinner.Cradle)
	spinner.Cradle = nil
end

-- The silk drawn out between its short hands, tighter as they part, thrown with the threads.
local function stepCast(id: number, spinner: TSpinner, cast: number, dt: number)
	cast += dt
	spinner.Cast = cast
	if cast >= Tune.CAST then
		spinner.Cast = nil
		endCradle(spinner)
		return
	end
	if cast < Tune.GATHER or cast >= Tune.THROW then
		if cast >= Tune.THROW and spinner.Cradle then
			endCradle(spinner)
			local at = placeOf(id, HANDS[1])
			local other = placeOf(id, HANDS[2])
			if at and other then
				silkLine.Burst(at:Lerp(other, 0.5), -UP, 0.9)
				creatureFx.Shake(at - UP * 8, 0.3)
			end
		end
		return
	end
	local left, right = placeOf(id, HANDS[1]), placeOf(id, HANDS[2])
	if not left or not right or not isNear(left) then return end
	local cradle = spinner.Cradle or silkLine.New(6, Tune.THICK)
	if not cradle then return end
	if not spinner.Cradle then
		spinner.Cradle = cradle
		cradle.Sag = 0.35
		silkLine.Slacken(cradle, 0.03, 7)
		silkLine.Pluck(cradle, 0.5)
		silkLine.Pulse(cradle, 0.4, false)
	end
	silkLine.Lay(cradle, left, right, dt)
end

-- One pull of its Tend: that hand's thread snaps taut, a light runs down it, and what is on it is jerked off its feet.
local function pull(id: number, spinner: TSpinner, hand: number, size: number)
	local tie = spinner.Ties[hand]
	if not tie or not tie.HasLanded or not tie.HasPrey then return end
	local line = tie.Line
	if line then
		line.Sag = 0
		silkLine.Pluck(line, 0.55 * size)
		silkLine.Pulse(line, 0.18, false)
	end
	if spinner.Sky then silkLine.Pluck(spinner.Sky, 0.25 * size) end
	EnemiesController.Say(id, "Pull", tie.From)
	local feet = EnemiesController.GetPosition(tie.Prey)
	if feet and size >= 1 then creatureFx.Burst("Dust", 4, feet) end
end

-- Its Tend clip while it hangs with something on its hands, its Walk's own while it climbs along.
local function stepTend(id: number, spinner: TSpinner, dt: number)
	local hasTie = spinner.Ties[1] ~= nil or spinner.Ties[2] ~= nil
	local isHanging = spinner.Speed < Tune.HANGING
	local shouldTend = hasTie and isHanging and spinner.Cast == nil
	if shouldTend ~= spinner.IsTending then
		spinner.IsTending = shouldTend
		if shouldTend then
			EnemiesController.PlayClip(id, "Tend", { IsLooped = true, Fade = 0.25 })
			spinner.TendAt = 0
			spinner.Pulls = 0
		else
			EnemiesController.StopClip(id, "Tend", 0.25)
		end
	end
	if not shouldTend then return end

	spinner.TendAt += dt
	local track = EnemiesController.GetTrack(id, "Tend")
	local t = if track and track.IsPlaying and track.Length > 0 then track.TimePosition else spinner.TendAt % Tune.TEND
	-- Round again.
	if spinner.Pulls > 0 and t < Tune.PULLS[spinner.Pulls].At then spinner.Pulls = 0 end
	local due = Tune.PULLS[spinner.Pulls + 1]
	if not due or t < due.At then return end
	spinner.Pulls += 1
	pull(id, spinner, due.Hand, due.Size)
end

local function stepArrival(id: number, spinner: TSpinner, arriving: number, dt: number)
	if spinner.Hidden > 0 then
		-- Its clip has to have posed it once, or it stands in the air in its rest pose for a frame.
		spinner.Hidden -= 1
		if spinner.Hidden == 0 then EnemiesController.Hide(id, false) end
	end
	arriving += dt
	spinner.Arriving = if arriving < Tune.SPAWN then arriving else nil
	-- Never near enough to be posed: there it hangs.
	if not spinner.Arriving and spinner.Hidden ~= 0 then
		spinner.Hidden = 0
		EnemiesController.Hide(id, false)
	end
	if spinner.HasCaught or arriving < Tune.CAUGHT then return end
	spinner.HasCaught = true
	if spinner.Sky then silkLine.Pluck(spinner.Sky, 1.4) end
	silkLine.Burst(spinner.Top, UP, 0.8)
	local feet = EnemiesController.GetPosition(id)
	if feet then
		creatureFx.Burst("Dust", 8, feet)
		creatureFx.Shake(feet, 0.5)
	end
end

-- ============================== What it held, falling ==============================

local function quadIn(t: number): number
	return t * t
end

-- A dropped monster's frame `t` seconds into its fall: it sways as the threads go, falls flat on its face about its own
-- middle, bounces, lies there and pushes itself up again at the end. nil once it is up.
local function fallFrame(drop: TFallen, t: number): CFrame?
	if t < 0 then return drop.At end
	if t >= drop.Seconds then return nil end
	local down: number
	local landsAt = Tune.SWAY + Tune.FALL
	if t < Tune.SWAY then
		down = -6 * math.sin(t / Tune.SWAY * math.pi)
	elseif t < landsAt then
		down = 88 * quadIn((t - Tune.SWAY) / Tune.FALL)
	elseif t < landsAt + Tune.BOUNCE then
		down = 88 - Tune.BOUNCE_DEG * math.sin((t - landsAt) / Tune.BOUNCE * math.pi)
	else
		local up = math.clamp((t - (drop.Seconds - Tune.RISE)) / Tune.RISE, 0, 1)
		down = 88 * (1 - up * up * (3 - 2 * up))
	end
	local angle = math.rad(down)
	local lying = math.sin(math.max(angle, 0))
	-- About its middle: the feet go back as the head goes down, and it lies half its depth over the floor.
	return drop.At
		* CFrame.new(0, Tune.LIE * lying, -2.4 * lying)
		* CFrame.Angles(angle, 0, math.rad(drop.Lean) * lying)
end

local function fall(prey: number, seconds: number, delay: number)
	local at = EnemiesController.GetCFrame(prey)
	if not at then return end
	local drop: TFallen = {
		At = at,
		StartAt = clock + delay,
		Seconds = seconds - delay,
		HasLanded = false,
		Lean = if prey % 2 == 0 then 7 else -7,
	}
	fallen[prey] = drop
	EnemiesController.Drive(prey, function()
		if fallen[prey] ~= drop then return nil end
		-- Where the server has it, whatever has pushed it since.
		local feet = EnemiesController.GetPosition(prey)
		if feet then drop.At = drop.At.Rotation + drop.At.Position:Lerp(feet, 0.2) end
		return fallFrame(drop, clock - drop.StartAt)
	end)
end

local function stepFallen()
	for prey, drop in fallen do
		local t = clock - drop.StartAt
		if t >= drop.Seconds or not EnemiesController.GetPosition(prey) then
			fallen[prey] = nil
			continue
		end
		if drop.HasLanded or t < Tune.SWAY + Tune.FALL then continue end
		drop.HasLanded = true
		local at = drop.At.Position
		local head = (drop.At * CFrame.new(0, 0, 2.6)).Position
		creatureFx.Burst("Dust", 10, at)
		creatureFx.Burst("Gravel", 6, head)
		creatureFx.Ring("RingRock", 1, at, 0.45)
		creatureFx.Shake(at, Tune.FALL_SHAKE)
		mummyFx.Daze(head + UP * 1.6, math.max(drop.Seconds - t - Tune.RISE, 0.1))
	end
end

-- ============================== The contract ==============================

function WebSpinner.Added(id: number, _: TData.TEnemy, at: Vector3, _: number, isArriving: boolean)
	local top = at + TOP.Rest
	spinners[id] = {
		Sky = nil,
		Holds = {},
		Cradle = nil,
		Ties = {},
		Arriving = if isArriving then 0 else nil,
		Hidden = 0,
		HasCaught = false,
		Cast = nil,
		IsTending = false,
		TendAt = 0,
		Pulls = 0,
		Last = nil,
		Speed = 0,
		Top = top,
		IsOff = false,
		Owed = 0,
	}
	if isArriving then
		spinners[id].Hidden = -1
		EnemiesController.Hide(id, true)
		SoundsCore.PlayWorldNamed(SOUNDS, "Drop", top)
	end
end

function WebSpinner.Posed(id: number)
	local spinner = spinners[id]
	if not spinner then return end
	local arriving = spinner.Arriving
	if arriving then
		local track = EnemiesController.PlayClip(id, "Spawn", { Fade = 0 })
		if track and arriving > 0 and arriving < track.Length then track.TimePosition = arriving end
		if spinner.Hidden < 0 then spinner.Hidden = Tune.HIDDEN_FRAMES end
	end
	-- Its Tend again, if it was at it.
	spinner.IsTending = false
end

function WebSpinner.AttackStarted(id: number, _: number, attack: TData.TEnemyAttack)
	local spinner = spinners[id]
	if spinner and attack.Kind == "Own" then spinner.Cast = 0 end
end

function WebSpinner.Acted(id: number, act: number, _: Vector3, _: Vector3, seconds: number, other: number)
	if act == ECreatureActs.TieFall then
		-- The second drops a beat after the first.
		local isSecond = false
		for prey, drop in fallen do
			if prey ~= other and clock - drop.StartAt < 0.05 then isSecond = true end
		end
		fall(other, seconds, if isSecond then Tune.STAGGER else 0)
		return
	end

	local spinner = spinners[id]
	if not spinner then return end
	if act == ECreatureActs.TieLeft or act == ECreatureActs.TieRight then
		tieOf(id, spinner, if act == ECreatureActs.TieLeft then 1 else 2, other, seconds)
	elseif act == ECreatureActs.TieSnap then
		for hand = 1, 2 do
			local tie = spinner.Ties[hand]
			if not tie or tie.Prey ~= other then continue end
			EnemiesController.Say(id, "ThreadSnap", tie.From)
			snapTie(id, spinner, tie, 0.5, true, 0.8)
		end
	end
end

-- A blow on it: its thread shivers.
function WebSpinner.Hurt(id: number): boolean
	local spinner = spinners[id]
	if spinner and spinner.Sky then silkLine.Pluck(spinner.Sky, 0.5) end
	return false
end

function WebSpinner.Removed(id: number, at: Vector3?, isKilled: boolean)
	local spinner = spinners[id]
	if not spinner then return end
	spinners[id] = nil
	EnemiesController.Hide(id, false)
	endCradle(spinner)
	for hand = 1, 2 do
		freeLine(spinner.Holds[hand])
	end

	local isSeen = isKilled and at ~= nil
	local sky = spinner.Sky
	if sky and isSeen and not spinner.IsOff then
		-- Cracked just over it: the long end leaps back into the dark, the short one falls with it.
		local top = spinner.Top
		local anchor = skyOver(top)
		silkLine.Cut(sky, 0.2, nil, function()
			return anchor
		end, top.Y - 15)
		silkLine.Burst(top, UP, 1.3)
	else
		freeLine(sky)
	end

	local isFirst = true
	for _, tie in table.clone(spinner.Ties) do
		if not isSeen or not tie.HasLanded or not tie.HasPrey then
			freeTie(tie)
			continue
		end
		SoundsCore.PlayWorldNamed(SOUNDS, "ThreadSnap", tie.From)
		snapTie(id, spinner, tie, if isFirst then 0.75 else 0.9, false, 1.2)
		isFirst = false
	end
	if not at or not isSeen then return end
	-- What it wound in its ribs goes out in one burst of silk, and it comes down among them (its Death clip's landing).
	local heart = spinner.Top - UP * Tune.HEART_DOWN
	creatureFx.Burst("Core", 1, heart, nil, "Silk")
	creatureFx.Burst("Glow", 1, heart, nil, "Silk")
	creatureFx.Burst("Bars", 12, heart, nil, "Silk")
	creatureFx.Burst("Pixels", 18, heart, nil, "Silk")
	creatureFx.Shake(at, Tune.DEATH_SHAKE)
	creatureFx.Later(0.09, function()
		creatureFx.Burst("Embers", 12, heart, nil, "Silk")
	end)
	creatureFx.Later(Tune.LANDS, function()
		creatureFx.Burst("Dust", 10, at)
		creatureFx.Burst("Bone", 8, at + UP)
		creatureFx.Ring("RingRock", 1, at, 0.7)
	end)
end

-- A blow on a puppet: the threads take most of it, and show it.
targetHits.Damaged:Connect(function(prey: number)
	for _, spinner in spinners do
		for _, tie in spinner.Ties do
			if tie.Prey ~= prey or not tie.HasLanded or not tie.Line then continue end
			silkLine.Pluck(tie.Line, 0.6)
			silkLine.Pulse(tie.Line, 0.16, true)
			silkLine.Burst(tie.Knot, nil, 0.25)
		end
	end
end)

WebSpinner.Warm = silkLine.WarmFight

function WebSpinner.Step(dt: number, now: number)
	clock = now
	table.clear(frameBones)
	silkLine.Step(dt)
	steps += 1
	local frameDt = dt
	for id, spinner in spinners do
		-- Far off and only hanging or climbing there, its threads are laid one frame in two: a frame behind a body going a
		-- few studs a second, they are a tenth of a stud off it, from over NEAR studs away.
		dt = frameDt + spinner.Owed
		if (id + steps) % 2 ~= 0 and not spinner.Arriving and not spinner.Cast and not isNear(spinner.Top) then
			spinner.Owed = dt
			continue
		end
		spinner.Owed = 0
		local arriving = spinner.Arriving
		if arriving then stepArrival(id, spinner, arriving, dt) end
		local at = EnemiesController.GetPosition(id)
		if at and dt > 0 then
			local last = spinner.Last or at
			spinner.Last = last:Lerp(at, 1 - math.exp(-dt * 6))
			-- How far it trails behind says how fast it goes, whatever the packets' beat.
			spinner.Speed = (at - last).Magnitude * 6
		end
		local isOff = at ~= nil and viewEdges.IsLineOff(at, at + UP * (Tune.SKY + TOP.Rest.Y), Tune.REACH)
		spinner.IsOff = isOff
		if isOff and at then
			spinner.Top = at + TOP.Rest
		else
			stepSky(id, spinner, dt)
			stepHolds(id, spinner, dt)
		end
		if spinner.Cast then stepCast(id, spinner, spinner.Cast, dt) end
		for hand = 1, 2 do
			local tie = spinner.Ties[hand]
			if tie then stepTie(id, spinner, tie, dt) end
		end
		stepTend(id, spinner, dt)
	end
	stepFallen()
end

return WebSpinner
