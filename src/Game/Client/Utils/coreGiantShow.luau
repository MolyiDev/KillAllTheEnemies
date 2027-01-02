-- The crystal giant's moves as this client shows them: each beat of a clip (coreGiantMarks) told to what draws it, off his own bones. His
-- pool is coreGiantPool's, the floor under his hands coreGiantFloor's, all that flies, runs and lights coreGiantFx's, his lit and dark parts
-- his owner's (OnLook). BossController's child for him begins a move as the server says it, and steps this once a frame after his bones are
-- posed; a move begun over another lets go of what the last still owed.
local Workspace = game:GetService("Workspace")
local giantLens = require(script.Parent.giantLens)
local giantSceneFx = require(script.Parent.giantSceneFx)
local giantScenes = require(game:GetService("ReplicatedStorage").Shared.Utils.giantScenes)
local coreGiantBand = require(script.Parent.coreGiantBand)
local coreGiantCrack = require(script.Parent.coreGiantCrack)
local coreGiantFloor = require(script.Parent.coreGiantFloor)
local coreGiantFx = require(script.Parent.coreGiantFx)
local coreGiantGround = require(script.Parent.coreGiantGround)
local coreGiantMarks = require(script.Parent.coreGiantMarks)
local coreGiantPool = require(script.Parent.coreGiantPool)
local coreGiantSpear = require(script.Parent.coreGiantSpear)
local coreGiantSpots = require(script.Parent.coreGiantSpots)
local lavaTouch = require(script.Parent.lavaTouch)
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
		table.freeze({ 1, 0.35, 0.08 }),
		table.freeze({ 0.8, 0.5, 0.2 }),
		table.freeze({ 0.48, 0.7, 0.36 }),
		table.freeze({ 0.28, 0.85, 0.5 }),
	}),
	BREATH = 0.14,
	-- Where his light breaks out of him at each burst: degrees round his Heart as he is seen from ahead (0 his left, 90 up), how thick, how much of its length.
	-- All round and uneven, no two alike, as the Red Queen's and the T-Rex's; those that go up start behind him (coreGiantFx).
	RAYS = table.freeze({
		{ At = 1.00, Turn = 122, Thick = 2, Long = 1.5 },
		{ At = 1.42, Turn = 34, Thick = 1.3, Long = 1 },
		{ At = 1.70, Turn = 197, Thick = 1.6, Long = 1 },
		{ At = 2.02, Turn = 330, Thick = 1.1, Long = 0.6 },
		{ At = 2.30, Turn = 84, Thick = 2.6, Long = 1.4 },
		{ At = 2.56, Turn = 232, Thick = 0.9, Long = 0.75 },
		{ At = 2.80, Turn = 28, Thick = 1.5, Long = 1 },
		{ At = 3.06, Turn = 146, Thick = 2, Long = 1.4 },
		{ At = 3.18, Turn = 276, Thick = 1.2, Long = 0.5 },
	}),
	-- And as he bursts: every way there is.
	RAYS_LAST = table.freeze({
		{ Turn = 5, Thick = 3.4, Long = 0.8 },
		{ Turn = 24, Thick = 1.6, Long = 1 },
		{ Turn = 47, Thick = 4.8, Long = 1 },
		{ Turn = 66, Thick = 2.2, Long = 1 },
		{ Turn = 84, Thick = 5.4, Long = 1 },
		{ Turn = 101, Thick = 2.6, Long = 1 },
		{ Turn = 119, Thick = 4.4, Long = 1 },
		{ Turn = 141, Thick = 1.8, Long = 0.9 },
		{ Turn = 157, Thick = 3.6, Long = 1 },
		{ Turn = 183, Thick = 2, Long = 0.6 },
		{ Turn = 208, Thick = 4.6, Long = 1 },
		{ Turn = 238, Thick = 2.4, Long = 0.8 },
		{ Turn = 263, Thick = 3.8, Long = 0.6 },
		{ Turn = 291, Thick = 1.7, Long = 0.8 },
		{ Turn = 318, Thick = 4.2, Long = 1 },
		{ Turn = 343, Thick = 2, Long = 0.7 },
	}),
	-- An eye's star: its size, its seconds, and how far it is turned along the eye.
	GLEAM = 2.9,
	GLEAM_SECONDS = 0.45,
	GLEAM_SLANT = 72,
	-- An eye of his dies down over so long, and lights through its lid in so long.
	EYE_DIES = 1,
	EYE_LIGHTS = 0.2,
	-- The light of his last swell.
	SWELL = Color3.fromRGB(186, 104, 255),
	-- A knock of a scene's view his pool answers: none softer than this, its lava thrown no oftener than this; and where the floor jumps at a hard one.
	LENS_CLEAR = 11,
	KNOCK_LEAST = 0.15,
	KNOCK_CLEAR = 27,
	-- And no higher a wave for a harder one.
	KNOCK_WAVE = 2.5,
	-- As he pushes himself up it gives again under his hands, seconds after the first.
	LEANS = table.freeze({ 0.42, 0.85 }),
	-- What gathers as his arms go up: a stone and a crystal, so many times, a tenth apart.
	GATHERS = 8,
	KNOCK_EVERY = 0.22,
	KNOCK_FLOOR = table.freeze({ Vector3.new(-13, 0, 15), Vector3.new(14, 0, 14), Vector3.new(1, 0, 21) }),
	-- He is on his way: so many steps of his light under the crust, to where his hand comes out (his own frame).
	COMES = 8,
	COMES_TO = Vector3.new(4, 0, 11),
	-- His Heart: beats a minute whole and at his last, and how long one beat's light takes to go.
	BEAT_SLOW = 46,
	BEAT_FAST = 112,
	BEAT_SECONDS = 0.42,
	-- Laid bare it races.
	BEAT_BARE = 150,
	UP_BARE = 0.6,
	-- His pool dark over him in so many seconds.
	DARKENS = 1.2,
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
	-- Whose he is by name: what a scene of his has moves of its own for (TakeScene).
	Kind: string?,
}
local giant: TGiant? = nil

-- The tip of each finger of his open hand, in its bone's frame.
local TIPS = table.freeze({
	FingerAL = Vector3.new(1.1, -2.4, 4.3),
	FingerBL = Vector3.new(0.1, -2.5, 4.9),
	FingerCL = Vector3.new(-0.8, -2.3, 4.4),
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

-- The floor struck; in a scene not where its blocks would stand before the lens. False where it would not jump, and wants a
-- crater instead.
local function strike(floor: Vector3, half: number, size: number): boolean
	if giantLens.IsOn() and (floor - Workspace.CurrentCamera.CFrame.Position).Magnitude < half + Tune.LENS_CLEAR then
		return true
	end
	return coreGiantFloor.Jump(floor, half, size)
end

-- A hand or the club down on the floor: the floor under it jumps, and what lies on it is thrown.
local function land(spot: { Bone: string, Offset: Vector3 }, size: number, half: number, isClub: boolean?)
	local at = point(spot)
	if not at then return end
	local color, floor = coreGiantGround.At(at + UP * 2)
	if not floor then return end
	if not strike(floor, half, size) then creatureFx.Crater(floor, half, 1.2, 0.7 * size) end
	coreGiantFx.Palm(floor, color, size, isClub)
	if not isClub then gripped() end
	if pool then coreGiantPool.Wave(pool, 0.6 * size) end
end

-- His weight comes onto a hand of his: his arms carry him, or he would sink. The floor goes down under it, dust is pressed out and a
-- little lava comes up between his fingers.
local function lean(spot: { Bone: string, Offset: Vector3 }, seconds: number)
	local at = point(spot)
	if not at then return end
	local color, floor = coreGiantGround.At(at + UP * 2)
	if not floor then return end
	coreGiantFloor.Press(floor, Tune.PALM_HALF, seconds)
	coreGiantFx.Lean(floor, color)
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

-- How far the star in an eye of his is turned, in degrees: upright, or its long arm along the eye.
local function slant(isLeft: boolean): number
	if giantScenes.LIGHT.Star ~= "Along" then return 0 end
	return if isLeft then -Tune.GLEAM_SLANT else Tune.GLEAM_SLANT
end

-- The middle of what is seen of each eye under his brow, where it shines (Assets/effects/core/style/scenes/eyes_fit.py); his sparks come off its outer corner.
local SHINES: { giantSceneFx.TSpot } = {
	{ Bone = "Head", Offset = Vector3.new(2.44, 2.15, 3.77) },
	{ Bone = "Head", Offset = Vector3.new(-2.55, 2.13, 4.07) },
}

-- An eye of his catches: in a star, or the T-Rex's way, a line of light across the picture and a small one in it.
local function catches(eye: any, isLeft: boolean)
	local isLine = giantScenes.LIGHT.Star == "Line" and giantLens.IsOn()
	local place = point(eye)
	if not isLine then
		coreGiantFx.Gleam(eye, Tune.GLEAM, Tune.GLEAM_SECONDS, slant(isLeft))
	elseif place then
		giantSceneFx.Catch(eye, Tune.GLEAM * 0.6, Tune.GLEAM_SECONDS, false)
		giantSceneFx.Line(eye)
		coreGiantFx.Flash(place, 0.3, 26, Tune.GLEAM_SECONDS, true)
	end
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
	-- The first of it: a light goes under the crust from his pool's middle to where his hand comes out, and stones hop on it.
	local ground = if host then host.Ground() else CFrame.new(base)
	for index = 1, Tune.COMES do
		at(0.1 + index * 0.11, function()
			local spot = ground * (Tune.COMES_TO * (index / Tune.COMES))
			coreGiantFx.Comes(Vector3.new(spot.X, lying.At.Y, spot.Z), index % 3 == 2)
		end)
	end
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
		coreGiantFx.Lid(false, true, 0)
		coreGiantFx.Lid(true, true, 0)
		coreGiantFx.Lid(true, false, Tune.EYE_LIGHTS)
		if left and right and head then
			catches(SHINES[1], true)
			coreGiantFx.EyesBurn(coreGiantSpots.Eyes)
		end
	end)
	at(marks.EyeR, function()
		local right = point(coreGiantSpots.Eyes[2])
		local head = if host then host.Bone("Head") else nil
		coreGiantFx.Lid(false, false, Tune.EYE_LIGHTS)
		if right and head then catches(SHINES[2], false) end
	end)
	at(marks.Find, function()
		local left, right = point(coreGiantSpots.Eyes[1]), point(coreGiantSpots.Eyes[2])
		local head = if host then host.Bone("Head") else nil
		if left and right and head and giantScenes.LIGHT.Star ~= "Line" then
			coreGiantFx.Gleam(SHINES[1], Tune.GLEAM * 0.7, 0.35, slant(true))
			coreGiantFx.Gleam(SHINES[2], Tune.GLEAM * 0.7, 0.35, slant(false))
		end
	end)
	at(marks.Heart, function()
		lightHeart(true)
		local heart = point(coreGiantSpots.Heart)
		if heart then coreGiantFx.HeartLit(heart, aheadOf()) end
		coreGiantPool.Wave(lying, 0.7)
		coreGiantFx.Churn(1, Tune.WAIST)
	end)
	-- Both arms up, and all there is goes into his jaws while they rise: the floor's stones hop, his crystals catch one after another.
	at(marks.LetGo, function()
		if giantLens.IsOn() then coreGiantFx.BreatheIn(coreGiantSpots.Mouth, marks.Slam - marks.LetGo - 0.1) end
		coreGiantPool.Knock(lying, 0.6, 0.9)
	end)
	for index = 1, Tune.GATHERS do
		at(marks.LetGo + 0.1 * index, function()
			local way = index * 2.4
			local off = Vector3.new(math.cos(way), 0, math.sin(way)) * lying.Radius * 0.85
			coreGiantFx.Comes(lying.At + off, true)
			local tips = stonesOf(coreGiantSpots.Crown, 0.9)
			local tip = tips[(index - 1) % math.max(#tips, 1) + 1]
			if tip then coreGiantFx.Glint(tip) end
		end)
	end
	-- His club lit over him, and both down on the edge at once: the floor breaks, and it lets his voice go.
	at(marks.Top - 0.3, function()
		for index, tip in stonesOf(coreGiantSpots.ClubStones, 0.9) do
			if index % 3 == 1 then coreGiantFx.Glint(tip) end
		end
	end)
	at(marks.Slam, function()
		land(coreGiantSpots.Palm, 1.5, Tune.PALM_HALF * 1.2)
		land(coreGiantSpots.ClubFloor, 1.5, Tune.PALM_HALF * 1.2, true)
		coreGiantPool.Wave(lying, 1.4)
		coreGiantFx.Churn(1.2, Tune.WAIST)
		coreGiantFx.PoolLight(1)
	end)
	-- He pushes himself up on both hands, and at the end comes down onto them again, harder.
	at(marks.Lean, function()
		lean(coreGiantSpots.Palm, marks.Up2 - marks.Lean)
		lean(coreGiantSpots.ClubFloor, marks.Up2 - marks.Lean)
	end)
	for _, when in Tune.LEANS do
		at(marks.Lean + when, function()
			for _, spot in { coreGiantSpots.Palm, coreGiantSpots.ClubFloor } do
				local hand = point(spot)
				local color, floor = coreGiantGround.At((hand or base) + UP * 2)
				if hand and floor then coreGiantFx.Lean(floor, color) end
			end
		end)
	end
	at(marks.Blow, function()
		land(coreGiantSpots.Palm, 1.2, Tune.PALM_HALF)
	end)
	at(marks.Blow + 0.03, function()
		land(coreGiantSpots.ClubFloor, 1.2, Tune.PALM_HALF, true)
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
		end, stonesOf({ coreGiantSpots.Stone }, 0.95)[1])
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
	-- His burst out of it is Break's from the first finger on: lavaTouch only lets it hang on him and drip.
	at(0, function()
		lavaTouch.Told(lying.At, lying.Radius, marks.HandIn + 1.1)
	end)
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
			coreGiantFx.Burst(spot, ground:VectorToWorldSpace(place.Out).Unit, 0.7 + 0.12 * index, place.Out.Z > 0.9)
			coreGiantFx.Pour("Body", 1.5, place.Bone)
			if lying then coreGiantPool.Wave(lying, 0.5 + 0.15 * index) end
		end)
	end
	-- His light breaks out of him one ray at a time, each sooner than the last, and all of them stay.
	for _, ray in Tune.RAYS do
		at(ray.At, function()
			local ground = if host then host.Ground() else nil
			if ground then coreGiantFx.Ray(coreGiantSpots.Heart, ground, ray) end
		end)
	end
	-- All of it back into him; and for a breath there is nothing.
	at(marks.Draw, function()
		beatEvery = 0.16
		coreGiantFx.BreatheIn(coreGiantSpots.Mouth, marks.Breath - marks.Draw - 0.35)
		coreGiantFx.PoolLight(0.3)
		coreGiantFx.Churn(0.5, Tune.WAIST)
	end)
	at(marks.Draw + 0.25, function()
		coreGiantFx.RaysBack(0.35)
	end)
	-- His own veins last: his arms', then his body's, and there is only the Heart.
	at(marks.Breath - 0.42, function()
		if host then host.OnLook("Arms", false) end
	end)
	at(marks.Breath - 0.16, function()
		if host then host.OnLook("Body", false) end
	end)
	at(marks.Breath, function()
		beatEvery = nil
		lightHeart(false)
		coreGiantFx.PoolLight(0)
		coreGiantFx.Churn(0, Tune.WAIST)
		if lying then coreGiantPool.Settle(lying, 0.1) end
	end)
	at(marks.Burst5, function()
		local heart = point(coreGiantSpots.Heart)
		if not heart then return end
		lightHeart(true)
		coreGiantFx.PoolLight(1)
		local ground = if host then host.Ground() else nil
		if ground then coreGiantFx.RaysBurst(coreGiantSpots.Heart, ground, Tune.RAYS_LAST) end
		coreGiantFx.Opens(heart)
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
			if crown then coreGiantFx.Shatter(crown, UP, 1.2) end
		end)
	end
	at(marks.Fall, function()
		land(coreGiantSpots.Palm, 1, Tune.PALM_HALF)
		land(coreGiantSpots.ClubFloor, 1, Tune.PALM_HALF, true)
		-- His chest and his chin over the edge, with all his weight.
		local head = point({ Bone = "Head", Offset = Vector3.new(0, -3, 3) })
		if head and lying then coreGiantFx.Topples(Vector3.new(head.X, lying.At.Y, head.Z), aheadOf()) end
		coreGiantFx.PoolLight(0.7)
		if lying then coreGiantPool.Wave(lying, 1.2) end
	end)
	at(marks.Reach, function()
		land(coreGiantSpots.Palm, 0.35, 5)
	end)
	-- Nothing of the lava's flies up before his face as he looks at us.
	at(marks.Look - 0.7, function()
		coreGiantFx.Churn(0, Tune.WAIST)
	end)
	at(marks.EyeR, function()
		coreGiantFx.Lid(false, true, Tune.EYE_DIES)
	end)
	at(marks.Last, function()
		-- No burst: it only dies down, the other one not all the way out yet.
		coreGiantFx.Lid(true, true, Tune.EYE_DIES)
		beatEvery = nil
		lightHeart(false)
		coreGiantFx.PoolLight(0.35)
		coreGiantFx.Churn(0, Tune.WAIST)
	end)
	at(marks.Last + Tune.EYE_DIES, function()
		-- The dark eyes themselves only once there is nothing to see go.
		if host then host.OnLook("Eyes", false) end
		coreGiantFx.Lid(false, false, 0)
		coreGiantFx.Lid(true, false, 0)
	end)
	at(marks.Sink + 0.9, function()
		if lying then coreGiantPool.Wave(lying, 0.6) end
	end)
	at(marks.Scrape, function()
		local hand = point(coreGiantSpots.Knuckles)
		if hand then coreGiantFx.Shed({ hand }, 1) end
	end)
	-- His hand has let go: the pool goes dark from its rim in, over him.
	at(marks.Gone - 0.1, function()
		coreGiantShow.Bury(0.85)
	end)
	at(marks.Gone + 0.3, function()
		coreGiantFx.PoolLight(0)
	end)
	-- Quiet, and once more, from far under it: one slow swell through the cracks, and it is out.
	at(marks.Swell, function()
		if lying then coreGiantPool.Swell(lying, marks.SwellEnds - marks.Swell, Tune.SWELL) end
	end)
end

-- The view was knocked, in a scene: his pool with it, the lava jumping along its edge; and the floor round it at a hard one.
local splashedAt = 0
giantLens.OnKnock = function(size: number)
	local lying = pool
	if not lying or size < Tune.KNOCK_LEAST then return end
	coreGiantPool.Wave(lying, 0.4 * math.min(size, Tune.KNOCK_WAVE))
	if giantLens.Clear > 0 or (clock - splashedAt < Tune.KNOCK_EVERY and size < 1) then return end
	splashedAt = clock
	coreGiantFx.Splash(
		lying.At,
		lying.Radius * 0.92,
		math.round(3 + 6 * math.min(size, 1.5)),
		13 + 12 * math.min(size, 1.5)
	)
	local ground = if host then host.Ground() else nil
	if size < 1 or not ground then return end
	for _, spot in Tune.KNOCK_FLOOR do
		local at = lying.At + ground:VectorToWorldSpace(spot)
		local _, floor = coreGiantGround.At(at + UP * 2)
		-- Not right before the lens: a block of it would cover him.
		if floor and (floor - Workspace.CurrentCamera.CFrame.Position).Magnitude > Tune.KNOCK_CLEAR then
			strike(floor, 5, math.min(0.55 * size, 1))
		end
	end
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
function coreGiantShow.Bury(seconds: number?)
	local lying = pool
	if not lying then return end
	coreGiantFx.Churn(0, Tune.WAIST)
	coreGiantFx.PoolLight(0.12)
	coreGiantFx.Quench(lying.At, lying.Radius)
	coreGiantPool.Freeze(lying, seconds or Tune.DARKENS)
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
					if not giantLens.IsOn() then creatureFx.Shake(circle.At, 0.5, 40) end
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

-- The moves of a giant that are scenes (his Rise, his Death), by whose they are: told by the scene's own module (giantMoltenScene, giantShatteredScene) in place of his fight's.
export type TScened = { Moves: { [string]: (marks: TMarks, at: TAt, order: any) -> () }, Marks: { [string]: TMarks } }
local scened: { [string]: TScened } = {}
function coreGiantShow.TakeScene(kind: string, of: TScened)
	scened[kind] = of
end
function coreGiantShow.SceneMove(kind: string?, move: string): (((marks: TMarks, at: TAt, order: any) -> ())?, TMarks?)
	local of = if kind then scened[kind] else nil
	if not of then return nil, nil end
	return of.Moves[move], of.Marks[move]
end
-- His fight's own telling of `move`, for a scene to go on from.
function coreGiantShow.OwnMove(move: string): ((marks: TMarks, at: TAt, order: any) -> ())?
	return if giant then giant.Moves[move] else MOVES[move]
end

-- `move` begun now (a clip's name), `tempo` times as fast, with what the server says of it.
function coreGiantShow.Play(move: string, tempo: number?, order: any?)
	table.clear(owed)
	-- What the last move still draws goes with it.
	coreGiantBand.Hide()
	coreGiantFx.LetGo()
	isBare = false
	beatEvery = nil
	local kind = if giant then giant.Kind else nil
	local begin, marks = coreGiantShow.SceneMove(kind, move)
	if not begin then
		begin = if giant then giant.Moves[move] else MOVES[move]
		marks = if giant then giant.Marks[move] else (coreGiantMarks :: { [string]: TMarks })[move]
	end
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
