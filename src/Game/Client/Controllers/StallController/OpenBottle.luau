-- A potion's bottle as it is opened (ReplicatedStorage.Models.PotionsOpen, Assets/models/Potions/round5/OPEN.md): its vessel, a
-- hole for a mouth, and what stopped it, both hung unseen from the closed bottle until they take its place, and the looks the
-- vessel takes as it is drunk down. Plain functions over the bottles they make.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local OpenBottle = {}

-- Whose stopper's mesh wears the looks out of sight (Keep): the lightest.
local KEEPER = "SecondWind"

-- The teeth close this far up the stopper from its middle, of its own half length, and never further than this off the mouth.
local BITE_SHARE = 0.35
local BITE_MOST = 0.45

export type TOpen = {
	Vessel: BasePart,
	Stopper: BasePart,
	VesselWeld: Weld,
	StopperWeld: Weld,
	-- From the closed bottle's middle, at the size the bottle was made at.
	VesselOff: Vector3,
	StopperOff: Vector3,
	VesselSize: Vector3,
	StopperSize: Vector3,
	Mouth: Vector3,
	Way: Vector3,
	Teeth: number,
	-- What the vessel wears, half drunk and empty.
	Half: SurfaceAppearance?,
	Empty: SurfaceAppearance?,
}

local function hung(source: BasePart, bottle: BasePart, scale: number): (BasePart, Weld)
	local part = source:Clone()
	part.Transparency = 1
	part.CastShadow = false
	part.Massless = true
	part.Size = source.Size * scale
	part.Anchored = false
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = bottle, part
	weld.C0 = CFrame.new(source.Position * scale)
	weld.Parent = part
	part.Parent = bottle
	return part, weld
end

local function models(): Instance?
	local found = ReplicatedStorage:FindFirstChild("Models")
	return if found then found:FindFirstChild("PotionsOpen") else nil
end

-- What `name` (its data file's) is opened with, nil without it.
function OpenBottle.Of(name: string): Instance?
	local found = models()
	return if found then found:FindFirstChild(name) else nil
end

-- What a vessel wears as it empties: "Half" or "Empty".
local function lookOf(name: string): SurfaceAppearance?
	local found = models()
	local looks = if found then found:FindFirstChild("Drunk") else nil
	local look = if looks then looks:FindFirstChild(name) else nil
	return if look then look:Clone() :: SurfaceAppearance else nil
end

-- Everything a bottle wears once it is opened, worn at `at` in `parent` for as long as that stands: PreloadAsync fetches a mesh
-- but none of a SurfaceAppearance's maps, and one first drawn at a gulp shows bare till they come. `at` is out of sight.
function OpenBottle.Keep(at: CFrame, parent: Instance)
	local source = OpenBottle.Of(KEEPER)
	local vessel = if source then source:FindFirstChild("Vessel") else nil
	local stopper = if source then source:FindFirstChild("Stopper") else nil
	if not vessel or not stopper then return end
	local function wear(look: SurfaceAppearance?)
		if not look then return end
		local part = stopper:Clone() :: BasePart
		part:ClearAllChildren()
		look.Parent = part
		part.CFrame = at
		part.Parent = parent
	end
	for _, full in { stopper, vessel } do
		local worn = full:FindFirstChildOfClass("SurfaceAppearance")
		if worn then wear(worn:Clone()) end
	end
	wear(lookOf("Half"))
	wear(lookOf("Empty"))
end

-- `name` opened, for `bottle`, `scale` times as big as its model; nil without the model.
function OpenBottle.New(name: string, bottle: BasePart, scale: number): TOpen?
	local source = OpenBottle.Of(name)
	local vessel = if source then source:FindFirstChild("Vessel") :: BasePart? else nil
	local stopper = if source then source:FindFirstChild("Stopper") :: BasePart? else nil
	local mouth = if vessel then vessel:FindFirstChild("Mouth") :: Attachment? else nil
	if not vessel or not stopper or not mouth then return nil end
	local at = vessel.Position + mouth.Position
	local way = mouth.CFrame.UpVector
	local size = stopper.Size
	local tall = math.abs(way.X) * size.X + math.abs(way.Y) * size.Y + math.abs(way.Z) * size.Z
	local teeth = (stopper.Position - at):Dot(way) + tall / 2 * BITE_SHARE
	local newVessel, vesselWeld = hung(vessel, bottle, scale)
	local newStopper, stopperWeld = hung(stopper, bottle, scale)
	return {
		Vessel = newVessel,
		Stopper = newStopper,
		VesselWeld = vesselWeld,
		StopperWeld = stopperWeld,
		VesselOff = vessel.Position * scale,
		StopperOff = stopper.Position * scale,
		VesselSize = vessel.Size * scale,
		StopperSize = size * scale,
		Mouth = at * scale,
		Way = way,
		Teeth = math.clamp(teeth * scale, 0.05, BITE_MOST),
		Half = lookOf("Half"),
		Empty = lookOf("Empty"),
	}
end

-- Sized with its bottle, `scale` of what that was made at.
function OpenBottle.Resize(open: TOpen, scale: number)
	open.Vessel.Size = open.VesselSize * scale
	open.VesselWeld.C0 = CFrame.new(open.VesselOff * scale)
	open.Stopper.Size = open.StopperSize * scale
	open.StopperWeld.C0 = CFrame.new(open.StopperOff * scale)
end

-- In `bottle`'s place, stopper and all.
function OpenBottle.Show(open: TOpen, bottle: BasePart)
	bottle.Transparency = 1
	open.Vessel.Transparency = 0
	open.Stopper.Transparency = 0
end

-- Drunk down to `look` (its Half or its Empty).
function OpenBottle.Wear(open: TOpen, look: SurfaceAppearance?)
	if not look then return end
	local worn = open.Vessel:FindFirstChildOfClass("SurfaceAppearance")
	look.Parent = open.Vessel
	if worn then worn:Destroy() end
end

return OpenBottle
