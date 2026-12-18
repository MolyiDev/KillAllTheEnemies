-- Two drawn faces on one plane flicker (z-fighting), whatever their colours: with studs, one colour shows it too.
-- Find lists them over a whole map, turned parts and all; Settle draws one face of each pair in until none is left.
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local BIN = 16
-- Faces nearer than this fight at the distances a map is seen from; an overlap under AREA is not seen.
local NEAR = 0.025
local AREA = 0.12
-- How far in a face is drawn: more each round, or three on one plane meet again on the next.
local STEP = 0.05

type TBox = { Part: any, At: any, Axes: { any }, Half: { number } }
type TFight = {
	A: TBox,
	B: TBox,
	Axis: number,
	Sense: number,
	OtherAxis: number,
	OtherSense: number,
	At: any,
	Area: number,
}

local zfight = {}

local function boxOf(part: any): TBox
	local frame, half = part.CFrame, part.Size / 2
	return {
		Part = part,
		At = frame.Position,
		Axes = { frame.RightVector, frame.UpVector, frame.LookVector },
		Half = { half.X, half.Y, half.Z },
	}
end

local function isDrawn(part: any): boolean
	return part:IsA("BasePart") and not part:IsA("MeshPart") and part.Transparency < 1 and part.Size.X < 1500
end

local function isInside(box: TBox, point: any): boolean
	local away = point - box.At
	for axis = 1, 3 do
		if math.abs(away:Dot(box.Axes[axis])) > box.Half[axis] - 0.001 then return false end
	end
	return true
end

-- The polygon `points` (2D) cut to |x| <= w, |y| <= h.
local function cut(points: { { number } }, w: number, h: number): { { number } }
	for side = 1, 4 do
		local index = if side <= 2 then 1 else 2
		local sense = if side % 2 == 1 then 1 else -1
		local limit = if index == 1 then w else h
		local out = {}
		for i, a in points do
			local b = points[i % #points + 1]
			local da, db = limit - a[index] * sense, limit - b[index] * sense
			if da >= 0 then table.insert(out, a) end
			if (da > 0 and db < 0) or (da < 0 and db > 0) then
				local t = da / (da - db)
				table.insert(out, { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t })
			end
		end
		points = out
		if #points < 3 then return {} end
	end
	return points
end

function zfight.Find(root: any): { TFight }
	local boxes: { TBox } = {}
	local bins: { [string]: { number } } = {}
	local low, high = {}, {}
	for _, part in root:GetDescendants() do
		if not isDrawn(part) then continue end
		local box = boxOf(part)
		table.insert(boxes, box)
		local reach = Vector3.new(0, 0, 0)
		for axis = 1, 3 do
			local way = box.Axes[axis] * box.Half[axis]
			reach += Vector3.new(math.abs(way.X), math.abs(way.Y), math.abs(way.Z))
		end
		low[#boxes], high[#boxes] = box.At - reach, box.At + reach
		for x = math.floor((box.At.X - reach.X) / BIN), math.floor((box.At.X + reach.X) / BIN) do
			for z = math.floor((box.At.Z - reach.Z) / BIN), math.floor((box.At.Z + reach.Z) / BIN) do
				local key = `{x},{z}`
				bins[key] = bins[key] or {}
				table.insert(bins[key], #boxes)
			end
		end
	end

	local function isHidden(point: any, a: TBox, b: TBox): boolean
		for _, index in bins[`{math.floor(point.X / BIN)},{math.floor(point.Z / BIN)}`] or {} do
			local box = boxes[index]
			if box ~= a and box ~= b and box.Part.Transparency == 0 and isInside(box, point) then return true end
		end
		return false
	end

	local fights, seen = {}, {}
	for _, list in bins do
		for i, first in list do
			for j = i + 1, #list do
				local second = list[j]
				local key = first * 65536 + second
				if seen[key] then continue end
				seen[key] = true
				local gapLow, gapHigh = low[first] - high[second], low[second] - high[first]
				if math.max(gapLow.X, gapLow.Y, gapLow.Z, gapHigh.X, gapHigh.Y, gapHigh.Z) > NEAR then continue end
				local a, b = boxes[first], boxes[second]
				for axis = 1, 3 do
					for other = 1, 3 do
						local dot = a.Axes[axis]:Dot(b.Axes[other])
						if math.abs(dot) < 0.99995 then continue end
						for sense = -1, 1, 2 do
							local normal = a.Axes[axis] * sense
							local face = a.At + normal * a.Half[axis]
							local otherSense = if dot > 0 then sense else -sense
							local otherFace = b.At + b.Axes[other] * otherSense * b.Half[other]
							if math.abs((otherFace - face):Dot(normal)) > NEAR then continue end
							local u, v = axis % 3 + 1, (axis + 1) % 3 + 1
							local p, q = other % 3 + 1, (other + 1) % 3 + 1
							local points = {}
							for _, corner in { { 1, 1 }, { 1, -1 }, { -1, -1 }, { -1, 1 } } do
								local at = otherFace
									+ b.Axes[p] * corner[1] * b.Half[p]
									+ b.Axes[q] * corner[2] * b.Half[q]
									- face
								table.insert(points, { at:Dot(a.Axes[u]), at:Dot(a.Axes[v]) })
							end
							points = cut(points, a.Half[u], a.Half[v])
							if #points < 3 then continue end
							local area, middleX, middleY = 0, 0, 0
							for index, point in points do
								local after = points[index % #points + 1]
								area += point[1] * after[2] - after[1] * point[2]
								middleX += point[1] / #points
								middleY += point[2] / #points
							end
							area = math.abs(area) / 2
							if area < AREA then continue end
							-- Seen if any of it is: its middle, and near each corner.
							local isSeen, where = false, nil
							local tries = { { middleX, middleY } }
							for _, point in points do
								table.insert(
									tries,
									{ point[1] * 0.85 + middleX * 0.15, point[2] * 0.85 + middleY * 0.15 }
								)
							end
							for _, try in tries do
								where = face + a.Axes[u] * try[1] + a.Axes[v] * try[2]
								if not isHidden(where + normal * 0.06, a, b) then
									isSeen = true
									break
								end
							end
							if not isSeen then continue end
							table.insert(fights, {
								A = a,
								B = b,
								Axis = axis,
								Sense = sense,
								OtherAxis = other,
								OtherSense = otherSense,
								At = where,
								Area = area,
							})
						end
					end
				end
			end
		end
	end

	return fights
end

-- A face of `box` drawn in by `far`.
local function drawIn(box: TBox, axis: number, sense: number, far: number)
	local part = box.Part
	local size = part.Size
	local cutBy = Vector3.new(if axis == 1 then far else 0, if axis == 2 then far else 0, if axis == 3 then far else 0)
	if size.X - cutBy.X < 0.05 or size.Y - cutBy.Y < 0.05 or size.Z - cutBy.Z < 0.05 then return end
	part.Size = size - cutBy
	part.CFrame = part.CFrame - box.Axes[axis] * sense * far / 2
end

-- How many pairs were settled, and how many are left. `isKept`: what is never cut (the ground).
function zfight.Settle(root: any, isKept: (any) -> boolean): (number, number)
	local settled = 0
	for round = 1, 8 do
		local fights = zfight.Find(root)
		if #fights == 0 then return settled, 0 end
		local touched = {}
		for _, fight in fights do
			if touched[fight.A.Part] or touched[fight.B.Part] then continue end
			local a, b = fight.A, fight.B
			local volumeA = a.Half[1] * a.Half[2] * a.Half[3]
			local volumeB = b.Half[1] * b.Half[2] * b.Half[3]
			local isFirst = if isKept(a.Part) ~= isKept(b.Part) then isKept(b.Part) else volumeA <= volumeB
			local far = STEP + round * 0.013
			if isFirst then
				drawIn(a, fight.Axis, fight.Sense, far)
				touched[a.Part] = true
			else
				drawIn(b, fight.OtherAxis, fight.OtherSense, far)
				touched[b.Part] = true
			end
			settled += 1
		end
	end

	return settled, #zfight.Find(root)
end

return zfight
