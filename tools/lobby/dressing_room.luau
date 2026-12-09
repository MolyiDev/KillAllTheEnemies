-- A show room's parts (tools/lobby/dressing_room.py's JSON) into the model Rojo maps to ReplicatedStorage.Models.<name>
-- (DressingRoom by default, Armoury), with the rooms' effects kit (Assets/effects/dressingroom) as its `Fx` folder:
--   lune run tools/lobby/dressing_room.luau <room.json> <out.rbxm> [kit.rbxmx] [name] [--local <assets dir>]
-- `--local` points every content id with a file of its number in the dir at that file, for ror (research/LobbyAssets:
-- the plaza's meshes and textures are private to it).
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Instance, Vector3, CFrame, Color3, Enum =
	roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3, roblox.Enum
local NumberSequence, NumberSequenceKeypoint = roblox.NumberSequence, roblox.NumberSequenceKeypoint
local ColorSequence, ColorSequenceKeypoint = roblox.ColorSequence, roblox.ColorSequenceKeypoint

local SKIP = { n = true, c = true, p = true, cf = true, s = true, ms = true, Font = true }
local ENUMS = {
	Material = "Material",
	Shape = "PartType",
	Face = "NormalId",
}
local COLORS = { Color = true, Color3 = true }

local args = {}
local assets: string? = nil
local index = 1
while index <= #process.args do
	local arg = process.args[index]
	if arg == "--local" then
		assets = process.args[index + 1]
		index += 2
	else
		table.insert(args, arg)
		index += 1
	end
end

local entries = serde.decode("json", fs.readFile(args[1]))

local function localize(value: any): any
	if type(value) ~= "string" or not assets then return value end
	local id = string.match(value, "^rbxassetid://(%d+)$") or string.match(value, "asset/%?id=(%d+)$")
	if id and fs.isFile(`{assets}/{id}`) then return `file://{assets}/{id}` end
	return value
end

local room = Instance.new("Model")
room.Name = args[4] or "DressingRoom"
local made = {}
-- References are set once every instance is made: a Beam's attachments come after it.
local refs = {}

for at, entry in entries do
	local ok, instance = pcall(Instance.new, entry.c)
	if not ok then error(`cannot make a {entry.c} ({entry.n})`) end
	instance.Name = entry.n
	made[at] = instance

	local any = instance :: any
	if entry.ms then any.InitialSize = Vector3.new(entry.ms[1], entry.ms[2], entry.ms[3]) end
	if entry.s then any.Size = Vector3.new(entry.s[1], entry.s[2], entry.s[3]) end
	if entry.cf then any.CFrame = CFrame.new(table.unpack(entry.cf)) end
	for key, value in entry do
		if SKIP[key] then continue end
		if type(value) == "table" and value.ref then
			table.insert(refs, { Instance = instance, Key = key, Name = value.ref })
			continue
		end
		local isSet = pcall(function()
			if type(value) == "table" and value.seq then
				local points = {}
				for _, point in value.seq do
					table.insert(points, NumberSequenceKeypoint.new(point[1], point[2]))
				end
				any[key] = NumberSequence.new(points)
			elseif type(value) == "table" and value.cseq then
				local points = {}
				for _, point in value.cseq do
					local c = point[2]
					table.insert(points, ColorSequenceKeypoint.new(point[1], Color3.new(c[1], c[2], c[3])))
				end
				any[key] = ColorSequence.new(points)
			elseif COLORS[key] then
				any[key] = Color3.new(value[1], value[2], value[3])
			elseif ENUMS[key] then
				any[key] = (Enum :: any)[ENUMS[key]][value]
			elseif type(value) == "table" and #value == 3 then
				any[key] = Vector3.new(value[1], value[2], value[3])
			elseif type(value) ~= "table" then
				any[key] = localize(value)
			end
		end)
		-- The dump reads one list off every instance, so a lifted piece carries keys its class lacks: only the room's
		-- own entries must set every key.
		if not isSet and entry.c ~= "MeshPart" and entry.c ~= "SurfaceAppearance" and entry.c ~= "SurfaceLight" then
			print(`not set: {entry.n}.{key}`)
		end
	end

	instance.Parent = if entry.p == 0 then room else made[entry.p]
end

for _, ref in refs do
	local found = ref.Instance.Parent:FindFirstChild(ref.Name)
	assert(found, `no {ref.Name} beside {ref.Instance.Name}`)
	local target: any = ref.Instance
	target[ref.Key] = found
end

local origin = room:FindFirstChild("Origin")
assert(origin, "no Origin")
room.PrimaryPart = origin

local kit = args[3]
if kit then
	-- The kit's file holds Effects > DressingRoomFx.
	local root = roblox.deserializeModel(fs.readFile(kit))[1]
	local folder = if root then root:FindFirstChildOfClass("Folder") else nil
	assert(folder, "the kit file holds no kit")
	folder.Name = "Fx"
	if assets then
		for _, item in folder:GetDescendants() do
			if item:IsA("ParticleEmitter") or item:IsA("Beam") then (item :: any).Texture = localize(item.Texture) end
		end
	end
	folder.Parent = room
end

fs.writeFile(args[2], roblox.serializeModel({ room }))
print(`{#entries} instances{if kit then " and the kit" else ""} -> {args[2]}`)
