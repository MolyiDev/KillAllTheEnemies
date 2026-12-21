-- What two of the four have in their hands in the squad's old photo (Photo, Bravo.md): Doc's mug, level in his right hand
-- from the first frame to the last, and Mira's phone, which is in her right hand until it flies out of it (as her rifle
-- does on the dig), goes end over end over everybody's heads and is caught by Reyes, who keeps it. Their models are
-- squadProps' (a film hands in its own). Nothing here is ever hidden: a prop is in a hand or in the air.
-- A plain module: Photo makes it and steps it after its bodies.
local Commander = require(script.Parent.Commander)
local Curve = require(script.Parent.Curve)

local PhotoProps = {}

local UP = Vector3.yAxis
local RIGHT, LEFT = 3, 4

local Tune = table.freeze({
	-- The phone's flight: out of Mira's hand (seconds of the moment) into Reyes's, where that is (the set's frame), how
	-- hard it falls (studs a second a second: slower than the world's, so it is seen), how many times it turns over and
	-- a little about itself, and how long the hand that has it takes to turn it to its hold.
	THROWN = 2.9,
	CAUGHT = 3.82,
	CATCH = Vector3.new(-5, 5.5, 1.05),
	FALL = 34,
	OVER = 2.5,
	ABOUT = 0.5,
	TAKEN = 0.16,
	-- A thumb on its screen: taps a second, and how far they rock it (radians).
	TAPS = 4.6,
	TAP = 0.035,
	-- The mug by the handle in Doc's fist: its middle this far to the fist's inner side and this far over it, and how it
	-- tips as the hand is moved (radians a stud a second, at most, turns a second, damping).
	MUG_IN = 0.74,
	MUG_UP = 0.1,
	TIP = 0.02,
	TIP_MOST = 0.16,
	SWAY = 2.2,
	SWAY_DAMP = 0.3,
})
PhotoProps.THROWN, PhotoProps.CAUGHT, PhotoProps.CATCH = Tune.THROWN, Tune.CAUGHT, Tune.CATCH

-- The phone on an arm: as it stands before Mira while she reads it (her chest's frame: over her fist, its screen to her
-- face), taken into the frame of the arm her reading pose has; and in Reyes's hand, its screen out.
local READING = CFrame.new(1, 0.5, 0) * CFrame.Angles(1.25, 0, -0.42) * CFrame.new(0.5, -0.5, 0)
local FIST = CFrame.new(0, -1, 0)
local IN_MIRAS = READING:Inverse()
	* (CFrame.new((READING * FIST).Position + Vector3.new(-0.12, 0.42, -0.02)) * CFrame.Angles(-0.35, math.pi, 0))
-- The way from Doc's fist to his cup (his own frame): across him and a little ahead.
local MUG_WAY = Vector3.new(-1, 0, -0.45).Unit
local IN_REYES = CFrame.new(0, -1.28, -0.1) * CFrame.Angles(math.pi, 0, 0)

export type TProps = {
	Phone: BasePart?,
	Mug: BasePart?,
	-- The phone as it left the hand, its way from there (studs a second), and as it was the frame it was caught.
	Left: CFrame?,
	Way: Vector3,
	Taken: CFrame?,
	-- The mug's tip (radians about the set's x and z), its speed, and the hand's last place.
	Tip: Vector3,
	TipSpeed: Vector3,
	HandWas: Vector3?,
}

-- `phone` and `mug` (either may be nil: a hand then holds nothing) under `folder`.
function PhotoProps.New(phone: BasePart?, mug: BasePart?, folder: Instance): TProps
	local function put(part: BasePart?)
		if not part then return end
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.Parent = folder
	end
	put(phone)
	put(mug)
	return {
		Phone = phone,
		Mug = mug,
		Left = nil,
		Way = Vector3.zero,
		Taken = nil,
		Tip = Vector3.zero,
		TipSpeed = Vector3.zero,
		HandWas = nil,
	}
end

-- Everything back in the hands it starts in.
function PhotoProps.Begin(props: TProps)
	props.Left, props.Taken, props.HandWas = nil, nil, nil
	props.Tip, props.TipSpeed = Vector3.zero, Vector3.zero
end

-- Where the phone is in the air, `since` seconds out of the hand.
local function flown(set: CFrame, props: TProps, left: CFrame, since: number): CFrame
	local share = since / (Tune.CAUGHT - Tune.THROWN)
	local at = left.Position + props.Way * since - set.UpVector * (Tune.FALL * since * since / 2)
	-- Over and over away from her, the way it went, slowing a little into the catch.
	local turn = share * (1.12 - 0.12 * share) * 2 * math.pi
	return CFrame.new(at)
		* CFrame.fromAxisAngle(set.LookVector, -turn * Tune.OVER)
		* left.Rotation
		* CFrame.Angles(0, turn * Tune.ABOUT, 0)
end

local function stepPhone(props: TProps, set: CFrame, bodies: { [string]: Commander.TBody }, m: number)
	local phone = props.Phone
	if not phone then return end
	local mira, reyes = bodies.Mira, bodies.Reyes
	if m < Tune.THROWN or not reyes then
		if not mira then return end
		local tap = math.max(math.sin(2 * math.pi * Tune.TAPS * m), 0) ^ 3 * math.max(math.sin(1.9 * m + 0.6), 0)
		phone.CFrame = Commander.PartNow(mira, RIGHT) * IN_MIRAS * CFrame.Angles(tap * Tune.TAP, 0, tap * Tune.TAP)
		return
	end
	local left = props.Left or phone.CFrame
	if not props.Left then
		props.Left = left
		local long = Tune.CAUGHT - Tune.THROWN
		props.Way = (set * Tune.CATCH - left.Position) / long + set.UpVector * (Tune.FALL * long / 2)
	end
	if m < Tune.CAUGHT then
		phone.CFrame = flown(set, props, left, m - Tune.THROWN)
		return
	end
	-- In Reyes's hand, turned to how he holds it.
	local arm = Commander.PartNow(reyes, LEFT)
	local taken = props.Taken
	if not taken then
		taken = arm:ToObjectSpace(phone.CFrame)
		props.Taken = taken
	end
	phone.CFrame = arm * (taken :: CFrame):Lerp(IN_REYES, Curve.Ease((m - Tune.CAUGHT) / Tune.TAKEN))
end

-- The mug on the end of Doc's right arm, held level whatever the arm does, tipping a little as it is carried about.
local function stepMug(props: TProps, set: CFrame, doc: Commander.TBody, dt: number)
	local mug = props.Mug
	if not mug then return end
	local arm = Commander.PartNow(doc, RIGHT)
	local fist = arm * FIST.Position
	local was = props.HandWas
	local speed = if was and dt > 0 then set:VectorToObjectSpace((fist - was) / dt) else Vector3.zero
	props.HandWas = fist
	local wanted = Vector3.new(speed.Z, 0, -speed.X) * Tune.TIP
	if wanted.Magnitude > Tune.TIP_MOST then wanted = wanted.Unit * Tune.TIP_MOST end
	local omega = 2 * math.pi * Tune.SWAY
	props.TipSpeed += ((wanted - props.Tip) * omega * omega - props.TipSpeed * 2 * Tune.SWAY_DAMP * omega) * dt
	props.Tip += props.TipSpeed * dt

	local out = doc.Frame:VectorToWorldSpace(MUG_WAY)
	local at = fist + out * Tune.MUG_IN + UP * Tune.MUG_UP
	mug.CFrame = CFrame.new(at)
		* set.Rotation
		* CFrame.Angles(props.Tip.X, 0, props.Tip.Z)
		* set.Rotation:Inverse()
		* CFrame.lookAt(Vector3.zero, UP:Cross(out))
end

-- A frame of them at `m` of the moment, `bodies` as they stand now.
function PhotoProps.Step(props: TProps, set: CFrame, bodies: { [string]: Commander.TBody }, m: number, dt: number)
	stepPhone(props, set, bodies, m)
	if bodies.Doc then stepMug(props, set, bodies.Doc, dt) end
end

return PhotoProps
