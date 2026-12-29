-- The crystal giant's moves as this client shows them: each beat of a clip (coreGiantMarks) told to what draws it, off his own bones. His
-- pool is coreGiantPool's, the floor under his hands coreGiantFloor's, all that flies, runs and lights coreGiantFx's, his lit and dark parts
-- his owner's (OnLook). BossController's child for him begins a move as the server says it, and steps this once a frame after his bones are
-- posed; a move begun over another lets go of what the last still owed.
local coreGiantBand = require(script.Parent.coreGiantBand)
local coreGiantCrack = require(script.Parent.coreGiantCrack)
local coreGiantFloor = require(script.Parent.coreGiantFloor)
local coreGiantFx = require(script.Parent.coreGiantFx)
local coreGiantGround = require(script.Parent.coreGiantGround)
local coreGiantMarks = require(script.Parent.coreGiantMarks)
local coreGiantPool = require(script.Parent.coreGiantPool)
local coreGiantSpear = require(script.Parent.coreGiantSpear)
local coreGiantSpots = require(script.Parent.coreGiantSpots)
local creatureFx = require(script.Parent.creatureFx)
local coreLava = require(script.Parent.coreLava)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local fxLater = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxLater)

local coreGiantShow = {}

local UP = Vector3.yAxis

local Tune = table.freeze({
	-- How wide the lava works round him, and how far out of his pool's middle his hands break its crust.
	WAIST = 21,
	HAND = 5.5,
	-- A crack's lava that could not jump within this is left out; on lower graphics one jumps every so often.
	OUT_WAITS = 0.15,
	OUT_EVERY_LOW = 0.05,
	-- The floor that jumps under a hand and under his club: half its square, and how hard.
	PALM_HALF = 7,
	-- Knocks from under before he comes: seconds before his hand is out, how hard, how far its crust is held up after.
	KNOCKS = table.freeze({
		table.freeze({ 1.17, 0.35, 0.08 }),
		table.freeze({ 0.8, 0.5, 0.2 }),
		table.freeze({ 0.48, 0.7, 0.36 }),
		table.freeze({ 0.28, 0.85, 0.5 }),
	}),
	BREATH = 0.14,
	-- His Heart: beats a minute whole and at his last, and how long one beat's light takes to go.
	BEAT_SLOW = 46,
	BEAT_FAST = 112,
	BEAT_SECONDS = 0.42,
	-- Laid bare it races.
	BEAT_BARE = 150,
	UP_BARE = 0.6,
	-- His pool dark over him in so many seconds, and his Heart's last beat under it this long after he is gone.
	DARKENS = 1.2,
	LAST_BEAT = 2.5,
	-- His Slam's crack, in his own frame: from where the club lands to its end, and how fast it opens (the server's numbers: FIGHT.md).
	CRACK_FROM = 31,
	CRACK_TO = 62,
	CRACK_SECONDS = 0.45,
	-- Dry, it is there for so long.
	SPLIT_HOLD = 3.5,
	-- His thrown crystal: how fast it flies, when the lava comes up round it, how wide, for how long.
	SPEAR_SPEED = 130,
	-- His Drink: his pool over its edge to this far out in so many seconds, and how long it stays if he is let finish.
	FLOOD_TO = 40,
	FLOOD_SECONDS = 12,
	FLOOD_HOLD = 8,
	FLOOD_BACK = 0.7,
	-- It stands for so long, unless its owner breaks it before (BreakSpear).
	SPEAR_STANDS = 6.6,
	WELL_RADIUS = 9,
	-- Places lava bursts from in a circle of another's, and in one wider than WELL_RADIUS.
	GEYSERS = 3,
	GEYSERS_WIDE = 5,
	-- His light goes round under the crust so many times a second he is under, within these.
	LAPS = 0.9,
	LAPS_LEAST = 0.8,
	LAPS_MOST = 2.6,
})

export type THost = {
	-- A bone's frame in the world as he is drawn now; nil while he is not.
	Bone: (name: string) -> CFrame?,
	-- His Root's place: the floor's height in the middle of his pool, looking the way he looks.
	Ground: () -> CFrame,
	-- How much of his health is gone, 0 to 1.
	Hurt: () -> number,
	-- His loose and doubled parts: "Eyes", "Heart" or "Body" lit or dark, "Crystal" there or not; and how bright his Heart is.
	OnLook: (part: string, isLit: boolean) -> (),
	OnGlow: (share: number) -> (),
	-- A copy of the stone he throws, standing on +Y, to fly.
	Spear: () -> BasePart?,
}
-- What the server says with a move: where his thrown crystal lands, and how many degrees to his left a Slam's line lies.
export type TOrder = {
	Target: Vector3?,
	Aim: number?,
	-- The Spear's and Up's: circles of others where lava bursts up out of the floor, all with the blow, and is gone.
	Bursts: { { At: Vector3, Radius: number } }?,
	-- Told where his crystal stands as it lands.
	Landed: ((at: Vector3) -> ())?,
}

local host: THost? = nil
local pool: coreGiantPool.TPool? = nil
-- The one that lies dead over him.
local deadPool: coreGiantPool.TPool? = nil
local clock = 0
local owed: fxLater.TCalls = {}
local isHeartLit, isBare = false, false
local beatAt = 0
local beatEvery: number? = nil
-- When his thrown crystal breaks by itself.
local spearEndsAt = math.huge
-- Strips of lava that have yet to open, and lengths of cracks whose lava has yet to jump.
export type TStrip = { Hot: coreGiantCrack.THot?, IsGone: boolean, Open: () -> coreGiantCrack.THot? }
local strips: { TStrip } = {}
local outAt = 0
local outs: { { At: Vector3, Along: Vector3, Index: number, Born: number } } = {}

local function point(spot: { Bone: string, Offset: Vector3 }): Vector3?
	local bone = if host then host.Bone(spot.Bone) else nil
	return if bone then bone * spot.Offset else nil
end

local function aheadOf(): Vector3
	return if host then host.Ground():VectorToWorldSpace(Vector3.zAxis) else Vector3.zAxis
end

local function stonesOf(list: { { Bone: string, Root: Vector3, Tip: Vector3 } }, share: number): { Vector3 }
	local spots = {}
	for _, stone in list do
		local bone = if host then host.Bone(stone.Bone) else nil
		if bone then table.insert(spots, bone * stone.Root:Lerp(stone.Tip, share)) end
	end
	return spots
end

-- A hand or the club down on the floor: the floor under it jumps, and what lies on it is thrown.
-- What has yet to burst, in turn (Burst).
local bursting: { () -> () } = {}

-- Another giant in the same pool: his own moves and their beats (each move is told its order as its owner made it), and where his Heart is. What he
-- shares with the first is this module's (Point, Ahead, Land...).
export type TGiant = {
	Moves: { [string]: (marks: TMarks, at: TAt, order: any) -> () },
	Marks: { [string]: TMarks },
	Heart: { Bone: string, Offset: Vector3 },
	-- The tips of his open hand's fingers, by bone.
	Tips: { [string]: Vector3 },
}
local giant: TGiant? = nil

-- The tip of each finger of his open hand, in its bone's frame.
local TIPS = table.freeze({
	FingerAL = Vector3.new(1.3, -2.4, 4),
	FingerBL = Vector3.new(0.6, -2.5, 4.6),
	FingerCL = Vector3.new(-1.5, -2.3, 3.9),
})

-- The rock broken round his fingertips, where his open hand has come down to stay.
local function gripped()
	local owner, lying = host, pool
	local hand = if owner then owner.Bone("HandL") else nil
	if not owner or not lying or not hand then return end
	local spots, color = {}, nil
	for name, tip in if giant then giant.Tips else TIPS do
		local bone = owner.Bone(name)
		if not bone then continue end
		local at = bone * tip
		local seen, floor = coreGiantGround.At(at + UP * 2)
		if not floor then continue end
		color = seen
		table.insert(spots, floor)
	end
	local out = hand.LookVector * Vector3.new(-1, 0, -1)
	if color and out.Magnitude > 0.1 then coreGiantPool.Chip(lying, spots, out.Unit, color) end
end

local function land(spot: { Bone: string, Offset: Vector3 }, size: number, half: number, isClub: boolean?)
	local at = point(spot)
	if not at then return end
	local color, floor = coreGiantGround.At(at + UP * 2)
	if not floor then return end
	if not coreGiantFloor.Jump(floor, half, size) then creatureFx.Crater(floor, half, 1.2, 0.7 * size) end
	coreGiantFx.Palm(floor, color, size, isClub)
	if not isClub then gripped() end
	if pool then coreGiantPool.Wave(pool, 0.6 * size) end
end

local function breakOut(spot: { Bone: string, Offset: Vector3 })
	local at = point(spot)
	local lying = pool
	if not at or not lying then return end
	local out = Vector3.new(at.X, lying.At.Y, at.Z)
	coreGiantPool.Break(lying, out, Tune.HAND, 0.4)
	coreGiantFx.HandOut(out)
end

local function lightHeart(isOn: boolean)
	isHeartLit = isOn
	beatAt = clock
	if host then
		host.OnLook("Heart", isOn)
		host.OnLook("Body", isOn)
	end
	if not isOn then coreGiantFx.HeartLight(nil, 0, 0, false) end
end

type TMarks = { [string]: number }
type TAt = (seconds: number, run: () -> ()) -> ()
local MOVES: { [string]: (marks: TMarks, at: TAt, order: TOrder) -> () } = {}

local function heartOf(): Vector3?
	return point(if giant then giant.Heart else coreGiantSpots.Heart)
end

function MOVES.Rise(marks, at)
	local lying = pool
	local base = if host then host.Ground().Position else Vector3.zero
	if host then
		host.OnLook("Eyes", false)
		host.OnLook("Crystal", true)
	end
	lightHeart(false)
	if not lying then return end
	for _, knock in Tune.KNOCKS do
		at(marks.HandIn - knock[1], function()
			coreGiantPool.Knock(lying, knock[2], knock[3])
			coreGiantFx.Under(lying.At, knock[2], lying.Radius * 0.7)
			coreGiantFx.PoolLight(0.35 + 0.65 * knock[2])
		end)
	end
	at(marks.HandIn - Tune.BREATH, function()
		coreGiantPool.Settle(lying, 0.1)
	end)
	at(marks.HandIn, function()
		breakOut(coreGiantSpots.Knuckles)
	end)
	at(marks.HandOut + 0.1, function()
		coreGiantFx.Pour("Arm", 1.2)
	end)
	at(marks.HandSlam, function()
		land(coreGiantSpots.Palm, 1, Tune.PALM_HALF)
	end)
	at(marks.ClubIn, function()
		breakOut(coreGiantSpots.Club)
	end)
	at(marks.Hand2Slam, function()
		land(coreGiantSpots.ClubFloor, 0.8, Tune.PALM_HALF, true)
	end)
	-- The haul: the crust heaves over his back as he pulls, and slides back with him.
	at(marks.Haul, function()
		coreGiantPool.Knock(lying, 0.5, 0.42)
		coreGiantFx.Under(lying.At, 0.8, lying.Radius * 0.5)
	end)
	at(marks.Slip, function()
		coreGiantPool.Settle(lying, 0.12)
		coreGiantPool.Wave(lying, 0.7)
	end)
	at(marks.BodyIn, function()
		coreGiantPool.Break(lying, lying.At, lying.Radius * 0.76, 1)
		coreGiantPool.Let(lying)
		coreGiantFx.Arrived()
		coreGiantFx.Break(lying.At, lying.Radius)
		coreGiantFx.PoolLight(1)
		coreGiantFx.Churn(2.2, Tune.WAIST)
		coreGiantFx.Pour("Body", 1.5)
	end)
	at(marks.BodyIn + 0.4, function()
		coreGiantFx.Shed(stonesOf(coreGiantSpots.Crown, 0.1), 1)
	end)
	at(marks.Up + 0.1, function()
		coreGiantPool.Wave(lying, 0.8)
		coreGiantFx.Churn(0.7, Tune.WAIST)
		coreGiantFx.Drip(coreGiantSpots.Drip, 3.4)
	end)
	at(marks.EyeL, function()
		if host then host.OnLook("Eyes", true) end
		local left, right = point(coreGiantSpots.Eyes[1]), point(coreGiantSpots.Eyes[2])
		local head = if host then host.Bone("Head") else nil
		if left and right and head then coreGiantFx.Eyes({ left, right }, head:VectorToWorldSpace(Vector3.zAxis)) end
	end)
	at(marks.Heart, function()
		lightHeart(true)
		local heart = point(coreGiantSpots.Heart)
		if heart then coreGiantFx.HeartLit(heart, aheadOf()) end
		coreGiantPool.Wave(lying, 0.7)
		coreGiantFx.Churn(1, Tune.WAIST)
	end)
	at(marks.Blow, function()
		land(coreGiantSpots.Palm, 0.75, Tune.PALM_HALF)
	end)
	at(marks.Blow + 0.03, function()
		land(coreGiantSpots.ClubFloor, 0.75, Tune.PALM_HALF, true)
	end)
	at(marks.RoarFrom, function()
		coreGiantPool.Wave(lying, 1.4)
		coreGiantFx.Churn(1.8, Tune.WAIST)
		coreGiantFx.Roar(function()
			local head = if host then host.Bone("Head") else nil
			return point(coreGiantSpots.Mouth), if head then head:VectorToWorldSpace(Vector3.zAxis) else nil
		end, base, marks.RoarTo - marks.RoarFrom)
	end)
	at(marks.RoarFrom + 0.7, function()
		coreGiantPool.Wave(lying, 1)
	end)
	at(marks.RoarTo, function()
		coreGiantFx.Churn(1, Tune.WAIST)
	end)
end

-- Down on the edge of his pool with both hands, one a breath after the other.
local function handsDown(at: TAt, left: number, right: number, size: number)
	at(left, function()
		land(coreGiantSpots.Palm, size, Tune.PALM_HALF)
	end)
	at(right, function()
		land(coreGiantSpots.ClubFloor, size, Tune.PALM_HALF, true)
	end)
end

-- The clip's own way is `aim` degrees to his left; the server lays its line at the target itself, a few degrees off that.
local function slam(marks: TMarks, at: TAt, order: TOrder, aim: number)
	local turn = math.rad(order.Aim or aim)
	at(marks.Top - 0.35, function()
		-- Hauled back over him, his club catches light.
		for index, tip in stonesOf(coreGiantSpots.ClubStones, 0.9) do
			if index % 3 == 1 then coreGiantFx.Glint(tip) end
		end
	end)
	at(marks.Hit, function()
		local club = point(coreGiantSpots.ClubFloor)
		local ground = if host then host.Ground() else nil
		if not club or not ground then return end
		local color, floor = coreGiantGround.At(club + UP * 3)
		local down = floor or club
		coreGiantFloor.Jump(down, Tune.PALM_HALF, 1.25)
		coreGiantFx.Club(down, color, 1)
		if pool then coreGiantPool.Wave(pool, 1.1) end
		-- Dry: the lava that comes up in it is the server's to lay, and its owner's to draw (coreGiantCrack.Open).
		coreGiantCrack.Split(
			ground * CFrame.Angles(0, turn, 0) * Vector3.new(0, 0, Tune.CRACK_FROM),
			ground:VectorToWorldSpace(Vector3.new(math.sin(turn), 0, math.cos(turn))),
			Tune.CRACK_TO - Tune.CRACK_FROM,
			Tune.CRACK_SECONDS,
			Tune.SPLIT_HOLD
		)
	end)
	at(marks.Tug, function()
		local club = point(coreGiantSpots.ClubFloor)
		if club then coreGiantFx.Glint(club + UP * 2) end
	end)
	at(marks.Free, function()
		local club = point(coreGiantSpots.ClubFloor)
		if club then coreGiantFx.Shed({ club }, 1) end
	end)
end

function MOVES.Slam(marks, at, order)
	slam(marks, at, order, -5)
end

function MOVES.SlamL(marks, at, order)
	slam(marks, at, order, 11)
end

function MOVES.SlamR(marks, at, order)
	slam(marks, at, order, -20)
end

-- `inner` to `outer`: the studs from his middle that are struck.
local function sweep(marks, at, inner: number, outer: number)
	at(0, function()
		if host then coreGiantBand.Show(host.Ground(), marks.From, marks.To, inner, outer) end
	end)
	at(marks.Raise, function()
		if pool then coreGiantPool.Unchip(pool) end
	end)
	at(marks.From - 0.06, function()
		coreGiantFx.Rake(function()
			local hand = if host then host.Bone("HandL") else nil
			local finger = if host then host.Bone("FingerBL") else nil
			if not hand or not finger then return nil, nil end
			return hand.Position, finger * Vector3.new(0, -1, 5)
		end, marks.To - marks.From + 0.12)
	end)
end

function MOVES.Sweep(marks, at)
	sweep(marks, at, 19, 33)
end

-- With the hand half shut, inside the cave's stair post.
function MOVES.SweepIn(marks, at)
	sweep(marks, at, 17, 29)
end

function MOVES.Spear(marks, at, order)
	at(0, function()
		local spear = if host then host.Spear() else nil
		if spear then coreGiantSpear.Make(spear) end
	end)
	-- The clip has it in his fist from Snap to Throw, then inside him, and up out of his back again.
	at(marks.Snap, function()
		local root = stonesOf({ coreGiantSpots.Stone }, 0.1)[1]
		if not root then return end
		coreGiantFx.Shatter(root, UP, 0.7)
		coreGiantFx.Shed({ root }, 1)
	end)
	at(marks.Drawn, function()
		local tip = stonesOf({ coreGiantSpots.Stone }, 0.95)[1]
		if tip then coreGiantFx.Glint(tip) end
	end)
	at(marks.Throw, function()
		local target, grip = order.Target, stonesOf({ coreGiantSpots.Stone }, 0.5)[1]
		if not target or not grip then return end
		coreGiantFx.Shatter(grip, (target - grip).Unit, 0.35)
		creatureFx.Later((target - grip).Magnitude / Tune.SPEAR_SPEED, function()
			coreGiantShow.Burst(order.Bursts)
		end)
		coreGiantSpear.Throw(grip, target, (target - grip).Magnitude / Tune.SPEAR_SPEED, function(floor, way)
			local color = coreGiantGround.At(floor + UP * 2)
			coreGiantFloor.Jump(floor, 5, 0.8)
			coreGiantFx.SpearLands(floor, way, color)
			if order.Landed then order.Landed(floor) end
			spearEndsAt = clock + Tune.SPEAR_STANDS
		end)
	end)
	at(marks.Catch, function()
		land(coreGiantSpots.Palm, 0.7, Tune.PALM_HALF)
	end)
	at(marks.Grown, function()
		local tip = stonesOf({ coreGiantSpots.Stone }, 0.95)[1]
		if tip then coreGiantFx.Glint(tip) end
	end)
end

function MOVES.Under(marks, at)
	local lying = pool
	if not lying then return end
	at(marks.Push, function()
		coreGiantPool.Wave(lying, 0.9)
		coreGiantFx.Churn(2, Tune.WAIST)
	end)
	at(marks.BodyIn - 0.08, function()
		coreGiantFx.Sink(lying.At, lying.Radius)
		coreGiantPool.Wave(lying, 1.4)
	end)
	at(marks.Gone, function()
		lightHeart(false)
		coreGiantFx.Churn(0, Tune.WAIST)
		coreGiantPool.Close(lying)
	end)
end

function MOVES.Up(marks, at, order)
	local lying = pool
	if not lying then return end
	at(marks.HandIn, function()
		if host then host.OnLook("Eyes", true) end
		lightHeart(true)
		coreGiantPool.Break(lying, lying.At, lying.Radius * 0.76, 1)
		coreGiantPool.Let(lying)
		coreGiantFx.Break(lying.At, lying.Radius)
		coreGiantFx.PoolLight(1)
		coreGiantFx.Churn(2.2, Tune.WAIST)
	end)
	at(marks.BodyIn, function()
		coreGiantFx.Pour("Body", 1.1)
	end)
	-- Both arms over his head: his Heart is open to whoever saw which side his light stopped on.
	at(Tune.UP_BARE, function()
		isBare = true
		local heart = point(coreGiantSpots.Heart)
		if heart then coreGiantFx.HeartLit(heart, aheadOf()) end
	end)
	at(marks.Set, function()
		coreGiantShow.Burst(order.Bursts)
		isBare = false
		coreGiantFx.Churn(1, Tune.WAIST)
		coreGiantFx.Drip(coreGiantSpots.Drip, 2)
	end)
	handsDown(at, marks.Set, marks.Set + 0.03, 1)
end

-- The same with his body turned to that side.
MOVES.SpearL, MOVES.SpearR = MOVES.Spear, MOVES.Spear

function MOVES.DrinkIn(marks, at)
	local lying = pool
	if not lying then return end
	at(marks.Grip, function()
		coreGiantFx.Churn(1.8, Tune.WAIST)
	end)
	at(marks.Down, function()
		coreGiantPool.Wave(lying, 1)
		local edge = if host then host.Ground().Y else lying.At.Y
		coreGiantCrack.Flood(
			Vector3.new(lying.At.X, edge, lying.At.Z),
			edge - lying.At.Y,
			lying.Radius,
			Tune.FLOOD_TO,
			Tune.FLOOD_SECONDS,
			Tune.FLOOD_HOLD,
			coreGiantFx.EdgeCreeps
		)
	end)
end

function MOVES.Drink(marks, at)
	local lying = pool
	if not lying then return end
	for _, gulp in { marks.Gulp1, marks.Gulp2 } do
		at(gulp, function()
			-- The core's light drawn up through him, and his pool heaving after it.
			coreGiantPool.Wave(lying, 0.8)
			coreGiantFx.Under(lying.At, 0.6, lying.Radius * 0.9)
			local mouth = point(coreGiantSpots.Mouth)
			-- A frame or two after: a layer's six emitters are taken in turn, one a throw.
			if not mouth then return end
			creatureFx.Later(0.05, function()
				coreGiantFx.Gulp(mouth, lying.At.Y)
			end)
			local heart = point(coreGiantSpots.Heart)
			if heart then coreGiantFx.HeartBeat(heart, aheadOf(), 1, true) end
		end)
	end
end

function MOVES.Stagger(marks, at)
	local lying = pool
	at(marks.Break, function()
		coreGiantCrack.Drain(Tune.FLOOD_BACK)
		for _, spot in { coreGiantSpots.Palm, coreGiantSpots.Club } do
			local hand = point(spot)
			if hand then coreGiantFx.Burst(hand, UP, 0.7) end
		end
	end)
	at(marks.Down, function()
		if lying then
			coreGiantFx.Sink(lying.At, lying.Radius)
			coreGiantPool.Wave(lying, 1.6)
		end
		for _, name in { "HandL", "HandR" } do
			land({ Bone = name, Offset = Vector3.zero }, 0.8, Tune.PALM_HALF, name == "HandR")
		end
	end)
	at(marks.Open, function()
		isBare = true
		beatEvery = 60 / Tune.BEAT_BARE
		beatAt = 0
		local heart = point(coreGiantSpots.Heart)
		if heart then coreGiantFx.HeartLit(heart, UP) end
	end)
	at(marks.Slip, function()
		if lying then coreGiantPool.Wave(lying, 1.1) end
	end)
	at(marks.Shut, function()
		isBare = false
		beatEvery = nil
		local heart = point(coreGiantSpots.Heart)
		if heart then coreGiantFx.Shatter(heart, aheadOf(), 0.4) end
	end)
	handsDown(at, marks.HandL, marks.HandR, 0.7)
end

function MOVES.Death(marks, at)
	local lying = pool
	isBare = false
	at(0, function()
		coreGiantCrack.Drain(Tune.FLOOD_BACK)
		beatEvery = 0.24
		coreGiantFx.Churn(1.6, Tune.WAIST)
	end)
	-- It breaks out of him from another place each time, harder each time.
	local places = {
		{ Bone = "ShoulderR", Offset = Vector3.new(-3, 2, 3), Out = Vector3.new(-1, 0.7, 0.8) },
		{ Bone = "Spine", Offset = Vector3.new(6, 1, 5), Out = Vector3.new(1, 0.2, 1) },
		{ Bone = "ShoulderL", Offset = Vector3.new(4, 4, 2), Out = Vector3.new(1, 1, 0.4) },
		{ Bone = "Chest", Offset = Vector3.new(-4, 1, 6), Out = Vector3.new(-0.5, 0.2, 1) },
	}
	for index, place in places do
		at(marks[`Burst{index}`], function()
			local spot = point(place)
			local ground = if host then host.Ground() else nil
			if not spot or not ground then return end
			coreGiantFx.Burst(spot, ground:VectorToWorldSpace(place.Out).Unit, 0.7 + 0.12 * index)
			coreGiantFx.Pour("Body", 1.5, place.Bone)
			if lying then coreGiantPool.Wave(lying, 0.5 + 0.15 * index) end
		end)
	end
	at(marks.Burst5, function()
		local heart = point(coreGiantSpots.Heart)
		if not heart then return end
		coreGiantFx.HeartBursts(heart, stonesOf(coreGiantSpots.Crown, 0.6))
		coreGiantFx.Leak(coreGiantSpots.Pour, marks.Last - marks.Burst5)
		if lying then
			coreGiantPool.Wave(lying, 1.7)
			coreGiantFx.Splash(lying.At, lying.Radius * 0.85, 10, 34)
		end
		beatEvery = 0.9
	end)
	for _, name in { "CrownR", "CrownL" } do
		at(marks[name], function()
			local crown = point({ Bone = name, Offset = Vector3.zero })
			if crown and lying then coreGiantFx.CrownFalls(Vector3.new(crown.X, lying.At.Y, crown.Z)) end
		end)
	end
	at(marks.Fall, function()
		land(coreGiantSpots.Palm, 1, Tune.PALM_HALF)
		coreGiantFx.PoolLight(0.7)
		if lying then coreGiantPool.Wave(lying, 1.2) end
	end)
	at(marks.Reach, function()
		land(coreGiantSpots.Palm, 0.35, 5)
	end)
	at(marks.Last, function()
		-- No burst: it only goes out.
		beatEvery = nil
		lightHeart(false)
		if host then host.OnLook("Eyes", false) end
		coreGiantFx.PoolLight(0.35)
		coreGiantFx.Churn(0.4, Tune.WAIST)
	end)
	at(marks.Sink + 0.9, function()
		if lying then coreGiantPool.Wave(lying, 0.6) end
	end)
	at(marks.Scrape, function()
		local hand = point(coreGiantSpots.Knuckles)
		if hand then coreGiantFx.Shed({ hand }, 1) end
	end)
	-- His hand has let go: the pool goes dark from its rim in, over him.
	at(marks.Gone - 0.15, function()
		coreGiantShow.Bury()
	end)
	-- Quiet, and once more, from far under it: one beat, and it is out.
	at(marks.Gone + Tune.LAST_BEAT, function()
		if not lying then return end
		coreGiantPool.Beat(lying)
		coreGiantFx.LastBeat(lying.At)
	end)
	at(marks.Gone + Tune.LAST_BEAT + 0.16, function()
		coreGiantFx.PoolLight(0)
	end)
end

-- ============================== Public ==============================

-- Whose he is, and the pool he is in.
function coreGiantShow.SetHost(owner: THost, at: coreGiantPool.TPool)
	host = owner
	pool = at
	coreGiantFx.SetBody(owner.Bone, at.At)
end

-- Which giant he is from now on: nil, the first.
function coreGiantShow.Be(other: TGiant?)
	giant = other
end

-- For another giant's moves: his places in the world, the way he looks, a hand on the floor, one coming out of the pool, his Heart and body lit or
-- dark, and how it beats (`every` seconds, nil by his health; `isOpen` with nothing before it).
coreGiantShow.Point, coreGiantShow.Ahead, coreGiantShow.Land = point, aheadOf, land
coreGiantShow.Stones, coreGiantShow.BreakOut, coreGiantShow.LightHeart = stonesOf, breakOut, lightHeart
function coreGiantShow.Beat(every: number?, isOpen: boolean)
	beatEvery, isBare = every, isOpen
end

function coreGiantShow.Host(): (THost?, coreGiantPool.TPool?)
	return host, pool
end

-- He is dead in his pool: it goes dark over him, for good (till Clear).
function coreGiantShow.Bury()
	local lying = pool
	if not lying then return end
	coreGiantFx.Churn(0, Tune.WAIST)
	coreGiantFx.PoolLight(0.12)
	coreGiantFx.Quench(lying.At, lying.Radius)
	coreGiantPool.Freeze(lying, Tune.DARKENS)
	-- Nothing of the lava's comes up through it any more.
	coreLava.Quiet(lying.At.X, lying.At.Z, lying.Radius, true)
	deadPool = lying
end

-- Lava bursts up over the whole of each of these circles, at a few places in it, every circle's first ones first. Two a frame: his blow's own bursts
-- fall in the same one, and an emitter fired twice in a frame draws only once.
function coreGiantShow.Burst(circles: { { At: Vector3, Radius: number } }?)
	if not circles then return end
	for index = 1, Tune.GEYSERS_WIDE do
		for _, circle in circles do
			local count = if circle.Radius > Tune.WELL_RADIUS then Tune.GEYSERS_WIDE else Tune.GEYSERS
			if index > count then continue end
			local turn = index / count * 2 * math.pi + circle.At.X
			local out = Vector3.new(math.cos(turn), 0, math.sin(turn)) * circle.Radius * 0.55
			local _, floor = coreGiantGround.At(circle.At + out + UP * 2)
			local at = floor or circle.At
			table.insert(bursting, function()
				if index == 1 then
					coreGiantFx.Splash(circle.At, circle.Radius * 0.7, count + 2, 34)
					creatureFx.Shake(circle.At, 0.5, 40)
				end
				coreGiantFx.Geyser(at)
			end)
		end
	end
end

local function stepBursts()
	for _ = 1, 2 do
		local begin = table.remove(bursting, 1)
		if not begin then return end
		begin()
	end
end

-- A length of a crack is open: its lava jumps, one length a frame whoever cracks (an emitter fired twice in a frame draws once). In a crowd of them the
-- ones that waited too long are left out, or they would jump behind their crack.
function coreGiantShow.CrackOut(at: Vector3, along: Vector3, index: number)
	table.insert(outs, { At = at, Along = along, Index = index, Born = clock })
end

-- Lava along `along` from `from`, open end to end in `seconds` and hot for `hold` after. One opens a frame: an Overload leaves six at once.
function coreGiantShow.Strip(
	from: Vector3,
	along: Vector3,
	long: number,
	wide: number,
	seconds: number,
	hold: number
): TStrip
	local strip: TStrip = {
		Hot = nil,
		IsGone = false,
		Open = function()
			return coreGiantCrack.Open(from, along, long, wide, seconds, hold, coreGiantShow.CrackOut)
		end,
	}
	table.insert(strips, strip)
	return strip
end

-- `strip` cools before its time, in `seconds`: one that has yet to open never does.
function coreGiantShow.CoolStrip(strip: TStrip, seconds: number)
	strip.IsGone = true
	coreGiantCrack.Cool(strip.Hot, seconds)
end

local function stepStrips()
	local strip = table.remove(strips, 1)
	if strip and not strip.IsGone then strip.Hot = strip.Open() end
	if clock < outAt then return end
	local out = table.remove(outs, 1)
	while out and clock - out.Born > Tune.OUT_WAITS do
		out = table.remove(outs, 1)
	end
	if not out then return end
	outAt = clock + (if fxBudget.Share() < 1 then Tune.OUT_EVERY_LOW else 0)
	coreGiantFx.CrackOut(out.At, out.Along, out.Index)
end

-- Lava let up out of the floor at `at`, `radius` wide for `seconds`: round his thrown crystal, or by itself under whoever keeps far from him.
-- What it gives back is for coreGiantCrack.Cool.
function coreGiantShow.Well(at: Vector3, radius: number, seconds: number): coreGiantCrack.THot?
	coreGiantFx.WellOut(at, radius)
	return coreGiantCrack.Well(at, radius, seconds)
end

-- His thrown crystal, standing in the floor, breaks now: with its lava, when that is taken away before its time.
function coreGiantShow.BreakSpear()
	spearEndsAt = math.huge
	local standing, up = coreGiantSpear.Standing()
	if not standing then return end
	coreGiantSpear.Hide()
	coreGiantFx.Shatter(standing, -up, 0.8)
end

-- He is under, and comes up again in `seconds` facing `facing`: his light circles his pool under its crust until then, `isLeft` which way
-- round. Nobody knows which side it is before it stops.
function coreGiantShow.Circle(facing: Vector3, seconds: number, isLeft: boolean?)
	local lying = pool
	if not lying then return end
	local laps = math.clamp(seconds * Tune.LAPS, Tune.LAPS_LEAST, Tune.LAPS_MOST)
	coreGiantFx.Circles()
	coreGiantPool.Circle(lying, facing, seconds, if isLeft then laps else -laps, coreGiantFx.Circling)
end

-- `move` begun now (a clip's name), `tempo` times as fast, with what the server says of it.
function coreGiantShow.Play(move: string, tempo: number?, order: any?)
	table.clear(owed)
	-- What the last move still draws goes with it.
	coreGiantBand.Hide()
	coreGiantFx.LetGo()
	isBare = false
	beatEvery = nil
	local begin = if giant then giant.Moves[move] else MOVES[move]
	local marks = if giant then giant.Marks[move] else (coreGiantMarks :: { [string]: TMarks })[move]
	if not begin or not marks then return end
	local from, pace = clock, tempo or 1
	begin(marks, function(seconds, run)
		fxLater.Add(owed, from + seconds / pace, run)
	end, order or {})
end

-- The match is over, or he is gone: nothing of his is left standing, lit or owed.
function coreGiantShow.Clear()
	table.clear(bursting)
	table.clear(strips)
	table.clear(outs)
	table.clear(owed)
	local dead = deadPool
	if dead then
		deadPool = nil
		coreLava.Quiet(dead.At.X, dead.At.Z, dead.Radius, false)
	end
	lightHeart(false)
	host, pool, giant = nil, nil, nil
	coreGiantFx.LetGo()
	coreGiantFx.PoolLight(0)
	coreGiantFx.Churn(0, Tune.WAIST)
	coreGiantBand.Hide()
	coreGiantCrack.Clear()
	coreGiantFloor.Clear()
	coreGiantSpear.Hide()
	spearEndsAt = math.huge
end

-- He is here, whole, as a client that comes in late finds him.
function coreGiantShow.Stand()
	local lying = pool
	if not lying or not host then return end
	host.OnLook("Eyes", true)
	lightHeart(true)
	coreGiantPool.Stand(lying)
	gripped()
	coreGiantFx.PoolLight(1)
	coreGiantFx.Churn(1, Tune.WAIST)
end

local function stepHeart()
	local owner = host
	if not owner or not isHeartLit then return end
	local hurt = owner.Hurt()
	local since = clock - beatAt
	if since >= (beatEvery or 60 / (Tune.BEAT_SLOW + (Tune.BEAT_FAST - Tune.BEAT_SLOW) * hurt)) then
		beatAt = clock
		since = 0
		local heart = heartOf()
		if heart then coreGiantFx.HeartBeat(heart, aheadOf(), hurt, isBare) end
	end
	local beat = math.max(1 - since / Tune.BEAT_SECONDS, 0) ^ 2
	coreGiantFx.HeartLight(heartOf(), beat, hurt, isBare)
	owner.OnGlow(0.45 + 0.25 * hurt + 0.3 * beat)
end

-- Once a frame, `dt` of the enemies' time.
function coreGiantShow.Step(dt: number)
	clock += dt
	if dt > 0 then
		fxLater.Step(owed, clock)
		stepHeart()
		stepBursts()
		stepStrips()
		if clock >= spearEndsAt then coreGiantShow.BreakSpear() end
	end
	coreGiantPool.Step(dt)
	coreGiantFloor.Step(dt)
	coreGiantBand.Step(dt)
	coreGiantCrack.Step(dt)
	coreGiantSpear.Step(dt)
	coreGiantFx.Step(dt)
end

return coreGiantShow
