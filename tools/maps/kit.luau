-- What every map's dressing is built with (tools/maps/dress): colours that come out right in the game, studded parts, few
-- boxes out of many cells, and stairs a crowd walks. Maps.md section 18 is the method.
--
-- INK's colours are named by what they look like IN THE GAME: its grading pulls a plain sand to neon yellow, so each
-- source was solved for against a render under the game's Lighting. A new one comes from tools/maps/colours.py, never
-- from a colour picker.
local roblox = require("@lune/roblox")

local Instance, Vector3, CFrame, Color3, Enum =
	roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3, roblox.Enum
local V = Vector3.new

local kit = {}

local INK = {}
kit.INK = INK
for name, hex in
	{
		Sand = "a8a594",
		Scrub = "7c8458",
		Grass = "698455",
		Dirt = "705a4b",
		DirtDeep = "553b31",
		Cap = "a09a8c",
		Terracotta = "ab7b65",
		Rust = "9a6a57",
		Maroon = "744a41",
		Stone = "a0988a",
		StoneDark = "857a6e",
		Bone = "dcdccf",
		WoodDark = "5b4235",
		Wood = "8e6f55",
		Leaf = "456d42",
		Rock = "817e87",
		RockLight = "84858c",
		Yellow = "d9bf71",
		Foam = "e4ecee",
		Sea = "4fa3b0",
		Bed1 = "b9b49a",
		Bed2 = "7fb0a6",
		Bed3 = "3f8c96",
		-- The cave's (dress/SpiderCave), seen under its own light (MapLightCore), not the sun's.
		CaveFloor = "557288",
		CavePlate = "61829a",
		CaveShelf = "6e90a6",
		CaveMoss = "4c8429",
		CaveDeep = "3f5a6b",
		CaveStair = "6e90a6",
		CaveWall = "4c6f82",
	}
do
	INK[name] = Color3.fromHex(hex)
end

export type TLook = { Solid: boolean?, Clear: number?, Flat: boolean?, Shade: boolean?, Class: string?, Material: any? }

function kit.Part(parent: any, name: string, size: any, frame: any, ink: string, look: TLook?): any
	local made = Instance.new(if look and look.Class then look.Class else "Part")
	made.Name = name
	made.Anchored = true
	made.Size = size
	made.CFrame = frame
	made.Color = INK[ink]
	made.Material = if look and look.Material then look.Material else Enum.Material.Plastic
	if not (look and look.Flat) then made.MaterialVariant = "Studs" end
	made.Transparency = if look and look.Clear then look.Clear else 0
	local isSolid = look ~= nil and look.Solid == true
	made.CanCollide = isSolid
	made.CanQuery = isSolid
	made.CanTouch = false
	-- Small trim costs a shadow caster for nothing.
	made.CastShadow = if look and look.Shade ~= nil then look.Shade else isSolid
	made.TopSurface = Enum.SurfaceType.Smooth
	made.BottomSurface = Enum.SurfaceType.Smooth
	made.Parent = parent
	return made
end

function kit.Group(parent: any, name: string): any
	local made = Instance.new("Model")
	made.Name = name
	made.Parent = parent
	return made
end

-- Cells of one value as few boxes (a greedy sweep). `cells[x][z]` is a key or nil; `lay` gets each box's cell range.
function kit.Sweep(
	cells: any,
	lowX: number,
	highX: number,
	lowZ: number,
	highZ: number,
	lay: (any, number, number, number, number) -> ()
)
	local done = {}
	local function at(x: number, z: number): any
		if done[x * 4096 + z] then return nil end
		local row = cells[x]
		return if row then row[z] else nil
	end
	for z = lowZ, highZ do
		for x = lowX, highX do
			local key = at(x, z)
			if key == nil then continue end
			local toX, toZ = x, z
			while toX < highX and at(toX + 1, z) == key do
				toX += 1
			end
			while toZ < highZ do
				local isRow = true
				for cx = x, toX do
					if at(cx, toZ + 1) ~= key then
						isRow = false
						break
					end
				end
				if not isRow then break end
				toZ += 1
			end
			for cx = x, toX do
				for cz = z, toZ do
					done[cx * 4096 + cz] = true
				end
			end
			lay(key, x, toX, z, toZ)
		end
	end
end

-- How deep a tread is: one cell of the bake.
local TREAD = 2

-- A straight stair from a deck's edge at `head` down along Z (`down` 1 or -1) to `floor`, between two ODD X and from an
-- odd `head`: a tread is one cell deep, so every sample falls mid-tread; a riser is under half of what an enemy steps
-- (ArenaCore.MAX_STEP); it is solid to the ground, as a hollow under it is a floor to the bake; its walls' faces are on
-- odd studs too. 30 wide is no neck to a horde. `isAlongX`: down along X instead, between two odd Z. `inks`: the treads'
-- colour and the walls'.
function kit.Stairs(
	parent: any,
	floor: number,
	x0: number,
	x1: number,
	head: number,
	down: number,
	deck: number,
	isAlongX: boolean?,
	inks: { string }?
)
	local stone = if inks then inks[1] else "Stone"
	local dark = if inks then inks[2] else "StoneDark"
	local function lay(name: string, across: number, y: number, along: number, size: any, ink: string, look: TLook?)
		kit.Part(
			parent,
			name,
			if isAlongX then V(size.Z, size.Y, size.X) else size,
			if isAlongX then CFrame.new(along, y, across) else CFrame.new(across, y, along),
			ink,
			look
		)
	end
	local count = math.ceil((deck - floor) / 1.22)
	local rise = (deck - floor) / count
	for index = 1, count - 1 do
		local top = deck - rise * index
		local z = head + down * (index - 0.5) * TREAD
		-- Solid down to the ground: the hollow under a stair is one more floor to the bake, one nobody can walk to.
		lay(
			"Tread",
			(x0 + x1) / 2,
			(top + floor - 1) / 2,
			z,
			V(x1 - x0, top - floor + 1, TREAD),
			stone,
			{ Solid = true, Shade = false }
		)
	end
	-- The walls beside it, in steps of two treads, over what an enemy climbs from the tread two up.
	-- Four wide, so its outer face is on an odd stud too: pressed along a face on an even one, a body stands in a cell
	-- whose middle is in the wall, the bake has no floor there, and the horde walks to where it last had one.
	for _, x in { x0 - 2, x1 + 2 } do
		for index = 1, count - 1, 2 do
			local top = deck - rise * index + 4.5
			local z = head + down * index * TREAD
			lay("Wall", x, (top + floor - 2) / 2, z, V(4, top - floor + 2, TREAD * 2), dark, { Solid = true })
		end
		-- Flush on the end of the wall's last step, which is two treads long.
		local last = if count % 2 == 0 then count - 1 else count - 2
		local foot = head + down * (last * TREAD + TREAD + 2)
		lay("Post", x, floor + 3, foot, V(4, 7, 4), dark, { Solid = true })
		lay("Cap", x, floor + 7, foot, V(5, 1, 5), stone)
	end
end

return kit
