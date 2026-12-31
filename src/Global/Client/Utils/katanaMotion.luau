-- The Katana in the hands: meleeMotion, but for three things of its own. Its five angles roll the wrist right round, so a pose is
-- always taken the nearest way; a press starts at once (its cut lands in 0.13 s, too soon for the way home's soft
-- springs); and its grip is twice the Knight Sword's, so the fists hold it lower down, at ONE place for the rest, every cut and the
-- way home: a hold that slid to the grip's end for a cut was seen to slip back up (the user, 2026-12-30).
-- And its legs are on springs: a cut starts from where the last one stood, and with its keys' first at 0.02 s the feet, the
-- sink and the step went over in one frame (28 degrees; the user, 2026-12-31: "the legs snap"). tools/lune/meleelegs.luau.
local meleeMotion = require(script.Parent.meleeMotion)
local recoilSpring = require(script.Parent.recoilSpring)

local katanaMotion = table.clone(meleeMotion)

-- How fast the legs follow a cut, and the feet the chest's turn: slower, and only this share of it, so they stand while the
-- body turns over them.
local LEGS = table.freeze({ "Stride", "Drop", "Lunge" })
-- The damping is under 1: recoilSpring divides by nothing at 1.
local LEG_RATE, FEET_RATE, FEET_SHARE, LEG_DAMPING = 20, 13, 0.6, 0.95

local function turnsTo(from: number, to: number): number
	return from + 360 * math.round((to - from) / 360)
end

-- The wrist's three angles say one pose in two ways, each in whole turns: the way nearest to `goal`'s.
local function nearest(pose: any, goal: any): (number, number, number)
	local twistA, rollA = turnsTo(pose.Twist, goal.Twist), turnsTo(pose.Roll, goal.Roll)
	local twistB, rollB = turnsTo(pose.Twist + 180, goal.Twist), turnsTo(pose.Roll + 180, goal.Roll)
	local farA = math.abs(twistA - goal.Twist) + math.abs(pose.Bend - goal.Bend) + math.abs(rollA - goal.Roll)
	local farB = math.abs(twistB - goal.Twist) + math.abs(-pose.Bend - goal.Bend) + math.abs(rollB - goal.Roll)
	if farB < farA then return twistB, -pose.Bend, rollB end
	return twistA, pose.Bend, rollA
end

local function unwind(pose: any, goal: any, speeds: any?)
	if not pose then return end
	local bend = pose.Bend
	pose.Twist, pose.Bend, pose.Roll = nearest(pose, goal)
	if speeds and speeds.Bend and pose.Bend ~= bend then speeds.Bend = -speeds.Bend end
end

-- A swing's first-person keys, each wrist wound on from the one before it.
function katanaMotion.Wind(keys: { any }): { any }
	local wound = {}
	for index, key in keys do
		local own = table.clone(key)
		if index > 1 then
			own.Twist, own.Bend, own.Roll = nearest(key, wound[index - 1])
		end
		wound[index] = own
	end
	return wound
end

function katanaMotion.Swing(state: any, kind: string, interval: number)
	meleeMotion.Swing(state, kind, interval)
	if state.Drawn then state.Loose = 0 end
	local first = state.Spec.Swings[kind].View[1]
	unwind(state.ViewFrom, first, state.ViewSpeedFrom)
	unwind(state.View, first, state.ViewSpeed)
	unwind(state.Drawn, first, state.DrawnSpeed)
end

local function stepLegs(state: any, dt: number)
	local now, legs = state.Now, state.Legs
	if not legs then
		legs = { Feet = now.Twist * FEET_SHARE, FeetSpeed = 0, At = {}, Speed = {} }
		for _, name in LEGS do
			legs.At[name], legs.Speed[name] = now[name], 0
		end
		state.Legs = legs
	end
	for _, name in LEGS do
		legs.At[name], legs.Speed[name] =
			recoilSpring.Settle(legs.At[name], legs.Speed[name], now[name], LEG_RATE, LEG_DAMPING, dt)
		now[name] = legs.At[name]
	end
	legs.Feet, legs.FeetSpeed =
		recoilSpring.Settle(legs.Feet, legs.FeetSpeed, now.Twist * FEET_SHARE, FEET_RATE, LEG_DAMPING, dt)
	-- What of the turn the legs leave to the chest (BodyPoseController).
	now.Stance = now.Twist - legs.Feet
end

function katanaMotion.Step(state: any, dt: number, isClose: boolean)
	-- About to be at rest, whose own wrist may be a turn away.
	local at = meleeMotion.KeyTime(state)
	if at then
		local view = state.Spec.Swings[state.Kind].View
		if at + dt * state.Pace + 0.06 >= view[#view].At then
			state.Kind = nil
			unwind(state.View, state.Spec.ViewRest, state.ViewSpeed)
			unwind(state.Drawn, state.Spec.ViewRest, state.DrawnSpeed)
		end
	end
	meleeMotion.Step(state, dt, isClose)
	stepLegs(state, dt)
end

-- The right palm on the grip's own middle at Grip.
function katanaMotion.HeldFirstPerson(state: any): CFrame
	local spec = state.Spec
	return meleeMotion.HeldFirstPerson(state) * CFrame.new(-spec.Grip * spec.Hold.Scale)
end

return table.freeze(katanaMotion)
