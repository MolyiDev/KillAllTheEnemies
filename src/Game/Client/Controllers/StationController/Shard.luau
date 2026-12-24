-- The T-Rex's shard in the commander's hand, from the catch to the end of the escape: one object all the way. It is held
-- by its foot out of the end of the fist, never through the arm and never turning in it (the user's, 2026-12-23); with
-- what a find out of a chest has round it (relicShow's shine) while it is held up; flipped over the head into the left
-- hand (Toss), and carried there from then on.
-- A plain module: the scene that has the commander steps it after the body (Step).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Commander = require(script.Parent.Commander)
local Curve = require(script.Parent.Curve)
local greenShard = require(script.Parent.Parent.Parent.Utils.greenShard)
local relicShow = require(script.Parent.Parent.Parent.Utils.relicShow)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)

local Shard = {}

local Tune = table.freeze({
	-- The fist's middle down the arm, and how much of the shard's foot is in it.
	FIST = 0.84,
	FOOT = 0.24,
	-- How it lies in the fist: turned about the arm's own across from straight up it (0) to straight out of its end
	-- (-180). Upright with the arm overhead; upright as the left hand takes it; leaning ahead before the chest as they
	-- walk; along the thigh in the seat (scene 12's).
	UP = math.rad(-174),
	CAUGHT = math.rad(-128),
	CARRY = math.rad(-94),
	SEAT = math.rad(-90),
	-- How quick it comes round from one to the next in the fist.
	SETTLE = 6,
	-- The flip: once over, end over end, across the body's front as the lens behind them sees it, RISE studs over the
	-- higher of the two hands.
	TURNS = 1,
	RISE = 1.7,
	-- The flip's beats (Flip), seconds from its start: the arm drawn down with it, up at FLICK, let go of at THROW, in
	-- the air for FLIP, and brought before the chest CARRY_AFTER it is taken. Each starts before the last has stopped.
	FLICK = 0.2,
	THROW = 0.3,
	FLIP = 0.68,
	CARRY_AFTER = 0.3,
	-- The shine: a find of this rarity's, this share of its size (it is seen from an arm's length off, a find from across a
	-- fight); in over IN once the shard is thrust up, and out over OUT as the left hand has it.
	RARITY = ERarities.Epic,
	FIT = 0.62,
	IN = 0.28,
	OUT = 0.5,
	-- Its light: LIGHT held, FLASH as it is caught or thrust up, going back at DECAY; its own glow with it.
	LIGHT = 0.35,
	RANGE = 12,
	FLASH = 0.8,
	DECAY = 4,
	GLOW = 1.1,
	GLOW_FLASH = 3.2,
})

type TToss = { From: CFrame, Since: number, For: number, Across: Vector3, Landed: () -> () }

export type TShard = {
	Model: Model,
	Part: BasePart,
	Long: number,
	Light: PointLight,
	Surface: SurfaceAppearance?,
	Trail: Trail,
	Weld: Weld?,
	IsLeft: boolean,
	-- How it lies in the fist, and is coming to.
	Turn: number,
	Want: number,
	Toss: TToss?,
	-- Seconds into the flip and its next beat (nil: none on).
	Flip: number?,
	Beat: number,
	Shine: relicShow.TShine?,
	Level: number,
	IsShining: boolean,
	Flare: number,
	FlareShown: number,
}

-- The shard's frame on an arm, its foot in the fist, lying `turn` in it.
local function gripOf(long: number, turn: number): CFrame
	return CFrame.new(0, -Tune.FIST, 0) * CFrame.Angles(turn, 0, 0) * CFrame.new(0, long / 2 - Tune.FOOT, 0)
end

-- Where it is on the left arm in the pod's seat (scene 12's acting looks at it): out ahead, forward along the thigh.
Shard.SEAT_GRIP = gripOf(greenShard.LONG, Tune.SEAT)

-- Where a shard caught in `body`'s raised right hand sits, for one that flies there.
function Shard.CatchFrame(body: Commander.TBody): CFrame
	return Commander.PartNow(body, 3) * gripOf(greenShard.LONG, Tune.UP)
end

local function handOf(shard: TShard, body: Commander.TBody): CFrame
	return Commander.PartNow(body, if shard.IsLeft then 4 else 3) * gripOf(shard.Long, shard.Turn)
end

local function weldTo(shard: TShard, body: Commander.TBody)
	local old = shard.Weld
	if old then old:Destroy() end
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = body.Parts[if shard.IsLeft then 4 else 3], shard.Part
	weld.C0 = gripOf(shard.Long, shard.Turn)
	weld.Parent = shard.Part
	shard.Part.Anchored = false
	shard.Weld = weld
end

-- `model` (greenShard's) held in `body`'s hand from now on: caught in the right one, or with `isSeated` in the left as in
-- the pod's seat.
function Shard.Hold(model: Model, body: Commander.TBody, isSeated: boolean?): TShard
	local part = model.PrimaryPart :: BasePart
	-- The flight's own light goes: one light, this one.
	local flown = part:FindFirstChildOfClass("PointLight")
	if flown then flown:Destroy() end
	local light = Instance.new("PointLight")
	light.Color = TutorialCore.GREEN
	light.Range = Tune.RANGE
	light.Brightness = Tune.LIGHT
	light.Shadows = false
	light.Parent = part
	local turn = if isSeated then Tune.SEAT else Tune.UP
	local shard: TShard = {
		Model = model,
		Part = part,
		Long = part.Size.Y,
		Light = light,
		Surface = part:FindFirstChildOfClass("SurfaceAppearance"),
		Trail = relicShow.Streak(part, TutorialCore.GREEN, part.Size.Y * 0.42),
		Weld = nil,
		IsLeft = isSeated == true,
		Turn = turn,
		Want = turn,
		Toss = nil,
		Flip = nil,
		Beat = 0,
		Shine = nil,
		Level = 0,
		IsShining = false,
		Flare = 0,
		FlareShown = 0,
	}
	weldTo(shard, body)
	if not model.Parent then model.Parent = Workspace end
	return shard
end

local function flare(shard: TShard, share: number)
	shard.Flare = math.max(shard.Flare, share)
end

-- Its find's shine, made shut as it is first asked for.
local function shineOf(shard: TShard): relicShow.TShine
	local shine = shard.Shine or relicShow.NewShine(Tune.RARITY, TutorialCore.GREEN, shard.Part.Position, Tune.FIT)
	shard.Shine = shine
	return shine
end

-- It hits the hand: a flash of it and a burst out of the fist.
function Shard.Strike(shard: TShard)
	flare(shard, 1)
	relicShow.BurstShine(shineOf(shard), 0.9)
end

-- Held up for all to see: the find's rays open behind it, its pixels swing out round it. In silence: a chest's sound is
-- not its own (the user's, 2026-12-23), and its catch was heard already.
function Shard.Present(shard: TShard)
	shard.IsShining = true
	flare(shard, 1)
	relicShow.BurstShine(shineOf(shard), 1)
end

-- Thrown out of the right hand, over once and into the left over `seconds`; `landed` as that hand closes on it.
local function throw(shard: TShard, body: Commander.TBody, seconds: number, landed: () -> ())
	local from = handOf(shard, body)
	local weld = shard.Weld
	if weld then weld:Destroy() end
	shard.Weld = nil
	shard.Part.Anchored = true
	shard.Part.CFrame = from
	shard.IsLeft = true
	shard.Turn, shard.Want = Tune.CAUGHT, Tune.CAUGHT
	shard.Toss = { From = from, Since = 0, For = seconds, Across = body.Frame.LookVector, Landed = landed }
	shard.Trail:Clear()
	shard.Trail.Enabled = true
	flare(shard, 0.5)
	SoundsCore.PlayFlatNamed("Stall", "Flip")
end

-- In the left fist along the thigh, the hand on its grip, as they sit.
function Shard.Sit(shard: TShard)
	shard.Want = Tune.SEAT
end

-- They flip it over the head into the left hand, theirs from then on: `body` is posed for it, its eyes with it, until it is
-- before the chest. Asked again, nothing.
function Shard.Flip(shard: TShard)
	if shard.IsLeft or shard.Flip then return end
	shard.Flip, shard.Beat = 0, 0
end

-- Whether the flip is still on (its last pose asked for).
function Shard.IsFlipping(shard: TShard): boolean
	return shard.Flip ~= nil
end

local function stepFlip(shard: TShard, body: Commander.TBody, clock: number, dt: number)
	local poses, channels = Commander.POSES, Commander.CHANNELS
	clock += dt
	shard.Flip = clock
	body.LookPoint = shard.Part.Position
	if shard.Beat < 1 then
		shard.Beat = 1
		-- Both arms are its own, whatever the feet do under it.
		body.KeepR, body.KeepL = 1, 1
		Commander.Breathe(body, nil)
		Commander.Pose(body, poses.TossDip, 8, 0.9)
	end
	if shard.Beat < 2 and clock >= Tune.FLICK then
		shard.Beat = 2
		Commander.Pose(body, poses.TossUp, 11, 0.75)
	end
	if shard.Beat < 3 and clock >= Tune.THROW then
		shard.Beat = 3
		throw(shard, body, Tune.FLIP, function()
			-- Its weight in the hand: the arm goes down with it and the chest after.
			Commander.Pose(body, poses.Taken, 6, 0.6)
			Commander.Kick(body, channels.ARM_L, -9)
			Commander.Kick(body, channels.TORSO + 3, -0.9)
			Commander.Kick(body, channels.TORSO + 5, 0.7)
		end)
	end
	if clock >= Tune.THROW + Tune.FLIP + Tune.CARRY_AFTER then
		shard.Flip = nil
		shard.Want = Tune.CARRY
		body.LookPoint = nil
		Commander.Pose(body, poses.Carry, 3.4, 0.9)
	end
end

-- The same hand of `body`, a copy that takes over from the one that had it.
function Shard.Give(shard: TShard, body: Commander.TBody)
	if not shard.Toss then weldTo(shard, body) end
end

-- Where it is now, for eyes to follow.
function Shard.Position(shard: TShard): Vector3
	return shard.Part.Position
end

-- Where it is in the air: a thrown thing's arc between the two hands, the far one wherever it is by now, its turn whole
-- as it gets there.
local function stepToss(shard: TShard, body: Commander.TBody, toss: TToss, dt: number)
	toss.Since += dt
	local u = math.min(toss.Since / toss.For, 1)
	local to = handOf(shard, body)
	local from = toss.From
	-- Over the higher hand by RISE at its top, whatever is between the two.
	local high = math.max(from.Y, to.Y) + Tune.RISE
	local a, b = math.sqrt(high - from.Y), math.sqrt(high - to.Y)
	local top = a / (a + b)
	local y = high - (high - from.Y) * ((u - top) / top) ^ 2
	local at = from.Position:Lerp(to.Position, u)
	local spin = CFrame.fromAxisAngle(toss.Across, -2 * math.pi * Tune.TURNS * u)
	shard.Part.CFrame = CFrame.new(at.X, y, at.Z) * spin * from.Rotation:Lerp(to.Rotation, Curve.Ease(u))
	if u < 1 then return end
	shard.Toss = nil
	shard.Trail.Enabled = false
	weldTo(shard, body)
	flare(shard, 0.8)
	shard.IsShining = false
	local shine = shard.Shine
	if shine then relicShow.BurstShine(shine, 0.55) end
	CameraController.Shake(0.5, 0.35, 0.22)
	SoundsCore.PlayFlatNamed("Stall", "DrinkCatch")
	toss.Landed()
end

-- A frame of it, after `body`'s; `eye`: where the lens is.
function Shard.Step(shard: TShard, body: Commander.TBody, dt: number, eye: Vector3)
	local flip = shard.Flip
	if flip then stepFlip(shard, body, flip, dt) end
	local toss = shard.Toss
	if toss then
		stepToss(shard, body, toss, dt)
	elseif shard.Turn ~= shard.Want then
		local off = shard.Want - shard.Turn
		shard.Turn = if math.abs(off) < 0.004 then shard.Want else shard.Turn + off * (1 - math.exp(-Tune.SETTLE * dt))
		local weld = shard.Weld
		if weld then weld.C0 = gripOf(shard.Long, shard.Turn) end
	end

	shard.Flare *= math.exp(-Tune.DECAY * dt)
	if shard.Flare < 0.01 then shard.Flare = 0 end
	local flared = math.round(shard.Flare * 40) / 40
	if flared ~= shard.FlareShown then
		shard.FlareShown = flared
		shard.Light.Brightness = Tune.LIGHT + (Tune.FLASH - Tune.LIGHT) * flared
		local surface = shard.Surface
		if surface then surface.EmissiveStrength = Tune.GLOW + (Tune.GLOW_FLASH - Tune.GLOW) * flared end
	end

	local shine = shard.Shine
	if not shine then return end
	shard.Level = math.clamp(shard.Level + dt * (if shard.IsShining then 1 / Tune.IN else -1 / Tune.OUT), 0, 1)
	local at = if shard.Toss then shard.Part.Position else handOf(shard, body).Position
	relicShow.StepShine(shine, at, eye, Curve.Ease(shard.Level), dt)
	-- Its last pixels drained.
	if not shard.IsShining and shard.Level <= 0 and shine.Quiet > 1.2 then
		relicShow.DestroyShine(shine)
		shard.Shine = nil
	end
end

-- Seated for good (the cut into space): in the fist as the seat has it, its shine gone, part of `model` from now on.
function Shard.Seat(shard: TShard, body: Commander.TBody, model: Model)
	local shine = shard.Shine
	if shine then relicShow.DestroyShine(shine) end
	shard.Shine, shard.Toss, shard.Flip = nil, nil, nil
	shard.IsLeft = true
	shard.Turn, shard.Want = Tune.SEAT, Tune.SEAT
	shard.Trail.Enabled = false
	weldTo(shard, body)
	shard.Model.Parent = model
end

function Shard.Destroy(shard: TShard)
	local shine = shard.Shine
	if shine then relicShow.DestroyShine(shine) end
	shard.Shine = nil
	shard.Model:Destroy()
end

return Shard
