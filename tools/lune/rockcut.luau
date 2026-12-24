-- The holes cut anywhere in a rock-roofed map (Client/Utils/rockCut), swept over a real one:
--   lune run tools/lune/rockcut.luau "$PWD" <built map.rbxm> [spots]
-- At each random spot under rock, for each kind's square: no rock is left in the shaft, none is missing round it, and shut again everything is as
-- it was, with overlapping cuts opened and shut in any order. Prints how often a cut was refused, and what a cut costs in parts.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local V = roblox.Vector3.new

local map
for _, root in roblox.deserializeModel(fs.readFile(process.args[2])) do
	if root:FindFirstChild("Ceiling") then map = root end
end
local dm = roblox.Instance.new("DataModel")
local Workspace = dm:GetService("Workspace")
map.Parent = Workspace

-- Lune has no Part.Position nor LocalTransparencyModifier: hidden parts are the ones the module says it cut.
local source = fs.readFile(`{process.args[1]}/src/Game/Client/Utils/rockCut.luau`)
source = source:gsub("%.XVector", ".RightVector"):gsub("%.YVector", ".UpVector"):gsub("%.ZVector", ".LookVector")
source = source
	:gsub("part%.Position", "part.CFrame.Position")
	:gsub("part%.LocalTransparencyModifier = (%d)", "Hidden[part] = %1 == 1")
source = source:gsub("piece%.LocalTransparencyModifier = 0", "")
local Hidden = {}
local environment =
	{ game = dm, Vector3 = roblox.Vector3, CFrame = roblox.CFrame, Instance = roblox.Instance, Hidden = Hidden }
local rockCut = luau.load(source, { environment = environment })()

type TBox = { Low: any, High: any, Part: any }
local function boxOf(part: any): TBox
	local frame, size = part.CFrame, part.Size
	local right, up, look = frame.RightVector, frame.UpVector, frame.LookVector
	local half = V(
		math.abs(right.X) * size.X + math.abs(up.X) * size.Y + math.abs(look.X) * size.Z,
		math.abs(right.Y) * size.X + math.abs(up.Y) * size.Y + math.abs(look.Y) * size.Z,
		math.abs(right.Z) * size.X + math.abs(up.Z) * size.Y + math.abs(look.Z) * size.Z
	) / 2
	return { Low = frame.Position - half, High = frame.Position + half, Part = part }
end
local function boxesOf(folder: any): { TBox }
	local list = {}
	for _, part in folder:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then table.insert(list, boxOf(part)) end
	end
	return list
end
local roof, floor = boxesOf(map.Ceiling), {}
for _, name in { "Island", "Bores" } do
	table.move(boxesOf(map[name]), 1, 1e5, #floor + 1, floor)
end

-- `over`: rock hanging lower than this is left whole on purpose.
local function isIn(list: { TBox }, x: number, y: number, z: number, skipHidden: boolean, over: number?): boolean
	for _, box in list do
		local isBig = box.High.X - box.Low.X > 8 or box.High.Z - box.Low.Z > 8
		if skipHidden and Hidden[box.Part] or over and box.Low.Y < over and isBig then continue end
		local low, high = box.Low, box.High
		if low.X < x and high.X > x and low.Y < y and high.Y > y and low.Z < z and high.Z > z then return true end
	end
	return false
end
local function laid(): { TBox }
	local folder = Workspace:FindFirstChild("RockCuts")
	return if folder then boxesOf(folder) else {}
end
-- The walls that shut the gaps up to higher rock lie beside their own square, so in that of a hole cut over it (which only this does:
-- the game shuts the one under it).
local function strips(): { TBox }
	local list = {}
	for _, box in laid() do
		if box.Part.Name ~= "CutWall" then table.insert(list, box) end
	end
	return list
end

local random = Random and Random.new(7) or nil
math.randomseed(7)
local function between(a: number, b: number): number
	return if random then random:NextNumber(a, b) else a + (b - a) * math.random()
end

local faults, parts, most, planned, refused, none, seconds = 0, 0, 0, 0, 0, 0, 0
local walled = 0
local function fault(text: string)
	faults += 1
	if faults <= 12 then print("FAULT", text) end
end
-- The lowest visible rock over (x, z), or the highest floor.
local function faceAt(list: { TBox }, x: number, z: number, isRoof: boolean): number?
	local best = nil
	for _, box in list do
		if box.Low.X < x and box.High.X > x and box.Low.Z < z and box.High.Z > z then
			local y = if isRoof then box.Low.Y else box.High.Y
			if not isRoof and y > 25 then continue end
			if not best or (isRoof and y < best) or (not isRoof and y > best) then best = y end
		end
	end
	return best
end

local KINDS = {
	{ "Socket", 6, 5, true },
	{ "Mega roof", 15, 18, true },
	{ "Mega floor", 15, 18, false },
	{ "Root", 9, 9.6, false },
}
local count = tonumber(process.args[3]) or 150
for _, kind in KINDS do
	local name, half, deep, isRoof = kind[1], kind[2], kind[3], kind[4]
	local list = if isRoof then roof else floor
	local folders = if isRoof then { map.Ceiling } else { map.Island, map.Bores }
	faults, parts, most, planned, refused, none, seconds = 0, 0, 0, 0, 0, 0, 0
	local open = {}
	for _ = 1, count do
		local x, z = between(-90, 110), between(-120, 90)
		if not isRoof then
			x, z = math.round(x / 2) * 2, math.round(z / 2) * 2
		end
		local face = faceAt(list, x, z, isRoof)
		if not face then
			none += 1
			continue
		end
		local from = os.clock()
		local cut = rockCut.Plan(folders, V(x, face, z), half, deep + 1, isRoof)
		if not cut then
			refused += 1
			continue
		end
		while not rockCut.Prepare(cut, 3) do
		end
		rockCut.Open(cut)
		seconds += os.clock() - from
		planned += 1
		parts += #cut.Rock
		most = math.max(most, #cut.Rock)
		local pieces = strips()
		if #cut.Walls > 0 then
			walled += 1
		end
		for _ = 1, 40 do
			local px, pz = x + between(-half, half) * 0.995, z + between(-half, half) * 0.995
			local py = if isRoof then face + between(0.1, deep) else face - between(0.1, deep)
			-- A slab left whole on purpose may already lie in strips, cut by the hole before.
			local over = if isRoof then face - 9 else nil
			if isIn(list, px, py, pz, true, over) or isIn(pieces, px, py, pz, false, over) then
				fault(`{name} at {x}, {z}: rock left in the shaft at {px}, {py}, {pz}`)
				break
			end
		end
		for _ = 1, 40 do
			local px, pz = x + between(-half - 6, half + 6), z + between(-half - 6, half + 6)
			local isOut = true
			for _, other in open do
				if math.abs(px - other.X) < other.Half and math.abs(pz - other.Z) < other.Half then isOut = false end
			end
			if not isOut or (math.abs(px - x) < half and math.abs(pz - z) < half) then continue end
			local py = if isRoof then face + between(0, deep) else face - between(0, deep)
			local was, is =
				isIn(list, px, py, pz, false), isIn(list, px, py, pz, true) or isIn(pieces, px, py, pz, false)
			if was and not is then fault(`{name} at {x}, {z}: rock missing beside it at {px}, {py}, {pz}`) end
		end
		table.insert(open, cut)
		if #open > 3 then rockCut.Shut(table.remove(open, math.random(1, #open)) :: any) end
	end
	for _, cut in open do
		rockCut.Shut(cut)
	end
	local left = #laid()
	for _, isHidden in Hidden do
		if isHidden then fault("a part left hidden") end
	end
	if left > 0 then fault(`{left} strips left`) end
	print(
		string.format(
			"%-10s %d cut (%d refused, %d with no rock), %.1f boxes each, %d at most, %.2f ms, %d faults",
			name,
			planned,
			refused,
			none,
			parts / math.max(planned, 1),
			most,
			seconds / math.max(planned, 1) * 1000,
			faults
		)
	)
end
