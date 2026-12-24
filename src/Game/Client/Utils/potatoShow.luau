-- The Hot Potato (EventsService/Kinds/Potato) as this client draws it (EventsController.Potato feeds it the server's
-- word, and `Assets/effects/hotpotato` films it through this module): the bomb falling out of the sky onto its first
-- holder's head with a bonk, then riding over their head (bobbing, trailing a little behind their run and leaning into
-- it, turning, its fuse spitting pixels); beeping with a flash of its belt, a swell and a ring off it, quicker and
-- quicker toward its end, never a number; heating red then white-hot, shaking, its blast's reach warned on the floor
-- under its holder over its last moment and moving with them; passed, it leaves one head in a puff and hops in an arc
-- to the next, spinning and streaking, landing with a bonk; going off, the meteor's fire and crater with its own flash,
-- rays and embers, the slam's shockwave out to its reach, and the Gold and Gems thrown out of it; defused, its spark
-- snuffs and it drops off the head, cooling, bouncing and gone in a puff. Its fuse whips on a spring with every start,
-- stop, catch, beep and its spin (the bomb's own acceleration, never a frame's jump), its spark twirls and crackles,
-- its two belts of lamps flash on a beep and run by turns over its last moment.
-- The bomb is potatoPieces (the uploaded model), its effects potatoFx. What the HUD draws of it is Bar.
--
-- What the world round it does (the camera, the figures and coins, the players' bodies) comes through Context, which the
-- controller fills and a film fakes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local blasts = require(script.Parent.Parent.Parent.GlobalClient.Utils.blasts)
local potatoFx = require(script.Parent.potatoFx)
local potatoPieces = require(script.Parent.potatoPieces)
local roofBreak = require(script.Parent.roofBreak)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)

local UP = Vector3.yAxis
-- Its cues, each a clip or a bag of takes under ReplicatedStorage.Sounds.Events, silent until it is there. PotatoFuse
-- is Looped, played on its spark (gone with the bomb); the fall, a pass and the last moment's warning ride the bomb.
local EVENTS = "Events"

-- How it ended (Events.PotatoEnded), as EventsService/Kinds/Potato numbers it.
local EOutcome = table.freeze({
	Blew = 0,
	Spared = 1,
	Defused = 2,
	Gone = 3,
})

local Tune = table.freeze({
	-- Its fall: seen for its last FALL_SHOWN seconds down FALL_HEIGHT studs, faster and faster, turning FALL_TURNS
	-- times about a tipped axis.
	FALL_SHOWN = 1.3,
	FALL_HEIGHT = 90,
	-- Under a rock roof it bursts out of that instead (roofBreak), over where its holder is as the rock starts to
	-- crumble, ROOF_WARN seconds before: how tall it is, how far out it reaches, and the hole it leaves.
	ROOF_WARN = 0.7,
	ROOF_TALL = 3,
	ROOF_RADIUS = 2,
	ROOF_KINDS = table.freeze({ "Robot" }) :: { string },
	FALL_TURNS = 2.5,
	-- Riding: its middle RIDE_UP times the body's size over the root's middle (an R6 head's top is 2.2 over it: about
	-- half a stud of air under it), bobbing BOB studs at BOB_RATE rad a second.
	RIDE_UP = 3.85,
	BOB = 0.14,
	BOB_RATE = 4.4,
	-- It trails its holder's run by LAG seconds of their speed, at most LAG_MOST studs, and leans its top back LEAN rad
	-- a stud a second, at most LEAN_MOST, eased toward at EASE a second (the root's speed comes in uneven steps).
	LAG = 0.022,
	LAG_MOST = 0.4,
	LEAN = 0.012,
	LEAN_MOST = 0.22,
	EASE = 9,
	-- It turns SPIN rad a second, HOT_SPIN as hot as it gets.
	SPIN = 0.9,
	HOT_SPIN = 6,
	-- A pass: an arc HOP_SECONDS long, HOP_ARC studs up and HOP_ARC_PER a stud of its way more, turning a whole turn.
	HOP_SECONDS = 0.3,
	HOP_ARC = 2.5,
	HOP_ARC_PER = 0.18,
	-- Its beeps: every BEEP_PER_LEFT of the seconds it has left, never closer than BEEP_FASTEST nor further than
	-- BEEP_SLOWEST apart; each lights its belt over BEEP_GLOW, swells it BEEP_SWELL and is heard higher by BEEP_RISE as
	-- its end nears (over its last RISE_FROM seconds).
	BEEP_PER_LEFT = 0.11,
	BEEP_FASTEST = 0.075,
	BEEP_SLOWEST = 0.9,
	BEEP_GLOW = 0.16,
	BEEP_SWELL = 2.4,
	BEEP_RISE = 0.4,
	RISE_FROM = 12,
	-- It heats over its last HEAT_FROM seconds, shaking up to JITTER studs at JITTER_RATE; over its last WARN_SECONDS
	-- its blast is warned under its holder, it swells WARN_SWELL more and burns on to white-hot.
	HEAT_FROM = 6,
	JITTER = 0.16,
	JITTER_RATE = 37,
	WARN_SECONDS = 1.5,
	WARN_SWELL = 0.35,
	-- Its swell and squash are springs (STIFFNESS, DAMPING), kicked by a beep (BEEP_SWELL) and a landing on a head
	-- (CATCH_SQUASH, FALL_SQUASH from the sky): a squash makes it CATCH_WIDE times as much wider as flatter.
	STIFFNESS = 340,
	DAMPING = 13,
	CATCH_SQUASH = 5,
	FALL_SQUASH = 8,
	CATCH_WIDE = 0.6,
	-- Its fuse: a spring (WHIP_STIFFNESS, WHIP_DAMPING: it wobbles twice before it stands) toward the lean the bomb's
	-- own acceleration gives it (WHIP_PER rad a stud a second squared, from its eased velocity and acceleration, the
	-- push at most WHIP_PUSH_MOST studs a second squared: a jump is a reset, never a fling) and its spin flinging it
	-- out (SPIN_FLING rad a rad a second squared), kicked any way by a catch (CATCH_WHIP rad a second), a pass's leaving
	-- (LEAVE_WHIP) and a beep (BEEP_WHIP, BEEP_WHIP_HOT more as hot as it gets). A lean held at its most loses its
	-- speed out, kept as WHIP_BOUNCE of it back.
	WHIP_STIFFNESS = 160,
	WHIP_DAMPING = 7,
	WHIP_PER = 0.0028,
	WHIP_PUSH_MOST = 118,
	WHIP_EASE = 16,
	WHIP_JUMP = 300,
	SPIN_FLING = 0.006,
	CATCH_WHIP = 6,
	LEAVE_WHIP = 4,
	BEEP_WHIP = 0.8,
	BEEP_WHIP_HOT = 1.6,
	WHIP_BOUNCE = 0.3,
	-- Its spark turns TWIRL rad a second about the rope's line (TWIRL_HOT more as hot as it gets) and crackles: its
	-- brightness 1 +- CRACKLE at CRACKLE_RATE, SPARK_BEEP more at a beep.
	TWIRL = 9,
	TWIRL_HOT = 14,
	CRACKLE = 0.35,
	CRACKLE_RATE = 19,
	SPARK_BEEP = 1.2,
	-- Its belts: hot, a beep lights the lamps on its diagonals ROLL seconds after those on its axes (a flash that runs
	-- round it); over its last moment they run by turns, CHASE rad a second up to CHASE_END at its end.
	ROLL = 0.05,
	CHASE = 40,
	CHASE_END = 75,
	-- Defused: it drops off the head (thrown FIZZLE_HOP up and FIZZLE_OUT out), falling at FIZZLE_GRAVITY and tumbling
	-- FIZZLE_TUMBLE rad a second about one axis through the air. Striking the floor under its holder faster than
	-- FIZZLE_SETTLE it bounces (FIZZLE_BOUNCE of its fall kept up, FIZZLE_SLIDE of its way on), squashed FIZZLE_SQUASH
	-- and its fuse whipped FIZZLE_WHIP a stud a second of the blow, a bonk FIZZLE_BONK higher; on the floor it slides to
	-- a stop at FIZZLE_FRICTION a second and rocks back upright at FIZZLE_ROCK. Its heat cools at FIZZLE_COOL a second,
	-- its smoke from FIZZLE_SMOKE, and it is gone in a puff after FIZZLE_SECONDS.
	FIZZLE_HOP = 16,
	FIZZLE_OUT = 5,
	FIZZLE_GRAVITY = 110,
	FIZZLE_TUMBLE = 7,
	FIZZLE_SETTLE = 6,
	FIZZLE_BOUNCE = 0.4,
	FIZZLE_SLIDE = 0.6,
	FIZZLE_SQUASH = 0.25,
	FIZZLE_WHIP = 0.2,
	FIZZLE_BONK = 1.3,
	FIZZLE_FRICTION = 6,
	FIZZLE_ROCK = 9,
	FIZZLE_COOL = 2.5,
	FIZZLE_SMOKE = 0.5,
	FIZZLE_SECONDS = 1.6,
	-- Its fuse's loop: FUSE_QUIET of its Volume cold, all of it white-hot, and FUSE_RISE higher.
	FUSE_QUIET = 0.45,
	FUSE_RISE = 0.25,
	-- The view's answer: within SHAKE_REACH studs, full within SHAKE_NEAR; a lens punch within PUNCH_NEAR. A landing
	-- on this player's own head punches CATCH_PUNCH.
	BLAST_SHAKE = 2.6,
	BLAST_SHAKE_SECONDS = 0.7,
	BLAST_PUNCH = 6,
	BLAST_PUNCH_SECONDS = 0.45,
	CATCH_PUNCH = 2.5,
	CATCH_PUNCH_SECONDS = 0.25,
	SHAKE_NEAR = 18,
	SHAKE_REACH = 160,
	SHAKE_ROUGHNESS = 0.45,
	PUNCH_NEAR = 45,
	-- Words over a head stand this far over the root; the Gems' figure this far over the Gold's.
	WORD_UP = 5,
	GEMS_LIFT = 3.5,
	-- An R6 root's middle stands this many times its height over the floor.
	ROOT_LIFT = 1.5,
})

type TState = "Falling" | "Riding" | "Hopping" | "Fizzling" | "Over"

type TShown = {
	Holder: Player,
	Radius: number,
	State: TState,
	-- Game clock: its landing on its first head, and its going off.
	LandsAt: number,
	BlowsAt: number,
	NextBeepAt: number,
	-- On its own clock: its last beep, a pass's start.
	BeepAt: number,
	HopAt: number,
	HopFrom: Vector3,
	-- Its springs: swell (all ways) and squash (flatter and wider), each a value and its speed.
	Swell: number,
	SwellSpeed: number,
	Squash: number,
	SquashSpeed: number,
	-- Its holder's speed, eased; its turn about itself and how fast it turns.
	Velocity: Vector3,
	Spin: number,
	SpinRate: number,
	-- The Heart in the world this frame; its own velocity and acceleration, eased (the fuse's push), and where it was.
	Frame: CFrame,
	Moving: Vector3,
	Push: Vector3,
	WasAt: Vector3?,
	-- Its fuse's lean (a level way in the Heart's space, its length in rad) and that lean's speed; its spark's turn
	-- and its belts' chase.
	Lean: Vector3,
	LeanSpeed: Vector3,
	SparkTurn: number,
	Chase: number,
	-- Defused: when it was let go, its speed, its tumble (an angle about one axis) and the heat it had.
	FizzleAt: number,
	FizzleSpeed: Vector3,
	Tumble: number,
	TumbleAxis: Vector3,
	FizzleHeat: number,
	-- Where the bomb last stood in the world, and its holder's feet.
	LastAt: Vector3,
	LastFeet: Vector3,
	IsFallHeard: boolean,
	-- Its way through the roof, once looked for; nil under a sky.
	Roof: roofBreak.TFall?,
	IsRoofAsked: boolean,
	IsWarnHeard: boolean,
	-- Its fuse's loop (its Volume as authored, and its Volume and speed as last written) and its last moment's warning,
	-- each nil until it plays.
	Fuse: Sound?,
	FuseVolume: number,
	FuseWritten: number,
	FuseSpeed: number,
	Warn: Sound?,
	Bomb: potatoPieces.TBomb?,
	Runner: potatoFx.TRunner?,
	Warning: potatoFx.TWarning?,
}

local potatoShow = {}

potatoShow.EOutcome = EOutcome

-- What the world round it does, filled by its owner: the camera's shake and lens punch, a word over a spot, this
-- player's Gold and Gems figures, a throw of Gold or Gems (`isGem`) out of a spot to a player, whether a player is this
-- one, and a player's root (nil while they have no body drawn).
potatoShow.Context = {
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
}
local Context = potatoShow.Context

-- What the HUD draws of it while it runs: whether it is on, whether it is still falling, who holds it (nil: nobody yet)
-- and whether that is this player, how many times it was passed, how many beeps (and the os.clock() of the last), how
-- hot it is (0 to 1, past 1 in its last moment), the bomb's heart (nil while none: the HUD's mark over it rides it), the
-- monsters its blast took, the Gold and Gems it paid this player, and once it is over, how (EOutcome; -1 while it
-- runs).
potatoShow.Bar = {
	IsUp = false,
	IsFalling = false,
	Holder = nil :: Player?,
	IsSelfHolder = false,
	Passes = 0,
	Beeps = 0,
	BeepAt = -math.huge,
	Heat = 0,
	Bomb = nil :: BasePart?,
	Kills = 0,
	OwnGold = 0,
	OwnGems = 0,
	Outcome = -1,
}

local bar = potatoShow.Bar

local shown: TShown? = nil
-- What it draws moves on this: real seconds at the match's scale, so a stopped match holds everything where it is.
local showClock = 0
local random = Random.new()

local function play(name: string, at: Vector3, speed: number?)
	local _, sound = SoundsCore.PlayWorldNamed(EVENTS, name, at)
	if sound and speed then
		sound.PlaybackSpeed *= speed
	end
end

-- `name` riding `part` (heard moving with the bomb), handed back to be stepped or cut short; nil until it is in the bank.
local function playOn(name: string, part: BasePart): Sound?
	local source = SoundsCore.FindRandom(EVENTS, name) or SoundsCore.FindNamed(EVENTS, name)
	if not source then return nil end

	return SoundsCore.PlaySoundOnPart(source, part)
end

-- Its fuse and its warning cut short (its spark snuffed); a looped Sound never ends on its own.
local function hush(current: TShown)
	local fuse = current.Fuse
	if fuse then
		current.Fuse = nil
		fuse:Destroy()
	end
	local warn = current.Warn
	if warn then
		current.Warn = nil
		warn:Destroy()
	end
end

-- Its fuse's loop at `heat`: louder and higher as it heats, silent while it waits unseen to fall, each in steps of a
-- fiftieth, written only when it changes.
local function stepFuseSound(current: TShown, heat: number)
	local fuse = current.Fuse
	if not fuse then return end
	local share = math.min(heat / 2, 1)
	local isUnseen = current.State == "Falling" and not current.IsFallHeard
	local level = if isUnseen then 0 else Tune.FUSE_QUIET + (1 - Tune.FUSE_QUIET) * share
	local volume = current.FuseVolume * math.round(level * 50) / 50
	local speed = math.round((1 + Tune.FUSE_RISE * share) * 50) / 50
	if volume ~= current.FuseWritten then
		current.FuseWritten = volume
		fuse.Volume = volume
	end
	if speed ~= current.FuseSpeed then
		current.FuseSpeed = speed
		fuse.PlaybackSpeed = speed
	end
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

local function fitOf(root: BasePart): number
	return root.Size.Y / 2
end

-- Where it rides over `root`, in the world.
local function headOf(root: BasePart): Vector3
	return (root.CFrame * CFrame.new(0, Tune.RIDE_UP * fitOf(root), 0)).Position
end

local function feetOf(root: BasePart): Vector3
	return root.Position - UP * (root.Size.Y * Tune.ROOT_LIFT)
end

local function freeRoof(current: TShown)
	local roof = current.Roof
	if not roof then return end
	current.Roof = nil
	roofBreak.Free(roof)
end

local function freeBomb(current: TShown)
	local bomb = current.Bomb
	if not bomb then return end
	current.Bomb = nil
	current.Runner = nil
	-- Its fuse and warning ride its parts: gone with them.
	current.Fuse = nil
	current.Warn = nil
	potatoPieces.Free(bomb)
	bar.Bomb = nil
end

local function forget()
	local current = shown
	if not current then return end
	shown = nil
	freeRoof(current)
	freeBomb(current)
	local warning = current.Warning
	if warning then potatoFx.FreeWarning(warning) end
end

-- Seconds it has left (game seconds), never under 0.
local function leftOf(current: TShown, now: number): number
	return math.max(current.BlowsAt - now, 0)
end

-- How hot it is with `left` seconds to go: 0 cold, 1 red-hot as its warning comes, on toward 2 (white-hot) at its end.
local function heatOf(left: number): number
	local red = math.clamp((Tune.HEAT_FROM - left) / (Tune.HEAT_FROM - Tune.WARN_SECONDS), 0, 1)
	local white = math.clamp(1 - left / Tune.WARN_SECONDS, 0, 1)
	return red + white
end

-- Its swell and squash springs on by `dt`.
local function stepSprings(current: TShown, dt: number)
	local swellPull = -Tune.STIFFNESS * current.Swell - Tune.DAMPING * current.SwellSpeed
	current.SwellSpeed += swellPull * dt
	current.Swell += current.SwellSpeed * dt
	local squashPull = -Tune.STIFFNESS * current.Squash - Tune.DAMPING * current.SquashSpeed
	current.SquashSpeed += squashPull * dt
	current.Squash += current.SquashSpeed * dt
end

-- Its fuse kicked `speed` rad a second a random level way.
local function whip(current: TShown, speed: number)
	local angle = random:NextNumber(0, 2 * math.pi)
	current.LeanSpeed += Vector3.new(math.cos(angle), 0, math.sin(angle)) * speed
end

-- Lands on its holder's head: riding `root`, squashed `kick` down, a bonk; this player's own head punched and told.
local function catch(current: TShown, root: BasePart, kick: number)
	current.State = "Riding"
	current.SquashSpeed += kick
	current.BeepAt = showClock
	whip(current, Tune.CATCH_WHIP)
	local bomb = current.Bomb
	if bomb then potatoPieces.Ride(bomb, root) end
	local head = headOf(root)
	potatoFx.Catch(head)
	play("PotatoCatch", head)
	bar.IsFalling = false
	if not Context.IsSelf(current.Holder) then return end
	Context.Punch(Tune.CATCH_PUNCH, Tune.CATCH_PUNCH_SECONDS)
	Context.Word(root.Position + UP * Tune.WORD_UP, "YOU HAVE IT!")
end

-- ============================== The frame

-- Falling onto its first head, faster and faster, tumbling, smoking.
local function stepFall(current: TShown, now: number)
	local bomb = current.Bomb
	if not bomb then return end
	local root = Context.RootOf(current.Holder)
	local to = if root then headOf(root) else current.LastAt
	if root then current.LastFeet = feetOf(root) end
	local left = current.LandsAt - now
	if not current.IsRoofAsked and left <= Tune.FALL_SHOWN + Tune.ROOF_WARN then
		current.IsRoofAsked = true
		local made = roofBreak.New(current.LastFeet, Tune.ROOF_TALL, Tune.ROOF_RADIUS, Tune.ROOF_KINDS)
		if made then
			-- On the bomb's own clock.
			made.BreakAt, made.ClearAt = Tune.FALL_SHOWN, Tune.FALL_SHOWN - 0.12
		end
		current.Roof = made
	end
	local roof = current.Roof
	if roof and roofBreak.Step(roof, left) then play("BoulderCrack", roof.Roof) end
	if left <= 0 and root then
		freeRoof(current)
		current.LastAt = to
		catch(current, root, Tune.FALL_SQUASH)
		play("PotatoBonk", to)
		return
	end
	-- Out of sight until then (Started put it there).
	if left > Tune.FALL_SHOWN then return end

	if not current.IsFallHeard then
		current.IsFallHeard = true
		playOn("PotatoFall", bomb.Heart)
	end
	local share = math.max(left, 0) / Tune.FALL_SHOWN
	local tumble = CFrame.fromAxisAngle(Vector3.new(1, 0, 0.6).Unit, Tune.FALL_TURNS * 2 * math.pi * share)
	local from = if roof then roof.Roof else to + UP * Tune.FALL_HEIGHT
	local frame = CFrame.new(to:Lerp(from, share * share)) * tumble
	potatoPieces.Place(bomb, frame)
	current.Frame = frame
	current.LastAt = frame.Position
	local runner = current.Runner
	if runner then potatoFx.Run(runner, 0.6, 1, 0) end
end

-- Passed: flying in an arc from where it left to its new holder's head, turning, streaking.
local function stepHop(current: TShown)
	local bomb = current.Bomb
	if not bomb then return end
	local root = Context.RootOf(current.Holder)
	local to = if root then headOf(root) else current.LastAt
	if root then current.LastFeet = feetOf(root) end
	local t = math.clamp((showClock - current.HopAt) / Tune.HOP_SECONDS, 0, 1)
	if t >= 1 and root then
		catch(current, root, Tune.CATCH_SQUASH)
		return
	end

	local way = to - current.HopFrom
	local eased = 1 - (1 - t) * (1 - t)
	local arc = Tune.HOP_ARC + Tune.HOP_ARC_PER * way.Magnitude
	local at = current.HopFrom:Lerp(to, eased) + UP * arc * 4 * t * (1 - t)
	local flat = Vector3.new(way.X, 0, way.Z)
	local axis = if flat.Magnitude > 1e-3 then flat.Unit:Cross(UP) else Vector3.xAxis
	local frame = CFrame.new(at) * CFrame.fromAxisAngle(axis, -2 * math.pi * t)
	potatoPieces.Place(bomb, frame)
	current.Frame = frame
	current.LastAt = at
	local runner = current.Runner
	if runner then potatoFx.Run(runner, 0.8, 0, 1) end
end

-- Riding its holder's head, in their root's own space: bobbing, trailing their run a little, leaning into it, turning,
-- shaking as it heats. A holder with no body drawn leaves it where it last was.
local function stepRide(current: TShown, dt: number, heat: number)
	local bomb = current.Bomb
	if not bomb then return end
	local root = Context.RootOf(current.Holder)
	if not root then
		potatoPieces.Ride(bomb, nil)
		potatoPieces.Place(bomb, CFrame.new(current.LastAt))
		return
	end
	potatoPieces.Ride(bomb, root)

	local velocity = root.AssemblyLinearVelocity
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	current.Velocity += (flat - current.Velocity) * (1 - math.exp(-Tune.EASE * dt))
	local own = root.CFrame:VectorToObjectSpace(current.Velocity)
	local lag = -own * Tune.LAG
	if lag.Magnitude > Tune.LAG_MOST then lag = lag.Unit * Tune.LAG_MOST end
	local lean = CFrame.identity
	local speed = own.Magnitude
	if speed > 1e-2 then
		-- About (its way x up) the top tips back against its way.
		local axis = (own / speed):Cross(UP)
		lean = CFrame.fromAxisAngle(axis, math.min(speed * Tune.LEAN, Tune.LEAN_MOST))
	end
	local hot = math.min(heat, 1)
	local t = showClock * Tune.JITTER_RATE
	local shake = Vector3.new(math.noise(t, 3.1), math.noise(t, 9.7), math.noise(t, 17.3)) * Tune.JITTER * hot
	current.SpinRate = Tune.SPIN + (Tune.HOT_SPIN - Tune.SPIN) * hot
	current.Spin = (current.Spin + current.SpinRate * dt) % (2 * math.pi)
	local bob = Tune.BOB * math.sin(showClock * Tune.BOB_RATE)
	local up = Tune.RIDE_UP * fitOf(root) + bob
	local frame = CFrame.new(Vector3.new(0, up, 0) + lag + shake) * lean * CFrame.Angles(0, current.Spin, 0)
	potatoPieces.Pose(bomb, frame)
	current.Frame = root.CFrame * frame
	current.LastAt = current.Frame.Position
	current.LastFeet = feetOf(root)
	local runner = current.Runner
	if runner then potatoFx.Run(runner, 0.35 + 0.65 * hot, 0, 0) end
end

-- A beep: its belt lit, a swell, a ring off it, heard higher as its end nears.
local function beep(current: TShown, left: number)
	current.BeepAt = showClock
	local hot = math.min(heatOf(left), 1)
	current.SwellSpeed += Tune.BEEP_SWELL * (1 + hot)
	whip(current, Tune.BEEP_WHIP + Tune.BEEP_WHIP_HOT * hot)
	bar.Beeps += 1
	bar.BeepAt = os.clock()
	potatoFx.Beep(current.LastAt, left < Tune.HEAT_FROM)
	local rise = 1 + Tune.BEEP_RISE * math.clamp(1 - left / Tune.RISE_FROM, 0, 1)
	play("PotatoBeep", current.LastAt, rise)
end

-- The bomb with `left` seconds to go at `heat`: its belts (a beep's flash, running round it hot, by turns at its end),
-- its shell's heat and breath, its spark's twirl and crackle, its swell and squash.
local function drawBomb(current: TShown, bomb: potatoPieces.TBomb, left: number, heat: number, dt: number)
	local hot = math.min(heat, 1)
	local since = showClock - current.BeepAt
	local glow = math.max(1 - since / Tune.BEEP_GLOW, 0)
	local roll = Tune.ROLL * hot
	local glowA, glowB = glow, if since >= roll then math.max(1 - (since - roll) / Tune.BEEP_GLOW, 0) else 0
	if left < Tune.WARN_SECONDS then
		current.Chase += (Tune.CHASE + (Tune.CHASE_END - Tune.CHASE) * (1 - left / Tune.WARN_SECONDS)) * dt
		local turn = math.sin(current.Chase)
		glowA, glowB = math.max(glowA, 0.5 + 0.5 * turn), math.max(glowB, 0.5 - 0.5 * turn)
	end
	potatoPieces.Glow(bomb, glowA, glowB, heat, glow)

	local crackle = 1 + 2 * Tune.CRACKLE * math.noise(showClock * Tune.CRACKLE_RATE, 5.5)
	current.SparkTurn = (current.SparkTurn + (Tune.TWIRL + Tune.TWIRL_HOT * hot) * dt) % (2 * math.pi)
	potatoPieces.Twirl(bomb, current.SparkTurn, crackle + Tune.SPARK_BEEP * glow)

	local warned = Tune.WARN_SWELL * math.clamp(1 - left / Tune.WARN_SECONDS, 0, 1)
	local swell = 1 + current.Swell + warned
	potatoPieces.Squash(bomb, swell * (1 + current.Squash * Tune.CATCH_WIDE), swell * (1 - current.Squash))
end

-- Its beeps, glow, heat, swell and warning: what it does wherever it is, once it has landed.
local function stepFuse(current: TShown, now: number, dt: number): number
	local left = leftOf(current, now)
	local heat = heatOf(left)
	bar.Heat = heat
	stepFuseSound(current, heat)
	if current.State ~= "Falling" and now >= current.NextBeepAt and left > 0 then
		beep(current, left)
		local every = math.clamp(left * Tune.BEEP_PER_LEFT, Tune.BEEP_FASTEST, Tune.BEEP_SLOWEST)
		current.NextBeepAt = now + every
	end

	local bomb = current.Bomb
	if bomb then drawBomb(current, bomb, left, heat, dt) end

	if current.State == "Falling" or left > Tune.WARN_SECONDS then return heat end
	local warning = current.Warning
	if not warning then
		warning = potatoFx.NewWarning(current.Radius)
		current.Warning = warning
	end
	if not current.IsWarnHeard and bomb then
		current.IsWarnHeard = true
		-- Built to land on the blast, WARN_SECONDS on.
		current.Warn = playOn("PotatoWarn", bomb.Heart)
	end
	potatoFx.DrawWarning(
		warning :: potatoFx.TWarning,
		current.LastFeet,
		current.Radius,
		1 - left / Tune.WARN_SECONDS,
		left,
		dt
	)
	return heat
end

-- Its fuse's spring on by `dt`: toward the lean its own push and spin give it, in the Heart's space.
local function stepWhip(current: TShown, dt: number)
	local bomb = current.Bomb
	if not bomb or dt <= 0 then return end
	local at = current.LastAt
	local was = current.WasAt
	current.WasAt = at
	local moving = if was then (at - was) / dt else current.Moving
	-- A jump (out of sight, a teleport) starts it again, never a fling.
	if moving.Magnitude > Tune.WHIP_JUMP then
		current.Moving, current.Push = Vector3.zero, Vector3.zero
		return
	end
	local ease = 1 - math.exp(-Tune.WHIP_EASE * dt)
	local eased = current.Moving + (moving - current.Moving) * ease
	local push = (eased - current.Moving) / dt
	current.Moving = eased
	current.Push += (push - current.Push) * ease
	local pushed = current.Push
	if pushed.Magnitude > Tune.WHIP_PUSH_MOST then pushed = pushed.Unit * Tune.WHIP_PUSH_MOST end

	-- Pushed one way, its top is left behind the other; spun, it is flung out the way it leans (its own +X).
	local own = current.Frame:VectorToObjectSpace(-pushed * Tune.WHIP_PER)
	local fling = Tune.SPIN_FLING * current.SpinRate * current.SpinRate
	local target = Vector3.new(own.X + fling, 0, own.Z)
	local pull = (target - current.Lean) * Tune.WHIP_STIFFNESS - current.LeanSpeed * Tune.WHIP_DAMPING
	current.LeanSpeed += pull * dt
	local lean = current.Lean + current.LeanSpeed * dt
	local most = potatoPieces.LEAN_MOST
	if lean.Magnitude > most then
		local out = lean.Unit
		lean = out * most
		local outward = current.LeanSpeed:Dot(out)
		if outward > 0 then
			current.LeanSpeed -= out * outward * (1 + Tune.WHIP_BOUNCE)
		end
	end
	current.Lean = lean
	potatoPieces.Lean(bomb, lean)
end

-- Defused: dropped off the head, cooling, tumbling and bouncing on the floor under where its holder stood, then gone
-- in a puff.
local function stepFizzle(current: TShown, dt: number)
	local bomb = current.Bomb
	local t = showClock - current.FizzleAt
	if not bomb or t >= Tune.FIZZLE_SECONDS then
		potatoFx.Leave(current.LastAt)
		play("PotatoPoof", current.LastAt)
		forget()
		return
	end

	local speed = current.FizzleSpeed - UP * Tune.FIZZLE_GRAVITY * dt
	local at = current.LastAt + speed * dt
	local floor = current.LastFeet.Y + potatoPieces.RADIUS
	if at.Y > floor then
		current.Tumble += Tune.FIZZLE_TUMBLE * dt
	else
		at = Vector3.new(at.X, floor, at.Z)
		local blow = -speed.Y
		if blow > Tune.FIZZLE_SETTLE then
			current.SquashSpeed += blow * Tune.FIZZLE_SQUASH
			whip(current, blow * Tune.FIZZLE_WHIP)
			play("PotatoBonk", at, Tune.FIZZLE_BONK)
			speed = Vector3.new(speed.X * Tune.FIZZLE_SLIDE, blow * Tune.FIZZLE_BOUNCE, speed.Z * Tune.FIZZLE_SLIDE)
		else
			local slide = math.exp(-Tune.FIZZLE_FRICTION * dt)
			speed = Vector3.new(speed.X * slide, 0, speed.Z * slide)
		end
		-- Round, it rocks back onto its foot: never left lying with its fuse through the floor.
		local upright = math.round(current.Tumble / (2 * math.pi)) * 2 * math.pi
		current.Tumble += (upright - current.Tumble) * (1 - math.exp(-Tune.FIZZLE_ROCK * dt))
	end
	current.FizzleSpeed = speed
	local frame = CFrame.new(at) * CFrame.fromAxisAngle(current.TumbleAxis, -current.Tumble)
	potatoPieces.Place(bomb, frame)
	current.Frame = frame
	current.LastAt = at
	potatoPieces.Glow(bomb, 0, 0, current.FizzleHeat * math.exp(-Tune.FIZZLE_COOL * t), 0)
	potatoPieces.Squash(bomb, 1 + current.Squash * Tune.CATCH_WIDE, 1 - current.Squash)
	local runner = current.Runner
	if runner then potatoFx.Run(runner, 0, Tune.FIZZLE_SMOKE * (1 - t / Tune.FIZZLE_SECONDS), 0) end
end

-- Over: its warning's flash fading, then gone.
local function stepOver(current: TShown, dt: number)
	local warning = current.Warning
	if warning and potatoFx.DrawWarning(warning, current.LastFeet, current.Radius, 1, 0, dt) then return end
	forget()
end

-- Once a frame, with the real seconds since the last.
function potatoShow.Step(realDt: number)
	local dt = math.min(realDt, 1 / 15) * TimeCore.TimeScale
	showClock += dt
	potatoFx.Step(dt, TimeCore.TimeScale)
	local current = shown
	if not current then return end
	if current.State == "Over" then
		stepOver(current, dt)
		return
	end

	local now = TimeCore.GameClock
	stepSprings(current, dt)
	if current.State == "Fizzling" then
		stepFizzle(current, dt)
		if shown == current then stepWhip(current, dt) end
		return
	end
	if current.State == "Falling" then
		stepFall(current, now)
	elseif current.State == "Hopping" then
		stepHop(current)
	end
	local heat = stepFuse(current, now, dt)
	if current.State == "Riding" then stepRide(current, dt, heat) end
	stepWhip(current, dt)
end

-- ============================== The server's word

-- It is let go onto `holder` (landing in `landsIn` game seconds; 0: held already, for a player who came in on it),
-- going off in `blowsIn`, passed `passes` times so far, its blast `radius` out.
function potatoShow.Started(holder: Player, landsIn: number, blowsIn: number, passes: number, radius: number)
	forget()
	local now = TimeCore.GameClock
	local bomb = potatoPieces.New()
	bomb.Model.Parent = potatoFx.Folder()
	local runner = potatoFx.NewRunner(bomb.Tip, bomb.Heart)
	local root = Context.RootOf(holder)
	local head = if root then headOf(root) else Vector3.zero
	local current: TShown = {
		Holder = holder,
		Radius = radius,
		State = if landsIn > 0 then "Falling" else "Riding",
		LandsAt = now + landsIn,
		BlowsAt = now + blowsIn,
		NextBeepAt = now + landsIn,
		BeepAt = -math.huge,
		HopAt = -math.huge,
		HopFrom = head,
		Swell = 0,
		SwellSpeed = 0,
		Squash = 0,
		SquashSpeed = 0,
		Velocity = Vector3.zero,
		Spin = random:NextNumber(0, 2 * math.pi),
		SpinRate = Tune.SPIN,
		Frame = CFrame.new(head),
		Moving = Vector3.zero,
		Push = Vector3.zero,
		WasAt = nil,
		Lean = Vector3.zero,
		LeanSpeed = Vector3.zero,
		SparkTurn = random:NextNumber(0, 2 * math.pi),
		Chase = 0,
		FizzleAt = 0,
		FizzleSpeed = Vector3.zero,
		Tumble = 0,
		TumbleAxis = Vector3.xAxis,
		FizzleHeat = 0,
		LastAt = head,
		LastFeet = if root then feetOf(root) else head,
		IsFallHeard = false,
		Roof = nil,
		IsRoofAsked = false,
		IsWarnHeard = false,
		Fuse = nil,
		FuseVolume = 0,
		FuseWritten = -1,
		FuseSpeed = -1,
		Warn = nil,
		Bomb = bomb,
		Runner = runner,
		Warning = nil,
	}
	shown = current
	-- Out of sight until it is drawn.
	potatoPieces.Place(bomb, CFrame.new(head - UP * 500))
	if landsIn <= 0 and root then potatoPieces.Ride(bomb, root) end
	local fuse = playOn("PotatoFuse", bomb.SparkPart)
	if fuse then
		current.Fuse = fuse
		current.FuseVolume = fuse.Volume
		fuse.Volume = 0
		if fuse.TimeLength > 0 then fuse.TimePosition = random:NextNumber(0, fuse.TimeLength) end
	end
	if landsIn > 0.5 then SoundsCore.PlayFlatNamed(EVENTS, "PotatoStart") end

	bar.IsUp = true
	bar.IsFalling = landsIn > 0
	bar.Holder = holder
	bar.IsSelfHolder = Context.IsSelf(holder)
	bar.Passes = passes
	bar.Beeps = 0
	bar.BeepAt = -math.huge
	bar.Heat = 0
	bar.Bomb = bomb.Heart
	bar.Kills = 0
	bar.OwnGold = 0
	bar.OwnGems = 0
	bar.Outcome = -1
end

-- It went to `holder`'s head from `giver`'s (nil: a hop, its holder gone down or out; drawn as a pass all the same).
-- Passed `passes` times now.
function potatoShow.Passed(holder: Player, giver: Player?, _isHop: boolean, passes: number)
	local current = shown
	if not current or current.State == "Over" or current.State == "Fizzling" then return end
	bar.Holder = holder
	bar.IsSelfHolder = Context.IsSelf(holder)
	bar.Passes = passes
	-- Still falling: it falls onto its new holder instead (its first went down before it landed).
	if current.State == "Falling" then
		current.Holder = holder
		return
	end

	local from = current.LastAt
	potatoFx.Leave(from)
	if giver and Context.IsSelf(giver) then Context.Word(from + UP * 1.5, "PASSED!") end
	current.Holder = holder
	current.State = "Hopping"
	current.HopFrom = from
	current.HopAt = showClock
	whip(current, Tune.LEAVE_WHIP)
	local bomb = current.Bomb
	if not bomb then return end
	potatoPieces.Ride(bomb, nil)
	potatoPieces.Place(bomb, CFrame.new(from))
	playOn("PotatoPass", bomb.Heart)
end

-- It went off over `at` (Events.PotatoBlast's word), already credited.
function potatoShow.Blast(
	holder: Player?,
	at: Vector3,
	radius: number,
	kills: number,
	isSpared: boolean,
	takers: { Player },
	golds: { number },
	gems: { number }
)
	local current = shown
	local heart = if current then current.LastAt else at + UP * 4
	-- The bodies it kills are thrown away from its middle as they come in.
	blasts.Add(at + UP * 2, radius)
	potatoFx.Blast(at, heart, radius)
	play("PotatoBlast", heart)
	feel(at, Tune.BLAST_SHAKE, Tune.BLAST_SHAKE_SECONDS, Tune.BLAST_PUNCH, Tune.BLAST_PUNCH_SECONDS)
	if holder then
		Context.Word(at + UP * (Tune.WORD_UP + Tune.ROOT_LIFT * 2), if isSpared then "SPARED!" else "SACRIFICE!")
	end
	bar.Kills = kills

	for i, taker in takers do
		local gold, gem = golds[i] or 0, gems[i] or 0
		if gold > 0 then Context.Throw(heart, gold, false, taker) end
		if gem > 0 then Context.Throw(heart, gem, true, taker) end
		if not Context.IsSelf(taker) then continue end
		bar.OwnGold += gold
		bar.OwnGems += gem
		if gold > 0 then Context.Gold(heart, gold) end
		if gem > 0 then Context.Gems(heart + UP * Tune.GEMS_LIFT, gem) end
	end

	if not current then return end
	local warning = current.Warning
	if warning then potatoFx.WarningBlown(warning) end
	current.LastFeet = at
	current.State = "Over"
	freeBomb(current)
end

-- It is over (Events.PotatoEnded's word).
function potatoShow.Ended(outcome: number)
	bar.Outcome = outcome
	local current = shown
	if not current then return end
	if outcome == EOutcome.Defused and current.State ~= "Over" and current.State ~= "Fizzling" then
		potatoFx.Fizzle(current.LastAt)
		play("PotatoFizzle", current.LastAt)
		hush(current)
		local bomb = current.Bomb
		if not bomb then
			forget()
			return
		end
		local warning = current.Warning
		if warning then
			potatoFx.FreeWarning(warning)
			current.Warning = nil
		end
		current.FizzleHeat = heatOf(leftOf(current, TimeCore.GameClock))
		current.State = "Fizzling"
		current.FizzleAt = showClock
		local angle = random:NextNumber(0, 2 * math.pi)
		local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
		current.FizzleSpeed = UP * Tune.FIZZLE_HOP + way * Tune.FIZZLE_OUT
		-- Tumbling forward over its way, one axis all through: an axis taken from its speed would turn once it stops.
		current.TumbleAxis = way:Cross(UP)
		-- Let go, it no longer spins: nothing flings its fuse out.
		current.SpinRate = 0
		current.SquashSpeed += Tune.CATCH_SQUASH
		bar.Bomb = nil
		potatoPieces.Spark(bomb, false)
		potatoPieces.Ride(bomb, nil)
		potatoPieces.Place(bomb, current.Frame)
		return
	end
	-- Gone with the run, or over with no blast seen here.
	if current.State ~= "Over" and current.State ~= "Fizzling" then forget() end
end

return potatoShow
