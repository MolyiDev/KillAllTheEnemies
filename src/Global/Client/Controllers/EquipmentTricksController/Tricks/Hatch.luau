-- The Egg Sac drawn: an egg swells up in the bag with every quarter of the kills, each with a note over the last, and
-- the clutch lights up from inside; full, they stir. Hatching, they come open one after another, a cap thrown back and
-- a spiderling leaping out of its own light, and each runs its monster down (hatchlingFx). At the end each swells and
-- bursts. The young and all they throw are in the colours the sac is painted. Out of play the four eggs sit full and
-- calm.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EquipmentWearController = require(script.Parent.Parent.Parent.EquipmentWearController)
local blasts = require(script.Parent.Parent.Parent.Parent.Utils.blasts)
local fxBudget = require(script.Parent.Parent.Parent.Parent.Utils.fxBudget)
local hatchlingFx = require(script.Parent.Parent.Parent.Parent.Utils.hatchlingFx)
local Local = require(script.Parent.Parent.Local)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)

local HATCH = TricksCore.TRICKS.Hatch
local FIRED = TricksCore.FIRED
-- The numbers said of one hatchling each begin here, the last first: which one is how far past it.
local YOUNG = table.freeze({ FIRED.HatchlingPops, FIRED.HatchlingStays, FIRED.HatchlingRuns })

local Tune = table.freeze({
	-- Where its sounds live (Sounds.Equipment.EggSac: Assets/sounds/Review/VersionTricks).
	SOUNDS = "Equipment.EggSac",
	-- The eggs' light (their mask's strength) from empty to full, beating once they are due; its flare as one is
	-- finished and as they hatch. The bag stays lit while its young are out.
	EMPTY = 0.15,
	FULL = 1.5,
	PULSE = 0.5,
	OUT = 0.8,
	EGG_FLARE = 2.2,
	EGG_SECONDS = 0.5,
	HATCH_FLARE = 5,
	HATCH_SECONDS = 0.6,
	-- Each egg's note this many semitones over the last one's, growing and opening.
	EGG_STEP = 2,
	OPEN_STEP = 1.2,
	-- Felt as { magnitude, seconds }: an egg opening (the wearer's own only), one bursting.
	OPEN_SHAKE = { 0.3, 0.1 },
	POP_SHAKE = { 0.7, 0.18 },
	-- A teammate's young are this much quieter, and burst THEIR_POP; no two bites heard nearer than
	-- BITE_GAP, however many bite.
	THEIRS = 0.35,
	THEIR_POP = 0.6,
	BITE_GAP = 0.16,
	-- Those running round their wearer are heard as one, said again this often: its recording's length.
	SKITTER_EVERY = 0.92,
	-- On the lowest graphics (fxBudget's share under this) only this many of a teammate's are drawn; one's own always
	-- all.
	LOW_SHARE = 0.5,
	LOW_THEIRS = 2,
	-- Where one comes out with no sac drawn, from the root: the right hip.
	HIP = Vector3.new(1.8, -0.9, 0),
})

type TSac = {
	Root: BasePart,
	IsSelf: boolean,
	Brood: hatchlingFx.TBrood,
	-- When each egg still to hatch comes open, by which, on the young's clock; and when those circling are next heard.
	Opens: { [number]: number },
	SkitterAt: number,
	-- The full sac's stirs heard so far.
	Stirs: number,
}

local Hatch = {}

local sacs: { [Model]: TSac } = {}
local nextBiteAt = 0

local function play(name: string, at: Vector3, volume: number?)
	SoundsCore.PlayWorldNamed(Tune.SOUNDS, name, at, volume)
end

-- `name` for egg `which`, `step` semitones over the last one's.
local function climb(name: string, at: Vector3, which: number, step: number)
	SoundsCore.PlayWorldClimb(Tune.SOUNDS, name, at, 2 ^ ((which - 1) * step / 12))
end

-- How loud a wearer's young are but as they burst.
local function volumeOf(isSelf: boolean): number
	return if isSelf then 1 else Tune.THEIRS
end

-- What a body's young are heard and felt doing.
local function heardOf(isSelf: boolean): hatchlingFx.THeard
	local volume = volumeOf(isSelf)
	return {
		-- Its recording ends on the landing: a shorter run starts part way in.
		Running = function(at: Vector3, left: number)
			local _, sound = SoundsCore.PlayWorldNamed(Tune.SOUNDS, "Run", at, volume)
			if sound then sound.TimePosition = math.max(hatchlingFx.RUN_HEARD - left, 0) end
		end,
		Latched = function(at: Vector3)
			play("Latch", at, volume)
		end,
		Bitten = function(at: Vector3)
			local now = os.clock()
			if now < nextBiteAt then return end
			nextBiteAt = now + Tune.BITE_GAP
			play("Bite", at, volume)
		end,
		Popped = function(at: Vector3)
			blasts.Add(at, HATCH.RADIUS + TricksCore.GRACE)
			Local.Shake(at, Tune.POP_SHAKE, if isSelf then 1 else 0.5)
		end,
	}
end

local function eggTop(character: Model, root: BasePart, which: number): (Vector3, Vector3)
	local top, way = EquipmentWearController.EggTop(character, which)
	return top or root.CFrame * Tune.HIP, way or Vector3.yAxis
end

-- The sac's paint as it is now, for the young hatched from here on.
local function paint(character: Model, sac: TSac)
	hatchlingFx.Paint(sac.Brood, EquipmentWearController.PaintsOf(character, "Hatch"), Local.GlowOf(character, "Hatch"))
end

local function sacOf(character: Model, root: BasePart, isSelf: boolean): TSac
	local found = sacs[character]
	if found then return found end
	local brood = hatchlingFx.NewBrood(root, function(which: number): Vector3
		return (eggTop(character, root, which))
	end, heardOf(isSelf))
	local sac: TSac = { Root = root, IsSelf = isSelf, Brood = brood, Opens = {}, SkitterAt = 0, Stirs = 0 }
	sacs[character] = sac
	paint(character, sac)
	return sac
end

local function fill(character: Model, sac: TSac, share: number)
	local finished = EquipmentWearController.SacFill(character, share)
	if share < 0 then
		Local.Hold(character, "Hatch", nil)
		return
	end
	local level = Tune.EMPTY + (Tune.FULL - Tune.EMPTY) * share
	Local.Hold(character, "Hatch", level, if share >= 1 then Tune.PULSE else 0)
	if not finished then return end
	Local.Flare(character, "Hatch", Tune.EGG_FLARE, Tune.EGG_SECONDS, os.clock())
	climb("Egg", (eggTop(character, sac.Root, finished)), finished, Tune.EGG_STEP)
end

local function hatch(character: Model, sac: TSac)
	paint(character, sac)
	local first = hatchlingFx.Clock() + HATCH.WINDUP
	for which = 1, HATCH.COUNT do
		sac.Opens[which] = first + (which - 1) * HATCH.EGG_EVERY
	end
	EquipmentWearController.SacHatch(character)
	Local.Hold(character, "Hatch", Tune.OUT, Tune.PULSE)
	SoundsCore.PlayNamedOnPart(Tune.SOUNDS, "Stir", sac.Root)
end

local function open(character: Model, sac: TSac, which: number)
	local top, way = eggTop(character, sac.Root, which)
	EquipmentWearController.SacOpen(character, which)
	hatchlingFx.Egg(sac.Brood, top, way, sac.IsSelf and Local.IsFirstPerson(character))
	Local.Flare(character, "Hatch", Tune.HATCH_FLARE, Tune.HATCH_SECONDS, os.clock())
	if sac.IsSelf then Local.Shake(top, Tune.OPEN_SHAKE) end
	if which == 1 then SoundsCore.PlayNamedOnPart(Tune.SOUNDS, "Cry", sac.Root) end
	climb("Open", top, which, Tune.OPEN_STEP)
end

-- What the server says of hatchling `which`: `first` is the first of the numbers that say it (TricksCore.FIRED).
local function young(sac: TSac, first: number, which: number, at: Vector3, body: number?)
	if first == FIRED.HatchlingPops then
		-- Its swelling and its burst are one recording, the burst HATCH.POP in.
		local where = hatchlingFx.Pop(sac.Brood, which)
		if where then play("Pop", where, if sac.IsSelf then 1 else Tune.THEIR_POP) end
		return
	end
	if not sac.IsSelf and which > Tune.LOW_THEIRS and fxBudget.Share() < Tune.LOW_SHARE then return end
	if first == FIRED.HatchlingStays then
		hatchlingFx.Stay(sac.Brood, which)
	elseif body then
		hatchlingFx.Run(sac.Brood, which, body, at)
	end
end

function Hatch.Fired(what: number, character: Model, root: BasePart, at: Vector3, isSelf: boolean, body: number?)
	local sac = sacOf(character, root, isSelf)
	if what == FIRED.SacFill then
		fill(character, sac, at.X)
	elseif what == FIRED.SacHatch then
		hatch(character, sac)
	elseif what == FIRED.HatchlingsGone then
		table.clear(sac.Opens)
		hatchlingFx.Drop(sac.Brood)
	else
		for _, first in YOUNG do
			if what < first then continue end
			young(sac, first, what - first + 1, at, body)
			break
		end
	end
end

-- What is heard of a sac between the server's words: its wearer's own stirring, full, and its young with nothing to
-- hunt.
local function murmur(character: Model, sac: TSac, clock: number)
	if sac.IsSelf then
		local stirs = EquipmentWearController.SacStirs(character)
		if stirs > sac.Stirs then SoundsCore.PlayNamedOnPart(Tune.SOUNDS, "Squirm", sac.Root) end
		sac.Stirs = stirs
	end
	if clock < sac.SkitterAt then return end
	local at = hatchlingFx.CirclingAt(sac.Brood)
	if not at then return end
	sac.SkitterAt = clock + Tune.SKITTER_EVERY
	play("Skitter", at, volumeOf(sac.IsSelf))
end

function Hatch.Step(dt: number, _now: number)
	hatchlingFx.Step(dt)
	local clock = hatchlingFx.Clock()
	for character, sac in sacs do
		if not character.Parent then
			sacs[character] = nil
			hatchlingFx.Drop(sac.Brood)
			continue
		end
		for which, at in sac.Opens do
			if clock < at then continue end
			sac.Opens[which] = nil
			open(character, sac, which)
		end
		murmur(character, sac, clock)
	end
end

return Hatch
