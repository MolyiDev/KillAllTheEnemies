-- One R6 body as the pose drives it: its joints, their rest C0s, and the pose's running state.
local Glide = require(script.Parent.Glide)
local Stampede = require(script.Parent.Stampede)
local gunGrips = require(script.Parent.Parent.Parent.Utils.gunGrips)

-- A hold's third-person stance (Tune.HOLDS).
export type THold = {
	Grip: Vector3,
	Blade: number,
	Drop: Vector2,
	-- Radians the gun's tip is carried up off the aim (the Shark Launcher's: it points the way its shark leaves).
	Tilt: number?,
	-- Radians the head is leaned toward the left shoulder, away from a gun carried against it (a shoulder launcher's
	-- gunner's lean).
	HeadRoll: number?,
}

-- An arm's shoulder as the hold aims it (Aim.Shoulder).
export type TShoulder = {
	C0: CFrame,
	C1Inverse: CFrame,
	Hand: Vector3,
	Length: number,
}

-- What a seated body is drawn with this frame (BodyPoseController.AddSeat, a broom's rideFx.SeatPose): the frame it is
-- carried in (in the root's space), its chest's lean (+ back), its head's nod (+ up) and turn (+ to its left), each
-- thigh's lift on top of the seat's (1 the right, 2 the left), and how far its empty hands are on the stick (0 to 1),
-- where (the world's) and the stick's up. A wide mount lays each leg itself (Legs, 1 the right, 2 the left): where it goes
-- from where it hangs, in the frame it is carried in and its legs' turn, in place of the broom's thighs.
export type TSeatPose = {
	Frame: CFrame,
	Chest: number,
	Nod: number,
	Look: number,
	Kicks: { number },
	Hands: number,
	Legs: { CFrame }?,
	RightHand: Vector3,
	LeftHand: Vector3,
	HandUp: Vector3,
	-- Where each empty arm goes instead (1 the right, 2 the left, in the torso's space), for a ride that lays them whole.
	Arms: { CFrame }?,
	-- The ride's name in first person's own view of it (ownRide).
	Ride: string?,
}

-- A scene's acting over a body's hold (BodyPoseController.Act): its left arm off the gun, turned `Turn` about its
-- shoulder in the torso's frame, `Share` of the way there (0 to 1, eased toward `Want`); and what its head turns to.
export type TAct = { Turn: CFrame, Share: number, Want: CFrame?, Look: Vector3? }

-- What a drink has its drinker do this frame (BodyPoseController.DrinkOf): the head's and the chest's lean (radians, + back),
-- the head's turn (+ to the left), where the left palm is (the torso's space, at an avatar's own size) and how much of that
-- arm is the drink's (0 to 1).
export type TDrink = { Head: number, Turn: number, Chest: number, Palm: Vector3, Share: number }

-- A swing that is a stance: the hips slid across (studs, + right), each leg part's frame from the holder's feet (right, left; -Z
-- ahead; only while they stand still), the head's own turn against the chest.
-- `Stance`: how much of its twist is only how the thing is held (radians): the legs do not turn with that.
-- `Nod`: the head tipped up by so much (radians) on the move, where `Head` no longer is: a guard that leans looks at the floor.
-- `IsLevel`: what it holds stands on the floor (the Lawn Mower, the Jackhammer): the walk's lean goes, or it is tipped into it.
export type TSwingMore = {
	Sway: number?,
	Legs: { CFrame }?,
	Head: CFrame?,
	IsLevel: boolean?,
	Stance: number?,
	Nod: number?,
}

export type TRig = {
	Model: Model,
	Humanoid: Humanoid,
	Torso: BasePart,
	Root: BasePart,
	Head: BasePart,
	Neck: Motor6D,
	RootJoint: Motor6D,
	Right: Motor6D,
	Left: Motor6D,
	RightShoulder: TShoulder,
	LeftShoulder: TShoulder,
	Hips: { Motor6D },
	-- Each joint's rest C0 as the body is now, and at an avatar's own size (Bases1: a body can grow, and the pose
	-- writes these joints every frame).
	Bases: { [Motor6D]: CFrame },
	Bases1: { [Motor6D]: CFrame },
	-- How many times an avatar's own size the body is (its root's, read each frame), the shoulders at an avatar's own
	-- size, and the pose's pivots at the body's: the feet, the hips and the chest.
	Scale: number,
	RightShoulder1: TShoulder,
	LeftShoulder1: TShoulder,
	FeetCFrame: CFrame,
	UnfeetCFrame: CFrame,
	HipCFrame: CFrame,
	UnhipCFrame: CFrame,
	PivotCFrame: CFrame,
	UnpivotCFrame: CFrame,
	-- The gun's handle this frame, or nil unarmed (looked up once a frame, in the PreRender pass).
	Handle: BasePart?,
	-- The held gun's grips and hold, measured once per Handle (GripsHandle), and how far it has come up (0 to 1).
	Grips: gunGrips.TGunGrips?,
	GripsHandle: BasePart?,
	-- The held Tool and the moving piece of it the left hand goes with (TGun.LeftHandOn), when it has one.
	Tool: Tool?,
	LeftHandOn: string?,
	-- The Tool's weld into the right hand, found once per gun.
	GripWeld: Weld?,
	Hold: THold?,
	-- The held gun is the Shark Launcher (its "Shark" hold): sharkAction is told it is held.
	IsShark: boolean,
	-- The held gun is the Frog Launcher (its "Frog" hold): frogAction is told it is held.
	IsFrog: boolean,
	-- The held gun is the Slime Blaster (its "Blob" spell): slimeBlasterAction is told it is held.
	IsBlaster: boolean,
	Raise: number,
	-- A gun drawn from where the arms hang (BodyPoseController.DrawFromHands): asked for the next gun, then the arms'
	-- Transforms it began from and when (os.clock), nil once it is up.
	HandDraw: boolean,
	DrawFrom: { Right: CFrame, Left: CFrame, At: number }?,
	-- Smoothed aim: pitch, yaw against the body, the torso's share of the yaw.
	Pitch: number,
	Yaw: number,
	Twist: number,
	-- Where the server last said this body looks (others only), world angles.
	WantedPitch: number,
	WantedYaw: number,
	Kick: number,
	KickVelocity: number,
	-- Lean springs (+ pitch tips forward, + roll tips right) and what drives them.
	LeanPitch: number,
	LeanPitchVelocity: number,
	LeanRoll: number,
	LeanRollVelocity: number,
	LastVelocity: Vector3,
	Accel: Vector3,
	WasAirborne: boolean,
	-- The fastest fall of this airborne stretch: the landing frame's velocity is already stopped.
	FallSpeed: number,
	-- The hips' turn off the facing (+ toward the right), and whether the walk is a backpedal.
	LegYaw: number,
	IsBackpedalling: boolean,
	-- A roar the body plays (roarPose): os.clock it began and its breath's seconds; this frame's chest and head
	-- (radians: chest back, head up, head turn, head roll), 0 when none.
	RoarAt: number,
	RoarSeconds: number,
	RoarChest: number,
	RoarRear: number,
	RoarYaw: number,
	RoarRoll: number,
	-- A swing its held tool's own code adds this frame (BodyPoseController.AddSwing): the torso's twist (+ to the left)
	-- and the chest's lean (+ back), both radians, and how far the torso sinks over the legs (studs).
	SwingTwist: number,
	-- The whole body turned over its feet (radians, + left), legs and head with it.
	SwingSpin: number,
	-- What a fighter's stance adds (a boxer's: the Boxing Gloves), nil for the rest.
	SwingMore: TSwingMore?,
	SwingChest: number,
	SwingDrop: number,
	-- And for a plain melee weapon: the chest tilted onto its left side (radians), the whole body stepped ahead (studs) with
	-- its right leg this much ahead and the left as much behind (radians), felt only by a body that stands.
	SwingTilt: number,
	SwingLunge: number,
	SwingStride: number,
	-- How still it stands (0 walking to 1).
	SwingStill: number,
	-- What its worn pieces have the head do this frame (BodyPoseController.HeadOf): a point it turns toward (nil: none)
	-- and how much (0 to 1), and a nod (radians, + up), all on top of the aim.
	HeadPoint: Vector3?,
	HeadWeight: number,
	HeadNod: number,
	-- What it is drinking (nil: nothing).
	Drink: TDrink?,
	-- How much of the whole body is acted by something else (BodyPoseController.ActedOf), 0 to 1.
	Acted: number,
	-- A stance something has the whole body take (BodyPoseController.Stance: a charge's head-down lean): the chest's
	-- lean (+ back), the torso's drop (studs, at an avatar's own size) and the head's nod (+ up), each sprung toward
	-- what was asked (Want), on top of everything else.
	StanceChest: number,
	StanceChestVelocity: number,
	StanceDrop: number,
	StanceDropVelocity: number,
	StanceNod: number,
	StanceNodVelocity: number,
	-- What a scene has it act over its hold (BodyPoseController.Act), made the first time one is asked for.
	Act: TAct?,
	-- The body looks the way it goes, not where it aims (BodyPoseController.Ahead).
	IsAhead: boolean,
	-- Its clips carry its torso far from a root that stays (BodyPoseController.Adopt's isTravelling).
	IsTravelling: boolean,
	WantChest: number,
	WantDrop: number,
	WantNod: number,
	-- How far the legs are seated astride (BodyPoseController.Seat: a broom ridden), 0 to 1, eased toward Want; the
	-- walk clip is taken off the legs by as much.
	Seat: number,
	WantSeat: number,
	-- The frame the seated body is carried in (BodyPoseController.AddSeat: a broom's hover), in the root's space, and the
	-- rest of what its seat has it do this frame (nil: no seat).
	SeatFrame: CFrame,
	SeatPose: TSeatPose?,
	-- The local player's own legs as their first person moves them on a ride (ownRide.Legs, at the body's size): in the root's
	-- space, nil for not at all, and how far each is swung out about its hip (radians).
	OwnLegs: CFrame?,
	OwnSpread: number?,
	-- Its glide (BodyPoseController.Glide: a Lich's, a Gargoyle's on wings), made the first time one is asked for (again
	-- for the other kind), and whether it holds a Tool this frame (empty hands' arms are the glide's or the
	-- stampede's).
	Glide: Glide.TGlide?,
	HasTool: boolean,
	-- Its stampede (BodyPoseController.Stampede), made the first time one is asked for; where its torso's twist, drop and
	-- chest put it off the lean, and the legs' turn, as Motion.Pose last wrote them (the stampede is laid under both);
	-- what is left of the clip's own torso; how the stampede turned the torso this frame, and the torso's frame with it,
	-- for the hold (nil: the part's own).
	Stampede: Stampede.TStampede?,
	ChestFrame: CFrame,
	LegTurn: number,
	ClipTorso: CFrame,
	StampedeTurn: CFrame,
	TorsoNow: CFrame?,
	-- Pancaked (BodyPoseController.Flatten: the Crusher's plate): how flat it lies, 0 to 1, and until when (os.clock)
	-- it is held flat before it pops back up.
	Flat: number,
	FlatUntil: number,
}

return nil
