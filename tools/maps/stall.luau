-- The trader robot's stall on a map (PlanMonetization.md section 8), for its dressing (tools/maps/dress): where its pieces
-- stand is <Map>.stall.json, written back from Studio by tools/maps/stall.py after the user moves them, and each piece's
-- built model has its foot at the origin, facing -Z.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local kit = require("./kit")

local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame
local V = Vector3.new
local part, group = kit.Part, kit.Group

local STALL_ORDER = {
	"TraderRobot",
	"Counter",
	"CardStand",
	"AbilityStand",
	"Shredder",
	"MythicChest",
	"ChestHole",
	"SellRing",
	"PotionTable",
}
local STALL_MODELS: { [string]: { Path: string, Model: string } } = {
	TraderRobot = { Path = "Assets/models/TraderRobot/trader_robot.rbxm", Model = "TraderRobot" },
	Counter = { Path = "Assets/models/TraderRobot/Stands/stands.rbxm", Model = "Counter" },
	CardStand = { Path = "Assets/models/TraderRobot/Stands/stands.rbxm", Model = "Stand" },
	AbilityStand = { Path = "Assets/models/TraderRobot/Stands/stands.rbxm", Model = "Stand" },
	Shredder = { Path = "Assets/models/TraderRobot/Shredder/shredder.rbxm", Model = "Shredder" },
	PotionTable = { Path = "Assets/models/TraderRobot/PotionTable/table.rbxm", Model = "PotionTable" },
	MythicChest = { Path = "Assets/models/Events/MythicChest/mythic_chest.rbxm", Model = "MythicChest" },
}
-- A piece with no model yet, or none ever (the hole's and the sell ring's marks), is a half-clear box this size.
local STALL_STAND_INS = {
	TraderRobot = V(7, 12, 5),
	Counter = V(23.3, 3.46, 4.3),
	CardStand = V(14.3, 3.46, 4.3),
	AbilityStand = V(14.3, 3.46, 4.3),
	Shredder = V(4.7, 4.2, 5.1),
	MythicChest = V(6, 5, 5),
	ChestHole = V(16, 0.2, 16),
	SellRing = V(9.6, 0.2, 9.6),
}

local stall = {}

export type TLayout = { pieces: { [string]: { at: { number }, yaw: number } } }

-- The chest's hole: this many ground cells across (4: the chest's wings are 15.4 studs across as it comes up). What is
-- seen in it is the hole's own model (Assets/models/TraderRobot/ChestHole, StallController's Pieces), shown while a
-- client hides the Lid. With an even count its middle is between two cells (ChestHole's pivot on an odd x and z of 3
-- past a multiple of 4).
local HOLE_CELLS = 4
stall.HOLE_CELLS = HOLE_CELLS

function stall.Read(name: string): TLayout
	return serde.decode("json", fs.readFile(`tools/maps/dress/{name}.stall.json`))
end

-- The trader robot's chest comes up out of a shaft (PlanMonetization.md section 8): no ground in its cells, and a Lid of
-- the floor's own look over it, never taken away (the bake and the server see plain floor: a client hides it while the
-- chest is out and shows the hole's model in the shaft). Its first cell each way, for cells whose middles are 1 past a
-- multiple of 4.
function stall.HoleCell(layout: TLayout): (number, number)
	local at = layout.pieces.ChestHole.at
	return math.round((at[1] - 1 - (HOLE_CELLS - 1) * 2) / 4), math.round((at[3] - 1 - (HOLE_CELLS - 1) * 2) / 4)
end

-- The Lid over the hole whose first cell is (lowX, lowZ), its top at `top`.
function stall.Lid(parent: any, lowX: number, lowZ: number, top: number, ink: string)
	local wide = HOLE_CELLS * 4
	part(
		group(parent, "StallHole"),
		"Lid",
		V(wide, 0.6, wide),
		CFrame.new(lowX * 4 + 1 + (HOLE_CELLS - 1) * 2, top - 0.3, lowZ * 4 + 1 + (HOLE_CELLS - 1) * 2),
		ink,
		{ Solid = true, Shade = false }
	)
end

-- The pieces in the map's Stall folder, which arenaMap takes out before the bake and StallService sets up at a rest.
-- Nothing in it is solid, so the build's bake never sees it either.
function stall.Lay(map: any, layout: TLayout)
	local folder = Instance.new("Folder")
	folder.Name = "Stall"
	folder.Parent = map
	for _, name in STALL_ORDER do
		local place = layout.pieces[name]
		if not place then continue end
		local frame = CFrame.new(place.at[1], place.at[2], place.at[3]) * CFrame.Angles(0, math.rad(place.yaw), 0)
		local file = STALL_MODELS[name]
		local piece
		if file and fs.isFile(file.Path) then
			-- A file holds the model, or a folder of several (the stands').
			local root = roblox.deserializeModel(fs.readFile(file.Path))[1]
			piece = if root.Name == file.Model then root else root:FindFirstChild(file.Model)
			assert(piece and piece:IsA("Model"), `{file.Path} holds no model {file.Model}`)
			piece.Name = name
			-- A built model stands about the origin at its foot: carried whole to its place.
			for _, made in piece:GetDescendants() do
				if not made:IsA("BasePart") then continue end
				made.CFrame = frame * made.CFrame
				made.Anchored = true
				made.CanCollide = false
				made.CanQuery = false
				made.CanTouch = false
			end
		else
			local size = STALL_STAND_INS[name]
			piece = Instance.new("Model")
			piece.Name = name
			part(piece, "StandIn", size, frame * CFrame.new(0, size.Y / 2, 0), "Yellow", { Flat = true, Clear = 0.5 })
		end
		piece.WorldPivotData = frame
		piece.Parent = folder
	end
end

return stall
