-- The Boulder Run (EventsService/Kinds/Boulder) as this client draws it (EventsController.Boulder feeds it the
-- server's word, and `Assets/effects/boulderrun` films it through this module): the floor trembling and breaking open
-- where it heaves up, its eyes coming on and its mouth roaring; rolling as the server streams it (carried on between
-- words and eased in), turning under a face that looks where it goes and at who it hunts, its molten core glowing
-- through its stones hotter the faster it goes, smoke gathering off its front and sides with its speed as far as it
-- flattens (BoulderRunCore.Smoke), dust and rubble kicked up behind it; skidding round turns (dust and
-- grit off its outer side, a squint); flattening monsters (they are batted away whole, launches), growing a step with
-- a pop; striking walls and players; slamming into a wall (held a beat as it strikes, a crash, the floor broken) and
-- stunned (swaying, its eyes rolling, golden pixels circling over it), then shaking it off, turning on its prey with a
-- roar and spinning its rock in place before it launches, enraged; and at its end cracking white-hot and bursting into its stones and a geyser of
-- Gold and Gems (gemDrillFx's jackpot), coins thrown to every player. The boulder is boulderRunPieces (its model, whose
-- stones move: loose as it comes up, shut with a flare as it roars, rattling with its speed, gulping on a squash,
-- bulging as it grows, knocked loose by a blow and split open on a quickening beat as it cracks), its effects
-- boulderRunFx; the thrown stones are meteorFx's. What the HUD's panel draws of it is Bar.
--
-- What the world round it does (the camera, words and figures, coins, the bodies batted away, a player's body) comes
-- through Context, which the controller fills and a film fakes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local boulderRunFx = require(script.Parent.boulderRunFx)
local boulderRunMark = require(script.Parent.boulderRunMark)
local boulderRunPieces = require(script.Parent.boulderRunPieces)
local boulderRunShape = require(script.Parent.boulderRunShape)
local gemDrillFx = require(script.Parent.gemDrillFx)
local meteorFx = require(script.Parent.meteorFx)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local BoulderRunCore = require(ReplicatedStorage.Shared.Core.BoulderRunCore)

local UP = Vector3.yAxis
local Roll = BoulderRunCore.Tune
-- Its cues, each a clip or a bag of takes under ReplicatedStorage.Sounds.Events, silent until it is there. BoulderRoll
-- and BoulderDizzy are Looped.
local EVENTS = "Events"

-- How it ended (Events.BoulderEnded), as EventsService/Kinds/Boulder numbers it.
local EOutcome = table.freeze({
	Burst = 0,
	Crumbled = 1,
	Gone = 2,
})

local Tune = table.freeze({
	-- Its rise: the floor trembles from the start (a beat every RUMBLE_EVERY), breaks open at CRATER_AT of it, and it
	-- comes up out of it from EMERGE_AT, overshooting and settling; its eyes come on at WAKE_AT and it roars.
	RUMBLE_EVERY = 0.11,
	CRATER_AT = 0.15,
	EMERGE_AT = 0.45,
	WAKE_AT = 0.8,
	-- Its middle moves at the server's word's speed, what it is off by eased in at FOLLOW a second, carried on at most
	-- CARRY seconds.
	FOLLOW = 14,
	CARRY = 0.25,
	-- Its face's way eased toward the way it rolls at FACE_RATE a second (rad), its pitch down FACE_DIP rad.
	FACE_RATE = 9,
	FACE_DIP = 0.12,
	-- A skid: turning faster than SKID_RATE rad a second, fast enough (SKID_SPEED of its top), at most every
	-- SKID_EVERY seconds; heard at most every SKID_HEARD.
	SKID_RATE = 1.1,
	SKID_SPEED = 0.35,
	SKID_EVERY = 0.07,
	SKID_HEARD = 0.45,
	-- Its heat: HEAT_IDLE still, HEAT_FAST more at full speed, all of it as it cracks; eased at HEAT_RATE.
	HEAT_IDLE = 0.18,
	HEAT_FAST = 0.62,
	HEAT_RATE = 4,
	-- A growth's pop: it swells GROW_POP of a step's radius over and springs back.
	GROW_POP = 2.2,
	GROW_DECAY = 7,
	GROW_FREQUENCY = 20,
	-- Its bob over its lumpy stones, studs at full speed.
	BOB = 0.18,
	-- Its face: the mouth snaps open on a squash (SQUASH_GAPE) and a roar, closing at GAPE_DECAY a second; startled
	-- (brows up) on a new target, settling at RAISE_DECAY.
	SQUASH_GAPE = 0.7,
	GAPE_DECAY = 5,
	RAISE_DECAY = 3,
	-- A word over it as it flattens this many or more at once.
	COMBO_WORD = 3,
	-- Its eyes come on over IGNITE seconds as it wakes, flickering FLICKER times a second (dim at FLICKER_DIM about
	-- a third of each).
	IGNITE = 0.35,
	FLICKER = 18,
	FLICKER_DIM = 0.25,
	-- Its brows tip furious by BROW_RAGE of its rage and startled by BROW_STARTLE of a raise (with a squint's all).
	BROW_RAGE = 0.5,
	BROW_STARTLE = 1.6,
	-- Its stones (studs as built, pushed out along their lines): LOOSE apart and rattling LOOSE_RATTLE as it comes up,
	-- shutting over the last SHUT of its rise before it wakes; rattling RATTLE at full speed (by its speed squared).
	LOOSE = 0.42,
	LOOSE_RATTLE = 0.16,
	SHUT = 0.12,
	RATTLE = 0.1,
	-- A swell: every stone thrown out this far and springing back (SWELL_DECAY, SWELL_FREQUENCY): its roar, a squash
	-- (more by the count flattened, to SQUASH_SWELL_MOST), a growth, a player run over, a wall.
	ROAR_SWELL = 0.3,
	SQUASH_SWELL = 0.1,
	SQUASH_SWELL_EACH = 0.25,
	SQUASH_SWELL_MOST = 0.28,
	GROW_SWELL = 0.6,
	HIT_SWELL = 0.3,
	BUMP_SWELL = 0.18,
	SWELL_DECAY = 8,
	SWELL_FREQUENCY = 15,
	-- A blow knocks the stones facing it loose this far (studs as built), settling at BLOW_DECAY: a player run over, a
	-- wall by how hard it struck.
	HIT_BLOW = 0.55,
	BUMP_BLOW = 0.7,
	BLOW_DECAY = 5,
	-- A squash, a growth: its heat flares this much and eases back.
	SQUASH_FLARE = 0.08,
	GROW_FLARE = 0.3,
	-- Cracking: its stones open to all of their reach by its end (on the crack's share to CRACK_POWER), breathing
	-- CRACK_BEAT of it on a beat quickening from CRACK_BEAT_FROM to CRACK_BEAT_TO a second, and rattling CRACK_RATTLE.
	CRACK_POWER = 1.4,
	CRACK_BEAT = 0.3,
	CRACK_BEAT_FROM = 3,
	CRACK_BEAT_TO = 14,
	CRACK_RATTLE = 0.08,
	-- Its mark is thrown out of its mouth (this far out of its middle along its face, and down) MARK_AFTER seconds
	-- into its roar.
	MARK_MOUTH = 0.9,
	MARK_MOUTH_DOWN = 0.3,
	MARK_AFTER = 0.15,
	-- A slam: its drawn place held HITSTOP seconds as it strikes; its stones knocked loose SLAM_BLOW toward the wall and
	-- swelled SLAM_SWELL; its heat flaring SLAM_FLARE; the view shaken SLAM_SHAKE (a lens punch SLAM_PUNCH near);
	-- CRASH! where it struck, STUNNED! over it STUNNED_AFTER later.
	HITSTOP = 0.09,
	SLAM_BLOW = 1.1,
	SLAM_SWELL = 0.5,
	SLAM_FLARE = 0.35,
	SLAM_SHAKE = 2.6,
	SLAM_PUNCH = 7,
	STUNNED_AFTER = 0.3,
	-- Stunned: swaying about its way WOBBLE rad at first, WOBBLE_REST by its end, WOBBLE_RATE times a second; its
	-- eyes rolling round EYE_ROLL times a second, dimmed to DAZED_LIT; its jaw hanging DAZED_GAPE; its heat sunk to
	-- DAZED_HEAT; its stones hanging loose DAZED_LOOSE. Golden pixels circle over it DIZZY_TURNS times a second,
	-- DIZZY_RING of its radius (and a stud) round, DIZZY_LIFT studs over its top, tipped DIZZY_TIP rad and wobbling,
	-- popping in over DIZZY_POP.
	WOBBLE = 0.22,
	WOBBLE_REST = 0.07,
	WOBBLE_RATE = 1.5,
	EYE_ROLL = 1.3,
	DAZED_LIT = 0.55,
	DAZED_GAPE = 0.45,
	DAZED_HEAT = 0.06,
	DAZED_LOOSE = 0.12,
	DIZZY_TURNS = 0.9,
	DIZZY_RING = 0.45,
	DIZZY_LIFT = 1.6,
	DIZZY_TIP = 0.28,
	DIZZY_POP = 0.3,
	-- Waking, REV seconds before its stun is over: it shakes the pixels off, turns to its prey (FACE_RATE), roars and
	-- spins its rock in place REV_SPIN rad a second (dust off its heel every REV_EVERY), white-hot and rattling; then
	-- launches. Enraged BoulderRunCore's RAGE_SECONDS after (no wall stuns it): its eyes red-hot, its heat RAGE_HEAT.
	REV = 0.75,
	REV_SPIN = 24,
	-- Of what it spins, the share counted as rolled: the stud bricks thrown off its heel (boulderRunFx.Run's rubble).
	REV_RUBBLE = 0.15,
	REV_EVERY = 0.05,
	REV_HEAT = 0.85,
	RAGE_HEAT = 0.7,
	LAUNCH_PUNCH = 3,
	-- Its stun's loop starts with STUNNED! over the pixels and fades out over DIZZY_FADE as it wakes (a loop stopped
	-- dead snaps).
	DIZZY_FADE = 0.25,
	-- The view's answer, within SHAKE_REACH studs, full within SHAKE_NEAR; a lens punch within PUNCH_NEAR. Rolling, a
	-- rumble within RUMBLE_NEAR at its speed.
	RISE_SHAKE = 1.6,
	WAKE_PUNCH = 3,
	BUMP_SHAKE = 1.4,
	HIT_SHAKE = 2.4,
	HIT_PUNCH = 6,
	GROW_SHAKE = 0.6,
	BURST_SHAKE = 2.4,
	BURST_PUNCH = 6,
	ROLL_SHAKE = 0.35,
	RUMBLE_NEAR = 28,
	SHAKE_NEAR = 18,
	SHAKE_REACH = 150,
	SHAKE_ROUGHNESS = 0.4,
	PUNCH_NEAR = 45,
	-- Its crack: shaking JITTER studs by its end, its mouth open wide; its stones thrown out at BURST_OUT and up at
	-- BURST_UP as it bursts.
	JITTER = 0.35,
	BURST_OUT = 30,
	BURST_UP = 34,
	-- Crumbled: its stones dropped out at CRUMBLE_OUT, up at CRUMBLE_UP.
	CRUMBLE_OUT = 10,
	CRUMBLE_UP = 12,
	-- The roll's loop: its Volume at ROLL_QUIET of its own at its slowest, all of it at full speed; pitch ROLL_LOW to
	-- ROLL_HIGH, lower the bigger it is (BIG_PITCH at its biggest).
	ROLL_QUIET = 0.35,
	ROLL_LOW = 0.7,
	ROLL_HIGH = 1.15,
	BIG_PITCH = 0.82,
	-- The Gems' figure stands this far over the Gold's.
	GEMS_LIFT = 3.5,
})

type TPhase = "Rising" | "Rolling" | "Cracking"

type TShown = {
	Phase: TPhase,
	-- The server's last word: where its feet were, its velocity, and when (its own clock).
	Feet: Vector3,
	Velocity: Vector3,
	HeardAt: number,
	-- Where it is drawn: its feet, its way and speed, its face's way, its rolled frame.
	Drawn: Vector3,
	Way: Vector3,
	Speed: number,
	FaceWay: Vector3,
	Turn: CFrame,
	Rolled: number,
	-- Its rise on its own clock: begun, and rolling at.
	RiseAt: number,
	RollsAt: number,
	RumbleAt: number,
	IsFloorBroken: boolean,
	IsEmerged: boolean,
	IsAwake: boolean,
	-- Its end on the game clock (its time up) and its crack on its own.
	CracksAt: number,
	CrackedAt: number?,
	CrackSeconds: number,
	Kills: number,
	Steps: number,
	Radius: number,
	GrewAt: number,
	-- Its stones' moments, on its own clock: the last swell (how far, when), the last blow (a way in the rock's own
	-- space, its length how far, and when), and its crack's beat (radians).
	Swell: number,
	SwelledAt: number,
	Blow: Vector3,
	BlowAt: number,
	Beat: number,
	-- Its face's moments, on its own clock.
	WokeAt: number,
	Gape: number,
	RaisedAt: number,
	HurtAt: number,
	SkidAt: number,
	SkidHeardAt: number,
	Heat: number,
	Target: Player?,
	-- Its slam and stun, on its own clock: when it struck and its drawn place is held until, stunned until, STUNNED! due
	-- (math.huge once shown), and whether it is waking (revving) and has launched; its pixels (nil until its first).
	SlamAt: number,
	HeldUntil: number,
	DazedUntil: number,
	StunnedWordAt: number,
	IsRevving: boolean,
	IsLaunched: boolean,
	RevSprayAt: number,
	Dizzy: boulderRunFx.TDizzy?,
	-- Its stun's loop and the attachment it plays on (over its head), its Volume as authored and as last written, and
	-- since when it fades (nil: not fading).
	DizzyLoop: Sound?,
	DizzyHost: Attachment?,
	DizzyVolume: number,
	DizzyWritten: number,
	DizzyFadeAt: number?,
	-- Its roll's loop and the attachment it plays on (moved with it), its Volume as authored and its Volume and
	-- speed as last written.
	Roll: Sound?,
	RollHost: Attachment?,
	RollVolume: number,
	RollWritten: number,
	RollSpeed: number,
	Pieces: boulderRunPieces.TBoulder,
	Mark: boulderRunMark.TMark,
	Runner: boulderRunFx.TRunner,
}

local boulderRunShow = {}

boulderRunShow.EOutcome = EOutcome

-- What the world round it does, filled by its owner: the camera's shake and lens punch, a word over a spot, this
-- player's Gold and Gems figures, a throw of Gold or Gems (`isGem`) out of a spot to a player, whether a player is this
-- one, the root of a player's body (nil when it is down or not in), and where bodies killed round a spot are thrown
-- away from it.
boulderRunShow.Context = {
	Shake = function(_magnitude: number, _roughness: number, _seconds: number) end,
	Punch = function(_degrees: number, _seconds: number) end,
	Word = function(_at: Vector3, _word: string) end,
	Gold = function(_at: Vector3, _amount: number) end,
	Gems = function(_at: Vector3, _amount: number) end,
	Throw = function(_from: Vector3, _amount: number, _isGem: boolean, _taker: Player) end,
	IsSelf = function(_player: Player): boolean
		return false
	end,
	RootOf = function(_player: Player): BasePart?
		return nil
	end,
	Batted = function(_at: Vector3) end,
}
local Context = boulderRunShow.Context

-- What the HUD's panel draws of it while it runs: whether it is on, the game clock it cracks at, the monsters it has
-- flattened and its size step, who it hunts and whether that is this player (and when it last turned to them), whether
-- it is stunned by a slam (and since when, os.clock), the Gold and Gems its burst paid this player, and once it is over, how (EOutcome; -1 while it runs).
boulderRunShow.Bar = {
	IsUp = false,
	CracksAt = 0,
	Kills = 0,
	Steps = 0,
	Target = nil :: Player?,
	IsHunted = false,
	HuntedAt = -math.huge,
	IsStunned = false,
	StunnedAt = -math.huge,
	OwnGold = 0,
	OwnGems = 0,
	Outcome = -1,
}
local bar = boulderRunShow.Bar

local shown: TShown? = nil
-- What it draws moves on this: real seconds at the match's scale, so a stopped match holds everything where it is.
local clock = 0
local random = Random.new()

-- Plays cue `name` at `at` (its PlaybackSpeed times `speed`): the Sound (nil when voices are full) and whether the cue
-- is in the bank at all.
local function play(name: string, at: Vector3, speed: number?): (Sound?, boolean)
	local isThere, sound = SoundsCore.PlayWorldNamed(EVENTS, name, at)
	if sound and speed then
		sound.PlaybackSpeed *= speed
	end
	return sound, isThere
end

-- The view's answer to a blow at `at`: shaken by distance, and with `punch` a lens punch when near.
local function feel(at: Vector3, magnitude: number, seconds: number, punch: number?, punchSeconds: number?)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local distance = (camera.CFrame.Position - at).Magnitude
	local share = 1 - math.clamp((distance - Tune.SHAKE_NEAR) / (Tune.SHAKE_REACH - Tune.SHAKE_NEAR), 0, 1)
	if share > 0 then Context.Shake(magnitude * share, Tune.SHAKE_ROUGHNESS, seconds) end
	if punch and punchSeconds and distance < Tune.PUNCH_NEAR then Context.Punch(punch * share, punchSeconds) end
end

local function dropRoll(current: TShown)
	local sound = current.Roll
	if not sound then return end
	current.Roll = nil
	current.RollHost = nil
	-- A looped Sound never fires Ended: the Attachment PlayWorldNamed put it on goes with it.
	local host: Instance = sound.Parent or sound
	host:Destroy()
end

local function dropDizzy(current: TShown)
	local sound = current.DizzyLoop
	if not sound then return end
	current.DizzyLoop = nil
	current.DizzyHost = nil
	current.DizzyFadeAt = nil
	local host: Instance = sound.Parent or sound
	host:Destroy()
end

local function forget()
	local current = shown
	if not current then return end
	shown = nil
	dropRoll(current)
	dropDizzy(current)
	boulderRunFx.FreeRunner(current.Runner)
	boulderRunPieces.Free(current.Pieces)
	boulderRunMark.Free(current.Mark)
	local dizzy = current.Dizzy
	if dizzy then boulderRunFx.FreeDizzy(dizzy) end
	bar.Target = nil
	bar.IsHunted = false
	bar.IsStunned = false
end

local function middleOf(current: TShown): Vector3
	return current.Drawn + UP * current.Radius
end

-- How far through its rise it is (0 to 1), and how long the rise is (seconds on its clock).
local function riseOf(current: TShown): (number, number)
	local length = math.max(current.RollsAt - current.RiseAt, 1e-3)
	return math.clamp((clock - current.RiseAt) / length, 0, 1), length
end

-- Every stone thrown out `size` (studs as built) and springing back, unless a bigger swell is still going.
local function swell(current: TShown, size: number)
	local since = clock - current.SwelledAt
	if current.Swell * math.exp(-Tune.SWELL_DECAY * since) > size then return end
	current.Swell = size
	current.SwelledAt = clock
end

-- The stones facing `at` (a point in the world) knocked loose `size` (studs as built).
local function knock(current: TShown, at: Vector3, size: number)
	local away = at - middleOf(current)
	if away.Magnitude < 1e-3 then return end
	current.Blow = current.Turn:VectorToObjectSpace(away.Unit) * size
	current.BlowAt = clock
end

-- How far its stones stand out this frame (Open's words): loose as it comes up, rattling with its speed `share`,
-- swelling, knocked loose and split open as it cracks.
local function stepStones(current: TShown, dt: number, share: number, crack: number)
	local out, rattle = 0, Tune.RATTLE * share * share
	if current.Phase == "Rising" and not current.IsAwake then
		local shut = math.clamp((Tune.WAKE_AT - riseOf(current)) / Tune.SHUT, 0, 1)
		out = Tune.LOOSE * shut
		rattle = Tune.LOOSE_RATTLE * shut
	end
	if clock < current.DazedUntil then
		out = math.max(out, Tune.DAZED_LOOSE)
		if current.IsRevving then rattle = math.max(rattle, Tune.RATTLE * 1.5) end
	end
	if crack > 0 then
		current.Beat += dt * 2 * math.pi * (Tune.CRACK_BEAT_FROM + (Tune.CRACK_BEAT_TO - Tune.CRACK_BEAT_FROM) * crack)
		local breath = 1 - Tune.CRACK_BEAT * (0.5 + 0.5 * math.cos(current.Beat))
		out = math.max(out, boulderRunShape.OPEN * crack ^ Tune.CRACK_POWER * breath)
		rattle = math.max(rattle, Tune.CRACK_RATTLE * crack)
	end
	local swelled = clock - current.SwelledAt
	if swelled < 1 then
		out += current.Swell * math.exp(-Tune.SWELL_DECAY * swelled) * math.cos(Tune.SWELL_FREQUENCY * swelled)
	end
	local blow = current.Blow * math.exp(-Tune.BLOW_DECAY * (clock - current.BlowAt))
	boulderRunPieces.Open(current.Pieces, out, rattle, blow, clock)
end

-- ============================== Its rise

-- One frame of its rise: the floor trembling and breaking open, it coming up out of it, waking and roaring.
local function stepRise(current: TShown)
	local share = riseOf(current)
	local feet = current.Drawn
	if clock - current.RumbleAt >= Tune.RUMBLE_EVERY and share < 1 then
		current.RumbleAt = clock
		boulderRunFx.Rumble(feet, current.Radius)
		if share < Tune.EMERGE_AT then Context.Shake(0.25, Tune.SHAKE_ROUGHNESS, 0.15) end
	end
	if not current.IsFloorBroken and share >= Tune.CRATER_AT then
		current.IsFloorBroken = true
		boulderRunFx.Crater(feet, current.Radius)
		play("BoulderRumble", feet)
	end
	if not current.IsEmerged and share >= Tune.EMERGE_AT then
		current.IsEmerged = true
		boulderRunFx.Rise(feet)
		play("BoulderRise", feet)
		feel(feet, Tune.RISE_SHAKE, 0.5)
	end
	if not current.IsAwake and share >= Tune.WAKE_AT then
		current.IsAwake = true
		current.WokeAt = clock
		swell(current, Tune.ROAR_SWELL)
		current.Gape = 1
		current.RaisedAt = clock
		play("BoulderRoar", feet + UP * current.Radius)
		feel(feet, 0.8, 0.4, Tune.WAKE_PUNCH, 0.3)
	end
end

-- How high its middle stands over its feet while it rises (its radius once up): under the floor, then up out of it
-- overshooting and settling.
local function riseLift(current: TShown): number
	local radius = current.Radius
	local share, length = riseOf(current)
	if share < Tune.EMERGE_AT then return -radius * 1.2 end
	local u = (share - Tune.EMERGE_AT) / (1 - Tune.EMERGE_AT)
	local since = u * length * (1 - Tune.EMERGE_AT)
	-- Up fast and over, a spring settling on its radius.
	return radius - radius * 2.2 * math.exp(-7 * since) * math.cos(9 * since)
end

-- ============================== Rolling

-- How far through its crack it is, 0 to 1 (0 before it cracks).
local function crackOf(current: TShown): number
	local crackedAt = current.CrackedAt
	if not crackedAt then return 0 end
	return math.clamp((clock - crackedAt) / current.CrackSeconds, 0, 1)
end

-- Where the server's word carries it now: its feet.
local function carried(current: TShown): Vector3
	local ahead = math.min(clock - current.HeardAt, Tune.CARRY)
	return current.Feet + current.Velocity * ahead
end

-- Its face: looking at who it hunts (`root`, their body's), enraged by speed and by a blow (its brows down, its eyes
-- red-hot), squinting on a skid, startled on a new target, its jaw dropped on a roar, a squash and its crack; its eyes
-- flickering on as it wakes.
local function stepFace(current: TShown, dt: number, faceFrame: CFrame, share: number, root: BasePart?)
	current.Gape = math.max(current.Gape - Tune.GAPE_DECAY * dt, 0)
	local gape = current.Gape
	local raise = math.max(1 - (clock - current.RaisedAt) * Tune.RAISE_DECAY, 0)
	local squint = math.clamp(1 - (clock - current.SkidAt) * 4, 0, 1)
	local rage = math.clamp(share * 0.8 + math.max(1 - (clock - current.HurtAt) * 2, 0), 0, 1)
	local isDazed = clock < current.DazedUntil and not current.IsRevving
	if clock < current.DazedUntil + Roll.RAGE_SECONDS and not isDazed then rage = 1 end
	if current.Phase == "Cracking" then
		local crack = crackOf(current)
		gape = math.max(gape, 0.4 + 0.6 * crack)
		rage = 1
		raise = math.max(raise, crack)
	end
	if isDazed and current.Phase ~= "Cracking" then
		-- Knocked silly: its eyes rolling round, dim; its brows lifted askew; its jaw hanging and working.
		local since = clock - current.SlamAt
		local roll = since * Tune.EYE_ROLL * 2 * math.pi
		boulderRunPieces.Eyes(current.Pieces, Tune.DAZED_LIT + 0.15 * math.sin(since * 9), 0)
		boulderRunPieces.Face(
			current.Pieces,
			math.cos(roll),
			math.sin(roll),
			-0.45 + 0.25 * math.sin(since * 3.1),
			0.35 + 0.2 * math.sin(since * 2.3),
			math.max(gape, Tune.DAZED_GAPE + 0.12 * math.sin(since * 4.7))
		)
		return
	end
	if not current.IsAwake then
		-- Asleep under the floor: its eyes dark, its brows down.
		boulderRunPieces.Face(current.Pieces, 0, -1, 1, 0, 0)
		boulderRunPieces.Eyes(current.Pieces, 0, 0)
		return
	end

	local woke = (clock - current.WokeAt) / Tune.IGNITE
	local flicker = if math.sin(woke * Tune.IGNITE * Tune.FLICKER * 2 * math.pi) > -0.3 then 1 else Tune.FLICKER_DIM
	local lit = if woke >= 1 then 1 else math.clamp(woke, 0, 1) * flicker
	boulderRunPieces.Eyes(current.Pieces, lit, rage)
	local lookX, lookY = 0, 0
	if root then
		local local_ = faceFrame:PointToObjectSpace(root.Position)
		local length = local_.Magnitude
		if length > 1e-3 then
			lookX = math.clamp(local_.X / length * 2, -1, 1)
			lookY = math.clamp(local_.Y / length * 2, -1, 1)
		end
	end
	local brow = math.clamp(squint + rage * Tune.BROW_RAGE - raise * Tune.BROW_STARTLE, -1, 1)
	boulderRunPieces.Face(current.Pieces, lookX, lookY, brow, raise, gape)
end

-- Its roll's loop: louder and higher the faster it goes, lower the bigger it is.
local function stepRoll(current: TShown, share: number)
	local sound = current.Roll
	if not sound then return end
	local volume = if current.Phase == "Rising"
		then 0
		else current.RollVolume * (Tune.ROLL_QUIET + (1 - Tune.ROLL_QUIET) * share)
	local grown = current.Steps / Roll.STEPS
	local pitch = (Tune.ROLL_LOW + (Tune.ROLL_HIGH - Tune.ROLL_LOW) * share) * (1 + (Tune.BIG_PITCH - 1) * grown)
	volume = math.round(volume * 50) / 50
	pitch = math.round(pitch * 50) / 50
	if volume ~= current.RollWritten then
		current.RollWritten = volume
		sound.Volume = volume
	end
	if pitch ~= current.RollSpeed then
		current.RollSpeed = pitch
		sound.PlaybackSpeed = pitch
	end
	local host = current.RollHost
	if host then host.WorldPosition = middleOf(current) end
end

-- `from` (flat unit) turned `share` of the way round to `to` (flat unit) about the up axis: a lerp between ways half a
-- turn apart passes through nothing and never comes round (its face stuck on the wall it slammed into).
local function turnToward(from: Vector3, to: Vector3, share: number): Vector3
	local angle = math.atan2(from:Cross(to).Y, from:Dot(to))
	return CFrame.fromAxisAngle(UP, angle * share):VectorToWorldSpace(from)
end

-- One frame of it rolling (or cracking): eased toward the server's word, rolled, its face turned, skidding.
local function stepRolling(current: TShown, dt: number)
	-- Held a beat as it strikes a wall: the blow lands before it is thrown back.
	if clock < current.HeldUntil then return 0, 0 end
	local before = current.Drawn
	-- Cracking, it lets go of the server's word as it comes to rest.
	local hold = 1 - crackOf(current)
	-- Carried on at its own speed, and only what is left eased in: eased alone, it was drawn 3 studs behind where it
	-- flattens at full speed, and monsters died ahead of it.
	local led = if clock - current.HeardAt < Tune.CARRY then before + current.Velocity * (dt * hold) else before
	local drawn = led:Lerp(carried(current), 1 - math.exp(-Tune.FOLLOW * hold * dt))
	current.Drawn = drawn
	local moved = drawn - before
	local flat = Vector3.new(moved.X, 0, moved.Z)
	local rolled = flat.Magnitude
	local speed = if dt > 0 then rolled / dt else 0
	current.Speed += (speed - current.Speed) * (1 - math.exp(-10 * dt))
	local share = math.clamp(current.Speed / Roll.MOST, 0, 1)

	-- Its way: where it rolls, turning toward it (a skid on a hard turn). Stunned, it keeps the way Slam knocked it
	-- round to (out from the wall, where whoever made it strike sees its face).
	local velocity = Vector3.new(current.Velocity.X, 0, current.Velocity.Z)
	local way = if clock < current.DazedUntil
		then current.Way
		elseif velocity.Magnitude > 1 then velocity.Unit
		elseif rolled > 1e-3 then flat.Unit
		else current.Way
	local turnRate = if dt > 0 then math.acos(math.clamp(way:Dot(current.Way), -1, 1)) / dt else 0
	local turning = current.Way:Cross(way).Y
	current.Way = way
	if
		turnRate > Tune.SKID_RATE
		and share > Tune.SKID_SPEED
		and clock - current.SkidAt >= Tune.SKID_EVERY
		and current.Phase == "Rolling"
	then
		current.SkidAt = clock
		-- Thrown off its outer side: away from the way it turns.
		local out = Vector3.new(-way.Z, 0, way.X) * (if turning > 0 then -1 else 1)
		boulderRunFx.Skid(drawn + out * current.Radius * 0.8, out, math.clamp(turnRate / 4, 0.4, 1))
		if clock - current.SkidHeardAt >= Tune.SKID_HEARD then
			current.SkidHeardAt = clock
			play("BoulderSkid", drawn)
		end
	end

	-- Rolled: about the axis across its way.
	if rolled > 1e-4 then
		local axis = UP:Cross(flat.Unit)
		-- Orthonormalized: a turn made of thousands of small ones drifts off true.
		current.Turn = (CFrame.fromAxisAngle(axis, rolled / current.Radius) * current.Turn):Orthonormalize()
	end
	current.Rolled += rolled

	-- Its face turned toward where it rolls, eased; waking, toward its prey.
	local faceTurn = 1 - math.exp(-Tune.FACE_RATE * dt)
	local faceWant = way
	local target = current.Target
	local root = if current.IsRevving and target then Context.RootOf(target) else nil
	if root then
		local toward = root.Position - drawn
		toward = Vector3.new(toward.X, 0, toward.Z)
		if toward.Magnitude > 1e-3 then faceWant = toward.Unit end
	end
	current.FaceWay = turnToward(current.FaceWay, faceWant, faceTurn)

	-- Close by, the floor shakes under it.
	local camera = Workspace.CurrentCamera
	if camera and share > 0.3 then
		local distance = (camera.CFrame.Position - drawn).Magnitude
		if distance < Tune.RUMBLE_NEAR then
			Context.Shake(Tune.ROLL_SHAKE * share * (1 - distance / Tune.RUMBLE_NEAR), Tune.SHAKE_ROUGHNESS, 0.1)
		end
	end

	return share, rolled
end

-- ============================== Its stun

-- Its stun's loop, started over its head at its authored Volume (stepDizzyLoop carries it and fades it).
local function startDizzy(current: TShown)
	dropDizzy(current)
	local _, sound = SoundsCore.PlayWorldNamed(EVENTS, "BoulderDizzy", middleOf(current) + UP * current.Radius)
	if not sound then return end
	current.DizzyLoop = sound
	local host = sound.Parent
	current.DizzyHost = if host and host:IsA("Attachment") then host else nil
	current.DizzyVolume = sound.Volume
	current.DizzyWritten = sound.Volume
end

-- Its stun's loop carried over its head, and faded out (in fiftieths) once it wakes.
local function stepDizzyLoop(current: TShown)
	local sound = current.DizzyLoop
	if not sound then return end
	local host = current.DizzyHost
	if host then host.WorldPosition = middleOf(current) + UP * current.Radius end
	local fadeAt = current.DizzyFadeAt
	if not fadeAt then return end
	local left = 1 - (clock - fadeAt) / Tune.DIZZY_FADE
	if left <= 0 then
		dropDizzy(current)
		return
	end
	local volume = math.round(current.DizzyVolume * left * 50) / 50
	if volume == current.DizzyWritten then return end
	current.DizzyWritten = volume
	sound.Volume = volume
end

-- One frame of its stun (after a slam): STUNNED! a beat after the crash; waking REV before its end (the pixels shaken
-- off, a roar); launching at its end. Returns how far it sways about its way this frame (rad, 0 when not stunned).
local function stepStun(current: TShown): number
	if current.SlamAt == -math.huge then return 0 end
	if clock >= current.StunnedWordAt then
		current.StunnedWordAt = math.huge
		Context.Word(middleOf(current) + UP * (current.Radius + 2.5), "STUNNED!")
		startDizzy(current)
	end
	local feet = current.Drawn
	if clock < current.DazedUntil then
		if not current.IsRevving and clock >= current.DazedUntil - Tune.REV then
			current.IsRevving = true
			current.Gape = 1
			current.RaisedAt = clock
			current.HurtAt = clock
			swell(current, Tune.ROAR_SWELL)
			boulderRunFx.DizzyGone(middleOf(current) + UP * (current.Radius + Tune.DIZZY_LIFT))
			if current.DizzyLoop then current.DizzyFadeAt = clock end
			-- Built to peak REV later, on the launch (its roar until its own cue is in the bank).
			local _, isThere = play("BoulderRev", middleOf(current))
			if not isThere then play("BoulderRoar", middleOf(current)) end
			feel(feet, 0.6, 0.4)
		end
		if current.IsRevving then
			if clock - current.RevSprayAt >= Tune.REV_EVERY then
				current.RevSprayAt = clock
				local back = -current.FaceWay
				boulderRunFx.Rev(feet + back * current.Radius * 0.7, back, 1)
			end
			return 0
		end
		local share = math.clamp((clock - current.SlamAt) / math.max(current.DazedUntil - current.SlamAt, 1e-3), 0, 1)
		local size = Tune.WOBBLE + (Tune.WOBBLE_REST - Tune.WOBBLE) * share
		return size * math.sin((clock - current.SlamAt) * Tune.WOBBLE_RATE * 2 * math.pi)
	end
	if not current.IsLaunched then
		current.IsLaunched = true
		current.IsRevving = false
		bar.IsStunned = false
		local back = -current.FaceWay
		boulderRunFx.Launch(feet + back * current.Radius * 0.6, back)
		local _, isThere = play("BoulderLaunch", feet)
		if not isThere then play("BoulderSkid", feet) end
		feel(feet, 0.9, 0.3, Tune.LAUNCH_PUNCH, 0.25)
	end
	return 0
end

-- Its pixels circling over its head while it is stunned (popping in, and gone as it wakes), swayed with it.
local function stepDizzy(current: TShown, dizzy: boulderRunFx.TDizzy, middle: Vector3, radius: number, sway: number)
	local size = 0
	if clock < current.DazedUntil and not current.IsRevving and current.Phase == "Rolling" then
		local p = math.clamp((clock - current.SlamAt) / Tune.DIZZY_POP, 0, 1)
		-- Out-back: over and settling.
		local c = 1.70158
		size = 1 + (c + 1) * (p - 1) ^ 3 + c * (p - 1) ^ 2
	end
	local since = clock - current.SlamAt
	local top = middle + UP * (radius + Tune.DIZZY_LIFT)
	local spin = since * Tune.DIZZY_TURNS * 2 * math.pi
	local frame = CFrame.new(top)
		* CFrame.fromAxisAngle(current.FaceWay, sway * 1.5)
		* CFrame.Angles(Tune.DIZZY_TIP * math.sin(since * 2.7), spin, Tune.DIZZY_TIP * math.cos(since * 2.1))
	boulderRunFx.Dizzy(dizzy, frame, radius * Tune.DIZZY_RING + 1, size, clock)
end

-- ============================== The frame

-- The top of the boulder as drawn now (its screen mark points there), nil while none rolls.
function boulderRunShow.Top(): Vector3?
	local current = shown
	return if current then middleOf(current) + UP * current.Radius else nil
end

-- Once a frame, with the real seconds since the last.
function boulderRunShow.Step(realDt: number)
	local dt = math.min(realDt, 1 / 15) * TimeCore.TimeScale
	clock += dt
	-- What it threw (stones, the geyser) goes on after it: stepped whether it stands or not (each Step runs on its own
	-- clock, so a second step in a frame moves nothing).
	boulderRunFx.Step(TimeCore.TimeScale)
	meteorFx.Step(TimeCore.TimeScale)
	gemDrillFx.Step(TimeCore.TimeScale)
	local current = shown
	if not current then return end

	local share, rolled = 0, 0
	local lift = current.Radius
	if current.Phase == "Rising" then
		stepRise(current)
		lift = riseLift(current)
	else
		share, rolled = stepRolling(current, dt)
	end
	local sway = if current.Phase == "Rolling" then stepStun(current) else 0
	stepDizzyLoop(current)
	if current.IsRevving and clock < current.DazedUntil then
		-- Spinning in place toward its prey: its rock turns, its dust, rubble and roll's loop as at full speed.
		local axis = UP:Cross(current.FaceWay)
		if axis.Magnitude > 1e-3 then
			current.Turn = (CFrame.fromAxisAngle(axis.Unit, Tune.REV_SPIN * dt) * current.Turn):Orthonormalize()
		end
		share = 1
		rolled = Tune.REV_SPIN * dt * current.Radius * Tune.REV_RUBBLE
	end

	-- Its size: its step's radius, popping as it grows.
	local radius = BoulderRunCore.Radius(current.Steps)
	local grew = clock - current.GrewAt
	if grew < 1 then
		radius += Roll.RADIUS_STEP * Tune.GROW_POP * math.exp(-Tune.GROW_DECAY * grew) * math.sin(
			Tune.GROW_FREQUENCY * grew
		)
	end
	current.Radius = radius
	-- Drawn in tenths of a stud: each new size scales every piece of it, so its pop is a dozen sizes, not one a frame.
	boulderRunPieces.Size(current.Pieces, math.round(radius * 10) / 10)

	-- Its heat: hotter the faster, white-hot as it cracks.
	local heat = Tune.HEAT_IDLE + Tune.HEAT_FAST * share ^ 1.5
	local smoke = 0
	local jitter = Vector3.zero
	if current.Phase == "Cracking" then
		local crack = crackOf(current)
		heat = math.max(heat, 0.6 + 0.4 * crack)
		smoke = crack
		local t = clock * 30
		jitter = Vector3.new(math.noise(t, 1.7), math.noise(t, 5.3), math.noise(t, 9.1)) * Tune.JITTER * crack
	end
	if current.Phase == "Rising" and current.IsAwake then heat = math.max(heat, 0.5) end
	if current.Phase == "Rolling" and clock < current.DazedUntil + Roll.RAGE_SECONDS then
		heat = if clock >= current.DazedUntil
			then math.max(heat, Tune.RAGE_HEAT)
			elseif current.IsRevving then Tune.REV_HEAT
			else Tune.DAZED_HEAT
	end
	current.Heat += (heat - current.Heat) * (1 - math.exp(-Tune.HEAT_RATE * dt))
	boulderRunPieces.Heat(current.Pieces, current.Heat)
	stepStones(current, dt, share, crackOf(current))

	-- Placed: its rock rolled about its middle, bobbing over its stones; its face over the front of it.
	local bob = math.abs(math.sin(current.Rolled / radius * 2.5)) * Tune.BOB * share
	local middle = current.Drawn + UP * (lift + bob) + jitter
	local faceFrame = CFrame.lookAt(middle, middle + current.FaceWay) * CFrame.Angles(-Tune.FACE_DIP, 0, 0)
	local rockFrame = CFrame.new(middle) * current.Turn
	if sway ~= 0 then
		-- Stunned: rock and face swayed together about its way, as a boxer on his heels.
		local tip = CFrame.new(middle) * CFrame.fromAxisAngle(current.FaceWay, sway) * CFrame.new(-middle)
		rockFrame = tip * rockFrame
		faceFrame = tip * faceFrame
	end
	boulderRunPieces.Place(current.Pieces, rockFrame, faceFrame)
	local dizzy = current.Dizzy
	-- Placed only while it shows: stunned, or still shrinking away.
	if dizzy and (clock < current.DazedUntil or dizzy.Shown > 0) then
		stepDizzy(current, dizzy, middle, radius, sway)
	end
	local target = current.Target
	local root = if target then Context.RootOf(target) else nil
	stepFace(current, dt, faceFrame, share, root)
	local mouth = middle + current.FaceWay * radius * Tune.MARK_MOUTH - UP * radius * Tune.MARK_MOUTH_DOWN
	local canThrow = current.IsAwake and clock - current.WokeAt >= Tune.MARK_AFTER and current.Phase ~= "Cracking"
	boulderRunMark.Step(current.Mark, dt, clock, root, mouth, middle, canThrow)
	stepRoll(current, share)
	local runWay = if clock < current.DazedUntil then current.FaceWay else current.Way
	boulderRunFx.Run(current.Runner, current.Drawn, middle, radius, runWay, share, current.Heat, smoke, rolled)
	-- By the speed it moves at, never the share: spinning in place before it launches, it gathers none.
	boulderRunFx.Skirt(current.Runner, current.Drawn, radius, current.Way, BoulderRunCore.Smoke(current.Speed))
end

-- ============================== The server's word

local function newShown(feet: Vector3, kills: number): TShown
	local pieces = boulderRunPieces.New()
	local folder = boulderRunPieces.Folder()
	boulderRunPieces.Parent(pieces, folder)
	local mark = boulderRunMark.New(folder)
	local steps = BoulderRunCore.StepsOf(kills)
	return {
		Phase = "Rising",
		Feet = feet,
		Velocity = Vector3.zero,
		HeardAt = clock,
		Drawn = feet,
		Way = Vector3.zAxis,
		Speed = 0,
		FaceWay = Vector3.zAxis,
		Turn = CFrame.identity,
		Rolled = 0,
		RiseAt = clock,
		RollsAt = clock,
		RumbleAt = -math.huge,
		IsFloorBroken = false,
		IsEmerged = false,
		IsAwake = false,
		CracksAt = math.huge,
		CrackedAt = nil,
		CrackSeconds = 1,
		Kills = kills,
		Steps = steps,
		Radius = BoulderRunCore.Radius(steps),
		GrewAt = -math.huge,
		Gape = 0,
		Swell = 0,
		SwelledAt = -math.huge,
		Blow = Vector3.zero,
		BlowAt = -math.huge,
		Beat = 0,
		WokeAt = -math.huge,
		RaisedAt = -math.huge,
		HurtAt = -math.huge,
		SkidAt = -math.huge,
		SkidHeardAt = -math.huge,
		Heat = 0,
		Target = nil,
		SlamAt = -math.huge,
		HeldUntil = -math.huge,
		DazedUntil = -math.huge,
		StunnedWordAt = math.huge,
		IsRevving = false,
		IsLaunched = true,
		RevSprayAt = -math.huge,
		Dizzy = nil,
		DizzyLoop = nil,
		DizzyHost = nil,
		DizzyVolume = 0,
		DizzyWritten = 0,
		DizzyFadeAt = nil,
		Roll = nil,
		RollHost = nil,
		RollVolume = 0,
		RollWritten = -1,
		RollSpeed = -1,
		Pieces = pieces,
		Mark = mark,
		Runner = boulderRunFx.NewRunner(),
	}
end

-- Its roll's loop, started silent (stepRoll drives it) from a random point of it.
local function startRoll(current: TShown)
	dropRoll(current)
	local _, sound = SoundsCore.PlayWorldNamed(EVENTS, "BoulderRoll", middleOf(current))
	if not sound then return end
	current.Roll = sound
	local host = sound.Parent
	current.RollHost = if host and host:IsA("Attachment") then host else nil
	current.RollVolume = sound.Volume
	current.RollWritten = -1
	sound.Volume = 0
	if sound.TimeLength > 0 then sound.TimePosition = random:NextNumber(0, sound.TimeLength) end
end

-- It heaves up at `feet`, rolling in `rollsIn` game seconds and cracking in `cracksIn`, having flattened `kills`;
-- `isShown` for a player who comes in on it (drawn at once, up and rolling when it already is). Returns whether it
-- was new to this client.
function boulderRunShow.Rise(feet: Vector3, rollsIn: number, cracksIn: number, kills: number, isShown: boolean): boolean
	local isNew = shown == nil or not isShown
	if isNew then
		forget()
		shown = newShown(feet, kills)
	end
	local current = shown :: TShown
	current.CracksAt = TimeCore.GameClock + cracksIn
	current.RollsAt = clock + rollsIn
	bar.IsUp = true
	bar.CracksAt = current.CracksAt
	bar.Kills = kills
	bar.Steps = current.Steps
	bar.OwnGold = 0
	bar.OwnGems = 0
	bar.Outcome = -1
	bar.IsStunned = false
	if isShown and rollsIn <= 0 then
		-- Up and rolling already: awake, no rise of its own.
		current.Phase = "Rolling"
		current.IsFloorBroken, current.IsEmerged, current.IsAwake = true, true, true
		startRoll(current)
		return isNew
	end
	if not isShown then SoundsCore.PlayFlatNamed(EVENTS, "BoulderStart") end
	return isNew
end

-- Where it is (Events.BoulderMove's word).
function boulderRunShow.Move(feet: Vector3, velocity: Vector3)
	local current = shown
	if not current then return end
	current.Feet = feet
	current.Velocity = velocity
	current.HeardAt = clock
	if current.Phase ~= "Rising" then return end
	-- Rolling: it leaves its crater.
	current.Phase = "Rolling"
	current.Drawn = Vector3.new(current.Drawn.X, feet.Y, current.Drawn.Z)
	current.IsFloorBroken, current.IsEmerged, current.IsAwake = true, true, true
	startRoll(current)
end

-- Who it hunts now (Events.BoulderTarget's word).
function boulderRunShow.Target(player: Player?)
	local current = shown
	bar.Target = player
	local isHunted = player ~= nil and Context.IsSelf(player)
	if isHunted and not bar.IsHunted then bar.HuntedAt = os.clock() end
	bar.IsHunted = isHunted
	if not current or player == current.Target then return end
	current.Target = player
	if not player then
		boulderRunMark.Break(current.Mark)
		return
	end
	boulderRunMark.Retarget(current.Mark)
	current.RaisedAt = clock
	current.Gape = math.max(current.Gape, 0.8)
	local root = Context.RootOf(player)
	play("BoulderTarget", middleOf(current))
	if root and isHunted then
		Context.Word(root.Position + UP * 4, "RUN!")
		feel(root.Position, 0.6, 0.3)
	end
end

-- It rolled over `count` monsters at `feet`, `kills` in all now (Events.BoulderSquash's word, ahead of the kills).
function boulderRunShow.Squash(feet: Vector3, count: number, kills: number)
	local current = shown
	if not current then return end
	-- Where the server rolled over them: the bodies its kills bring are batted away from it.
	Context.Batted(feet)
	local front = middleOf(current) + current.Way * current.Radius * 0.8 - UP * current.Radius * 0.6
	boulderRunFx.Squash(feet, front, count)
	current.Gape = math.max(current.Gape, Tune.SQUASH_GAPE)
	-- A gulp: its stones swell and its heart flares.
	swell(current, math.min(Tune.SQUASH_SWELL * (1 + (count - 1) * Tune.SQUASH_SWELL_EACH), Tune.SQUASH_SWELL_MOST))
	current.Heat = math.min(current.Heat + Tune.SQUASH_FLARE, 1)
	if count >= Tune.COMBO_WORD then Context.Word(middleOf(current) + UP * current.Radius, `SQUASH x{count}`) end

	current.Kills = math.max(current.Kills, kills)
	bar.Kills = current.Kills
	local steps = BoulderRunCore.StepsOf(current.Kills)
	if steps <= current.Steps then return end
	current.Steps = steps
	bar.Steps = steps
	current.GrewAt = clock
	current.RaisedAt = clock
	swell(current, Tune.GROW_SWELL)
	current.Heat = math.min(current.Heat + Tune.GROW_FLARE, 1)
	local radius = BoulderRunCore.Radius(steps)
	boulderRunFx.Grow(current.Drawn + UP * radius, current.Drawn, radius)
	-- Each step's cue a little lower: it is getting heavier.
	SoundsCore.PlayWorldClimb(EVENTS, "BoulderGrow", current.Drawn + UP * radius, 1 - 0.03 * steps)
	feel(current.Drawn, Tune.GROW_SHAKE, 0.3)
	Context.Word(current.Drawn + UP * (radius * 2 + 1.5), if steps >= Roll.STEPS then "MAX SIZE!" else "BIGGER!")
end

-- It ran `player` over at `at` (Events.BoulderHit's word).
function boulderRunShow.Hit(player: Player, at: Vector3)
	local current = shown
	boulderRunFx.Hit(at)
	play("BoulderHit", at)
	Context.Word(at + UP * 4.5, "SQUASHED!")
	if Context.IsSelf(player) then
		Context.Shake(Tune.HIT_SHAKE, Tune.SHAKE_ROUGHNESS, 0.6)
		Context.Punch(Tune.HIT_PUNCH, 0.4)
	else
		feel(at, Tune.HIT_SHAKE * 0.4, 0.35)
	end
	if not current then return end
	if player == current.Target then boulderRunMark.Hit(current.Mark, clock) end
	current.Gape = 1
	current.HurtAt = clock
	swell(current, Tune.HIT_SWELL)
	knock(current, at, Tune.HIT_BLOW)
end

-- It struck a wall at `at` going `speed` studs a second (Events.BoulderBump's word).
function boulderRunShow.Bump(at: Vector3, speed: number)
	local current = shown
	local strength = math.clamp(speed / Roll.MOST, 0, 1)
	boulderRunFx.Bump(at, strength)
	play("BoulderBump", at, 1.1 - 0.2 * strength)
	feel(at, Tune.BUMP_SHAKE * strength, 0.35)
	if not current then return end
	current.HurtAt = clock
	current.SkidAt = clock
	swell(current, Tune.BUMP_SWELL * strength)
	knock(current, at, Tune.BUMP_BLOW * strength)
end

-- It slammed into a wall at `at` going `speed` studs a second and is stunned `seconds` (Events.BoulderSlam's word,
-- ahead of what its blow flattened): held a beat on the blow, a crash off the wall, the floor at its foot broken, its
-- stones knocked loose toward it and its heart flaring before it sinks cold; the view shaken, CRASH!, then STUNNED!.
function boulderRunShow.Slam(at: Vector3, speed: number, seconds: number)
	local current = shown
	local strength = math.clamp(speed / Roll.MOST, 0, 1)
	-- Until its own cue is in the bank: the wall's bump pitched down under a player run over's.
	local _, isThere = play("BoulderSlam", at)
	if not isThere then
		play("BoulderBump", at, 0.8 - 0.15 * strength)
		play("BoulderHit", at, 0.75)
	end
	feel(at, Tune.SLAM_SHAKE * (0.6 + 0.4 * strength), 0.55, Tune.SLAM_PUNCH, 0.35)
	Context.Word(at + UP * 2, "CRASH!")
	if not current then
		boulderRunFx.Bump(at, 1)
		return
	end
	local middle = middleOf(current)
	local away = Vector3.new(middle.X - at.X, 0, middle.Z - at.Z)
	local out = if away.Magnitude > 1e-3 then away.Unit else -current.Way
	boulderRunFx.Slam(at, out, current.Drawn, current.Radius, strength)
	current.SlamAt = clock
	current.HeldUntil = clock + Tune.HITSTOP
	-- Knocked round off the wall: its face slides round the rock to look out, dazed, at who made it strike.
	current.Way = out
	current.DazedUntil = clock + math.max(seconds, 0.1)
	current.StunnedWordAt = clock + Tune.STUNNED_AFTER
	current.IsRevving = false
	current.IsLaunched = false
	current.Gape = 1
	current.HurtAt = clock
	current.Speed = 0
	current.Heat = math.min(current.Heat + Tune.SLAM_FLARE, 1)
	swell(current, Tune.SLAM_SWELL)
	knock(current, at, Tune.SLAM_BLOW)
	if not current.Dizzy then current.Dizzy = boulderRunFx.NewDizzy() end
	bar.IsStunned = true
	bar.StunnedAt = os.clock()
end

-- Its time is up: it cracks at `feet`, bursting in `seconds` (Events.BoulderCrack's word).
function boulderRunShow.Crack(_feet: Vector3, seconds: number)
	local current = shown
	if not current or current.Phase == "Cracking" then return end
	current.Phase = "Cracking"
	current.CrackedAt = clock
	current.CrackSeconds = math.max(seconds, 0.1)
	-- A stun ends with it: its time is up.
	current.DazedUntil = math.min(current.DazedUntil, clock)
	if current.DizzyLoop then current.DizzyFadeAt = clock end
	current.IsLaunched = true
	current.IsRevving = false
	bar.IsStunned = false
	-- Its cue is cut to end on the burst: a player who comes in on a crack under way hears the rest of it.
	local sound = play("BoulderCrack", middleOf(current))
	if sound then sound.TimePosition = math.max(sound.TimeLength - current.CrackSeconds, 0) end
	boulderRunMark.Break(current.Mark)
	current.Target = nil
	bar.Target = nil
	bar.IsHunted = false
end

-- It is over (Events.BoulderEnded's word: how, where, and every player paid with their Gold and Gems).
function boulderRunShow.Ended(outcome: number, feet: Vector3, takers: { Player }, golds: { number }, gems: { number })
	bar.Outcome = outcome
	bar.IsHunted = false
	bar.Target = nil
	local current = shown
	if outcome == EOutcome.Gone or not current then
		forget()
		return
	end

	local middle = middleOf(current)
	local floorY = current.Drawn.Y
	local isBurst = outcome == EOutcome.Burst
	local out = if isBurst then Tune.BURST_OUT else Tune.CRUMBLE_OUT
	local up = if isBurst then Tune.BURST_UP else Tune.CRUMBLE_UP
	for _, stone in boulderRunPieces.Stones(current.Pieces) do
		local away = stone.Position - middle
		local flat = Vector3.new(away.X, 0, away.Z)
		local way = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.xAxis
		local velocity = way * random:NextNumber(0.5, 1) * out + UP * random:NextNumber(0.5, 1) * up
		meteorFx.ThrowPlate(stone, stone.Position, velocity, floorY)
	end

	if isBurst then
		boulderRunFx.Burst(middle, current.Drawn)
		-- Its riches out of its heart: the drill's jackpot geyser, gems and gold.
		gemDrillFx.Vein(current.Drawn, true)
		play("BoulderBurst", middle)
		feel(middle, Tune.BURST_SHAKE, 0.7, Tune.BURST_PUNCH, 0.45)
		local top = middle + UP * current.Radius
		for i, taker in takers do
			local gold, gem = golds[i] or 0, gems[i] or 0
			if gold > 0 then Context.Throw(middle, gold, false, taker) end
			if gem > 0 then Context.Throw(middle, gem, true, taker) end
			if not Context.IsSelf(taker) then continue end
			bar.OwnGold += gold
			bar.OwnGems += gem
			if gold > 0 then Context.Gold(top, gold) end
			if gem > 0 then Context.Gems(top + UP * Tune.GEMS_LIFT, gem) end
		end
	else
		boulderRunFx.Land(feet)
		play("BoulderCrumble", middle)
		feel(middle, Tune.BUMP_SHAKE, 0.4)
	end
	forget()
end

return boulderRunShow
