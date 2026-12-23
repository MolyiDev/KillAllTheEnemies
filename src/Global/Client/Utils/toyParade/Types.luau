-- What the toy parade's parts share: how things are with the wearer (TState), one toy (TToy) and all of one wearer's
-- (TTroupe).
local Kit = require(script.Parent.Kit)
local Ring = require(script.Parent.Ring)
local Seats = require(script.Parent.Seats)

export type TState = {
	-- A wave or a boss is being fought; the wearer sits, rides or flies; is down or hidden (nothing is drawn).
	IsFight: boolean,
	IsCarried: boolean,
	IsAway: boolean,
	-- The torso and the head as drawn, and each toy's seat on them.
	Torso: CFrame,
	Head: CFrame,
	TorsoPart: BasePart,
	HeadPart: BasePart,
	Seats: Seats.TSeats,
	-- The floor under the wearer as the host last looked (nil: none in reach).
	FloorY: number?,
	-- The other wearers' feet near by.
	Others: { Vector3 },
}

export type TToy = {
	Index: number,
	Name: string,
	Color: Color3,
	Weight: number,
	-- The one that hops on the floor and the small one that rides, and which is shown, with its size.
	Big: BasePart,
	Pocket: BasePart,
	Part: BasePart,
	Size: Vector3,
	-- What it is doing: on the floor, in a flight, inside the T-Rex, on the body.
	Is: "Floor" | "Fly" | "In" | "On",
	-- Where it was last drawn.
	Drawn: CFrame,
	Spot: Kit.TSpot?,
	Cheer: Kit.TSpot?,
	-- A hop: its two ends with the floor's lean under each, how high it goes, how long it takes and the rest after it.
	-- At is the share of it done, or the seconds left to rest under 0; a flight's too.
	From: Vector3,
	To: Vector3,
	FromYaw: number,
	ToYaw: number,
	FromUp: Vector3,
	ToUp: Vector3,
	At: number,
	Air: number,
	Rest: number,
	High: number,
	Spin: number,
	-- Which side of the wearer a way past them is bowed to (0: not picked yet), and how far a flight is.
	Side: number,
	Bow: number,
	Rock: Kit.TSpring,
	Tip: Kit.TSpring,
	-- Jumps for joy done, and when the next may start (nil: not cheering).
	Cheers: number,
	CheerAt: number?,
	-- A flight: from where, and what it lands as.
	Leaves: CFrame,
	Land: "In" | "On" | "Floor",
	-- Riding: the seat it is on, that seat's place on its limb at the body's size, its pose on it as last written (nil:
	-- write it) and what that came to off the limb.
	Seat: Seats.TSeat?,
	Perch: CFrame,
	Posed: Vector3?,
	PosedSide: number,
	Held: CFrame,
	-- How it gives with the body, leans, swings and looks, each on a spring of its own.
	Give: Kit.TSpring,
	Lean: Kit.TSpring,
	Swing: Kit.TSpring,
	Look: Kit.TSpring,
	LookAt: number,
	Looks: number,
	-- Taken off, and gone in its puff.
	HasPopped: boolean,
}

export type TTroupe = {
	Folder: Instance,
	Toys: { TToy },
	Ring: Ring.TRing,
	Scale: number,
	IsLow: boolean,
	OwnerColor: Color3,
	-- What its sounds are heard from: the wearer's torso, since a toy changes its part in the air and a sound under a
	-- part taken out of the tree stops (nil: a copy a screen stands up, which is silent). Whether the next cheer and
	-- this one are heard (only the first after a fight: every few seconds it would wear out) and when the last running
	-- step was.
	Voice: BasePart?,
	IsCheerOwed: boolean,
	IsCheerHeard: boolean,
	StepAt: number,
	-- What carries the light and the cheer's flash on the floor, and where it was last put.
	Middle: BasePart,
	MiddleAt: Vector3?,
	Spot: Kit.TSpot?,
	Light: Kit.TLight?,
	-- The light's share, 0 to 1 (0 in the low form, which has none).
	Glow: number,
	-- Whether they are folded away on the body, whether nobody is on the floor or on the way to it, and whether they
	-- were put away with it.
	IsFolded: boolean,
	IsRiding: boolean,
	IsGone: boolean,
	HasRoom: boolean,
	-- Seconds to the next look for room.
	RoomIn: number,
	-- When the next toy may set off, and when the crouching T-Rex leaps (nil: not crouching).
	SendAt: number,
	LeapAt: number?,
	-- The wearer is off and the ring with them; they have gathered round where the wearer stopped.
	IsGoing: boolean,
	HasGathered: boolean,
	-- Seconds to the next cheer (under 0: cheering), and when the floor flashes at the end of one.
	CheerIn: number,
	IsCheering: boolean,
	FlashAt: number?,
	-- Seconds since they were taken off.
	ShedFor: number,
}

return nil
