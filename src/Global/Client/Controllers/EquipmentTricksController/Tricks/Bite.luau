-- The Queen's Fangs drawn: a body gone down within the Spider Legs' reach has its head speared off by a leg (the one
-- whose stab is in it, else the nearest: the user, 2026-12-04, "the leg already aims for the head and snaps it off on
-- the stab"), the body falling on headless (its ragdoll) or bursting as any overkill does with its head left for the
-- leg (enemyImpacts' KeepsHead). The blade brings the head up to the face and holds it while the fangs spread; they
-- shut on the beat the server feeds the wearer (TricksCore.TRICKS.Bite.SNAP) and swallow it whole, as the Spider Queen
-- does a player, the meal running down to the egg on the chest as a bead of light. Without the legs only a body gone
-- down right at the fangs is eaten: they snap where they are. Every bite heats the fangs' steel red for as long as its
-- stack of damage lasts, hotter with each one.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local enemyImpacts = require(script.Parent.Parent.Parent.Parent.Utils.enemyImpacts)
local spiderFx = require(script.Parent.Parent.Parent.Parent.Utils.spiderFx)
local Local = require(script.Parent.Parent.Local)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)

local BITE = TricksCore.TRICKS.Bite
local UP = Vector3.yAxis

local Tune = table.freeze({
	-- The fangs' bite point, in the wearer's head's frame (studs): the fang tips under the chin. The blade holds the head
	-- up at OFFER, in the torso's frame (the legs hang from it), its x toward the carrying leg's side: just before the
	-- mouth on that side, where an upper leg's blade reaches it without crossing the face (make_brood.py's solver), and
	-- the wearer's head turns down and toward it (HEAD_*: BodyPoseController's HeadOf, held to a little) so the fangs
	-- meet it. Held in the head's frame, the point moved as the head turned and the legs crossed the face reaching it.
	MOUTH = Vector3.new(0, -0.6, -1.05),
	OFFER = Vector3.new(0.5, 0.9, -1.7),
	-- The wearer's head: turned toward the meal from SPEAR, wholly by HELD_AT, let go over HEAD_OFF after the gulp. The
	-- bite: reared NOD_REAR (radians, up) as the fangs spread over the hold, snapped down NOD_BITE on the snap over
	-- NOD_SNAP, then chewing up and down CHEW_HZ times a second, dying at NOD_DAMPER.
	HEAD_OFF = 0.35,
	NOD_REAR = math.rad(6),
	NOD_BITE = math.rad(12),
	NOD_SNAP = 0.05,
	CHEW_HZ = 5,
	NOD_DAMPER = 5,
	-- A head with no body to come off (killed off screen, past the corpse cap): this high over the feet it went down on.
	HEAD_HIGH = 4.4,
	-- An overkill's kept head is the one this near the body's feet, kept this recently; a head with nothing to say its
	-- colour wears the skin of the body killed this near. The fangs are taken for free this long before this client
	-- reckons they are: it hears of each bite a network trip after the server ate it, and a stab every 0.4 s lands
	-- kills right on the edge, which threw the head (and drew the bite in SKIN) when the server ate it after all.
	KEPT_REACH = 3,
	KEPT_SECONDS = 0.5,
	FREE_SLACK = 0.15,
	-- A meal, seconds from when the body went down: the blade is in the head by SPEAR (it waits where it came off),
	-- brings it up to the fangs by HELD_AT (arced ARC studs up, turning TUMBLE turns), worried there until the snap
	-- (BITE.SNAP); then the fangs pull it off the blade and in, shrinking away, over GULP.
	SPEAR = 0.12,
	HELD_AT = 0.55,
	ARC = 0.8,
	TUMBLE = 0.5,
	WORRY = math.rad(14),
	WORRY_HZ = 11,
	GULP = 0.18,
	-- A head is the overkill's head piece (enemyImpacts' HeadTemplate), or a block this size when the kit is not in the
	-- place.
	HEAD_SIZE = Vector3.new(1, 1.2, 1),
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
	-- A head's colour when the game does not say.
	SKIN = Color3.fromRGB(120, 150, 95),
	-- The egg on the chest, in the root's frame: where the meal goes down to.
	EGG = Vector3.new(0, 0.1, -0.75),
})

type TMeal = {
	Character: Model,
	-- What the legs hang from, which the head is held up in the frame of (the root when the body has no Torso).
	Torso: BasePart,
	Head: BasePart,
	-- When it went down, and when the fangs shut: SNAP after with the legs, SNAP_ALONE without.
	At: number,
	SnapAt: number,
	-- The head (nil without the legs: the fangs snap where they are), where it came off, the side it was on (1 right),
	-- its colour and size.
	Piece: BasePart?,
	From: Vector3,
	Side: number,
	Color: Color3,
	Size: Vector3,
	-- The leg holds it now; the fangs have shut; where it was as they shut; where the wearer's head last turned toward
	-- (it keeps facing there while it turns back, once the head is swallowed).
	IsHeld: boolean,
	IsSnapped: boolean,
	SnappedAt: Vector3,
	LookedAt: Vector3,
}

local Bite = {}

local meals: { TMeal } = {}
-- When each stack of each wearer runs out.
local stacks: { [Model]: { number } } = {}
-- When each wearer's fangs are free again (the server eats one at a time, as each body goes down), and the meal their
-- head turns toward and bites (the last).
local freeAt: { [Model]: number } = {}
local eating: { [Model]: TMeal } = {}
local wearing: { Model } = {}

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

-- The crunch and the meal going down, in the colour the fangs are painted.
local function crunch(meal: TMeal, mouth: CFrame)
	spiderFx.WornCrunch(mouth.Position, mouth.LookVector, meal.Color)
	swallow(meal.Character, meal.Head)
end

local function snapped(meal: TMeal, now: number)
	local mouth = mouthOf(meal.Head)
	spiderFx.Painted(Local.GlowOf(meal.Character, "Bite"), function()
		crunch(meal, mouth)
	end)
	local own = stacks[meal.Character] or {}
	stacks[meal.Character] = own
	if #own >= math.floor(BITE.MOST / BITE.STACK + 0.5) then table.remove(own, 1) end
	table.insert(own, now + BITE.SECONDS)
	Local.Flare(meal.Character, "Bite", Tune.SNAP_FLARE, Tune.SNAP_FLARE_SECONDS, now)
	Local.Shake(mouth.Position, Tune.SHAKE, if meal.Character == Players.LocalPlayer.Character then 1 else 0.5)
	Local.PlayBrood("Bite", mouth.Position)
end

-- Where the blade takes the head `age` into the meal: where it came off, up along an arc to the fangs, worried there.
-- The head is drawn here and the blade follows it, so a leg that falls short never drags the head about.
local function pathAt(meal: TMeal, age: number): Vector3
	if age < Tune.SPEAR then return meal.From end
	local offer = Tune.OFFER
	local held = meal.Torso.CFrame:PointToWorldSpace(Vector3.new(offer.X * meal.Side, offer.Y, offer.Z))
	local u = smooth((age - Tune.SPEAR) / (Tune.HELD_AT - Tune.SPEAR))
	if u < 1 then return meal.From:Lerp(held, u) + UP * (Tune.ARC * math.sin(u * math.pi)) end
	return held
end

-- The head as drawn `age` into the meal: where it came off until the blade is in it, then along its path, facing the
-- wearer and turning over on its way up.
local function headFrame(meal: TMeal, age: number): CFrame
	local at = pathAt(meal, age)
	local turned = if age >= Tune.SPEAR then 1 - smooth((age - Tune.SPEAR) / (Tune.HELD_AT - Tune.SPEAR)) else 0
	local toward = meal.Head.Position - at
	toward = Vector3.new(toward.X, 0, toward.Z)
	local facing = if toward.Magnitude > 1e-3 then CFrame.lookAlong(at, toward.Unit) else CFrame.new(at)
	-- Worried at the fangs: turned on the blade, never shaken off it (a blade's spring cannot follow a shake).
	local worry = if age >= Tune.HELD_AT then Tune.WORRY * math.sin(age * Tune.WORRY_HZ * 2 * math.pi) else 0
	return facing * CFrame.Angles(turned * Tune.TUMBLE * 2 * math.pi, worry, worry * 0.5)
end

local function newPiece(color: Color3, at: Vector3): BasePart
	local template = enemyImpacts.HeadTemplate()
	local piece = if template then template:Clone() else Instance.new("Part")
	piece.Name = "EatenHead"
	if not template then piece.Size = Tune.HEAD_SIZE end
	piece.Color = color
	piece.Anchored = true
	piece.CanCollide = false
	piece.CanQuery = false
	piece.CanTouch = false
	piece.CastShadow = false
	piece.CFrame = CFrame.new(at)
	piece.Parent = Workspace
	return piece
end

-- Whether a body going down with its head at `at` will be eaten: a wearer of the fangs and the legs whose fangs are free
-- has it within the legs' reach. Its overkill then leaves the head for the leg (enemyImpacts.KeepsHead).
local function keepsHead(at: Vector3): boolean
	local now = os.clock()
	for _, character in Local.Wearing("Bite", wearing) do
		if now < (freeAt[character] or 0) - Tune.FREE_SLACK or not Local.HasLegs(character) then continue end
		local root = character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then continue end
		local offset = at - root.Position
		if math.abs(offset.Y) > Tune.RISE then continue end
		if offset.X * offset.X + offset.Z * offset.Z <= BITE.RADIUS * BITE.RADIUS then return true end
	end

	return false
end

function Bite.Fired(_what: number, character: Model, root: BasePart, at: Vector3, _isSelf: boolean)
	local head = character:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then return end
	local found = character:FindFirstChild("Torso")
	local torso = if found and found:IsA("BasePart") then found else root
	local now = os.clock()
	local hasLegs = Local.HasLegs(character)
	freeAt[character] = now + (if hasLegs then BITE.EAT else BITE.EAT_ALONE)

	local from, color = at + UP * Tune.HEAD_HIGH, Tune.SKIN
	local piece: BasePart? = nil
	if hasLegs then
		local take = Local.TakeHead
		local taken = if take then take(at) else nil
		if taken then
			from, color = taken.At, taken.Color
		else
			local kept, keptColor = enemyImpacts.TakeKeptHead(at, Tune.KEPT_REACH, Tune.KEPT_SECONDS)
			if kept then
				from, color = kept, keptColor or color
			else
				color = enemyImpacts.SkinNear(at, Tune.KEPT_REACH, Tune.KEPT_SECONDS) or color
			end
		end
		piece = newPiece(color, from)
	end

	local meal: TMeal = {
		Character = character,
		Torso = torso,
		Head = head,
		At = now,
		SnapAt = now + (if hasLegs then BITE.SNAP else BITE.SNAP_ALONE),
		Piece = piece,
		From = from,
		Side = if torso.CFrame:PointToObjectSpace(at).X >= 0 then 1 else -1,
		Color = color,
		Size = if piece then piece.Size else Tune.HEAD_SIZE,
		IsHeld = hasLegs,
		IsSnapped = false,
		SnappedAt = from,
		LookedAt = from,
	}
	if hasLegs then
		-- Held up to the fangs on the side of the leg that carries it, where its blade reaches.
		meal.Side = Local.Skewer(character, from, function(): Vector3?
			if not meal.IsHeld then return nil end
			return pathAt(meal, os.clock() - meal.At)
		end) or meal.Side
		Local.PlayBrood("Grab", from)
	end
	Local.Bite(character, meal.SnapAt - now)
	table.insert(meals, meal)
	eating[character] = meal
end

-- The wearer's head through a meal (BodyPoseController.HeadOf): turned toward the head the legs bring, rearing as the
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
	local weight = if meal.Piece then smooth((age - Tune.SPEAR) / (Tune.HELD_AT - Tune.SPEAR)) * release else 0
	local nod
	if since < 0 then
		nod = Tune.NOD_REAR * smooth((age - Tune.SPEAR) / (meal.SnapAt - meal.At - Tune.SPEAR))
	else
		local snap = smooth(since / Tune.NOD_SNAP)
		local chew = -Tune.NOD_BITE * math.exp(-since * Tune.NOD_DAMPER) * math.cos(since * Tune.CHEW_HZ * 2 * math.pi)
		nod = (Tune.NOD_REAR * (1 - snap) + chew * snap) * release
	end
	local piece = meal.Piece
	if piece and piece.Parent then meal.LookedAt = piece.Position end
	return if meal.Piece then meal.LookedAt else nil, weight, nod
end

-- One frame of a meal: true once it is over.
local function stepMeal(meal: TMeal, now: number): boolean
	local piece = meal.Piece
	if not meal.Character.Parent or not meal.Head.Parent then
		meal.IsHeld = false
		if piece then piece:Destroy() end
		return true
	end

	if now < meal.SnapAt then
		if piece then piece.CFrame = headFrame(meal, now - meal.At) end
		return false
	end

	if not meal.IsSnapped then
		meal.IsSnapped = true
		meal.IsHeld = false
		if piece then meal.SnappedAt = piece.Position end
		snapped(meal, now)
	end
	if not piece then return true end

	-- Swallowed whole: pulled in through the fangs, gone into the mouth.
	local u = (now - meal.SnapAt) / Tune.GULP
	if u >= 1 then
		piece:Destroy()
		return true
	end
	local mouth = mouthOf(meal.Head)
	local eased = smooth(u)
	piece.Size = meal.Size * (1 - eased * 0.9)
	piece.CFrame = CFrame.lookAlong(meal.SnappedAt:Lerp(mouth.Position, eased), mouth.LookVector)
	return false
end

function Bite.Step(_dt: number, now: number)
	for index = #meals, 1, -1 do
		if not stepMeal(meals[index], now) then continue end
		meals[index] = meals[#meals]
		meals[#meals] = nil
	end

	for character, own in stacks do
		while own[1] and own[1] <= now do
			table.remove(own, 1)
		end
		if not character.Parent or #own == 0 then
			stacks[character] = nil
			Local.Hold(character, "Bite", nil)
			continue
		end
		local level = Tune.HEAT * #own
		Local.Hold(character, "Bite", level, level * Tune.HEAT_PULSE)
	end

	for character in freeAt do
		if not character.Parent then freeAt[character] = nil end
	end
	for character in eating do
		if not character.Parent then eating[character] = nil end
	end
end

-- An overkill near a wearer whose fangs are free leaves its head for the legs; a wearer's head follows its meal.
enemyImpacts.KeepsHead = keepsHead
Local.SetHeadOf(headOf)

return Bite
