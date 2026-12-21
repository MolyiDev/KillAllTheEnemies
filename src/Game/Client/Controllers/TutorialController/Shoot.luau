-- The crystal the commander is asked to shoot (ESteps.Shoot; the user's, 2026-12-21): which one it is as they turn and
-- walk (Pick), and all that points at it: its beat and gold ring (Field.Beckon), the gold mark over it, and the arrows
-- on the floor from their feet (podGuide). It changing hands is seen: the old one's beat settles, the mark glides over,
-- the arrows whip round. Nobody shooting is called again (Step), and the last blow pours the arrows into the crystal
-- they struck (Finish). A plain module: TutorialController counts the blows, says the lines and tells the server.
-- On os.clock, as podGuide.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local EdgeMarkController = require(script.Parent.Parent.EdgeMarkController)
local EdgeMarkTypes = require(script.Parent.Parent.EdgeMarkController.Types)
local Field = require(script.Parent.Field)
local Pick = require(script.Parent.Pick)
local Curve = require(script.Parent.Parent.StationController.Curve)
local podGuide = require(script.Parent.Parent.Parent.Utils.podGuide)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local Shoot = {}

local Tune = table.freeze({
	GOLD = Color3.fromRGB(255, 193, 59),
	PALE = Color3.fromRGB(255, 240, 190),
	-- The crystal is chosen this often (a few rays each).
	PICK_EVERY = 0.1,
	-- The mark stands this far over its crystal's top, and glides to another over GLIDE seconds.
	OVER = 1,
	GLIDE = 0.32,
	-- The arrows end this far off the crystal's foot: it is shot from afar.
	STOP = 3.5,
	-- Nobody shooting this long after it was asked, or after their last blow: it calls again, louder, and every
	-- CALL_EVERY after.
	CALL_AFTER = 4.5,
	CALL_EVERY = 3,
})

local KEY = "TutorialShoot"

export type TShoot = {
	Field: Field.TField,
	Spots: { Pick.TSpot },
	Pick: Pick.TPick,
	GetBody: () -> (Vector3?, Vector3?),
	Guide: podGuide.TGuide?,
	Index: number?,
	PickAt: number,
	-- The mark's glide: from where, onto what, since when.
	MarkFrom: Vector3,
	MarkTo: Vector3,
	MarkSince: number,
	MarkSpec: EdgeMarkTypes.TSpec,
	CallAt: number,
	IsOver: boolean,
}

local function markAt(shoot: TShoot): Vector3
	-- Out of its rest and into the next: no snap at either end.
	return shoot.MarkFrom:Lerp(shoot.MarkTo, Curve.Ease((os.clock() - shoot.MarkSince) / Tune.GLIDE))
end

local function viewOf(feet: Vector3): Pick.TView
	local camera = Workspace.CurrentCamera
	local frame = camera.CFrame
	local tanY = math.tan(math.rad(camera.FieldOfView) / 2)
	local size = camera.ViewportSize
	return {
		Eye = frame.Position,
		Look = frame.LookVector,
		Right = frame.RightVector,
		Up = frame.UpVector,
		TanX = tanY * size.X / math.max(size.Y, 1),
		TanY = tanY,
		Feet = feet,
	}
end

-- Everything turned onto crystal `index`.
local function turnTo(shoot: TShoot, index: number)
	local spot = shoot.Spots[index]
	local top = spot.At + Vector3.yAxis * (spot.Height + Tune.OVER)
	local isFirst = shoot.Index == nil
	shoot.MarkFrom = if isFirst then top else markAt(shoot)
	shoot.MarkTo, shoot.MarkSince = top, os.clock()
	shoot.MarkSpec.Height = spot.Height + Tune.OVER
	shoot.Index = index
	Field.Beckon(shoot.Field, index, Tune.GOLD)
	local middle = Field.MiddleOf(shoot.Field, index)
	local stop = spot.Foot + Tune.STOP
	local guide = shoot.Guide
	if guide then
		podGuide.Aim(guide, spot.At, stop, middle)
		return
	end
	local made = podGuide.NewRound(spot.At, stop, middle, Tune.GOLD, Tune.PALE, function(): Vector3?
		return (shoot.GetBody())
	end, Field.FloorParams(shoot.Field))
	shoot.Guide = made
	podGuide.SetShown(made, true)
end

-- Asked: `getBody` answers the commander's root and head (nil with no body).
function Shoot.New(field: Field.TField, getBody: () -> (Vector3?, Vector3?)): TShoot
	local now = os.clock()
	local shoot: TShoot
	shoot = {
		Field = field,
		Spots = Field.Spots(field),
		Pick = Pick.New(),
		GetBody = getBody,
		Guide = nil,
		Index = nil,
		PickAt = 0,
		MarkFrom = Vector3.zero,
		MarkTo = Vector3.zero,
		MarkSince = now,
		MarkSpec = {
			Picture = EIcons.MeteorCrystal,
			Accent = Tune.GOLD,
			Where = function(): Vector3?
				return if shoot.Index then markAt(shoot) else nil
			end,
			ShowFrom = 0,
			Height = 0,
			IsUpright = true,
		},
		CallAt = now + Tune.CALL_AFTER,
		IsOver = false,
	}
	EdgeMarkController.Add(KEY, shoot.MarkSpec)
	return shoot
end

-- One frame. Returns whether it calls the commander again now (nobody has shot for a while).
function Shoot.Step(shoot: TShoot): boolean
	if shoot.IsOver then return false end
	local now = os.clock()
	local root, head = shoot.GetBody()
	local guide = shoot.Guide
	if guide then podGuide.SetShown(guide, root ~= nil) end
	if not root or not head then return false end

	if now >= shoot.PickAt then
		shoot.PickAt = now + Tune.PICK_EVERY
		local index = Pick.Step(shoot.Pick, viewOf(root), shoot.Spots, now, function(each: number): boolean
			return Field.CanReach(shoot.Field, each, head)
		end)
		if index and index ~= shoot.Index then turnTo(shoot, index) end
	end
	local index = shoot.Index
	if not index or now < shoot.CallAt then return false end

	-- Called again: the mark comes in anew, the arrows are dealt again from their feet, the crystal beats louder.
	shoot.CallAt = now + Tune.CALL_EVERY
	EdgeMarkController.Add(KEY, shoot.MarkSpec)
	if guide then podGuide.Deal(guide) end
	Field.Beckon(shoot.Field, index, Tune.GOLD, true)
	return true
end

-- A blow on crystal `index`: it is the one asked for from the next step on (Pick).
function Shoot.Struck(shoot: TShoot, index: number)
	local now = os.clock()
	Pick.Struck(shoot.Pick, index, now)
	shoot.PickAt = now
	shoot.CallAt = now + Tune.CALL_AFTER
	EdgeMarkController.Hit(KEY)
end

-- The last blow, on crystal `index` (nil: none struck, the field answered by itself): the arrows pour into it, the mark
-- goes with a flourish and the beat is let go.
function Shoot.Finish(shoot: TShoot, index: number?)
	if shoot.IsOver then return end
	shoot.IsOver = true
	Field.Beckon(shoot.Field, nil)
	EdgeMarkController.End(KEY, "Done")
	local guide = shoot.Guide
	shoot.Guide = nil
	if not guide then return end
	if index then
		guide.Door = Field.MiddleOf(shoot.Field, index)
		podGuide.Pour(guide)
	end
	podGuide.Destroy(guide)
end

-- The story gone with it still asked.
function Shoot.Destroy(shoot: TShoot)
	-- First: a mark already ended keeps the end it was given.
	EdgeMarkController.End(KEY, "Gone")
	Shoot.Finish(shoot, nil)
end

return Shoot
