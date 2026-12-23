-- A toy on the body: sat on its seat or hung from it, on a joint to the limb, alive on springs of its own.
local Flights = require(script.Parent.Flights)
local Kit = require(script.Parent.Kit)
local Seats = require(script.Parent.Seats)
local Toy = require(script.Parent.Toy)
local Types = require(script.Parent.Types)

-- Radians, studs, seconds. A spring is { its rate, radians a second; its damping, 1 for none past its rest }.
local Tune = table.freeze({
	-- Each toy's springs are so much slower than those of the one before, so no two move as one.
	LOOK = { 8, 0.7 },
	GIVE = { 15, 0.36 },
	GIVE_LATER = 0.5,
	LEAN = { 12, 0.45 },
	LEAN_LATER = 0.4,
	RIDE_ROCK = { 13, 0.4 },
	SWING = { 9.5, 0.3 },
	SWING_SOONER = 0.3,
	-- How far round each look goes, in turn, and every which one is a hop on the spot instead. His are smaller, or his
	-- tail goes into the head beside him.
	LOOKS = { 0.55, 0, -0.55, 0 },
	LOOKS_REX = 0.45,
	HOP_EVERY = 3,
	-- A hop from one seat to another.
	RESEAT_AIR = 0.34,
	-- The pose is written once it has moved this much (radians, studs).
	POSE_STEP = 2e-4,
})

local Riding = {}

-- Every few seconds it looks about, or hops on the spot; he rears back over his.
local function lookAbout(toy: Types.TToy, clock: number)
	if clock <= toy.LookAt then return end
	-- 2.4 to 5 seconds, never the same two running.
	toy.LookAt = clock + 2.4 + (toy.Index * 0.61 + toy.Looks * 0.37) % 1 * 2.6
	toy.Looks += 1
	if toy.Looks % Tune.HOP_EVERY ~= 0 then return end
	toy.Give.Speed += 3.2
	if toy.Index == 1 then
		toy.Rock.Speed -= 7
	end
end

-- Riding: small, and alive. It gives as the body leaps and lands, leans into a start and hangs on at a dash, and looks
-- about; one on the belt swings from it.
function Riding.Step(self: Types.TTroupe, toy: Types.TToy, motion: Kit.TMotion, state: Types.TState, dt: number)
	local seat = state.Seats[toy.Name]
	if not seat then
		-- Its seat was taken by something put on: Motion sends it off this frame or the next.
		Toy.Draw(toy, toy.Drawn + motion.Velocity * dt)
		return
	end
	if seat ~= toy.Seat then
		if not Seats.IsSame(seat, toy.Seat) then
			-- Moved up by something put on or taken off: a hop from the one seat to the other.
			Flights.Fly(toy, "On", Tune.RESEAT_AIR, 0.9)
			return
		end
		toy.Seat, toy.Perch, toy.Posed = seat, Seats.PerchOf(seat, self.Scale), nil
	end

	local index, isRex = toy.Index, toy.Index == 1
	lookAbout(toy, motion.Clock)
	local wanted = Tune.LOOKS[toy.Looks % #Tune.LOOKS + 1] * (if isRex then Tune.LOOKS_REX else 1)
	local look = Kit.Pull(toy.Look, wanted, Tune.LOOK[1], Tune.LOOK[2], dt)
	-- Thrown up by a fall and pressed down by a leap; never into the body it sits on.
	local fall = math.clamp(-motion.Velocity.Y * 0.006, -0.2, 0.3)
	local give = math.max(0, Kit.Pull(toy.Give, fall, Tune.GIVE[1] - index * Tune.GIVE_LATER, Tune.GIVE[2], dt))
	-- Leant back against the wind of a run and lying flat at a dash.
	local wind = math.clamp(motion.Local.Z * 0.011, -0.5, 0.35)
	local lean = Kit.Pull(toy.Lean, wind, Tune.LEAN[1] - index * Tune.LEAN_LATER, Tune.LEAN[2], dt)
	local rock = Kit.Pull(toy.Rock, 0, Tune.RIDE_ROCK[1], Tune.RIDE_ROCK[2], dt)

	local tip, turn, side, lift
	if seat.IsHung then
		-- Bounced out off the kicking legs by a run, thrown aside by a turn. It faces back, so out of the body is ahead
		-- of it; never swung into the legs.
		local kicked = math.clamp(motion.Pace * 0.034, 0, 0.75)
		local rate = Tune.SWING[1] + index * Tune.SWING_SOONER
		tip = math.max(Kit.Pull(toy.Swing, kicked, rate, Tune.SWING[2], dt), -0.12)
		turn, lift = look * 0.4, give * 0.6
		side = math.clamp(motion.Local.X * 0.015 + motion.Turning * 0.05, -0.35, 0.35)
	elseif seat.IsBack then
		tip, turn, side, lift = math.clamp(lean * 0.4, -0.25, 0.05), look * 0.3, 0, give
	else
		tip, turn, side = lean - rock, look, 0
		lift = give + math.abs(tip) * toy.Size.Z * 0.42
	end

	-- Turned about its foot, or a hung one's top.
	local limb = if seat.IsOnHead then state.HeadPart else state.TorsoPart
	local pose, posed = Vector3.new(tip, turn, lift), toy.Posed
	if not posed or (pose - posed).Magnitude > Tune.POSE_STEP or math.abs(side - toy.PosedSide) > Tune.POSE_STEP then
		local up = if seat.IsHung then -toy.Size.Y / 2 else toy.Size.Y / 2
		local turned = CFrame.Angles(tip, turn, side)
		toy.Held = toy.Perch * (turned + (turned.UpVector * up + Vector3.new(0, lift, 0)))
		toy.Posed, toy.PosedSide = pose, side
		Kit.Ride(toy.Part, limb, toy.Held)
	end
	toy.Drawn = (if seat.IsOnHead then state.Head else state.Torso) * toy.Held
end

return table.freeze(Riding)
