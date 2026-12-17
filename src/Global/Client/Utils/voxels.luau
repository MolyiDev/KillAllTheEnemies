-- The house pixel as a studded voxel (VFX.md 105): a real cube turning over, drawn as a 64 frame sheet in place of the
-- flat square every loose particle used to be. The kits under ReplicatedStorage.Effects hold theirs already (dressed by
-- Assets/effects/pistol/voxel.py, the same rule); an emitter built in code asks Dress once, beside its Texture.
local voxels = {}

-- The flat square (Assets/effects/pistol/images.json): still what lies on the floor, a streak, a flash's heart and a
-- beam.
voxels.BLOCK = "rbxassetid://89149759592651"

-- What the square was for, told by the LightEmission it was given. One look for all of them put the lights out (the
-- Cauldron's circle, 2026-12-16). Grow: the sheet's cube against the square it replaces; IsSolid: solid until its size
-- ends it.
type TKind = { Sheet: string, Grow: number, Emission: number, Brightness: number, IsSolid: boolean }
local LIGHT: TKind =
	{ Sheet = "rbxassetid://135598089968320", Grow = 1.35, Emission = 0.42, Brightness = 1.75, IsSolid = false }
local SPARK: TKind =
	{ Sheet = "rbxassetid://132236971406861", Grow = 1.5, Emission = 0.85, Brightness = 2.6, IsSolid = false }
local FIRE: TKind =
	{ Sheet = "rbxassetid://94147007716528", Grow = 0.98, Emission = 0.14, Brightness = 1.75, IsSolid = true }
local PAINT: TKind =
	{ Sheet = "rbxassetid://102550476104808", Grow = 0.74, Emission = 0, Brightness = 1.35, IsSolid = true }

local Tune = table.freeze({
	LIT = 0.75,
	-- A light no bigger than this (studs) is a point: only whether it glows is seen.
	TINY = 0.42,
	-- A flash's heart stands still and is gone in HEART_LIFE: it stays a flat square of light.
	HEART_SPEED = 0.05,
	HEART_LIFE = 0.25,
	-- Never more solid than this clear: a ghost's wisp, which keeps its own clearness.
	GHOST = 0.15,
	-- A solid one left with a size at its end shrinks away over the last of its life.
	SHRINK_AT = 0.8,
	-- The engine plays a sheet at 30 frames a second at most. Each cube turns at its own pace, from its own frame.
	FRAMES = NumberRange.new(18, 30),
})

local GROWN: { [string]: number } = {
	[LIGHT.Sheet] = LIGHT.Grow,
	[SPARK.Sheet] = SPARK.Grow,
	[FIRE.Sheet] = FIRE.Grow,
	[PAINT.Sheet] = PAINT.Grow,
}

local function isLoose(emitter: ParticleEmitter): boolean
	if emitter.Texture ~= voxels.BLOCK or emitter.Name == "Core" then return false end
	if emitter.Orientation ~= Enum.ParticleOrientation.FacingCamera then return false end
	-- A black one is a hole, not a light (the T-Rex's pupil).
	if emitter.Brightness <= 0 then return false end
	local fastest = math.max(math.abs(emitter.Speed.Min), math.abs(emitter.Speed.Max))
	if fastest <= Tune.HEART_SPEED and emitter.Lifetime.Max <= Tune.HEART_LIFE then return false end
	for _, key in emitter.Squash.Keypoints do
		if key.Value ~= 0 then return false end
	end
	return true
end

local function grownSize(keys: { NumberSequenceKeypoint }, grow: number, isSolid: boolean): NumberSequence
	local sized = table.create(#keys + 1)
	local last = keys[#keys]
	local shrinks = isSolid and last.Value > 0
	for index, key in keys do
		if shrinks and key.Time >= Tune.SHRINK_AT then
			local before = keys[index - 1]
			local share = (Tune.SHRINK_AT - before.Time) / (key.Time - before.Time)
			local value = before.Value + (key.Value - before.Value) * share
			local envelope = before.Envelope + (key.Envelope - before.Envelope) * share
			table.insert(sized, NumberSequenceKeypoint.new(Tune.SHRINK_AT, value * grow, envelope * grow))
			table.insert(sized, NumberSequenceKeypoint.new(1, 0))
			break
		end
		table.insert(sized, NumberSequenceKeypoint.new(key.Time, key.Value * grow, key.Envelope * grow))
	end
	return NumberSequence.new(sized)
end

-- `emitter`'s flat square turned to a voxel now, by what it is set to; false when it is not a loose square.
function voxels.Paint(emitter: ParticleEmitter): boolean
	if not isLoose(emitter) then return false end
	local sizes = emitter.Size.Keypoints
	local biggest = 0
	for _, key in sizes do
		biggest = math.max(biggest, key.Value)
	end
	local lit = emitter.LightEmission
	local kind = if lit >= Tune.LIT
		then (if biggest <= Tune.TINY then SPARK else LIGHT)
		elseif lit > 0 then FIRE
		else PAINT

	emitter.Size = grownSize(sizes, kind.Grow, kind.IsSolid)
	if kind.IsSolid then
		local clearest = 1
		for _, key in emitter.Transparency.Keypoints do
			clearest = math.min(clearest, key.Value)
		end
		if clearest < Tune.GHOST then emitter.Transparency = NumberSequence.new(0) end
	end
	emitter.Texture = kind.Sheet
	emitter.LightEmission = kind.Emission
	emitter.Brightness = kind.Brightness
	emitter.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8
	emitter.FlipbookMode = Enum.ParticleFlipbookMode.Loop
	emitter.FlipbookFramerate = Tune.FRAMES
	emitter.FlipbookStartRandom = true
	emitter.FlipbookBlendFrames = false
	-- Lit from one side in every frame: turned on the screen, each would be lit from its own.
	emitter.Rotation = NumberRange.new(0)
	emitter.RotSpeed = NumberRange.new(0)
	return true
end

-- The same once its builder has finished setting it, before the frame is drawn: asked for where its Texture is written,
-- while the size and the light that say which voxel it is are still to come.
function voxels.Dress(emitter: ParticleEmitter)
	task.defer(voxels.Paint, emitter)
end

-- How many times the size it was authored at `emitter` is drawn (1: a flat square), for code that writes its Size anew.
function voxels.Grown(emitter: ParticleEmitter): number
	return GROWN[emitter.Texture] or 1
end

return voxels
