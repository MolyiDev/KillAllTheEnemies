-- The mummies' moves as this client draws them, timed off each body's warning (TelegraphController.OnShown names its
-- caster) and its wind-up (AttackStarted): the Falcon Diver's flight tilted on its body (rearing, diving head first in
-- a corkscrew, crumpling dazed, climbing, banking round its circle), its slam, daze and climb; the Sarcophagus Guard's
-- charge kicking up the floor and skidding; the Cursed Priest's orb flown off its staff; the Stone Colossus's stamp
-- and its throw (its rock hauled out of the floor on its fist, carried by the clip's own arm (colossusThrow), flown and
-- thrown apart on its warning).
-- Its effects are mummyFx's. Stepped by EnemiesController on the enemy clock, so a held match holds them; what it
-- needs of a body comes through Bind, as EnemiesController requires this.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
-- Up through PlayerScripts (this module runs there), the copy that runs (see HudController).
local CameraController = require(script.Parent.Parent.Parent.GlobalClient.Controllers.CameraController)
local colossusThrow = require(script.Parent.colossusThrow)
local mummyFx = require(script.Parent.mummyFx)
local fxLater = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxLater)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TelegraphCore = require(ReplicatedStorage.Shared.Core.TelegraphCore)
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)
local TData = require(ReplicatedStorage.Types.TData)

local mummyMoves = {}

-- What it reads off a body and plays on it, from EnemiesController.
export type THooks = {
	-- The body's ground CFrame as drawn (its Position in the air for a flier), nil when it is not drawn.
	CFrameOf: (instanceId: number) -> CFrame?,
	-- A bone of its rig, as drawn this frame, nil when the rig is not posed (far, parked) or has no such bone.
	BoneOf: (instanceId: number, name: string) -> CFrame?,
	PlayClip: (instanceId: number, name: string, isLooped: boolean) -> (),
	StopClip: (instanceId: number, name: string) -> (),
	-- Its type's sound `name` (TEnemySounds.Group) from `at`, in place of the one it is making.
	Say: (instanceId: number, name: string, at: Vector3) -> (),
}

local Tune = table.freeze({
	-- A flier as drawn (its angles in degrees, + leaning forward): tilted round its chest, CHEST up from its feet.
	CHEST = 2.6,
	-- Its cruise: leaned into its flight, bobbing BOB studs at BOB_SPEED radians a second, banked into its turns by
	-- BANK_PER_RATE degrees for each radian a second it turns, at most BANK_MAX.
	CRUISE_LEAN = 14,
	BOB = 0.45,
	BOB_SPEED = 1.8,
	BANK_PER_RATE = 22,
	BANK_MAX = 32,
	-- Its Pounce: reared back nose up through the wind-up, then head first down its dive inside the first DIVE_TURN of
	-- it, aimed down the line to its mark (DIVE_MIN to DIVE_MAX under level, past the 90 that lays it flat), turning
	-- DIVE_SPIN round its own length by SPIN_END of the way; from TALONS_AT it swings its talons ahead under it, as a
	-- falcon strikes, to TALONS at the slam.
	REAR = -24,
	DIVE_MIN = 40,
	DIVE_MAX = 75,
	DIVE_TURN = 0.22,
	DIVE_SPIN = 360,
	SPIN_END = 0.8,
	TALONS_AT = 0.82,
	TALONS = 15,
	-- Slammed down: pitched CRUMPLE forward, settling, and wobbling WOBBLE either side WOBBLE_SPEED radians a second.
	CRUMPLE = 30,
	CRUMPLE_SETTLE = 7,
	WOBBLE = 9,
	WOBBLE_SPEED = 9,
	-- Climbing back up for CLIMB_SECONDS, leaned into it.
	CLIMB = 24,
	CLIMB_SECONDS = 0.8,
	-- How fast its drawn angles follow what they should be (a share a second, exponential).
	FOLLOW = 16,
	-- Wind off it as it dives, every WIND_EVERY seconds.
	WIND_EVERY = 0.05,
	-- A charge: a kick every KICK_EVERY of its run; its lid's foot LID_AHEAD ahead of its feet, LID_UP up.
	KICK_EVERY = 0.06,
	LID_AHEAD = 1.6,
	LID_UP = 0.4,
	-- The Priest's crystals sit this far up its staff's bone; with no posed rig, this far over its feet.
	STAFF_TIP = 2.2,
	STAFF_FALLBACK_UP = 6.5,
	-- A slam or stamp felt by the camera: SHAKE at its middle, gone FELT studs off.
	SLAM_SHAKE = 1.1,
	STOMP_SHAKE = 1.6,
	SHAKE_ROUGHNESS = 9,
	SHAKE_SECONDS = 0.28,
	FELT = 36,
	-- The Colossus's rock: the smash, each stamp of its stride and its landing felt as these; its arc's peak at least
	-- ROCK_PEAK_MIN, ROCK_PEAK_SHARE of its way; tumbling ROCK_SPIN turns a second.
	SMASH_SHAKE = 1.0,
	STAMP_SHAKE = 0.45,
	ROCK_SHAKE = 1.5,
	ROCK_PEAK_MIN = 4,
	ROCK_PEAK_SHARE = 0.22,
	ROCK_SPIN = 1.4,
	-- Its middle over the floor as it comes down on it (about its half height, so it lands on its foot).
	ROCK_REST = 2.4,
	-- On the fist its light grows from GLOW_FROM to GLOW_TO (squared on the way from the smash to the release) and
	-- its seams beat open on a quickening beat (OPEN_BEAT_FROM a second, faster by OPEN_BEAT_RAMP each second), up to
	-- OPEN of the most at the release; it flies at GLOW_FLY, its seams OPEN_FLY open. Sand pours off it for POUR_FOR
	-- seconds of the clip after the smash.
	GLOW_FROM = 0.2,
	GLOW_TO = 2.2,
	GLOW_FLY = 1.8,
	OPEN = 0.9,
	OPEN_FLY = 0.45,
	OPEN_BEAT_FROM = 1.5,
	OPEN_BEAT_RAMP = 6,
	POUR_FOR = 0.45,
	POUR_EVERY = 0.07,
})

local HIDDEN = CFrame.new(0, -500, 0)

local hooks: THooks? = nil
local calls: fxLater.TCalls = {}
local clock = 0

-- A flier's dive in progress: its Pounce and when its wind-up began (enemy clock).
type TDive = { Attack: TData.TEnemyAttack, StartAt: number }
local dives: { [number]: TDive } = {}
-- Where each flier's dive lands (its warning's middle), from its warning shown.
local marks: { [number]: Vector3 } = {}
-- Each flier's drawn angles (radians), last yaw and bank, followed frame to frame.
type TTilt = { Pitch: number, Roll: number, Yaw: number?, Bank: number }
local tilts: { [number]: TTilt } = {}
-- A charge in progress: its run's start and end (enemy clock), its way and speed, its next kick, and whether it has
-- skidded.
type TRush = {
	RunAt: number,
	EndAt: number,
	Direction: Vector3,
	Speed: number,
	KickAt: number,
	HasSkidded: boolean,
	IsRunning: boolean,
}
local rushes: { [number]: TRush } = {}
-- Divers whose wind streams off them, until when.
local windUntil: { [number]: number } = {}
local windAt = 0
-- A Colossus's throw: its rock, when its wind-up began and how fast its clip plays, where it lands and its warning's
-- radius, the enemy clock it lands at; while on the fist (`throws`, by its thrower) the frame it was last drawn at and
-- when sand next pours off it; once let go (`flights`), where it left from, its arc's peak, its tumble and the clock
-- it left at.
type TThrow = {
	Rock: mummyFx.TRock,
	StartAt: number,
	Speed: number,
	Center: Vector3,
	Radius: number,
	LandAt: number,
	Last: CFrame?,
	PourAt: number,
	From: CFrame,
	Peak: number,
	Axis: Vector3,
	FlyAt: number,
}
local throws: { [number]: TThrow } = {}
local flights: { TThrow } = {}

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- A blow at `at` felt by this camera, `strength` at its middle.
local function shake(at: Vector3, strength: number)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local distance = (camera.Focus.Position - at).Magnitude
	if distance >= Tune.FELT then return end
	local share = 1 - distance / Tune.FELT
	CameraController.Shake(strength * share * share, Tune.SHAKE_ROUGHNESS, Tune.SHAKE_SECONDS)
end

function mummyMoves.Bind(given: THooks)
	hooks = given
end

-- The attack of `enemyData` a warning of `kind` and `size` was shown for: its shape's kind, and its size unless a run
-- cut it to the floor it has (a Line's).
function mummyMoves.AttackOf(enemyData: TData.TEnemy, kind: number, size: number): TData.TEnemyAttack?
	for _, attack in enemyData.Attacks do
		if attack.Kind == "Melee" or attack.Kind == "Wrap" then continue end
		local shape, shapeSize = TelegraphCore.ShapeOf(attack)
		if shape == kind and (kind == ETelegraphs.Line or math.abs(shapeSize - size) < 0.01) then return attack end
	end

	return nil
end

-- Body `instanceId` (of `enemyData`) began attack `attack`'s wind-up now: a flier's Pounce is its dive.
function mummyMoves.AttackStarted(instanceId: number, enemyData: TData.TEnemy, attack: TData.TEnemyAttack)
	if not enemyData.Flight or attack.Kind ~= "Pounce" then return end
	dives[instanceId] = { Attack = attack, StartAt = clock }
end

-- Whether flier `instanceId` is in its Pounce: rearing, diving, dazed or climbing.
function mummyMoves.IsDiving(instanceId: number): boolean
	return dives[instanceId] ~= nil
end

-- A falcon's dive onto its warning at `center`: wind off it as it comes down, the slam, its daze and its climb.
local function dive(instanceId: number, enemyData: TData.TEnemy, attack: TData.TEnemyAttack, center: Vector3)
	local delay = attack.Delay
	local leave = delay * (attack.LeaveShare or 0.3)
	local stun = attack.StunSeconds or 0
	local height = EnemiesCore.AimShape(enemyData).y
	local scale = math.clamp(height / 5, 0.8, 1.6)
	fxLater.Add(calls, clock + leave, function()
		windUntil[instanceId] = clock + (delay - leave)
	end)
	fxLater.Add(calls, clock + delay, function()
		mummyFx.Slam(center, scale)
		shake(center, Tune.SLAM_SHAKE)
		if stun <= 0 then return end
		mummyFx.Daze(center + Vector3.yAxis * (height + 0.5), stun)
		local given = hooks
		if not given then return end
		given.PlayClip(instanceId, "Stun", true)
		given.Say(instanceId, "Daze", center)
	end)
	if stun <= 0 then return end
	fxLater.Add(calls, clock + delay + stun, function()
		mummyFx.Climb(center)
		local given = hooks
		if not given then return end
		given.StopClip(instanceId, "Stun")
		given.PlayClip(instanceId, "TakeOff", false)
		given.Say(instanceId, "TakeOff", center)
	end)
end

-- Where body `instanceId`'s staff holds its crystals now.
local function staffTip(instanceId: number): Vector3?
	local given = hooks
	if not given then return nil end
	local bone = given.BoneOf(instanceId, "Staff")
	if bone then return bone.Position + bone.UpVector * Tune.STAFF_TIP end
	local cf = given.CFrameOf(instanceId)
	return if cf then cf.Position + Vector3.yAxis * Tune.STAFF_FALLBACK_UP + cf.LookVector * -1.2 else nil
end

-- The Colossus `casterId` winds up its `attack`, a rock thrown onto its warning at `center` (`radius` out): its fist
-- through the floor at the clip's smash and each foot of its stride stamped down, timed off its clip's own beats as
-- the clip plays (stretched so its release lands at ThrowShare of the wind-up: EnemiesController); the rock itself is
-- carried, let go and landed in stepThrows.
local function throwRock(casterId: number, attack: TData.TEnemyAttack, center: Vector3, radius: number)
	local held = throws[casterId]
	if held then
		throws[casterId] = nil
		mummyFx.FreeRock(held.Rock)
	end
	local rock = mummyFx.TakeRock()
	if not rock then return end
	local share = attack.ThrowShare or 0.5
	local speed = (attack.ClipImpact or EnemiesCore.ATTACK_CLIP_IMPACT) / math.max(attack.Delay * share, 0.05)
	throws[casterId] = {
		Rock = rock,
		StartAt = clock,
		Speed = speed,
		Center = center,
		Radius = radius,
		LandAt = clock + attack.Delay,
		Last = nil,
		PourAt = 0,
		From = CFrame.identity,
		Peak = 0,
		Axis = Vector3.xAxis,
		FlyAt = 0,
	}

	local function onFloor(offset: Vector3, run: (Vector3) -> (), strength: number)
		local given = hooks
		local cf = if given then given.CFrameOf(casterId) else nil
		if not cf then return end
		local at = cf:PointToWorldSpace(offset)
		run(at)
		shake(at, strength)
	end
	fxLater.Add(calls, clock + colossusThrow.SMASH / speed, function()
		onFloor(colossusThrow.FIST, mummyFx.Smash, Tune.SMASH_SHAKE)
	end)
	fxLater.Add(calls, clock + colossusThrow.STEP_DOWN / speed, function()
		onFloor(colossusThrow.LEFT_FOOT, mummyFx.Stamp, Tune.STAMP_SHAKE)
	end)
	fxLater.Add(calls, clock + colossusThrow.FOLLOW_DOWN / speed, function()
		onFloor(colossusThrow.RIGHT_FOOT, mummyFx.Stamp, Tune.STAMP_SHAKE)
	end)
end

-- Crowd body `casterId` (of `enemyData`) showed a warning for its `attack`: what it throws, dives or runs down there.
function mummyMoves.Shown(
	casterId: number,
	enemyData: TData.TEnemy,
	attack: TData.TEnemyAttack,
	kind: number,
	center: Vector3,
	yaw: number,
	size: number,
	seconds: number
)
	if attack.Thrown == "Rock" then
		throwRock(casterId, attack, center, size)
	elseif attack.Thrown == "Orb" then
		local share = attack.ThrowShare or 0.5
		-- The curse gathers on its crystal through the wind-up, following the staff as the clip lifts it.
		mummyFx.Charge(function()
			return staffTip(casterId)
		end, attack.Delay * share)
		fxLater.Add(calls, clock + attack.Delay * share, function()
			local from = staffTip(casterId)
			if from then mummyFx.Orb(from, center, attack.Delay * (1 - share), size) end
		end)
	elseif attack.Kind == "Pounce" and enemyData.Flight then
		marks[casterId] = center
		dive(casterId, enemyData, attack, center)
	elseif attack.Kind == "Charge" and kind == ETelegraphs.Line then
		local runAt = clock + attack.Delay
		local way = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
		rushes[casterId] = {
			RunAt = runAt,
			EndAt = clock + seconds,
			Direction = way,
			Speed = attack.Speed or 0,
			KickAt = runAt,
			HasSkidded = false,
			IsRunning = false,
		}
		-- Its feet stamping as it lowers the lid, half way into the wind-up.
		fxLater.Add(calls, clock + attack.Delay * 0.5, function()
			local given = hooks
			local cf = if given then given.CFrameOf(casterId) else nil
			if not cf then return end
			mummyFx.Kick(cf.Position, way, cf.Position + way * Tune.LID_AHEAD + Vector3.yAxis * Tune.LID_UP)
		end)
	elseif attack.Kind == "Shockwave" then
		fxLater.Add(calls, clock + attack.Delay, function()
			mummyFx.Stomp(center, size)
			shake(center, Tune.STOMP_SHAKE)
		end)
	end
end

-- `cf` (flier `instanceId`'s ground CFrame) tilted as it flies, `dt` of enemy time since the last frame: leaned and
-- banked in its cruise, reared, diving, crumpled or climbing through its Pounce.
function mummyMoves.Tilt(instanceId: number, cf: CFrame, dt: number): CFrame
	local tilt = tilts[instanceId]
	if not tilt then
		tilt = { Pitch = math.rad(Tune.CRUISE_LEAN), Roll = 0, Yaw = nil, Bank = 0 }
		tilts[instanceId] = tilt
	end

	-- Banked by how fast it turns, from its yaw (the CFrame's Z is its way).
	local look = cf.ZVector
	local yaw = math.atan2(look.X, look.Z)
	local lastYaw = tilt.Yaw
	tilt.Yaw = yaw
	if lastYaw and dt > 0 then
		local rate = ((yaw - lastYaw + math.pi) % (2 * math.pi) - math.pi) / dt
		local bank = math.clamp(-rate * Tune.BANK_PER_RATE, -Tune.BANK_MAX, Tune.BANK_MAX)
		tilt.Bank += (math.rad(bank) - tilt.Bank) * (1 - math.exp(-dt * 6))
	end

	local pitch = math.rad(Tune.CRUISE_LEAN)
	local roll = tilt.Bank
	local spin = 0
	local bob = math.sin(clock * Tune.BOB_SPEED + instanceId) * Tune.BOB
	local isSnapped = false
	local current = dives[instanceId]
	if current then
		local attack = current.Attack
		local t = clock - current.StartAt
		local delay = attack.Delay
		local leave = delay * (attack.LeaveShare or 0.3)
		local stun = attack.StunSeconds or 0
		if t < leave then
			pitch = math.rad(Tune.REAR) * smooth(t / leave)
			bob = 0
		elseif t < delay then
			local s = (t - leave) / math.max(delay - leave, 1e-3)
			-- Head first down the line to its mark, steeper as it closes (the server carries it level at one pace
			-- while its height falls faster and faster).
			local down = Tune.DIVE_MIN
			local mark = marks[instanceId]
			if mark then
				local at = cf.Position
				local flat = Vector2.new(mark.X - at.X, mark.Z - at.Z).Magnitude
				down = math.clamp(math.deg(math.atan2(at.Y - mark.Y, flat)), Tune.DIVE_MIN, Tune.DIVE_MAX)
			end
			local dived = Tune.REAR + (90 + down - Tune.REAR) * smooth(s / Tune.DIVE_TURN)
			local talons = smooth((s - Tune.TALONS_AT) / (1 - Tune.TALONS_AT))
			pitch = math.rad(dived + (Tune.TALONS - dived) * talons)
			local spun = math.min(s / Tune.SPIN_END, 1)
			spin = math.rad(Tune.DIVE_SPIN) * spun * spun
			roll, bob, isSnapped = 0, 0, true
		elseif t < delay + stun then
			local since = t - delay
			pitch = math.rad(Tune.CRUMPLE) * math.exp(-since * Tune.CRUMPLE_SETTLE)
			roll = math.rad(Tune.WOBBLE) * math.sin(since * Tune.WOBBLE_SPEED)
			bob = 0
			-- The blow lands in one frame: the crumple is not eased into.
			isSnapped = since < 0.05
		elseif t < delay + stun + Tune.CLIMB_SECONDS then
			pitch = math.rad(Tune.CLIMB)
			bob = 0
		else
			dives[instanceId] = nil
			marks[instanceId] = nil
		end
	end

	if isSnapped then
		tilt.Pitch, tilt.Roll = pitch, roll
	else
		local follow = 1 - math.exp(-dt * Tune.FOLLOW)
		tilt.Pitch += (pitch - tilt.Pitch) * follow
		tilt.Roll += (roll - tilt.Roll) * follow
	end

	local chest = Tune.CHEST
	return cf
		* CFrame.new(0, bob + chest, 0)
		* CFrame.Angles(tilt.Pitch, 0, tilt.Roll)
		* CFrame.Angles(0, spin, 0)
		* CFrame.new(0, -chest, 0)
end

-- Body `instanceId` gone: what was kept for it goes.
function mummyMoves.Forget(instanceId: number)
	dives[instanceId] = nil
	marks[instanceId] = nil
	tilts[instanceId] = nil
	rushes[instanceId] = nil
	windUntil[instanceId] = nil
	-- A rock still on its fist falls apart where it is; one in the air flies on.
	local held = throws[instanceId]
	if held then
		throws[instanceId] = nil
		if held.Last then
			mummyFx.DropRock(held.Rock)
		else
			mummyFx.FreeRock(held.Rock)
		end
	end
end

-- Each charge's kicks and skid, at its body as drawn.
local function stepRushes(given: THooks)
	for instanceId, rush in rushes do
		if clock < rush.RunAt then continue end
		local cf = given.CFrameOf(instanceId)
		if not cf then
			rushes[instanceId] = nil
			continue
		end

		local feet = cf.Position
		local direction = rush.Direction
		local lid = feet + direction * Tune.LID_AHEAD + Vector3.yAxis * Tune.LID_UP
		if clock < rush.EndAt then
			if not rush.IsRunning then
				rush.IsRunning = true
				given.PlayClip(instanceId, "Run", true)
				-- From half way along its run: a sound is put down once.
				given.Say(instanceId, "Run", feet + direction * (rush.Speed * (rush.EndAt - clock) / 2))
			end
			if clock < rush.KickAt then continue end
			rush.KickAt = clock + Tune.KICK_EVERY
			mummyFx.Kick(feet, direction, lid)
			mummyFx.Wind(feet + Vector3.yAxis * 2.5 - direction, -direction)
			continue
		end

		rushes[instanceId] = nil
		given.StopClip(instanceId, "Run")
		given.PlayClip(instanceId, "Skid", false)
		given.Say(instanceId, "Skid", feet)
		mummyFx.Skid(feet, direction, lid)
	end
end

-- The rock's frame on its thrower's fist `clipAt` seconds into the Throw clip, about its ground frame (the clip's own
-- arm: colossusThrow.TRACK, one sample each STEP from the smash).
local function onFist(clipAt: number): CFrame
	local track = colossusThrow.TRACK
	local at = math.clamp((clipAt - colossusThrow.SMASH) / colossusThrow.STEP, 0, #track - 1)
	local index = math.floor(at)
	local from = track[index + 1]
	local to = track[math.min(index + 2, #track)]
	return from:Lerp(to, at - index)
end

-- Each rock on its thrower's fist (drawn only where the clip plays: a body not animated holds nothing up), and let go
-- at the clip's release onto its arc from where it was last drawn.
local function stepThrows(given: THooks)
	local span = colossusThrow.RELEASE - colossusThrow.SMASH
	for casterId, held in throws do
		local clipAt = (clock - held.StartAt) * held.Speed
		if clipAt < colossusThrow.SMASH then continue end
		local cf = given.CFrameOf(casterId)
		if clipAt < colossusThrow.RELEASE then
			if not cf or not given.BoneOf(casterId, "ArmRight") then
				mummyFx.PlaceRock(held.Rock, HIDDEN, 0, 0)
				held.Last = nil
				continue
			end
			local u = (clipAt - colossusThrow.SMASH) / span
			local since = clock - held.StartAt - colossusThrow.SMASH / held.Speed
			local beat = 0.5
				+ 0.5
					* math.sin(2 * math.pi * (Tune.OPEN_BEAT_FROM * since + 0.5 * Tune.OPEN_BEAT_RAMP * since * since))
			local placed = cf * onFist(clipAt)
			mummyFx.PlaceRock(
				held.Rock,
				placed,
				Tune.OPEN * u * u * (0.4 + 0.6 * beat),
				Tune.GLOW_FROM + (Tune.GLOW_TO - Tune.GLOW_FROM) * u * u
			)
			held.Last = placed
			if clipAt < colossusThrow.SMASH + Tune.POUR_FOR and clock >= held.PourAt then
				held.PourAt = clock + Tune.POUR_EVERY
				mummyFx.Pour(placed.Position)
			end
			continue
		end

		-- Let go: from where it was drawn last, or where the clip lets it go off a body not drawn holding it.
		throws[casterId] = nil
		local from = held.Last
			or (if cf then cf * colossusThrow.TRACK[#colossusThrow.TRACK] else nil)
			or CFrame.new(held.Center + Vector3.yAxis * 12)
		local way = (held.Center - from.Position) * Vector3.new(1, 0, 1)
		held.From = from
		held.Peak = math.max(Tune.ROCK_PEAK_MIN, way.Magnitude * Tune.ROCK_PEAK_SHARE)
		held.Axis = if way.Magnitude > 1e-3 then way.Unit:Cross(Vector3.yAxis) else Vector3.xAxis
		held.FlyAt = clock
		mummyFx.Release(held.Rock, from.Position)
		table.insert(flights, held)
	end
end

-- Each rock in the air on its arc, tumbling forward, and down on its warning as the server's wind-up ends.
local function stepFlights()
	for i = #flights, 1, -1 do
		local flight = flights[i]
		local u = (clock - flight.FlyAt) / math.max(flight.LandAt - flight.FlyAt, 0.05)
		if u < 1 then
			local from = flight.From
			local at = from.Position:Lerp(flight.Center + Vector3.yAxis * Tune.ROCK_REST, u)
				+ Vector3.yAxis * (flight.Peak * 4 * u * (1 - u))
			local turn = CFrame.fromAxisAngle(flight.Axis, -2 * math.pi * Tune.ROCK_SPIN * (clock - flight.FlyAt))
			mummyFx.PlaceRock(flight.Rock, CFrame.new(at) * turn * from.Rotation, Tune.OPEN_FLY, Tune.GLOW_FLY)
			continue
		end
		flights[i] = flights[#flights]
		flights[#flights] = nil
		mummyFx.LandRock(flight.Rock, flight.Center, flight.Radius)
		shake(flight.Center, Tune.ROCK_SHAKE)
	end
end

-- Once a frame: `dt` of enemy time (0 while held).
function mummyMoves.Step(dt: number)
	clock += dt
	fxLater.Step(calls, clock)
	local given = hooks
	if not given or dt <= 0 then return end
	if next(rushes) ~= nil then stepRushes(given) end
	if next(throws) ~= nil then stepThrows(given) end
	if #flights > 0 then stepFlights() end
	if next(windUntil) == nil or clock < windAt then return end
	windAt = clock + Tune.WIND_EVERY
	for instanceId, untilAt in windUntil do
		local cf = given.CFrameOf(instanceId)
		if clock >= untilAt or not cf then
			windUntil[instanceId] = nil
			continue
		end
		mummyFx.Wind(cf.Position + Vector3.yAxis * Tune.CHEST, Vector3.yAxis)
	end
end

-- Everything let go (the match over).
function mummyMoves.Clear()
	table.clear(calls)
	table.clear(dives)
	table.clear(marks)
	table.clear(tilts)
	table.clear(rushes)
	table.clear(windUntil)
	for _, held in throws do
		mummyFx.FreeRock(held.Rock)
	end
	table.clear(throws)
	for _, flight in flights do
		mummyFx.FreeRock(flight.Rock)
	end
	table.clear(flights)
end

return mummyMoves
