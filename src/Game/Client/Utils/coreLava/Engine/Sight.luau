-- What the lava's stages stand on the map and somebody can have between his eye and his body (the arches, the posts, dead crystal, what came down) goes
-- see-through while it is there, as the map's own crystals do (meteorPieces, GlobalClient's nearView): only LocalTransparencyModifier, on a few steps, written
-- when it changes. Solid at once in first person and while a scene has the camera.
local Workspace = game:GetService("Workspace")
local Pour = require(script.Parent.Pour)
local nearView = require(script.Parent.Parent.Parent.Parent.Parent.GlobalClient.Utils.nearView)

local Sight = {}

-- As the map's crystals: over so many studs of depth, in so many seconds and steps, and as far as this. A post is cover, and stays seen as it.
local RAMP, SECONDS, STEPS = 4, 0.2, 6
Sight.CLEAR, Sight.COVER = 0.8, 0.5
-- Seen at all: this wide of the way the eye looks, or this near it.
local CONE, BESIDE = 0.4, 20
-- What is wide is in the way where the line from the eye to the body goes through it, or the eye is this near it.
local ROUND = 1.5
-- Or where it fills much of the view beside the body: a point this far before the eye (at most half way to the body) is nearer the block than this share of how
-- broad it is, never more than FILLS_MOST. Once it is see-through it stays so to SLACK of that, or it would flicker at the edge.
local AHEAD, FILLS, FILLS_MOST, SLACK = 4, 0.55, 7, 1.35

type TItem = {
	Parts: { BasePart },
	At: Vector3,
	Frame: CFrame?,
	Half: Vector3,
	-- A block: how near it may be to the point before the eye, and whether it was. Else how far it reaches toward the eye from its middle.
	Near: number,
	IsHeld: boolean,
	Fade: number,
	Faded: number,
}
export type TGroup = { Items: { TItem }, Middle: Vector3, Radius: number, Most: number, IsFaded: boolean }
local groups: { TGroup } = {}

local function groupOf(items: { TItem }, most: number): TGroup
	local middle, radius = Vector3.zero, 0
	for _, item in items do
		middle += item.At / #items
	end
	for _, item in items do
		radius = math.max(radius, (item.At - middle).Magnitude + item.Half.Magnitude)
	end
	local group = { Items = items, Middle = middle, Radius = radius, Most = most, IsFaded = false }
	table.insert(groups, group)
	return group
end

local function newItem(parts: { BasePart }, at: Vector3, faded: number): TItem
	return {
		Parts = parts,
		At = at,
		Frame = nil,
		Half = Vector3.zero,
		Near = 0,
		IsHeld = false,
		Fade = 0,
		Faded = faded,
	}
end

-- Each of `parts` for itself, `mids` where its middle rests: a bow that is near at one end alone.
function Sight.Each(parts: { BasePart }, mids: { Vector3 }): TGroup
	local items: { TItem } = {}
	for index, part in parts do
		table.insert(items, newItem({ part }, mids[index], 0))
	end
	return groupOf(items, Sight.CLEAR)
end

-- All of `parts` as one, about `at` and so thick from there (0: thin); `faded`: how far somebody else has it already.
function Sight.One(parts: { BasePart }, at: Vector3, thick: number, most: number, faded: number): TGroup
	local item = newItem(parts, at, faded)
	item.Fade, item.Near, item.Half = faded / most, thick, Vector3.one * thick
	local group = groupOf({ item }, most)
	group.IsFaded = faded > 0
	return group
end

-- Blocks that lie at `frames`, each by its own box.
function Sight.Boxes(parts: { BasePart }, frames: { CFrame }): TGroup
	local items: { TItem } = {}
	for index, part in parts do
		local item, size = newItem({ part }, frames[index].Position, 0), part.Size
		item.Frame, item.Half = frames[index]:Inverse(), size / 2 + Vector3.one * ROUND
		-- By the broadest side it can turn to the eye.
		local least = math.min(size.X, size.Y, size.Z)
		item.Near = math.min(math.sqrt(size.X * size.Y * size.Z / least) * FILLS, FILLS_MOST)
		table.insert(items, item)
	end
	return groupOf(items, Sight.COVER)
end

function Sight.Remove(group: TGroup?)
	local index = if group then table.find(groups, group) else nil
	if index then table.remove(groups, index) end
end

-- Whether the line between two points of a box's own frame goes through it, or begins in it.
local function passes(from: Vector3, to: Vector3, half: Vector3): boolean
	local way = to - from
	local enters, leaves = 0, 1
	for _, axis in { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } do
		local start, along, reach = from:Dot(axis), way:Dot(axis), half:Dot(axis)
		if math.abs(along) < 1e-4 then
			if math.abs(start) > reach then return false end
			continue
		end
		local a, b = (-reach - start) / along, (reach - start) / along
		enters, leaves = math.max(enters, math.min(a, b)), math.min(leaves, math.max(a, b))
	end
	return enters <= leaves
end

local function crosses(item: TItem, eye: Vector3, body: Vector3): boolean
	local frame = item.Frame :: CFrame
	return passes(frame * eye, frame * body, item.Half)
end

-- Whether it is so near `ahead`, the point before the eye, that it fills much of the view; that point is half way to the body or less, so it is nearer than that.
local function fills(item: TItem, ahead: Vector3): boolean
	local at, half = (item.Frame :: CFrame) * ahead, item.Half
	local off = Vector3.new(
		math.max(math.abs(at.X) - half.X + ROUND, 0),
		math.max(math.abs(at.Y) - half.Y + ROUND, 0),
		math.max(math.abs(at.Z) - half.Z + ROUND, 0)
	)
	return off.Magnitude < item.Near * if item.IsHeld then SLACK else 1
end

function Sight.Step(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	if #groups == 0 then return end
	local away = nearView.BodyAway()
	local view = camera.CFrame
	local eye, look, body = view.Position, view.LookVector, camera.Focus.Position
	local step = dt / SECONDS
	local ahead = eye + look * math.min(AHEAD, (away or 0) / 2)
	for _, group in groups do
		-- Most of them are far off, most of the time: nothing is asked of those.
		local isNear = away ~= nil and (group.Middle - eye).Magnitude < group.Radius + away + RAMP
		if not isNear and not group.IsFaded then continue end
		local isFaded = false
		for _, item in group.Items do
			local goal = 0
			if isNear and away then
				if item.Frame then
					item.IsHeld = fills(item, ahead)
					goal = if item.IsHeld or crosses(item, eye, body) then 1 else 0
				else
					local off = item.At - eye
					local distance, depth = off.Magnitude, look:Dot(off)
					if depth > CONE * distance or distance < BESIDE then
						goal = math.clamp((away - depth + item.Near) / RAMP, 0, 1)
					end
				end
			end
			item.Fade = if away then item.Fade + math.clamp(goal - item.Fade, -step, step) else 0
			local faded = math.round(item.Fade * STEPS) / STEPS * group.Most
			if item.Fade > 0 then isFaded = true end
			if faded == item.Faded then continue end
			item.Faded = faded
			for _, part in item.Parts do
				nearView.Write(part, faded)
			end
			Pour.Writes += #item.Parts
		end
		group.IsFaded = isFaded
	end
end

function Sight.Clear()
	table.clear(groups)
end

return Sight
