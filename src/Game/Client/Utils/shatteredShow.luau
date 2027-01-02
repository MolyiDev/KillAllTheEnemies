-- The shattered giant's moves (wave 80) and The Core's (wave 100) as this client shows them: each beat of a clip (shatteredBeats) told to what draws it,
-- off his own bones. His body and each of his hands move by themselves, so each has a list of its own of what is still owed: a move begun over
-- another lets go of what the last one owed. BossController's child for him begins a move as the server says it and calls Step once a frame after his
-- bones are posed: it steps all of his effects, in the order they need, and the two that others use too (coreSafe, coreBlocks, deepPrism): nobody else
-- steps those while he is up. coreGiantFx, coreGiantLayers, coreGiantCrack, coreGiantPool and coreLava are stepped by their own owner, as with the first.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local coreBlocks = require(script.Parent.coreBlocks)
local coreGather = require(script.Parent.coreGather)
local coreGiantFx = require(script.Parent.coreGiantFx)
local coreGiantGround = require(script.Parent.coreGiantGround)
local coreGiantPool = require(script.Parent.coreGiantPool)
local coreGiantShow = require(script.Parent.coreGiantShow)
local coreLava = require(script.Parent.coreLava)
local coreSafe = require(script.Parent.coreSafe)
local creatureFx = require(script.Parent.creatureFx)
local deepPrism = require(script.Parent.deepPrism)
local fxLater = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxLater)
local shatteredBeats = require(script.Parent.shatteredBeats)
local shatteredBinds = require(script.Parent.shatteredBinds)
local shatteredBurst = require(script.Parent.shatteredBurst)
local shatteredCage = require(script.Parent.shatteredCage)
local shatteredClap = require(script.Parent.shatteredClap)
local shatteredCollapse = require(script.Parent.shatteredCollapse)
local shatteredCore = require(script.Parent.shatteredCore)
local shatteredEnd = require(script.Parent.shatteredEnd)
local shatteredEye = require(script.Parent.shatteredEye)
local shatteredFloor = require(script.Parent.shatteredFloor)
local shatteredHands = require(script.Parent.shatteredHands)
local shatteredLinks = require(script.Parent.shatteredLinks)
local shatteredRay = require(script.Parent.shatteredRay)
local shatteredSlits = require(script.Parent.shatteredSlits)
local shatteredTorn = require(script.Parent.shatteredTorn)
local shatteredWake = require(script.Parent.shatteredWake)

local GiantCore = require(ReplicatedStorage.Shared.Core.GiantCore)

local shatteredShow = {}

local UP = Vector3.yAxis

-- The server's numbers (FIGHT.md).
local SHATTERED = GiantCore.Shattered
local Tune = table.freeze({
	-- When the pieces are shut on the core, as he locks from lying bare.
	LOCK_SHUT = 1.05,
	-- Beams his pool's burst takes: the light that holds him goes without its haze meanwhile.
	GOUTS = 36,
	RING = SHATTERED.Collapse.Radius,
	RING_LOCK = SHATTERED.Lock.Reach,
	-- The Lock's two gaps, in degrees.
	GAP = SHATTERED.Lock.Gap * 2,
	RING_SPEED = 52,
	FIST = SHATTERED.Hunt.Radius,
	CLAP_LONG = SHATTERED.Clap.Long,
	CLAP_WIDE = SHATTERED.Clap.Wide,
	CAGE = SHATTERED.Cage.Radius,
	-- Its gap's way in the left hand's own frame (between the thumb and the little finger), mirrored for the right.
	CAGE_WAY = SHATTERED.Cage.Open,
	RIP_LONG = 24,
	RIP_WIDE = 9,
	RIP_HOLD = 10,
	-- How far out of the middle his lava reaches.
	POOL = 15,
	-- Straining to stay whole, light breaks out of him this often, faster to the end.
	STRAINS = 0.12,
	-- His last beat under the crust, so long after he is gone.
	LAST_BEAT = 2.5,
	-- A piece is out of the lava, or into it, past this height over it.
	PASSES = 1.5,
	-- The Core over the last of the floor.
	FLOOD_ROARS = 2.7,
	FLOOD_ROLLS = table.freeze({ 27, 40, 54 }),
})
-- His fourteen pieces but the core, in the order they come out of the lava.
local PIECES = table.freeze({
	"Waist",
	"Spine",
	"ChestL",
	"ChestR",
	"ShoulderL",
	"ShoulderR",
	"UpperArmL",
	"UpperArmR",
	"CrownL",
	"CrownR",
	"HeadL",
	"HeadR",
	"Jaw",
})

export type THost = {
	-- A bone's frame in the world as he is drawn now, his body's and his hands' ("L", "R"); nil while it is not.
	Bone: (name: string) -> CFrame?,
	Hand: (side: string, name: string) -> CFrame?,
	-- Where this client's own player stands, nil with none or down.
	Player: () -> Vector3?,
	-- His Root's place: the floor's height in the middle of his pool, looking the way he looks.
	Ground: () -> CFrame,
	-- His parts lit or dark: "Eyes", "Crystal", and for the end "Body" (the fire in his seams) and "Heart" (the core).
	OnLook: (part: string, isLit: boolean) -> (),
	-- The bare core as it cools, one look at a time: 1 gold, 2 black with red cracks, 3 black with one last seam, 4 black (textures/heart).
	-- False while his model has none of them.
	Cool: ((step: number) -> boolean)?,
	-- The hole in the map's roof, where it has one.
	Roof: shatteredEnd.TRoof?,
}
-- What is known as a move begins. Mark: a hand's clip's own root on the floor, its +Z the way the clip looks (CFrame.lookAlong(at, -way)); Radius:
-- its fist's; Count: how many slabs. All else has a call of its own, made when the server says it (GapRing, LightRound, HandCarry, Slab, SlabGone).
export type TOrder = { Mark: CFrame?, Radius: number?, Count: number? }
-- Begun late, a beat gone by is left out, but for one that must still be (`isLasting`): that comes at once.
type TAt = (seconds: number, run: () -> (), isLasting: boolean?) -> ()
type TMarks = { [string]: number }

local host: THost? = nil
local pool: coreGiantPool.TPool? = nil
local isCore = false
local clock = 0
local owed: { [string]: fxLater.TCalls } = { Body = {}, L = {}, R = {}, Deep = {} }
-- Pieces still to pass the lava's top: true coming up out of it, false going down.
local passing: { [string]: boolean } = {}
local strainFrom, strainTo, strainsAt = 0, 0, 0
local random = Random.new()

local function groundOf(): CFrame
	return if host then host.Ground() else CFrame.identity
end

local function boneAt(name: string): Vector3?
	local bone = if host then host.Bone(name) else nil
	return if bone then bone.Position else nil
end

local function handAt(side: string, name: string): Vector3?
	local bone = if host then host.Hand(side, name) else nil
	return if bone then bone.Position else nil
end

local function lavaTop(): number
	return if pool then pool.At.Y else groundOf().Y
end

local function wave(strength: number)
	if pool then coreGiantPool.Wave(pool, strength) end
end

-- What his jaw lets out, and the way he looks.
local function roar(seconds: number, isOverLava: boolean?)
	wave(1.4)
	coreGiantFx.Roar(function()
		local jaw = if host then host.Bone("Jaw") else nil
		return if jaw then jaw.Position else nil, if jaw then jaw:VectorToWorldSpace(Vector3.zAxis) else nil
	end, groundOf().Position, seconds, isOverLava)
end

-- A hand on the floor, with all its weight.
local function handLands(side: string, size: number)
	local palm = handAt(side, "Palm")
	if not palm then return end
	local color, floor = coreGiantGround.At(palm + UP * 3)
	local at = floor or palm
	coreGiantFx.Palm(at, color, size)
	shatteredFloor.Ripple(at, 4, 6 + 4 * size, 34, 3 * size)
	creatureFx.Shake(at, 2.4 * size, 130)
end

local MOVES: { [string]: (marks: TMarks, at: TAt, order: TOrder) -> () } = {}

-- ============================== His body ==============================

function MOVES.Rise(marks, at)
	local lying = pool
	if not lying or not host then return end
	host.OnLook("Eyes", false)
	shatteredBinds.Hide("Body")
	shatteredCore.Heat(0)
	-- Nothing climbs: something is coming up by itself, and it is small.
	at(marks.Glow, function()
		coreGiantPool.Knock(lying, 0.3, 0.1)
		coreGiantFx.Under(lying.At, 0.5, 6)
		coreGiantFx.PoolLight(0.6)
	end)
	at(marks.CoreOut, function()
		coreGiantPool.Break(lying, lying.At, 7, 0.5)
		shatteredCore.Heat(0.7)
		coreGiantFx.Splash(lying.At, 5, 6, 22)
		coreGiantFx.PoolLight(1)
	end)
	at(marks.HandsOut, function()
		for index, side in { "L", "R" } do
			creatureFx.Later((index - 1) * 0.09, function()
				local palm = handAt(side, "Palm")
				if not palm then return end
				shatteredFloor.Through(palm, 1.35, true)
				coreGiantFx.Flash(palm + UP * 4, 0.55, 44, 0.5, true)
			end)
		end
	end)
	at(marks.First - 0.2, function()
		coreGiantPool.Break(lying, lying.At, lying.Radius * 0.8, 0.9)
		coreGiantPool.Let(lying)
		coreGiantFx.Churn(1.6, 21)
		for _, name in PIECES do
			passing[name] = true
		end
	end)
	for index, mark in { "Waist", "Spine", "Chest", "Shoulders" } do
		at(marks[mark], function()
			-- Stone to stone, each harder than the last.
			local heart = boneAt("Heart")
			if not heart then return end
			shatteredBurst.Throw(heart + UP * (index * 2 - 6), UP, {
				{ "VioletHit", 1 },
				{ "VioletBars", 5 + index },
				{ "RockChips", 10 },
				{ "Dust", 4 },
			})
			creatureFx.Shake(groundOf().Position, 0.8 + 0.35 * index, 120)
		end)
	end
	at(marks.Whole, function()
		shatteredBinds.Hide("Body")
		shatteredCore.Heat(0.35)
		wave(1.2)
		local head = boneAt("HeadL")
		if head then
			shatteredBurst.Throw(
				head,
				UP,
				{ { "VioletBars", 12 }, { "RockChips", 14 }, { "Dust", 7 }, { "Glints", 8 } }
			)
		end
		creatureFx.Shake(groundOf().Position, 2.6, 160)
	end)
	at(marks.Eyes, function()
		if host then host.OnLook("Eyes", true) end
	end)
	at(marks.Strain, function()
		strainFrom, strainTo = clock, clock + marks.Break - marks.Strain
	end)
	at(marks.Break, function()
		-- He could not hold it.
		strainTo = 0
		local heart = boneAt("Heart")
		if heart then shatteredCollapse.Blast(heart, groundOf().Position) end
		shatteredBinds.Join("Body", nil, 0.25)
		shatteredBinds.Spark("Body")
		shatteredCore.Heat(1)
		wave(1.7)
	end)
	at(marks.RoarFrom, function()
		roar(marks.RoarTo - marks.RoarFrom)
	end)
end

-- All of it pulled into him until he slams, `seconds` from now, the ring out to `reach`.
local function pullIn(seconds: number, reach: number, strength: number)
	shatteredCollapse.Begin(
		function()
			return boneAt("Heart")
		end,
		groundOf().Position,
		seconds,
		reach,
		Tune.RING_SPEED,
		nil,
		function()
			shatteredBinds.Strain("Body", 0)
			shatteredCore.Heat(if isCore then 1.15 else 1)
			wave(strength)
		end,
		reach == Tune.RING_LOCK
	)
end

function MOVES.Collapse(marks, at)
	at(marks.PullFrom, function()
		shatteredBinds.Strain("Body", 0.35)
		shatteredCore.Heat(1.5)
		pullIn(marks.Slam - marks.PullFrom, Tune.RING, 1.6)
	end)
	at(marks.PullTo - 0.8, function()
		shatteredBinds.Strain("Body", 0.95)
	end)
end

-- Both hands shut round his core: they are what is shot. Unless they are broken off it, the ring goes out to all but two gaps.
function MOVES.Lock(marks, at)
	-- Told while he lies in pieces: they come up and shut on it first (GiantClips' LockUp), and it has them again.
	if shatteredCore.IsBare() then
		at(Tune.LOCK_SHUT, function()
			shatteredCore.Shut()
			if host then host.OnLook("Eyes", true) end
		end)
	else
		-- Whatever strand was let go of just before this holds again.
		shatteredBinds.Join("Body", nil, 0.3)
	end
	at(marks.Grip, function()
		local heart = boneAt("Heart")
		if heart then
			shatteredBurst.Throw(
				heart,
				UP,
				{ { "VioletCore", 1 }, { "VioletBars", 18 }, { "RockChips", 16 }, { "Splinters", 10 } }
			)
			coreGiantFx.Flash(heart, 0.6, 60, 0.5, true)
		end
		creatureFx.Shake(groundOf().Position, 2.6, 150)
		shatteredBinds.Strain("Body", 0.8)
		shatteredCore.Heat(1.5)
		pullIn(marks.Slam - marks.Grip, Tune.RING_LOCK, 1.8)
		shatteredSlits.Begin(function()
			return boneAt("Heart")
		end, handAt, groundOf(), marks.Slam - marks.Grip)
	end)
end

-- He sends a hand off, or takes the pain of one: the light that holds him runs out along that side.
local function jolt(side: string, isHurt: boolean)
	local heart, arm = boneAt("Heart"), boneAt(`UpperArm{side}`)
	if not heart or not arm then return end
	shatteredBurst.Throw(arm, arm - heart, {
		{ "VioletHit", 1 },
		{ "VioletStreaks", if isHurt then 4 else 9 },
		{ "Violet", 6 },
		{ if isHurt then "RockChips" else "Glints", 8 },
	})
	coreGiantFx.Flash(arm, 0.4, 44, 0.3, true)
	if not isHurt then return end
	shatteredBinds.Snap("Body", `UpperArm{side}`)
	creatureFx.Later(0.45, function()
		shatteredBinds.Join("Body", `UpperArm{side}`)
	end)
end

function MOVES.SendL(marks, at)
	at(marks.Throw, function()
		jolt("L", false)
	end)
end

function MOVES.SendR(marks, at)
	at(marks.Throw, function()
		jolt("R", false)
	end)
end

function MOVES.HurtL(marks, at)
	at(marks.Hit, function()
		jolt("L", true)
	end)
end

function MOVES.HurtR(marks, at)
	at(marks.Hit, function()
		jolt("R", true)
	end)
end

-- Both his hands are down (or were broken off him): the core falls and lies open.
function MOVES.Bare(marks, at)
	shatteredCollapse.LetGo()
	shatteredBinds.Strain("Body", 0)
	at(marks.Break, shatteredCore.Break)
	at(marks.Down, function()
		shatteredCore.Lie(function()
			wave(1.6)
		end)
	end)
	at(marks.Try, shatteredCore.Try)
	at(marks.Shut, shatteredCore.Mend)
	at(marks.Up, function()
		wave(0.8)
	end)
	-- The core's light fails as a lamp's does, never quite out: gold for a moment, and back, three times, each longer (0: lit).
	for index, look in { { 0.02, 1 }, { 0.08, 0 }, { 0.26, 1 }, { 0.33, 0 }, { 0.42, 1 }, { 0.5, 0 } } do
		at(marks.Break + look[1], function()
			local cool = if host then host.Cool else nil
			if look[2] > 0 then
				if cool then cool(look[2]) end
			elseif host then
				host.OnLook("Heart", true)
			end
		end, index == 6)
	end
	-- His eyes go out as the light lets go of his head, and light as he is whole.
	at(marks.Break + 0.36, function()
		if host then host.OnLook("Eyes", false) end
	end, true)
	at(marks.Up + 0.1, function()
		if host then host.OnLook("Eyes", true) end
	end, true)
end

function MOVES.Death(marks, at)
	local lying = pool
	shatteredCollapse.LetGo()
	shatteredTorn.LetGo()
	at(marks.Break, function()
		-- What holds him runs out: it does not break, it thins.
		shatteredBinds.Light("Body", 0.85)
		shatteredBinds.Strain("Body", 0.7)
		local heart = boneAt("Heart")
		if heart then shatteredCollapse.Blast(heart, groundOf().Position) end
		wave(1.2)
	end)
	at(marks.Hold, function()
		shatteredCore.Heat(1.3)
		shatteredBinds.Light("Body", 0.7)
	end)
	local slips = {
		{ "UpperArmL", "UpperArmR", "Waist", "CrownR", "CrownL" },
		{ "ShoulderL", "ShoulderR", "Spine", "Jaw" },
		{ "ChestL", "ChestR", "HeadL", "HeadR" },
	}
	for index, names in slips do
		at(marks[`Slip{index}`], function()
			for _, name in names do
				shatteredBinds.Snap("Body", name)
				passing[name] = false
			end
			local heart = boneAt("Heart")
			if heart then
				shatteredBurst.Throw(
					heart,
					UP,
					{ { "VioletStreaks", 8 }, { "Violet", 10 }, { "RockChips", 10 }, { "Dust", 4 } }
				)
				coreGiantFx.Flash(heart, 0.35 + index * 0.1, 60, 0.4, true)
			end
			creatureFx.Shake(groundOf().Position, 1 + index * 0.5, 130)
			-- In his death's scene an eye goes out later, under a lid of the scene's own (Dead).
			if host and index == 3 and not marks.Dead then host.OnLook("Eyes", false) end
		end)
	end
	at(marks.Fall, function()
		-- Nothing holds it any more: the last thing that burns.
		shatteredCore.Heat(1.7)
		wave(0.8)
	end)
	at(marks.Caught, function()
		-- Too heavy for them.
		local heart = boneAt("Heart")
		if heart then
			coreGiantFx.Burst(heart, UP, 1.1)
			shatteredBurst.Throw(heart, UP, { { "RockChips", 14 }, { "Embers", 10 } })
		end
		wave(1)
		creatureFx.Shake(groundOf().Position, 2, 130)
	end)
	at(marks.Sink, function()
		if not lying then return end
		coreGiantFx.Sink(lying.At, lying.Radius)
		coreGiantFx.Wall(lying.At, 9, 0.7)
		wave(1.7)
		shatteredCore.Heat(0.9)
	end)
	at(marks.Gone, function()
		shatteredCore.Heat(0)
		if not lying then return end
		coreGiantFx.Churn(0, 21)
		coreGiantFx.PoolLight(0.12)
		coreGiantFx.Quench(lying.At, lying.Radius)
		coreGiantPool.Freeze(lying, 1.2)
		coreLava.Quiet(lying.At.X, lying.At.Z, lying.Radius, true)
	end)
	-- He has dug deeper: one beat, a long way down.
	at(marks.Gone + Tune.LAST_BEAT, function()
		if not lying then return end
		coreGiantPool.Beat(lying)
		coreGiantFx.LastBeat(lying.At)
	end)
	at(marks.Gone + Tune.LAST_BEAT + 0.16, function()
		coreGiantFx.PoolLight(0)
	end)
end

-- ============================== The Core ==============================

function MOVES.CoreRise(marks, at)
	local lying = pool
	if not lying or not host then return end
	host.OnLook("Eyes", false)
	shatteredBinds.Hide("Body")
	shatteredCore.Heat(0)
	at(marks.Dark, function()
		coreGiantFx.PoolLight(0)
		-- Its crust is lifted from here on, over what is gathered (`rise`: coreGather, and the scene's own Chunks).
		coreGather.Swell(lying, { From = marks.Dark, Burst = marks.Burst }, function(held, knock)
			if knock then
				coreGiantPool.Knock(lying, knock, held)
			else
				coreGiantPool.Settle(lying, held)
			end
		end)
	end)
	-- What goes round it is the scene's (coreGather); the floor's wave as he comes out is this one's.
	at(marks.Pull, function()
		shatteredCollapse.Wave(groundOf().Position, marks.Burst - marks.Pull, 44, Tune.RING_SPEED)
	end)
	at(marks.Burst, function()
		coreGiantPool.Break(lying, lying.At, lying.Radius, 1)
		coreGiantPool.Let(lying)
		coreGiantFx.Break(lying.At, lying.Radius)
		shatteredCollapse.Blast(lying.At + UP * 3, groundOf().Position)
		shatteredBinds.Spare(Tune.GOUTS, 1.6)
		coreGiantFx.PoolLight(1)
		coreGiantFx.Churn(2.4, 21)
		shatteredCore.Heat(1.4)
		for _, name in PIECES do
			passing[name] = true
		end
	end)
	for index, side in { "L", "R" } do
		at(marks.Hands + (index - 1) * 0.12, function()
			handLands(side, 1.1)
		end)
		at(marks.Tear + (index - 1) * 0.05, function()
			handLands(side, 0.8)
			coreGiantFx.Splash(lying.At, lying.Radius, 7, 30)
			creatureFx.Shake(lying.At, 2.6, 160)
		end)
	end
	at(marks.Wheel, function()
		shatteredBinds.Join("Body", nil, 0.6)
		shatteredCore.Lightning(1)
	end)
	at(marks.Face, function()
		-- The fire is his face.
		host.OnLook("Eyes", true)
		local heart = boneAt("Heart")
		if heart then coreGiantFx.HeartLit(heart, groundOf():VectorToWorldSpace(Vector3.zAxis)) end
		creatureFx.Shake(groundOf().Position, 1.8, 160)
	end)
	at(marks.RoarFrom, function()
		shatteredCore.Lightning(2)
		roar(marks.RoarTo - marks.RoarFrom)
	end)
	at(marks.RoarTo, function()
		shatteredCore.Lightning(1)
		shatteredCore.Heat(1.15)
		coreGiantFx.Churn(1, 21)
	end)
end

-- Seconds after the core goes out, and its look from there.
local COOLS = table.freeze({
	table.freeze({ 0.2, 2 }),
	table.freeze({ 0.6, 3 }),
	table.freeze({ 0.76, 4 }),
	table.freeze({ 0.84, 3 }),
	table.freeze({ 0.92, 4 }),
	table.freeze({ 1, 3 }),
	table.freeze({ 1.12, 4 }),
})

type TFail = { Before: number, Cool: number, Heat: number, Body: boolean? }
local FAILS: { TFail } = {
	{ Before = 0.42, Body = false, Cool = 2, Heat = 0.2 },
	{ Before = 0.36, Body = true, Cool = 1, Heat = 0.7 },
	{ Before = 0.32, Body = false, Cool = 2, Heat = 0.2 },
	{ Before = 0.17, Cool = 1, Heat = 0.45 },
	{ Before = 0.1, Cool = 3, Heat = 0.12 },
}
function MOVES.End(marks, at)
	table.clear(passing)
	shatteredRay.Clear()
	shatteredTorn.LetGo()
	local owner = host
	if owner then shatteredEnd.SetMap(owner.Bone, groundOf().Position, owner.Roof) end
	at(marks.Stop, shatteredEnd.Stop)
	at(marks.LetGo, function()
		shatteredEnd.LetGo()
	end)
	at(marks.HandsDown, function()
		-- The light in their claws goes out as they strike: they are stone.
		if host then host.OnLook("Crystal", false) end
		local spots = {}
		for _, side in { "L", "R" } do
			local palm = handAt(side, "Palm")
			if palm then table.insert(spots, palm) end
		end
		shatteredEnd.HandsDown(spots)
	end)
	at(marks.Gather, shatteredEnd.Gather)
	at(marks.Whole, shatteredEnd.Whole)
	at(marks.DrawFrom, function()
		shatteredEnd.Draw(marks.DrawTo - marks.DrawFrom)
	end)
	at(marks.Dark, function()
		-- No seam of his is seen through the black: only the slit.
		if host then
			host.OnLook("Eyes", false)
			host.OnLook("Body", false)
		end
		shatteredEnd.Dark()
	end)
	at(marks.Burst, function()
		if host then host.OnLook("Body", true) end
		shatteredEnd.Burst()
		wave(1.7)
	end)
	-- All of it is in the air: each is told as it comes down, and by the last of them it is stone.
	at(marks.Falls, function()
		shatteredEnd.Falls(PIECES)
	end)
	-- The last light gives out, his stones' and his core's as one: both gone, both back for a blink, and theirs for good; twice more in the core alone, each weaker.
	for _, beat in FAILS do
		at(marks.Slip - beat.Before, function()
			local owned = host
			if not owned then return end
			if beat.Body ~= nil then owned.OnLook("Body", beat.Body) end
			if beat.Cool == 0 then
				owned.OnLook("Heart", true)
			elseif owned.Cool then
				owned.Cool(beat.Cool)
			end
			shatteredCore.Heat(beat.Heat)
		end)
	end
	at(marks.Slip, shatteredEnd.Slip)
	at(marks.Alone, function()
		if host then host.OnLook("Heart", true) end
		shatteredEnd.Catch()
	end)
	at(marks.Flick1, function()
		shatteredEnd.Flick(0.8)
	end)
	at(marks.Flick2, function()
		shatteredEnd.Flick(0.4)
	end)
	at(marks.Out, function()
		local cool = if host then host.Cool else nil
		if host and not (cool and cool(1)) then host.OnLook("Heart", false) end
		shatteredEnd.Out()
	end)
	-- As metal does: gold, red in its cracks alone, one last seam, and that flickers twice before the pool has him.
	for _, row in COOLS do
		at(marks.Out + row[1], function()
			local cool = if host then host.Cool else nil
			if cool then cool(row[2]) end
		end)
	end
	at(marks.Splash, function()
		local lying = pool
		shatteredEnd.Splash()
		if not lying then return end
		coreGiantFx.Churn(0, 21)
		coreGiantPool.Freeze(lying, 2.6)
		coreLava.Quiet(lying.At.X, lying.At.Z, lying.Radius, true)
	end)
	at(marks.Quiet + 1, function()
		shatteredEnd.Sky(3)
	end)
end

-- ============================== His hands ==============================

-- Who is on the way up through the floor, by side: `Run` is called as `Read` is out of it, having been under. Where it comes up is a hand's own way
-- (GiantHands), so no mark of its clip tells when.
type TRising = { Read: () -> Vector3?, Run: () -> (), WasUnder: boolean, Until: number }
local rising: { [string]: TRising } = {}
local function whenOut(side: string, read: () -> Vector3?, run: () -> ())
	rising[side] = { Read = read, Run = run, WasUnder = false, Until = clock + 1.6 }
end

local function stepRising()
	local top = groundOf().Y
	for side, one in rising do
		local at = one.Read()
		if clock > one.Until then
			rising[side] = nil
		elseif at and at.Y < top - 1 then
			one.WasUnder = true
		elseif at and one.WasUnder then
			rising[side] = nil
			one.Run()
		end
	end
end

local HAND: { [string]: (side: string, marks: TMarks, at: TAt, order: TOrder, since: number) -> () } = {}
-- When the hands meet the second time.
local clapsAt = 0

-- Under the floor and after somebody: the server's word on where it is comes by shatteredWake.Go.
function HAND.HuntIn(side, marks, at)
	at(marks.Dive, function()
		local palm = handAt(side, "Palm")
		if palm then shatteredFloor.Through(palm, 0.9, false) end
	end)
end

function HAND.Wake(side, _, _, order)
	local mark = order.Mark
	if mark then shatteredWake.Start(side, mark.Position, mark.ZVector) end
end

function HAND.HuntFist(side, marks, at, order, since)
	local mark = order.Mark
	-- Told again further on (the islands' shorter one): the fist is out long since.
	if mark and since < marks.Fist then
		shatteredWake.Stop(side, mark.Position, order.Radius or Tune.FIST, marks.Fist - since)
		-- It comes up beside whoever stepped out of its circle.
		at(marks.Fist, function()
			shatteredEye.Keep(`Fist{side}`, function()
				return handAt(side, "Palm"), nil
			end, mark.Position.Y)
		end)
	end
	at(marks.Gone - 0.2, function()
		shatteredEye.LetGo(`Fist{side}`)
		local palm = handAt(side, "Palm")
		if palm then shatteredFloor.Through(palm, 0.8, false) end
	end)
end

function HAND.HandUp(side, marks, at)
	at(marks.Through, function()
		local palm = handAt(side, "Palm")
		if palm then shatteredFloor.Through(palm, 1, true) end
	end)
end

-- One clip of both his hands: told for the left alone.
local function palms(): (CFrame?, CFrame?)
	if not host then return nil, nil end
	return host.Hand("L", "Palm"), host.Hand("R", "Palm")
end

-- The middle of his pool.
local function poolAt(): Vector3?
	return if pool then pool.At else nil
end

function HAND.Clap(side, marks, at, order, since)
	local mark = order.Mark
	if side ~= "L" or not mark then return end
	clapsAt = clock + marks.Meet2 - since
	if since < marks.Meet1 then
		shatteredClap.Mark("Clap", mark, Tune.CLAP_LONG, Tune.CLAP_WIDE, marks.Meet1 - since, palms, poolAt())
	end
	at(0.1, function()
		whenOut("L", function()
			return handAt("L", "TipB")
		end, function()
			shatteredClap.Out("Clap")
		end)
	end)
	at(marks.Meet1, function()
		shatteredClap.Meet("Clap")
	end)
	at(marks.Part, function()
		shatteredClap.Part("Clap")
	end)
	at(marks.Meet2, function()
		shatteredClap.Meet("Clap")
	end)
	at(marks.Gone - 0.15, function()
		shatteredClap.Gone("Clap")
	end)
end

function HAND.Cage(side, marks, at, order, since)
	local mark = order.Mark
	if not mark then return end
	local id = `Cage{side}`
	local facing = math.atan2(mark.ZVector.X, mark.ZVector.Z)
	local gap = facing + math.rad(if side == "L" then Tune.CAGE_WAY else -Tune.CAGE_WAY)
	shatteredCage.Mark(id, mark, Tune.CAGE, gap, marks.Shut - since, function(name)
		return if host then host.Hand(side, name) else nil
	end)
	at(marks.Through - 0.05, function()
		shatteredCage.Through(id)
	end)
	at(marks.Grown - 0.05, function()
		shatteredCage.String(id)
	end)
	at(marks.Narrow, function()
		shatteredCage.Close(id)
	end)
	at(marks.Shut, function()
		shatteredCage.Shut(id)
	end)
	at(marks.Gone - 0.2, function()
		shatteredCage.Gone(id)
	end)
end

function HAND.CageBreak(side, marks, at)
	at(marks.Break, function()
		local tip = handAt(side, "TipB")
		if tip then shatteredCage.Break(`Cage{side}`, tip) end
	end)
end

function HAND.Rip(side, marks, at, order, since)
	local mark = order.Mark
	if not mark then return end
	local count = order.Count or 3
	shatteredTorn.Since(since)
	at(marks.In, function()
		shatteredTorn.Rake(mark, Tune.RIP_LONG, Tune.RIP_WIDE, marks.Out - marks.In, function()
			local a, b = handAt(side, "TipB"), handAt(side, "TipC")
			return if a and b then a:Lerp(b, 0.5) else nil
		end, Tune.RIP_HOLD)
	end)
	for index = 1, count do
		at(marks[`Slab{index}`], function()
			shatteredTorn.Rip(index, count, mark, Tune.RIP_LONG, (index - 0.5) / count)
		end, true)
	end
end

-- Told to who comes late: the slabs are over him already.
function HAND.RipHold(_, marks, _, order)
	local count = order.Count
	if not count or shatteredTorn.Place(1) then return end
	shatteredTorn.Since(marks.Length)
	for index = 1, count do
		shatteredTorn.Rip(index, count, groundOf() * CFrame.new(0, 0, 28), Tune.RIP_LONG, (index - 0.5) / count)
	end
end

-- Where the crystal's point breaks out, of the place the hand holds it at (the clip's own), and how long the hand is under on its way there.
local RISES_AT = Vector3.new(6.2, 0, -12.7)
local GOES_UNDER = 0.3

function HAND.RayHold(side, marks, at, order, since)
	-- It goes under for it: never seen in the hand before that. (Told late, it stands there with it.)
	if since > marks.Stand - 0.2 then
		shatteredRay.Hold(true, side)
	else
		local mark = order.Mark
		local isGoing = false
		whenOut(side, function()
			local tip = shatteredRay.Along(6.5)
			if tip then return tip end
			local palm = handAt(side, "Palm")
			-- Seen on its way there by what it pushes up.
			if palm and mark and not isGoing and palm.Y < groundOf().Y then
				isGoing = true
				shatteredWake.Run(side, palm, mark * RISES_AT, GOES_UNDER)
			end
			if palm and palm.Y < groundOf().Y - 9 then shatteredRay.Hold(true, side) end
			return palm
		end, shatteredRay.Out)
		-- However it went, it has it by now.
		at(marks.Stand - 0.15, function()
			shatteredRay.Hold(true, side)
		end)
	end
	at(marks.Stand, shatteredRay.Plant)
	at(marks.Length - 0.1, function()
		shatteredRay.Hold(false)
	end)
end

function HAND.HandBreak(side, marks, at)
	at(marks.Break, function()
		shatteredSlits.Open(side)
		shatteredHands.Break(side)
	end)
end

function HAND.HandMend(side, marks, at)
	at(marks.Stir, function()
		shatteredHands.Mend(side)
	end)
	at(marks.Whole, function()
		shatteredHands.Whole(side)
	end)
end

-- ============================== Public ==============================

-- Whose he is, the pool he is in, and which of the two he is.
function shatteredShow.SetHost(owner: THost, at: coreGiantPool.TPool, isTheCore: boolean?)
	host, pool, isCore = owner, at, isTheCore == true
	coreGiantFx.SetBody(owner.Bone, at.At)
	shatteredBinds.Set("Body", owner.Bone, shatteredLinks)
	shatteredCore.SetHost(owner.Bone, at.At.Y)
	shatteredTorn.SetHost(owner.Bone, owner.Ground)
	shatteredRay.SetHost(owner.Bone, function(side)
		return owner.Hand(side, "Palm")
	end, at.At)
	shatteredCage.SetHost(owner.Player)
	for _, side in { "L", "R" } do
		shatteredHands.Set(side, function(name)
			return owner.Hand(side, name)
		end)
	end
end

-- He is here, as a client that comes in late finds him.
function shatteredShow.Stand()
	if not host then return end
	host.OnLook("Eyes", true)
	shatteredBinds.Join("Body", nil, 0.3)
	shatteredCore.Heat(if isCore then 1.15 else 1)
	shatteredCore.Lightning(if isCore then 1 else 0)
	if pool then coreGiantPool.Stand(pool) end
	coreGiantFx.PoolLight(1)
	coreGiantFx.Churn(1, 21)
end

-- What a hand's clip leaves out in the world, and the clips that carry it on: any other lets go of it.
local KEEPS: { [string]: { [string]: boolean } } = {
	HuntIn = { Wake = true, HuntFist = true },
	Wake = { Wake = true, HuntFist = true },
	HuntFist = { HuntFist = true },
	Cage = { CageBreak = true },
	Clap = { Clap = true },
	Rip = { RipHold = true, RipDrop = true },
	RipHold = { RipHold = true, RipDrop = true },
	RipDrop = { RipHold = true, RipDrop = true },
	RayHold = {},
}
-- Each hand's last one.
local played: { [string]: string } = {}

local function letGo(side: string, move: string)
	local last = played[side]
	played[side] = move
	rising[side] = nil
	local keeps = if last then KEEPS[last] else nil
	if not keeps or keeps[move] then return end
	if last == "HuntIn" or last == "Wake" or last == "HuntFist" then
		shatteredWake.LetGo(side)
		shatteredEye.LetGo(`Fist{side}`)
	elseif last == "Cage" then
		shatteredCage.LetGo(`Cage{side}`)
	elseif last == "Clap" then
		shatteredClap.LetGo("Clap")
	elseif last == "RayHold" then
		shatteredWake.LetGo(side)
		shatteredRay.LetGo()
	else
		shatteredTorn.LetGo(true)
	end
end

-- How the fight itself tells `move` (a name as shatteredBeats has it) of his body: for a scene that tells it by marks of its own and adds to it.
function shatteredShow.Own(move: string): ((marks: TMarks, at: TAt, order: TOrder) -> ())?
	return MOVES[move]
end

-- `who` ("Body", "L", "R") begins `move`, a clip's name without its side: `tempo` times as fast (1), `since` seconds into it already (0).
function shatteredShow.Play(who: string, move: string, order: TOrder?, tempo: number?, since: number?)
	local list = owed[who]
	if not list then return end
	table.clear(list)
	if who ~= "Body" then letGo(who, move) end
	local plain = if MOVES[move] or HAND[move] then move else (string.gsub(move, "^Core", ""))
	-- His Rise and his Death are scenes, told by their own module.
	local scene, sceneMarks = nil, nil
	if who == "Body" then
		scene, sceneMarks = coreGiantShow.SceneMove(if isCore then "Core" else "Shattered", plain)
	end
	local marks = sceneMarks or (shatteredBeats :: { [string]: TMarks })[plain]
	if not marks then return end
	local gone, pace = since or 0, tempo or 1
	local function at(seconds: number, run: () -> (), isLasting: boolean?)
		if seconds < gone - 0.05 and not isLasting then return end
		fxLater.Add(list, clock + (seconds - gone) / pace, run)
	end
	if who == "Body" then
		table.clear(passing)
		strainTo = 0
		local begin = scene or MOVES[plain]
		if begin then begin(marks, at, order or {}) end
	else
		local begin = HAND[plain]
		if begin then begin(who, marks, at, order or {}, gone) end
	end
end

-- The Core calls the lava up: the pool heaves higher and higher under him and goes off as the platforms sink, `lands` seconds into it.
function shatteredShow.Flood(isLast: boolean, lands: number, since: number)
	local lying = pool
	if not lying or shatteredCore.IsBare() then return end
	local list = owed.Deep
	table.clear(list)
	local function at(seconds: number, run: () -> ())
		if seconds >= since - 0.05 then fxLater.Add(list, clock + seconds - since, run) end
	end
	local big = if isLast then 1.6 else 1
	-- Three pulls, each harder: his light swells and the lava climbs to him with it.
	for index = 1, 3 do
		at(lands * (index - 0.6) / 3, function()
			shatteredCore.Heat(1.15 + 0.2 * index * big)
			coreGiantPool.Knock(lying, 0.35 * index, 0.12)
			coreGiantFx.Under(lying.At, 0.4 * index, 5 + 2 * index)
			coreGiantFx.Churn(1 + 0.4 * index * big, 21)
			wave(0.5 + 0.3 * index)
			local heart = boneAt("Heart")
			if heart then coreGiantFx.Flash(heart, 0.2 * index, 30 + 8 * index, 0.45, true) end
			creatureFx.Shake(lying.At, 0.5 * index * big, 150)
		end)
	end
	at(lands, function()
		wave(1.8 * big)
		coreGiantPool.Break(lying, lying.At, lying.Radius, if isLast then 1 else 0.7)
		coreGiantPool.Let(lying)
		coreGiantFx.Splash(lying.At, lying.Radius, if isLast then 14 else 9, if isLast then 58 else 42)
		coreGiantFx.Gouts(lying.At, if isLast then 8 else 5, lying.Radius, if isLast then 44 else 32, 12)
		coreGiantFx.Wall(lying.At, if isLast then 13 else 9, if isLast then 1.1 else 0.7)
		local heart = boneAt("Heart")
		if heart then
			coreGiantFx.Flash(heart, 0.8, 80, 0.6, true)
			shatteredBurst.Throw(
				heart,
				UP,
				{ { "VioletCore", 1 }, { "VioletBars", if isLast then 16 else 9 }, { "Embers", 12 } }
			)
		end
		creatureFx.Shake(lying.At, if isLast then 4 else 2.6, 170)
	end)
	-- The last of it rolls out from him over the whole map, crown after crown, and takes what stood as it passes.
	for index, reach in if isLast then Tune.FLOOD_ROLLS else {} do
		at(lands + 0.13 * index, function()
			coreGiantFx.Splash(lying.At, reach, 7, 40 - 5 * index)
			creatureFx.Shake(lying.At, 2.4 - 0.4 * index, 170)
		end)
	end
	at(lands + (if isLast then 0.76 else 0.9), function()
		if not isLast then
			shatteredCore.Heat(1.15)
			coreGiantFx.Churn(1, 21)
			return
		end
		shatteredCore.Lightning(2)
		roar(Tune.FLOOD_ROARS, true)
	end)
	if not isLast then return end
	at(lands + 0.76 + Tune.FLOOD_ROARS, function()
		shatteredCore.Lightning(1)
		shatteredCore.Heat(1.15)
		coreGiantFx.Churn(1.6, 21)
	end)
end

-- He breaks off what his body does: the pull is let go of, the light goes out.
function shatteredShow.BreakOff()
	table.clear(owed.Body)
	table.clear(owed.Deep)
	strainTo = 0
	shatteredCollapse.LetGo()
	shatteredSlits.LetGo()
	shatteredRay.Stop()
	shatteredBinds.Strain("Body", 0)
	shatteredCore.LetGo()
	shatteredCore.Heat(if isCore then 1.15 else 1)
	if host and shatteredCore.IsBare() then host.OnLook("Eyes", true) end
end

-- The Lock's two gaps, one along `yaw` (the world's) and one opposite, are told; he slams `seconds` from now.
function shatteredShow.GapRing(yaw: number, seconds: number)
	if seconds <= 0 then return end
	-- Who comes late never saw it begin.
	if not shatteredCollapse.IsOn() then pullIn(seconds, Tune.RING_LOCK, 1.8) end
	shatteredCollapse.Gaps({ { Yaw = yaw, Angle = Tune.GAP }, { Yaw = yaw + math.pi, Angle = Tune.GAP } }, seconds)
end

-- The Core's turning light: the prism stands at `prismAt`, its first line lies along `yaw`, light in it `seconds` from now (0 or less: that long already);
-- round `way`, 1 to his left and -1 to his right, `isHalf` only half round.
function shatteredShow.LightRound(prismAt: Vector3, yaw: number, way: number, isHalf: boolean, seconds: number)
	shatteredRay.Hold(true)
	shatteredRay.Draw(prismAt, yaw, way, isHalf, seconds)
end

-- The prism in his hand has `left` (1 to 0) of its health.
function shatteredShow.PrismHurt(left: number)
	shatteredRay.Hurt(left)
end

-- The prism in his hand is broken.
function shatteredShow.PrismGone()
	shatteredRay.Break()
end

-- Hand `side` goes on with its Clap at `to` (as TOrder.Mark): told while they are still pressed.
function shatteredShow.HandCarry(side: string, to: CFrame)
	if side ~= "L" or clapsAt <= clock then return end
	shatteredClap.Mark("Clap", to, Tune.CLAP_LONG, Tune.CLAP_WIDE, clapsAt - clock, palms, poolAt())
end

-- Hand `side` is worn: 0 whole, 1 cracked, 2 about to break.
function shatteredShow.Crack(side: string, stage: number)
	shatteredHands.Crack(side, stage)
end

-- It goes into the floor where it is, sent somewhere far: its palm is at the floor now.
function shatteredShow.Dive(side: string)
	local palm = handAt(side, "Palm")
	if not palm then return end
	shatteredFloor.Through(palm, 0.8, false)
	creatureFx.Shake(palm, 0.8, 70)
end

-- Slab `index` over him drops on `target`, there `seconds` from now; `stands`: how long it stands there (The Core's).
function shatteredShow.Slab(index: number, target: Vector3, seconds: number, stands: number?)
	shatteredTorn.Drop(index, target, seconds, stands)
end

-- It is shot apart over him, or where it stands.
function shatteredShow.SlabGone(index: number)
	shatteredTorn.Break(index)
end

-- Where the head of a wake is by the server's last word, and where the hand is drawn meanwhile (nil without one): its clip's root, as TOrder.Mark but
-- for looking along its LookVector.
function shatteredShow.Wake(side: string, at: Vector3): CFrame?
	shatteredWake.Go(side, at)
	return shatteredWake.Hand(side)
end

-- The match is over, or he is gone: nothing of his is left standing, lit or owed.
function shatteredShow.Clear()
	for _, list in owed do
		table.clear(list)
	end
	table.clear(passing)
	table.clear(rising)
	table.clear(played)
	strainTo = 0
	host, pool = nil, nil
	shatteredWake.Clear()
	shatteredCollapse.Clear()
	shatteredClap.Clear()
	shatteredEye.Clear()
	shatteredCage.Clear()
	shatteredTorn.Clear()
	shatteredHands.Clear()
	shatteredRay.Clear()
	shatteredSlits.Clear()
	shatteredCore.Clear()
	shatteredEnd.Clear()
	shatteredBinds.Clear()
	shatteredFloor.Clear()
	coreSafe.Clear()
	coreBlocks.Clear()
	deepPrism.Clear()
end

-- One piece a frame out of the lava, or into it.
local function stepPassing()
	local top = lavaTop() + Tune.PASSES
	local middle = groundOf().Position
	for name, isUp in passing do
		local at = boneAt(name)
		if not at or (at.Y > top) ~= isUp then continue end
		passing[name] = nil
		local off = (at - middle) * Vector3.new(1, 0, 1)
		if off.Magnitude > Tune.POOL + 3 then
			local color, floor = coreGiantGround.At(at + UP * 3)
			coreGiantFx.Palm(floor or at, color, 0.7)
			return
		end
		-- (What the lava does about it is lavaTouch's.)
		wave(0.7)
		if isUp then shatteredBinds.Join("Body", name, 0.35) end
		return
	end
end

-- Light out of his seams, more of it and faster as he fails to hold it.
local function stepStrain()
	if clock < strainsAt then return end
	local left = math.clamp((strainTo - clock) / math.max(strainTo - strainFrom, 0.1), 0, 1)
	strainsAt = clock + Tune.STRAINS * (0.25 + 0.75 * left)
	local link = shatteredLinks[random:NextInteger(1, #shatteredLinks)]
	local bone = if host then host.Bone(link.A.Bone) else nil
	local heart = boneAt("Heart")
	if not bone or not heart then return end
	local at = bone * link.A.Offset
	shatteredCore.Leak(at, at - heart + UP * 0.1, 1 - left)
	shatteredBurst.Throw(at, at - heart + UP * 0.1, { { "Violet", 2 }, { "RockChips", 2 } })
	shatteredCore.Heat(0.35 + 0.9 * (1 - left))
	creatureFx.Shake(groundOf().Position, 0.3 + 0.9 * (1 - left), 140)
end

-- What it needs is built ahead of the fight, before he has a host, a few pieces a call: true once all of it is.
function shatteredShow.Warm(isTheCore: boolean?): boolean
	return shatteredWake.Warm()
		and shatteredBurst.Warm()
		and shatteredCore.Warm()
		and shatteredClap.Warm()
		and shatteredCollapse.Warm()
		and (not isTheCore or (shatteredRay.Warm() and shatteredEnd.Warm()))
end

-- Once a frame after his bones are posed, `dt` of the enemies' time at `scale` of real time: all of his effects.
function shatteredShow.Step(dt: number, scale: number)
	clock += dt
	shatteredWake.Step(dt, scale)
	shatteredCollapse.Step(dt)
	shatteredClap.Step(dt)
	shatteredCage.Step(dt)
	shatteredTorn.Step(dt)
	shatteredHands.Step(dt)
	shatteredCore.Step(dt)
	shatteredEnd.Step(dt)
	if dt > 0 then
		for _, list in owed do
			fxLater.Step(list, clock)
		end
		if next(rising) then stepRising() end
		if next(passing) then stepPassing() end
		if strainTo > clock then stepStrain() end
	end
	shatteredRay.Step(dt)
	shatteredSlits.Step(dt)
	deepPrism.Step(dt)
	shatteredBinds.Step(dt)
	shatteredFloor.Step(dt)
	coreSafe.Step(dt)
	coreBlocks.Step(dt)
end

return shatteredShow
