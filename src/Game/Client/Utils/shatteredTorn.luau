-- The floor torn out by the shattered giant's hand: his claws rake a strip of it open, lava stands where it was, and what they rip out goes up as slabs of
-- that very floor, its bricks on top and broken rock under it still dripping, to turn over him on threads of his light until he lets one drop. A
-- slab that lands breaks, or (the Core's) stands on its edge where it fell. Where each is, is what is hit: Place says it.
local coreBlocks = require(script.Parent.coreBlocks)
local coreGiantCrack = require(script.Parent.coreGiantCrack)
local coreGiantFx = require(script.Parent.coreGiantFx)
local coreGiantGround = require(script.Parent.coreGiantGround)
local coreGiantLayers = require(script.Parent.coreGiantLayers)
local creatureFx = require(script.Parent.creatureFx)
local dinoFx = require(script.Parent.dinoFx)
local shatteredBeats = require(script.Parent.shatteredBeats)
local shatteredBinds = require(script.Parent.shatteredBinds)
local shatteredBurst = require(script.Parent.shatteredBurst)
local shatteredFloor = require(script.Parent.shatteredFloor)

local shatteredTorn = {}

local UP = Vector3.yAxis

local Tune = table.freeze({
	-- A slab: this wide and long, of four blocks of the floor as thick as this, and so much broken rock under them.
	WIDE = 8,
	THICK = 2.2,
	UNEVEN = 0.7,
	ROOTS = 5,
	-- Ripped: it jumps up JERK studs in RIPS seconds, hangs crooked, and is flung to its place over him in FLIES seconds.
	JERK = 5,
	RIPS = 0.16,
	FLIES = 0.9,
	ARC = 9,
	-- Over him: how far out, how high over the floor, how long one round takes, and how it bobs and tumbles (the moves' own: scenes.py's ORBIT).
	OUT = 21,
	HIGH = 35,
	ROUND = 5,
	BOB = 1.6,
	TIPS = 0.34,
	-- A drop: over its mark by CARRIED of the time, held there shaking until it falls for the last FALLS seconds.
	CARRIED = 0.52,
	-- Drawn back this far first, for so long: the hand's wind up (its clip RipDrop).
	BACK = 5,
	BACK_FOR = 0.24,
	HANGS_AT = 30,
	FALLS = 0.3,
	-- It lands: the ring of blocks it sends out, and how wide it stands the floor up.
	LANDS = 6.5,
	-- Standing (the Core's), it lies this deep in the floor.
	SUNK = 1.4,
	-- Drops off its underside, one slab's in so many seconds.
	DRIPS = 0.16,
	LAVA_HOLD = 10,
	-- The rock torn off under it is still molten, and cools to this share in COOLS seconds, in so many steps; the fall fans it up again.
	SKIN = 12,
	COOLS = 6,
	COOLED = 0.35,
	STEPS = 10,
	-- Falling, it burns behind it this often.
	BURNS = 0.035,
})

type TBit = { Block: coreBlocks.TBlock, Offset: CFrame }
type TState = "Ripped" | "Flies" | "Turns" | "Carried" | "Stands"
type TSlab = {
	Bits: { TBit },
	At: CFrame,
	State: TState,
	Since: number,
	From: CFrame,
	Slot: number,
	Of: number,
	Tumble: Vector3,
	Target: Vector3?,
	Seconds: number,
	Stands: number?,
	DripsAt: number,
	Shaken: number,
	Lean: number,
	-- How hot its underside is drawn (a step of MOLTEN), and when it was ripped.
	Hot: number,
	RippedAt: number,
}
type TRake = { Frame: CFrame, Long: number, Wide: number, Bone: () -> Vector3? }

local SIDES = table.freeze({
	Enum.NormalId.Bottom,
	Enum.NormalId.Front,
	Enum.NormalId.Back,
	Enum.NormalId.Left,
	Enum.NormalId.Right,
})
-- Dark at first, hot last: orange and brown, never a plain red, which reads as blood.
local MOLTEN = {}
for step = 0, Tune.STEPS do
	local u = step / Tune.STEPS
	MOLTEN[step] = if u < 0.5
		then Color3.fromRGB(56, 32, 24):Lerp(Color3.fromRGB(222, 128, 40), u * 2)
		else Color3.fromRGB(222, 128, 40):Lerp(Color3.fromRGB(255, 176, 70), u * 2 - 1)
end

local slabs: { [number]: TSlab } = {}
local rake: TRake? = nil
local boneOf: ((name: string) -> CFrame?)? = nil
local groundOf: (() -> CFrame)? = nil
local clock = 0
-- When his hand began to come down on the strip: the slabs go round by it.
local rippedAt = 0
local random = Random.new()

-- Whose he is: his bones, and his Root's place on the floor, which the slabs go round.
function shatteredTorn.SetHost(bone: (name: string) -> CFrame?, ground: () -> CFrame)
	boneOf, groundOf = bone, ground
end

-- The claws are in the floor at the strip's near end, raking along `frame`'s +Z (its middle) through `long` by `wide` in `seconds`: lava stands in it for
-- `hold` seconds after. `claws`: where they are.
function shatteredTorn.Rake(
	frame: CFrame,
	long: number,
	wide: number,
	seconds: number,
	claws: () -> Vector3?,
	hold: number?
)
	local near = frame * Vector3.new(0, 0, -long / 2)
	local _, floor = coreGiantGround.At(near + UP * 3)
	local spot = floor or near
	local way = frame.ZVector
	rippedAt = clock - shatteredBeats.Rip.In
	rake = { Frame = frame, Long = long, Wide = wide, Bone = claws }
	coreGiantCrack.Open(near, way, long, wide, seconds, hold or Tune.LAVA_HOLD)
	shatteredFloor.Crown(spot, 2, wide * 0.62, 4.4, 0.4, way)
	shatteredBurst.Throw(spot + UP, UP, {
		{ "VioletCore", 1 },
		{ "VioletBars", 10 },
		{ "Chunks", 7 },
		{ "Grit", 18 },
		{ "Dust", 8 },
		{ "FireStreaks", 8 },
	})
	coreGiantFx.Flash(spot + UP * 3, 0.5, 36, 0.4)
	creatureFx.Shake(spot, 2.8, 100)
end

function shatteredTorn.StopRake()
	rake = nil
	shatteredFloor.StopPlough("Torn")
end

-- Molten under its crust: the lava's own skin on every side but its top.
local function lick(block: coreBlocks.TBlock)
	local part = block.Part
	coreBlocks.Light(block)
	for _, face in SIDES do
		local skin = Instance.new("Texture")
		skin.Face = face
		skin.Texture = coreGiantCrack.SKIN
		skin.StudsPerTileU, skin.StudsPerTileV = Tune.SKIN, Tune.SKIN
		skin.OffsetStudsU, skin.OffsetStudsV = random:NextNumber(0, Tune.SKIN), random:NextNumber(0, Tune.SKIN)
		skin.Parent = part
	end
end

-- The slabs go round him as if his hand had begun to rip them `seconds` ago.
function shatteredTorn.Since(seconds: number)
	rippedAt = clock - seconds
end

-- Slab `index` of `count`, out of the strip `share` of the way along it.
function shatteredTorn.Rip(index: number, count: number, frame: CFrame, long: number, share: number)
	shatteredTorn.Break(index)
	local middle = frame * Vector3.new(0, 0, (share - 0.5) * long)
	local bits: { TBit } = {}
	local half = Tune.WIDE / 4
	for quarter = 0, 3 do
		local x, z = (quarter % 2 * 2 - 1) * half, (quarter // 2 * 2 - 1) * half
		local cell = coreBlocks.Read(frame:VectorToWorldSpace(Vector3.new(x, 0, z)) + middle)
			or coreBlocks.Read(frame * Vector3.new(7, 0, 0))
		if not cell then continue end
		cell.Color = coreBlocks.Toned(cell.Color, 0.12)
		local thick = Tune.THICK + random:NextNumber(-Tune.UNEVEN, Tune.UNEVEN)
		local block = coreBlocks.Take(cell, Vector3.new(half * 2, thick, half * 2))
		if not block then continue end
		table.insert(bits, {
			Block = block,
			Offset = CFrame.new(x, -thick / 2 + random:NextNumber(-0.2, 0.2), z)
				* CFrame.Angles(random:NextNumber(-0.05, 0.05), 0, random:NextNumber(-0.05, 0.05)),
		})
	end
	local first = bits[1]
	for root = 1, if first and dinoFx.SolidShare() > 0.4 then Tune.ROOTS else 2 do
		if not first then break end
		-- The rock it stood on, broken off under it.
		local cell = table.clone(first.Block.Cell)
		cell.Skin = nil
		cell.Color = cell.Color:Lerp(coreGiantLayers.ROCK.Deep, random:NextNumber(0.45, 0.75))
		local size = Vector3.new(random:NextNumber(1.8, 3.4), random:NextNumber(1.6, 3.2), random:NextNumber(1.8, 3.4))
		local block = coreBlocks.Take(cell, size)
		if not block then break end
		local turn = root / Tune.ROOTS * 2 * math.pi
		if root % 2 == 1 then lick(block) end
		local far = if root == 1 then 0 else random:NextNumber(1.2, 2.3)
		table.insert(bits, {
			Block = block,
			Offset = CFrame.new(math.cos(turn) * far, -Tune.THICK - size.Y * 0.32, math.sin(turn) * far)
				* CFrame.Angles(random:NextNumber(-0.4, 0.4), random:NextNumber(0, 3), random:NextNumber(-0.4, 0.4)),
		})
	end
	local rest = CFrame.new(middle) * frame.Rotation
	slabs[index] = {
		Bits = bits,
		At = rest,
		State = "Ripped",
		Since = clock,
		From = rest,
		Slot = index,
		Of = count,
		Tumble = random:NextUnitVector(),
		Target = nil,
		Seconds = 0,
		Stands = nil,
		DripsAt = 0,
		Shaken = 0,
		Lean = random:NextNumber(0.5, 0.8),
		Hot = -1,
		RippedAt = clock,
	}
	local color = first and first.Block.Cell.Color or Color3.new(0.5, 0.5, 0.5)
	coreGiantFx.Palm(middle, color, 0.6)
	shatteredBurst.Throw(middle + UP, UP, { { "Grit", 12 }, { "FireStreaks", 7 }, { "Splash", 3 }, { "Dust", 4 } })
	creatureFx.Shake(middle, 1.6, 80)
end

-- Its place over him, in the world.
local function placeOver(slab: TSlab): CFrame
	local ground = if groundOf then groundOf() else CFrame.identity
	local since, order = clock - rippedAt, slab.Slot - 1
	local turn = 2 * math.pi * (since / Tune.ROUND + order / slab.Of) + 0.6
	local at = ground.Position
		+ Vector3.new(
			math.sin(turn) * Tune.OUT,
			Tune.HIGH + Tune.BOB * math.sin(1.3 * since + 2 * order),
			math.cos(turn) * Tune.OUT
		)
	return CFrame.new(at)
		* CFrame.Angles(0, turn * 0.6, 0)
		* CFrame.fromAxisAngle(slab.Tumble, Tune.TIPS * math.sin(clock * 0.9 + slab.Slot))
end

-- Where slab `index` is; nil while there is none.
function shatteredTorn.Place(index: number): CFrame?
	local slab = slabs[index]
	return if slab then slab.At else nil
end

-- How far along `way` (level) from `from` the first slab stands that is in the way of it; nil without one.
function shatteredTorn.Shade(from: Vector3, way: Vector3): number?
	local nearest = nil :: number?
	for _, slab in slabs do
		if slab.State ~= "Stands" then continue end
		local off = (slab.At.Position - from) * Vector3.new(1, 0, 1)
		local ahead = off:Dot(way)
		if ahead < 0 or (off - way * ahead).Magnitude > Tune.WIDE / 2 then continue end
		if not nearest or ahead < nearest then nearest = ahead end
	end
	return nearest
end

-- His hand flicks: slab `index` goes over `at` and is down on it in `seconds`. `stands`: it stands there on its edge for so long.
function shatteredTorn.Drop(index: number, at: Vector3, seconds: number, stands: number?)
	local slab = slabs[index]
	if not slab or slab.State == "Stands" then return end
	local _, floor = coreGiantGround.At(at + UP * 3)
	slab.State = "Carried"
	slab.Since = clock
	slab.From = slab.At
	slab.Target = floor or at
	slab.Seconds = seconds
	slab.Stands = stands
	shatteredBurst.Throw(slab.At.Position, UP, { { "VioletHit", 1 }, { "VioletChips", 6 }, { "Dust", 3 } })
end

-- Struck at `at` while it hangs over him.
function shatteredTorn.Hurt(index: number, at: Vector3)
	local slab = slabs[index]
	if not slab then return end
	slab.Shaken = clock
	shatteredBurst.Throw(at, UP, { { "RockHit", 1 }, { "RockChips", 5 } })
end

-- What was molten of it goes out as it breaks: a lump of rock again.
local function scatter(slab: TSlab, at: Vector3, out: number, up: number)
	for _, bit in slab.Bits do
		coreBlocks.Cool(bit.Block)
		local off = bit.Block.Frame.Position - at
		local way = off * Vector3.new(1, 0, 1)
		way = if way.Magnitude > 0.2 then way.Unit else random:NextUnitVector()
		coreBlocks.Throw(
			bit.Block,
			way * out * random:NextNumber(0.6, 1.3) + UP * up * random:NextNumber(0.5, 1.3),
			random:NextNumber(4, 10)
		)
	end
	table.clear(slab.Bits)
end

-- Slab `index` broken where it is: shot apart, or let go of by a hand that broke.
function shatteredTorn.Break(index: number)
	local slab = slabs[index]
	if not slab then return end
	slabs[index] = nil
	shatteredBinds.Remove(`Slab{index}`)
	local at = slab.At.Position
	scatter(slab, at, 20, 12)
	shatteredBurst.Throw(at, UP, {
		{ "VioletCore", 1 },
		{ "VioletBars", 10 },
		{ "Chunks", 9 },
		{ "Dust", 8 },
		{ "Grit", 16 },
		{ "Glints", 6 },
	})
	creatureFx.Shake(at, 1.4, 90)
end

local function land(index: number, slab: TSlab, at: Vector3)
	shatteredBinds.Remove(`Slab{index}`)
	local color = coreGiantGround.At(at + UP * 2)
	coreGiantFx.Palm(at, color, 1.15)
	shatteredBurst.Throw(at + UP * 1.5, UP, {
		{ "Chunks", 9 },
		{ "Grit", 16 },
		{ "FireStreaks", 8 },
		{ "FireCore", 1 },
		{ "FireBars", 12 },
		{ "FireGlow", 1 },
	})
	-- What was molten under it is thrown out from there.
	shatteredBurst.Splash(at, 4, 26)
	creatureFx.Later(0.04, function()
		for turn = 1, 5 do
			local way = Vector3.new(math.cos(turn * 1.257), 0, math.sin(turn * 1.257))
			shatteredBurst.Throw(at + way * 3 + UP * 0.8, (way + UP * 0.25).Unit, { { "Press", 3 }, { "Dust", 2 } })
		end
	end)
	shatteredFloor.Ripple(at, 4, Tune.LANDS + 3, 42, 2.8)
	coreGiantFx.Flash(at + UP * 3, 0.45, 34, 0.3)
	creatureFx.Shake(at, 2.6, 100)
	if slab.Stands then
		slab.State = "Stands"
		slab.Since = clock
		return
	end
	slabs[index] = nil
	scatter(slab, at, 26, 30)
end

-- All of them let go: he is gone; or, with `isHand`, only his hand is: one that falls falls on, one that stands stands.
function shatteredTorn.LetGo(isHand: boolean?)
	shatteredTorn.StopRake()
	for index, slab in slabs do
		if isHand and (slab.State == "Carried" or slab.State == "Stands") then continue end
		shatteredTorn.Break(index)
	end
end

function shatteredTorn.Clear()
	rake = nil
	for index, slab in slabs do
		for _, bit in slab.Bits do
			coreBlocks.Free(bit.Block)
		end
		shatteredBinds.Remove(`Slab{index}`)
	end
	table.clear(slabs)
end

local function heat(slab: TSlab, share: number)
	local step = math.round(math.clamp(share, 0, 1) * Tune.STEPS)
	if step == slab.Hot then return end
	slab.Hot = step
	for _, bit in slab.Bits do
		if bit.Block.IsLit then bit.Block.Part.Color = MOLTEN[step] end
	end
end

local function hold(index: number)
	local bones = boneOf
	if not bones then return end
	local name = `Slab{index}`
	shatteredBinds.Set(name, function(bone)
		if bone ~= "Slab" then return bones(bone) end
		local slab = slabs[index]
		return if slab then slab.At * CFrame.new(0, -Tune.THICK, 0) else nil
	end, { { A = { Bone = "Heart", Offset = UP * 3 }, B = { Bone = "Slab", Offset = Vector3.zero }, Rest = 24 } }, 5)
	shatteredBinds.Join(name)
end

local function stepSlab(index: number, slab: TSlab)
	local age = clock - slab.Since
	local at = slab.At
	local hot = math.max(1 - (clock - slab.RippedAt) / Tune.COOLS, Tune.COOLED)
	if slab.State == "Ripped" then
		-- Out with a jerk, crooked, and held there a moment by nothing but his pull.
		local u = math.min(age / Tune.RIPS, 1)
		local up = Tune.JERK * (1 - (1 - u) ^ 2.4) + age * 5
		at = slab.From * CFrame.new(0, up, 0) * CFrame.Angles(slab.Lean * (1 - (1 - u) ^ 2), 0, 0.3 * slab.Tumble.X * u)
		if age > Tune.RIPS + 0.12 then
			slab.State, slab.Since, slab.From = "Flies", clock, at
			hold(index)
		end
	elseif slab.State == "Flies" then
		local u = math.min(age / Tune.FLIES, 1)
		local eased = u * u * (3 - 2 * u)
		at = slab.From:Lerp(placeOver(slab), eased) + UP * Tune.ARC * math.sin(math.pi * u) * (1 - u)
		if u >= 1 then slab.State = "Turns" end
	elseif slab.State == "Turns" then
		at = placeOver(slab)
		local since = clock - slab.Shaken
		if since < 0.2 then
			at += random:NextUnitVector() * 0.5 * (1 - since / 0.2)
		end
	elseif slab.State == "Carried" and slab.Target then
		local over = slab.Target + UP * Tune.HANGS_AT
		local falls = slab.Seconds - Tune.FALLS
		local level = CFrame.new(over)
			* slab.From.Rotation:Lerp(
				CFrame.Angles(0, index, 0) * (if slab.Stands then CFrame.Angles(math.pi / 2, 0, 0) else CFrame.identity),
				1
			)
		if age < falls then
			local u = math.clamp((age - Tune.BACK_FOR) / (slab.Seconds * Tune.CARRIED - Tune.BACK_FOR), 0, 1)
			local eased = 1 - (1 - u) ^ 3
			-- Lifted a little as it is held: the breath before the fall.
			local breath = math.clamp((age - falls + 0.25) / 0.25, 0, 1)
			at = slab.From:Lerp(level, eased) + UP * 2.2 * breath
			if u <= 0 then
				local away = (slab.From.Position - level.Position) * Vector3.new(1, 0, 1)
				local back = math.sin(math.clamp(age / Tune.BACK_FOR, 0, 1) * math.pi) * Tune.BACK
				if away.Magnitude > 1 then
					at += (away.Unit + UP * 0.5) * back
				end
			end
			if u >= 1 then
				at += random:NextUnitVector() * 0.16
			end
		else
			local u = math.clamp((age - falls) / Tune.FALLS, 0, 1)
			local rest = if slab.Stands then Tune.WIDE / 2 - Tune.SUNK else Tune.THICK
			at = level + UP * (2.2 - (Tune.HANGS_AT + 2.2 - rest) * u * u)
			hot = 1
			if clock >= slab.DripsAt then
				slab.DripsAt = clock + Tune.BURNS
				shatteredBurst.Throw(at.Position + UP * 2, UP, { { "Embers", 4 }, { "Soot", 1 } })
			end
			if slab.Shaken >= 0 then
				slab.Shaken = -1
				shatteredBinds.Snap(`Slab{index}`)
			end
			if u >= 1 then
				slab.At = at
				land(index, slab, slab.Target)
				if slabs[index] ~= slab then return end
			end
		end
	elseif slab.State == "Stands" then
		heat(slab, 1 - age / Tune.COOLS)
		if slab.Stands and age > slab.Stands then
			shatteredTorn.Break(index)
			return
		end
		-- Still, but the eye goes round it: placed again so that it is seen through from near.
		for _, bit in slab.Bits do
			coreBlocks.Place(bit.Block, bit.Block.Frame)
		end
		return
	end
	slab.At = at
	heat(slab, hot)
	for _, bit in slab.Bits do
		coreBlocks.Place(bit.Block, at * bit.Offset)
	end
	if clock >= slab.DripsAt and slab.State ~= "Carried" then
		slab.DripsAt = clock + Tune.DRIPS * random:NextNumber(0.6, 1.6) * (if slab.State == "Turns" then 2 else 1)
		local under = at * Vector3.new(random:NextNumber(-3, 3), -Tune.THICK - 1, random:NextNumber(-3, 3))
		shatteredBurst.Throw(under, -UP, { { "Drop", 1 }, { "Grit", 1 } })
	end
end

-- Once a frame after his bones are posed, `dt` of the enemies' time; shatteredBinds, shatteredFloor and coreBlocks after it.
function shatteredTorn.Step(dt: number)
	clock += dt
	if dt <= 0 then return end
	local running = rake
	local claws = if running then running.Bone() else nil
	if running and claws then
		-- Along the strip at the floor's height, the heap before the claws.
		local own = running.Frame:PointToObjectSpace(claws)
		if own.Z < running.Long / 2 then
			local at = running.Frame * Vector3.new(0, 0, math.max(own.Z, -running.Long / 2))
			shatteredFloor.Plough("Torn", at, running.Frame.ZVector, running.Wide / 2)
		else
			shatteredTorn.StopRake()
		end
	end
	for index, slab in slabs do
		stepSlab(index, slab)
	end
end

return shatteredTorn
