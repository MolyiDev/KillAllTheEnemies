-- The Crystal Heart's moving part (make_heart.py's groups): the heart beats in its cage, two knocks and a rest, slow
-- and shallow with nothing standing in the floor and quicker and harder with every crystal, so its wearer can tell how
-- near the pull is; it holds its breath while they shake loose (Clench) and is knocked by each that comes home (Knock).
-- It swells about its back, never past make_heart.py's BEAT, and its size is written in steps. Its cage and the
-- crystals on the back stand still: their light is the trick's (EquipmentTricksController's CrystalPull), which reads
-- each beat off Beats.
local equipmentPieces = require(script.Parent.Parent.Parent.Utils.equipmentPieces)

local Tune = table.freeze({
	-- make_heart.py BEAT: any bigger and it is in the arms.
	MOST = 1.12,
	-- Beats a second, and how much one swells it, with nothing standing and with everything; how much of the first
	-- knock the second is, and how far behind (seconds).
	HZ_CALM = 0.8,
	HZ_FULL = 2.3,
	SWELL_CALM = 0.035,
	SWELL_FULL = 0.085,
	SECOND = 0.55,
	SECOND_AFTER = 0.17,
	-- A knock is up in UP seconds and let go over about DOWN.
	UP = 0.045,
	DOWN = 0.13,
	-- Held in this far while the crystals shake loose; a crystal home knocks it out this far, the last one all the way.
	CLENCH = -0.05,
	KNOCK = 0.06,
	-- The size is written when it is this far from what is worn.
	STEP = 0.012,
	EASE = 9,
})

export type TRig = {
	Piece: equipmentPieces.TPiece,
	About: Vector3,
	-- 0 to 1: how many of the crystals stand.
	Fill: number,
	Phase: number,
	-- The beats so far: the trick lights each.
	Beats: number,
	BeatAt: number,
	IsClenched: boolean,
	Clench: number,
	KnockAt: number,
	Knock: number,
	Worn: number,
}

local CrystalHeart = {}

-- The heart among `parts` (one piece's), or nil when they are not a Crystal Heart's.
function CrystalHeart.Rig(parts: { equipmentPieces.TPiece }): TRig?
	local heart, hasCage = nil, false
	for _, piece in parts do
		local name = piece.Accessory.Name
		if name == "Heart" and piece.Pivot then heart = piece end
		if name == "Cage" then hasCage = true end
	end
	if not heart or not hasCage then return nil end
	return {
		Piece = heart,
		About = (heart.Pivot :: Attachment).Position,
		Fill = 0,
		Phase = math.random(),
		Beats = 0,
		BeatAt = -math.huge,
		IsClenched = false,
		Clench = 0,
		KnockAt = -math.huge,
		Knock = 0,
		Worn = 1,
	}
end

function CrystalHeart.SetFill(rig: TRig, fill: number)
	rig.Fill = math.clamp(fill, 0, 1)
end

-- Its breath held (the crystals shaking loose), or let go.
function CrystalHeart.Clench(rig: TRig, isClenched: boolean)
	rig.IsClenched = isClenched
end

-- Something hit it: `strength` 1 a crystal home, more the last.
function CrystalHeart.Knock(rig: TRig, strength: number, now: number)
	rig.KnockAt = now
	rig.Knock = Tune.KNOCK * strength
end

-- The middle of the heart in the world; nil off a body.
function CrystalHeart.Middle(rig: TRig): Vector3?
	local handle = rig.Piece.Handle
	return if handle.Parent then handle.Position else nil
end

local function knock(age: number): number
	if age < 0 then return 0 end
	if age < Tune.UP then return math.sin(age / Tune.UP * math.pi / 2) end
	return math.exp(-(((age - Tune.UP) / Tune.DOWN) ^ 1.4))
end

function CrystalHeart.Step(rig: TRig, dt: number, now: number)
	rig.Clench += ((if rig.IsClenched then 1 else 0) - rig.Clench) * (1 - math.exp(-Tune.EASE * dt))
	if not rig.IsClenched then
		rig.Phase += (Tune.HZ_CALM + (Tune.HZ_FULL - Tune.HZ_CALM) * rig.Fill * rig.Fill) * dt
		if rig.Phase >= 1 then
			rig.Phase %= 1
			rig.Beats += 1
			rig.BeatAt = now
		end
	end

	local swell = Tune.SWELL_CALM + (Tune.SWELL_FULL - Tune.SWELL_CALM) * rig.Fill
	local since = now - rig.BeatAt
	local beat = math.max(knock(since), Tune.SECOND * knock(since - Tune.SECOND_AFTER))
	local size = 1 + swell * beat + Tune.CLENCH * rig.Clench + rig.Knock * knock(now - rig.KnockAt)
	size = math.min(size, Tune.MOST)
	if math.abs(size - rig.Worn) < Tune.STEP then return end
	rig.Worn = size
	equipmentPieces.MoveScaled(rig.Piece, CFrame.identity, rig.About, Vector3.one * size)
end

return CrystalHeart
