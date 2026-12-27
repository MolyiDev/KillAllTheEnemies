-- The Queen's Fangs drawn. With the Spider Legs a body gone down within their reach is spun in silk, hung from a blade
-- over the shoulder and driven down into the fangs; without them the fangs snap at one gone down right in front of
-- them. They shut on the beat the server feeds the wearer (TricksCore.TRICKS.Bite.SNAP), and every bite heats their
-- steel for as long as its stack of damage lasts. The body goes whole and comes out as bricks: nothing red and no part
-- of it is ever seen (the game's age rating).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local enemyImpacts = require(script.Parent.Parent.Parent.Parent.Utils.enemyImpacts)
local silkBundle = require(script.Parent.Parent.Parent.Parent.Utils.silkBundle)
local spiderFx = require(script.Parent.Parent.Parent.Parent.Utils.spiderFx)
local Local = require(script.Parent.Parent.Local)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)

local BITE = TricksCore.TRICKS.Bite
local UP = Vector3.yAxis

local Tune = table.freeze({
	-- The fangs' bite point, in the wearer's head's frame (studs): the fang tips under the chin. The blade holds the
	-- bundle up at SHOWN and brings it down to OFFER, both in the torso's frame (the legs hang from it), x toward the
	-- carrying leg's side: SHOWN is out over the shoulder and above the head, where the player's own camera behind them
	-- sees all of it; OFFER is just before the mouth on that side, where the blade reaches it without crossing the face
	-- (make_brood.py's solver). The wearer's head turns up to it and follows it down (HEAD_*: BodyPoseController's
	-- HeadOf, held to a little), so the fangs meet it. Held in the head's frame, the point moved as the head turned and
	-- the legs crossed the face.
	MOUTH = Vector3.new(0, -0.6, -1.05),
	SHOWN = Vector3.new(2.3, 2.9, -1.3),
	OFFER = Vector3.new(0.7, 1.1, -1.7),
	-- The wearer's head: turned toward the meal from TIGHT, wholly by UP_AT, let go over HEAD_OFF after the gulp. The
	-- bite: reared NOD_REAR (radians, up) as the fangs spread over the hold, snapped down NOD_BITE on the snap over
	-- NOD_SNAP, then chewing up and down CHEW_HZ times a second, dying at NOD_DAMPER.
	HEAD_OFF = 0.35,
	NOD_REAR = math.rad(6),
	NOD_BITE = math.rad(12),
	NOD_SNAP = 0.05,
	CHEW_HZ = 5,
	NOD_DAMPER = 5,
	-- A body no corpse is found for: its middle this high over the feet it went down on, its silk this tall.
	MIDDLE_HIGH = 2.6,
	BURST_TALL = 2.4,
	-- The body eaten is the one killed this near its feet, this recently. The fangs are taken for free this long before
	-- this client reckons they are: it hears of each bite a network trip after the server ate it, and a stab every 0.4
	-- s lands kills right on the edge.
	KEPT_REACH = 3,
	KEPT_SECONDS = 0.5,
	FREE_SLACK = 0.15,
	-- A meal, seconds from when the body went down: silk has climbed the whole of it by WRAPPED (the body under it is
	-- then gone) and drawn tight by TIGHT, as it is hauled up to SHOWN by UP_AT along an arc ARC studs over the
	-- straight way (Animations.md 1: a haul that slows, never a snap). Strained there until DIVE_AT: it creeps STRAIN
	-- away and trembles TREMOR (radians) at TREMOR_HZ, harder and harder. Then the strike: down into the fangs faster
	-- and faster, there on the snap (BITE.SNAP), bitten flat and pulled in over GULP. It spins TURNS turns on its way,
	-- slower as it comes.
	WRAPPED = 0.15,
	TIGHT = 0.34,
	UP_AT = 0.47,
	DIVE_AT = 0.66,
	ARC = 0.9,
	STRAIN = Vector3.new(0.35, 0.45, 0),
	TURNS = 4.5,
	TREMOR = math.rad(13),
	TREMOR_HZ = 11,
	GULP = 0.18,
	-- The silk round a body (silkBundle): this wide and deep, this much taller than it. Tight, the bundle is BUNDLE,
	-- pulled in past it by SNUG and back, and squeezed to BITTEN of it as it goes in.
	WIDE = 2.8,
	DEEP = 2.2,
	OVER = 1.06,
	BUNDLE = Vector3.new(2.1, 2.7, 2.2),
	SNUG = 0.2,
	BITTEN = 0.7,
	-- Its silk is torn open this far over the jaws.
	TORN_UP = 1,
	-- Its thread is all wound by TIGHT. Hauled up, it slides off the blade and hangs HANG studs under its tip.
	HANG = 1.1,
	-- What a bite draws with is built ahead, one thing this often (seconds); with all of it built, a new wearer is
	-- looked for this often.
	WARM_EVERY = 0.2,
	WARM_LOOK = 2,
	-- The bundle's drawn size is written once it is off by this share.
	SIZE_SLACK = 0.02,
	-- A body over this far above or below the wearer's root is on another floor (the server's RISE): not eaten.
	RISE = 8,
	-- Felt on the snap.
	SHAKE = { 0.7, 0.2 },
	-- The meal's bead down to the egg, seconds.
	FEED = 0.45,
	-- The steel's heat (its glow strength) a stack, held while any lasts; a flare on every snap.
	HEAT = 0.55,
	HEAT_PULSE = 0.25,
	SNAP_FLARE = 3,
	SNAP_FLARE_SECONDS = 0.35,
	-- How often the heat is asked for again (a piece may have been put on anew) and wearers who left are forgotten.
	SWEEP_EVERY = 0.5,
	-- The egg on the chest, in the root's frame: where the meal goes down to.
	EGG = Vector3.new(0, 0.1, -0.75),
})

-- What is left of a bundle as the fangs shut: bitten flat.
local BITTEN_FLAT = Tune.BUNDLE * Vector3.new(1.15, 0.42, 1) * Tune.BITTEN

type TMeal = {
	Character: Model,
	-- What the legs hang from, which the bundle is held up in the frame of (the root when the body has no Torso).
	Torso: BasePart,
	Head: BasePart,
	-- When it went down, and when the fangs shut: SNAP after with the legs, SNAP_ALONE without.
	At: number,
	SnapAt: number,
	-- Whether the legs bring it (else the fangs snap where they are); its silk, nil while the piece is not in the
	-- place.
	IsCarried: boolean,
	Silk: silkBundle.TBundle?,
	-- What was eaten: its corpse until the silk hides it, and what it was made of.
	Body: Local.TBody?,
	Killed: enemyImpacts.TKilled?,
	-- Where it went down.
	Feet: Vector3,
	-- Its middle's frame as it last fell, how tall it is, the side it was on (1 right).
	Lying: CFrame,
	Tall: number,
	Side: number,
	-- The tip of the blade that holds it.
	Tip: Attachment?,
	-- Where the bundle was last drawn (the wearer's head goes on facing there once it is swallowed), and the size of it
	-- last written.
	HeldAt: Vector3,
	DrawnSize: Vector3,
	-- The leg holds it now; the silk has shut over it; it is held up; the fangs have shut, and where it was as they
	-- did.
	IsHeld: boolean,
	IsWrapped: boolean,
	IsShown: boolean,
	IsSnapped: boolean,
	SnappedAt: Vector3,
}

local Bite = {}

local meals: { TMeal } = {}
-- When each stack of each wearer runs out.
local stacks: { [Model]: { number } } = {}
-- When each wearer's fangs are free again (the server eats one at a time, as each body goes down), and the meal their
-- head turns toward and bites (the last).
local freeAt: { [Model]: number } = {}
local eating: { [Model]: TMeal } = {}
-- Until when each wearer has a body already left for it (keepsBricks).
local promisedAt: { [Model]: number } = {}
local wearing: { Model } = {}
-- How many stacks each wearer's steel was last heated for.
local heatedFor: { [Model]: number } = {}
local sweepAt = 0
-- How many of a bite's bursts are built in each wearer's paint (all of them: ALL_WARM), and when the next thing is
-- built.
local ALL_WARM = math.huge
local warmSteps: { [Model]: number } = {}
local warmAt = 0

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function mouthOf(head: BasePart): CFrame
	return head.CFrame * CFrame.new(Tune.MOUTH)
end

-- A bead of light run down from the jaws to the egg on the chest: the meal going down.
local function swallow(character: Model, head: BasePart)
	spiderFx.WornFeed(function(share: number): Vector3?
		local root = character:FindFirstChild("HumanoidRootPart")
		if not head.Parent or not root or not root:IsA("BasePart") then return nil end
		return mouthOf(head).Position:Lerp(root.CFrame:PointToWorldSpace(Tune.EGG), share)
	end, Tune.FEED)
end

-- Finds what is eaten where it is not known yet: this client may hear of the bite before it hears of the kill.
local function findEaten(meal: TMeal)
	local take = Local.TakeBody
	if meal.IsCarried and not meal.Body and take then meal.Body = take(meal.Feet) end
	meal.Killed = meal.Killed or enemyImpacts.TakeKilled(meal.Feet, Tune.KEPT_REACH, Tune.KEPT_SECONDS)
end

-- One more stack of damage, over the oldest once the wearer has the most.
local function addStack(character: Model, now: number)
	local own = stacks[character] or {}
	stacks[character] = own
	if #own >= math.floor(BITE.MOST / BITE.STACK + 0.5) then table.remove(own, 1) end
	table.insert(own, now + BITE.SECONDS)
end

-- The fangs shut: what comes out of them, felt, heard and lit.
local function snap(meal: TMeal, now: number)
	if not meal.IsCarried then findEaten(meal) end
	local character = meal.Character
	local mouth = mouthOf(meal.Head)
	spiderFx.Painted(Local.GlowOf(character, "Bite"), function()
		spiderFx.WornCrunch(mouth.Position, mouth.LookVector)
		swallow(character, meal.Head)
	end)
	if meal.IsCarried then spiderFx.WornSilk(mouth.Position + UP * Tune.TORN_UP, true) end
	if meal.Killed then
		enemyImpacts.Crunch(meal.Killed, mouth.Position, mouth.LookVector, meal.IsCarried, meal.Side)
	end
	addStack(character, now)
	Local.Flare(character, "Bite", Tune.SNAP_FLARE, Tune.SNAP_FLARE_SECONDS, now)
	Local.Shake(mouth.Position, Tune.SHAKE, if character == Players.LocalPlayer.Character then 1 else 0.5)
	Local.PlayBrood("Bite", mouth.Position)
end

-- How far into its dive `age` is, 0 to 1.
local function diveAt(meal: TMeal, age: number): number
	return math.clamp((age - Tune.DIVE_AT) / (meal.SnapAt - meal.At - Tune.DIVE_AT), 0, 1)
end

-- Where the blade takes the bundle `age` into the meal: on the body until it is wrapped, up over the shoulder, strained
-- there, then down into the fangs. The bundle is drawn here and the blade follows it, so a leg that falls short never
-- drags it about.
local function pathAt(meal: TMeal, age: number): Vector3
	local from = meal.Lying.Position
	if age < Tune.WRAPPED then return from end
	local strained = math.clamp((age - Tune.UP_AT) / (Tune.DIVE_AT - Tune.UP_AT), 0, 1)
	local high = Tune.SHOWN + Tune.STRAIN * strained
	local frame = meal.Torso.CFrame
	local up = frame:PointToWorldSpace(Vector3.new(high.X * meal.Side, high.Y, high.Z))
	if age < Tune.UP_AT then
		-- Slowing the whole way, never stopped before it is up.
		local u = 1 - (1 - (age - Tune.WRAPPED) / (Tune.UP_AT - Tune.WRAPPED)) ^ 1.8
		return from:Lerp(up, u) + UP * (Tune.ARC * math.sin(u * math.pi))
	end
	if age < Tune.DIVE_AT then return up end

	local offer = Tune.OFFER
	local fall = diveAt(meal, age)
	return up:Lerp(frame:PointToWorldSpace(Vector3.new(offer.X * meal.Side, offer.Y, offer.Z)), fall * fall)
end

-- Where the tip of the blade that holds it is asked to be: in the body, then out of its top and over it by its cord's
-- length.
local function tipAskedAt(meal: TMeal, age: number): Vector3
	local out = smooth((age - Tune.WRAPPED) / (Tune.UP_AT - Tune.WRAPPED))
	return pathAt(meal, age) + UP * (out * (Tune.BUNDLE.Y * 0.5 + Tune.HANG))
end

-- How the bundle at `at` leans, hanging from the blade's tip.
local function leanAt(meal: TMeal, at: Vector3): CFrame
	local tip = meal.Tip
	-- (the piece may be taken off through the meal)
	if not tip or not tip.Parent then return CFrame.identity end
	local along = tip.WorldPosition - at
	if along.Y <= 0.5 then return CFrame.identity end
	return CFrame.fromAxisAngle(UP:Cross(along) + Vector3.xAxis * 1e-4, UP:Angle(along))
end

-- The silk `age` into the meal: its middle's frame and its size, studs.
local function silkAt(meal: TMeal, age: number): (CFrame, Vector3)
	local unspun = 1 - math.min(age / Tune.DIVE_AT, 1)
	local spin = CFrame.Angles(0, Tune.TURNS * 2 * math.pi * (1 - unspun * unspun), 0)
	local tall = meal.Tall * Tune.OVER
	if age < Tune.WRAPPED then
		-- Climbing it from its feet, whole round it from the first frame.
		local up = math.max(smooth(age / Tune.WRAPPED), 0.15)
		local wide = 0.85 + 0.15 * up
		return meal.Lying * CFrame.new(0, meal.Tall * (up - 1) / 2, 0) * spin,
			Vector3.new(Tune.WIDE * wide, tall * up, Tune.DEEP * wide)
	end

	local at = pathAt(meal, age)
	local lean = leanAt(meal, at)
	local size = Tune.BUNDLE
	-- Pulled tight past its size, then let out to it.
	local u = (age - Tune.WRAPPED) / (Tune.TIGHT - Tune.WRAPPED)
	if u > 1 then
		size *= 1 - Tune.SNUG * math.exp(-(u - 1) * 1.6) * math.cos((u - 1) * 4)
	else
		size = Vector3.new(Tune.WIDE, tall, Tune.DEEP):Lerp(size, smooth(u))
	end
	if age < Tune.UP_AT then
		local upright = if u < 1 then (meal.Lying.Rotation :: CFrame):Lerp(lean, smooth(u)) else lean
		return CFrame.new(at) * upright * spin, size
	end

	-- Trembling harder and harder on the blade, turned and never shaken off it (a blade's spring cannot follow a
	-- shake), and squeezed on its way in.
	local strain = math.min((age - Tune.UP_AT) / (Tune.DIVE_AT - Tune.UP_AT), 1)
	local tremor = Tune.TREMOR * strain * math.sin(age * Tune.TREMOR_HZ * 2 * math.pi)
	local fall = diveAt(meal, age)
	size *= 1 + (Tune.BITTEN - 1) * fall * fall
	return CFrame.new(at) * lean * CFrame.Angles(tremor * 0.4, 0, tremor) * spin, size
end

-- The bundle's ball drawn at `size` (studs), written only once it has changed.
local function drawBall(meal: TMeal, silk: silkBundle.TBundle, size: Vector3)
	local drawn = meal.DrawnSize
	local slack = Tune.SIZE_SLACK
	if math.abs(size.Y - drawn.Y) < slack * size.Y and math.abs(size.X - drawn.X) < slack * size.X then return end
	meal.DrawnSize = size
	local mesh = silk.Mover.Mesh
	if mesh then mesh.Scale = size / silk.Mover.Size end
end

-- One frame of a body being spun in silk and carried.
local function stepSilk(meal: TMeal, age: number)
	local body = meal.Body
	if body and age < Tune.WRAPPED then meal.Lying = body.Frame() end
	if not meal.IsWrapped and age >= Tune.WRAPPED then
		meal.IsWrapped = true
		findEaten(meal)
		if meal.Body then meal.Body.Release() end
		meal.Body = nil
	end
	local silk = meal.Silk
	if not silk then
		meal.HeldAt = pathAt(meal, age)
		return
	end

	local frame, size = silkAt(meal, age)
	silk.Mover.Joint.Transform = frame
	if meal.IsWrapped then meal.HeldAt = frame.Position end
	drawBall(meal, silk, size)
	silkBundle.Wind(silk, age / Tune.TIGHT, size)
	if not meal.IsShown and age >= Tune.UP_AT then
		meal.IsShown = true
		spiderFx.WornSilk(meal.HeldAt, false)
	end
end

local function letGo(meal: TMeal)
	meal.IsHeld = false
	if meal.Body then meal.Body.Release() end
	meal.Body = nil
	if meal.Silk then silkBundle.Free(meal.Silk) end
	meal.Silk = nil
end

-- Whether a body going down at `at` will be eaten: a wearer of the fangs and the legs whose fangs are free has it
-- within the legs' reach. Its killing blow then leaves bricks in it for the fangs to throw out
-- (enemyImpacts.KeepsBricks), one body's at a time: the server feeds one.
local function keepsBricks(at: Vector3): boolean
	local now = os.clock()
	for _, character in Local.Wearing("Bite", wearing) do
		if now < (promisedAt[character] or 0) then continue end
		-- Its fangs are free, or on a body this client had not heard was killed: this one.
		local meal = eating[character]
		local isAwaited = meal ~= nil and not meal.Killed and not meal.IsWrapped
		if not isAwaited and now < (freeAt[character] or 0) - Tune.FREE_SLACK then continue end
		local root = character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") or not Local.HasLegs(character) then continue end
		local offset = at - root.Position
		if math.abs(offset.Y) > Tune.RISE then continue end
		if offset.X * offset.X + offset.Z * offset.Z > BITE.RADIUS * BITE.RADIUS then continue end
		promisedAt[character] = now + Tune.FREE_SLACK
		return true
	end

	return false
end

-- The leg that carries the meal takes hold of it, and the silk starts round it.
local function takeUp(meal: TMeal)
	local side, tip = Local.Skewer(meal.Character, meal.Lying.Position, function(): Vector3?
		if not meal.IsHeld then return nil end
		return tipAskedAt(meal, os.clock() - meal.At)
	end)
	-- Held up on the side of that leg, where its blade reaches.
	meal.Side = side or meal.Side
	meal.Tip = tip
	if meal.Silk and tip then silkBundle.Hang(meal.Silk, tip) end
	stepSilk(meal, 0)
	Local.PlayBrood("Grab", meal.Lying.Position)
end

function Bite.Fired(_what: number, character: Model, root: BasePart, at: Vector3, _isSelf: boolean)
	local head = character:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then return end
	local found = character:FindFirstChild("Torso")
	local torso = if found and found:IsA("BasePart") then found else root
	local now = os.clock()
	local hasLegs = Local.HasLegs(character)
	freeAt[character] = now + (if hasLegs then BITE.EAT else BITE.EAT_ALONE)

	local take = Local.TakeBody
	local body = if hasLegs and take then take(at) else nil
	local lying = if body then body.Frame() else CFrame.new(at + UP * Tune.MIDDLE_HIGH)
	local ball, threadColor = spiderFx.WornBall()
	local meal: TMeal = {
		Character = character,
		Torso = torso,
		Head = head,
		At = now,
		SnapAt = now + (if hasLegs then BITE.SNAP else BITE.SNAP_ALONE),
		IsCarried = hasLegs,
		Silk = if hasLegs and ball and threadColor then silkBundle.Take(ball, threadColor) else nil,
		Body = body,
		Killed = enemyImpacts.TakeKilled(at, Tune.KEPT_REACH, Tune.KEPT_SECONDS),
		Feet = at,
		Lying = lying,
		Tall = if body then body.Height else Tune.BURST_TALL,
		Side = if torso.CFrame:PointToObjectSpace(at).X >= 0 then 1 else -1,
		Tip = nil,
		HeldAt = lying.Position,
		DrawnSize = Vector3.zero,
		IsHeld = hasLegs,
		IsWrapped = false,
		IsShown = false,
		IsSnapped = false,
		SnappedAt = lying.Position,
	}
	if hasLegs then takeUp(meal) end
	Local.Bite(character, meal.SnapAt - now)
	table.insert(meals, meal)
	eating[character] = meal
end

-- The wearer's head through a meal (BodyPoseController.HeadOf): turned toward the bundle the legs bring, rearing as the
-- fangs spread, snapping down on the bite and chewing.
local function headOf(model: Model): (Vector3?, number, number)
	local meal = eating[model]
	if not meal then return nil, 0, 0 end
	local now = os.clock()
	local age = now - meal.At
	local since = now - meal.SnapAt
	local over = since - Tune.GULP
	if over >= Tune.HEAD_OFF then
		eating[model] = nil
		return nil, 0, 0
	end

	local release = 1 - smooth(over / Tune.HEAD_OFF)
	local weight = if meal.IsCarried then smooth((age - Tune.TIGHT) / (Tune.UP_AT - Tune.TIGHT)) * release else 0
	local nod
	if since < 0 then
		nod = Tune.NOD_REAR * smooth((age - Tune.TIGHT) / (meal.SnapAt - meal.At - Tune.TIGHT))
	else
		local snapped = smooth(since / Tune.NOD_SNAP)
		local chew = -Tune.NOD_BITE * math.exp(-since * Tune.NOD_DAMPER) * math.cos(since * Tune.CHEW_HZ * 2 * math.pi)
		nod = (Tune.NOD_REAR * (1 - snapped) + chew * snapped) * release
	end
	return if meal.IsCarried then meal.HeldAt else nil, weight, nod
end

-- One frame of a meal: true once it is over.
local function stepMeal(meal: TMeal, now: number): boolean
	if not meal.Character.Parent or not meal.Head.Parent then
		letGo(meal)
		return true
	end

	local age = now - meal.At
	if now < meal.SnapAt then
		if meal.IsCarried then stepSilk(meal, age) end
		return false
	end

	if not meal.IsSnapped then
		meal.IsSnapped = true
		meal.IsHeld = false
		meal.SnappedAt = pathAt(meal, age)
		if meal.Silk then silkBundle.Tear(meal.Silk) end
		snap(meal, now)
	end
	local silk = meal.Silk
	local u = (now - meal.SnapAt) / Tune.GULP
	if not silk or u >= 1 then
		letGo(meal)
		return true
	end

	-- What is left of the silk, bitten flat, is pulled in through the fangs.
	local mouth = mouthOf(meal.Head)
	local eased = smooth(u)
	silk.Mover.Joint.Transform = CFrame.lookAlong(meal.SnappedAt:Lerp(mouth.Position, eased), mouth.LookVector)
	drawBall(meal, silk, BITTEN_FLAT * (1 - eased * 0.9))
	return false
end

-- Builds one thing the next bite draws with, in the paint of a wearer whose bite is not ready yet: false when there is
-- none.
local function warm(): boolean
	local ball, threadColor = spiderFx.WornBall()
	if not ball or not threadColor then return true end
	local wearers = Local.Wearing("Bite", wearing)
	for _, character in wearers do
		local built = warmSteps[character] or 0
		if built == ALL_WARM or not Local.HasLegs(character) then continue end
		if not silkBundle.Warm(ball, threadColor, #wearers) then return true end
		spiderFx.Painted(Local.GlowOf(character, "Bite"), function()
			warmSteps[character] = if spiderFx.WarmWorn(built + 1) then built + 1 else ALL_WARM
		end)
		return true
	end

	return false
end

-- Lets go of every wearer who left.
local function forgetGone()
	for _, byWearer in { stacks, heatedFor, freeAt, promisedAt, eating, warmSteps } :: { { [Model]: any } } do
		for character in byWearer do
			if not character.Parent then byWearer[character] = nil end
		end
	end
end

-- Each wearer's steel as hot as the stacks they have left. Asked for only as those change, or `isAnew`: it looks the
-- piece's surfaces up.
local function heatSteel(now: number, isAnew: boolean)
	for character, own in stacks do
		while own[1] and own[1] <= now do
			table.remove(own, 1)
		end
		local count = #own
		if count == 0 then
			stacks[character] = nil
			heatedFor[character] = nil
			Local.Hold(character, "Bite", nil)
			continue
		end
		if heatedFor[character] == count and not isAnew then continue end
		heatedFor[character] = count
		local level = Tune.HEAT * count
		Local.Hold(character, "Bite", level, level * Tune.HEAT_PULSE)
	end
end

function Bite.Step(_dt: number, now: number)
	if now >= warmAt then warmAt = now + (if warm() then Tune.WARM_EVERY else Tune.WARM_LOOK) end
	local isSweep = now >= sweepAt
	if isSweep then
		sweepAt = now + Tune.SWEEP_EVERY
		forgetGone()
	end

	for index = #meals, 1, -1 do
		if not stepMeal(meals[index], now) then continue end
		meals[index] = meals[#meals]
		meals[#meals] = nil
	end
	heatSteel(now, isSweep)
end

-- A kill near a wearer whose fangs are free leaves bricks for them; a wearer's head follows its meal.
enemyImpacts.KeepsBricks = keepsBricks
Local.SetHeadOf(headOf)

return Bite
