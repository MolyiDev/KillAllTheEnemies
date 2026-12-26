-- The Pterodactyl as this client draws it: its fall carried along the server's own arc between two packets, its pick held
-- in the floor through its stun, the clips after its dive (nothing else plays them), its climb away and its two deaths.
-- Up to 45 fly at once: one that only flies costs nothing a frame. What each beat throws is pteroFx's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EnemiesController = require(script.Parent.Parent.Parent.EnemiesController)
local creatureFx = require(script.Parent.Parent.Parent.Parent.Utils.creatureFx)
local pteroFx = require(script.Parent.Parent.Parent.Parent.Utils.pteroFx)
local Types = require(script.Parent.Parent.Types)
local pteroTune = require(ReplicatedStorage.Shared.Utils.pteroTune)
local setAimPieces = require(ReplicatedStorage.Shared.Utils.setAimPieces)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local EnemyWorldRef = require(ReplicatedStorage.GlobalShared.ECS.References.EnemyWorldRef)
local TData = require(ReplicatedStorage.Types.TData)

local FLAT = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis

local Tune = table.freeze({
	-- Its pick's point off its Head bone, its wings' ends off theirs (clips/Pterodactyl.json, `places`).
	PICK = Vector3.new(0, -1.4375, 5.0625),
	TIPS = table.freeze({
		table.freeze({ Bone = "TipL", Offset = Vector3.new(1.6875, -0.875, -2.3125) }),
		table.freeze({ Bone = "TipR", Offset = Vector3.new(-1.6875, -0.875, -2.3125) }),
	}),
	-- Seconds into its Dive: the back-beat, its light gathered into the pick from and to, and the glint.
	BACK_BEAT = 0.2,
	GATHER_FROM = 0.22,
	GLINT = 0.6,
	-- It turns onto its way in this long as it tips over.
	TURN_SECONDS = 0.14,
	-- Its wings' slaps on the floor after the first, seconds into its Stun, and how hard each is.
	SLAPS = table.freeze({
		table.freeze({ pteroTune.SLAP, 1 }),
		table.freeze({ 0.985, 0.6 }),
		table.freeze({ 1.28, 0.75 }),
		table.freeze({ 1.42, 0.9 }),
	}),
	-- How hard each beat of its climb presses the floor.
	CLIMB_BEATS = table.freeze({ 1, 0.8, 0.65 }),
	CRUMBS_EVERY = 0.06,
	CRUMBS_SECONDS = 0.55,
	-- Told this far (across the floor, or over it once it is stuck) off where it is drawn, its dive is over for this client
	-- too: thrown, carried off or let go of it. Its packets run a little behind.
	LOST = 12,
	LOST_UP = 4,
	LOST_GRACE = 0.4,
	-- Still told this high as it should land: it was held or thrown out of its fall, and nothing lands.
	LOST_HIGH = 7.5,
	NEAR = 95,
	-- Its Spawn's beats that are its own (riseBeats throws the sand of the rest).
	BURSTS_OUT = 0.7,
	UNFOLDS = 0.9,
	SPAWN_BEATS = table.freeze({ 1.12, 1.46 }),
	-- Its middle over its feet, flying.
	MIDDLE = 3.8,
	-- And hanging from its beak: behind the point and over it.
	HANGS_BACK = 2.2,
	HANGS_UP = 4,
	WOUND_EVERY = 0.07,
	-- A dead one is watched this long for its landings, on the floor once its feet's frame is under this height.
	CORPSE_SECONDS = 2.2,
	CORPSE_LOW = 0.4,
	-- Further off than this its rig has been put away: nothing of it lands.
	CORPSE_GONE = 70,
	SKID_SECONDS = 0.34,
	SKID_EVERY = 0.07,
	-- Its deaths' later landings: the wing after its back, and its keel and its wing when it hung from its beak.
	WING_AFTER = 0.51,
	STUCK_LANDS = table.freeze({ table.freeze({ 0.92, 0.9 }), table.freeze({ 1.06, 0.55 }) }),
})

type TDive = {
	StartAt: number,
	LeaveAt: number,
	LandAt: number,
	LooseAt: number,
	RiseAt: number,
	To: Vector3,
	-- Where it was drawn as it tipped over, and the way it was facing.
	From: CFrame?,
	Way: Vector3,
	At: Vector3,
	Facing: CFrame,
	Fall: pteroFx.TPteroFall?,
	Broken: pteroFx.TPteroBreak?,
	HasBeaten: boolean,
	HasGlinted: boolean,
	-- How many of its slaps, its tugs and its climb's beats are behind it.
	Slap: number,
	Tug: number,
	Wingbeat: number,
	HasLanded: boolean,
	IsLoose: boolean,
	HasRisen: boolean,
	CrumbsAt: number,
	WoundAt: number,
}
type TArrival = { StartAt: number, At: Vector3, Beat: number }
type TCorpse = {
	Body: Bone,
	Root: Bone,
	DiedAt: number,
	From: Vector3,
	SkidAt: number,
	FloorY: number,
	LandedAt: number?,
	Way: Vector3,
	Stuck: boolean,
	Beat: number,
}

local attacks: { [number]: TData.TEnemyAttack } = {}
local dives: { [number]: TDive } = {}
local arrivals: { [number]: TArrival } = {}
local corpses: { TCorpse } = {}
local tipSpots: { Vector3 } = {}
local clock = 0

local function setPieces(id: number, isStuck: boolean)
	local entity = EnemyWorldRef:Search(id)
	if entity then setAimPieces(entity, if isStuck then pteroTune.STUCK else nil) end
end

local function isStuck(dive: TDive?): boolean
	return dive ~= nil and dive.HasLanded and not dive.IsLoose
end

local function pickOf(id: number): Vector3?
	local head = EnemiesController.BoneOf(id, "Head")
	return if head then head:PointToWorldSpace(Tune.PICK) else nil
end

-- Its wings' ends into tipSpots; false while it is not posed.
local function readTips(id: number): boolean
	for i, tip in Tune.TIPS do
		local bone = EnemiesController.BoneOf(id, tip.Bone)
		if not bone then return false end
		tipSpots[i] = bone:PointToWorldSpace(tip.Offset)
	end
	return true
end

local function middleOf(id: number, feet: Vector3): Vector3
	local body = EnemiesController.BoneOf(id, "Body")
	return if body then body.Position else feet + UP * Tune.MIDDLE
end

-- Its dive forgotten: what it wore let go, the floor it broke left to sink.
local function endDive(id: number)
	local dive = dives[id]
	if not dive then return end
	dives[id] = nil
	if dive.Fall then pteroFx.FreeFall(dive.Fall) end
	if dive.Broken then pteroFx.Shut(dive.Broken, 0.2) end
	if isStuck(dive) then setPieces(id, false) end
end

-- Between packets a fall of half a second is five steps, and the last of them is late: drawn on its arc instead, and its
-- point held where it went in until it is up again.
local function drive(id: number, dive: TDive)
	EnemiesController.Drive(id, function(): CFrame?
		if dives[id] ~= dive or dive.HasRisen then return nil end
		return dive.Facing + dive.At
	end)
end

local function tipOver(id: number, dive: TDive)
	local from = EnemiesController.GetCFrame(id)
	local at = if from then from.Position else EnemiesController.GetPosition(id)
	if not at then return end
	local flat = (dive.To - at) * FLAT
	local way = if flat.Magnitude > 0.5 then flat.Unit elseif from then from.ZVector else Vector3.zAxis
	dive.From = if from then from else CFrame.new(at)
	dive.Way = way
	dive.At = at
	dive.Facing = (dive.From :: CFrame).Rotation
	drive(id, dive)
	if dive.Fall then pteroFx.Drop(dive.Fall) end
end

-- Its feet and its facing this frame of its fall.
local function fallOn(dive: TDive, from: CFrame)
	local share = math.clamp((clock - dive.LeaveAt) / math.max(dive.LandAt - dive.LeaveAt, 1e-3), 0, 1)
	local flat = from.Position:Lerp(dive.To, share)
	-- Quicker and quicker, as the server has it.
	local high = (from.Position.Y - dive.To.Y) * (1 - share * share)
	dive.At = Vector3.new(flat.X, dive.To.Y + high, flat.Z)
	local turned = math.clamp((clock - dive.LeaveAt) / Tune.TURN_SECONDS, 0, 1)
	local faced = CFrame.Angles(0, math.atan2(dive.Way.X, dive.Way.Z), 0)
	dive.Facing = from.Rotation:Lerp(faced, turned * turned * (3 - 2 * turned))
end

local function land(id: number, dive: TDive)
	dive.HasLanded = true
	dive.At = dive.To
	dive.Facing = CFrame.Angles(0, math.atan2(dive.Way.X, dive.Way.Z), 0)
	setPieces(id, true)
	-- Its Dive's last frame is its Stun's first: nothing to blend.
	EnemiesController.PlayClip(id, "Stun", { Fade = 0 })
	EnemiesController.Say(id, "Stuck", dive.To)
	if dive.Fall then
		pteroFx.FreeFall(dive.Fall)
		dive.Fall = nil
	end
	if not creatureFx.IsNear(dive.To, Tune.NEAR) then return end
	dive.Broken = pteroFx.Land(dive.To, dive.Way)
end

local function windUp(id: number, dive: TDive, since: number, isNear: boolean)
	local fall = dive.Fall
	if not dive.HasBeaten and since >= Tune.BACK_BEAT then
		dive.HasBeaten = true
		if fall then pteroFx.Gather(fall, true) end
		if isNear then pteroFx.Beat(middleOf(id, dive.At), 1) end
	end
	if not dive.HasGlinted and since >= Tune.GLINT then
		dive.HasGlinted = true
		local pick = if isNear then pickOf(id) else nil
		if pick then pteroFx.Glint(pick) end
	end
end

-- Stuck: its slaps, its tugs, and its pick torn loose.
local function struggle(id: number, dive: TDive, isNear: boolean)
	local since = clock - dive.LandAt
	local slap = Tune.SLAPS[dive.Slap + 1]
	if slap and since >= slap[1] then
		dive.Slap += 1
		if isNear and readTips(id) then pteroFx.Slap(tipSpots, dive.To, slap[2]) end
	end
	-- The last tug is the one that frees it.
	local tug = pteroTune.TUGS[dive.Tug + 1]
	if tug and dive.Tug < #pteroTune.TUGS - 1 and since >= tug then
		dive.Tug += 1
		if isNear then pteroFx.Tug(dive.To, dive.Broken, dive.Tug) end
	end
	if clock < dive.LooseAt then return end
	dive.IsLoose = true
	setPieces(id, false)
	local broken = dive.Broken
	dive.Broken = nil
	if isNear then
		pteroFx.Loose(dive.To, broken, -dive.Way)
	elseif broken then
		pteroFx.Shut(broken, 0)
	end
end

local function climb(id: number, dive: TDive, isNear: boolean)
	local since = clock - dive.RiseAt
	local beat = pteroTune.BEATS[dive.Wingbeat + 1]
	if beat and since >= beat then
		dive.Wingbeat += 1
		local at = EnemiesController.GetPosition(id)
		if at and isNear then pteroFx.Beat(middleOf(id, at), Tune.CLIMB_BEATS[dive.Wingbeat]) end
	end
	if since >= pteroTune.TAKE_OFF then endDive(id) end
end

-- Whether the server has it somewhere its dive does not go.
local function isLost(id: number, dive: TDive): boolean
	local told = EnemiesController.GetPosition(id)
	if not told then return false end
	if ((told - dive.At) * FLAT).Magnitude > Tune.LOST then return true end
	if not dive.HasLanded and clock >= dive.LandAt then return told.Y > dive.To.Y + Tune.LOST_HIGH end
	return dive.HasLanded and clock > dive.LandAt + Tune.LOST_GRACE and told.Y > dive.To.Y + Tune.LOST_UP
end

local function stepDive(id: number, dive: TDive)
	local since = clock - dive.StartAt
	local fall = dive.Fall
	local isNear = creatureFx.IsNear(dive.To, Tune.NEAR)
	if not dive.From then
		windUp(id, dive, since, isNear)
		if clock >= dive.LeaveAt then tipOver(id, dive) end
	elseif not dive.HasLanded then
		fallOn(dive, dive.From)
	end

	if fall then
		local pick = pickOf(id)
		if pick and readTips(id) then
			local u = math.clamp((clock - dive.LeaveAt) / (dive.LandAt - dive.LeaveAt), 0, 1)
			local wound = math.clamp((since - Tune.GATHER_FROM) / (Tune.GLINT - Tune.GATHER_FROM), 0, 1)
			local heat = if dive.From then 0.45 + 0.55 * u else 0.4 * wound * wound
			local steep = if dive.From then (dive.From.Position.Y - dive.To.Y) * 2 * u else 1
			local flat = if dive.From then ((dive.To - dive.From.Position) * FLAT) else Vector3.zero
			pteroFx.PlaceFall(fall, pick, middleOf(id, dive.At), tipSpots, flat - UP * math.max(steep, 0.1), heat)
		end
	end

	if dive.From and not dive.HasRisen and isLost(id, dive) then
		if dive.HasLanded then EnemiesController.StopClip(id, "Stun", 0.2) end
		endDive(id)
		return
	end
	if not dive.HasLanded then
		if dive.From and clock >= dive.LandAt then land(id, dive) end
		return
	end
	if not dive.IsLoose then
		struggle(id, dive, isNear)
	elseif isNear and clock >= dive.CrumbsAt and clock < dive.LooseAt + Tune.CRUMBS_SECONDS then
		dive.CrumbsAt = clock + Tune.CRUMBS_EVERY
		local pick = pickOf(id)
		if pick then pteroFx.Crumbs(pick) end
	end
	if clock >= dive.RiseAt and not dive.HasRisen then
		dive.HasRisen = true
		EnemiesController.PlayClip(id, "TakeOff", { Fade = 0 })
		EnemiesController.Say(id, "TakeOff", dive.To)
	end
	if dive.HasRisen then climb(id, dive, isNear) end
end

local function stepArrival(id: number, arrival: TArrival)
	local since = clock - arrival.StartAt
	local beat = arrival.Beat
	if beat == 0 and since >= Tune.BURSTS_OUT then
		arrival.Beat = 1
		pteroFx.BurstOut(arrival.At)
	elseif beat == 1 and since >= Tune.UNFOLDS then
		arrival.Beat = 2
		if readTips(id) then pteroFx.Unfold(middleOf(id, arrival.At), tipSpots) end
	elseif beat >= 2 and since >= Tune.SPAWN_BEATS[beat - 1] then
		arrival.Beat = beat + 1
		pteroFx.Beat(middleOf(id, arrival.At), 0.7)
		if arrival.Beat - 1 > #Tune.SPAWN_BEATS then arrivals[id] = nil end
	end
end

-- A dead one's landings, off its body as its clip has it: a blast or a bat may have thrown it anywhere. True once done.
local function stepCorpse(corpse: TCorpse): boolean
	local since = clock - corpse.DiedAt
	if since > Tune.CORPSE_SECONDS then return true end
	local at = corpse.Body.TransformedWorldCFrame.Position
	if (at - corpse.From).Magnitude > Tune.CORPSE_GONE then return true end
	if corpse.Stuck then
		local landing = Tune.STUCK_LANDS[corpse.Beat + 1]
		if not landing then return true end
		if since < landing[1] then return false end
		corpse.Beat += 1
		pteroFx.Thud(Vector3.new(at.X, corpse.FloorY, at.Z), -corpse.Way, landing[2])
		return false
	end
	if not corpse.LandedAt then
		if corpse.Root.TransformedWorldCFrame.Position.Y - corpse.FloorY > Tune.CORPSE_LOW then return false end
		corpse.LandedAt = clock
		pteroFx.Thud(Vector3.new(at.X, corpse.FloorY, at.Z), corpse.Way, 1)
		return false
	end
	if clock < corpse.LandedAt + Tune.SKID_SECONDS and clock >= corpse.SkidAt then
		corpse.SkidAt = clock + Tune.SKID_EVERY
		pteroFx.Skid(Vector3.new(at.X, corpse.FloorY, at.Z), corpse.Way)
	end
	if clock < corpse.LandedAt + Tune.WING_AFTER then return false end
	pteroFx.Thud(Vector3.new(at.X, corpse.FloorY, at.Z), corpse.Way, 0.5)
	return true
end

local Pterodactyl: Types.TCreatureKind = {
	Added = function(id: number, enemyData: TData.TEnemy, at: Vector3, _: number, isArriving: boolean)
		for _, attack in enemyData.Attacks do
			if attack.Kind == "Pounce" then attacks[id] = attack end
		end
		if isArriving and creatureFx.IsNear(at, Tune.NEAR) then
			arrivals[id] = { StartAt = clock, At = at, Beat = 0 }
		end
	end,
	Removed = function(id: number, at: Vector3?, isKilled: boolean)
		local dive = dives[id]
		local wasStuck = isStuck(dive)
		local model = if isKilled then EnemiesController.GetModel(id) else nil
		local broken = if dive then dive.Broken else nil
		if isKilled and at and creatureFx.IsNear(at, Tune.NEAR) then
			local body = if model then model:FindFirstChild("Body", true) else nil
			local root = if model then model:FindFirstChild("Root", true) else nil
			local ground = EnemiesController.GetCFrame(id)
			local way = if dive and dive.From then dive.Way elseif ground then ground.ZVector * FLAT else Vector3.zAxis
			-- Off its feet and not its bones: told of between frames, they may not be posed where it is.
			if wasStuck and dive then
				pteroFx.DieStuck(dive.To, dive.To - way * Tune.HANGS_BACK + UP * Tune.HANGS_UP, broken)
				dive.Broken = nil
				SoundsCore.PlayWorldNamed("Enemies.Pterodactyl", "DeathStuck", dive.To)
			else
				pteroFx.ShotDown(at + UP * Tune.MIDDLE, -way, dive ~= nil and dive.From ~= nil and not dive.HasLanded)
			end
			local floor = pteroFx.FloorUnder(at)
			if floor and body and body:IsA("Bone") and root and root:IsA("Bone") then
				table.insert(corpses, {
					Body = body,
					Root = root,
					DiedAt = clock,
					From = at,
					SkidAt = 0,
					FloorY = floor.Y,
					LandedAt = nil,
					Way = way,
					Stuck = wasStuck,
					Beat = 0,
				})
			end
		end
		endDive(id)
		arrivals[id] = nil
		attacks[id] = nil
	end,
	Posed = function(id: number)
		-- Come into view while it hangs there: its Stun from where it would be.
		local dive = dives[id]
		if not dive or not dive.HasLanded or dive.HasRisen then return end
		local track = EnemiesController.PlayClip(id, "Stun", { Fade = 0 })
		if track then track.TimePosition = clock - dive.LandAt end
	end,
	Shown = function(id: number, warning: Types.TWarning)
		local attack = attacks[id]
		local at = EnemiesController.GetPosition(id)
		if not attack or not at then return end
		endDive(id)
		local landAt = clock + warning.Seconds
		dives[id] = {
			StartAt = clock,
			LeaveAt = clock + warning.Seconds * (attack.LeaveShare or 0),
			LandAt = landAt,
			LooseAt = landAt + pteroTune.LOOSE,
			RiseAt = landAt + (attack.StunSeconds or 0),
			To = warning.Center,
			From = nil,
			Way = Vector3.zAxis,
			At = at,
			Facing = CFrame.identity,
			Fall = pteroFx.TakeFall(at),
			Broken = nil,
			HasBeaten = false,
			HasGlinted = false,
			Slap = 0,
			Tug = 0,
			Wingbeat = 0,
			HasLanded = false,
			IsLoose = false,
			HasRisen = false,
			CrumbsAt = 0,
			WoundAt = 0,
		}
	end,
	Cancelled = function(id: number)
		-- Thrown off its dive in the air: back to its flight from where it is.
		local dive = dives[id]
		if not dive or dive.HasLanded then return end
		endDive(id)
		EnemiesController.StopClip(id, "Dive", 0.25)
	end,
	Hurt = function(id: number, at: Vector3, from: Vector3?): boolean
		local dive = dives[id]
		if not dive or not isStuck(dive) or clock < dive.WoundAt then return false end
		dive.WoundAt = clock + Tune.WOUND_EVERY
		pteroFx.Wound(middleOf(id, at), from)
		-- The usual burst and jolt besides.
		return false
	end,
	FallOf = function(id: number): string?
		return if isStuck(dives[id]) then "DeathStuck" else nil
	end,
	Warm = pteroFx.Warm,
	Step = function(dt: number)
		clock += dt
		for id, dive in dives do
			stepDive(id, dive)
		end
		for id, arrival in arrivals do
			stepArrival(id, arrival)
		end
		for i = #corpses, 1, -1 do
			if not stepCorpse(corpses[i]) then continue end
			corpses[i] = corpses[#corpses]
			corpses[#corpses] = nil
		end
		pteroFx.Step(dt)
	end,
}

return Pterodactyl
