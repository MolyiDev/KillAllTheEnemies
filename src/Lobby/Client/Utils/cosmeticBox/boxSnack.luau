-- BOX SNACKS as the box eats them, in place of its Gems (PlanCosmeticBoxes.md 5b), stepped by boxShow. One is thrown
-- up, caught across its teeth and chewed off the bone a bite at a time; the bone is sucked in, gulped down with the
-- last of it, and spat out clean before the first hiccup. Many drop one after another down a mouth that stays open
-- (boxTimes' Feast), and their bones burst out after the gulp.
local boxTimes = require(script.Parent.boxTimes)

local boxSnack = {}

local Tune = table.freeze({
	-- How many times the model's own size one is, and each of many.
	ONE = 1.6,
	MANY = 1.24,
	FLIGHT = 0.44,
	-- How high its way bows (studs), and its turns over it.
	BOW = 2.6,
	TURNS = 1.5,
	-- One of many: its flight, how far to the sides in turn it is thrown (studs), how high over the throat it turns
	-- down, its turns, and how small it is as it goes under.
	DROP = 0.44,
	SWING = 2.1,
	OVER = 4.4,
	-- It comes down in front of its face, not through its brow.
	AHEAD_OF = 2.3,
	SPINS = 1.25,
	UNDER = 0.72,
	-- Held: ahead of the mouth's middle and off it (studs), how far each chew rocks it (degrees).
	AHEAD = 1.15,
	DOWN = -0.3,
	ROCK = 11,
	-- How much of the meat is left after each bite of one: the first is the catch.
	LEFT = { 1, 0.74, 0.46, 0 },
	-- The bone goes in this long before the last bite, and comes out this long after the gulp.
	SUCK = 0.13,
	OUT = 0.2,
	-- Its way out: how fast (studs a second: aside, up, toward the eye), how fast it falls, how often it bounces and
	-- how long it lies.
	THROW = Vector3.new(7.5, 16, -8),
	-- The one bone goes less far: its last bounce is still on the screen.
	NEAR = 0.55,
	FALL = 52,
	BOUNCE = 0.42,
	LIES = 0.5,
	-- The most bones many leave (none hurried, by the skip pass or SKIP: they would come out over the prizes).
	BONES = 6,
})
boxSnack.Tune = Tune

-- `beats` with all of their own chews: one snack, unhurried.
function boxSnack.IsHeld(count: number, beats: boxTimes.TBeats): boolean
	return count == 1 and #beats.Bites >= 5
end

-- When a bone comes out, of the `index`th snack of `count` (nil: none does, the skip pass or SKIP, or a bone too many).
function boxSnack.OutAt(index: number, count: number, beats: boxTimes.TBeats): number?
	if boxSnack.IsHeld(count, beats) then return beats.Gulp + Tune.OUT end
	local first = beats.Feast and beats.Feast.BonesAt
	return if first and index <= Tune.BONES then first + 0.024 * (index - 1) else nil
end

function boxSnack.New(source: Model, folder: Instance, count: number, grown: number): any
	local random = Random.new(9)
	local list = table.create(count)
	local size = if count == 1 then Tune.ONE else Tune.MANY
	for index = 1, count do
		local copy = source:Clone()
		local meat, bone = copy:FindFirstChild("Meat") :: MeshPart, copy:FindFirstChild("Bone") :: MeshPart
		for _, part in { meat, bone } do
			part.Anchored, part.CanCollide = true, false
			part.Transparency = 1
		end
		copy.Parent = folder
		list[index] = {
			Meat = meat,
			Bone = bone,
			MeatSize = meat.Size * size * grown,
			BoneSize = bone.Size * size * grown,
			MeatAt = meat.CFrame.Position * size * grown,
			BoneAt = bone.CFrame.Position * size * grown,
			Side = random:NextNumber(-1, 1),
			Spin = random:NextNumber(0.8, 1.3) * (if index % 2 == 0 then -1 else 1),
			Way = random:NextNumber(0.75, 1.2),
		}
	end
	return { List = list, Count = count, Grown = grown }
end

local function show(part: BasePart, isShown: boolean)
	local wanted = if isShown then 0 else 1
	if part.Transparency ~= wanted then part.Transparency = wanted end
end

local FACING = CFrame.Angles(math.pi, 0, 0)

-- How much meat is on the bone at `t`: a step a bite, each gone in a blink.
local function leftAt(t: number, bites: { number }): number
	local left = Tune.LEFT[1]
	for index = 2, #Tune.LEFT do
		local k = math.clamp((t - bites[index]) / 0.05, 0, 1)
		left += (Tune.LEFT[index] - Tune.LEFT[index - 1]) * k
	end
	return left
end

-- One snack's two parts about `at`, its meat `left` of itself.
local function lay(one: any, at: CFrame, left: number, scale: number)
	-- (The model has its glaze below: rolled over about the bone, it runs down.)
	at *= FACING
	show(one.Bone, true)
	show(one.Meat, left > 0.02)
	one.Bone.Size = one.BoneSize * scale
	one.Bone.CFrame = at * CFrame.new(one.BoneAt * scale)
	if left <= 0.02 then return end
	-- It goes thinner sooner than shorter: what is left hugs the bone.
	local thin = left ^ 0.8
	one.Meat.Size = one.MeatSize * scale * Vector3.new(0.35 + 0.65 * left, thin, thin)
	one.Meat.CFrame = at * CFrame.new(one.MeatAt * scale)
end

-- Where a bone spat out is, `since` seconds later: up and aside, a bounce or two on the floor at `floorY`, then lying.
-- And its turn end over end (radians), for `spin` a second: whole half turns from one hit to the next, so it comes down
-- flat and lies flat. And how often it has hit.
local function thrown(
	from: Vector3,
	throw: Vector3,
	since: number,
	floorY: number,
	spin: number
): (Vector3, number, number)
	local x, z = from.X + throw.X * since, from.Z + throw.Z * since
	local y, up, left, turned = from.Y, throw.Y, since, 0
	for hits = 0, 2 do
		-- How long this bounce lasts.
		local fall = (up + math.sqrt(math.max(0, up * up + 2 * Tune.FALL * (y - floorY)))) / Tune.FALL
		local turns = math.max(1, math.round(spin * fall / math.pi)) * math.pi
		if left <= fall then
			return Vector3.new(x, y + up * left - 0.5 * Tune.FALL * left * left, z), turned + turns * left / fall, hits
		end
		left -= fall
		turned += turns
		up = (Tune.FALL * fall - up) * Tune.BOUNCE
		y = floorY
	end
	local rolled = since - left
	return Vector3.new(from.X + throw.X * rolled, floorY, from.Z + throw.Z * rolled), turned, 3
end

-- One frame, and which bounce a bone hit the floor on in it (nil: none). `mouth`: the mouth's own frame, looking out;
-- `from`: where they are thrown from; `chewed(strength)`: a bite went into meat.
function boxSnack.Step(
	snacks: any,
	t: number,
	beats: boxTimes.TBeats,
	mouth: CFrame,
	from: Vector3,
	floorY: number,
	rock: number,
	throat: Vector3
): number?
	local landed: number? = nil
	-- Which way it faces, whatever its head does.
	local _, facing = mouth.Rotation:ToOrientation()
	snacks.Facing = CFrame.Angles(0, facing, 0)
	local grown = snacks.Grown
	local bites = beats.Bites
	local isHeld = boxSnack.IsHeld(snacks.Count, beats)
	local feast = beats.Feast
	local flight = if feast then math.min(Tune.DROP, feast.Ins[1]) else math.min(Tune.FLIGHT, bites[1] - 0.02)
	local seat = mouth * CFrame.new(0, Tune.DOWN * grown, -Tune.AHEAD * grown)
	for index, one in snacks.List do
		local inAt = if feast then feast.Ins[index] or -1 else bites[1]
		local outAt = boxSnack.OutAt(index, snacks.Count, beats)
		local k = math.clamp((t - (inAt - flight)) / flight, 0, 1)
		-- Not thrown yet, inside it, or a bone that never comes.
		local isHeldNow = isHeld and t < bites[#bites]
		if t < 0 or inAt < 0 or k <= 0 or (k >= 1 and not isHeldNow and (not outAt or t < outAt)) then
			show(one.Meat, false)
			show(one.Bone, false)
		elseif k < 1 and feast then
			-- Over in a stream, this way and that, then straight down its throat, bone first.
			local along = 0.3 * k + 0.7 * k * k
			local u = 1 - along
			local swing = mouth.RightVector * (if index % 2 == 0 then 1 else -1) * Tune.SWING * one.Way * grown
			local over = throat
				+ Vector3.new(0, Tune.OVER * grown, 0)
				+ snacks.Facing.LookVector * Tune.AHEAD_OF * grown
			local place = from * (u * u * u)
				+ (from + swing + Vector3.new(0, 1.2 * grown, 0)) * (3 * u * u * along)
				+ (over + swing * 0.25) * (3 * u * along * along)
				+ throat * (along * along * along)
			local turn = math.pi / 2 + (1 - k) ^ 1.3 * Tune.SPINS * 2 * math.pi * math.sign(one.Spin)
			local size = math.min(1, k * 7) * (1 - (1 - Tune.UNDER) * math.clamp((k - 0.8) / 0.2, 0, 1))
			lay(one, CFrame.new(place) * snacks.Facing * CFrame.Angles((1 - k) * 0.8, 0, turn), 1, size)
		elseif k < 1 then
			-- Up and over, turning, and across the mouth as it gets there.
			local pull = 0.35 * k + 0.65 * k * k * k
			local turn = (1 - k) ^ 1.4 * Tune.TURNS * 2 * math.pi * one.Spin
			local place = from:Lerp(seat.Position, pull) + Vector3.new(0, Tune.BOW * grown, 0) * math.sin(math.pi * k)
			lay(one, CFrame.new(place) * mouth.Rotation * CFrame.Angles(turn * 0.35, 0, turn), 1, math.min(1, k * 6))
		elseif isHeldNow then
			-- Held across its teeth: every chew rocks it the other way, and at the end the bone alone is sucked in.
			local sucked = math.clamp((t - (bites[#bites] - Tune.SUCK)) / Tune.SUCK, 0, 1) ^ 2
			lay(
				one,
				seat
					* CFrame.new(0, 0, 2.4 * grown * sucked)
					* CFrame.Angles(0, math.rad(70) * sucked, math.rad(rock * Tune.ROCK)),
				leftAt(t, bites),
				1 - 0.35 * sucked
			)
		else
			-- Out, clean: end over end, a bounce, and it is gone in a blink.
			local since = t - (outAt :: number)
			local side = if snacks.Count == 1
				then 1
				else (index - 1) / math.max(1, math.min(snacks.Count, Tune.BONES) - 1) * 2 - 1
			local far = if snacks.Count == 1 then Tune.NEAR else 1
			local throw = Vector3.new(Tune.THROW.X * side * one.Way * far, Tune.THROW.Y * one.Way, Tune.THROW.Z * far)
				* grown ^ 0.5
			-- (From where the mouth was as it left: a hiccup in its flight does not carry it.)
			if not one.OutFrom then
				one.OutFrom, one.OutWay, one.Hits = mouth.Position, mouth:VectorToWorldSpace(throw), 0
				-- Upright, whatever way its head is thrown: it lies level on the floor.
				one.OutTurn = snacks.Facing
			end
			local lies = floorY + 0.35 * grown
			local place, turned, hits = thrown(one.OutFrom, one.OutWay, since, lies, 15 * math.abs(one.Spin))
			-- Its lower end stays on the floor, never in it.
			local reach = 0.5 * one.BoneSize.X * math.abs(math.sin(turned))
			place = Vector3.new(place.X, math.max(place.Y, lies + reach), place.Z)
			local yaw = 5 * math.min(since, 1.1)
			if hits > one.Hits then
				one.Hits = hits
				landed = math.min(landed or hits, hits)
			end
			local gone = math.clamp((since - (if snacks.Count == 1 then 1.15 + Tune.LIES else 0.85)) / 0.16, 0, 1)
			if gone >= 1 then
				show(one.Bone, false)
				continue
			end
			lay(
				one,
				CFrame.new(place)
					* one.OutTurn
					* CFrame.Angles(0, yaw, 0)
					* CFrame.Angles(0, 0, -turned * math.sign(one.Spin)),
				0,
				math.min(1, 0.4 + since * 9) * (1 - gone)
			)
		end
	end
	return landed
end

return boxSnack
