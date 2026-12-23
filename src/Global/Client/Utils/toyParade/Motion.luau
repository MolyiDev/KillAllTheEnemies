-- How the toy parade moves (the Collector Aura, for finishing the whole index): one of every page as a toy hopping
-- round its wearer, each landing lighting a square of its colour, all of them jumping for joy every few seconds, and
-- scrambling after the wearer along the way walked. In a fight, or wherever the ring (Ring) has no room or no floor,
-- they climb onto the body to a seat each (Seats) and throw nothing: the floor is the ground warnings'. A toy whose
-- seat something worn has taken is snapped up by the T-Rex and waits in him; he always has one. What each toy does is
-- worked out from where it is, so a change half way only turns it round. The host (init) says how things are (TState)
-- and steps it. Filmed and tuned in Assets/effects/index_aura (its parade_game.sh runs these files).
local Flights = require(script.Parent.Flights)
local Hops = require(script.Parent.Hops)
local Kit = require(script.Parent.Kit)
local Ring = require(script.Parent.Ring)
local Riding = require(script.Parent.Riding)
local Toy = require(script.Parent.Toy)
local Types = require(script.Parent.Types)

local TAU = math.pi * 2

-- Studs and seconds.
local Tune = table.freeze({
	-- A cheer: this often, a wait before the first jumps and between two of them, and how long nobody hops on
	-- meanwhile.
	CHEER_EVERY = 6.5,
	CHEER_WAIT = 0.35,
	CHEER_WAVE = 0.13,
	CHEER_SECONDS = 1.7,
	-- And so long after they set off, gather again, or the last of them is off the body.
	CHEER_AFTER_MOVE = 1.5,
	CHEER_AFTER_FIGHT = 0.3,
	-- Climbing on: between two, a climb, a flight into the mouth, and the T-Rex's crouch and leap.
	CLIMB_EVERY = 0.1,
	CLIMB_AIR = 0.4,
	SNAP_AIR = 0.27,
	CROUCH = 0.12,
	MOUNT_AIR = 0.48,
	-- And off again; spat out of him.
	OFF_EVERY = 0.07,
	OFF_AIR = 0.46,
	SPIT_EVERY = 0.09,
	SPIT_AIR = 0.4,
	-- Back with a body that was gone, he drops onto it from this far over its middle.
	DROP_FROM = 7,
	DROP_AIR = 0.4,
	-- Another wearer nearer than this and there is no room for two rings; so much further to come out again, or
	-- somebody shuffling flickers between the two.
	CROWDED = 4.6,
	CROWDED_SLACK = 0.8,
	-- Looking for room round a wearer that has stood this long, so often; fewer good places than this and they fold.
	ROOM_AFTER = 0.15,
	ROOM_EVERY = 0.8,
	ROOM_LEAST = 4,
	-- The light goes out over a quarter of a second as they fold, and stands this far over the floor.
	GLOW_SPEED = 4,
	GLOW_HEIGHT = 0.12,
	-- Taken off: between two, a leap and how high, its turns, and when the last of the puffs is over.
	SHED_WAVE = 0.07,
	SHED_AIR = 0.34,
	SHED_HIGH = 2.6,
	SHED_TURNS = 1.5,
	SHED_SECONDS = 1.6,
})
-- Weight: slower, lower, a bigger square. IsLow: in the low graphics form (the T-Rex always first).
local TOYS: { Toy.TSpec } = table.freeze({
	{ Name = "TRex", Color = Color3.fromRGB(80, 236, 130), Weight = 1.35, IsLow = true },
	{ Name = "Zombie", Color = Color3.fromRGB(150, 226, 70), Weight = 1, IsLow = true },
	{ Name = "HotPotato", Color = Color3.fromRGB(255, 116, 44), Weight = 0.9, IsLow = false },
	{ Name = "Potion", Color = Color3.fromRGB(255, 92, 214), Weight = 0.8, IsLow = true },
	{ Name = "Idol", Color = Color3.fromRGB(255, 74, 84), Weight = 1.05, IsLow = false },
	{ Name = "Skull", Color = Color3.fromRGB(150, 90, 255), Weight = 0.9, IsLow = false },
})
-- Whose toys these are, where two rings meet: a hue a player, dealt round.
local OWNERS = table.freeze({
	Color3.fromRGB(64, 168, 255),
	Color3.fromRGB(255, 86, 86),
	Color3.fromRGB(255, 208, 48),
	Color3.fromRGB(94, 230, 120),
	Color3.fromRGB(190, 96, 255),
	Color3.fromRGB(255, 142, 44),
})

local Motion = {}

-- The toys stood round a wearer whose root is at `root`. `seed`: 0 to 1, how the ring starts out; `owner`: which hue
-- its squares take beside another's ring, dealt round.
function Motion.Wear(
	folder: Instance,
	seed: number,
	owner: number,
	root: CFrame,
	isLow: boolean,
	scale: number,
	voice: BasePart?
): Types.TTroupe
	local floor = Kit.Feet(root, scale)
	local ring = Ring.New(floor, scale, seed * TAU)
	local middle = Kit.Carrier(folder)
	local toys: { Types.TToy } = {}
	for _, spec in TOYS do
		if isLow and not spec.IsLow then continue end
		local big, pocket = Kit.Toy(spec.Name), Kit.Toy("Pocket" .. spec.Name)
		if not big or not pocket then continue end
		big.Parent = folder
		table.insert(toys, Toy.New(spec, #toys + 1, big, pocket, floor))
	end
	for index, toy in toys do
		local at = Ring.Bearing(ring, index, #toys)
		local way = Vector3.new(math.sin(at), 0, math.cos(at))
		local place, up = Ring.Footing(floor + way * ring.Radius, floor.Y)
		local spot = place or floor + way * ring.Body
		toy.From, toy.To, toy.FromYaw, toy.ToYaw, toy.FromUp, toy.ToUp = spot, spot, at, at, up, up
	end

	return {
		Folder = folder,
		Toys = toys,
		Ring = ring,
		Scale = scale,
		IsLow = isLow,
		OwnerColor = OWNERS[(owner - 1) % #OWNERS + 1],
		Voice = voice,
		IsCheerOwed = false,
		IsCheerHeard = false,
		StepAt = 0,
		Middle = middle,
		MiddleAt = nil,
		Spot = Kit.Spot("Middle", middle),
		Light = if isLow then nil else Kit.Light(middle),
		Glow = if isLow then 0 else 1,
		IsFolded = false,
		IsRiding = false,
		IsGone = false,
		HasRoom = true,
		RoomIn = 0,
		SendAt = 0,
		LeapAt = nil,
		IsGoing = false,
		HasGathered = true,
		CheerIn = 2.2 + seed,
		IsCheering = false,
		FlashAt = nil,
		ShedFor = 0,
	}
end

-- Every part of it, the ones not shown too, which are in no folder.
function Motion.Destroy(self: Types.TTroupe)
	for _, toy in self.Toys do
		toy.Big:Destroy()
		toy.Pocket:Destroy()
	end
	self.Middle:Destroy()
end

-- Takes it off: each toy leaps, spins and is gone in a puff of its own pixels. The host steps `ShedStep` until it says
-- it is done (nothing here waits on a thread).
function Motion.Shed(self: Types.TTroupe)
	for _, toy in self.Toys do
		toy.Leaves = toy.Drawn
		if toy.Cheer then toy.Cheer.At.Parent = toy.Part end
	end
end

function Motion.ShedStep(self: Types.TTroupe, dt: number): boolean
	self.ShedFor += dt
	for index, toy in self.Toys do
		local u = (self.ShedFor - (index - 1) * Tune.SHED_WAVE) / Tune.SHED_AIR
		if u < 0 or toy.Is == "In" or toy.HasPopped then continue end
		if u < 1 then
			local rise = Vector3.new(0, Tune.SHED_HIGH * (1 - (1 - u) ^ 2), 0)
			Kit.Put(toy.Part, toy.Leaves * CFrame.Angles(0, u * u * TAU * Tune.SHED_TURNS, 0) + rise)
			continue
		end
		toy.HasPopped = true
		toy.Part.Transparency = 1
		Kit.Throw(toy.Cheer, "Flash", 1)
		Kit.Throw(toy.Cheer, "Pixels", if self.IsLow then 3 else 9)
		Toy.Sound(self, "Joy", toy.Name)
	end
	if self.Light then Kit.Shine(self.Light, math.max(0, 1 - self.ShedFor * 2), dt) end

	return self.ShedFor > Tune.SHED_SECONDS
end

-- Whether they should be folded away, worked out from the host's word and from the room there is.
local function wantsFold(self: Types.TTroupe, motion: Kit.TMotion, state: Types.TState, dt: number): boolean
	if state.IsFight or state.IsCarried then return true end

	self.RoomIn -= dt
	if self.RoomIn <= 0 and motion.Still > Tune.ROOM_AFTER then
		self.RoomIn = Tune.ROOM_EVERY
		local close = Tune.CROWDED * self.Scale + (if self.IsFolded then Tune.CROWDED_SLACK else 0)
		local isCrowded = false
		for _, other in state.Others do
			if Toy.Flat(other - self.Ring.Floor).Magnitude < close then isCrowded = true end
		end
		-- One more place to come out again than to stay out.
		local least = if self.IsFolded then Tune.ROOM_LEAST + 1 else Tune.ROOM_LEAST
		self.HasRoom = not isCrowded and Ring.HasRoom(self.Ring, state.Others, least)
	elseif motion.Still == 0 and (not self.IsFolded or (#state.Others == 0 and motion.Run.Value > 0.6)) then
		-- On the move they follow the way walked, which is floor however narrow.
		self.HasRoom = true
	end

	return not self.HasRoom
end

-- Out of the T-Rex's mouth, to `land`; he is thrown back by it.
local function spit(self: Types.TTroupe, toy: Types.TToy, land: "On" | "Floor", air: number, high: number, kick: number)
	local rex = self.Toys[1]
	toy.Drawn = Flights.MouthOf(rex)
	Toy.Show(self, toy, true)
	toy.Part.Parent = self.Folder
	Flights.Fly(toy, land, air, high)
	Toy.Sound(self, "Spit", toy.Name)
	rex.Rock.Speed -= kick
end

-- Climbing on, one toy at a time.
local function climb(self: Types.TTroupe, clock: number, state: Types.TState)
	local toys = self.Toys
	local rex = toys[1]
	-- He is the last on, so whoever has no seat can still be snapped up where he stands.
	local isLeft = false
	for index = 2, #toys do
		local toy = toys[index]
		local hasSeat = state.Seats[toy.Name] ~= nil
		if toy.Is == "Fly" then
			if toy.Land ~= "On" then isLeft = true end
			continue
		end
		if hasSeat and toy.Is == "Floor" then
			Flights.Fly(toy, "On", Tune.CLIMB_AIR, 1.5)
			Toy.Sound(self, "On", toy.Name)
		elseif hasSeat and toy.Is == "In" and rex.Is == "On" then
			-- A seat is free again, or they came back with their player.
			spit(self, toy, "On", Tune.CLIMB_AIR, 1.2, 3)
		elseif not hasSeat and toy.Is ~= "In" and rex.Is ~= "Fly" then
			Flights.Fly(toy, "In", Tune.SNAP_AIR, 1.4)
			Toy.Sound(self, "Snap")
		else
			if not hasSeat and toy.Is ~= "In" then isLeft = true end
			continue
		end
		self.SendAt = clock + Tune.CLIMB_EVERY
		return
	end
	if rex.Is ~= "Floor" or isLeft then return end

	-- A crouch first, longer than a hop's: he is about to leap onto somebody.
	if not self.LeapAt then
		self.LeapAt = clock + Tune.CROUCH
		rex.Rock.Speed += 4.5
	elseif clock > self.LeapAt then
		self.LeapAt = nil
		Flights.Fly(rex, "On", Tune.MOUNT_AIR, 2.6)
		Toy.Sound(self, "On", rex.Name)
	end
end

-- Coming off: he goes first, the rest leap after him, and whoever waited in him is spat out once he stands.
local function comeOff(self: Types.TTroupe, clock: number)
	for index, toy in self.Toys do
		if toy.Is ~= "On" then continue end
		Flights.Fly(toy, "Floor", Tune.OFF_AIR, if index == 1 then 2.4 else 1.7)
		Toy.Sound(self, "Down", toy.Name)
		self.SendAt = clock + Tune.OFF_EVERY
		self.CheerIn = Tune.CHEER_AFTER_FIGHT
		return
	end
	if self.Toys[1].Is ~= "Floor" then return end
	for _, toy in self.Toys do
		if toy.Is ~= "In" then continue end
		spit(self, toy, "Floor", Tune.SPIT_AIR, 2.6, 5.5)
		self.SendAt = clock + Tune.SPIT_EVERY
		self.CheerIn = Tune.CHEER_AFTER_FIGHT
		return
	end
end

-- Down or hidden: put away at once under whatever hides the body; they come back out of the T-Rex.
local function putAway(self: Types.TTroupe, dt: number)
	if self.Light then Kit.Shine(self.Light, 0, dt) end
	if self.IsGone then return end
	self.IsGone = true
	for _, toy in self.Toys do
		toy.Part.Parent = nil
		toy.Is = "In"
	end
end

-- Back with the body: he drops onto the shoulder from over it, the rest inside him.
local function comeBack(self: Types.TTroupe, root: CFrame)
	self.IsGone = false
	local rex = self.Toys[1]
	rex.Drawn = root * CFrame.new(-1.5, Tune.DROP_FROM * self.Scale, 0.5)
	Toy.Show(self, rex, true)
	rex.Part.Parent = self.Folder
	Flights.Fly(rex, "On", Tune.DROP_AIR, 0.5)
end

local function setFolded(self: Types.TTroupe, isFolded: boolean, clock: number)
	self.IsFolded = isFolded
	self.SendAt, self.LeapAt = clock, nil
	self.HasGathered = true
	self.CheerIn, self.FlashAt = Tune.CHEER_AFTER_MOVE, nil
	for _, toy in self.Toys do
		toy.CheerAt = nil
	end
end

-- Puts the ring's middle where the wearer stands: looked for under them while they are off it.
local function findFloor(self: Types.TTroupe, motion: Kit.TMotion, state: Types.TState)
	local ring = self.Ring
	local under = Kit.Feet(motion.Root, self.Scale)
	if not motion.IsAir and not state.IsCarried then
		ring.Floor = under
		return
	end

	-- With nobody on it nor on the way to it, and no light, the host's own look, a few times a second, will do in the
	-- air.
	local isIdle = self.IsRiding and self.Glow == 0 and motion.IsAir and (state.IsFight or state.IsCarried)
	local y = if isIdle then state.FloorY else (Kit.Floor(under, under.Y))
	ring.Floor = Vector3.new(under.X, y or ring.Floor.Y, under.Z)
end

-- Whether the wearer is off and the toys after them, or stands and they gather round.
local function follow(self: Types.TTroupe, motion: Kit.TMotion)
	local ring = self.Ring
	self.IsGoing = motion.Pace > Hops.MOVING or motion.IsAir and not self.HasGathered
	if self.IsGoing then
		self.HasGathered = false
		if not self.IsFolded then self.CheerIn = math.max(self.CheerIn, Tune.CHEER_AFTER_MOVE) end
		return
	end
	ring.Centre = ring.Floor
	if self.HasGathered or motion.Still <= 0.05 then return end

	-- The ring is taken up from where the first of them comes in.
	self.HasGathered = true
	local lead = self.Toys[1].To - ring.Floor
	ring.Turn = math.atan2(lead.X, lead.Z)
end

-- Every few seconds that all of them stand round their wearer, they jump for joy one after another and the floor
-- flashes.
local function cheer(self: Types.TTroupe, clock: number, dt: number)
	local isWhole = not self.IsFolded
	for _, toy in self.Toys do
		if toy.Is ~= "Floor" then isWhole = false end
	end
	if isWhole then
		self.CheerIn -= dt
	end
	local wasCheering = self.IsCheering
	self.IsCheering = isWhole and self.CheerIn < 0
	if self.CheerIn < -Tune.CHEER_SECONDS then self.CheerIn = Tune.CHEER_EVERY end
	if self.IsCheering and self.HasGathered and not wasCheering then
		self.IsCheerHeard, self.IsCheerOwed = self.IsCheerOwed, false
		local starts = clock + Tune.CHEER_WAIT
		for index, toy in self.Toys do
			toy.CheerAt = starts + (index - 1) * Tune.CHEER_WAVE
			toy.Cheers = 0
		end
		self.FlashAt = starts + #self.Toys * Tune.CHEER_WAVE + 0.3
	end
	if not self.FlashAt or clock <= self.FlashAt then return end

	self.FlashAt = nil
	if self.IsCheerHeard then Toy.Sound(self, "Flash") end
	-- The low form has no light, and nothing carries its flash.
	if not self.Light then return end
	Kit.Throw(self.Spot, "Floor", 1)
	self.Light.Pulse = 1
end

-- A jump's landing knocks them all off the floor.
local function bounce(self: Types.TTroupe)
	for _, toy in self.Toys do
		if toy.Is ~= "Floor" or toy.At >= 0 then continue end
		Hops.Hop(toy, toy.To, toy.ToUp, toy.ToYaw, 0.9 / toy.Weight, 0.32, 0.12)
		toy.At = 0
	end
end

local function shine(self: Types.TTroupe, light: Kit.TLight, dt: number)
	local glow = if self.IsFolded then 0 else 1
	if self.Glow ~= glow then
		self.Glow += math.clamp(glow - self.Glow, -Tune.GLOW_SPEED * dt, Tune.GLOW_SPEED * dt)
	end
	if self.Glow == 0 and light.Lit == 0 then return end
	local floor = self.Ring.Floor
	if floor ~= self.MiddleAt then
		self.MiddleAt = floor
		Kit.Put(self.Middle, CFrame.new(floor + Vector3.new(0, Tune.GLOW_HEIGHT, 0)))
	end
	Kit.Shine(light, self.Glow, dt)
end

function Motion.Step(self: Types.TTroupe, motion: Kit.TMotion, state: Types.TState, dt: number)
	if state.IsAway then
		putAway(self, dt)
		return
	end
	findFloor(self, motion, state)
	if self.IsGone then comeBack(self, motion.Root) end
	if not motion.IsAir then Ring.Tread(self.Ring) end

	local clock = motion.Clock
	if state.IsFight then self.IsCheerOwed = true end
	local isFolded = wantsFold(self, motion, state, dt)
	if isFolded ~= self.IsFolded then setFolded(self, isFolded, clock) end
	if clock >= self.SendAt then
		if isFolded then
			climb(self, clock, state)
		else
			self.LeapAt = nil
			comeOff(self, clock)
		end
	end
	follow(self, motion)
	cheer(self, clock, dt)
	if not self.IsCheering and self.HasGathered then
		self.Ring.Turn += Hops.TURN_SPEED * dt
	end
	if motion.HasLanded and self.HasGathered and not isFolded then bounce(self) end

	local isRiding = true
	for _, toy in self.Toys do
		if toy.Is == "Floor" then
			Hops.Step(self, toy, motion, state, dt)
		elseif toy.Is == "Fly" then
			Flights.Step(self, toy, motion, state, dt)
		elseif toy.Is == "On" then
			Riding.Step(self, toy, motion, state, dt)
		end
		if toy.Is == "Floor" or (toy.Is == "Fly" and toy.Land == "Floor") then isRiding = false end
	end
	self.IsRiding = isRiding

	if self.Light then shine(self, self.Light, dt) end
end

return Motion
