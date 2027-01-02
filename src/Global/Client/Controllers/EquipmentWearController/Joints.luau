-- The pieces that move on a body (a piece's handles with a Pivot: the Rex Legs' tail bones, the Rex Skull's lower jaw,
-- and the class marks' own: the bull's tail, the Gargoyle's tail, the crown, the wings, the spitter shoulders, the
-- Dragon's wings, tail and chest, the Slime Hat, each its module's):
-- each bone and the jaw a spring toward where the body's motion puts it. The tail sways slowly standing and with the
-- gait walking, keeps its heading a moment as the body turns, lifts as it falls and is slammed down by a landing; a
-- trick (EquipmentTricksController, through EquipmentWearController.Jolt) whips it, lashes it or opens the jaw (the
-- roar's on roarPose's timeline, the body's own). Every angle shown stays inside what make_rex.py's check_joints held
-- the models to (its JOINT_LIMITS), eased into near them rather than stopped dead, so nothing moves into the body or
-- another piece and nothing hits a wall.
local equipmentPieces = require(script.Parent.Parent.Parent.Utils.equipmentPieces)
local roarPose = require(script.Parent.Parent.Parent.Utils.roarPose)
local springStep = require(script.Parent.Parent.Parent.Utils.springStep)
local Antennas = require(script.Parent.Antennas)
local Brood = require(script.Parent.Brood)
local BullTail = require(script.Parent.BullTail)
local Crown = require(script.Parent.Crown)
local CrystalHeart = require(script.Parent.CrystalHeart)
local DragonChest = require(script.Parent.DragonChest)
local DragonHoard = require(script.Parent.DragonHoard)
local DragonTail = require(script.Parent.DragonTail)
local DragonWings = require(script.Parent.DragonWings)
local EggSac = require(script.Parent.EggSac)
local GargoyleTail = require(script.Parent.GargoyleTail)
local MiniGoober = require(script.Parent.MiniGoober)
local Phylactery = require(script.Parent.Phylactery)
local SlimeHat = require(script.Parent.SlimeHat)
local Spitters = require(script.Parent.Spitters)
local Trophies = require(script.Parent.Trophies)
local WarHorn = require(script.Parent.WarHorn)
local Wings = require(script.Parent.Wings)

local Tune = table.freeze({
	-- The models' limits (make_rex.py JOINT_LIMITS), radians: each tail bone on the one before it, and the jaw open.
	TAIL_YAW = math.rad(10),
	TAIL_LIFT = math.rad(10),
	TAIL_DROOP = math.rad(8),
	JAW_OPEN = math.rad(30),
	-- The sway: each bone's reach either way (radians), the root's, growing by TAIL_GROW a bone toward the tip, each
	-- bone this far behind the one before (radians of the sway), standing and at full walk.
	SWAY_IDLE = math.rad(2.6),
	SWAY_WALK = math.rad(4.2),
	TAIL_GROW = 0.25,
	SWAY_LAG = 0.55,
	-- Swings a second standing, and more for every stud a second walked (the gait).
	SWAY_HZ = 0.27,
	SWAY_HZ_PER_SPEED = 1 / 14,
	-- Walking this fast (studs a second) is full walk; the share is eased in this fast.
	WALK_SPEED = 16,
	WALK_EASE = 4,
	-- Standing it breathes up and down this much; walking it is held this far up.
	BREATHE = math.rad(1),
	WALK_LIFT = math.rad(4),
	-- The body going up (studs a second) drags it down, coming down floats it up: this much a bone at AIR_SPEED.
	AIR = math.rad(3.5),
	AIR_SPEED = 35,
	-- Each bone's spring (radians a second, the root's and the tip's) and damping ratio: under 1, so it overshoots once
	-- and wags back (0.32 wobbled and read rough).
	SPRING_ROOT = 12,
	SPRING_TIP = 7,
	DAMPING = 0.5,
	-- A bone's spring may run this many times its limit past it: what is shown eases toward the limit (soft) instead.
	OVERRUN = 2.5,
	-- A turn of the body is taken back off each bone by this share (the root's, growing toward the tip): it keeps its
	-- heading and wags after.
	INERTIA_ROOT = 0.2,
	INERTIA_TIP = 0.45,
	-- Coming down faster than LAND_SPEED and stopping is a landing: each bone is slammed down this hard (radians a
	-- second per stud a second of the fall).
	LAND_SPEED = 10,
	LAND_SLAM = 0.07,
	-- The jaw: a breath standing (radians open, swings a second); it follows where its curves put it on a stiff,
	-- nearly damped spring (smoothing their corners), and a shut bounces this share of its speed off the upper teeth.
	JAW_BREATHE = math.rad(1.2),
	JAW_BREATHE_HZ = 0.22,
	JAW_FOLLOW = 32,
	JAW_DAMPING = 0.8,
	JAW_BOUNCE = 0.3,
	-- A chomp: the jaw open this far over CHOMP_OPEN seconds and shut over CHOMP_SHUT (a stomp's, the shield bursting,
	-- the shield growing).
	CHOMP = table.freeze({ Stomp = math.rad(10), ShieldBurst = math.rad(7), ShieldGrown = math.rad(4) }),
	CHOMP_OPEN = 0.08,
	CHOMP_SHUT = 0.14,
	-- The tricks on the tail (radians a second unless said): a stomp's slam down; the roar raising it and lashing it
	-- (radians, swings a second: well under the bones' own, or the two beat into a jerky lash), eased in and out over
	-- ROAR_EASE seconds; the shield bursting (a flinch up and aside) and growing (a flick).
	STOMP_SLAM = 3,
	ROAR_LIFT = math.rad(5),
	ROAR_LASH = math.rad(4),
	ROAR_LASH_HZ = 1.5,
	ROAR_EASE = 0.35,
	BURST_FLINCH = 2.5,
	BURST_ASIDE = 3.5,
	GROW_FLICK = 1.4,
	-- Longer than this between two frames is taken as this (a hitch never flings the tail).
	MAX_DT = 1 / 20,
})

-- How far past its limits a tail bone's spring may run (Tune.OVERRUN), each way.
local YAW_RUN = Tune.TAIL_YAW * Tune.OVERRUN
local LIFT_RUN = Tune.TAIL_LIFT * Tune.OVERRUN
local DROOP_RUN = Tune.TAIL_DROOP * Tune.OVERRUN

export type TJolt = "Stomp" | "Roar" | "ShieldBurst" | "ShieldGrown"

type TLink = {
	Piece: equipmentPieces.TPiece,
	-- Where it turns, in its spot's space, and that undone.
	Pivot: CFrame,
	Unpivot: CFrame,
	Yaw: number,
	YawVelocity: number,
	Pitch: number,
	PitchVelocity: number,
	-- Its share of the sway, its spring and its inertia.
	Weight: number,
	Spring: number,
	Inertia: number,
}

export type TRig = {
	Tail: { TLink },
	Jaw: TLink?,
	-- GOOBER's Head's antennas (Antennas), nil for none.
	Antennas: Antennas.TRig?,
	-- The Brood set's legs, abdomen and fangs (Brood), nil for none.
	Brood: Brood.TRig?,
	-- The Phylactery's float, lid, skull, fire and chain, and the Trophy Belt's skulls and ring; nil for none.
	Phylactery: Phylactery.TRig?,
	Trophies: Trophies.TRig?,
	-- The Mini GOOBER (MiniGoober), nil for none.
	Goober: MiniGoober.TRig?,
	-- The Crystal Heart's beat and the Egg Sac's eggs, nil for none.
	Heart: CrystalHeart.TRig?,
	Eggs: EggSac.TRig?,
	-- The War Horn (WarHorn), nil for none.
	Horn: WarHorn.TRig?,
	-- Dragon's Hoard (DragonHoard), nil for none.
	Hoard: DragonHoard.TRig?,
	-- The Minotaur's tail (BullTail), nil for none.
	Bull: BullTail.TRig?,
	-- The Gargoyle's tail (GargoyleTail), nil for none.
	Gargoyle: GargoyleTail.TRig?,
	-- The Lich's floating crown (Crown), nil for none.
	Crown: Crown.TRig?,
	-- The Gargoyle's wings (Wings), nil for none.
	Wings: Wings.TRig?,
	-- The Mandrake's spitter shoulders (Spitters), nil for none.
	Spitters: Spitters.TRig?,
	-- The Dragon's wings, tail and chest, and the Slime Hat; nil for none.
	DragonWings: DragonWings.TRig?,
	DragonTail: DragonTail.TRig?,
	DragonChest: DragonChest.TRig?,
	Slime: SlimeHat.TRig?,
	SwayPhase: number,
	BreathePhase: number,
	Walk: number,
	Heading: number?,
	FallSpeed: number,
	-- A roar: when it began and its breath's seconds (roarPose); a chomp: when, and how far.
	RoarFrom: number,
	RoarSeconds: number,
	ChompAt: number,
	Chomp: number,
	-- Which way the next flinch throws the tail.
	Aside: number,
	-- Not stepped yet: its first step puts every bone where its sway is, so it never swings in from rest.
	IsFresh: boolean,
}

local Joints = {}

-- The tail's bones are the accessories "Tail1" (the root) to "Tail<n>"; the lower jaw "Jaw" (make_rex.py's groups, as
-- the export names their meshes).
local TAIL_PREFIX = "Tail"
local JAW_NAME = "Jaw"

local function linkOf(piece: equipmentPieces.TPiece, pivot: Attachment): TLink
	local at = piece.Attachment.CFrame:Inverse() * pivot.CFrame
	local spot = CFrame.new(at.Position)
	return {
		Piece = piece,
		Pivot = spot,
		Unpivot = spot:Inverse(),
		Yaw = 0,
		YawVelocity = 0,
		Pitch = 0,
		PitchVelocity = 0,
		Weight = 1,
		Spring = Tune.SPRING_ROOT,
		Inertia = Tune.INERTIA_ROOT,
	}
end

-- The moving parts among `parts` (one piece's), or nil when it has none.
function Joints.Rig(parts: { equipmentPieces.TPiece }): TRig?
	-- The bull's, the Gargoyle's and the Dragon's tails name their pieces Tail1 to Tail<n> too: each is its own.
	local bull = BullTail.Rig(parts)
	local gargoyle = GargoyleTail.Rig(parts)
	local dragonTail = DragonTail.Rig(parts)
	local tail: { [number]: TLink } = {}
	local count = 0
	local jaw: TLink? = nil
	for _, piece in parts do
		local pivot = piece.Pivot
		if not pivot then continue end
		local name = piece.Accessory.Name
		if name == JAW_NAME then
			jaw = linkOf(piece, pivot)
			continue
		end
		local index = if not bull
				and not gargoyle
				and not dragonTail
				and string.sub(name, 1, #TAIL_PREFIX) == TAIL_PREFIX
			then tonumber(string.sub(name, #TAIL_PREFIX + 1))
			else nil
		if not index then continue end
		tail[index] = linkOf(piece, pivot)
		count = math.max(count, index)
	end
	local antennas = Antennas.Rig(parts)
	local brood = Brood.Rig(parts)
	local phylactery = Phylactery.Rig(parts)
	local trophies = Trophies.Rig(parts)
	local goober = MiniGoober.Rig(parts)
	local heart = CrystalHeart.Rig(parts)
	local eggs = EggSac.Rig(parts)
	local horn = WarHorn.Rig(parts)
	local hoard = DragonHoard.Rig(parts)
	local crown = Crown.Rig(parts)
	-- The Dragon's sides and fingers are called as the Gargoyle's.
	local dragonWings = DragonWings.Rig(parts)
	local wings = if dragonWings then nil else Wings.Rig(parts)
	local spitters = Spitters.Rig(parts)
	local dragonChest = DragonChest.Rig(parts)
	local slime = SlimeHat.Rig(parts)
	if
		count == 0
		and not jaw
		and not antennas
		and not brood
		and not phylactery
		and not trophies
		and not goober
		and not heart
		and not eggs
		and not horn
		and not hoard
		and not bull
		and not gargoyle
		and not crown
		and not wings
		and not spitters
		and not dragonWings
		and not dragonTail
		and not dragonChest
		and not slime
	then
		return nil
	end

	local chain = table.create(count)
	for index = 1, count do
		local link = tail[index]
		-- A bone missing from the model breaks the chain there.
		if not link then break end
		local share = if count > 1 then (index - 1) / (count - 1) else 0
		link.Weight = 1 + Tune.TAIL_GROW * (index - 1)
		link.Spring = Tune.SPRING_ROOT + (Tune.SPRING_TIP - Tune.SPRING_ROOT) * share
		link.Inertia = Tune.INERTIA_ROOT + (Tune.INERTIA_TIP - Tune.INERTIA_ROOT) * share
		chain[index] = link
	end

	return {
		Tail = chain,
		Jaw = jaw,
		Antennas = antennas,
		Brood = brood,
		Phylactery = phylactery,
		Trophies = trophies,
		Goober = goober,
		Heart = heart,
		Eggs = eggs,
		Horn = horn,
		Hoard = hoard,
		Bull = bull,
		Gargoyle = gargoyle,
		Crown = crown,
		Wings = wings,
		Spitters = spitters,
		DragonWings = dragonWings,
		DragonTail = dragonTail,
		DragonChest = dragonChest,
		Slime = slime,
		SwayPhase = math.random() * math.pi * 2,
		BreathePhase = math.random() * math.pi * 2,
		Walk = 0,
		Heading = nil,
		FallSpeed = 0,
		RoarFrom = -math.huge,
		RoarSeconds = 0,
		ChompAt = -math.huge,
		Chomp = 0,
		Aside = 1,
		IsFresh = true,
	}
end

-- A trick's jolt: `seconds` how long a roar lasts.
function Joints.Jolt(rig: TRig, jolt: TJolt, now: number, seconds: number?)
	local bull = rig.Bull
	if bull then BullTail.Jolt(bull, jolt, now) end
	local gargoyle = rig.Gargoyle
	if gargoyle then GargoyleTail.Jolt(gargoyle, jolt, now, seconds) end
	local wings = rig.Wings
	if wings then Wings.Jolt(wings, jolt, now, seconds) end
	local dragonWings = rig.DragonWings
	if dragonWings then
		if jolt == "Roar" then
			DragonWings.Cue(dragonWings, "Open", now, seconds or 1)
		elseif jolt == "ShieldBurst" then
			DragonWings.Flinch(dragonWings, now, 1)
		end
	end
	local slime = rig.Slime
	if slime then SlimeHat.Mood(slime, if jolt == "Roar" then "Gulp" else "Squish", now) end
	if jolt == "Roar" then
		rig.RoarFrom = now
		rig.RoarSeconds = seconds or 1
		return
	end
	rig.ChompAt = now
	rig.Chomp = Tune.CHOMP[jolt]

	local aside = rig.Aside
	rig.Aside = -aside
	for _, link in rig.Tail do
		if jolt == "Stomp" then
			link.PitchVelocity += Tune.STOMP_SLAM * link.Weight
		elseif jolt == "ShieldBurst" then
			link.PitchVelocity -= Tune.BURST_FLINCH * link.Weight
			link.YawVelocity += Tune.BURST_ASIDE * aside * link.Weight
		elseif jolt == "ShieldGrown" then
			link.YawVelocity += Tune.GROW_FLICK * aside * link.Weight
		end
	end
end

-- Its wearer killed something whose chest was at `from`: the bull's tail lashes, the Gargoyle's cracks, the soul flies
-- into the crown, a spitter snaps at it.
function Joints.Lash(rig: TRig, now: number, from: Vector3?)
	local bull = rig.Bull
	if bull then BullTail.Lash(bull, now) end
	local gargoyle = rig.Gargoyle
	if gargoyle then GargoyleTail.Lash(gargoyle, now) end
	local crown = rig.Crown
	if crown and from then Crown.Soul(crown, from, now) end
	local wings = rig.Wings
	if wings then Wings.Lash(wings, now) end
	local spitters = rig.Spitters
	if spitters then Spitters.Lash(spitters, now, from) end
	local dragonTail = rig.DragonTail
	if dragonTail then DragonTail.Quiet(dragonTail, now) end
	local slime = rig.Slime
	if slime then SlimeHat.Lash(slime, now) end
end

-- Its wearer took a blow worth `share` of their health: the tails flinch, the crown is knocked aside.
function Joints.Flinch(rig: TRig, now: number, share: number)
	local bull = rig.Bull
	if bull then BullTail.Flinch(bull, now, share) end
	local gargoyle = rig.Gargoyle
	if gargoyle then GargoyleTail.Flinch(gargoyle, now, share) end
	local crown = rig.Crown
	if crown then Crown.Flinch(crown, share) end
	local wings = rig.Wings
	if wings then Wings.Flinch(wings, now, share) end
	local spitters = rig.Spitters
	if spitters then Spitters.Flinch(spitters, now, share) end
	local dragonWings = rig.DragonWings
	if dragonWings then DragonWings.Flinch(dragonWings, now, share) end
	local dragonTail = rig.DragonTail
	if dragonTail then DragonTail.Quiet(dragonTail, now) end
	local slime = rig.Slime
	if slime then SlimeHat.Flinch(slime, now, share) end
end

-- The piece is taken off or its body is gone: what rides its parts goes with it.
function Joints.Drop(rig: TRig)
	local crown = rig.Crown
	if crown then Crown.Drop(crown) end
	local gargoyle = rig.Gargoyle
	if gargoyle then GargoyleTail.Drop(gargoyle) end
	local wings = rig.Wings
	if wings then Wings.Drop(wings) end
	local spitters = rig.Spitters
	if spitters then Spitters.Drop(spitters) end
	local dragonChest = rig.DragonChest
	if dragonChest then DragonChest.Drop(dragonChest) end
	local slime = rig.Slime
	if slime then SlimeHat.Drop(slime) end
end

-- `angle` as shown: itself near rest, easing toward `high` above 0 or `-low` below it (both given as positive
-- angles) and never reaching them.
local function soft(angle: number, low: number, high: number): number
	if angle >= 0 then return high * math.tanh(angle / high) end
	return low * math.tanh(angle / low)
end

-- One step of a spring toward `target`, then held in [low, high] (a stop takes the speed into it).
local function spring(
	angle: number,
	velocity: number,
	target: number,
	omega: number,
	damping: number,
	low: number,
	high: number,
	dt: number
): (number, number)
	angle, velocity = springStep(angle, velocity, target, omega, damping, dt)
	if angle > high then
		angle = high
		if velocity > 0 then velocity = 0 end
	elseif angle < low then
		angle = low
		if velocity < 0 then velocity = 0 end
	end
	return angle, velocity
end

local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

local function stepTail(rig: TRig, dt: number, now: number, velocity: Vector3, speed: number, turned: number)
	local walk = rig.Walk
	rig.SwayPhase += 2 * math.pi * (Tune.SWAY_HZ + speed * Tune.SWAY_HZ_PER_SPEED) * dt
	local sway = Tune.SWAY_IDLE + (Tune.SWAY_WALK - Tune.SWAY_IDLE) * walk
	local breathe = Tune.BREATHE * (1 - walk) * math.sin(rig.SwayPhase * 0.5)
	local air = math.clamp(velocity.Y / Tune.AIR_SPEED, -1, 1) * Tune.AIR
	local roaring = now - rig.RoarFrom
	local roar = math.clamp(roaring / Tune.ROAR_EASE, 0, 1)
		* math.clamp((roarPose.Length(rig.RoarSeconds) - roaring) / Tune.ROAR_EASE, 0, 1)
	roar = roar * roar * (3 - 2 * roar)
	-- No roar yet is `roaring` infinite: its sine is NaN, and 0 times NaN is NaN.
	local lash = if roar > 0 then roar * Tune.ROAR_LASH * math.sin(roaring * Tune.ROAR_LASH_HZ * 2 * math.pi) else 0

	local landed = 0
	if rig.FallSpeed > Tune.LAND_SPEED and velocity.Y > -1 then landed = rig.FallSpeed * Tune.LAND_SLAM end
	rig.FallSpeed = math.max(-velocity.Y, 0)

	-- Each bone's angles are on the one before it, so the parent's turn carries it: one CFrame down the chain.
	local carried = CFrame.identity
	for index, link in rig.Tail do
		local behind = Tune.SWAY_LAG * (index - 1)
		local yawTarget = (sway * math.sin(rig.SwayPhase - behind) + lash) * link.Weight
		local pitchTarget = (breathe + air - Tune.WALK_LIFT * walk - Tune.ROAR_LIFT * roar) * link.Weight
		if rig.IsFresh then
			link.Yaw = yawTarget
			link.Pitch = pitchTarget
		end
		link.Yaw -= turned * link.Inertia
		link.PitchVelocity += landed * link.Weight
		link.Yaw, link.YawVelocity =
			spring(link.Yaw, link.YawVelocity, yawTarget, link.Spring, Tune.DAMPING, -YAW_RUN, YAW_RUN, dt)
		link.Pitch, link.PitchVelocity =
			spring(link.Pitch, link.PitchVelocity, pitchTarget, link.Spring, Tune.DAMPING, -LIFT_RUN, DROOP_RUN, dt)
		local yaw = soft(link.Yaw, Tune.TAIL_YAW, Tune.TAIL_YAW)
		local pitch = soft(link.Pitch, Tune.TAIL_LIFT, Tune.TAIL_DROOP)
		carried = carried * link.Pivot * CFrame.fromEulerAnglesYXZ(pitch, yaw, 0) * link.Unpivot
		equipmentPieces.Move(link.Piece, carried)
	end
end

-- A chomp's opening at `elapsed` into it: eased open, then shut faster into the teeth.
local function chomp(elapsed: number, size: number): number
	if elapsed < 0 then return 0 end
	if elapsed < Tune.CHOMP_OPEN then
		local u = elapsed / Tune.CHOMP_OPEN
		return size * u * u * (3 - 2 * u)
	end
	local u = (elapsed - Tune.CHOMP_OPEN) / Tune.CHOMP_SHUT
	if u >= 1 then return 0 end
	return size * (1 - u * u)
end

-- The jaw's Pitch is how far open (+ open); turned chin down as it is shown.
local function stepJaw(rig: TRig, jaw: TLink, dt: number, now: number)
	rig.BreathePhase += 2 * math.pi * Tune.JAW_BREATHE_HZ * dt
	local target = Tune.JAW_BREATHE * (0.5 - 0.5 * math.cos(rig.BreathePhase))
		+ roarPose.Jaw(now - rig.RoarFrom, rig.RoarSeconds)
		+ chomp(now - rig.ChompAt, rig.Chomp)
	local wasOpen = jaw.Pitch > 0
	jaw.Pitch, jaw.PitchVelocity = spring(
		jaw.Pitch,
		jaw.PitchVelocity,
		target,
		Tune.JAW_FOLLOW,
		Tune.JAW_DAMPING,
		-math.huge,
		Tune.JAW_OPEN * Tune.OVERRUN,
		dt
	)
	-- Shut on the upper teeth: it stops there, and a little of the speed bounces it open again (the clack).
	if jaw.Pitch < 0 then
		jaw.Pitch = 0
		if wasOpen and jaw.PitchVelocity < 0 then jaw.PitchVelocity = -jaw.PitchVelocity * Tune.JAW_BOUNCE end
	end
	local open = soft(jaw.Pitch, Tune.JAW_OPEN, Tune.JAW_OPEN)
	equipmentPieces.Move(jaw.Piece, jaw.Pivot * CFrame.fromEulerAnglesYXZ(-open, 0, 0) * jaw.Unpivot)
end

-- One frame of `rig` on a body whose root is `root`, flying on wings `beat` as far as `flying` (0 to 1; nil and 0 for a
-- body that does not: BodyPoseController.WingbeatOf).
function Joints.Step(rig: TRig, dt: number, now: number, root: BasePart, beat: Wings.TBeat?, flying: number?)
	dt = math.min(dt, Tune.MAX_DT)
	if dt <= 0 then return end
	local look = root.CFrame.LookVector
	local heading = math.atan2(-look.X, -look.Z)
	local turned = if rig.Heading then wrap(heading - rig.Heading) else 0
	rig.Heading = heading
	local velocity = root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local walkTarget = if math.abs(velocity.Y) > Tune.AIR_SPEED * 0.2 then 0 else math.min(speed / Tune.WALK_SPEED, 1)
	rig.Walk += (walkTarget - rig.Walk) * (1 - math.exp(-Tune.WALK_EASE * dt))

	if #rig.Tail > 0 then stepTail(rig, dt, now, velocity, speed, turned) end
	local jaw = rig.Jaw
	if jaw then stepJaw(rig, jaw, dt, now) end
	local antennas = rig.Antennas
	if antennas then Antennas.Step(antennas, dt, now, root, turned) end
	local brood = rig.Brood
	if brood then Brood.Step(brood, dt, now, root) end
	local phylactery = rig.Phylactery
	if phylactery then Phylactery.Step(phylactery, dt, now) end
	local trophies = rig.Trophies
	if trophies then Trophies.Step(trophies, dt, now, root) end
	local goober = rig.Goober
	if goober then MiniGoober.Step(goober, dt, now) end
	local heart = rig.Heart
	if heart then CrystalHeart.Step(heart, dt, now) end
	local eggs = rig.Eggs
	if eggs then EggSac.Step(eggs, dt, now) end
	local horn = rig.Horn
	if horn then WarHorn.Step(horn, root, dt, now) end
	local hoard = rig.Hoard
	if hoard then DragonHoard.Step(hoard, dt, now) end
	local bull = rig.Bull
	if bull then BullTail.Step(bull, dt, now, root) end
	local gargoyle = rig.Gargoyle
	if gargoyle then GargoyleTail.Step(gargoyle, dt, now, root, beat, flying or 0) end
	local crown = rig.Crown
	if crown then Crown.Step(crown, dt, now) end
	local wings = rig.Wings
	if wings then Wings.Step(wings, dt, now, root, beat, flying or 0) end
	local spitters = rig.Spitters
	if spitters then Spitters.Step(spitters, dt, now, root) end
	local dragonWings = rig.DragonWings
	if dragonWings then DragonWings.Step(dragonWings, dt, now, root, beat, flying or 0) end
	local dragonTail = rig.DragonTail
	if dragonTail then DragonTail.Step(dragonTail, dt, now, root, beat, flying or 0) end
	local dragonChest = rig.DragonChest
	if dragonChest then DragonChest.Step(dragonChest, dt, now, root) end
	local slime = rig.Slime
	if slime then SlimeHat.Step(slime, dt, now, root) end
	rig.IsFresh = false
end

return Joints
