-- Everything a dragon's controller remembers between two frames.
local Fire = require(script.Parent.Fire)
local Feet = require(script.Parent.Feet)
local Pose = require(script.Parent.Pose)
local Rest = require(script.Parent.Rest)

local CHANNELS = #Rest.NAMES

-- What one leg (or a wing's last finger) is being led round: how far (aside, down) on a spring, its elbow's own, and where its
-- points were a frame ago.
export type TLed = {
	IsOn: boolean,
	X: number,
	Y: number,
	XSpeed: number,
	YSpeed: number,
	IsWide: boolean,
	Wide: number,
	WideSpeed: number,
	Way: number?,
	Elbow: number?,
	-- Its points as the chest, the standing twin and each bone of the hips and tail see them, and whether there are any.
	Points: { number },
	HasPoints: boolean,
	Twin: { number },
	HasTwin: boolean,
	Rings: { { number } },
	HasRing: { boolean },
}

export type TState = {
	-- "ground", "off" (taking off), "air" or "land", and how long it has been.
	State: string,
	At: number,
	Time: number,
	-- Its place on the floor and its facing in the kit's space (the game's X, -Z and yaw), the floor's height there, the
	-- floor's slope the way it faces (radians) and what is asked of the height over it.
	X: number,
	Y: number,
	Face: number,
	Ground: number,
	Slope: number,
	-- The floor's rise from under its tail to its hips.
	TailSlope: number,
	Height: number,
	Pace: number,
	Turning: number,
	Goal: number,
	Want: number,
	-- How far it has still to turn, and how far aside the player looks (radians).
	Err: number,
	Off: number,
	-- What it felt of a wall: the pace it really made.
	Real: number,
	AskedX: number,
	AskedY: number,
	HasAsked: boolean,
	Feet: { Feet.TFoot },
	Phase: number,
	Drift: number,
	IsGoing: boolean,
	IsBig: boolean,
	IsComing: boolean,
	IsFreed: boolean,
	Bigness: number,
	Walk: number,
	Run: number,
	Turn: number,
	Lead: number,
	Hurry: number,
	Slow: number,
	Ease: number,
	Acc: number,
	Pivot: number,
	PaceFrom: number,
	-- How far into coming down it began to: a beat is not always caught at its start.
	CameAt: number,
	Beat: number,
	Hand: number,
	Steps: number,
	Fire: Fire.TFire,
	Fore: number,
	ForeSpeed: number,
	Aft: number,
	AftSpeed: number,
	Dip: number,
	DipSpeed: number,
	Bank: number,
	BankSpeed: number,
	Surge: number,
	SurgeSpeed: number,
	Brace: number,
	BraceSpeed: number,
	Sink: number,
	SinkSpeed: number,
	Wide: number,
	Thrust: number,
	Neck: { number },
	NeckSpeed: { number },
	ShiftX: number,
	ShiftY: number,
	ShiftXSpeed: number,
	ShiftYSpeed: number,
	Tail: { number },
	TailSpeed: { number },
	TailWay: { number },
	-- The last two rows (before what is led round is), whether there are any, and what is still let go of from the state
	-- before, a channel each.
	Last: { number },
	Prev: { number },
	HasLast: boolean,
	HasPrev: boolean,
	LeftFrom: { number },
	LeftSpeed: { number },
	LeftAt: { number },
	LeftFor: { number },
	LeftCount: number,
	FreshFor: number,
	FreshWhich: { number }?,
	-- The row it shows.
	Row: { number },
	Clip: { number },
	Pose: Pose.TPose,
	-- What is led round something (Tidy).
	Led: { TLed },
	Fingers: { TLed },
	FloorAt: (foot: Feet.TFoot?, x: number, y: number) -> number,
	Landed: (foot: Feet.TFoot) -> (),
}

local State = {}

local function newLed(points: number): TLed
	local rings = {}
	for index = 1, 5 do
		rings[index] = table.create(points * 3, 0)
	end
	return {
		IsOn = false,
		X = 0,
		Y = 0,
		XSpeed = 0,
		YSpeed = 0,
		IsWide = false,
		Wide = 0,
		WideSpeed = 0,
		Way = nil,
		Elbow = nil,
		Points = table.create(points * 3, 0),
		HasPoints = false,
		Twin = table.create(points * 3, 0),
		HasTwin = false,
		Rings = rings,
		HasRing = table.create(5, false),
	}
end

-- Its foot stands: nothing is led, but its elbow's own spring runs on.
function State.Drop(led: TLed)
	led.IsOn, led.X, led.Y, led.XSpeed, led.YSpeed = false, 0, 0, 0, 0
	led.Way, led.HasPoints, led.HasTwin = nil, false, false
	for index = 1, 5 do
		led.HasRing[index] = false
	end
end

function State.Forget(led: TLed)
	State.Drop(led)
	led.IsWide, led.Wide, led.WideSpeed, led.Elbow = false, 0, 0, nil
end

-- How it stands, still, at a place.
function State.Reset(s: TState)
	s.State, s.At, s.Time = "ground", 0, 0
	s.X, s.Y, s.Face, s.Ground, s.Slope, s.TailSlope, s.Height = 0, 0, 0, 0, 0, 0, 0
	s.Pace, s.Turning, s.Goal, s.Want, s.Err, s.Off = 0, 0, 0, 0, 0, 0
	s.Real, s.AskedX, s.AskedY, s.HasAsked = 0, 0, 0, false
	s.Phase, s.Drift, s.IsGoing, s.IsBig, s.IsComing, s.IsFreed = 0.64, 0, false, false, false, false
	s.Bigness, s.Walk, s.Run, s.Turn, s.Lead, s.Hurry, s.Slow, s.Ease, s.Acc = 0, 0, 0, 0, 1, 0, 1, 1, 0
	s.Pivot, s.PaceFrom, s.CameAt, s.Beat, s.Hand, s.Steps = 0, 0, 0, 0, 1, 0
	s.Fire = Fire.New()
	s.Fore, s.ForeSpeed, s.Aft, s.AftSpeed, s.Dip, s.DipSpeed = 0, 0, 0, 0, 0, 0
	s.Bank, s.BankSpeed, s.Surge, s.SurgeSpeed, s.Brace, s.BraceSpeed = 0, 0, 0, 0, 0, 0
	s.Sink, s.SinkSpeed, s.Wide, s.Thrust = 0, 0, 0, 0
	s.ShiftX, s.ShiftY, s.ShiftXSpeed, s.ShiftYSpeed = 0, 0, 0, 0
	for _, list in { s.Neck, s.NeckSpeed, s.Tail, s.TailSpeed, s.TailWay, s.LeftFor } do
		for index in list do
			list[index] = 0
		end
	end
	s.HasLast, s.HasPrev, s.LeftCount, s.FreshFor, s.FreshWhich = false, false, 0, 0, nil
	s.Feet = Feet.All()
	for _, led in s.Led do
		State.Forget(led)
	end
	for _, led in s.Fingers do
		State.Forget(led)
	end
end

function State.New(
	floorAt: (foot: Feet.TFoot?, x: number, y: number) -> number,
	landed: (foot: Feet.TFoot) -> ()
): TState
	local s = {
		Neck = table.create(5, 0),
		NeckSpeed = table.create(5, 0),
		Tail = table.create(6, 0),
		TailSpeed = table.create(6, 0),
		TailWay = table.create(6, 0),
		Last = table.create(CHANNELS, 0),
		Prev = table.create(CHANNELS, 0),
		LeftFrom = table.create(CHANNELS, 0),
		LeftSpeed = table.create(CHANNELS, 0),
		LeftAt = table.create(CHANNELS, 0),
		LeftFor = table.create(CHANNELS, 0),
		Row = table.clone(Rest.BASE),
		Clip = table.create(CHANNELS, 0),
		Pose = Pose.New(),
		Led = { newLed(11), newLed(11), newLed(11), newLed(11) },
		Fingers = { newLed(3), newLed(3) },
		FloorAt = floorAt,
		Landed = landed,
	} :: any
	State.Reset(s)
	return s
end

return State
