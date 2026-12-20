-- The Mythic Chest's life at the stall (StallController; PlanMonetization.md section 8, Animations.md 66), on its own
-- clips: the hole bursts open and it comes up out of it like a cork, roaring with its lid thrown open, and hovers on
-- its wingbeat over the pit, peeking at whoever stands near. Bought, it backflips off and flies to its buyer, brakes
-- before them, rattles harder and harder in the air and pops open (chestFx's Mythic), spits its three goods out of
-- its mouth one at a time as the server hands them over (StallCore.ChestGoodAt), slams shut, flies home and dives head
-- first down its pit, carrying its hole's hell (chestHoleFx, VFX.md 108). Plain functions over the show they make; the
-- caller owns it and steps it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Clips = require(script.Parent.Clips)
local Cues = require(script.Parent.Cues)
local Pieces = require(script.Parent.Pieces)
local Rig = require(script.Parent.Rig)
local chestFx = require(script.Parent.Parent.Parent.Utils.chestFx)
local chestHoleFx = require(script.Parent.Parent.Parent.Utils.chestHoleFx)
local meteorFx = require(script.Parent.Parent.Parent.Utils.meteorFx)
local relicShow = require(script.Parent.Parent.Parent.Utils.relicShow)
local upgradePodFx = require(script.Parent.Parent.Parent.Utils.upgradePodFx)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local StallCore = require(ReplicatedStorage.Shared.Core.StallCore)

local ChestShow = {}

local UP = Vector3.yAxis
local CLIPS = Clips.Chest

local Tune = table.freeze({
	-- A peek now and then while the camera is within PEEK_NEAR studs: every PEEK_EVERY seconds, give or take.
	PEEK_NEAR = 30,
	PEEK_EVERY = NumberRange.new(4, 8),
	-- Its flight's arc (studs high at the middle).
	ARC = 4,
	-- Over its buyer it follows them on a spring closing this share of the way a second (as a rate), round them to
	-- where their camera looks at TURN (the same, of the angle: it swings round them, never through them).
	FOLLOW = 7,
	TURN = 5,
	-- It banks into every turn: BANK radians of roll a radian a second of turning, BANK_MOST at most, eased at
	-- BANK_EASE (a rate).
	BANK = 0.09,
	BANK_MOST = 0.42,
	BANK_EASE = 8,
	-- On its way it turns from how it stood toward where it flies over the first FLY_TURN of the flight (out of the
	-- backflip it faces away from its buyer), then rears to face them as it brakes.
	FLY_TURN = 0.5,
	-- The middle good's light stands on its open box (BOX_TOP over its pivot: its clips fly it 2.7 up, the box 3.5
	-- tall); the others' reach the floor, under their buyer's feet (an R6 root is a third of the body's height).
	BOX_TOP = 6.4,
	-- Its mouth over its Body's middle (chestFx's effects come out there), and its light while it is open.
	MOUTH = 1.6,
	-- The roar and the pop punch the view of whoever is within PUNCH_NEAR studs.
	PUNCH_NEAR = 40,
	-- After its last good: open this long, then shut, once every good riding it is taken (WAIT_MOST longer at most).
	SHUT_AFTER = 0.9,
	WAIT_MOST = 6,
	-- Where its goods hang while they ride it, in turn (its frame: x its left, y up from its foot, -z toward its
	-- buyer): the first, its best, high over the middle, the others wide to either side over the wings, out in front of
	-- its lid; a good counted as its own within CLAIM studs of its mouth.
	SLOTS = table.freeze({
		Vector3.new(0, 10.5, -2.5),
		Vector3.new(-6.5, 8, -2.5),
		Vector3.new(6.5, 8, -2.5),
	}),
	CLAIM = 12,
	-- Its rattle's knocks in the Open clip, and when its hush comes (seconds into it): the rays drawn in build to it.
	KNOCKS = 14,
	HUSH = 1.75,
	-- Its look's grade (chestFx), and the fire it breathes (tongues, studs tall): its roar's, its pop's, a spit's.
	GRADE = "MythicChest",
	ROAR_FIRE = 5,
	ROAR_TALL = NumberRange.new(6, 9),
	POP_FIRE = 7,
	POP_TALL = NumberRange.new(9, 13),
	SPIT_FIRE = 2,
	SPIT_TALL = NumberRange.new(3.5, 5.5),
	-- Its ember's light (VFX.md 86: one that stays peaks at 0.35, a flash at 0.8): GLOW breathing GLOW_BREATH at
	-- GLOW_HZ, flared to FLARE as it roars, pops or slams, back down over FLARE_SECONDS.
	GLOW = 0.27,
	GLOW_BREATH = 0.07,
	GLOW_HZ = 0.8,
	FLARE = 0.8,
	SLAM_FLARE = 0.5,
	FLARE_SECONDS = 0.5,
	-- Where its lock's embers come off, in the lock's frame.
	LOCK = Vector3.zero,
})

export type TPhase =
	"Down"
	| "Rise"
	| "Hover"
	| "Take"
	| "Fly"
	| "Brake"
	| "Open"
	| "Spit"
	| "Close"
	| "Home"
	| "Dive"
	| "Gone"

export type TShow = {
	Chest: Pieces.TChest,
	Phase: TPhase,
	-- The clip playing (its own clock: it runs without a rig too) and its start.
	Clip: string?,
	ClipAt: number,
	ClipLast: number,
	-- When the phase began.
	PhaseAt: number,
	-- Bought: by whom and when; where its flight starts and ends; whether it is on its way home.
	Buyer: Player?,
	BoughtAt: number,
	From: CFrame,
	To: CFrame,
	IsHome: boolean,
	-- Where its Heart stands now.
	Frame: CFrame,
	Fx: chestFx.TState?,
	Knocks: number,
	IsPopped: boolean,
	Spat: number,
	-- The goods riding it now (relicShow), in the order they came out.
	Rides: { relicShow.TRide },
	NextPeekAt: number,
	-- Its sounds: each played where it is (it is gone at the bottom of its hole, before the hole has shut).
	Cues: Cues.TState,
	-- Its wings' fire stones (each wing's wrist joint, nil without a rig), and its ember's flare: how bright, from when,
	-- and the light last written.
	Stones: { Attachment },
	Flare: number,
	FlareAt: number,
	GlowWritten: number,
	-- Its lock's embers (chestHoleFx.Smoulder), on while it is up.
	Smoulder: ParticleEmitter,
	-- The flat way it hangs out from its buyer (eased round to where they look), its heading when its flight began,
	-- its turn from where it stood at the start of a brake, its bank, its last yaw, and the floor under its buyer.
	Way: Vector3,
	FlyYaw: number,
	BrakeFrom: CFrame,
	Bank: number,
	LastYaw: number,
	Floor: number?,
	-- Gold paid before it popped, poured as it pops (StallController holds it back from the counter meanwhile).
	Owed: number,
}

export type TContext = {
	Pieces: Pieces.TPieces,
	-- Where a player's root is (nil: gone), the flat way they look (their camera's; nil: unknown), and where the camera
	-- is.
	RootOf: (player: Player) -> BasePart?,
	WayOf: (player: Player) -> Vector3?,
	Camera: Vector3,
	LocalPlayer: Player,
	-- It pops open over its buyer: its Gold and Gems come out of `mouth`.
	Pay: (show: TShow, mouth: Vector3) -> (),
}

local random = Random.new()

local function play(show: TShow, name: string, clock: number, blend: number?)
	show.Clip, show.ClipAt, show.ClipLast = name, clock, -1e-6
	local rig = show.Chest.Rig
	if rig then Rig.Play(rig, name, clock, blend) end
end

local function phase(show: TShow, to: TPhase, clock: number)
	show.Phase, show.PhaseAt = to, clock
end

local function home(show: TShow): CFrame
	return show.Chest.Frame
end

-- A flat way's yaw (CFrame.Angles(0, yaw, 0) looks along it), and back.
local function yawOf(way: Vector3): number
	return math.atan2(-way.X, -way.Z)
end

local function wayAt(yaw: number): Vector3
	return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
end

-- `angle` in (-pi, pi].
local function wrapped(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

local function smoothstep(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function mouthAt(show: TShow): Vector3
	return show.Chest.Body.Position + UP * Tune.MOUTH
end

local function punch(context: TContext, at: Vector3, degrees: number, seconds: number)
	if (context.Camera - at).Magnitude > Tune.PUNCH_NEAR then return end
	fovPunch.Punch(degrees, seconds)
end

-- Its wings' fire stones, in the wrists the fingers turn on (each wing's first finger's joint).
local function stonesOf(chest: Pieces.TChest): { Attachment }
	local stones = {}
	local rig = chest.Rig
	if not rig then return stones end
	for _, name in { "Finger1L", "Finger1R" } do
		local finger = rig.Parts[name]
		local joint = if finger then finger:FindFirstChild("Joint") else nil
		if joint and joint:IsA("Attachment") then table.insert(stones, joint) end
	end
	return stones
end

-- The part its ember lock rides (its Body without a rig).
local function lockOf(chest: Pieces.TChest): BasePart
	local rig = chest.Rig
	return if rig and rig.Parts.Lock then rig.Parts.Lock else chest.Body
end

-- Its ember flares to `light` now, and dies back to its breath.
local function flare(show: TShow, light: number, clock: number)
	show.Flare, show.FlareAt = light, clock
end

-- A chest down its hole, coming up at `clock` (the hole bursts open as it starts).
function ChestShow.New(chest: Pieces.TChest, clock: number): TShow
	return {
		Chest = chest,
		Phase = "Down",
		Clip = nil,
		ClipAt = clock,
		ClipLast = 0,
		PhaseAt = clock,
		Buyer = nil,
		BoughtAt = 0,
		From = chest.Frame,
		To = chest.Frame,
		IsHome = true,
		Frame = chest.Frame,
		Fx = nil,
		Knocks = 0,
		IsPopped = false,
		Spat = 0,
		Rides = {},
		NextPeekAt = clock + random:NextNumber(Tune.PEEK_EVERY.Min, Tune.PEEK_EVERY.Max),
		Cues = Cues.New(),
		Stones = stonesOf(chest),
		Flare = 0,
		FlareAt = -math.huge,
		GlowWritten = -1,
		Smoulder = chestHoleFx.Smoulder(lockOf(chest), Tune.LOCK),
		Way = Vector3.xAxis,
		FlyYaw = 0,
		BrakeFrom = CFrame.identity,
		Bank = 0,
		LastYaw = yawOf(chest.Frame.LookVector),
		Floor = nil,
		Owed = 0,
	}
end

-- It comes up out of its hole now.
function ChestShow.Rise(show: TShow, context: TContext, clock: number)
	if show.Phase ~= "Down" then return end
	Pieces.OpenHole(context.Pieces, clock)
	phase(show, "Rise", clock)
	play(show, "Rise", clock, 0)
	-- Its effects come out of its mouth, on its body.
	show.Fx = chestFx.New(Tune.GRADE, show.Chest.Body, Tune.MOUTH, show.Chest.Frame.Position - UP * 3)
end

-- Whether it hangs over its hole for sale.
function ChestShow.IsForSale(show: TShow): boolean
	return show.Phase == "Hover"
end

-- Whether it is done (dived home or never came up).
function ChestShow.IsGone(show: TShow): boolean
	return show.Phase == "Gone"
end

-- Whether it is away from its hole or on its way (the stall waits for it before packing up).
function ChestShow.IsBusy(show: TShow): boolean
	local at = show.Phase
	return at ~= "Down" and at ~= "Hover" and at ~= "Gone"
end

-- The flat way it should hang out from its buyer now: where they look, else where their body faces.
local function wantedWay(show: TShow, context: TContext): Vector3?
	local buyer = show.Buyer
	if not buyer then return nil end
	local way = context.WayOf(buyer)
	if way then return way end
	local root = context.RootOf(buyer)
	return if root then StallCore.FlatWay(root.CFrame.LookVector) else nil
end

-- Bought by `buyer` at `clock`: off it goes.
function ChestShow.Buy(show: TShow, buyer: Player, clock: number, context: TContext)
	if show.Phase ~= "Hover" and show.Phase ~= "Rise" then return end
	show.Buyer, show.BoughtAt = buyer, clock
	show.IsHome = false
	show.Knocks, show.IsPopped, show.Spat = 0, false, 0
	show.Rides = {}
	show.Owed = 0
	show.Way = wantedWay(show, context) or show.Way
	phase(show, "Take", clock)
	play(show, "Take", clock, 0.12)
end

-- The stall packs up: down its pit at once if it is home.
function ChestShow.Leave(show: TShow, clock: number)
	if show.Phase == "Hover" or show.Phase == "Rise" then
		phase(show, "Dive", clock)
		play(show, "Dive", clock)
	elseif show.Phase == "Down" then
		phase(show, "Gone", clock)
	end
end

-- Where its mouth is now (its goods come out there, its Gold and Gems too).
function ChestShow.MouthOf(show: TShow): Vector3
	return show.Frame.Position + UP * StallCore.Chest.MOUTH
end

-- Whether it is over `buyer` giving them its goods now.
function ChestShow.IsGiving(show: TShow, buyer: Player): boolean
	local at = show.Phase
	return show.Buyer == buyer and (at == "Open" or at == "Spit" or at == "Close")
end

-- A good of `buyer`'s that came out at `from` (nil: its mouth) riding this chest, at the next place round it; nil when
-- it is not giving them its goods now, or `from` is not its mouth. The middle place's light stands on the open box,
-- the others' reach the floor.
function ChestShow.Ride(show: TShow, buyer: Player, from: Vector3?): relicShow.TRide?
	if not ChestShow.IsGiving(show, buyer) then return nil end
	if from and (ChestShow.MouthOf(show) - from).Magnitude > Tune.CLAIM then return nil end
	local slots = Tune.SLOTS
	local slot = slots[#show.Rides % #slots + 1]
	local base = if slot.X == 0
		then function(): Vector3?
			return show.Frame * Vector3.new(slot.X, Tune.BOX_TOP, slot.Z)
		end
		else function(): Vector3?
			local under = show.Frame * slot
			local floor = show.Floor or (show.Frame.Position.Y - StallCore.Chest.HOVER - 3)
			return Vector3.new(under.X, floor, under.Z)
		end
	local ride: relicShow.TRide = {
		Frame = function(): CFrame?
			return if show.Phase == "Gone" then nil else show.Frame
		end,
		Mouth = UP * StallCore.Chest.MOUTH,
		Slot = slot,
		Base = base,
		IsTaken = false,
	}
	table.insert(show.Rides, ride)
	return ride
end

-- Whether every good riding it has been taken.
local function areRidesTaken(show: TShow): boolean
	for _, ride in show.Rides do
		if not ride.IsTaken then return false end
	end
	return true
end

-- Where it hangs before `buyer` now, out along its eased way (its home if they are gone).
local function hangOf(show: TShow, context: TContext): CFrame
	local buyer = show.Buyer
	local root = if buyer then context.RootOf(buyer) else nil
	return if root then StallCore.ChestHang(root.Position, show.Way) else home(show)
end

-- Its way round its buyer eased toward where they look, and the floor under them, over `dt`.
local function followBuyer(show: TShow, context: TContext, dt: number)
	local buyer = show.Buyer
	local root = if buyer then context.RootOf(buyer) else nil
	if root then show.Floor = root.Position.Y - 1.5 * root.Size.Y end
	local want = wantedWay(show, context)
	if not want then return end
	local yaw = yawOf(show.Way)
	show.Way = wayAt(yaw + wrapped(yawOf(want) - yaw) * (1 - math.exp(-Tune.TURN * dt)))
end

-- Its flight from From to To at `u` (0 to 1): along an arc, turning from how it stood (FlyYaw) to where it flies over
-- the first FLY_TURN of it.
local function flightFrame(show: TShow, u: number): CFrame
	local eased = smoothstep(u)
	local from, to = show.From.Position, show.To.Position
	local at = from:Lerp(to, eased) + UP * (Tune.ARC * 4 * eased * (1 - eased))
	local way = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local heading = if way.Magnitude < 0.1 then show.FlyYaw else yawOf(way)
	local yaw = show.FlyYaw + wrapped(heading - show.FlyYaw) * smoothstep(u / Tune.FLY_TURN)
	return CFrame.new(at) * CFrame.Angles(0, yaw, 0)
end

-- Its effects on its clip's events.
local function onEvent(show: TShow, context: TContext, event: string, clock: number)
	local body = show.Chest.Body
	local feet = show.Frame.Position
	-- Every stroke of its wings sheds cinders off their fire stones.
	local stones = show.Stones
	if #stones == 2 and string.match(event, "^Flap%d+$") then
		chestHoleFx.Shed(stones[1].WorldPosition, stones[2].WorldPosition)
		return
	end
	if event == "Snap" then
		chestHoleFx.Slam(mouthAt(show))
		flare(show, Tune.SLAM_FLARE, clock)
	end
	if show.Phase == "Rise" then
		if event == "Launch" then
			upgradePodFx.Lift(feet)
			Pieces.WhooshHole(context.Pieces)
		elseif event == "Burst" then
			local fx = show.Fx
			if fx then chestFx.Tease(fx) end
			meteorFx.Sparkle(mouthAt(show), 10)
		elseif event == "Roar" then
			punch(context, body.Position, 3, 0.45)
			chestHoleFx.Breath(mouthAt(show), body.CFrame.UpVector, Tune.ROAR_FIRE, Tune.ROAR_TALL)
			flare(show, Tune.FLARE, clock)
		elseif event == "Snap" then
			upgradePodFx.Shock(body.Position, -UP)
		end
		return
	end
	if event == "Peek" then
		local fx = show.Fx
		if fx then chestFx.Tease(fx) end
		return
	end
	if show.Phase == "Open" then
		local knock = string.match(event, "^Knock(%d+)$")
		if knock then
			show.Knocks = tonumber(knock) or show.Knocks
		elseif event == "Tease" then
			local fx = show.Fx
			if fx then chestFx.Tease(fx) end
		elseif event == "Pop" and not show.IsPopped then
			show.IsPopped = true
			local fx = show.Fx
			if fx then chestFx.Pop(fx, clock) end
			context.Pay(show, mouthAt(show))
			chestHoleFx.Breath(mouthAt(show), body.CFrame.UpVector, Tune.POP_FIRE, Tune.POP_TALL)
			flare(show, Tune.FLARE, clock)
			if show.Buyer == context.LocalPlayer then fovPunch.Punch(5, 0.55) end
		end
		return
	end
	if event == "Spit" then
		meteorFx.Sparkle(mouthAt(show), 8)
		chestHoleFx.Breath(mouthAt(show), body.CFrame.UpVector, Tune.SPIT_FIRE, Tune.SPIT_TALL)
	elseif event == "Flare" then
		upgradePodFx.Shock(body.Position, show.Frame.LookVector)
	elseif event == "Tuck" then
		upgradePodFx.Lift(feet)
		Pieces.WhooshHole(context.Pieces)
	end
end

-- Its ember's light at `clock`: breathing while it is up, flared and dying back, out down its hole.
local function stepGlow(show: TShow, clock: number)
	local isUp = show.Phase ~= "Down" and show.Phase ~= "Gone"
	local breath = Tune.GLOW + Tune.GLOW_BREATH * math.sin(clock * 2 * math.pi * Tune.GLOW_HZ)
	local fade = math.max(0, 1 - (clock - show.FlareAt) / Tune.FLARE_SECONDS)
	local value = if isUp then math.max(breath, show.Flare * fade * fade) else 0
	value = math.round(value * 50) / 50
	if value == show.GlowWritten then return end
	-- its lock smoulders while it is up (its light is 0 only down its hole)
	local isLit = value > 0
	if isLit ~= (show.GlowWritten > 0) then show.Smoulder.Enabled = isLit end
	show.GlowWritten = value
	show.Chest.Light.Brightness = value
end

-- Seconds into its show since it was bought.
local function sinceBought(show: TShow, clock: number): number
	return clock - show.BoughtAt
end

-- One frame at `clock`.
function ChestShow.Step(show: TShow, context: TContext, clock: number, dt: number)
	local chest = show.Chest
	local times = StallCore.Chest
	local at = show.Phase

	-- Its next clip, where the last one has run out or its time has come.
	if at == "Rise" and show.Clip == "Rise" and clock - show.ClipAt >= CLIPS.Rise.Seconds then
		phase(show, "Hover", clock)
		play(show, "Hover", clock, 0)
	elseif at == "Hover" then
		if show.Clip == "Peek" and clock - show.ClipAt >= CLIPS.Peek.Seconds then play(show, "Hover", clock, 0) end
		local isNear = (context.Camera - chest.Frame.Position).Magnitude < Tune.PEEK_NEAR
		if show.Clip == "Hover" and clock >= show.NextPeekAt then
			show.NextPeekAt = clock + random:NextNumber(Tune.PEEK_EVERY.Min, Tune.PEEK_EVERY.Max)
			if isNear then play(show, "Peek", clock) end
		end
	elseif at == "Take" and clock - show.ClipAt >= times.GO then
		-- Off on its way: from where it stands to its buyer (or home), turning from where it faces.
		show.From = show.Frame
		show.FlyYaw = yawOf(show.Frame.LookVector)
		show.To = if show.IsHome then home(show) else hangOf(show, context)
		phase(show, "Fly", clock)
	elseif at == "Fly" then
		if show.Clip == "Take" and clock - show.ClipAt >= CLIPS.Take.Seconds then play(show, "Fly", clock) end
		if not show.IsHome then show.To = hangOf(show, context) end
		if clock - show.PhaseAt >= times.FLY then
			phase(show, "Brake", clock)
			play(show, "Brake", clock)
			show.BrakeFrom = show.Frame.Rotation
		end
	elseif at == "Brake" and clock - show.PhaseAt >= times.BRAKE then
		if show.IsHome then
			phase(show, "Dive", clock)
			play(show, "Dive", clock)
		else
			phase(show, "Open", clock)
			play(show, "Open", clock)
			-- Its effects come out of its mouth, its pop's dust round where it hangs.
			show.Fx = chestFx.New(Tune.GRADE, chest.Body, Tune.MOUTH, show.Frame.Position - UP * 3)
		end
	elseif at == "Open" or at == "Spit" then
		-- Each good spat as the server hands it over.
		local nextAt = StallCore.ChestGoodAt(show.Spat + 1) - times.SPIT
		if show.Spat < times.GOODS and sinceBought(show, clock) >= nextAt then
			show.Spat += 1
			phase(show, "Spit", clock)
			play(show, "Spit", clock, 0.1)
		else
			local playing = show.Clip
			local clip = if playing then CLIPS[playing] else nil
			if (playing == "Open" or playing == "Spit") and clip and clock - show.ClipAt >= clip.Seconds then
				play(show, "OpenHover", clock)
			end
		end
		local lastAt = StallCore.ChestGoodAt(times.GOODS) - times.SPIT + CLIPS.Spit.Seconds + Tune.SHUT_AFTER
		local since = sinceBought(show, clock)
		local isDone = since >= lastAt and (areRidesTaken(show) or since >= lastAt + Tune.WAIT_MOST)
		if show.Spat >= times.GOODS and isDone then
			phase(show, "Close", clock)
			play(show, "Close", clock)
			local fx = show.Fx
			if fx then chestFx.Sink(fx) end
		end
	elseif at == "Close" and clock - show.ClipAt >= CLIPS.Close.Seconds then
		-- Home again: the same backflip and flight.
		show.IsHome = true
		phase(show, "Take", clock)
		play(show, "Take", clock)
	elseif at == "Dive" and clock - show.ClipAt >= CLIPS.Dive.Seconds then
		phase(show, "Gone", clock)
		Pieces.CloseHole(context.Pieces, clock)
	end

	-- Its rattle: building to its hush as the clip knocks.
	local fx = show.Fx
	if fx then
		if show.Phase == "Open" and not show.IsPopped then
			local into = clock - show.ClipAt
			local build = math.clamp(into / Tune.HUSH, 0, 1)
			chestFx.Rattle(fx, build, if into < Tune.HUSH then show.Knocks else -1, times.POP - into, dt)
		end
		chestFx.Step(fx, clock, dt)
	end

	-- Where its Heart stands: round its buyer where they look while it is theirs.
	local isAway = show.Phase ~= "Down" and show.Phase ~= "Gone" and not (show.Phase == "Take" and not show.IsHome)
	if isAway and show.Buyer then followBuyer(show, context, dt) end
	local frame = show.Frame
	if show.Phase == "Fly" then
		frame = flightFrame(show, math.clamp((clock - show.PhaseAt) / times.FLY, 0, 1))
	elseif show.Phase == "Brake" then
		-- Turned from its way to face its buyer (or its home's way) as it rears, from how it stood as it began.
		local to = if show.IsHome then home(show) else hangOf(show, context)
		local u = math.clamp((clock - show.PhaseAt) / times.BRAKE, 0, 1)
		frame = CFrame.new(to.Position) * show.BrakeFrom:Lerp(to.Rotation, 1 - (1 - u) ^ 3)
	elseif show.Phase == "Open" or show.Phase == "Spit" or show.Phase == "Close" then
		local to = hangOf(show, context)
		frame = frame:Lerp(to, 1 - math.exp(-Tune.FOLLOW * dt))
	elseif show.Phase == "Take" and show.IsHome then
		-- Over its buyer still as it flips off.
		frame = frame:Lerp(hangOf(show, context), 1 - math.exp(-Tune.FOLLOW * dt))
	elseif show.Phase ~= "Take" then
		frame = home(show)
	end
	show.Frame = frame
	-- Banked into its turn (drawn only: its goods ride it level).
	local yaw = yawOf(frame.LookVector)
	local turning = if dt > 0 then wrapped(yaw - show.LastYaw) / dt else 0
	show.LastYaw = yaw
	local bank = math.clamp(turning * Tune.BANK, -Tune.BANK_MOST, Tune.BANK_MOST)
	show.Bank += (bank - show.Bank) * (1 - math.exp(-Tune.BANK_EASE * dt))
	local rig = chest.Rig
	if rig then
		local isDown = show.Phase == "Down" or show.Phase == "Gone"
		Rig.Place(rig, if isDown then home(show) - UP * 40 else frame * CFrame.Angles(0, 0, show.Bank))
		Rig.Step(rig, clock)
	end

	-- Its clip's events, on its own clock.
	local name = show.Clip
	local clip = if name then CLIPS[name] else nil
	if clip then
		local into = clock - show.ClipAt
		Rig.Passed(clip, show.ClipLast, into, function(event: string)
			onEvent(show, context, event, clock)
		end, nil)
		Cues.Passed(show.Cues, "Chest", name :: string, show.ClipLast, into, chest.Body.Position, show.Spat)
		show.ClipLast = into
	end
	stepGlow(show, clock)
end

return ChestShow
