--!nocheck
-- The lobby's (or the AFK world's) floor and trim, checked for what players have found by eye (Maps.md section 16),
-- run in Edit by tools/lobby/audit.py. Every part is made queryable for the run (trim is not) and put back after.
--   SLIT     a gap between two floors at one level, any width under 2 studs (seen through to the planet)
--   VOID     a floor's edge with nothing under it for 400 studs, inside the map (not on its outer rim)
--   OVERHANG a flat neon line (or plate) whose footprint runs past what it lies on
--   CUT      two neon lines of one colour on one axis with a gap between them under 3 studs
--   SHORT    a neon line ending short of a crossing line of its colour (under 1.5 studs)
--   OVERRUN  a neon line running past a crossing line's far edge (a corner not square)
--   BEAM     an arrow strip floating over its floor or sunk under it
--   LIP      a floor block standing a little (0.02-0.25) over the floor beside it, which goes on at that level: its
--            bottom reaches below that floor's top (a plate lying on a lower floor, the PLAY hall's overlays, is meant)
--   FILLER   a strip of floor (1.5 or narrower) along the whole edge of a floor at its level: that floor can reach it
--   JOIN     two arrow strips end to end on one line, where one strip would do
local root = workspace:WaitForChild("Lobby")
local GROUND_TOP = 12.5 -- floors' tops are under this (the plaza 1, the halls 9.1, terraces 10.1)
local STEP = 0.25
local LINE_THICK = 0.35 -- a neon line or plate is at most this thick

local saved = {}
for _, part in root:GetDescendants() do
	if part:IsA("BasePart") and not part.CanQuery then
		saved[part] = true
		part.CanQuery = true
	end
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { root }
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
overlap.FilterDescendantsInstances = { root }

local function seen(part)
	return part.Transparency < 0.95
end

-- The first seen surface under origin within distance.
local function castDown(origin, distance)
	local from = origin
	for _ = 1, 8 do
		local hit = workspace:Raycast(from, Vector3.new(0, -(distance - (origin.Y - from.Y)), 0), rayParams)
		if not hit then return nil end
		if seen(hit.Instance) then return hit end
		from = hit.Position - Vector3.new(0, 0.002, 0)
		if origin.Y - from.Y >= distance then return nil end
	end
	return nil
end

-- A seen part (other than skip) occupying the small box at point.
local function occupied(point, skip, half)
	half = half or Vector3.new(0.005, 0.03, 0.005)
	for _, part in workspace:GetPartBoundsInBox(CFrame.new(point), half * 2, overlap) do
		if part ~= skip and seen(part) then
			-- bounds of a turned part or a mesh are loose: confirm with a ray across the point
			return part
		end
	end
	return nil
end

local function isLevel(part)
	local cf = part.CFrame
	return math.abs(cf.UpVector.Y) > 0.999 or math.abs(cf.RightVector.Y) > 0.999 or math.abs(cf.LookVector.Y) > 0.999
end

local function isSquare(part)
	-- its axes on the world's axes (turned by quarters only)
	local r, u, l = part.CFrame.RightVector, part.CFrame.UpVector, part.CFrame.LookVector
	local function onAxis(v)
		local x, y, z = math.abs(v.X), math.abs(v.Y), math.abs(v.Z)
		return math.max(x, y, z) > 0.9995
	end
	return onAxis(r) and onAxis(u) and onAxis(l)
end

local function worldBox(part)
	local cf, s = part.CFrame, part.Size
	local half = Vector3.new(
		math.abs(cf.RightVector.X) * s.X + math.abs(cf.UpVector.X) * s.Y + math.abs(cf.LookVector.X) * s.Z,
		math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z,
		math.abs(cf.RightVector.Z) * s.X + math.abs(cf.UpVector.Z) * s.Y + math.abs(cf.LookVector.Z) * s.Z
	) / 2
	return cf.Position - half, cf.Position + half
end

local report = {}
local counts = {}
local function add(kind, text)
	counts[kind] = (counts[kind] or 0) + 1
	if counts[kind] <= 60 then table.insert(report, kind .. " " .. text) end
end
local function f(v) return string.format("(%.2f, %.2f, %.2f)", v.X, v.Y, v.Z) end
local function name(part)
	return string.sub(part:GetFullName(), #"Workspace.Lobby." + 1)
end

local ok, err = pcall(function()
	local floors, lines = {}, {}
	local skippedNeon = 0
	for _, part in root:GetDescendants() do
		if not part:IsA("BasePart") or not seen(part) or part:IsA("Terrain") then continue end
		if part:FindFirstAncestor("DropBays") and not string.match(part.Name, "^Leaf") then continue end
		if not part:IsA("Part") or part.Shape ~= Enum.PartType.Block or not isSquare(part) then
			if part.Material == Enum.Material.Neon then skippedNeon += 1 end
			continue
		end
		local low, high = worldBox(part)
		if high.Y > GROUND_TOP or high.Y < -5 then continue end
		local size = high - low
		if size.Y <= LINE_THICK and part.Material == Enum.Material.Neon then
			table.insert(lines, { part = part, low = low, high = high })
		end
		if size.X >= 0.3 and size.Z >= 0.3 then
			table.insert(floors, { part = part, low = low, high = high })
		end
	end

	-- 1. Slits and voids along every floor's edges.
	local samples = 0
	local runs = {}
	for _, floor in floors do
		local part, low, high = floor.part, floor.low, floor.high
		local top = high.Y
		-- only an exposed top counts: something standing right on it everywhere is a wall's foot
		for _, side in { { 1, "x", 1 }, { 1, "x", -1 }, { 3, "z", 1 }, { 3, "z", -1 } } do
			local axis, sign = side[2], side[3]
			local edge = if axis == "x" then (if sign > 0 then high.X else low.X) else (if sign > 0 then high.Z else low.Z)
			local a0 = if axis == "x" then low.Z else low.X
			local a1 = if axis == "x" then high.Z else high.X
			local run = nil
			local t = a0 + 0.06
			while t <= a1 - 0.06 do
				samples += 1
				if samples % 3000 == 0 then task.wait() end
				local function at(out, y)
					return if axis == "x" then Vector3.new(edge + sign * out, y, t) else Vector3.new(t, y, edge + sign * out)
				end
				local kind, width = nil, 0
				local o = at(0.015, top - 0.02)
				-- hidden: a wall or a floor standing right on the edge
				local covered = occupied(at(0.015, top + 0.08), part, Vector3.new(0.005, 0.05, 0.005))
				if not covered and not occupied(o, part) then
					local below = castDown(at(0.015, top + 0.01), 0.7)
					local drop = if below then top - below.Position.Y else 0
					if below and drop > 0.02 and drop < 0.25 and floor.low.Y < below.Position.Y - 0.06 then
						-- a groove between plates comes back up within 1.5; a lip's lower floor goes on
						local back = false
						for out = 0.1, 1.5, 0.1 do
							if occupied(at(out, top - 0.02), part) then
								back = true
								break
							end
						end
						if not back then kind, width = "LIP", drop end
					end
					if not below then
						-- what is across, at this level, within 2 studs
						local across = nil
						for out = 0.05, 2.0, 0.05 do
							local other = occupied(at(out, top - 0.02), part)
							if other then
								across = out
								break
							end
						end
						local through = not castDown(at(0.015, top + 0.01), 400)
						if across and through then
							kind, width = "SLIT", across
						elseif not across and through then
							-- under a roof (a wall's foot beside it, a ceiling over it) it is inside the map
							local roof = workspace:Raycast(at(0.015, top + 0.5), Vector3.new(0, 80, 0), rayParams)
							if roof then kind, width = "VOID", 0 end
						end
					end
				end
				if kind then
					if run and run.kind == kind then
						run.t1 = t
						run.width = math.max(run.width, width)
					else
						if run then table.insert(runs, run) end
						run = { kind = kind, part = part, axis = axis, sign = sign, edge = edge, top = top, t0 = t, t1 = t, width = width }
					end
				elseif run then
					table.insert(runs, run)
					run = nil
				end
				t += STEP
			end
			if run then table.insert(runs, run) end
		end
	end
	for _, run in runs do
		local where = if run.axis == "x"
			then string.format("x %.2f, z %.2f..%.2f", run.edge, run.t0, run.t1)
			else string.format("z %.2f, x %.2f..%.2f", run.edge, run.t0, run.t1)
		local what = if run.kind == "SLIT" then "gap" elseif run.kind == "LIP" then "raised" else "edge"
		add(run.kind, string.format("%s at y %.2f, %s side, %s, up to %.2f %s: %s", what, run.top, (run.sign > 0 and "+" or "-") .. run.axis, where, run.width, run.kind == "LIP" and "over the floor beside it" or "wide", name(run.part)))
	end

	-- 2. Thin neon pieces (lines, plates, rings: meshes and turned parts too) lying past what holds them, found with
	-- rays on the piece's own shape: where a ray from above meets the piece, something must hold its underside there.
	local only = RaycastParams.new()
	only.FilterType = Enum.RaycastFilterType.Include
	local checked = 0
	for _, part in root:GetDescendants() do
		if not part:IsA("BasePart") or not seen(part) or part.Material ~= Enum.Material.Neon then continue end
		-- The black market's silk and crystals hang and grow in the air: threads and prisms, not lines laid on a floor.
		if part:FindFirstAncestor("BlackMarket") then continue end
		if part:FindFirstAncestor("DropBays") then continue end
		local low, high = worldBox(part)
		if high.Y > GROUND_TOP or high.Y - low.Y > 0.6 then continue end
		checked += 1
		only.FilterDescendantsInstances = { part }
		local bare, total = {}, 0
		local x = low.X + 0.04
		while x <= high.X - 0.04 do
			local z = low.Z + 0.04
			while z <= high.Z - 0.04 do
				local top = workspace:Raycast(Vector3.new(x, high.Y + 0.05, z), Vector3.new(0, -(high.Y - low.Y) - 0.1, 0), only)
				if top then
					total += 1
					-- its underside here: a ray up from under the box meets it
					local under = workspace:Raycast(Vector3.new(x, low.Y - 0.05, z), Vector3.new(0, high.Y - low.Y + 0.1, 0), only)
					local bottom = if under then under.Position.Y else low.Y
					local held = castDown(Vector3.new(x, bottom + 0.004, z), 0.05)
					if not held and not occupied(Vector3.new(x, bottom + 0.01, z), part, Vector3.new(0.005, 0.005, 0.005)) then
						table.insert(bare, Vector3.new(x, 0, z))
					end
				end
				z += 0.12
			end
			x += 0.12
			if total % 400 == 0 then task.wait() end
		end
		if #bare > 0 then
			local bl, bh = Vector3.one * 1e9, -Vector3.one * 1e9
			for _, p in bare do bl = bl:Min(p) bh = bh:Max(p) end
			add("OVERHANG", string.format("%s %s..%s: %d of %d points bare, x %.2f..%.2f z %.2f..%.2f", name(part), f(low), f(high), #bare, total, bl.X, bh.X, bl.Z, bh.Z))
		end
	end
	task.wait()

	-- 3. Lines of one colour: cuts, short ends and overruns.
	local function long(line)
		local s = line.high - line.low
		return if s.X >= s.Z then "x" else "z"
	end
	local function same(a, b)
		local ca, cb = a.part.Color, b.part.Color
		return math.abs(ca.R - cb.R) + math.abs(ca.G - cb.G) + math.abs(ca.B - cb.B) < 0.08 and math.abs(a.high.Y - b.high.Y) < 0.2
	end
	for i, a in lines do
		local axisA = long(a)
		local other = if axisA == "x" then "Z" else "X"
		local along = if axisA == "x" then "X" else "Z"
		for j, b in lines do
			if i == j or not same(a, b) then continue end
			local axisB = long(b)
			if axisA == axisB and i < j then
				-- one axis: lateral overlap, then the gap between them along it
				local lateral = math.min(a.high[other], b.high[other]) - math.max(a.low[other], b.low[other])
				local width = math.min(a.high[other] - a.low[other], b.high[other] - b.low[other])
				if lateral > width * 0.6 then
					local gap = math.max(b.low[along] - a.high[along], a.low[along] - b.high[along])
					if gap > 0.02 and gap < 3 then
						add("CUT", string.format("%.2f between %s %s and %s %s", gap, name(a.part), f((a.low + a.high) / 2), name(b.part), f((b.low + b.high) / 2)))
					end
				end
			elseif axisA ~= axisB then
				-- b crosses a's axis: does a end on it?
				local acrossLow, acrossHigh = a.low[other], a.high[other]
				-- b must reach a's band: across it, or ending on its edge (an L corner, a line meeting another end-on)
				if b.low[other] > acrossHigh + 0.02 or b.high[other] < acrossLow - 0.02 then continue end
				local bLow, bHigh = b.low[along], b.high[along]
				for _, endAt in { { a.high[along], 1 }, { a.low[along], -1 } } do
					local e, dir = endAt[1], endAt[2]
					local near, far = if dir > 0 then bLow else bHigh, if dir > 0 then bHigh else bLow
					local short = (near - e) * dir
					local over = (e - far) * dir
					-- a's body must lie on the other side (a reaches toward b)
					local body = if dir > 0 then a.low[along] else a.high[along]
					if (body - near) * dir > 0 then continue end
					if short > 0.02 and short < 1.5 then
						add("SHORT", string.format("%.2f short of %s: %s %s", short, name(b.part), name(a.part), f((a.low + a.high) / 2)))
					elseif over > 0.03 and over < 1.0 then
						add("OVERRUN", string.format("%.2f past %s: %s %s", over, name(b.part), name(a.part), f((a.low + a.high) / 2)))
					end
				end
			end
		end
		if i % 50 == 0 then task.wait() end
	end

	-- 3b. Fillers: a narrow strip along a whole edge of another floor at its level.
	for _, a in floors do
		if a.part.Material == Enum.Material.Neon or a.part:FindFirstAncestor("DropBays") then continue end
		for _, b in floors do
			if a == b or b.part.Material == Enum.Material.Neon or b.part:FindFirstAncestor("DropBays") then continue end
			if math.abs(a.high.Y - b.high.Y) > 0.15 then continue end
			for _, axis in { "X", "Z" } do
				local other = if axis == "X" then "Z" else "X"
				local narrow = a.high[axis] - a.low[axis]
				local touching = math.abs(a.low[axis] - b.high[axis]) < 0.02 or math.abs(b.low[axis] - a.high[axis]) < 0.02
				local sameEdge = math.abs(a.low[other] - b.low[other]) < 0.06 and math.abs(a.high[other] - b.high[other]) < 0.06
				if touching and sameEdge and narrow <= 1.5 and narrow < b.high[axis] - b.low[axis] then
					add("FILLER", string.format("%s %s..%s (%.2f wide) along %s %s..%s", name(a.part), f(a.low), f(a.high), narrow, name(b.part), f(b.low), f(b.high)))
				end
			end
		end
	end
	task.wait()

	-- 4. Arrow strips on their floors.
	for _, beam in root:GetDescendants() do
		if not beam:IsA("Beam") or not beam.Enabled or not beam.Parent or beam.Parent.Name ~= "Arrows" then continue end
		local p0, p1 = beam.Attachment0.WorldPosition, beam.Attachment1.WorldPosition
		if p0.Y > GROUND_TOP then continue end
		local worstUp, worstDown, upAt, downAt = 0, 0, nil, nil
		local length = (p1 - p0).Magnitude
		local side = (p1 - p0):Cross(Vector3.yAxis).Unit
		-- inside its ends by 0.1 (a strip ends on its floor's edge), across its width where it is (a strip can narrow)
		for d = 0.1, length - 0.1, 0.5 do
			local half = (beam.Width0 + (beam.Width1 - beam.Width0) * d / length) / 2
			for _, s in { -half + 0.2, 0, half - 0.2 } do
				local point = p0 + (p1 - p0).Unit * d + side * s
				local hit = castDown(point + Vector3.new(0, 4, 0), 30)
				if hit then
					local gap = point.Y - hit.Position.Y
					if gap > worstUp then worstUp, upAt = gap, point end
					if -gap > worstDown then worstDown, downAt = -gap, point end
				end
			end
		end
		if worstUp > 0.15 then add("BEAM", string.format("floats %.2f over its floor at %s: %s", worstUp, f(upAt), name(beam))) end
		if worstDown > 0.01 then add("BEAM", string.format("sunk %.2f under a floor at %s: %s", worstDown, f(downAt), name(beam))) end
	end
	-- 4b. Strips end to end.
	local strips = {}
	for _, beam in root:GetDescendants() do
		if beam:IsA("Beam") and beam.Enabled and beam.Parent and beam.Parent.Name == "Arrows" then table.insert(strips, beam) end
	end
	for i, a in strips do
		for j, b in strips do
			if i >= j then continue end
			local a0, a1, b0, b1 = a.Attachment0.WorldPosition, a.Attachment1.WorldPosition, b.Attachment0.WorldPosition, b.Attachment1.WorldPosition
			local da, db = (a1 - a0).Unit, (b1 - b0).Unit
			if da:Dot(db) < 0.999 then continue end
			local meet = math.min((a1 - b0).Magnitude, (b1 - a0).Magnitude)
			local line = ((b0 - a0) - da * (b0 - a0):Dot(da)).Magnitude
			if meet < 2 and line < 0.2 then
				add("JOIN", string.format("%s %s..%s and %s %s..%s", name(a), f(a0), f(a1), name(b), f(b0), f(b1)))
			end
		end
	end

	table.insert(report, 1, string.format("%d floors, %d neon lines (and %d neon meshes or turned parts, held only), %d thin neon pieces checked for holding, %d edge samples", #floors, #lines, skippedNeon, checked, samples))
end)

for part in saved do
	part.CanQuery = false
end
if not ok then return "ERROR " .. tostring(err) end
local totals = {}
for kind, n in counts do table.insert(totals, kind .. " " .. n) end
table.sort(totals)
return table.concat(totals, ", ") .. "\n" .. table.concat(report, "\n")
