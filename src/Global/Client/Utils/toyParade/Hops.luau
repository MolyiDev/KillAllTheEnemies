-- A toy on the floor: its hops round the wearer, after them and for joy, and the rest between two of them.
local Kit = require(script.Parent.Kit)
local Ring = require(script.Parent.Ring)
local Toy = require(script.Parent.Toy)
local Types = require(script.Parent.Types)

local TAU = math.pi * 2

-- Studs, seconds, radians. A spring is { its rate, radians a second; its damping, 1 for none past its rest }.
local Tune = table.freeze({
	-- How far round the ring each hop goes, and a hop and the rest after it at a stroll.
	STRIDE = math.rad(20),
	AIR = 0.34,
	REST = 0.2,
	-- One whose place is further off than LATE catches up: quicker hops, LATE_MORE longer for each stud past LATE_FAR.
	LATE = 1.8,
	LATE_AIR = 0.27,
	LATE_FAR = 3,
	LATE_MORE = 0.03,
	LATE_REST = 0.05,
	-- Faster than this a wearer is on the move. Those behind go two abreast, this far off the line, with quick hops,
	-- and no line is led further than LEAD a second's worth.
	MOVING = 3,
	LINE_SIDE = 0.75,
	LINE_AIR = 0.25,
	LINE_REST = 0.035,
	LEAD = 26,
	-- The T-Rex is bigger than the others: so much more room between him and the wearer.
	REX_ROOM = 0.8,
	-- Another wearer nearer than this and squares show whose they are.
	NEAR = 15,
	-- Running after their wearer, a step is heard this often at most.
	STEP_GAP = 0.11,
	-- On the floor: a toy rocks to and fro and tips to a side.
	ROCK = { 21, 0.3 },
	TIP = { 17, 0.28 },
})

local Hops = {
	MOVING = Tune.MOVING,
	-- How fast the ring goes round its wearer, radians a second.
	TURN_SPEED = Tune.STRIDE / (Tune.AIR + Tune.REST),
}

-- Sends a toy on a hop. Its yaw is turned the short way round.
function Hops.Hop(toy: Types.TToy, to: Vector3, up: Vector3, yaw: number, high: number, air: number, rest: number)
	toy.From, toy.FromYaw, toy.FromUp = toy.To, toy.ToYaw, toy.ToUp
	toy.To, toy.ToUp = to, up
	toy.ToYaw = toy.FromYaw + (yaw - toy.FromYaw + math.pi) % TAU - math.pi
	toy.High, toy.Air, toy.Rest = high + math.max(0, to.Y - toy.From.Y) * 0.5, air, rest
end

-- A hop after a wearer on the move, to the toy's place in the line behind them; false while no way is walked yet.
local function hopBehind(self: Types.TTroupe, toy: Types.TToy, motion: Kit.TMotion): boolean
	local ring, index = self.Ring, toy.Index
	local place, way = Ring.InLine(ring, index, 1)
	if not place then return false end

	-- It lands where its place in the line will be by then, a little off the line, so none hides the one behind.
	local air = Tune.LINE_AIR * (0.92 + 0.1 * toy.Weight)
	local line = place + way * math.min(motion.Pace, Tune.LEAD) * air
	local aside = Vector3.new(-way.Z, 0, way.X) * (Toy.SideOf(toy) * Tune.LINE_SIDE)
	local wearer = ring.Floor + Toy.Flat(motion.Velocity) * 0.12
	local to = Ring.Around(toy.To, line + aside, wearer, ring.Body + 0.3 + (if index == 1 then Tune.REX_ROOM else 0))
	local spot, up = Ring.Footing(to, place.Y, way)
	if not spot then
		spot, up = Ring.Footing(line, place.Y, way)
	end
	local lands = spot or place
	local gap = lands - toy.To
	local far = gap.Magnitude
	Hops.Hop(
		toy,
		lands,
		up,
		Toy.YawOf(if far > 0.4 then gap else way),
		math.clamp(0.5 + far * 0.13, 0.5, 1.7) / toy.Weight,
		air,
		Tune.LINE_REST + (if far < 0.4 then 0.3 else 0)
	)

	return true
end

-- A jump for joy, facing out: up twice, turning once round on the second.
local function hopCheer(self: Types.TTroupe, toy: Types.TToy)
	toy.Cheers += 1
	local isLast = toy.Cheers >= 2
	local high = (if isLast then 1.3 else 0.95) / math.max(1, toy.Weight)
	Hops.Hop(toy, toy.To, toy.ToUp, Toy.YawOf(toy.To - self.Ring.Centre), high, 0.44 + 0.06 * toy.Cheers, 0.09)
	toy.Spin = if isLast then TAU else 0
	Kit.Throw(toy.Cheer, "Flash", 1)
	Kit.Throw(toy.Cheer, "Pixels", if self.IsLow then 2 else 5)
	if not isLast then return end
	if self.IsCheerHeard then Toy.Sound(self, "Joy", toy.Name) end
	if not self.IsLow then Kit.Throw(toy.Cheer, "Glint", 5) end
	toy.CheerAt = nil
end

-- A hop to the toy's place in the ring, which goes round all the while; on the spot where there is no floor for it.
local function hopRound(self: Types.TTroupe, toy: Types.TToy, state: Types.TState)
	local ring, others = self.Ring, state.Others
	local at = Ring.Bearing(ring, toy.Index, #self.Toys) + (if self.IsCheering then 0 else Tune.STRIDE * 0.5)
	local to, up = Ring.Place(ring, at, others)
	if to then
		-- Never through the wearer: a way that cuts the ring goes round it, but for no floor that way, then straight
		-- there.
		local off = Toy.Flat(to - toy.To).Magnitude
		if off > Ring.REACH then
			local step, lean = Ring.Toward(ring, toy.To, at, off, others)
			if step then
				to, up = step, lean
			end
		end
	else
		to, up = toy.To, toy.ToUp
	end

	local spot = to :: Vector3
	local gap = spot - toy.To
	local far = gap.Magnitude
	if self.IsCheering and far < 1 then
		-- Waiting its turn to cheer: a small turn on the spot, to face out.
		Hops.Hop(toy, toy.To, toy.ToUp, Toy.YawOf(toy.To - ring.Centre), 0.22, 0.2, 0.08)
		return
	end
	local isLate = far > Tune.LATE
	local air = if isLate then Tune.LATE_AIR + math.max(0, far - Tune.LATE_FAR) * Tune.LATE_MORE else Tune.AIR
	Hops.Hop(
		toy,
		spot,
		up,
		if far > 0.2 then Toy.YawOf(gap) else toy.ToYaw,
		(0.42 + math.min(far, 6) * 0.16) / toy.Weight,
		air * (0.9 + 0.1 * toy.Weight),
		if isLate then Tune.LATE_REST else Tune.REST * toy.Weight
	)
end

local function leaveFloor(self: Types.TTroupe, toy: Types.TToy, motion: Kit.TMotion, state: Types.TState)
	toy.At = 0
	toy.Rock.Speed -= 3.2
	if self.IsGoing and hopBehind(self, toy, motion) then return end
	if toy.CheerAt and motion.Clock > toy.CheerAt then
		hopCheer(self, toy)
	else
		hopRound(self, toy, state)
	end
end

-- Down from a hop: its square lights (none in a fight), it rocks, and it waits.
local function touchDown(self: Types.TTroupe, toy: Types.TToy, motion: Kit.TMotion, state: Types.TState)
	toy.At = -toy.Rest
	toy.Spin = 0
	toy.Rock.Speed += 6.5 / toy.Weight
	toy.Tip.Speed += 3 * Toy.SideOf(toy)
	toy.From, toy.FromYaw, toy.FromUp = toy.To, toy.ToYaw, toy.ToUp
	if self.IsFolded then return end

	if self.IsGoing and motion.Clock - self.StepAt > Tune.STEP_GAP then
		self.StepAt = motion.Clock
		Toy.Sound(self, "Step", toy.Name)
	end
	local color = toy.Color
	for _, other in state.Others do
		if (other - self.Ring.Floor).Magnitude < Tune.NEAR then color = self.OwnerColor end
	end
	Kit.Tint(toy.Spot, color)
	Kit.Throw(toy.Spot, "Pad", 1)
	if self.IsLow then return end
	if toy.High > 0.35 then
		Kit.Throw(toy.Spot, "Pool", 1)
		Kit.Throw(toy.Spot, "Pixels", if self.IsGoing then 2 else 3)
	end
	if self.IsGoing or toy.Weight > 1.2 then Kit.Throw(toy.Spot, "Dust", 2) end
end

-- `at` out of the wearer's way: whoever walks into a toy shoves it aside, on the floor or in the air.
local function shoved(self: Types.TTroupe, toy: Types.TToy, motion: Kit.TMotion, at: Vector3): Vector3
	local floor = self.Ring.Floor
	local off = Toy.Flat(at - floor)
	local far = off.Magnitude
	local room = self.Ring.Body + (if toy.Index == 1 then Tune.REX_ROOM else math.max(0, toy.Size.X / 2 - 0.55))
	if far >= room then
		toy.Side = 0
		return at
	end
	if far <= 1e-3 or math.abs(at.Y - floor.Y) >= 4 then return at end

	local push = off.Unit * (room - far)
	if motion.Pace > Tune.MOVING then
		-- Aside of the way they go, always to the one side, or it would flip across them as they pass over it.
		local way = Toy.Flat(motion.Velocity).Unit
		local side = Vector3.new(-way.Z, 0, way.X)
		local lean, ahead = off:Dot(side), off:Dot(way)
		if toy.Side == 0 then toy.Side = if lean < 0 then -1 else 1 end
		push = side * (toy.Side * math.sqrt(math.max(0, room * room - ahead * ahead)) - lean)
	end
	at += push
	if toy.At >= 0 then return at end

	-- Pushed along the floor, not off it.
	local y = Kit.Floor(at, at.Y)
	if y and math.abs(y - at.Y) < Ring.STEP then at = Vector3.new(at.X, y, at.Z) end
	toy.From, toy.To = at, at

	return at
end

-- How the floor leans the toy `share` of the way through its hop.
local function leanOf(toy: Types.TToy, share: number): CFrame
	local up = toy.FromUp:Lerp(toy.ToUp, share)
	if up.Y >= 0.999 then return CFrame.identity end
	local axis = Vector3.yAxis:Cross(up)
	local size = axis.Magnitude
	if size <= 1e-4 then return CFrame.identity end

	return CFrame.fromAxisAngle(axis.Unit, math.asin(math.min(1, size)))
end

-- One frame of a toy on the floor.
function Hops.Step(self: Types.TTroupe, toy: Types.TToy, motion: Kit.TMotion, state: Types.TState, dt: number)
	local wasResting = toy.At < 0
	toy.At += dt / (if wasResting then 1 else toy.Air)
	if wasResting and toy.At >= 0 then
		leaveFloor(self, toy, motion, state)
	elseif toy.At >= 1 then
		touchDown(self, toy, motion, state)
	end

	local u = math.clamp(toy.At, 0, 1)
	local along = toy.From:Lerp(toy.To, u)
	-- Over a step's edge before it is across it: up early, down late.
	local rise = toy.To.Y - toy.From.Y
	local climb = if rise > 0 then math.min(1, u * 2.2) else math.max(0, u * 2.2 - 1.2)
	local at = shoved(self, toy, motion, Vector3.new(along.X, toy.From.Y + rise * Kit.Smooth(climb), along.Z))

	-- Quick off the floor, hung at the top.
	local high = toy.High * (1 - math.abs(2 * u - 1) ^ 2.2)
	local turned = Kit.Smooth(u)
	local yaw = toy.FromYaw + (toy.ToYaw - toy.FromYaw) * Kit.Smooth(u * 1.3) + toy.Spin * turned
	-- Crouched back before it goes, nose up as it rises and down as it falls.
	local crouch = if toy.At < 0 and toy.At > -0.1 then 0.16 else 0
	local pitch = if toy.At > 0 then (0.5 - u) * math.min(toy.High, 1.2) * 0.55 else crouch
	local rock = Kit.Pull(toy.Rock, 0, Tune.ROCK[1], Tune.ROCK[2], dt)
	local tip = Kit.Pull(toy.Tip, 0, Tune.TIP[1], Tune.TIP[2], dt)

	-- Leant with the floor, then tipped about its foot, never its middle, or it would dip through the floor.
	local size = toy.Size
	local lift = math.abs(rock) * size.Z * 0.5 + math.abs(tip) * size.X * 0.4 + math.abs(pitch) * size.Z * 0.5
	local lean = leanOf(toy, turned)
	local stood = lean * CFrame.fromOrientation(pitch - rock, yaw, tip)
	Toy.Draw(toy, stood + (at + Vector3.new(0, high, 0) + lean.UpVector * lift + stood.UpVector * (size.Y / 2)))
end

return table.freeze(Hops)
