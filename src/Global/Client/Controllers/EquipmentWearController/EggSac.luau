-- The Egg Sac's eggs (make_eggsac.py's groups: Egg 1, the smallest, to Egg 4, each with its Cap): they grow in the torn
-- bag one after another as the kills come in, each popping up on a loose spring; with the bag full they stir, what is
-- in them pushing at the shell now and then; hatching, one swells, its cap is thrown open on its hinge and what was in
-- it is out (the trick draws that), and the shell shrinks away into the empty bag. Out of play all four sit full and
-- calm. Every size stays under make_eggsac.py's SWELL and every cap inside its OPEN; a size is written in steps.
local equipmentPieces = require(script.Parent.Parent.Parent.Utils.equipmentPieces)
local springStep = require(script.Parent.Parent.Parent.Utils.springStep)

local EGGS = 4
local RAD = math.pi / 180

local Tune = table.freeze({
	-- make_eggsac.py: SWELL, and OPEN of the caps.
	MOST = 1.12,
	OPEN = 80 * RAD,
	-- An egg shows at this size with its first kill, and is whole at its last; its growing sprung (radians a second,
	-- damping).
	SEED = 0.4,
	SPRING = 16,
	DAMPING = 0.32,
	-- One finished is popped this hard (a share a second).
	POP = 2.2,
	-- Full, one of them stirs every STIR_EVERY seconds: swollen this hard, rocked up to ROCK about its foot.
	STIR_EVERY = NumberRange.new(0.25, 0.8),
	STIR = 1.5,
	ROCK = 5 * RAD,
	ROCK_SPRING = 24,
	ROCK_DAMPING = 0.24,
	ROCK_KICK = 2.4,
	-- Hatching they swell to MOST; opened, an egg's cap is on a spring, and its shell shrinks away EMPTY seconds later
	-- over GOES.
	CAP_SPRING = 22,
	CAP_DAMPING = 0.36,
	EMPTY = 0.5,
	GOES = 0.4,
	-- A size is written STEP from the last one; under GONE it is not drawn. Nothing of an egg this near its rest is
	-- written.
	STEP = 0.015,
	GONE = 0.06,
	STILL = 1e-3,
})

type TEgg = {
	Shell: equipmentPieces.TPiece,
	Cap: equipmentPieces.TPiece?,
	-- Its foot and its cap's hinge in their spot's space, each in the frame it turns in; its foot in each handle.
	Foot: CFrame,
	Hinge: CFrame,
	ShellFoot: Vector3,
	CapFoot: Vector3,
	-- Its size and the one written, its rocking and its cap's opening, each on its spring.
	Size: number,
	SizeVelocity: number,
	Worn: number,
	Rock: number,
	RockVelocity: number,
	Open: number,
	OpenVelocity: number,
	-- About to come open, and when it did (os.clock; nil: shut).
	IsSwelling: boolean,
	OpenedAt: number?,
	-- Drawn at rest: nothing to write until something moves it.
	IsStill: boolean,
}

export type TRig = {
	Eggs: { TEgg },
	-- The kills' share told (under 0: out of play), when the next stirs and how many times one has.
	Fill: number,
	StirAt: number,
	Stirs: number,
	IsFresh: boolean,
}

local EggSac = {}

-- Where a moving piece turns in its spot's space.
local function pivotOf(piece: equipmentPieces.TPiece, pivot: Attachment): CFrame
	return piece.Attachment.CFrame:Inverse() * pivot.CFrame
end

local function eggOf(shell: equipmentPieces.TPiece, cap: equipmentPieces.TPiece?): TEgg?
	if not shell.Pivot then return nil end
	local foot = pivotOf(shell, shell.Pivot)
	local hinge = if cap and cap.Pivot then pivotOf(cap, cap.Pivot) else foot
	return {
		Shell = shell,
		Cap = cap,
		Foot = foot,
		Hinge = hinge,
		ShellFoot = shell.Pivot.Position,
		CapFoot = if cap then (cap.Attachment.CFrame * foot).Position else Vector3.zero,
		Size = 1,
		SizeVelocity = 0,
		Worn = 1,
		Rock = 0,
		RockVelocity = 0,
		Open = 0,
		OpenVelocity = 0,
		IsSwelling = false,
		OpenedAt = nil,
		IsStill = false,
	}
end

-- The eggs among `parts` (one piece's), or nil when they are not an Egg Sac's.
function EggSac.Rig(parts: { equipmentPieces.TPiece }): TRig?
	local byName: { [string]: equipmentPieces.TPiece } = {}
	for _, piece in parts do
		byName[piece.Accessory.Name] = piece
	end
	if not byName.EggSac then return nil end

	local eggs = table.create(EGGS)
	for index = 1, EGGS do
		local shell = byName[`Egg{index}`]
		local egg = if shell then eggOf(shell, byName[`Egg{index}Cap`]) else nil
		if not egg then return nil end
		eggs[index] = egg
	end
	return { Eggs = eggs, Fill = -1, StirAt = 0, Stirs = 0, IsFresh = true }
end

-- How big egg `index` is with `fill` of the kills in: whole out of play, none before its own share begins.
local function grownTo(fill: number, index: number): number
	if fill < 0 then return 1 end
	local share = math.clamp(fill * EGGS - (index - 1), 0, 1)
	return if share <= 0 then 0 else Tune.SEED + (1 - Tune.SEED) * share
end

-- Every egg moving again, swelling for its hatching or not.
local function rouse(rig: TRig, isSwelling: boolean)
	for _, egg in rig.Eggs do
		egg.IsSwelling = isSwelling
		egg.IsStill = false
	end
end

-- The kills' share (under 0: out of play). Returns the egg finished by it, nil for none.
function EggSac.SetFill(rig: TRig, fill: number): number?
	local was = rig.Fill
	rig.Fill = fill
	rouse(rig, false)
	if rig.IsFresh or was < 0 then return nil end
	local whole = math.floor(fill * EGGS + 1e-3)
	if whole <= math.floor(was * EGGS + 1e-3) then return nil end
	rig.Eggs[whole].SizeVelocity += Tune.POP
	return whole
end

-- The whole clutch swells, about to come open one by one (Open).
function EggSac.Hatch(rig: TRig)
	rig.Fill = 0
	rouse(rig, true)
end

-- Egg `index` comes open.
function EggSac.Open(rig: TRig, index: number, now: number)
	local egg = rig.Eggs[index]
	if not egg then return end
	egg.IsSwelling = false
	egg.OpenedAt = now
	egg.IsStill = false
end

-- The top of egg `index` in the world and the way it looks; nil off a body.
function EggSac.Top(rig: TRig, index: number): (Vector3?, Vector3?)
	local egg = rig.Eggs[index]
	local spot = if egg then egg.Shell.BodyAttachment else nil
	if not egg or not spot then return nil, nil end
	local hinge = spot.WorldCFrame * egg.Shell.Adjust * egg.Hinge
	return hinge.Position, hinge.UpVector
end

-- How big egg `index` should be now, and whether it is open: one that has emptied is shut again, gone until it grows
-- anew.
local function wanted(rig: TRig, egg: TEgg, index: number, now: number): (number, boolean)
	local openedAt = egg.OpenedAt
	if not openedAt then return if egg.IsSwelling then Tune.MOST else grownTo(rig.Fill, index), false end
	local emptied = (now - openedAt - Tune.EMPTY) / Tune.GOES
	if emptied < 1 then return 1 - math.max(emptied, 0), true end

	egg.OpenedAt = nil
	egg.Size, egg.SizeVelocity = 0, 0
	egg.Open, egg.OpenVelocity = 0, 0
	return grownTo(rig.Fill, index), false
end

local function pose(piece: equipmentPieces.TPiece, moved: CFrame, about: Vector3, size: number, isResized: boolean)
	local clear = if size > Tune.GONE then 0 else 1
	if piece.Handle.Transparency ~= clear then piece.Handle.Transparency = clear end
	if isResized then
		equipmentPieces.MoveScaled(piece, moved, about, Vector3.one * size)
	else
		equipmentPieces.MoveAt(piece, moved, about, Vector3.one * size)
	end
end

local function draw(egg: TEgg)
	local size = math.clamp(egg.Size, Tune.GONE, Tune.MOST)
	local isResized = math.abs(size - egg.Worn) >= Tune.STEP or (size == Tune.GONE and egg.Worn ~= size)
	if isResized then egg.Worn = size end

	local rock = Tune.ROCK * math.tanh(egg.Rock / Tune.ROCK)
	local turn = egg.Foot * CFrame.Angles(rock, 0, rock * 0.6) * egg.Foot:Inverse()
	pose(egg.Shell, turn, egg.ShellFoot, egg.Worn, isResized)
	local cap = egg.Cap
	if not cap then return end
	-- Its hinge is where the egg's size puts it.
	local foot = egg.Foot.Position
	local hinge = egg.Hinge.Rotation + foot + (egg.Hinge.Position - foot) * egg.Worn
	local opened = CFrame.Angles(Tune.OPEN * math.clamp(egg.Open, 0, 1.1), 0, 0)
	pose(cap, turn * hinge * opened * hinge:Inverse(), egg.CapFoot, egg.Worn, isResized)
end

local function stepEgg(rig: TRig, egg: TEgg, index: number, dt: number, now: number)
	local target, isOpen = wanted(rig, egg, index, now)
	if rig.IsFresh then
		egg.Size = target
	else
		egg.Size, egg.SizeVelocity = springStep(egg.Size, egg.SizeVelocity, target, Tune.SPRING, Tune.DAMPING, dt)
	end
	egg.Rock, egg.RockVelocity = springStep(egg.Rock, egg.RockVelocity, 0, Tune.ROCK_SPRING, Tune.ROCK_DAMPING, dt)
	if isOpen then
		egg.Open, egg.OpenVelocity = springStep(egg.Open, egg.OpenVelocity, 1, Tune.CAP_SPRING, Tune.CAP_DAMPING, dt)
	end

	local motion = math.abs(egg.Size - target)
		+ math.abs(egg.SizeVelocity)
		+ math.abs(egg.Rock)
		+ math.abs(egg.RockVelocity)
	egg.IsStill = not isOpen and motion < Tune.STILL
	draw(egg)
end

local function stir(rig: TRig, now: number)
	rig.StirAt = now + Tune.STIR_EVERY.Min + math.random() * (Tune.STIR_EVERY.Max - Tune.STIR_EVERY.Min)
	local egg = rig.Eggs[math.random(EGGS)]
	rig.Stirs += 1
	egg.SizeVelocity += Tune.STIR
	egg.RockVelocity += Tune.ROCK_KICK * (if math.random() < 0.5 then 1 else -1)
	egg.IsStill = false
end

function EggSac.Step(rig: TRig, dt: number, now: number)
	if rig.Fill >= 1 and now >= rig.StirAt then stir(rig, now) end
	for index, egg in rig.Eggs do
		if not egg.IsStill then stepEgg(rig, egg, index, dt, now) end
	end
	rig.IsFresh = false
end

return EggSac
