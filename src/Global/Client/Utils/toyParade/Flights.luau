-- A toy in the air between the floor, the body and the T-Rex's mouth: homing on where it lands as that moves, and what
-- its landing does.
local Kit = require(script.Parent.Kit)
local Ring = require(script.Parent.Ring)
local Seats = require(script.Parent.Seats)
local Toy = require(script.Parent.Toy)
local Types = require(script.Parent.Types)

local TAU = math.pi * 2

-- The share of a flight at which the big one and the pocket one change places: where it spins fastest.
local SWAP_AT = 0.45

local Flights = {}

function Flights.MouthOf(rex: Types.TToy): CFrame
	return rex.Drawn * CFrame.new(0, 0, -rex.Size.Z * 0.4)
end

-- The middle of `toy` sat on `seat`, in the world.
local function satAt(self: Types.TTroupe, toy: Types.TToy, seat: Seats.TSeat, state: Types.TState): CFrame
	local up = toy.Pocket.Size.Y / 2
	return (if seat.IsOnHead then state.Head else state.Torso)
		* Seats.PerchOf(seat, self.Scale)
		* CFrame.new(0, if seat.IsHung then -up else up, 0)
end

-- Sends a toy on a flight from where it is drawn (Step draws it).
function Flights.Fly(toy: Types.TToy, land: "In" | "On" | "Floor", air: number, high: number)
	toy.Is, toy.Land = "Fly", land
	toy.Leaves = toy.Drawn
	toy.At, toy.Air, toy.High, toy.Spin = 0, air, high, TAU
	toy.CheerAt = nil
	toy.Side, toy.Bow = 0, 0
	toy.Rock.Value, toy.Tip.Value, toy.Rock.Speed, toy.Tip.Speed = 0, 0, 0, 0
end

-- Picks where on the floor a toy coming off the body lands: its place in the ring, or behind the wearer if they are off
-- already.
local function pickLanding(self: Types.TTroupe, toy: Types.TToy, motion: Kit.TMotion, state: Types.TState)
	local ring = self.Ring
	local place, up = Ring.Place(ring, Ring.Bearing(ring, toy.Index, #self.Toys), state.Others)
	if motion.Run.Value > 0.4 then
		local back, way = Ring.InLine(ring, toy.Index, 0.6)
		if back then
			place, up = Ring.Footing(back + way * motion.Velocity.Magnitude * toy.Air * 0.8, back.Y, way)
		end
	end
	toy.To = place or ring.Floor - Toy.Flat(motion.Root.LookVector) * (ring.Body + 0.5)
	toy.ToUp = up
	toy.ToYaw = Toy.YawOf(toy.To - ring.Centre)
end

-- How far aside a flight to `goal` is `u` of the way there: round the wearer, never through. One that passes them is
-- bowed out to the side it already leans to.
local function bowed(
	self: Types.TTroupe,
	toy: Types.TToy,
	goal: Vector3,
	u: number,
	isLeaving: boolean,
	dt: number
): Vector3
	local from = Toy.Flat(toy.Leaves.Position - self.Ring.Floor)
	local way = Toy.Flat(goal - toy.Leaves.Position)
	local far = way.Magnitude
	if far <= 0.5 then return Vector3.zero end

	way /= far
	local ahead = -from:Dot(way)
	local near = from + way * math.clamp(ahead, 0, far)
	local side = Vector3.new(-way.Z, 0, way.X)
	local lean = near:Dot(side)
	if toy.Side == 0 then toy.Side = if lean < 0 then -1 else 1 end
	local isPast = ahead > 0.5 and ahead < far
	local wanted = if isPast then math.max(0, self.Ring.Body + 0.4 - lean * toy.Side) else 0
	toy.Bow += (wanted - toy.Bow) * (if isLeaving then 1 else 1 - math.exp(-12 * dt))

	return side * (toy.Side * toy.Bow * math.sin(math.pi * u))
end

local function landIn(self: Types.TTroupe, toy: Types.TToy)
	toy.Part.Parent = nil
	local rex = self.Toys[1]
	rex.Rock.Speed += 5
	rex.Tip.Speed += 2.5 * Toy.SideOf(toy)
end

-- It lands with its weight, and everybody already up feels it: his most of all.
local function landOn(self: Types.TTroupe, toy: Types.TToy, motion: Kit.TMotion, state: Types.TState)
	toy.Seat = nil
	toy.Give.Value, toy.Give.Speed = 0, -5
	toy.Lean.Value, toy.Swing.Value, toy.Swing.Speed = 0, 0, 5
	toy.LookAt = motion.Clock + 0.8 + toy.Index * 0.4
	local seat = state.Seats[toy.Name]
	if seat then
		toy.Seat, toy.Perch = seat, Seats.PerchOf(seat, self.Scale)
	end
	for _, other in self.Toys do
		if other == toy or other.Is ~= "On" then continue end
		other.Give.Speed -= if toy.Index == 1 then 4 else 1.4
	end
end

local function landOnFloor(self: Types.TTroupe, toy: Types.TToy)
	toy.From, toy.FromYaw, toy.FromUp = toy.To, toy.ToYaw, toy.ToUp
	toy.At = -0.22
	toy.High = 0
	toy.Rock.Speed += 8 / toy.Weight
	if self.IsFolded then return end

	local isRex = toy.Index == 1
	-- He roars: reared back over it.
	if isRex then
		toy.Rock.Speed -= 13
	end
	Kit.Throw(toy.Spot, "Pad", 1)
	if self.IsLow then return end
	Kit.Throw(toy.Spot, "Pool", 1)
	Kit.Throw(toy.Spot, "Pixels", 4)
	if isRex then Kit.Throw(toy.Spot, "Dust", 5) end
end

-- One frame of a toy in the air.
function Flights.Step(self: Types.TTroupe, toy: Types.TToy, motion: Kit.TMotion, state: Types.TState, dt: number)
	local isLeaving = toy.At <= 0
	toy.At += dt / toy.Air
	local u = math.min(toy.At, 1)
	local land = toy.Land
	if u > SWAP_AT then Toy.Show(self, toy, land ~= "Floor") end

	local goal: CFrame
	if land == "Floor" then
		if isLeaving then pickLanding(self, toy, motion, state) end
		goal = CFrame.Angles(0, toy.ToYaw, 0) + (toy.To + Vector3.new(0, toy.Size.Y / 2, 0))
	else
		-- Its seat taken from under it in the air: it lands where it can, and is seen to from there.
		local seat = if land == "On" then state.Seats[toy.Name] else nil
		goal = if seat then satAt(self, toy, seat, state) else Flights.MouthOf(self.Toys[1])
	end

	-- Home on it as it moves: slow to set off, drawn in at the end.
	local at = toy.Leaves.Position:Lerp(goal.Position, Kit.Smooth(u))
		+ Vector3.new(0, toy.High * 4 * u * (1 - u), 0)
		+ bowed(self, toy, goal.Position, u, isLeaving, dt)
	-- Head over heels into a mouth or onto a seat; he and those coming down go round like a skater.
	local spun = toy.Spin * Kit.Smooth(u)
	local isTumbling = land == "In" or (land == "On" and toy.Index > 1)
	local turn = toy.Leaves.Rotation:Lerp(goal.Rotation, Kit.Smooth(u * 1.15))
	Toy.Draw(toy, turn * CFrame.Angles(if isTumbling then -spun else 0, if isTumbling then 0 else spun, 0) + at)
	if u < 1 then return end

	toy.Is = toy.Land
	toy.Spin = 0
	if land == "In" then
		landIn(self, toy)
	elseif land == "On" then
		landOn(self, toy, motion, state)
	else
		landOnFloor(self, toy)
	end
end

return table.freeze(Flights)
