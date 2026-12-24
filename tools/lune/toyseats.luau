-- The Collector Aura's seats (GlobalClient/Utils/toyParade/Seats) over everything a body can wear: every head x torso x legs x
-- accessory, bare and under every cosmetic hat, wings, tail and shoulders, each piece's boxes read from its own export. Run from
-- the repo root after changing Seats, a pocket toy's size or a worn piece's shape:
--   lune run tools/lune/toyseats.luau "$PWD"              the checks and how many ride
--   lune run tools/lune/toyseats.luau "$PWD" BravoHelmet BravoVest ...   those pieces' seats, one by one
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Vector3, CFrame = (roblox :: any).Vector3, (roblox :: any).CFrame

local ROOT = process.args[1]
local source = fs.readFile(`{ROOT}/src/Global/Client/Utils/toyParade/Seats.luau`)
local Seats = luau.load(luau.compile(source), {
	debugName = "Seats",
	environment = setmetatable({
		Vector3 = Vector3,
		CFrame = CFrame,
		script = { Parent = {} },
		require = function()
			return luau.load(fs.readFile(`{ROOT}/src/Global/Client/Utils/toyParade/Shapes.luau`), {
				environment = setmetatable({ Vector3 = Vector3 }, { __index = getfenv() }),
			})()
		end,
	}, { __index = getfenv() }),
})()

local EQUIPMENT = `{ROOT}/Assets/models/Equipment`
local SPOTS = {
	WaistCenterAttachment = Vector3.new(0, -1, 0),
	NeckAttachment = Vector3.new(0, 1, 0),
	HatAttachment = Vector3.new(0, 2.1, 0),
	LeftShoulderAttachment = Vector3.new(-1.5, 1, 0),
	RightShoulderAttachment = Vector3.new(1.5, 1, 0),
	LeftFootAttachment = Vector3.new(-0.5, -3, 0),
	RightFootAttachment = Vector3.new(0.5, -3, 0),
}
local function boxesOf(name: string)
	local path = `{EQUIPMENT}/blocky/export/{name}/{name}.json`
	if not fs.isFile(path) then path = `{EQUIPMENT}/{name}/export/{name}/{name}.json` end
	local boxes = {}
	for mesh, spec in serde.decode("json", fs.readFile(path)).meshes do
		local off, size = spec.attachment_from_middle, spec.size
		local middle = SPOTS[spec.attachment] - Vector3.new(off[1], off[2], off[3])
		Seats.AddBoxes(boxes, mesh, CFrame.new(middle), Vector3.new(size[1], size[2], size[3]), 1)
	end
	return boxes
end

local sizes = {}
local TOYS = { "TRex", "Zombie", "HotPotato", "Potion", "Idol", "Skull" }
local toys = serde.decode("json", fs.readFile(`{ROOT}/Assets/effects/index_aura/toys/manifest.json`))
for _, name in TOYS do
	local size = toys["Pocket" .. name].size
	sizes[name] = Vector3.new(size[1], size[2], size[3])
end

-- Every piece by its slot, read from its data file.
local slots = { Head = { "" }, Torso = { "" }, Legs = { "" }, Accessory = { "" } }
for _, file in fs.readDir(`{ROOT}/src/Global/Data/Equipment`) do
	local text = fs.readFile(`{ROOT}/src/Global/Data/Equipment/{file}`)
	table.insert(slots[string.match(text, 'Slot = "(%w+)"')], string.match(text, 'ModelName = "(%w+)"'))
end
local cosmetics = {}
for _, file in fs.readDir(`{ROOT}/src/Global/Data/Cosmetics`) do
	local text = fs.readFile(`{ROOT}/src/Global/Data/Cosmetics/{file}`)
	local model = string.match(text, 'ModelName = "(%w+)"')
	if model then cosmetics[model] = string.match(text, 'Place = "(%w+)"') end
end

local cache = {}
local function seated(names: { string })
	local all = {}
	for _, name in names do
		if name == "" then continue end
		cache[name] = cache[name] or boxesOf(name)
		table.move(cache[name], 1, #cache[name], #all + 1, all)
	end
	return Seats.Of(all, sizes, false), all
end

-- The toy's middle and the half of the box round it on `seat`, off the torso.
local function drawn(name: string, seat)
	local size = sizes[name]
	local at = seat.At * CFrame.new(0, if seat.IsHung then -size.Y / 2 else size.Y / 2, 0)
	return CFrame.new(0, if seat.IsOnHead then 1.5 else 0, 0) * at, size
end
-- Points through a toy's box, a little inside it.
local function points(name: string, seat)
	local at, size = drawn(name, seat)
	-- As Seats takes him (REX_SOLID).
	if name == "TRex" then
		size *= Vector3.new(0.85, 1, 0.88)
	end
	local list = {}
	for x = -2, 2 do
		for y = -2, 2 do
			for z = -4, 4 do
				table.insert(
					list,
					(at * CFrame.new(size.X / 2 * x / 2 * 0.86, size.Y / 2 * y / 2 * 0.86, size.Z / 2 * z / 4 * 0.94)).Position
				)
			end
		end
	end
	return list
end
local BODY = {
	{ -1, 1, -1, 1, -0.5, 0.5 },
	{ -0.6, 0.6, 0.9, 2.1, -0.6, 0.6 },
	{ -2, -1, -1, 1, -0.5, 0.5 },
	{ 1, 2, -1, 1, -0.5, 0.5 },
	{ -1, 1, -3, -1, -0.5, 0.5 },
	{ -2, 2, 0, 0.98, -2.6, -0.5 },
	{ 0.3, 1.6, -0.1, 1.4, -6, -0.6 },
	{ 0.62, 4, 1.05, 6, -6, 2 },
}

if #process.args > 1 then
	local names = table.move(process.args, 2, #process.args, 1, {})
	local seats = seated(names)
	for _, name in TOYS do
		local seat = seats[name]
		if not seat then
			print(name, "waits in the T-Rex")
			continue
		end
		local at = drawn(name, seat)
		print(
			string.format(
				"%-10s %s%s  %5.2f %5.2f %5.2f",
				name,
				if seat.IsOnHead then "Head " else "Torso",
				if seat.IsHung then " hung" elseif seat.IsBack then " back" else " on  ",
				at.X,
				at.Y,
				at.Z
			)
		)
	end
	return
end

local failures, sets, riders = 0, 0, {}
local short, rexOff = {}, {}
local function try(names: { string })
	sets += 1
	local seats, all = seated(names)
	local count = 0
	local label = table.concat(names, "+")
	local clouds = {}
	for _, name in TOYS do
		local seat = seats[name]
		if not seat then continue end
		count += 1
		clouds[name] = points(name, seat)
		for _, point in clouds[name] do
			local inside = nil
			for _, b in BODY do
				if
					point.X > b[1] + 0.05
					and point.X < b[2] - 0.05
					and point.Y > b[3] + 0.05
					and point.Y < b[4] - 0.05
					and point.Z > b[5] + 0.05
					and point.Z < b[6] - 0.05
				then
					inside = "the body"
				end
			end
			for _, b in all do
				local low, high = b.Low, b.High
				if
					point.X > low.X + 0.05
					and point.X < high.X - 0.05
					and point.Y > low.Y + 0.05
					and point.Y < high.Y - 0.05
					and point.Z > low.Z + 0.05
					and point.Z < high.Z - 0.05
				then
					inside = "a worn piece"
				end
			end
			if inside then
				failures += 1
				if failures < 15 then print(`FAIL {label}: {name} in {inside} at {point}`) end
				break
			end
		end
	end
	for a, cloud in clouds do
		for b in clouds do
			if a == b then continue end
			local at, size = drawn(b, seats[b])
			if b == "TRex" then
				size *= Vector3.new(0.85, 1, 0.88)
			end
			for _, point in cloud do
				local rel = at:PointToObjectSpace(point)
				if
					math.abs(rel.X) < size.X / 2 * 0.95
					and math.abs(rel.Y) < size.Y / 2 * 0.95
					and math.abs(rel.Z) < size.Z / 2 * 0.95
				then
					failures += 1
					if failures < 15 then print(`FAIL {label}: {a} in {b}`) end
					break
				end
			end
		end
	end
	riders[count] = (riders[count] or 0) + 1
	if count < 6 then
		for _, name in names do
			if name ~= "" then short[name] = (short[name] or 0) + 1 end
		end
	end
	local rex = seats.TRex
	if not rex then
		failures += 1
		if failures < 15 then print(`FAIL {label}: the T-Rex has no seat`) end
	elseif rex.IsOnHead or rex.IsBack then
		for _, name in names do
			if name ~= "" then rexOff[name] = (rexOff[name] or 0) + 1 end
		end
		rexOff[""] = (rexOff[""] or 0) + 1
	end
	return count
end

local function sorted(list): string
	local out = {}
	for name, count in list do
		if name ~= "" then table.insert(out, `{name} {count}`) end
	end
	table.sort(out, function(a, b)
		return tonumber(string.match(a, "%d+$")) > tonumber(string.match(b, "%d+$"))
	end)
	return table.concat(out, ", ")
end
local function report(title: string)
	local parts = {}
	for count = 6, 0, -1 do
		if riders[count] then table.insert(parts, `{count} ride in {riders[count]}`) end
	end
	print(`{title}: {sets} sets, {table.concat(parts, ", ")}; T-Rex off the shoulder in {rexOff[""] or 0}`)
	if next(short) then print(`  fewer than six with: {sorted(short)}`) end
	if rexOff[""] then print(`  T-Rex off the shoulder with: {sorted(rexOff)}`) end
	sets, riders, short, rexOff = 0, {}, {}, {}
end

for _, head in slots.Head do
	for _, torso in slots.Torso do
		for _, legs in slots.Legs do
			for _, accessory in slots.Accessory do
				try({ head, torso, legs, accessory })
			end
		end
	end
end
report("equipment")
-- A cosmetic in its place over every set that leaves the place bare (a hat for the head's piece; an extra beside all).
for model, where in cosmetics do
	for _, head in if where == "Head" then { "" } else slots.Head do
		for _, torso in if where == "Torso" then { "" } else slots.Torso do
			for _, legs in slots.Legs do
				for _, accessory in slots.Accessory do
					try({ model, head, torso, legs, accessory })
				end
			end
		end
	end
	report(`under {model}`)
end
local SETS = {
	Bravo = { "BravoHelmet", "BravoVest", "BravoBoots" },
	Tyrant = { "RexSkull", "FossilPlate", "RexLegs" },
	Brood = { "QueensFangs", "SpiderLegs", "SilkBoots" },
}
for name, set in SETS do
	for _, accessory in slots.Accessory do
		local count = try({ set[1], set[2], set[3], accessory })
		print(`{name} + {if accessory == "" then "nothing" else accessory}: {count} ride`)
	end
end
print(if failures == 0 then "every check passed" else `{failures} failed`)
if failures > 0 then process.exit(1) end
