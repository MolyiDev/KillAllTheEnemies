-- The Crystal Heart drawn: a crystal bursts out of the floor where a body fell, and with each the heart beats quicker
-- and the crystals on its wearer's back light up from the root, a note higher every time; near full the heart is heard.
-- With the last one up the heart holds its breath, every crystal shakes loose and turns its point on it, and they fly
-- home through whatever is in the way, each going in with a knock and a note of its own and the last with everything
-- the back had saved up. Out of play it beats slowly over a dark back. The crystals and all they throw are in the
-- colour its own are painted.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EquipmentWearController = require(script.Parent.Parent.Parent.EquipmentWearController)
local heartCrystalFx = require(script.Parent.Parent.Parent.Parent.Utils.heartCrystalFx)
local Local = require(script.Parent.Parent.Local)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)

local PULL = TricksCore.TRICKS.CrystalPull
local FIRED = TricksCore.FIRED

local Tune = table.freeze({
	-- Where its sounds live (Sounds.Equipment.CrystalHeart: Assets/sounds/Review/VersionTricks).
	SOUNDS = "Equipment.CrystalHeart",
	-- The glow of the back (its mask's strength) with none standing and with all; its flare as one comes up, as each
	-- comes home and as the last does. Pulled, it is held at TORN.
	BACK_EMPTY = 0.12,
	BACK_FULL = 2.6,
	BACK_TORN = 4.5,
	STOOD_FLARE = 2.5,
	STOOD_SECONDS = 0.45,
	HOME_FLARE = 7,
	HOME_SECONDS = 1.1,
	-- The heart's own light, flared by each beat, more with every crystal, and with its cage's by each that comes home.
	BEAT_FLARE = 0.7,
	BEAT_FULL = 1.6,
	BEAT_SECONDS = 0.35,
	ARRIVE_FLARE = 2.2,
	ARRIVE_SECONDS = 0.25,
	-- Its wearer hears it beat from this full on.
	HEARD_FROM = 0.7,
	-- Each crystal's note this many semitones over the last one's, going up and coming home.
	STOOD_STEP = 0.7,
	HOME_STEP = 0.8,
	-- The haul's recording: it ends on the last one home, so it starts as far in as their flight is shorter.
	HAUL_SECONDS = 1.05,
	-- Grains of light a second drawn in while they shake loose.
	GATHER = 34,
	-- Felt as { magnitude, seconds }: one coming home (the wearer's own only), the last.
	ARRIVE_SHAKE = { 0.35, 0.1 },
	HOME_SHAKE = { 1.5, 0.32 },
	-- How hard the heart is knocked by one coming home, and by the last.
	KNOCK = 1,
	LAST_KNOCK = 2,
	-- The chest over the root, where the crystals go with no heart drawn.
	CHEST = Vector3.new(0, 0.3, -0.8),
})

-- A body's heart as drawn: the crystals standing (-1: out of play), whether they are being pulled and how many are
-- home, the beats lit so far. Pulled, on the crystals' clock: when they are torn out (nil once they are) and when the
-- last is home; the grains of light owed.
type THeart = {
	Root: BasePart,
	IsSelf: boolean,
	Standing: number,
	IsPulling: boolean,
	Home: number,
	Beats: number,
	TearAt: number?,
	HomeAt: number,
	Owed: number,
}

local CrystalPull = {}

local hearts: { [Model]: THeart } = {}

local function heartOf(character: Model, root: BasePart, isSelf: boolean): THeart
	local heart = hearts[character]
	if not heart then
		heart = {
			Root = root,
			IsSelf = isSelf,
			Standing = -1,
			IsPulling = false,
			Home = 0,
			Beats = 0,
			TearAt = nil,
			HomeAt = 0,
			Owed = 0,
		}
		hearts[character] = heart
	end
	return heart
end

local function fillOf(heart: THeart): number
	return math.max(heart.Standing, 0) / PULL.MOST
end

-- The heart's beat and the back's light by how many stand.
local function show(character: Model, heart: THeart)
	local fill = fillOf(heart)
	EquipmentWearController.HeartFill(character, fill)
	if heart.Standing < 0 then
		Local.Hold(character, "CrystalPull", nil)
		return
	end
	local level = if heart.IsPulling
		then Tune.BACK_TORN
		else Tune.BACK_EMPTY + (Tune.BACK_FULL - Tune.BACK_EMPTY) * fill ^ 1.4
	Local.Hold(character, "CrystalPull", level, 0, "Back")
end

local function climb(name: string, at: Vector3, semitones: number)
	SoundsCore.PlayWorldClimb(Tune.SOUNDS, name, at, 2 ^ (semitones / 12))
end

local function stood(character: Model, heart: THeart, at: Vector3)
	heartCrystalFx.Stand(character, at, EquipmentWearController.PaintsOf(character, "CrystalPull"))
	heart.Standing = math.max(heart.Standing, 0) + 1
	show(character, heart)
	Local.Flare(character, "CrystalPull", Tune.STOOD_FLARE, Tune.STOOD_SECONDS, os.clock(), "Back")
	climb("Stand", at, (heart.Standing - 1) * Tune.STOOD_STEP)
end

local function sank(character: Model, heart: THeart, at: Vector3)
	heartCrystalFx.Sink(character, at)
	heart.Standing = math.max(heart.Standing - 1, 0)
	show(character, heart)
end

-- The pull is over (or cut short), with `standing` crystals (-1: out of play).
local function calm(character: Model, heart: THeart, standing: number)
	heart.IsPulling = false
	heart.TearAt = nil
	heart.Standing = standing
	EquipmentWearController.HeartClench(character, false)
	show(character, heart)
end

-- One comes home at `at`, `left` still to come.
local function arrived(character: Model, heart: THeart, at: Vector3, left: number)
	if not character.Parent then return end
	local isLast = left == 0
	if isLast then calm(character, heart, 0) end
	heart.Home += 1
	EquipmentWearController.HeartClench(character, false)
	EquipmentWearController.HeartKnock(character, if isLast then Tune.LAST_KNOCK else Tune.KNOCK)
	heartCrystalFx.Arrive(at, isLast, heart.IsSelf and Local.IsFirstPerson(character))
	if isLast then
		Local.Flare(character, "CrystalPull", Tune.HOME_FLARE, Tune.HOME_SECONDS, os.clock())
		Local.Shake(at, Tune.HOME_SHAKE, if heart.IsSelf then 1 else 0.35)
		SoundsCore.PlayNamedOnPart(Tune.SOUNDS, "Home", heart.Root)
	else
		Local.Flare(character, "CrystalPull", Tune.ARRIVE_FLARE, Tune.ARRIVE_SECONDS, os.clock())
		if heart.IsSelf then Local.Shake(at, Tune.ARRIVE_SHAKE) end
		climb("Arrive", at, (heart.Home - 1) * Tune.HOME_STEP)
	end
end

local function pull(character: Model, heart: THeart)
	local root = heart.Root
	local homeAt = heartCrystalFx.Pull(character, function(): Vector3?
		if not character.Parent then return nil end
		return EquipmentWearController.HeartPoints(character) or root.CFrame * Tune.CHEST
	end, function(at: Vector3, left: number)
		arrived(character, heart, at, left)
	end)
	-- None were seen standing (their wearer only just came into view): nothing comes home to end it.
	if not homeAt then
		calm(character, heart, 0)
		return
	end

	heart.IsPulling = true
	heart.Home = 0
	heart.TearAt = heartCrystalFx.Clock() + PULL.WINDUP
	heart.HomeAt = homeAt
	show(character, heart)
	EquipmentWearController.HeartClench(character, true)
	SoundsCore.PlayNamedOnPart(Tune.SOUNDS, "Loose", root)
end

-- How many stand, as the server has it (under 0: out of play): the crystals themselves come one by one.
local function told(character: Model, heart: THeart, fill: number)
	if fill < 0 then
		heartCrystalFx.SinkAll(character)
		calm(character, heart, -1)
	elseif not heart.IsPulling then
		-- While they fly home, the last of them says it is empty.
		heart.Standing = math.round(fill * PULL.MOST)
		show(character, heart)
	end
end

function CrystalPull.Fired(what: number, character: Model, root: BasePart, at: Vector3, isSelf: boolean)
	local heart = heartOf(character, root, isSelf)
	heartCrystalFx.Painted(Local.GlowOf(character, "CrystalPull"), function()
		if what == FIRED.CrystalStood then
			stood(character, heart, at)
		elseif what == FIRED.CrystalSank then
			sank(character, heart, at)
		elseif what == FIRED.CrystalPull then
			pull(character, heart)
		else
			told(character, heart, at.X)
		end
	end)
end

-- Until they are torn out, the light drawn into the heart at `middle`; then the sounds of their going and of their way.
local function stepPull(character: Model, heart: THeart, middle: Vector3?, dt: number)
	if not heart.TearAt then return end
	local now = heartCrystalFx.Clock()
	if now >= heart.TearAt then
		heart.TearAt = nil
		SoundsCore.PlayNamedOnPart(Tune.SOUNDS, "Tear", heart.Root)
		local haul = SoundsCore.PlayNamedOnPart(Tune.SOUNDS, "Haul", heart.Root)
		if haul then haul.TimePosition = math.max(Tune.HAUL_SECONDS - (heart.HomeAt - now), 0) end
		return
	end

	-- None in first person, where it would cross the eye.
	if not middle or (heart.IsSelf and Local.IsFirstPerson(character)) then return end
	heart.Owed += Tune.GATHER * dt
	if heart.Owed < 1 then return end
	heartCrystalFx.Painted(Local.GlowOf(character, "CrystalPull"), function()
		while heart.Owed >= 1 do
			heart.Owed -= 1
			heartCrystalFx.Gather(middle)
		end
	end)
end

-- The heart has beaten: its light with it, and its sound for its wearer near full.
local function beat(character: Model, heart: THeart, now: number)
	local fill = fillOf(heart)
	local flare = Tune.BEAT_FLARE + (Tune.BEAT_FULL - Tune.BEAT_FLARE) * fill
	Local.Flare(character, "CrystalPull", flare, Tune.BEAT_SECONDS, now, "Heart")
	if heart.IsSelf and fill >= Tune.HEARD_FROM then SoundsCore.PlayNamedOnPart(Tune.SOUNDS, "Beat", heart.Root) end
end

function CrystalPull.Step(dt: number, now: number)
	heartCrystalFx.Step(dt)
	for character, heart in hearts do
		if not character.Parent then
			hearts[character] = nil
			heartCrystalFx.SinkAll(character)
			continue
		end
		local middle, beats = EquipmentWearController.HeartPoints(character)
		if heart.IsPulling then stepPull(character, heart, middle, dt) end
		if beats ~= heart.Beats then
			heart.Beats = beats
			beat(character, heart, now)
		end
	end
end

return CrystalPull
