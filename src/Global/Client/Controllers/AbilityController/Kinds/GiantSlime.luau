-- Giant Slime as every client sees it (Utils/giantSlimeFx, slimelings): the slime falling onto its caster, riding with
-- them inside, the monsters it swallows drawn into it (Bodies.Fly: the four seen float in its rooms, the rest are gone
-- once they are in) and flung out as it bursts. The caster's own client runs the body: it goes by hops (GiantSlimeCore)
-- where the keys say, or where they look, turned only so fast, held off walls by its own width, its root floating in the
-- jelly. Their view stays their own yaw and pitch: a seat (CameraController.Seat) whose point, distance and shoulder are
-- each on one spring from the press until they stand on their feet again, so it never starts, stops or cuts.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local NetworkClasses = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkClasses)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local blasts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.blasts)
local flungBodies = require(script.Parent.Parent.Parent.Parent.Utils.flungBodies)
local fovPunch = require(script.Parent.Parent.Parent.Parent.Utils.fovPunch)
local giantSlimeFx = require(script.Parent.Parent.Parent.Parent.Utils.giantSlimeFx)
local slimelings = require(script.Parent.Parent.Parent.Parent.Utils.slimelings)
local springStep = require(script.Parent.Parent.Parent.Parent.Utils.springStep)
local GiantSlimeCore = require(ReplicatedStorage.GlobalShared.Core.GiantSlimeCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Bodies = require(script.Parent.Parent.Bodies)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local Steer = require(script.Parent.Parent.Steer)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkSlime = NetworkClasses.Server.GiantSlime

local SlimeTune = GiantSlimeCore.Tune
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local TAU = 2 * math.pi
local EMPOWERED_KINDS = table.freeze({ SlimeBall = true })
local random = Random.new()

local Tune = table.freeze({
	-- The room round a slime is felt with rays, LOOKS round and one up: this many a frame for the local one, one for the
	-- rest; a wall nearer than KEEP of its reach holds it off, pushing back PUSH studs a second a stud.
	LOOKS = 8,
	OWN_RAYS = 2,
	LOOK_UP = 2.6,
	LOOK_FAR = 22,
	ROOF_FAR = 100,
	KEEP = 0.88,
	PUSH = 7,
	-- The local body: how hard it is held to its height, and the most it goes up or down (studs a second); it is swept off
	-- its feet over LIFT_SECONDS. The floor under it is followed at FLOOR_RATE a second.
	CLIMB_PULL = 9,
	CLIMB_MOST = 90,
	LIFT_SECONDS = 0.45,
	FLOOR_RATE = 14,
	-- The way on over its own: thrown up this fast as it bursts, out of the top of it.
	POP_SPEED = 58,
	-- An R6 root stands this far over the floor.
	STAND = 3,
	-- The view: its point over the floor and its distance, in reaches (and studs), its shoulder; each on a spring (radians
	-- a second), the distance the slowest, so the slime grows into the picture before the lens gives it room.
	VIEW_RISE = 0.86,
	-- It starts at VIEW_FAR and VIEW_START of its first reach, and gives back a third of a stud for each it grows by
	-- (VIEW_BACK): the growth is seen.
	VIEW_FAR = 15,
	VIEW_START = 1.75,
	VIEW_BACK = 0.3,
	-- As it swells to burst, this much further: its whole face is the picture.
	VIEW_SWELL = 5,
	VIEW_SIDE = 0.6,
	-- Its point is at most this share of the way up to a roof (looking down from behind needs the rest), this far off a wall.
	VIEW_ROOF = 0.5,
	VIEW_WALL = 2,
	VIEW_FLAT = 26,
	VIEW_UP = 5,
	VIEW_RISE_RATE = 3.6,
	VIEW_FAR_RATE = 3.2,
	VIEW_SIDE_RATE = 3.2,
	-- Back to the player, slow enough to see what came out of the burst; let go once it is this near.
	BACK_RATE = 3.4,
	BACK_DONE = 0.35,
	BACK_MOST = 3,
	-- Rock behind it: in fast, out slowly, this far clear of it.
	CLEAR_IN = 16,
	CLEAR_OUT = 2.6,
	CLEAR_STUDS = 1.4,
	-- The lens: wider as it falls, a little for the ride, wider again as it swells, shut on the burst.
	FALL_FOV = 11,
	FALL_FOV_SECONDS = 0.4,
	RIDE_FOV = 5,
	RIDE_FOV_SECONDS = 0.3,
	SWELL_FOV = 13,
	SWELL_FOV_SECONDS = 0.55,
	BURST_FOV_SECONDS = 0.13,
	-- What everybody near feels: magnitude, seconds, in full within, none past.
	LAND_SHAKE = 5.4,
	LAND_SECONDS = 0.75,
	LAND_NEAR = 34,
	LAND_REACH = 240,
	HOP_SHAKE = 1.15,
	HOP_SHAKE_SECONDS = 0.26,
	HOP_NEAR = 26,
	HOP_REACH = 90,
	BURST_SHAKE = 6.4,
	BURST_SECONDS = 0.85,
	BUMP_SHAKE = 2.4,
	BUMP_SHAKE_SECONDS = 0.35,
	POP_SHAKE = 0.9,
	-- The caster's pad.
	LAND_BUZZ = 1,
	HOP_BUZZ = 0.35,
	GULP_BUZZ = 0.5,
	BUZZ_SECONDS = 0.12,
	BIG_BUZZ_SECONDS = 0.4,
	-- The swell's own tremble in the view, every so often.
	TREMBLE_EVERY = 0.12,
	TREMBLE_SHAKE = 1.6,
	-- A swallowed body: how it is held in its room, what it tumbles at (turns a second), and its middle over its feet.
	MEAL_OMEGA = 8,
	MEAL_DAMP = 0.32,
	MEAL_TURN = 0.11,
	MEAL_BOB = 0.45,
	MEAL_MIDDLE = 2.6,
	-- Its own colour laid over it while it is inside: how much deeper than it is, and how see-through.
	LIT_DEEP = 1.25,
	LIT_CLEAR = 0.5,
	-- In front within this (the cosine) it goes in by the mouth, else through the skin.
	MOUTH_COS = 0.35,
	-- Flung out of the burst: up, out, falling at, for at most.
	FLING_UP = NumberRange.new(34, 60),
	FLING_OUT = NumberRange.new(16, 44),
	FLING_FALL = 120,
	FLING_SECONDS = 1.1,
	-- Food is looked for this often, this far ahead of its skin.
	HUNGRY_EVERY = 0.12,
	HUNGRY_AHEAD = 3.5,
	HUNGRY_ROUND = 5,
	-- What the burst kills is thrown out of a blast this far under it.
	BLAST_UNDER = 3,
	-- A clump swallowed or digested in one go is heard as one: at most a sound of each this often.
	CUE_GAP = 0.12,
	-- The unseen in it are made ready to be seen this many a second from the moment it swells: all of them before it bursts,
	-- never all in one frame.
	READY_RATE = 120,
	-- The caster's own, drawn as they press, goes again when the server has said nothing of it for this long and
	-- CONFIRM_TRIPS of their round trips more (a cast it refused).
	CONFIRM = 1.2,
	CONFIRM_TRIPS = 2,
	-- One whose end never came is dropped this long past its time.
	LOST_SECONDS = 4,
	FADE = 0.3,
})

type TMeal = {
	Id: number,
	From: Vector3,
	Turn: CFrame,
	Axis: Vector3,
	Age: number,
	Slot: number?,
	ByMouth: boolean,
	HasEntered: boolean,
	At: Vector3,
	Speed: Vector3,
	IsFlung: boolean,
	-- Put by (Bodies.Stow): in it and not seen.
	IsAway: boolean,
	Frame: CFrame?,
	Drawn: CFrame?,
}

type TSlime = {
	CasterId: number,
	Model: Model,
	Root: BasePart,
	-- The GameClock it lands, and by which its end must have come.
	LandsAt: number,
	OverAt: number,
	HasLanded: boolean,
	IsSwelling: boolean,
	Reach: number,
	Floor: number,
	Way: Vector3,
	Walls: { number },
	Roof: number,
	Look: number,
	Pressed: { number },
	Meals: { [number]: TMeal },
	Slots: { [number]: number },
	HungryAt: number,
	IsHungry: boolean,
	Loop: Sound?,
	-- The GameClock its next gulp and its next digesting may be heard.
	GulpAt: number,
	DigestAt: number,
}

-- The local player's own: what their client runs the body on.
type TOwn = {
	Slime: TSlime,
	Root: BasePart,
	Humanoid: Humanoid,
	Ability: TData.TAbility,
	StartAt: number,
	-- The GameClock the server's word of it must have come by, nil once it has.
	ConfirmBy: number?,
	Stand: number,
	-- Where it is in its hop, its height told last (for its speed), how far it is up into the jelly.
	Phase: number,
	Height: number?,
	Lift: number,
	-- Thrown back off something until then.
	BounceUntil: number,
	Bounce: Vector3,
	TrembleAt: number,
}

-- The view through it: each part's value, speed and goal, the seat it is written to, and where it is on its way back.
type TView = {
	Seat: CameraController.TSeatView,
	Point: Vector3,
	PointSpeed: Vector3,
	Rise: number,
	RiseSpeed: number,
	Far: number,
	FarSpeed: number,
	Side: Vector3,
	SideSpeed: Vector3,
	-- How far it may go back before rock, and as last felt.
	Clear: number,
	ClearWanted: number,
	-- The player's own, given back at the end.
	OwnFar: number,
	OwnSide: Vector3,
	ReturnAge: number?,
	-- The slime's reach as it began.
	Start: number,
}

local GiantSlime = {}

local slimes: { [number]: TSlime } = {}
-- Bodies flung out of a burst, on their way down.
local flung: { [number]: TMeal } = {}
local own: TOwn? = nil
local view: TView? = nil

local function flat(value: Vector3): Vector3
	return Vector3.new(value.X, 0, value.Z)
end

local function sight(origin: Vector3, direction: Vector3): (RaycastResult?, number)
	local look = Local.Sight
	if not look then return nil, direction.Magnitude end
	return look(origin, direction)
end

-- ================================================================ The meals

local function driverOf(meal: TMeal): () -> (CFrame?, CFrame?)
	return function()
		return meal.Frame, meal.Drawn
	end
end

-- Where one in it and not seen is, for whatever is told of a hit on it: nowhere anybody looks.
local PARKED = CFrame.new(0, -420, 0)

-- A meal's frames for its middle at `at`, turned `turn`: its feet's, and how it is drawn.
local function place(meal: TMeal, at: Vector3, turn: CFrame)
	meal.At = at
	meal.Frame = CFrame.new(at - UP * Tune.MEAL_MIDDLE)
	meal.Drawn = (turn.Rotation + at) * CFrame.new(0, -Tune.MEAL_MIDDLE, 0)
end

local function forget(slime: TSlime, meal: TMeal)
	slime.Meals[meal.Id] = nil
	local slot = meal.Slot
	if slot and slime.Slots[slot] == meal.Id then slime.Slots[slot] = nil end
end

-- Seen through blue jelly a body greys: in it, it wears its own colour lifted (Bodies.HueOf), and out of it none.
local function light(id: number, isLit: boolean)
	local hue = if isLit then Bodies.HueOf(id) else nil
	if not hue then
		Bodies.SetTint(id, nil)
		return
	end
	local h, s, _ = hue:ToHSV()
	Bodies.SetTint(id, Color3.fromHSV(h, math.min(s * Tune.LIT_DEEP, 1), 1), Tune.LIT_CLEAR)
end

-- It is any body again, from where it is drawn.
local function letGo(meal: TMeal)
	light(meal.Id, false)
	Bodies.Swallow(meal.Id, false)
	Bodies.Fly(meal.Id, nil)
	Bodies.Stow(meal.Id, nil)
	flungBodies.Hold(meal.Id, false)
end

local function letAllGo(slime: TSlime)
	for _, meal in slime.Meals do
		letGo(meal)
	end
	table.clear(slime.Meals)
	table.clear(slime.Slots)
end

local function swallow(slime: TSlime, ids: { number })
	local frame = giantSlimeFx.FrameOf(slime.CasterId)
	if not frame then return end
	for _, id in ids do
		local at = Bodies.GetCFrame(id)
		if not at or slime.Meals[id] then continue end
		local slot: number? = nil
		for index = 1, SlimeTune.SEEN_MOST do
			if slime.Slots[index] then continue end
			slot = index
			slime.Slots[index] = id
			break
		end
		local away = flat(at.Position - frame.Position)
		local from = at.Position + UP * Tune.MEAL_MIDDLE
		local meal: TMeal = {
			Id = id,
			From = from,
			Turn = at.Rotation,
			Axis = random:NextUnitVector(),
			Age = 0,
			Slot = slot,
			ByMouth = away.Magnitude > 1 and away.Unit:Dot(frame.LookVector) > Tune.MOUTH_COS,
			HasEntered = false,
			At = from,
			Speed = Vector3.zero,
			IsFlung = false,
			IsAway = false,
			Frame = nil,
			Drawn = nil,
		}
		place(meal, from, meal.Turn)
		slime.Meals[id] = meal
		-- Still falling out of another's burst here: it is this one's now.
		flung[id] = nil
		flungBodies.Hold(id, true)
		Bodies.Swallow(id, true)
		Bodies.Fly(id, driverOf(meal))
	end
end

-- One frame of what is in `slime`: drawn in over a beat, then floating in its room or gone from sight.
local function stepMeals(slime: TSlime, dt: number)
	local casterId = slime.CasterId
	local frame = giantSlimeFx.FrameOf(casterId)
	local reach = giantSlimeFx.ReachOf(casterId)
	if not frame or not reach or next(slime.Meals) == nil then return end
	local middle = frame.Position + UP * reach * 0.6
	local mouth = giantSlimeFx.Mouth(casterId)
	local entered, enteredAt, enteredWay = 0, nil :: Vector3?, Vector3.zero
	local readies = if slime.IsSwelling then math.ceil(Tune.READY_RATE * dt) else 0

	for _, meal in slime.Meals do
		meal.Age += dt
		if meal.IsAway then
			if readies > 0 then
				readies -= 1
				meal.IsAway = false
				Bodies.Stow(meal.Id, "Ready")
			end
			continue
		end
		local slot = meal.Slot
		local room = if slot then giantSlimeFx.Inside(casterId, slot) else nil
		local goal = if room then room.Position else middle
		local spin = CFrame.fromAxisAngle(meal.Axis, meal.Age * TAU * Tune.MEAL_TURN)
		local share = meal.Age / SlimeTune.GULP_SECONDS
		if share < 1 then
			-- Slow to come off its feet, then all at once: through the mouth, or the skin where it stood.
			local eased = share * share * (3 - 2 * share)
			local away = flat(meal.From - frame.Position)
			local skin = frame.Position
				+ (if away.Magnitude > 0.1 then away.Unit else frame.LookVector) * reach * 0.9
				+ UP * reach * 0.45
			local by = if meal.ByMouth and mouth then mouth.Position else skin
			local first, second = meal.From:Lerp(by, eased), by:Lerp(goal, eased)
			local before = meal.At
			place(meal, first:Lerp(second, eased), meal.Turn * CFrame.fromAxisAngle(meal.Axis, eased * 2.4))
			meal.Speed = (meal.At - before) / dt
			if not meal.HasEntered and eased > 0.5 then
				meal.HasEntered = true
				entered += 1
				enteredAt = by
				light(meal.Id, true)
				enteredWay += if meal.ByMouth then frame.LookVector else (skin - middle) * FLAT / reach
			end
			continue
		end
		if not slot or not room then
			if meal.Drawn then light(meal.Id, false) end
			meal.Frame, meal.Drawn = PARKED, nil
			if not slot and not slime.IsSwelling then
				meal.IsAway = true
				Bodies.Stow(meal.Id, "Away")
			end
			continue
		end

		-- In the jelly it lags whatever the jelly does, and never comes out of it.
		local bob = UP * math.sin(meal.Age * 2.1 + slot * 1.7) * Tune.MEAL_BOB
		local at, speed = springStep(meal.At, meal.Speed, goal + bob, Tune.MEAL_OMEGA, Tune.MEAL_DAMP, dt)
		local off = at - goal
		local most = reach * 0.2
		if off.Magnitude > most then
			at = goal + off.Unit * most
			speed *= 0.8
		end
		meal.Speed = speed
		place(meal, at, room.Rotation * spin)
	end

	if entered == 0 or not enteredAt then return end
	local way = if enteredWay.Magnitude > 0.01 then enteredWay.Unit else frame.LookVector
	giantSlimeFx.Gulp(casterId, enteredAt, way, entered)
	local now = TimeCore.GameClock
	if now < slime.GulpAt then return end
	slime.GulpAt = now + Tune.CUE_GAP
	Cues.Play("GiantSlimeGulp", enteredAt)
	if casterId == Local.Id then GamepadController.Rumble(Tune.GULP_BUZZ, Tune.BUZZ_SECONDS) end
end

-- Everything in `slime` is thrown out of it as it bursts, a body again: what the blow kills falls from there.
local function flingAll(slime: TSlime, at: Vector3, reach: number)
	local index, count = 0, 0
	for _ in slime.Meals do
		count += 1
	end
	for id, meal in slime.Meals do
		index += 1
		local turn = index * 2.4
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		local from = at + out * reach * 0.6 * math.sqrt(index / count) + UP * reach * random:NextNumber(0.35, 1)
		place(meal, from, meal.Turn)
		meal.Speed = out * random:NextNumber(Tune.FLING_OUT.Min, Tune.FLING_OUT.Max)
			+ UP * random:NextNumber(Tune.FLING_UP.Min, Tune.FLING_UP.Max)
		meal.IsFlung = true
		light(id, false)
		meal.Age = 0
		Bodies.Swallow(id, false)
		Bodies.Stow(id, nil)
		flung[id] = meal
	end
	table.clear(slime.Meals)
	table.clear(slime.Slots)
end

local function stepFlung(dt: number)
	for id, meal in flung do
		meal.Age += dt
		meal.Speed -= UP * Tune.FLING_FALL * dt
		local at = meal.At + meal.Speed * dt
		local floor = if meal.Speed.Y < 0 then giantSlimeFx.Floor(at) else nil
		local isDown = floor ~= nil and at.Y - Tune.MEAL_MIDDLE <= floor.Y
		if isDown or meal.Age > Tune.FLING_SECONDS then
			flung[id] = nil
			Bodies.Fly(id, nil)
			flungBodies.Hold(id, false)
			continue
		end
		place(meal, at, meal.Turn * CFrame.fromAxisAngle(meal.Axis, meal.Age * 7))
	end
end

-- ================================================================ The slime's room

-- `rays` more looks at the room round it.
local function feel(slime: TSlime, rays: number)
	local from = slime.Root.Position
	from = Vector3.new(from.X, slime.Floor + Tune.LOOK_UP, from.Z)
	for _ = 1, rays do
		local look = slime.Look
		slime.Look = look % (Tune.LOOKS + 1) + 1
		if look > Tune.LOOKS then
			local hit, far = sight(from, UP * Tune.ROOF_FAR)
			slime.Roof = if hit then far + Tune.LOOK_UP else math.huge
			continue
		end
		local angle = (look - 1) / Tune.LOOKS * TAU
		local hit, far = sight(from, Vector3.new(math.cos(angle), 0, math.sin(angle)) * Tune.LOOK_FAR)
		slime.Walls[look] = if hit then far else math.huge
	end
end

-- How far the walls press each side of it in (front, back, left, right), as it faces.
local function press(slime: TSlime, reach: number): { number }
	local pressed = slime.Pressed
	pressed[1], pressed[2], pressed[3], pressed[4] = 0, 0, 0, 0
	local frame = giantSlimeFx.FrameOf(slime.CasterId)
	if not frame then return pressed end
	local look, left = frame.LookVector, -frame.RightVector
	for index, far in slime.Walls do
		local inset = reach - far
		if inset <= 0 then continue end
		local angle = (index - 1) / Tune.LOOKS * TAU
		local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local ahead, side = way:Dot(look) * inset, way:Dot(left) * inset
		pressed[1] = math.max(pressed[1], ahead)
		pressed[2] = math.max(pressed[2], -ahead)
		pressed[3] = math.max(pressed[3], side)
		pressed[4] = math.max(pressed[4], -side)
	end
	return pressed
end

local function lookForFood(slime: TSlime, now: number, reach: number)
	if now < slime.HungryAt then return end
	slime.HungryAt = now + Tune.HUNGRY_EVERY
	slime.IsHungry = false
	local frame = giantSlimeFx.FrameOf(slime.CasterId)
	if not frame or slime.IsSwelling then return end
	local ahead = frame.Position + slime.Way * (reach + Tune.HUNGRY_AHEAD)
	for _, id in Bodies.IdsNear(ahead, Tune.HUNGRY_ROUND) do
		if slime.Meals[id] then continue end
		slime.IsHungry = true
		return
	end
end

-- ================================================================ The view

local function openView(root: BasePart, start: number)
	local camera = Workspace.CurrentCamera
	local frame = CameraController.AimCFrame
	if (frame.Position - camera.CFrame.Position).Magnitude > 20 then frame = camera.CFrame end
	local point = root.Position + UP * 1.5
	local off = frame.Rotation:Inverse() * (frame.Position - point)
	local far = math.max(off.Z, 0.5)
	local made: TView
	made = {
		Seat = {
			Focus = function(): Vector3
				return made.Point + UP * made.Rise
			end,
			Offset = Vector3.new(off.X, off.Y, 0),
			-- The seat pins the player's zoom at this: never under first person's.
			Distance = math.max(far, 6),
			Clear = function(from: Vector3, back: Vector3, distance: number): number
				local hit, free = sight(from, back * (distance + Tune.LOOK_FAR))
				local wanted = if hit then math.max(free - Tune.CLEAR_STUDS, 1) else distance + Tune.LOOK_FAR
				if made.Clear < 0 then made.Clear = wanted end
				made.ClearWanted = wanted
				return math.min(distance, made.Clear)
			end,
		},
		Point = root.Position,
		PointSpeed = root.AssemblyLinearVelocity,
		Rise = 1.5,
		RiseSpeed = 0,
		Far = far,
		FarSpeed = 0,
		Side = Vector3.new(off.X, off.Y, 0),
		SideSpeed = Vector3.zero,
		Clear = -1,
		ClearWanted = math.huge,
		OwnFar = far,
		OwnSide = Vector3.new(off.X, off.Y, 0),
		ReturnAge = nil,
		Start = start,
	}
	view = made
	CameraController.Seat(made.Seat)
	made.Seat.Distance = far
end

local function closeView()
	if not view then return end
	view = nil
	CameraController.Seat(nil)
end

-- One frame of it: after the slime while it lasts (`reach`), then back onto the player's own.
local function stepView(dt: number, root: BasePart?, reach: number?, floor: number, roof: number)
	local mine = view
	if not mine then return end
	if not root then
		closeView()
		return
	end
	local isBack = reach == nil
	local base = root.Position
	-- On the slime the point stands on its floor (its hops are the picture's, not the lens's); after it, on the body.
	local height = if reach then floor + Tune.STAND else base.Y
	local rise = if reach then reach * Tune.VIEW_RISE - Tune.STAND else 1.5
	local far = if reach
		then Tune.VIEW_FAR + mine.Start * Tune.VIEW_START + (reach - mine.Start) * Tune.VIEW_BACK + (if own
				and own.Slime.IsSwelling
			then Tune.VIEW_SWELL
			else 0)
		else mine.OwnFar
	local side = if reach then Vector3.new(reach * Tune.VIEW_SIDE, 0, 0) else mine.OwnSide
	local quick = if isBack then Tune.BACK_RATE else nil
	if reach then
		-- Its point stays in the room the slime is in: under the roof, short of a wall on its shoulder.
		rise = math.min(rise, roof * Tune.VIEW_ROOF - Tune.STAND)
		local from = Vector3.new(base.X, floor + Tune.STAND, base.Z)
		local right = flat(Workspace.CurrentCamera.CFrame.RightVector)
		if right.Magnitude > 1e-3 then
			local hit, free = sight(from, right.Unit * (side.X + Tune.VIEW_WALL))
			if hit then side = Vector3.new(math.max(free - Tune.VIEW_WALL, 0), 0, 0) end
		end
	end

	local across, acrossSpeed = springStep(flat(mine.Point), flat(mine.PointSpeed), flat(base), Tune.VIEW_FLAT, 1, dt)
	local high, highSpeed =
		springStep(mine.Point.Y, mine.PointSpeed.Y, height, if isBack then 9 else Tune.VIEW_UP, 1, dt)
	mine.Point, mine.PointSpeed = across + UP * high, acrossSpeed + UP * highSpeed
	mine.Rise, mine.RiseSpeed = springStep(mine.Rise, mine.RiseSpeed, rise, quick or Tune.VIEW_RISE_RATE, 1, dt)
	mine.Far, mine.FarSpeed = springStep(mine.Far, mine.FarSpeed, far, quick or Tune.VIEW_FAR_RATE, 1, dt)
	mine.Side, mine.SideSpeed = springStep(mine.Side, mine.SideSpeed, side, quick or Tune.VIEW_SIDE_RATE, 1, dt)
	local wanted = mine.ClearWanted
	if wanted < math.huge and mine.Clear >= 0 then
		local rate = if wanted < mine.Clear then Tune.CLEAR_IN else Tune.CLEAR_OUT
		mine.Clear += (wanted - mine.Clear) * (1 - math.exp(-rate * dt))
	end
	mine.Seat.Offset = mine.Side
	mine.Seat.Distance = math.max(mine.Far, 0.5)
	if not isBack then return end

	local age = (mine.ReturnAge or 0) + dt
	mine.ReturnAge = age
	local left = math.abs(mine.Far - far) + (mine.Side - side).Magnitude + math.abs(mine.Rise - rise)
	if left < Tune.BACK_DONE or age > Tune.BACK_MOST then closeView() end
end

-- ================================================================ The local body

-- The keys have the body back.
local function endOwn()
	local mine = own
	if not mine then return end
	own = nil
	Steer.Run(nil)
	fovPunch.Hold("GiantSlime", 0, Tune.BURST_FOV_SECONDS)
	Local.UltimateUntil = 0
	Local.EmpoweredUntil = 0
	Local.EmpoweredKinds = nil
end

-- The way the player wants to go: the keys, or where they look.
local function steered(): Vector3?
	local keys = Steer.Keys
	if keys.Magnitude > 0.15 then return keys.Unit end
	local look = flat(Workspace.CurrentCamera.CFrame.LookVector)
	return if look.Magnitude > 1e-3 then look.Unit else nil
end

-- `velocity` held off the walls it is near, and inside the place its abilities are for.
local function held(slime: TSlime, velocity: Vector3, reach: number): Vector3
	local keep = reach * Tune.KEEP
	for index, far in slime.Walls do
		if far >= keep then continue end
		local angle = (index - 1) / Tune.LOOKS * TAU
		local toWall = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local into = velocity:Dot(toWall)
		if into > 0 then
			velocity -= toWall * into
		end
		velocity -= toWall * math.min((keep - far) * Tune.PUSH, 22)
	end

	local within = Local.IsWithin
	if not within or velocity.Magnitude < 0.1 then return velocity end
	local at = slime.Root.Position
	local function isIn(by: Vector3): boolean
		return within(at + by.Unit * reach)
	end
	if isIn(velocity) or not within(at) then return velocity end
	local along, across = Vector3.new(velocity.X, 0, 0), Vector3.new(0, 0, velocity.Z)
	if along.Magnitude > 0.1 and isIn(along) then return along end
	if across.Magnitude > 0.1 and isIn(across) then return across end
	return Vector3.zero
end

local function landHere(slime: TSlime, blow: number)
	if slime.HasLanded then return end
	slime.HasLanded = true
	local at = Vector3.new(slime.Root.Position.X, slime.Floor, slime.Root.Position.Z)
	giantSlimeFx.Land(slime.CasterId, at, blow)
	blasts.Add(at - UP * Tune.BLAST_UNDER, blow * 1.2)
	Cues.Play("GiantSlimeLand", at)
	Cues.ShakeBy(at, Tune.LAND_SHAKE, Tune.LAND_SECONDS, Tune.LAND_NEAR, Tune.LAND_REACH)
	slime.Loop = Cues.Loop("GiantSlimeRide", slime.Root)
	if slime.CasterId ~= Local.Id or not own then return end
	fovPunch.Hold("GiantSlime", Tune.RIDE_FOV, Tune.RIDE_FOV_SECONDS)
	GamepadController.Rumble(Tune.LAND_BUZZ, Tune.BIG_BUZZ_SECONDS)
end

-- One frame of the local body in it: held where it stands as it falls, then on by hops. Returns how high it hops now.
local function runOwn(mine: TOwn, now: number, dt: number): number
	local slime, root = mine.Slime, mine.Root
	if mine.Humanoid.Health <= 0 or root.Anchored or not root.Parent then
		endOwn()
		return 0
	end
	if not slime.HasLanded then
		Steer.Run(slime.Way, 0)
		return 0
	end

	local reach = giantSlimeFx.ReachOf(slime.CasterId) or slime.Reach
	local period, high = GiantSlimeCore.Hop(reach)
	-- Under a roof it only creeps.
	high = math.clamp(slime.Roof - reach * 1.1, 0, high)
	local isBouncing = now < mine.BounceUntil
	local before = mine.Phase
	local phase = before + dt / period
	-- Swelling, it comes down from the hop it is in and stays.
	if slime.IsSwelling and (phase >= 1 or before < SlimeTune.HOP_GROUND) then phase = 0 end
	mine.Phase = phase % 1
	local up, pace = GiantSlimeCore.HopAt(mine.Phase)

	local wanted = steered()
	if wanted and not isBouncing then
		local way = slime.Way
		local turn = math.atan2(way.X * wanted.Z - way.Z * wanted.X, way:Dot(wanted))
		-- Eased as it comes round: never a corner.
		local most = math.rad(SlimeTune.TURN_DEG) * math.clamp(math.abs(turn) / 0.7, 0.15, 1) * dt
		local by = math.clamp(turn, -most, most)
		local cos, sin = math.cos(by), math.sin(by)
		slime.Way = Vector3.new(way.X * cos - way.Z * sin, 0, way.X * sin + way.Z * cos).Unit
	end

	local speed = (mine.Ability.Speed or 26) * pace
	if slime.IsSwelling then
		speed *= if up > 0 then 0.6 else 0
	end
	local velocity = slime.Way * speed
	if isBouncing then velocity = mine.Bounce * ((mine.BounceUntil - now) / SlimeTune.BOUNCE_SECONDS) end
	velocity = held(slime, velocity, reach)
	local fast = velocity.Magnitude
	Steer.Run(slime.Way, 0)
	if fast > 0.3 then
		Steer.Way, Steer.Pace = velocity / fast, Steer.PaceOf(fast)
	end

	-- Swept up into the jelly, then up and down with it.
	mine.Lift = math.min(mine.Lift + dt / Tune.LIFT_SECONDS, 1)
	local lifted = mine.Lift * mine.Lift * (3 - 2 * mine.Lift)
	local room = if slime.Roof < math.huge then math.max(slime.Roof - 5.6, 0) else math.huge
	local over = math.min(GiantSlimeCore.Float(reach) * lifted + up * high, room)
	local height = slime.Floor + mine.Stand + over
	local climb = (height - root.Position.Y) * Tune.CLIMB_PULL
	local last = mine.Height
	if last then
		climb += (height - last) / dt
	end
	mine.Height = height
	climb = math.clamp(climb, -Tune.CLIMB_MOST, Tune.CLIMB_MOST)
	local moving = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(moving.X, climb * TimeCore.TimeScale, moving.Z)

	if slime.IsSwelling and now >= mine.TrembleAt then
		mine.TrembleAt = now + Tune.TREMBLE_EVERY
		CameraController.Shake(Tune.TREMBLE_SHAKE, Cues.SHAKE_ROUGHNESS, Tune.TREMBLE_EVERY * 1.6)
		GamepadController.Rumble(Tune.GULP_BUZZ, Tune.TREMBLE_EVERY)
	end
	return up * high
end

-- ================================================================ Its life

local function make(casterId: number, reach: number, seconds: number, falls: number): TSlime?
	local model = Cues.ModelOf(casterId)
	local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
	if not model or not root or not root:IsA("BasePart") then return nil end
	local floor = giantSlimeFx.Floor(root.Position)
	local look = flat(root.CFrame.LookVector)
	local now = TimeCore.GameClock
	local slime: TSlime = {
		CasterId = casterId,
		Model = model,
		Root = root,
		LandsAt = now + falls,
		OverAt = now + falls + seconds + SlimeTune.SWELL_SECONDS + Tune.LOST_SECONDS,
		HasLanded = falls <= 0,
		IsSwelling = false,
		Reach = reach,
		Floor = if floor then floor.Y else root.Position.Y - Tune.STAND,
		Way = if look.Magnitude > 1e-3 then look.Unit else Vector3.zAxis,
		Walls = table.create(Tune.LOOKS, math.huge),
		Roof = math.huge,
		Look = 1,
		Pressed = { 0, 0, 0, 0 },
		Meals = {},
		Slots = {},
		HungryAt = 0,
		IsHungry = false,
		Loop = nil,
		GulpAt = 0,
		DigestAt = 0,
	}
	slimes[casterId] = slime
	feel(slime, Tune.LOOKS + 1)
	return slime
end

local function hush(slime: TSlime)
	local loop = slime.Loop
	slime.Loop = nil
	if loop and loop.Parent then Cues.FadeOut(loop, Tune.FADE) end
end

local function drop(casterId: number)
	local slime = slimes[casterId]
	if not slime then return end
	slimes[casterId] = nil
	letAllGo(slime)
	hush(slime)
	giantSlimeFx.Leave(casterId)
	if casterId == Local.Id then endOwn() end
end

local function fall(casterId: number, reach: number, falls: number, seconds: number): TSlime?
	local slime = make(casterId, reach, seconds, falls)
	if not slime then return nil end
	local at = Vector3.new(slime.Root.Position.X, slime.Floor, slime.Root.Position.Z)
	giantSlimeFx.Drop(casterId, at, slime.Way, falls, reach, slime.Roof)
	Cues.PlayOnPart("GiantSlimeFall", slime.Root)
	return slime
end

local function swell(slime: TSlime, seconds: number)
	if slime.IsSwelling then return end
	slime.IsSwelling = true
	giantSlimeFx.Swell(slime.CasterId, seconds)
	Cues.PlayOnPart("GiantSlimeSwell", slime.Root)
	if slime.CasterId ~= Local.Id or not own then return end
	fovPunch.Hold("GiantSlime", Tune.SWELL_FOV, Tune.SWELL_FOV_SECONDS)
end

function GiantSlime.CastAhead(ability: TData.TAbility, root: BasePart, _: Vector3)
	local character = Local.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not humanoid or Local.Id == 0 then return end
	drop(Local.Id)
	local slime = fall(Local.Id, ability.Radius, SlimeTune.FALL_SECONDS, ability.Duration)
	if not slime then return end
	local now = TimeCore.GameClock
	own = {
		Slime = slime,
		Root = root,
		Humanoid = humanoid,
		Ability = ability,
		StartAt = now,
		ConfirmBy = now + Tune.CONFIRM + Tune.CONFIRM_TRIPS * Players.LocalPlayer:GetNetworkPing(),
		Stand = math.clamp(root.Position.Y - slime.Floor, 2, 7),
		Phase = 0,
		Height = nil,
		Lift = 0,
		BounceUntil = 0,
		Bounce = Vector3.zero,
		TrembleAt = 0,
	}
	local seconds = SlimeTune.FALL_SECONDS + ability.Duration
	Local.UltimateUntil = now + seconds
	Local.UltimateSeconds = seconds
	Local.EmpoweredUntil = now + seconds
	Local.EmpoweredCooldown = ability.EmpoweredCooldown or 0
	Local.EmpoweredKinds = EMPOWERED_KINDS
	fovPunch.Hold("GiantSlime", Tune.FALL_FOV, Tune.FALL_FOV_SECONDS)
	GamepadController.Rumble(Tune.HOP_BUZZ, Tune.BIG_BUZZ_SECONDS)
	if view then
		view.ReturnAge, view.Start = nil, slime.Reach
	else
		openView(root, slime.Reach)
	end
end

-- Pressed again: it swells to burst, ahead of the server's word.
function GiantSlime.Recast(_: TData.TAbility, _: BasePart, _: Vector3): boolean?
	local mine = own
	if not mine then return nil end
	local slime = mine.Slime
	if slime.IsSwelling or TimeCore.GameClock - slime.LandsAt < SlimeTune.RECAST_AFTER then return false end
	swell(slime, SlimeTune.SWELL_SECONDS)
	return true
end

-- One frame of `slime`, drawn where its caster is.
local function stepSlime(slime: TSlime, now: number, dt: number)
	local root = slime.Root
	if not root.Parent or now > slime.OverAt then
		drop(slime.CasterId)
		return
	end
	local mine = if own and own.Slime == slime then own else nil
	if mine and mine.ConfirmBy and now > mine.ConfirmBy then
		drop(slime.CasterId)
		return
	end
	local found = giantSlimeFx.Floor(root.Position - UP * 1)
	if found then
		slime.Floor += (found.Y - slime.Floor) * (1 - math.exp(-Tune.FLOOR_RATE * dt))
	end
	if not slime.HasLanded then
		if mine then runOwn(mine, now, dt) end
		-- Everybody lands it on their own clock: the server's word is only for who has none.
		if now >= slime.LandsAt then landHere(slime, slime.Reach + SlimeTune.LAND_PAST) end
		return
	end

	feel(slime, if mine then Tune.OWN_RAYS else 1)
	local reach = giantSlimeFx.ReachOf(slime.CasterId) or slime.Reach
	local hop: number
	if mine then
		hop = runOwn(mine, now, dt)
		if own ~= mine then return end
	else
		local velocity = flat(root.AssemblyLinearVelocity)
		if velocity.Magnitude > 5 then slime.Way = velocity.Unit end
		local over = root.Position.Y - slime.Floor - Tune.STAND * root.Size.Y / 2 - GiantSlimeCore.Float(reach)
		hop = if over > 0.35 then over else 0
	end
	lookForFood(slime, now, reach)
	giantSlimeFx.Place(slime.CasterId, {
		Base = Vector3.new(root.Position.X, slime.Floor, root.Position.Z),
		Hop = hop,
		Way = slime.Way,
		IsHungry = slime.IsHungry,
		Pressed = press(slime, reach),
		Roof = slime.Roof,
	}, dt)
	stepMeals(slime, dt)
end

function GiantSlime.Step(now: number, dt: number)
	if dt > 0 then
		for _, slime in slimes do
			stepSlime(slime, now, dt)
		end
		stepFlung(dt)
		slimelings.Step(dt)
		if view then
			local mine = own
			local character = Local.Character
			local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
			stepView(
				dt,
				if root and root:IsA("BasePart") then root else nil,
				if mine then mine.Slime.Reach else nil,
				if mine then mine.Slime.Floor else 0,
				if mine then mine.Slime.Roof else math.huge
			)
		end
	end
	giantSlimeFx.Step(dt, TimeCore.TimeScale)
end

function GiantSlime.SelfRemoving()
	if Local.Id ~= 0 then drop(Local.Id) end
	endOwn()
	closeView()
end

-- ================================================================ What it is told

giantSlimeFx.OnCue = function(casterId: number, cue: giantSlimeFx.TCue, at: Vector3, size: number)
	if cue == "Launch" then
		Cues.Play("GiantSlimeLeap", at)
		return
	end
	Cues.Play("GiantSlimeHop", at)
	Cues.ShakeBy(at, Tune.HOP_SHAKE * size, Tune.HOP_SHAKE_SECONDS, Tune.HOP_NEAR, Tune.HOP_REACH)
	if casterId == Local.Id then GamepadController.Rumble(Tune.HOP_BUZZ, Tune.BUZZ_SECONDS) end
end

slimelings.BodyOf = function(id: number): (Vector3?, number?)
	local frame = Bodies.GetCFrame(id)
	local shape = Bodies.Shape(id)
	return if frame then frame.Position else nil, if shape then shape.y else nil
end
slimelings.OnHop = function(at: Vector3)
	Cues.Play("GiantSlimeLittleHop", at)
end
slimelings.OnPop = function(at: Vector3)
	blasts.Add(at - UP * 2, SlimeTune.LITTLE_REACH + 2)
	Cues.Play("GiantSlimeLittlePop", at)
	Cues.ShakeBy(at, Tune.POP_SHAKE, Tune.HOP_SHAKE_SECONDS, Tune.HOP_NEAR, Tune.HOP_REACH)
end

ServerNetworkSlime.Dropped.On(function(casterId: number, _: Vector3, falls: number, reach: number, seconds: number)
	-- The caster drew their own as they pressed.
	if casterId == Local.Id and own then
		own.ConfirmBy = nil
		giantSlimeFx.Size(casterId, reach, 0)
		own.Slime.Reach = reach
		if view then view.Start = reach end
		return
	end
	slimelings.Clear(casterId)
	fall(casterId, reach, falls, seconds)
end)

ServerNetworkSlime.Landed.On(function(casterId: number, _: Vector3, blow: number)
	local slime = slimes[casterId]
	if slime then landHere(slime, blow) end
end)

ServerNetworkSlime.Sized.On(function(casterId: number, reach: number, swallowed: number, seconds: number)
	-- Who came in meanwhile has it from here on.
	if not slimes[casterId] then
		local slime = make(casterId, reach, seconds, 0)
		if not slime then return end
		local at = Vector3.new(slime.Root.Position.X, slime.Floor, slime.Root.Position.Z)
		giantSlimeFx.Join(casterId, at, slime.Way, reach)
	end
	giantSlimeFx.Size(casterId, reach, swallowed)
	local slime = slimes[casterId]
	if slime then slime.Reach = reach end
end)

ServerNetworkSlime.Swallowed.On(function(casterId: number, ids: { number })
	local slime = slimes[casterId]
	if slime then swallow(slime, ids) end
end)

ServerNetworkSlime.Loosed.On(function(casterId: number, ids: { number })
	local slime = slimes[casterId]
	if not slime then return end
	for _, id in ids do
		local meal = slime.Meals[id]
		if not meal then continue end
		forget(slime, meal)
		letGo(meal)
	end
end)

ServerNetworkSlime.Bumped.On(function(casterId: number, at: Vector3)
	local slime = slimes[casterId]
	local frame = giantSlimeFx.FrameOf(casterId)
	if not slime or not frame then return end
	local away = flat(frame.Position - at)
	away = if away.Magnitude > 0.1 then away.Unit else -slime.Way
	local reach = giantSlimeFx.ReachOf(casterId) or slime.Reach
	local touch = frame.Position - away * reach
	giantSlimeFx.Bump(casterId, touch, away)
	Cues.Play("GiantSlimeBump", touch)
	Cues.ShakeBy(touch, Tune.BUMP_SHAKE, Tune.BUMP_SHAKE_SECONDS, Tune.HOP_NEAR, Tune.HOP_REACH)
	local mine = own
	if not mine or casterId ~= Local.Id then return end
	mine.BounceUntil = TimeCore.GameClock + SlimeTune.BOUNCE_SECONDS
	mine.Bounce = away * (mine.Ability.Speed or 26) * 1.5
	-- Off the floor again at once.
	mine.Phase = SlimeTune.HOP_GROUND
	GamepadController.Rumble(Tune.LAND_BUZZ, Tune.BUZZ_SECONDS)
end)

ServerNetworkSlime.Swelling.On(function(casterId: number, seconds: number)
	local slime = slimes[casterId]
	if slime then swell(slime, seconds) end
end)

ServerNetworkSlime.Burst.On(function(casterId: number, at: Vector3, radius: number, _: number, count: number)
	local slime = slimes[casterId]
	local reach = giantSlimeFx.ReachOf(casterId) or SlimeTune.MODEL_REACH
	-- Where it is drawn: the server's copy of its caster is a little behind.
	if slime then at = Vector3.new(slime.Root.Position.X, slime.Floor, slime.Root.Position.Z) end
	blasts.Add(at - UP * Tune.BLAST_UNDER, radius * 1.25)
	giantSlimeFx.Pop(casterId, at, radius)
	slimelings.Burst(casterId, at, count, reach)
	Cues.Play("GiantSlimeBurst", at)
	Cues.ShakeBy(at, Tune.BURST_SHAKE, Tune.BURST_SECONDS, Tune.LAND_NEAR, Tune.LAND_REACH)
	if slime then
		slimes[casterId] = nil
		flingAll(slime, at, reach)
		hush(slime)
	end
	local mine = own
	if casterId ~= Local.Id or not mine then return end
	endOwn()
	GamepadController.Rumble(1, Tune.BIG_BUZZ_SECONDS)
	-- Out of the top of it, whole.
	local root = mine.Root
	if root.Anchored then return end
	local moving = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(moving.X * 0.3, Tune.POP_SPEED, moving.Z * 0.3)
end)

ServerNetworkSlime.Hunting.On(function(casterId: number, numbers: { number }, targets: { number }, seconds: { number })
	for index, number in numbers do
		slimelings.Hunt(casterId, number, targets[index] or 0, seconds[index] or 0.5)
	end
end)

ServerNetworkSlime.Ended.On(function(casterId: number)
	slimelings.Clear(casterId)
	drop(casterId)
end)

-- One that died in it is digested there.
Bodies.Killed:Connect(function(id: number)
	flung[id] = nil
	for _, slime in slimes do
		local meal = slime.Meals[id]
		if not meal then continue end
		forget(slime, meal)
		light(id, false)
		if not meal.Slot then continue end
		giantSlimeFx.Digest(meal.At)
		local now = TimeCore.GameClock
		if now < slime.DigestAt then continue end
		slime.DigestAt = now + Tune.CUE_GAP
		Cues.Play("GiantSlimeDigest", meal.At)
	end
end)

return GiantSlime :: Types.TKind
