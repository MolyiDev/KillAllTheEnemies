-- The shattered giant's hands as things that break: worn, their light runs out through the cracks; at the end the light lets go of all twelve pieces at
-- once and they drop, dead stone, and lie. Now and then a thread of it tries to take one up and fails; then it can, and pulls them together.
local coreGiantFx = require(script.Parent.coreGiantFx)
local coreGiantGround = require(script.Parent.coreGiantGround)
local coreLava = require(script.Parent.coreLava)
local creatureFx = require(script.Parent.creatureFx)
local shatteredBinds = require(script.Parent.shatteredBinds)
local shatteredBurst = require(script.Parent.shatteredBurst)
local shatteredFloor = require(script.Parent.shatteredFloor)

local shatteredHands = {}

local UP = Vector3.yAxis

-- Which piece hangs on which, and how far apart they are in a whole hand.
local JOINTS = table.freeze({
	table.freeze({ "Palm", "Cuff", 5 }),
	table.freeze({ "Palm", "FingerA", 4 }),
	table.freeze({ "Palm", "FingerB", 4 }),
	table.freeze({ "Palm", "FingerC", 4 }),
	table.freeze({ "Palm", "FingerD", 4 }),
	table.freeze({ "Palm", "Thumb", 4 }),
	table.freeze({ "FingerA", "TipA", 4 }),
	table.freeze({ "FingerB", "TipB", 4 }),
	table.freeze({ "FingerC", "TipC", 4 }),
	table.freeze({ "FingerD", "TipD", 4 }),
	table.freeze({ "Thumb", "TipThumb", 4 }),
})

local Tune = table.freeze({
	-- Mending: how many times light is called in, one after another.
	CALLS = 22,
	CALLS_EVERY = 0.042,
	-- Light out of its cracks: a puff this often once cracked (66%), and burning through (33%).
	LEAKS = table.freeze({ 0.34, 0.12 }),
	-- Lying, a thread jumps between two pieces this often.
	TRIES = NumberRange.new(1.1, 2.2),
	TRY_LIVES = 0.22,
	-- A piece this near the floor, that was over it, is down.
	DOWN = 2.6,
})

type THand = {
	Bone: (name: string) -> CFrame?,
	Cracked: number,
	LeaksAt: number,
	-- Broken: pieces still in the air.
	Falling: { [string]: boolean }?,
	IsLying: boolean,
	TriesAt: number,
}

local hands: { [string]: THand } = {}
local clock = 0
local random = Random.new()

local function handOf(id: string): THand?
	return hands[id]
end

-- `id`'s bones, called as he comes.
function shatteredHands.Set(id: string, bone: (name: string) -> CFrame?)
	hands[id] = { Bone = bone, Cracked = 0, LeaksAt = 0, Falling = nil, IsLying = false, TriesAt = 0 }
	local list = {}
	for index, joint in JOINTS do
		list[index] = {
			A = { Bone = joint[1], Offset = Vector3.zero },
			B = { Bone = joint[2], Offset = Vector3.zero },
			Rest = joint[3],
		}
	end
	shatteredBinds.Set(`Hand{id}`, bone, list, 9)
end

-- Worn so far: 0 whole, 1 cracked, 2 burning through. A step up is told at once, on all of it.
function shatteredHands.Crack(id: string, stage: number)
	local hand = handOf(id)
	if not hand or hand.Cracked == stage then return end
	local isWorse = stage > hand.Cracked
	hand.Cracked = stage
	if not isWorse then return end
	for index, name in { "Palm", "FingerB", "Cuff" } do
		creatureFx.Later((index - 1) * 0.04, function()
			local bone = hand.Bone(name)
			if not bone then return end
			shatteredBurst.Throw(bone.Position, UP, {
				{ "VioletHit", 1 },
				{ "RockChips", 10 },
				{ "VioletBars", 5 },
				{ "Violet", 6 },
				{ "Dust", 3 },
			})
		end)
	end
	local palm = hand.Bone("Palm")
	if palm then creatureFx.Shake(palm.Position, 1.1, 70) end
end

-- At 0: the light lets go of all of it.
function shatteredHands.Break(id: string)
	local hand = handOf(id)
	if not hand then return end
	hand.Cracked = 0
	hand.Falling, hand.IsLying = {}, false
	local palm = hand.Bone("Palm")
	if not palm then return end
	local at = palm.Position
	coreGiantFx.Burst(at, UP, 1)
	shatteredBurst.Throw(at, UP, {
		{ "VioletStreaks", 16 },
		{ "VioletShade", 12 },
		{ "Splinters", 14 },
		{ "Glints", 12 },
	})
	-- Out at every joint, from the palm to the tips.
	for index, joint in JOINTS do
		creatureFx.Later(0.02 + index * 0.012, function()
			local a, b = hand.Bone(joint[1]), hand.Bone(joint[2])
			if not a or not b then return end
			shatteredBurst.Throw(
				a.Position:Lerp(b.Position, 0.5),
				b.Position - a.Position,
				{ { "VioletBars", 4 }, { "RockChips", 5 } }
			)
		end)
	end
	for _, joint in JOINTS do
		(hand.Falling :: { [string]: boolean })[joint[2]] = true
	end
	(hand.Falling :: { [string]: boolean }).Palm = true
	coreGiantFx.Flash(at, 0.7, 52, 0.45, true)
	creatureFx.Shake(at, 3.2, 120)
end

-- It stirs, and pulls itself together.
function shatteredHands.Mend(id: string)
	local hand = handOf(id)
	if not hand then return end
	hand.Falling, hand.IsLying = nil, false
	shatteredBinds.Join(`Hand{id}`, nil, 0.5)
	local palm = hand.Bone("Palm")
	if palm then coreGiantFx.Under(palm.Position, 0.4, 7) end
	-- Light runs in from every piece to the palm, over and over, until they follow it.
	for index = 0, Tune.CALLS - 1 do
		creatureFx.Later(0.06 + index * Tune.CALLS_EVERY, function()
			local bone, to = hand.Bone(JOINTS[index % #JOINTS + 1][2]), hand.Bone("Palm")
			if not bone or not to or hand.Falling then return end
			shatteredBurst.Throw(bone.Position + UP, to.Position + UP * 3 - bone.Position, {
				{ "VioletStreaks", 2 },
				{ "Violet", 3 },
				{ "VioletChips", 2 },
				{ "Grit", 2 },
			})
		end)
	end
end

-- Whole again: shut with a clack.
function shatteredHands.Whole(id: string)
	local hand = handOf(id)
	if not hand then return end
	shatteredBinds.Hide(`Hand{id}`)
	local palm = hand.Bone("Palm")
	if not palm then return end
	shatteredBurst.Throw(palm.Position, UP, {
		{ "VioletCore", 1 },
		{ "VioletBars", 14 },
		{ "Violet", 12 },
		{ "RockChips", 12 },
		{ "Dust", 6 },
		{ "Glints", 8 },
	})
	coreGiantFx.Flash(palm.Position, 0.5, 40, 0.35, true)
	creatureFx.Shake(palm.Position, 1.8, 90)
end

function shatteredHands.Clear()
	for id in hands do
		shatteredBinds.Remove(`Hand{id}`)
	end
	table.clear(hands)
end

local function stepFalling(hand: THand, falling: { [string]: boolean })
	local left = 0
	for name in falling do
		local bone = hand.Bone(name)
		local _, floor = nil, nil
		if bone then
			_, floor = coreGiantGround.At(bone.Position + UP * 3)
		end
		if bone and floor and bone.Position.Y - floor.Y > Tune.DOWN then
			left += 1
			continue
		end
		falling[name] = nil
		if not bone then continue end
		local spot = floor or bone.Position
		local size = if name == "Palm" then 1 elseif name == "Cuff" then 0.7 else 0.35
		creatureFx.Shake(spot, 0.6 + 1.6 * size, 80)
		-- Into the lava: lavaTouch's to answer.
		local _, isLava = coreLava.Under(spot.X, spot.Z)
		if isLava then break end
		shatteredBurst.Throw(spot + UP * 0.5, UP, {
			{ "Grit", math.round(12 * size) },
			{ "Dust", math.round(8 * size) },
			{ "Chunks", math.round(5 * size) },
			{ "Press", math.round(5 * size) },
		})
		shatteredFloor.Ripple(spot, 1.6 + 1.6 * size, 3 + 5 * size, 34, 0.8 + 1.4 * size)
		-- Two a frame at most: a layer's copies are taken in turn.
		break
	end
	if left == 0 and next(falling) == nil then
		hand.Falling = nil
		hand.IsLying = true
		hand.TriesAt = clock + 1.4
	end
end

-- Once a frame after the hands are posed, `dt` of the enemies' time; shatteredBinds after it.
function shatteredHands.Step(dt: number)
	clock += dt
	if dt <= 0 then return end
	for id, hand in hands do
		if hand.Falling then
			stepFalling(hand, hand.Falling)
		elseif hand.IsLying and clock >= hand.TriesAt then
			hand.TriesAt = clock + random:NextNumber(Tune.TRIES.Min, Tune.TRIES.Max)
			local name = JOINTS[random:NextInteger(1, #JOINTS)][2]
			shatteredBinds.Join(`Hand{id}`, name, 0)
			creatureFx.Later(Tune.TRY_LIVES, function()
				if hand.IsLying then shatteredBinds.Snap(`Hand{id}`, name) end
			end)
		elseif hand.Cracked > 0 and clock >= hand.LeaksAt then
			hand.LeaksAt = clock + Tune.LEAKS[hand.Cracked] * random:NextNumber(0.6, 1.4)
			local joint = JOINTS[random:NextInteger(1, #JOINTS)]
			local bone = hand.Bone(joint[2])
			if not bone then continue end
			shatteredBurst.Throw(bone.Position + random:NextUnitVector() * 1.2, random:NextUnitVector() + UP * 0.5, {
				{ "Violet", 1 + hand.Cracked },
				{ "VioletChips", hand.Cracked },
				{ if hand.Cracked == 2 then "VioletBars" else "RockChips", 1 },
			})
		end
	end
end

return shatteredHands
