-- The Crystal T-Rex's fight past what every boss does (PlanMissions.md, "Mission 4's fight"): his armor breaking off him
-- piece by piece (TEnemyArmor), the fall after each break, the crystals left standing in the floor, his bare heart's
-- rings, his own moves (the attacks of Kind "Own": the club's swing, the breath, the crystals hauled back) and his
-- ambushes during the waves. BossService owns him and calls this; what it lends is TTools.
--
-- Everything that hurts is warned of by EnemyAttacksService and hurts only inside its warning, but the crystals standing
-- in the floor (Rows): those rise inside a warning, stay in sight and sting whoever stands in them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Services = script.Parent.Parent.Services
local CharacterService = require(Services.CharacterService)
local DefenseService = require(Services.DefenseService)
local EnemiesService = require(Services.EnemiesService)
local EnemyAttacksService = require(Services.EnemyAttacksService)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TelegraphCore = require(ReplicatedStorage.Shared.Core.TelegraphCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local EBossMoves = require(ReplicatedStorage.Types.Enums.EBossMoves)
local TData = require(ReplicatedStorage.Types.TData)

local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash

local CharactersQuery =
	World:query(Components.HumanoidRootPart, Components.Humanoid):with(Tags.Character, Tags.Alive):cached()

local crystalRex = {}

local PIECES = #BossesCore.ARMOR
-- The move each piece's ambush makes, by the piece's place in BossesCore.ARMOR.
local AMBUSH_MOVES = table.freeze({ "ClubSwing", "CrystalRain", "CrystalBreath" })

-- A shape one of his moves lands (its Range, Delay and Cooldown are the move's own).
local function shape(fields: { [string]: any }): TData.TEnemyAttack
	fields.Kind = fields.Kind or "Own"
	fields.Range, fields.Delay, fields.Cooldown = 0, 0, 0
	return table.freeze(fields) :: any
end

-- Clip seconds and studs off his clips (Assets/models/Bosses/TRex/story/moves), each stretched by the move's tempo.
local Tune = table.freeze({
	-- ClubSwing: the club crosses each sector of his front (degrees off the way he faced) in turn, all of them warned of
	-- from SWING_SHOWN, and its crystals fly on low along the fan's lines, FAN_FROM to FAN_TO studs out.
	SWING_SHOWN = 0.55,
	SWING_SECTORS = table.freeze({
		table.freeze({ Degrees = -60, At = 1.58 }),
		table.freeze({ Degrees = 0, At = 1.7 }),
		table.freeze({ Degrees = 60, At = 1.8 }),
	}),
	SWING = shape({ Shape = "Cone", Angle = 60, Radius = 21.5, DamageScale = 1 }),
	FAN = shape({ Shape = "Line", Width = 5, Radius = 22, DamageScale = 0.6 }),
	FAN_DEGREES = table.freeze({ -54, -36, -18, 0, 18, 36, 54 }),
	FAN_FROM = 20,
	FAN_TO = 42,
	FAN_THROWN = 1.7,
	FAN_LANDS = 2.05,
	-- A fan's line with less floor than this before a wall is not thrown.
	FAN_LEAST = 6,
	-- CrystalBreath: its cone is on the floor from BREATH_SHOWN until the stream has crossed it; it hurts this many
	-- degrees either side of the stream, and a Row stands where it met the floor, a leg every so many degrees.
	BREATH_SHOWN = 0.5,
	BREATH_HALF = 6,
	BREATH_ROW_AT = 27,
	BREATH_LEG = 14,
	-- The Rows keep this far (degrees) inside the cone's own edges.
	BREATH_EDGE = 43,
	BREATH_ROW_STAYS = 5,
	-- A Row's crystals sting this far either side of its line, this share of his damage, at most this often a player;
	-- jumped over, they do not. The last of its stay they sink and sting nobody.
	ROW_HALF = 1.6,
	ROW_CLEARANCE = 2,
	ROW_SCALE = 0.2,
	ROW_EVERY = 0.6,
	ROW_SINKS = 0.3,
	-- A charge leaves them along its run from this far on, up this long after he has passed.
	TRAIL_FROM = 8,
	TRAIL_LEAST = 8,
	TRAIL_AFTER = 0.12,
	TRAIL_STAYS = 5,
	-- A dive comes up in a star of them this many ways, STAR_AFTER its circle, from STAR_FROM studs out.
	STAR = shape({ Shape = "Line", Width = 5, Radius = 25, DamageScale = 0.5 }),
	STAR_WAYS = 6,
	STAR_FROM = 5,
	STAR_TO = 30,
	STAR_LEAST = 14,
	STAR_AFTER = 0.3,
	STAR_RISES = 0.15,
	STAR_STAYS = 2.5,
	-- A break throws this many crystals that stand in the floor, each its own slice of the way round him, this far out.
	SHARDS_A_PIECE = 4,
	SHARD_FAR = table.freeze({ 15, 34 }),
	SHARD_FLIGHT = table.freeze({ 0.7, 1.1 }),
	-- Caught in a run, he is carried on this long as he falls.
	FALL_SLIDE = 0.5,
	-- CrystalPull: a ring a beat, each warned at most RING_WARNED before it; the crystals' lines on the floor from
	-- PULL_SHOWN, landing PULL_LANDS after they are hauled out, up to PULL_NEAR studs from him, from PULL_FAR at most;
	-- and with the roar as many thrown out again (between these), one at each player and the rest all round.
	PULL_BEATS = table.freeze({ 0.8, 1.62, 2.34, 2.96 }),
	PULL_SHOWN = 2.4,
	PULL_HAUL = 3.48,
	PULL_LANDS = 0.25,
	PULL_FIRST = 0.44,
	PULL_NEXT = 0.05,
	PULL_NEAR = 6,
	PULL_FAR = 60,
	PULL_ROAR = 4.62,
	PULL = shape({ Shape = "Line", Width = 4.5, Radius = 40, DamageScale = 0.8 }),
	THROWN = shape({ Radius = 4, DamageScale = 0.6 }),
	THROWN_COUNT = table.freeze({ 8, 12 }),
	THROWN_FLIGHT = 1.1,
	THROWN_FAR = table.freeze({ 13, 40 }),
	THROWN_LEAD = 0.85,
	-- The heart's ring: jumped, or outrun to its end. Its warning is on the floor RING_WARNED before it leaves him.
	-- While he is in a move no ring leaves him, until his health share is under LATE: then a line and a ring come at once.
	RING = shape({ Kind = "Shockwave", Radius = 42, Speed = 30, DamageScale = 0.5 }),
	RING_WARNED = 0.65,
	LATE = 0.125,
	-- An ambush: the floor heaves under its circle this long before he is through it, and his club comes down behind him.
	BURST = shape({ Radius = 13, DamageScale = 0.6, KnockUp = 40 }),
	BURST_WARNED = 1.2,
	CLUB = shape({ Radius = 8, DamageScale = 0.6 }),
	CLUB_BEHIND = 15.4,
	-- Between two of its attacks, and how long past its time a move may still hold it up here.
	AMBUSH_REST = 1.2,
	AMBUSH_OVERTIME = 6,
	-- Out of reach for as long as this, and let go as he is through the floor.
	UNDER_IMMUNITY = 1e9,
	RISE_IMMUNITY = 0.05,
})

export type TAmbushOptions = {
	At: vector,
	Yaw: number,
	-- The armor's piece it is for (its place in BossesCore.ARMOR), and the armor's state as he comes.
	Piece: number,
	State: number,
	-- The piece's own health, which is what is shot off him.
	Health: number,
	MaxHealth: number,
	-- His blows' scale (the wave's); 1 when nil.
	DamageScale: number?,
	-- How long he stays, from when he can first be shot.
	Seconds: number,
	-- As the piece cracks, and as he starts to go under (healthLeft 0 when it cracked), with what each player took off
	-- him. Neither runs before BeginAmbush has returned, nor when he is taken away under it (EnemiesService.ClearAll).
	OnCracked: (() -> ())?,
	OnEnded: (isCracked: boolean, healthLeft: number, damage: { [Player]: number }) -> (),
}

type TRow = { From: vector, To: vector, At: number, Rise: number, Until: number }
type TBreath = {
	Telegraph: number,
	Index: number,
	Position: vector,
	Yaw: number,
	StartedAt: number,
	Tempo: number,
	Damage: number,
	Angle: number,
	LegFrom: number,
	Hit: { [any]: boolean },
	HitDefenses: { [number]: boolean },
}
type TAmbush = {
	Options: TAmbushOptions,
	IsUp: boolean,
	EndsAt: number,
	IsWanted: boolean,
	IsLeaving: boolean,
}

-- What this keeps of one body (TBoss.Rex).
export type TRex = {
	Armor: TData.TEnemyArmor,
	-- How many of its pieces are off, and the fall after the last one (when it began).
	Broken: number,
	FellAt: number?,
	Slide: { From: vector, Direction: vector, Length: number, Speed: number }?,
	IsHeartOpen: boolean,
	-- The enemy clock its next ring leaves it at, and until when a pull's own beats stand in for them.
	RingAt: number,
	PullUntil: number,
	Swing: { StartedAt: number, Tempo: number, Length: number, Yaw: number, Position: vector }?,
	Breath: TBreath?,
	-- The crystals standing in the floor, by their number, for the next pull.
	Shards: { [number]: vector },
	Rows: { TRow },
	StungAt: { [any]: number },
	Ambush: TAmbush?,
}

-- As much of BossService's TBoss as this reads.
export type TBody = {
	Entity: any,
	InstanceId: number,
	Data: TData.TEnemy,
	Kit: TData.TEnemyBoss,
	IsBusy: boolean,
	BusyUntil: number,
	ReadyAt: { [number]: number },
	LastIndex: number,
	NextThinkAt: number,
	Forced: string?,
	Run: any?,
	Turn: any?,
	Burrow: any?,
	Execution: any?,
	Rex: TRex?,
}

-- What BossService lends: its own functions, bound once (Bind).
export type TTools = {
	FireMove: (boss: any, move: number, index: number, from: vector, to: vector, value: number, tempo: number?) -> (),
	Schedule: (boss: any, time: number, run: () -> ()) -> (),
	SetBusy: (boss: any, index: number, untilTime: number) -> (),
	Place: (boss: any, position: vector, yaw: number?) -> (),
	-- Takes it off whatever it is doing: its run, its turn, what it had yet to land and its warnings.
	Cancel: (boss: any) -> (),
	-- Its own walk speed as this share of its Data's.
	SetStride: (boss: any, stride: number) -> (),
	TraceBody: (kit: TData.TEnemyBoss, from: vector, direction: vector, limit: number) -> number,
	TraceLine: (from: vector, direction: vector, limit: number) -> (number, number),
	FloorAt: (x: number, z: number, y: number) -> number,
	FlatVelocity: (characterEntity: any) -> vector,
}

local tools: TTools = nil :: any
local reusableDefenses: { number } = {}

function crystalRex.Bind(lent: TTools)
	tools = lent
end

-- ============================== Helpers ==============================

local function ahead(yaw: number): vector
	return vector.create(math.sin(yaw), 0, math.cos(yaw))
end

local function between(range: { number }): number
	return range[1] + math.random() * (range[2] - range[1])
end

-- The floor `distance` studs from `from` the way `yaw` faces, or as far that way as a body can walk.
local function spotAlong(from: vector, yaw: number, distance: number): (vector, number)
	local length, y = tools.TraceLine(from, ahead(yaw), distance)
	local flat = from + ahead(yaw) * length
	return vector.create(flat.x, y, flat.z), length
end

local function isUnder(entity: any): boolean
	return EnemyWorld:has(entity, Tags.Submerged) or EnemyWorld:has(entity, Components.Immunity)
end

-- How many of its lines health share `share` is at or under.
local function linesCrossed(armor: TData.TEnemyArmor, share: number): number
	local count = 0
	for _, line in armor.Lines do
		if share <= line then
			count += 1
		end
	end

	return count
end

local function wear(boss: TBody, piece: number, look: number)
	local state = EnemiesService.GetState(boss.Entity)
	EnemiesService.SetState(boss.Entity, BossesCore.WithArmor(state, piece, look))
end

-- ============================== The crystals in the floor ==============================

-- Crystals burst up from `from` to `to`, all of them up in `rise` seconds, and stand `stays` more.
local function raiseRow(boss: TBody, rex: TRex, index: number, from: vector, to: vector, rise: number, stays: number)
	local now = TimeCore.EnemyClock
	tools.FireMove(boss, EBossMoves.Row, index, from, to, rise, stays)
	table.insert(rex.Rows, { From = from, To = to, At = now, Rise = rise, Until = now + rise + stays })
end

-- Whether `feet` stand in what is up of `row`.
local function isInRow(row: TRow, feet: vector, now: number): boolean
	local along = vector.create(row.To.x - row.From.x, 0, row.To.z - row.From.z)
	local lengthSq = vector.dot(along, along)
	if lengthSq < 1e-3 then return false end
	local offset = vector.create(feet.x - row.From.x, 0, feet.z - row.From.z)
	local u = math.clamp(vector.dot(offset, along) / lengthSq, 0, 1)
	if now < row.At + row.Rise * u then return false end
	if math.abs(feet.y - (row.From.y + (row.To.y - row.From.y) * u)) > Tune.ROW_CLEARANCE then return false end
	return vector.magnitude(offset - along * u) <= Tune.ROW_HALF
end

local function stepRows(boss: TBody, rex: TRex, now: number)
	local rows = rex.Rows
	for i = #rows, 1, -1 do
		if now >= rows[i].Until - Tune.ROW_SINKS then table.remove(rows, i) end
	end
	if #rows == 0 then return end

	local damage = (EnemyWorld:get(boss.Entity, Components.Damage) or 0) * Tune.ROW_SCALE
	for characterEntity, rootPart, humanoid in CharactersQuery do
		if now < (rex.StungAt[characterEntity] or 0) then continue end
		local feet = getCharacterFeet(rootPart, humanoid, 0)
		for _, row in rows do
			if not isInRow(row, feet, now) then continue end
			rex.StungAt[characterEntity] = now + Tune.ROW_EVERY
			CharacterService.Damage(characterEntity, damage, boss.Entity)
			break
		end
	end
end

-- Piece `piece`'s crystals fly off him and stand in the floor, harmless: he pulls them back once his heart is bare.
local function shedShards(boss: TBody, rex: TRex, piece: number, position: vector)
	local count = Tune.SHARDS_A_PIECE
	-- Each piece's between the last one's, so all of them stand round him evenly.
	local offset = (piece - 1) / PIECES
	for i = 1, count do
		local yaw = (i - 1 + offset + math.random() / PIECES) / count * 2 * math.pi
		local spot = spotAlong(position, yaw, between(Tune.SHARD_FAR))
		local number = (piece - 1) * count + i
		rex.Shards[number] = spot
		tools.FireMove(boss, EBossMoves.Shard, piece, position, spot, between(Tune.SHARD_FLIGHT), number)
	end
end

-- ============================== The armor ==============================

-- Piece `piece` breaks off him: off whatever he was doing at once, down on the floor, open until he is up again.
local function breakPiece(boss: TBody, rex: TRex, piece: number, now: number, position: vector, yaw: number)
	local armor = rex.Armor
	local run = boss.Run
	local slide = nil
	if run and run.Phase ~= "Turn" then
		local stop = boss.Kit.SkidStop
		local speed = if run.Phase == "Run" then run.Speed else run.Speed * math.max(1 - (now - run.PhaseAt) / stop, 0)
		local wanted = BossesCore.SkidDistance(speed, Tune.FALL_SLIDE, Tune.FALL_SLIDE)
		local length = tools.TraceBody(boss.Kit, position, run.Direction, wanted)
		slide = { From = position, Direction = run.Direction, Length = length, Speed = speed }
	end

	tools.Cancel(boss)
	rex.Swing, rex.Breath, rex.Slide = nil, nil, slide
	-- What stands in the floor to sting goes with it: the fall is the squad's.
	table.clear(rex.Rows)
	rex.PullUntil = 0
	rex.Broken = piece
	rex.FellAt = now
	EnemyWorld:set(boss.Entity, Components.Velocity, vector.zero)
	local to = if slide then slide.From + slide.Direction * slide.Length else position
	wear(boss, piece, BossesCore.ARMOR_STUMP)
	tools.FireMove(boss, EBossMoves.ArmorBreak, piece, position, to, armor.StaggerLength, yaw)
	tools.SetBusy(boss, math.max(boss.LastIndex, 1), now + armor.StaggerLength)
	shedShards(boss, rex, piece, to)
	tools.SetStride(boss, armor.Speed[piece + 1])
end

-- His last piece's fall over: the heart is bare from here, and the first thing he does with it is haul his crystals back.
local function openHeart(boss: TBody, rex: TRex, now: number, position: vector)
	rex.IsHeartOpen = true
	EnemiesService.SetState(boss.Entity, bit32.bor(EnemiesService.GetState(boss.Entity), BossesCore.HEART_OPEN))
	tools.FireMove(boss, EBossMoves.HeartOpen, PIECES, position, position, 0)
	rex.RingAt = now + BossesCore.HeartBeat(boss.Kit, 1) * BossesCore.BEATS_PER_RING
	boss.Forced = "crystalpull"
end

-- Whether a piece can break off him now: not under the floor, nor in a scene over a body.
local function canBreak(boss: TBody): boolean
	if boss.Burrow or isUnder(boss.Entity) then return false end
	local execution = boss.Execution
	return not execution or execution.Phase == "Wait" or execution.Phase == "View"
end

-- His armor by his health: a piece cracks half way to its line and breaks at it, one after the other however big the
-- blow was, the next as he is getting up from the last.
local function stepArmor(boss: TBody, rex: TRex, now: number, position: vector, yaw: number, share: number)
	local armor = rex.Armor
	local fellAt = rex.FellAt
	if rex.Broken < math.min(linesCrossed(armor, share), PIECES) then
		local isDown = fellAt ~= nil and now < fellAt + armor.StaggerUp
		if isDown or not canBreak(boss) then return end
		breakPiece(boss, rex, rex.Broken + 1, now, position, yaw)
		return
	end

	if fellAt and now >= fellAt + armor.StaggerLength then
		rex.FellAt = nil
		if rex.Broken >= PIECES and not rex.IsHeartOpen then openHeart(boss, rex, now, position) end
	end

	local piece = rex.Broken + 1
	if piece > PIECES then return end
	local from = if piece > 1 then armor.Lines[piece - 1] else 1
	if share > (from + armor.Lines[piece]) / 2 then return end
	if BossesCore.ArmorOf(EnemiesService.GetState(boss.Entity), piece) ~= BossesCore.ARMOR_WHOLE then return end
	wear(boss, piece, BossesCore.ARMOR_CRACKED)
	tools.FireMove(boss, EBossMoves.ArmorCrack, piece, position, position, 0)
end

local function stepSlide(boss: TBody, rex: TRex, now: number)
	local slide, fellAt = rex.Slide, rex.FellAt
	if not slide or not fellAt then return end
	local elapsed = now - fellAt
	local slid = math.min(BossesCore.SkidDistance(slide.Speed, Tune.FALL_SLIDE, elapsed), slide.Length)
	local flat = slide.From + slide.Direction * slid
	tools.Place(boss, vector.create(flat.x, tools.FloorAt(flat.x, flat.z, slide.From.y), flat.z))
	if elapsed >= Tune.FALL_SLIDE then rex.Slide = nil end
end

-- ============================== His own moves ==============================

local function startSwing(
	boss: TBody,
	rex: TRex,
	index: number,
	attack: TData.TEnemyAttack,
	now: number,
	position: vector,
	yaw: number,
	tempo: number
)
	rex.Swing = {
		StartedAt = now,
		Tempo = tempo,
		Length = (attack.Length or attack.Delay) * tempo,
		Yaw = yaw,
		Position = position,
	}
	-- The lines clear of walls, as they are warned of: only those throw a crystal.
	local fan = {}
	tools.Schedule(boss, now + Tune.SWING_SHOWN * tempo, function()
		for _, sector in Tune.SWING_SECTORS do
			local delay = (sector.At - Tune.SWING_SHOWN) * tempo
			local sectorYaw = yaw + math.rad(sector.Degrees)
			EnemyAttacksService.Telegraph(boss.Entity, Tune.SWING, position, sectorYaw, delay)
		end
		for _, degrees in Tune.FAN_DEGREES do
			local way = yaw + math.rad(degrees)
			local far, length = spotAlong(position, way, Tune.FAN_TO)
			local thrown = length - Tune.FAN_FROM
			if thrown < Tune.FAN_LEAST then continue end
			local from = spotAlong(position, way, Tune.FAN_FROM)
			local delay = (Tune.FAN_LANDS - Tune.SWING_SHOWN) * tempo
			EnemyAttacksService.Telegraph(boss.Entity, Tune.FAN, from, way, delay, thrown)
			table.insert(fan, far)
		end
	end)
	tools.Schedule(boss, now + Tune.FAN_THROWN * tempo, function()
		local flight = (Tune.FAN_LANDS - Tune.FAN_THROWN) * tempo
		for _, far in fan do
			-- Number 0: it crumbles where it lands.
			tools.FireMove(boss, EBossMoves.Shard, index, position, far, flight, 0)
		end
	end)
end

local breathWarnings: { [TData.TEnemyAttack]: TData.TEnemyAttack } = {}
-- The breath's cone as a warning only: the stream crossing it does the hitting (stepBreath).
local function breathWarning(attack: TData.TEnemyAttack): TData.TEnemyAttack
	local kept = breathWarnings[attack]
	if kept then return kept end
	local made = table.clone(attack)
	made.IsWarningOnly = true
	table.freeze(made)
	breathWarnings[attack] = made
	return made
end

local function startBreath(
	boss: TBody,
	rex: TRex,
	index: number,
	attack: TData.TEnemyAttack,
	now: number,
	position: vector,
	yaw: number,
	tempo: number
)
	tools.Schedule(boss, now + Tune.BREATH_SHOWN * tempo, function()
		-- A hair past the stream, so it is still there to be asked as the last of it passes (IsInsideWarning).
		local delay = (BossesCore.BREATH_TO - Tune.BREATH_SHOWN) * tempo + 0.1
		local from = BossesCore.BreathAngle(0)
		rex.Breath = {
			Telegraph = EnemyAttacksService.Telegraph(boss.Entity, breathWarning(attack), position, yaw, delay),
			Index = index,
			Position = position,
			Yaw = yaw,
			StartedAt = now,
			Tempo = tempo,
			Damage = (EnemyWorld:get(boss.Entity, Components.Damage) or 0) * attack.DamageScale,
			Angle = from,
			LegFrom = from,
			Hit = {},
			HitDefenses = {},
		}
	end)
end

-- Where the breath meets the floor `angle` off the way he faces; nil where its warning does not reach.
local function breathSpot(breath: TBreath, angle: number): vector?
	local edge = math.rad(Tune.BREATH_EDGE)
	local flat = breath.Position + ahead(breath.Yaw + math.clamp(angle, -edge, edge)) * Tune.BREATH_ROW_AT
	local spot = vector.create(flat.x, tools.FloorAt(flat.x, flat.z, breath.Position.y), flat.z)
	return if EnemyAttacksService.IsInsideWarning(breath.Telegraph, spot) then spot else nil
end

-- The stream crossing its cone: whoever it passes over is hit once, and its crystals stand where it met the floor.
local function stepBreath(boss: TBody, rex: TRex, breath: TBreath, now: number)
	local clip = (now - breath.StartedAt) / breath.Tempo
	if clip < BossesCore.BREATH_FROM then return end
	local angle = BossesCore.BreathAngle(clip)
	local half = math.rad(Tune.BREATH_HALF)
	local low, high = breath.Angle - half, angle + half
	breath.Angle = angle

	local function isCrossed(feet: vector): boolean
		local x, z = TelegraphCore.ToLocal(breath.Position, breath.Yaw, feet)
		local at = math.atan2(x, z)
		return at >= low and at <= high and EnemyAttacksService.IsInsideWarning(breath.Telegraph, feet)
	end
	for characterEntity, rootPart, humanoid in CharactersQuery do
		if breath.Hit[characterEntity] or not isCrossed(getCharacterFeet(rootPart, humanoid, 0)) then continue end
		breath.Hit[characterEntity] = true
		CharacterService.Damage(characterEntity, breath.Damage, boss.Entity)
	end
	table.clear(reusableDefenses)
	for _, id in DefenseService.GetInRadius(breath.Position, Tune.BREATH_ROW_AT, reusableDefenses) do
		local at = DefenseService.GetPosition(id)
		if breath.HitDefenses[id] or not at or not isCrossed(at) then continue end
		breath.HitDefenses[id] = true
		DefenseService.Damage(id, breath.Damage, boss.Entity)
	end

	local isOver = clip >= BossesCore.BREATH_TO
	if isOver or angle - breath.LegFrom >= math.rad(Tune.BREATH_LEG) then
		local from, to = breathSpot(breath, breath.LegFrom), breathSpot(breath, angle)
		breath.LegFrom = angle
		if from and to then raiseRow(boss, rex, breath.Index, from, to, 0.12, Tune.BREATH_ROW_STAYS) end
	end
	if isOver then rex.Breath = nil end
end

local function throwRing(boss: TBody, center: vector, warned: number)
	EnemyAttacksService.Telegraph(boss.Entity, Tune.RING, center, 0, warned)
end

local function tellBeat(boss: TBody, center: vector)
	local ring = Tune.RING
	tools.FireMove(boss, EBossMoves.Beat, 0, center, center, ring.Speed or 30, ring.Radius)
end

-- The crystals he throws out with his roar, one where each player is going and the rest all round him, to stand for his
-- next pull.
local function throwShards(boss: TBody, rex: TRex, index: number, position: vector, count: number)
	local flight = Tune.THROWN_FLIGHT
	local spots: { vector } = {}
	for characterEntity, rootPart, humanoid in CharactersQuery do
		if #spots >= count // 2 then break end
		local feet = getCharacterFeet(rootPart, humanoid, 0)
		local aim = feet + tools.FlatVelocity(characterEntity) * (flight * Tune.THROWN_LEAD)
		local way = vector.create(aim.x - position.x, 0, aim.z - position.z)
		local distance = vector.magnitude(way)
		if distance > Tune.PULL_FAR then continue end
		local spot = spotAlong(position, math.atan2(way.x, way.z), distance)
		table.insert(spots, spot)
	end
	local around = count - #spots
	local offset = math.random()
	for i = 1, around do
		local yaw = (i - 1 + offset + 0.5 * math.random()) / around * 2 * math.pi
		local spot = spotAlong(position, yaw, between(Tune.THROWN_FAR))
		table.insert(spots, spot)
	end

	for number, spot in spots do
		EnemyAttacksService.Telegraph(boss.Entity, Tune.THROWN, spot, 0, flight)
		tools.FireMove(boss, EBossMoves.Shard, index, position, spot, flight, number)
		tools.Schedule(boss, TimeCore.EnemyClock + flight, function()
			rex.Shards[number] = spot
		end)
	end
end

local function startPull(
	boss: TBody,
	rex: TRex,
	index: number,
	attack: TData.TEnemyAttack,
	now: number,
	position: vector,
	tempo: number
)
	rex.PullUntil = now + (attack.Length or 0) * tempo
	local beats = Tune.PULL_BEATS
	for i, beat in beats do
		local shown = math.max(beat - Tune.RING_WARNED, if i > 1 then beats[i - 1] else 0)
		tools.Schedule(boss, now + shown * tempo, function()
			throwRing(boss, position, (beat - shown) * tempo)
		end)
		tools.Schedule(boss, now + beat * tempo, function()
			tellBeat(boss, position)
		end)
	end

	tools.Schedule(boss, now + Tune.PULL_SHOWN * tempo, function()
		local delay = (Tune.PULL_HAUL + Tune.PULL_LANDS - Tune.PULL_SHOWN) * tempo
		for _, spot in rex.Shards do
			local way = vector.create(position.x - spot.x, 0, position.z - spot.z)
			local distance = vector.magnitude(way)
			local length = distance - Tune.PULL_NEAR
			if length <= 1 or distance > Tune.PULL_FAR then continue end
			EnemyAttacksService.Telegraph(boss.Entity, Tune.PULL, spot, math.atan2(way.x, way.z), delay, length)
		end
	end)
	local pulled = 0
	tools.Schedule(boss, now + Tune.PULL_HAUL * tempo, function()
		for number, spot in rex.Shards do
			local seconds = (Tune.PULL_FIRST + Tune.PULL_NEXT * pulled) * tempo
			pulled += 1
			tools.FireMove(boss, EBossMoves.ShardPulled, index, spot, position, seconds, number)
		end
		table.clear(rex.Shards)
	end)
	tools.Schedule(boss, now + Tune.PULL_ROAR * tempo, function()
		throwShards(boss, rex, index, position, math.clamp(pulled, Tune.THROWN_COUNT[1], Tune.THROWN_COUNT[2]))
	end)
end

-- Makes his own move `attack` (Kind "Own"), its clip already told; BossService holds him for its Length.
function crystalRex.Start(
	boss: TBody,
	index: number,
	attack: TData.TEnemyAttack,
	now: number,
	position: vector,
	yaw: number,
	tempo: number
)
	local rex = boss.Rex
	if not rex then return end
	local name = attack.AnimationName
	if name == "ClubSwing" then
		startSwing(boss, rex, index, attack, now, position, yaw, tempo)
	elseif name == "CrystalBreath" then
		startBreath(boss, rex, index, attack, now, position, yaw, tempo)
	elseif name == "CrystalPull" then
		startPull(boss, rex, index, attack, now, position, tempo)
	end
end

-- The yaw his move is made at on a target at `feet` past what his body reaches (BossService.think's far moves), nil when
-- it would land on nothing: the club's fan down one of its lines, and the pull wherever they are.
function crystalRex.FarYaw(
	boss: TBody,
	attack: TData.TEnemyAttack,
	position: vector,
	yaw: number,
	feet: vector
): number?
	if attack.AnimationName == "CrystalPull" then return yaw end
	if attack.AnimationName ~= "ClubSwing" then return nil end
	if BossesCore.Facing(boss.Kit, position, yaw, feet) ~= "Front" then return nil end
	local way = vector.create(feet.x - position.x, 0, feet.z - position.z)
	local distance = vector.magnitude(way)
	if distance < Tune.FAN_FROM or distance > Tune.FAN_TO - 2 then return nil end
	local aim = math.atan2(way.x, way.z)
	local _, length = spotAlong(position, aim, distance)
	return if length + 1 >= distance then aim else nil
end

-- A charge begins its run from `from`: crystals stand along it behind him.
function crystalRex.OnRun(boss: TBody, index: number, from: vector, direction: vector, length: number, speed: number)
	local rex = boss.Rex
	local trail = length - Tune.TRAIL_FROM
	if not rex or trail < Tune.TRAIL_LEAST then return end
	local first, last = from + direction * Tune.TRAIL_FROM, from + direction * length
	tools.Schedule(boss, TimeCore.EnemyClock + Tune.TRAIL_FROM / speed + Tune.TRAIL_AFTER, function()
		local start = vector.create(first.x, tools.FloorAt(first.x, first.z, from.y), first.z)
		local stop = vector.create(last.x, tools.FloorAt(last.x, last.z, from.y), last.z)
		raiseRow(boss, rex, index, start, stop, trail / speed, Tune.TRAIL_STAYS)
	end)
end

-- A dive's circle is shown at `landing`, to land in `warning` seconds: a star of crystals bursts out with him after it.
function crystalRex.OnSurface(boss: TBody, index: number, landing: vector, warning: number)
	local rex = boss.Rex
	if not rex then return end
	local ways = Tune.STAR_WAYS
	local offset = math.random()
	local lands = warning + Tune.STAR_AFTER
	for i = 1, ways do
		local yaw = (i + offset) / ways * 2 * math.pi
		local far, length = spotAlong(landing, yaw, Tune.STAR_TO)
		if length < Tune.STAR_LEAST then continue end
		local from = spotAlong(landing, yaw, Tune.STAR_FROM)
		EnemyAttacksService.Telegraph(boss.Entity, Tune.STAR, from, yaw, lands, length - Tune.STAR_FROM)
		tools.Schedule(boss, TimeCore.EnemyClock + lands, function()
			raiseRow(boss, rex, index, from, far, Tune.STAR_RISES, Tune.STAR_STAYS)
		end)
	end
end

-- ============================== The heart ==============================

-- Whether a ring may leave him now: standing or walking, and in the middle of a move only once he is nearly dead.
local function canRing(boss: TBody, share: number): boolean
	if boss.Run or boss.Turn or not canBreak(boss) then return false end
	return not boss.IsBusy or share < Tune.LATE
end

-- His heart's rings, each on one of its beats (BossesCore.HeartBeat); one he cannot throw waits for the next beat.
local function stepHeart(boss: TBody, rex: TRex, now: number, position: vector, share: number)
	local beat = BossesCore.HeartBeat(boss.Kit, share)
	if now < rex.PullUntil then
		rex.RingAt = rex.PullUntil + beat * BossesCore.BEATS_PER_RING / 2
		return
	end
	if now < rex.RingAt - Tune.RING_WARNED then return end
	if not canRing(boss, share) then
		rex.RingAt += beat
		return
	end

	-- Where he will be as it leaves him: he walks on under it.
	local warned = rex.RingAt - now
	local walked = if boss.IsBusy then vector.zero else EnemyWorld:get(boss.Entity, Components.Velocity) or vector.zero
	local flat = position + vector.create(walked.x, 0, walked.z) * warned
	local center = vector.create(flat.x, tools.FloorAt(flat.x, flat.z, position.y), flat.z)
	throwRing(boss, center, warned)
	tools.Schedule(boss, rex.RingAt, function()
		tellBeat(boss, center)
	end)
	rex.RingAt += beat * BossesCore.BEATS_PER_RING
end

-- ============================== The ambush ==============================

-- Up through the floor at his spot, its circle warned of first, his club slammed down behind him.
local function comeUp(boss: TBody, ambush: TAmbush, now: number)
	local options = ambush.Options
	local armor = (boss.Kit :: any).Armor :: TData.TEnemyArmor
	local at, yaw = options.At, options.Yaw
	local entity = boss.Entity
	local upAt = now + Tune.BURST_WARNED
	local clipAt = upAt - armor.BurstOut
	EnemyWorld:set(entity, Components.Yaw, yaw)
	EnemyWorld:set(entity, Components.Immunity, Tune.UNDER_IMMUNITY)
	EnemyWorld:add(entity, Tags.Submerged)
	EnemiesSpatialHash:Remove(entity)
	tools.SetBusy(boss, 1, clipAt + armor.BurstLength)
	boss.NextThinkAt = clipAt + armor.BurstLength

	tools.FireMove(boss, EBossMoves.Surface, 0, at, at, Tune.BURST_WARNED)
	EnemyAttacksService.Telegraph(entity, Tune.BURST, at, 0, Tune.BURST_WARNED)
	tools.Schedule(boss, clipAt, function()
		tools.FireMove(boss, EBossMoves.Burst, options.Piece, at, at, yaw)
	end)
	tools.Schedule(boss, upAt, function()
		EnemyWorld:remove(entity, Tags.Submerged)
		EnemiesSpatialHash:AddAABB(entity, at, EnemyWorld:get(entity, Components.HalfExtents) :: vector)
		tools.Place(boss, at, yaw)
		EnemyWorld:set(entity, Components.Immunity, Tune.RISE_IMMUNITY)
		ambush.IsUp = true
		ambush.EndsAt = TimeCore.EnemyClock + options.Seconds
		local club = spotAlong(at, yaw + math.pi, Tune.CLUB_BEHIND)
		EnemyAttacksService.Telegraph(entity, Tune.CLUB, club, 0, armor.BurstSlam - armor.BurstOut)
	end)
end

-- Back into the floor where he stands, and gone once he is under it.
local function goUnder(
	boss: TBody,
	rex: TRex,
	ambush: TAmbush,
	now: number,
	position: vector,
	yaw: number,
	isCracked: boolean
)
	local entity = boss.Entity
	local armor = rex.Armor
	local options = ambush.Options
	ambush.IsLeaving = true
	tools.Cancel(boss)
	rex.Swing, rex.Breath = nil, nil
	table.clear(rex.Rows)
	EnemyWorld:set(entity, Components.Immunity, Tune.UNDER_IMMUNITY)
	EnemyWorld:set(entity, Components.Velocity, vector.zero)
	tools.SetBusy(boss, math.max(boss.LastIndex, 1), math.huge)
	if isCracked then
		wear(boss, options.Piece, BossesCore.ARMOR_CRACKED)
		tools.FireMove(boss, EBossMoves.ArmorCrack, options.Piece, position, position, 0)
	end
	tools.FireMove(boss, EBossMoves.GoUnder, options.Piece, position, position, yaw)
	tools.Schedule(boss, now + armor.UnderAt, function()
		EnemyWorld:add(entity, Tags.Submerged)
		EnemiesSpatialHash:Remove(entity)
	end)
	tools.Schedule(boss, now + armor.UnderLength, function()
		EnemiesService.Remove(entity, true)
	end)

	local left = if isCracked then 0 else EnemyWorld:get(entity, Components.CurrentHealth) or 0
	if isCracked and options.OnCracked then options.OnCracked() end
	options.OnEnded(isCracked, left, EnemiesService.AmbushDamage(entity))
end

local function stepAmbush(boss: TBody, rex: TRex, ambush: TAmbush, now: number, position: vector, yaw: number)
	if not ambush.IsUp or ambush.IsLeaving then return end
	-- He cannot die in it: 1 is what the blow that cracked it left him (EnemiesService).
	local isCracked = (EnemyWorld:get(boss.Entity, Components.CurrentHealth) or 0) <= 1
	local over = now - ambush.EndsAt
	local isOver = over >= 0 and not boss.IsBusy or over >= Tune.AMBUSH_OVERTIME
	if not isCracked and not isOver and not ambush.IsWanted then return end
	goUnder(boss, rex, ambush, now, position, yaw, isCracked)
end

-- ============================== What BossService calls ==============================

-- What is kept of `entity`, taken on as it comes: its armor as it was told to wear it (EnemiesService.SetState). nil for a
-- boss with none.
function crystalRex.New(entity: any, kit: TData.TEnemyBoss, options: TAmbushOptions?): TRex?
	local armor = kit.Armor
	if not armor then return nil end
	local state = EnemiesService.GetState(entity)
	local broken = 0
	while broken < PIECES and BossesCore.ArmorOf(state, broken + 1) == BossesCore.ARMOR_STUMP do
		broken += 1
	end
	return {
		Armor = armor,
		Broken = if options then 0 else broken,
		FellAt = nil,
		Slide = nil,
		IsHeartOpen = state >= BossesCore.HEART_OPEN,
		RingAt = 0,
		PullUntil = 0,
		Swing = nil,
		Breath = nil,
		Shards = {},
		Rows = {},
		StungAt = {},
		Ambush = if options
			then { Options = options, IsUp = false, EndsAt = math.huge, IsWanted = false, IsLeaving = false }
			else nil,
	}
end

function crystalRex.ComeUp(boss: TBody)
	local rex = boss.Rex
	local ambush = if rex then rex.Ambush else nil
	if ambush then comeUp(boss, ambush, TimeCore.EnemyClock) end
end

-- An ambush is to end now: he goes under as soon as he is up.
function crystalRex.EndAmbush(boss: TBody)
	local rex = boss.Rex
	local ambush = if rex then rex.Ambush else nil
	if ambush then ambush.IsWanted = true end
end

function crystalRex.IsAmbush(rex: TRex?): boolean
	return rex ~= nil and rex.Ambush ~= nil
end

-- Whether `attack` is one of his now: an ambush's one move, else by how many of his pieces are off.
function crystalRex.IsOpen(rex: TRex?, attack: TData.TEnemyAttack): boolean
	if not rex then return true end
	local ambush = rex.Ambush
	if ambush then return attack.AnimationName == AMBUSH_MOVES[ambush.Options.Piece] end
	local range = attack.Broken
	return not range or (rex.Broken >= range[1] and rex.Broken <= range[2])
end

-- His rests and cooldowns as shares of a boss's own, by how many of his pieces are off.
function crystalRex.Rest(rex: TRex?): number
	return if rex then rex.Armor.Rest[rex.Broken + 1] else 1
end

function crystalRex.Cooldown(rex: TRex?, attack: TData.TEnemyAttack): number
	return if crystalRex.IsAmbush(rex) then Tune.AMBUSH_REST else attack.Cooldown
end

-- A frame of him, before BossService moves him or picks his next move.
function crystalRex.Step(boss: TBody, rex: TRex, now: number, position: vector, yaw: number, share: number)
	local ambush = rex.Ambush
	if ambush then
		stepAmbush(boss, rex, ambush, now, position, yaw)
	else
		stepArmor(boss, rex, now, position, yaw, share)
	end

	stepSlide(boss, rex, now)
	local swing = rex.Swing
	if swing then
		local elapsed = now - swing.StartedAt
		tools.Place(boss, swing.Position, swing.Yaw + BossesCore.SwingYaw(elapsed / swing.Tempo))
		if elapsed >= swing.Length then
			tools.Place(boss, swing.Position, swing.Yaw)
			rex.Swing = nil
		end
	end
	local breath = rex.Breath
	if breath then stepBreath(boss, rex, breath, now) end
	stepRows(boss, rex, now)
	if rex.IsHeartOpen and not rex.FellAt then stepHeart(boss, rex, now, position, share) end
end

return crystalRex
