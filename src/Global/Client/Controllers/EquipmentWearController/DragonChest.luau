-- The Dragon's Chest (make_dragon_chest.py's groups: the Chest, still, and its Belly Plates, which a breath in turns up
-- and forward about the collar): a fire breathing behind the ribs. At rest it swells and sinks with a slow breath; drawn
-- up for Fire Breath (dragonWorn.Glow) the plates part over it and it burns bright, flickering near the full. Its glow is
-- the models' (build_models.luau's DragonFire), and its colour the look's painted Fire.
local dragonWorn = require(script.Parent.Parent.Parent.Utils.dragonWorn)
local equipmentPieces = require(script.Parent.Parent.Parent.Utils.equipmentPieces)
local Living = require(script.Parent.Living)

local Tune = table.freeze({
	-- One breath; in is quicker than out. How far the plates turn on it, and wide open (degrees: make_dragon_chest.py's
	-- BREATH is the most they may).
	BREATH_SECONDS = 4.4,
	IN_SHARE = 0.4,
	BREATH_TURN = 3.2,
	OPEN_TURN = 8,
	-- The glow, times the model's own: sunk, at the top of a breath, and drawn up.
	SUNK = 0.5,
	SWOLLEN = 1.3,
	BLAZE = 7,
	-- Drawn up it flickers this much of itself, at these turns a second.
	FLICKER = 0.1,
	FLICKER_HZ = { 7.3, 11.9 },
	-- How fast (a second) it follows what is asked: up, and let go.
	RISE = 11,
	FALL = 3.5,
	-- Written once it is this far off: the glow of the model's own, the plates' turn in degrees.
	GLOW_STEP = 0.03,
	TURN_STEP = 0.05,
	MAX_DT = 0.1,
})

export type TRig = {
	Chest: equipmentPieces.TPiece,
	Plates: equipmentPieces.TPiece,
	Pivot: CFrame,
	Unpivot: CFrame,
	Phase: number,
	Drawn: number,
	Turn: number,
	GlowBase: number,
	GlowShown: number,
	From: Vector3,
	Waited: number,
}

local DragonChest = {}

-- The chest among `parts` (one look's), or nil when they are not it.
function DragonChest.Rig(parts: { equipmentPieces.TPiece }): TRig?
	local chest: equipmentPieces.TPiece?, plates: equipmentPieces.TPiece? = nil, nil
	for _, piece in parts do
		local name = piece.Accessory.Name
		if name == "Chest" then chest = piece end
		if name == "BellyPlates" then plates = piece end
	end
	local pivot = if plates then plates.Pivot else nil
	if not chest or not plates or not pivot then return nil end
	local at = CFrame.new((plates.Attachment.CFrame:Inverse() * pivot.CFrame).Position)
	local surface = chest.Handle:FindFirstChildOfClass("SurfaceAppearance")
	local glow = if surface then surface.EmissiveStrength else 0

	return {
		Chest = chest,
		Plates = plates,
		Pivot = at,
		Unpivot = at:Inverse(),
		Phase = math.random(),
		Drawn = 0,
		Turn = math.huge,
		GlowBase = glow,
		GlowShown = glow,
		-- The middle of the torso: a chest that grows does so all round.
		From = Vector3.new(0, at.Position.Y / 2, 0),
		Waited = 0,
	}
end

local function writeGlow(rig: TRig, glow: number)
	rig.GlowShown = glow
	-- Looked up at each write: a painting replaces the appearance.
	for _, piece in { rig.Chest, rig.Plates } do
		local surface = piece.Handle:FindFirstChildOfClass("SurfaceAppearance")
		if surface then surface.EmissiveStrength = glow end
	end
end

-- Let go of: its glow goes back to what the next rig takes for its rest.
function DragonChest.Drop(rig: TRig)
	if rig.GlowShown ~= rig.GlowBase then writeGlow(rig, rig.GlowBase) end
end

local function smooth(u: number): number
	return u * u * (3 - 2 * u)
end

function DragonChest.Step(rig: TRig, dt: number, now: number, root: BasePart)
	dt, rig.Waited = Living.Due(rig.Waited, dt, root.Position)
	dt = math.min(dt, Tune.MAX_DT)
	if dt <= 0 then return end
	local character = root.Parent :: Model

	rig.Phase = (rig.Phase + dt / Tune.BREATH_SECONDS) % 1
	local phase = rig.Phase
	local breath = if phase < Tune.IN_SHARE
		then smooth(phase / Tune.IN_SHARE)
		else 1 - smooth((phase - Tune.IN_SHARE) / (1 - Tune.IN_SHARE))
	local want = dragonWorn.GlowOf(character)
	local rate = if want > rig.Drawn then Tune.RISE else Tune.FALL
	rig.Drawn += (want - rig.Drawn) * (1 - math.exp(-rate * dt))
	local drawn = rig.Drawn

	local flicker = math.sin(now * Tune.FLICKER_HZ[1] * 2 * math.pi) * math.sin(now * Tune.FLICKER_HZ[2] * 2 * math.pi)
	local low = Tune.SUNK + (Tune.SWOLLEN - Tune.SUNK) * breath
	local glow = rig.GlowBase * (low + (Tune.BLAZE - low) * drawn) * (1 + Tune.FLICKER * drawn * flicker)
	if math.abs(glow - rig.GlowShown) >= Tune.GLOW_STEP then writeGlow(rig, glow) end

	local turn = Tune.BREATH_TURN * breath * (1 - drawn) + Tune.OPEN_TURN * drawn
	if math.abs(turn - rig.Turn) < Tune.TURN_STEP then return end
	rig.Turn = turn
	local moved = rig.Pivot * CFrame.fromAxisAngle(Vector3.xAxis, math.rad(turn)) * rig.Unpivot
	equipmentPieces.Move(rig.Plates, moved)
end

return DragonChest
