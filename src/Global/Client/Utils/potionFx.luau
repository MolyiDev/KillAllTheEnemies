-- Potion Toss as it is drawn (over witchFx): the Healing Potion's model lobbed from its Witch's hand on WitchCore's
-- arc onto a teammate's chest, following them as they move, tumbling end over end with a ribbon and sparkles behind
-- it; it smashes over them (glass, brew, sparkles, a square frame), its cork popping off, its splash running out over
-- the floor as a square ring to its reach, and the heal lands on their body with the potion's heart over their head.
-- Each monster the splash burns sizzles (Burned). Said when by the PotionToss kind.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local witchFx = require(script.Parent.witchFx)
local WitchCore = require(ReplicatedStorage.GlobalShared.Core.WitchCore)

local potionFx = {}

local UP = Vector3.yAxis

local Tune = table.freeze({
	-- The bottle is drawn this many times its model (2 studs long): seen in a crowd, and from a teammate's eye.
	SCALE = 1.25,
	-- It turns end over end SPIN radians a second about its flat faces' axis, and ROLL of that about its length.
	SPIN = 14,
	ROLL = 0.3,
	-- What it sheds a second as it flies, and its ribbon's half width.
	GLINTS = 45,
	MOTES = 25,
	RIBBON = 0.35,
	-- Its smash, on the teammate's chest.
	SMASH = {
		Core = NumberRange.new(1, 1),
		Bloom = NumberRange.new(1, 1),
		Frame = NumberRange.new(1, 1),
		Glass = NumberRange.new(14, 18),
		Splash = NumberRange.new(12, 16),
		Shade = NumberRange.new(5, 7),
		Glints = NumberRange.new(12, 16),
		Sparks = NumberRange.new(6, 8),
	},
	-- The heal on their body, and the heart over their head (times its own size).
	HEALED = {
		Ring = NumberRange.new(1, 1),
		Pool = NumberRange.new(1, 1),
		Bloom = NumberRange.new(1, 1),
		Rise = NumberRange.new(12, 16),
		Shade = NumberRange.new(4, 6),
		Glints = NumberRange.new(8, 11),
	},
	HEART = 1.25,
	-- A monster the splash burns.
	BURN = {
		Core = NumberRange.new(1, 1),
		Sizzle = NumberRange.new(10, 13),
		Pixels = NumberRange.new(6, 8),
		Shade = NumberRange.new(2, 3),
		Smoke = NumberRange.new(2, 3),
	},
	-- The cork pops off the way it flew, CORK_UP and CORK_ON studs a second, spinning, and is gone in CORK_SECONDS.
	CORK_UP = 22,
	CORK_ON = 10,
	CORK_SPIN = 18,
	CORK_SECONDS = 0.7,
	GRAVITY = 80,
	LIGHT = 0.7,
})

-- A bottle in the air: its model and pieces, where it leaves from, where what it is after is now (its chest: nil
-- once gone, and it lands where it was), the teammate's part it heals (nil for a monster, or once gone), its clock, and
-- what it sheds.
type TBottle = {
	Model: Model,
	Body: BasePart?,
	Cork: BasePart?,
	Carrier: BasePart?,
	From: Vector3,
	To: Vector3,
	Chest: () -> Vector3?,
	Target: BasePart?,
	Reach: number,
	StartAt: number,
	Seconds: number,
	Spin: number,
	-- The model's pivot from its middle, which it tumbles about.
	Middle: CFrame,
	Rider: witchFx.TRider?,
	Trail: Trail?,
}
-- A cork popped off: the part, where it flies from and how, and when.
type TCork = { Part: BasePart, From: Vector3, Velocity: Vector3, Axis: Vector3, StartAt: number }

local bottles: { TBottle } = {}
local corks: { TCork } = {}
local random = Random.new()

-- Called as a bottle smashes: where, the teammate's part (nil when gone).
potionFx.OnLanded = nil :: ((at: Vector3, target: BasePart?) -> ())?

-- Where a body's chest is: its root raised a little.
local function chestOf(part: BasePart): Vector3
	return part.Position + UP * WitchCore.Potion.CHEST
end

-- A bottle leaves `from` (a hand) for `target` (a teammate's root), smashing on it `seconds` from now (os.clock), on the
-- match's clock as `timeScale` runs it, its splash `reach` studs round it.
function potionFx.Throw(from: Vector3, target: BasePart, seconds: number, reach: number)
	potionFx.ThrowAt(from, function(): Vector3?
		return if target.Parent then chestOf(target) else nil
	end, target, seconds, reach)
end

-- A bottle leaves `from` for whatever `chest` says is where it is (a monster's chest), each frame until it says nil;
-- `target`, a teammate's root, is healed as it lands (nil heals nobody).
function potionFx.ThrowAt(from: Vector3, chest: () -> Vector3?, target: BasePart?, seconds: number, reach: number)
	local to = chest() or from
	local model = witchFx.Model("HealingPotion")
	if not model then
		-- No model in the place: the smash is still drawn, on time.
		table.insert(bottles, {
			Model = Instance.new("Model"),
			Body = nil,
			Cork = nil,
			Carrier = nil,
			From = from,
			To = to,
			Chest = chest,
			Target = target,
			Reach = reach,
			StartAt = os.clock(),
			Seconds = seconds,
			Spin = 0,
			Middle = CFrame.identity,
			Rider = nil,
			Trail = nil,
		})
		return
	end

	model:ScaleTo(Tune.SCALE)
	local body = witchFx.Piece(model, "Body")
	local cork = witchFx.Piece(model, "Cork")
	-- Its pivot is the file's origin, off the bottle's middle: tumbled about it, the bottle would wobble.
	local middle = CFrame.new(-model:GetPivot():PointToObjectSpace((model:GetBoundingBox()).Position))
	model:PivotTo(CFrame.new(from) * middle)
	model.Parent = witchFx.Folder()
	-- Its ribbon and sparkles ride a carrier that goes where it goes but never spins: on the tumbling glass the ribbon
	-- swept a fan as wide as the bottle.
	local carrier = Instance.new("Part")
	carrier.Name = "PotionCarrier"
	carrier.Size = Vector3.new(0.5, 0.5, 0.5)
	carrier.Transparency = 1
	carrier.Anchored = true
	carrier.CanCollide = false
	carrier.CanQuery = false
	carrier.CanTouch = false
	carrier.CastShadow = false
	carrier.CFrame = CFrame.new(from)
	carrier.Parent = witchFx.Folder()
	local rider = witchFx.Ride("PotionGlints", carrier, Vector3.new(1, 1, 1), CFrame.identity)
	local trail = witchFx.Ribbon("PotionTrail", carrier, UP * Tune.RIBBON, -UP * Tune.RIBBON)
	if trail then trail.Enabled = true end
	table.insert(bottles, {
		Model = model,
		Body = body,
		Cork = cork,
		Carrier = carrier,
		From = from,
		To = to,
		Chest = chest,
		Target = target,
		Reach = reach,
		StartAt = os.clock(),
		Seconds = seconds,
		Spin = random:NextNumber(0, 2 * math.pi),
		Middle = middle,
		Rider = rider,
		Trail = trail,
	})
end

-- The heal landing on a body (its root): its glow and the potion's heart over its head.
local function healOn(root: BasePart)
	witchFx.OnBody("Healed", root, CFrame.new(0, -2.8, 0), Tune.HEALED, 1.2)
	local model = root.Parent
	local head = if model then model:FindFirstChild("Head") else nil
	witchFx.Heart(if head and head:IsA("BasePart") then head else root, Tune.HEART)
end

local function smash(bottle: TBottle)
	local at = bottle.To
	witchFx.Burst("PotionSmash", Tune.SMASH, at, UP, 1)
	witchFx.Flash(at, Tune.LIGHT)
	if bottle.Reach > 0 then witchFx.Shock(witchFx.Floor(at), bottle.Reach) end
	local target = bottle.Target
	if target and target.Parent then healOn(target) end

	-- The cork pops off the way the bottle flew, and the glass is gone.
	local cork = bottle.Cork
	if cork then
		cork.Parent = witchFx.Folder()
		local way = (bottle.To - bottle.From) * Vector3.new(1, 0, 1)
		local flat = if way.Magnitude > 1e-3 then way.Unit else Vector3.zAxis
		table.insert(corks, {
			Part = cork,
			From = cork.Position,
			Velocity = UP * Tune.CORK_UP + flat * Tune.CORK_ON + Vector3.new(random:NextNumber(-4, 4), 0, 0),
			Axis = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), 1).Unit,
			StartAt = os.clock(),
		})
	end
	-- What it shed lives out its life where it stopped.
	if bottle.Trail then bottle.Trail.Enabled = false end
	local carrier = bottle.Carrier
	if carrier then task.delay(1, carrier.Destroy, carrier) end
	if bottle.Rider then witchFx.Unride(bottle.Rider :: witchFx.TRider, 1) end
	local model = bottle.Model
	task.delay(0.25, model.Destroy, model)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part ~= cork then part.Transparency = 1 end
	end

	local onLanded = potionFx.OnLanded
	if onLanded then onLanded(at, if target and target.Parent then target else nil) end
end

local function stepBottle(bottle: TBottle, now: number, dt: number): boolean
	local share = (now - bottle.StartAt) / bottle.Seconds
	local chest = bottle.Chest()
	if chest then bottle.To = chest end
	local target = bottle.Target
	if target and not target.Parent then bottle.Target = nil end
	if share >= 1 then
		smash(bottle)
		return true
	end

	local at = WitchCore.PotionAt(bottle.From, bottle.To, share)
	local ahead = WitchCore.PotionAt(bottle.From, bottle.To, math.min(share + 0.02, 1)) - at
	local way = if ahead.Magnitude > 1e-4 then ahead.Unit else UP
	bottle.Spin += Tune.SPIN * dt
	-- Its length (the model's X) along the flight, tumbling about its flat faces' axis.
	local frame = CFrame.lookAlong(at, way) * CFrame.Angles(0, math.pi / 2, 0)
	bottle.Model:PivotTo(frame * CFrame.Angles(Tune.ROLL * bottle.Spin, 0, bottle.Spin) * bottle.Middle)
	local carrier = bottle.Carrier
	if carrier then carrier.CFrame = CFrame.new(at) end
	local rider = bottle.Rider
	if rider then
		witchFx.Feed(rider, "Glints", Tune.GLINTS, dt)
		witchFx.Feed(rider, "Motes", Tune.MOTES, dt)
	end
	return false
end

local function stepCorks(now: number)
	for index = #corks, 1, -1 do
		local cork = corks[index]
		local age = now - cork.StartAt
		if age >= Tune.CORK_SECONDS or not cork.Part.Parent then
			table.remove(corks, index)
			cork.Part:Destroy()
			continue
		end
		local at = cork.From + cork.Velocity * age - UP * (0.5 * Tune.GRAVITY * age * age)
		cork.Part.CFrame = CFrame.new(at) * CFrame.fromAxisAngle(cork.Axis, Tune.CORK_SPIN * age)
		cork.Part.Transparency = math.clamp((age / Tune.CORK_SECONDS - 0.6) / 0.4, 0, 1)
	end
end

-- Players the splash healed besides the one it smashed on (their roots): the heal on each body and the heart over it.
function potionFx.Splashed(roots: { BasePart })
	for _, root in roots do
		healOn(root)
	end
end

-- Structures the splash healed (the top of each): the heal on the floor under each and the heart over it.
function potionFx.Mended(tops: { Vector3 })
	for _, top in tops do
		witchFx.Mend("Healed", Tune.HEALED, top, Tune.HEART)
	end
end

-- Monsters the splash burned: a sizzle of holy light off each chest in `chests`.
function potionFx.Burned(chests: { Vector3 })
	for _, chest in chests do
		witchFx.Burst("Burn", Tune.BURN, chest, UP, 1)
	end
end

-- Each frame: `timeScale` is the match's (0 holds every bottle where it is).
function potionFx.Step(dt: number, timeScale: number)
	witchFx.Step(timeScale)
	local now = os.clock()
	for index = #bottles, 1, -1 do
		local bottle = bottles[index]
		-- A held match holds the bottle: its clock is pushed on by the frame it did not move.
		bottle.StartAt += dt * (1 - timeScale)
		if stepBottle(bottle, now, dt * timeScale) then table.remove(bottles, index) end
	end
	stepCorks(now)
end

-- A new run, or the place shut: every bottle gone, nothing drawn.
function potionFx.Clear()
	for _, bottle in bottles do
		bottle.Model:Destroy()
		if bottle.Carrier then bottle.Carrier:Destroy() end
	end
	table.clear(bottles)
end

return potionFx
