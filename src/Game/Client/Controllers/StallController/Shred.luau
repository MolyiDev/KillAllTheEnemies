-- A relic sold, chewed up in the shredder's rollers (StallController's Sold; StallCore.Tune's SELL_ timeline): it
-- drops into the hopper's mouth with a bite, then is dragged down into the throat shaking and shrinking, its chips
-- spat up out of the hopper in its rarity's colours and raining round the machine, until it is gone in a last spray.
-- Plain functions over the state the controller keeps: the chips' pool (a Kit) and each relic being chewed.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local meteorFx = require(script.Parent.Parent.Parent.Utils.meteorFx)
local thrownPieces = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.thrownPieces)
local StallCore = require(ReplicatedStorage.Shared.Core.StallCore)

local Shred = {}

local UP = Vector3.yAxis
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)

local Tune = table.freeze({
	-- At most this many chips flying at once (a graphics scale of 1).
	CHIPS = 48,
	-- Chips spat every CHIP_GAP seconds while it is chewed, CHIPS_EACH at a time (more as it goes down), thrown OUT
	-- studs a second sideways and LIFT up (gravity 85: a lift of 20 tops out 2.4 studs over the rim); the last spray
	-- LAST chips, LAST_LIFT higher.
	CHIP_GAP = 0.08,
	CHIPS_EACH = 2,
	CHIPS_MORE = 2,
	OUT = NumberRange.new(2.5, 7),
	LIFT = NumberRange.new(13, 22),
	LAST = 12,
	LAST_LIFT = 1.25,
	-- Chips are pixels of the world's 8 a stud: 2, 3 and 4 of them across.
	SIZES = table.freeze({ 0.25, 0.375, 0.5 }),
	-- It lands OVER studs over the hopper's mouth (StallCore.Layout.DROP_IN) and is gone THROAT under it.
	OVER = 0.5,
	THROAT = 1.6,
	-- The bite: it sits BITE seconds in the mouth, jammed, before the rollers drag it down.
	BITE = 0.12,
	-- How hard it shakes (studs at its widest, SHAKE_HZ a second), how fast it is wrenched about (turns a second), and
	-- its size by the end.
	SHAKE = 0.16,
	SHAKE_HZ = 13,
	WRENCH = 2.4,
	SHRINK_TO = 0.25,
	SIZE_STEP = 0.05,
})

export type TKit = { Pool: thrownPieces.TPool, Templates: { BasePart } }

export type TShred = {
	Body: BasePart,
	Size: Vector3,
	SizeShown: number,
	-- Where it lands in the mouth and where it is gone in the throat, and the floor under the machine.
	Top: Vector3,
	Throat: Vector3,
	Floor: number,
	Palette: { Color3 },
	Start: number,
	NextChip: number,
	-- Its turn about each axis (rad), from how it flew in.
	Turn: Vector3,
}

local random = Random.new()

local function chip(name: string, across: number): Part
	local made = Instance.new("Part")
	made.Name = name
	made.Size = Vector3.one * across
	made.Material = Enum.Material.SmoothPlastic
	made.TopSurface = Enum.SurfaceType.Smooth
	made.BottomSurface = Enum.SurfaceType.Smooth
	made.Anchored = true
	made.CanCollide = false
	made.CanQuery = false
	made.CanTouch = false
	made.CastShadow = false
	return made
end

function Shred.NewKit(): TKit
	local templates: { BasePart } = table.create(#Tune.SIZES)
	for index, across in Tune.SIZES do
		templates[index] = chip(`ShredChip{index}`, across)
	end
	return { Pool = thrownPieces.NewPool("ShredChips", Tune.CHIPS), Templates = templates }
end

-- Its chips flying, at the match's clock `scale`.
function Shred.StepKit(kit: TKit, scale: number)
	thrownPieces.Step(kit.Pool, scale)
end

-- Where a relic thrown into the shredder standing at `shredder` lands: over its hopper's mouth.
function Shred.TopOf(shredder: CFrame): Vector3
	return shredder:PointToWorldSpace(StallCore.Layout.DROP_IN) + UP * Tune.OVER
end

-- `body` (the relic's own model, where and as it flew in) chewed in the shredder standing at `shredder`, in the colours
-- of its rarity's `color`, from `clock`.
function Shred.New(body: BasePart, shredder: CFrame, color: Color3, clock: number): TShred
	local top = Shred.TopOf(shredder)
	return {
		Body = body,
		Size = body.Size,
		SizeShown = 1,
		Top = top,
		Throat = top - UP * (Tune.OVER + Tune.THROAT),
		Floor = shredder.Position.Y,
		-- Its rarity's colour most, a deep and a pale of it, and a white-hot fleck.
		Palette = { color, color, color:Lerp(BLACK, 0.4), color:Lerp(WHITE, 0.45), WHITE },
		Start = clock,
		NextChip = clock + Tune.BITE,
		Turn = Vector3.new(body.CFrame:ToEulerAnglesXYZ()),
	}
end

local function spit(kit: TKit, shred: TShred, count: number, lift: number)
	local palette = shred.Palette
	local templates = kit.Templates
	local at = shred.Top
	for _ = 1, count do
		local angle = random:NextNumber(0, 2 * math.pi)
		local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
		thrownPieces.Throw(
			kit.Pool,
			templates[random:NextInteger(1, #templates)],
			palette[random:NextInteger(1, #palette)],
			at + way * random:NextNumber(0, 0.6),
			way * random:NextNumber(Tune.OUT.Min, Tune.OUT.Max)
				+ UP * random:NextNumber(Tune.LIFT.Min, Tune.LIFT.Max) * lift,
			shred.Floor
		)
	end
end

-- One frame at `clock`: true while it is still being chewed; false once it is gone (its body destroyed, its last
-- spray thrown).
function Shred.Step(kit: TKit, shred: TShred, clock: number, dt: number): boolean
	local seconds = StallCore.Tune.SELL_SHRED
	local age = clock - shred.Start
	if age >= seconds then
		spit(kit, shred, Tune.LAST, Tune.LAST_LIFT)
		meteorFx.Sparkle(shred.Top, 10)
		shred.Body:Destroy()
		return false
	end

	-- Jammed in the mouth for the bite, then dragged down faster and faster.
	local t = math.clamp((age - Tune.BITE) / (seconds - Tune.BITE), 0, 1)
	local down = t * t
	-- Shaken on its own clock, so it shudders alike at any frame rate.
	local shake = Tune.SHAKE * (1 - 0.5 * t)
	local phase = age * Tune.SHAKE_HZ * 2 * math.pi
	local jitter = Vector3.new(math.sin(phase), 0.3 * math.sin(phase * 1.7), math.cos(phase * 1.3)) * shake
	local wrench = Tune.WRENCH * 2 * math.pi * dt
	shred.Turn += Vector3.new(random:NextNumber(-1, 1), random:NextNumber(0.5, 1), random:NextNumber(-1, 1)) * wrench
	local turn = shred.Turn
	shred.Body.CFrame = CFrame.new(shred.Top:Lerp(shred.Throat, down) + jitter) * CFrame.Angles(turn.X, turn.Y, turn.Z)
	local scale = math.round((1 - (1 - Tune.SHRINK_TO) * down) / Tune.SIZE_STEP) * Tune.SIZE_STEP
	if scale ~= shred.SizeShown then
		shred.SizeShown = scale
		shred.Body.Size = shred.Size * scale
	end

	if clock >= shred.NextChip then
		shred.NextChip = clock + Tune.CHIP_GAP
		spit(kit, shred, Tune.CHIPS_EACH + math.round(Tune.CHIPS_MORE * t), 1)
		meteorFx.Sparkle(shred.Top, 2)
	end
	return true
end

-- Gone at once (the stall cleared mid-chew).
function Shred.Destroy(shred: TShred)
	shred.Body:Destroy()
end

return Shred
