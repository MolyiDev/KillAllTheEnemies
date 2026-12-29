-- The Bent Miner's silk line as this client draws it: silk gathering in its mouth as it gags, the line flown down its
-- warning, wound round whoever it catches and taut on every heave of its Reel clip, snapped or let go. The line leaves
-- the mouth as posed this frame. The body it holds is moved by its own client, here: a heave at a time, on top of
-- whatever run its player makes against it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local DeepController = require(script.Parent.Parent.Parent.DeepController)
local EnemiesController = require(script.Parent.Parent.Parent.EnemiesController)
local characterFrame = require(script.Parent.Parent.Parent.Parent.Utils.characterFrame)
local creatureFx = require(script.Parent.Parent.Parent.Parent.Utils.creatureFx)
local silkLine = require(script.Parent.Parent.Parent.Parent.Utils.silkLine)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local motorParts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.motorParts)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local coreTide = require(ReplicatedStorage.Shared.Utils.coreTide)
local Types = require(script.Parent.Parent.Types)
local ECreatureActs = require(ReplicatedStorage.Types.Enums.ECreatureActs)
local TData = require(ReplicatedStorage.Types.TData)

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local SOUNDS = "Enemies.BentMiner"

local Tune = table.freeze({
	-- Its mouth on its Body bone (clips/BentMiner.json, places.Silk), and over its feet with no posed rig.
	MOUTH = Vector3.new(0.625, 0.25, 0.75),
	MOUTH_UP = 3,
	-- Its Silk clip: the two gags, when silk begins to gather behind its fangs, and the spit.
	GAGS = table.freeze({ 0.22, 0.44 }),
	GATHER = 0.5,
	SPIT = 0.8,
	-- The line: its lengths near, how thick, how wide it coils in flight, and what hangs of a miss before it is sucked back.
	LENGTHS = 14,
	THICK = 0.11,
	COIL = 1.1,
	MISS_HOLD = 0.16,
	-- The bead at its tip and in its mouth, and the lace round whoever it holds.
	BEAD = 0.95,
	LACE_HALF = Vector3.new(1.08, 0, 0.6),
	LACE_LOW = -0.75,
	LACE_HIGH = 0.7,
	LACE_TURNS = 3,
	LACE_THICK = 0.075,
	LACE_SECONDS = 0.16,
	-- An eye this near its own body's middle is in its head.
	FIRST_PERSON = 2.6,
	-- A heave (seconds into its Reel clip): the body is hauled from HAUL_FROM to HAUL_TO, fastest at
	-- the start; it goes slack as the miner lunges for more line, and is bitten on.
	HAUL_FROM = 0.03,
	HAUL_TO = 0.3,
	HAUL = 4.6,
	SLACK_FROM = 0.42,
	SLACK = 0.07,
	BITE = 0.8,
	-- What of a run straight away from it the line takes off, and how near whoever is hauled is left alone.
	WEIGHT = 0.45,
	NEAR = 4.2,
	-- A wall this near ahead of whoever is hauled stops the haul.
	-- And this far inside a platform's edge.
	EDGE = 1.5,
	WALL = 1.7,
	-- Nobody told of it for this long: the server's word is lost or late, let it go.
	SILENT = 1.6,
	-- The cause of a snap that is its death (the server kind's).
	DEATH = 1,
	-- Where the line breaks: a share of the way out from its mouth.
	BREAK = 0.35,
})

-- One miner's line. Stage: "Gag" (its wind-up), "Fly", "Miss" (down on the floor), "Held".
type TSilk = {
	Stage: "Gag" | "Fly" | "Miss" | "Held",
	Line: silkLine.TLine?,
	Bead: motorParts.TMover?,
	Lace: silkLine.TLace?,
	-- The character it flies to or holds (0: none), and the point it comes down on.
	Target: number,
	To: Vector3,
	-- Seconds into its stage and into its heave, the flight's length, and how much of the haul was laid on its body.
	Age: number,
	Heave: number,
	Flight: number,
	Hauled: number,
	HasSlackened: boolean,
	HasBitten: boolean,
	HeldAge: number,
	-- Where its mouth and its hold were last.
	Mouth: Vector3,
	Hold: Vector3,
	IsSelf: boolean,
}

local silks: { [number]: TSilk } = {}

local BentMiner: Types.TCreatureKind = {}

local function mouthOf(id: number): Vector3?
	local bone = EnemiesController.BoneOf(id, "Body")
	if bone then return bone * Tune.MOUTH end
	local at = EnemiesController.GetPosition(id)
	return if at then at + UP * Tune.MOUTH_UP else nil
end

-- Where the line ties on a body whose root is `frame`, on its side toward `from`.
local function holdOf(frame: CFrame, from: Vector3): Vector3
	local way = frame:VectorToObjectSpace(from - frame.Position) * FLAT
	if way.Magnitude < 1e-3 then return frame.Position end
	local unit = way.Unit
	local half = Tune.LACE_HALF
	local out = math.min(
		if math.abs(unit.X) > 1e-3 then half.X / math.abs(unit.X) else math.huge,
		if math.abs(unit.Z) > 1e-3 then half.Z / math.abs(unit.Z) else math.huge
	)
	return frame * (unit * out)
end

local function floorUnder(at: Vector3): number
	local _, floor = creatureFx.FloorAt(at)
	return if floor then floor.Y else at.Y - 3
end

local function freeParts(silk: TSilk)
	if silk.Line then silkLine.Free(silk.Line) end
	if silk.Bead then silkLine.FreeBead(silk.Bead) end
	if silk.Lace then silkLine.FreeLace(silk.Lace) end
	silk.Line, silk.Bead, silk.Lace = nil, nil, nil
end

local function forget(id: number, silk: TSilk)
	freeParts(silk)
	silks[id] = nil
	if silk.IsSelf then EnemiesController.SetGlow(id, nil) end
end

-- The line broken at `share` of its way from the mouth, both ends whipping back to what they hang from.
local function cut(id: number, silk: TSilk, share: number, hasMouth: boolean): Vector3?
	local line = silk.Line
	if not line then return nil end
	silk.Line = nil
	local target = silk.Target
	local isHeld = silk.Stage == "Held"
	-- Where it is tied on them, in their own frame.
	local held = characterFrame.RootOf(target)
	local tied = if held then held.CFrame:PointToObjectSpace(silk.Hold) else Vector3.zero
	return silkLine.Cut(
		line,
		share,
		if hasMouth
			then function()
				return mouthOf(id)
			end
			else nil,
		if isHeld
			then function()
				local root = characterFrame.RootOf(target)
				return if root then root.CFrame * tied else nil
			end
			else nil,
		floorUnder(silk.Hold)
	)
end

local function newSilk(id: number, stage: any, mouth: Vector3): TSilk
	local old = silks[id]
	if old then forget(id, old) end
	local silk: TSilk = {
		Stage = stage,
		Line = nil,
		Bead = nil,
		Lace = nil,
		Target = 0,
		To = mouth,
		Age = 0,
		Heave = 0,
		Flight = 0.14,
		Hauled = 0,
		HasSlackened = false,
		HasBitten = false,
		HeldAge = 0,
		Mouth = mouth,
		Hold = mouth,
		IsSelf = false,
	}
	silks[id] = silk
	return silk
end

-- Its gags: each brings silk up out of its mouth, then it gathers behind its fangs (stepGag).
function BentMiner.AttackStarted(id: number, _: number, attack: TData.TEnemyAttack)
	if attack.Kind ~= "Own" then return end
	local mouth = mouthOf(id)
	if not mouth then return end
	local silk = newSilk(id, "Gag", mouth)
	for _, at in Tune.GAGS do
		creatureFx.Later(at, function()
			if silks[id] ~= silk or silk.Stage ~= "Gag" then return end
			silkLine.Burst(silk.Mouth, nil, 0.3)
			local feet = EnemiesController.GetPosition(id)
			if feet then creatureFx.Burst("Dust", 3, feet) end
		end)
	end
end

local function spit(id: number, to: Vector3, seconds: number, target: number)
	-- As last drawn: between frames its clip may have the rig's root at its own origin.
	local gagging = silks[id]
	local mouth = if gagging then gagging.Mouth else mouthOf(id)
	if not mouth then return end
	local silk = newSilk(id, "Fly", mouth)
	silk.Target = target
	silk.Flight = math.max(seconds, 0.05)
	silk.To = Vector3.new(to.X, floorUnder(to + UP * 2) + 0.15, to.Z)
	silk.Line = silkLine.New(silkLine.LengthsAt(mouth, Tune.LENGTHS), Tune.THICK)
	silk.Bead = silkLine.NewBead()
	silkLine.Burst(mouth, silk.To - mouth, 0.7)
	local feet = EnemiesController.GetPosition(id)
	if feet then
		creatureFx.Burst("Dust", 6, feet, feet - to + UP * 4)
		creatureFx.Shake(feet, 0.35)
	end
end

-- The line has them: it whips taut, winds round them, and this client's own player sees who holds them.
local function catch(id: number, silk: TSilk, target: number)
	silk.Stage = "Held"
	silk.Target = target
	silk.Age = 0
	silk.IsSelf = characterFrame.IsSelf(target)
	if silk.Bead then silkLine.FreeBead(silk.Bead) end
	silk.Bead = nil
	silk.Lace = silkLine.NewLace(Tune.LACE_HALF, Tune.LACE_LOW, Tune.LACE_HIGH, Tune.LACE_TURNS)
	EnemiesController.PlayClip(id, "Reel", { IsLooped = true, Fade = 0.1 })
	if silk.IsSelf then EnemiesController.SetGlow(id, creatureFx.COLORS.RED) end
end

local function heave(id: number, at: Vector3, number: number, target: number)
	local silk = silks[id]
	local isFirst = number == 0
	if not silk or silk.Stage ~= "Held" then
		-- Come into view of it, or its spit never shown here.
		local mouth = mouthOf(id) or at + UP * Tune.MOUTH_UP
		local isFlown = silk ~= nil and silk.Line ~= nil
		if not silk or not isFlown then silk = newSilk(id, "Held", mouth) end
		local held = silk :: TSilk
		if not held.Line then held.Line = silkLine.New(silkLine.LengthsAt(mouth, Tune.LENGTHS), Tune.THICK) end
		catch(id, held, target)
	end
	local held = silks[id]
	held.Heave = 0
	held.HeldAge = 0
	held.Hauled = 0
	held.HasSlackened = false
	held.HasBitten = false
	-- The clip runs on this client's own frames: put back on the server's beat when it has drifted.
	local track = EnemiesController.GetTrack(id, "Reel")
	if track and track.Length > 0 and not isFirst then
		local off = track.TimePosition
		if off > 0.12 and off < track.Length - 0.12 then track.TimePosition = 0 end
	end

	local root = characterFrame.RootOf(target)
	local line = held.Line
	if line then
		silkLine.Slacken(line, 0, 60)
		silkLine.Pluck(line, if isFirst then 1.5 else 0.7)
		silkLine.Pulse(line, 0.2, true)
	end
	EnemiesController.Say(id, "Reel", held.Mouth)
	if not root then return end

	local chest = root.Position
	local toMouth = (held.Mouth - chest) * FLAT
	if isFirst then
		SoundsCore.PlayWorldNamed(SOUNDS, "Caught", chest)
		silkLine.Burst(holdOf(root.CFrame, held.Mouth), -toMouth, 1)
	end
	-- Their heels dug in: the floor ploughed up ahead of them.
	local feet = chest - UP * 2.9
	creatureFx.Burst("Dust", if isFirst then 9 else 6, feet, toMouth * 0.05 + UP)
	creatureFx.Burst("Gravel", if isFirst then 7 else 5, feet, if toMouth.Magnitude > 1 then toMouth.Unit + UP else UP)
	if held.IsSelf then creatureFx.Shake(chest, if isFirst then 1.5 else 0.8) end
end

-- Snapped: the reward. The line cracks where it was shot, both ends whip back, and it goes over backwards.
local function snap(id: number, cause: number, target: number)
	local silk = silks[id]
	local isDeath = cause == Tune.DEATH
	if not isDeath then
		EnemiesController.StopClip(id, "Reel", 0.05)
		EnemiesController.StopClip(id, "Silk", 0.05)
		EnemiesController.PlayClip(id, "Snapped", { Fade = 0.05 })
	end
	if not silk then return end
	local mouth, hold = silk.Mouth, silk.Hold
	SoundsCore.PlayWorldNamed(SOUNDS, "Snap", mouth)
	if silk.Stage == "Gag" then
		-- What it had gathered, choked out.
		silkLine.Burst(mouth, nil, 0.8)
		forget(id, silk)
		return
	end

	local along = hold - mouth
	local broke = cut(id, silk, Tune.BREAK, not isDeath)
	if broke then
		silkLine.Burst(broke, along, 1.3)
		creatureFx.Later(0.03, function()
			silkLine.Burst(broke, -along, 0.7)
		end)
	end
	if target ~= 0 then
		-- The lace bursts off them.
		creatureFx.Later(0.05, function()
			local root = characterFrame.RootOf(target)
			if root then silkLine.Burst(root.Position, nil, 1) end
		end)
	end
	if silk.IsSelf then
		fovPunch.Punch(5, 0.3)
		creatureFx.Shake(hold, 1.1)
	end
	local feet = EnemiesController.GetPosition(id)
	if feet then
		for _, after in { 0.16, 0.4 } do
			creatureFx.Later(after, function()
				local now = EnemiesController.GetPosition(id)
				if now then creatureFx.Burst("Dust", 6, now) end
			end)
		end
	end
	forget(id, silk)
end

-- It let go by itself: bitten through at its mouth, the line falls off whoever it held.
local function drop(id: number)
	local silk = silks[id]
	EnemiesController.StopClip(id, "Reel", 0.12)
	if not silk then return end
	local target = silk.Target
	cut(id, silk, 0, false)
	silkLine.Burst(silk.Mouth, nil, 0.4)
	creatureFx.Later(0.05, function()
		local root = characterFrame.RootOf(target)
		if root then silkLine.Burst(root.Position, nil, 0.5) end
	end)
	forget(id, silk)
end

function BentMiner.Acted(id: number, act: number, at: Vector3, to: Vector3, seconds: number, other: number)
	if act == ECreatureActs.SilkSpit then
		spit(id, to, seconds, other)
	elseif act == ECreatureActs.SilkHeave then
		heave(id, at, seconds, other)
	elseif act == ECreatureActs.SilkSnap then
		snap(id, seconds, other)
	elseif act == ECreatureActs.SilkDrop then
		drop(id)
	end
end

function BentMiner.Removed(id: number)
	local silk = silks[id]
	if silk then forget(id, silk) end
end

function BentMiner.Posed(id: number)
	local silk = silks[id]
	if silk and silk.Stage == "Held" then EnemiesController.PlayClip(id, "Reel", { IsLooped = true, Fade = 0.1 }) end
end

-- Silk swelling behind its fangs, shaking harder as the spit nears.
local function stepGag(silk: TSilk)
	local share = math.clamp((silk.Age - Tune.GATHER) / (Tune.SPIT - Tune.GATHER), 0, 1)
	if share <= 0 then return end
	local bead = silk.Bead or silkLine.NewBead()
	silk.Bead = bead
	if not bead then return end
	local throb = 1 + 0.18 * math.sin(silk.Age * 70) * share
	silkLine.PlaceBead(bead, silk.Mouth, Vector3.one * (Tune.BEAD * share * share * throb))
end

local function stepFly(silk: TSilk, dt: number)
	local share = math.min(silk.Age / silk.Flight, 1)
	local root = if silk.Target ~= 0 then characterFrame.RootOf(silk.Target) else nil
	local to = if root then holdOf(root.CFrame, silk.Mouth) else silk.To
	local tip = silk.Mouth:Lerp(to, share)
	silk.Hold = tip
	if silk.Line then silkLine.Fly(silk.Line, silk.Mouth, tip, Tune.COIL * math.min(share * 2, 1), dt) end
	if silk.Bead then silkLine.PlaceBead(silk.Bead, tip, Vector3.new(0.7, 0.7, 1.7) * Tune.BEAD, to - silk.Mouth) end
	if share < 1 then return end
	-- The server's word of a catch comes with the landing or a moment after it.
	if root and silk.Age < silk.Flight + 0.12 then return end
	silk.Stage = "Miss"
	silk.Age = 0
	silk.Hold = silk.To
	silkLine.Burst(silk.To, silk.To - silk.Mouth, 0.6)
	creatureFx.Burst("Dust", 5, silk.To)
end

-- Down on the floor with nobody in it: it lies a moment, then is let go and sucked back.
local function stepMiss(id: number, silk: TSilk, dt: number)
	local line = silk.Line
	if line then
		silkLine.Slacken(line, 0.03, 10)
		silkLine.Lay(line, silk.Mouth, silk.To, dt)
	end
	if silk.Bead then silkLine.PlaceBead(silk.Bead, silk.To, Vector3.new(1.5, 0.35, 1.5) * Tune.BEAD) end
	if silk.Age < Tune.MISS_HOLD then return end
	cut(id, silk, 1, true)
	forget(id, silk)
end

-- What this frame of a heave moves this client's own body by, toward the mouth: the haul, and its weight on a run away.
local function haul(silk: TSilk, root: BasePart, dt: number)
	local way = (silk.Mouth - root.Position) * FLAT
	local distance = way.Magnitude
	if distance <= Tune.NEAR or dt <= 0 then return end
	local unit = way / distance
	local out = -root.AssemblyLinearVelocity:Dot(unit)
	local move = if out > 0 then out * Tune.WEIGHT * dt else 0
	local share = math.clamp((silk.Heave - Tune.HAUL_FROM) / (Tune.HAUL_TO - Tune.HAUL_FROM), 0, 1)
	local hauled = Tune.HAUL * (1 - (1 - share) * (1 - share))
	move += hauled - silk.Hauled
	silk.Hauled = hauled
	if move <= 1e-4 or root.Anchored then return end
	local _, room = sightCast(root.Position, unit * (Tune.WALL + move))
	move = math.min(move, room - Tune.WALL, distance - Tune.NEAR)
	-- With a giant's tide up it is lava past the platform's edge: never over it.
	local platforms = DeepController.Platforms()
	if platforms then
		local to = root.Position + unit * move
		if not coreTide.SlabAt(platforms, to.X, to.Z, -Tune.EDGE) then return end
	end
	if move > 0 then
		root.CFrame += unit * move
	end
end

local function stepHeld(id: number, silk: TSilk, dt: number)
	silk.Heave += dt
	silk.HeldAge += dt
	local root = characterFrame.RootOf(silk.Target)
	if not root or silk.HeldAge > Tune.SILENT then
		drop(id)
		return
	end

	if silk.IsSelf then haul(silk, root, dt) end
	local line = silk.Line
	if line then
		if not silk.HasSlackened and silk.Heave >= Tune.SLACK_FROM then
			silk.HasSlackened = true
			silkLine.Slacken(line, Tune.SLACK, 7)
		end
		if not silk.HasBitten and silk.Heave >= Tune.BITE then
			silk.HasBitten = true
			silkLine.Slacken(line, 0.015, 22)
			silkLine.Pluck(line, 0.35)
		end
	end

	local frame = root.CFrame
	silk.Hold = holdOf(frame, silk.Mouth)
	if line then silkLine.Lay(line, silk.Mouth, silk.Hold, dt) end
	if silk.Lace then
		-- Drawn tighter and brighter as the line takes their weight.
		local tight = math.clamp(1 - silk.Heave / 0.35, 0, 1)
		local thick = Tune.LACE_THICK * (1 + 0.5 * tight)
		-- In first person it would hang in the air before a body that is not drawn.
		local camera = Workspace.CurrentCamera
		local eye = if silk.IsSelf and camera then camera.CFrame.Position - frame.Position else nil
		if eye and eye.Magnitude < Tune.FIRST_PERSON then thick = 0 end
		silkLine.Wind(silk.Lace, frame, silk.Age / Tune.LACE_SECONDS, thick)
	end
end

BentMiner.Warm = silkLine.WarmFight

function BentMiner.Step(dt: number)
	silkLine.Step(dt)
	for id, silk in silks do
		local mouth = mouthOf(id)
		if mouth then silk.Mouth = mouth end
		silk.Age += dt
		local stage = silk.Stage
		if stage == "Gag" then
			stepGag(silk)
			-- Its spit never came: put off its wind-up by an event's throw.
			if silk.Age > Tune.SPIT + 0.5 then forget(id, silk) end
		elseif stage == "Fly" then
			stepFly(silk, dt)
		elseif stage == "Miss" then
			stepMiss(id, silk, dt)
		else
			stepHeld(id, silk, dt)
		end
	end
end

return BentMiner
