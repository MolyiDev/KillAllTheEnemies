-- Effects that ride a held tool's Handle where it is drawn (the tool's own, or first person's copy) on a Weld, so the
-- engine carries them wherever the Handle ends up this frame: the body's lean, the aim's turn and first person's copy
-- all move it at PreRender in no set order, and a piece placed in the world from an earlier read trails a walk by a
-- frame (the Dice Cup's luck, 2026-12-03). Never hang one on the tool itself: first person's copy is its clone.
local Workspace = game:GetService("Workspace")

local heldRide = {}

-- `part` made to ride on the Weld returned rather than be placed. Parent it only once `Place` has put it on its host,
-- or it falls.
function heldRide.Weld(part: BasePart): Weld
	part.Anchored = false
	part.Massless = true
	local weld = Instance.new("Weld")
	weld.Part1 = part
	weld.Parent = part
	return weld
end

-- The part on `weld` drawn at `at` (world) on `host`, `unhost` the inverse of the host's frame as `at` was worked out.
function heldRide.Place(weld: Weld, host: BasePart, unhost: CFrame, at: CFrame)
	if weld.Part0 ~= host then weld.Part0 = host end
	weld.C0 = unhost * at
end

-- An invisible part to hang Attachments on (emitters, a light, a trail's ends): `Carry` keeps it on its host's own
-- frame, so an attachment's CFrame is in the host's space (`unhost * at`).
function heldRide.Carrier(name: string): (BasePart, Weld)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.one * 0.2
	part.Transparency = 1
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part, heldRide.Weld(part)
end

-- The carrier on `weld` put on `host`, and in the place the first time.
function heldRide.Carry(weld: Weld, host: BasePart)
	if weld.Part0 ~= host then
		weld.Part0 = host
		weld.C0 = CFrame.identity
	end
	local carrier = weld.Part1
	if carrier and not carrier.Parent then carrier.Parent = Workspace end
end

-- The carrier on `weld` let go where it is, its tool put away: what it carries lives out its life there.
function heldRide.Leave(weld: Weld)
	local carrier = weld.Part1
	if carrier then carrier.Anchored = true end
	weld:Destroy()
end

return heldRide
