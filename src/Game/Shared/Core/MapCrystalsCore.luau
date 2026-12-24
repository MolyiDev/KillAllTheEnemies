-- The crystals a map is built with (a map's `Crystals` folder, laid by tools/maps/crystals.luau), both sides: where each
-- stands, and how one hung from the rock comes down, which the server's blow and every client's picture time alike.
-- A slot is the number in a crystal's name: `Floor7` stands on the floor, `Hung12` on a wall, a ledge or the ceiling.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local MapCrystalsCore = {}

MapCrystalsCore.Tune = table.freeze({
	-- A hung one broken shakes this long before it lets go of the rock, then falls at GRAVITY studs a second a second,
	-- never in less than FALL_LEAST seconds.
	CRACK_SECONDS = 0.28,
	GRAVITY = 120,
	FALL_LEAST = 0.4,
	-- How far round it a burst reaches on the floor, by where it stood.
	FLOOR_RADIUS = 13,
	HUNG_RADIUS = 17,
	-- Prisms break off it at each of this many shares of its health gone, its end the last.
	STAGES = 3,
})
local Tune = MapCrystalsCore.Tune

-- The map's folder of them, under Workspace.Arena.
MapCrystalsCore.FOLDER = "Crystals"
-- A cluster at its own size (tools/maps/crystals.luau's SIZE).
MapCrystalsCore.HEIGHT = 10

export type TSpot = {
	Slot: number,
	IsHung: boolean,
	-- Where it grows out of the rock, its Y the way it grows.
	Anchor: CFrame,
	Scale: number,
	Data: TData.TEnemy,
	-- The middle of its cluster, and its body's feet: its aim stands upright about that middle whichever way it grows.
	Middle: Vector3,
	Feet: Vector3,
}

-- The crystals of `arena`, by slot.
function MapCrystalsCore.Read(arena: Instance): { [number]: TSpot }
	local spots: { [number]: TSpot } = {}
	local folder = arena:FindFirstChild(MapCrystalsCore.FOLDER)
	if not folder then return spots end

	for _, model in folder:GetChildren() do
		local kind, digits = string.match(model.Name, "^(%a+)(%d+)$")
		local slot = tonumber(digits)
		local anchor = model:FindFirstChild("Anchor")
		if not slot or not anchor or not anchor:IsA("BasePart") then continue end
		local isHung = kind == "Hung"
		local data = DataCore.Enemies.ById[if isHung then EEnemiesIds.HungCrystal else EEnemiesIds.FloorCrystal]
		if not data then continue end
		local middle = anchor.CFrame * Vector3.new(0, anchor.Size.Y / 2, 0)
		spots[slot] = {
			Slot = slot,
			IsHung = isHung,
			Anchor = anchor.CFrame,
			Scale = anchor.Size.Y / MapCrystalsCore.HEIGHT,
			Data = data,
			Middle = middle,
			Feet = middle - Vector3.yAxis * (data.CollisionSize.Y / 2),
		}
	end

	return spots
end

-- How long one takes to fall `drop` studs, once it lets go.
function MapCrystalsCore.FallSeconds(drop: number): number
	return math.max(math.sqrt(2 * math.max(drop, 0) / Tune.GRAVITY), Tune.FALL_LEAST)
end

-- How far a crystal's burst reaches.
function MapCrystalsCore.Radius(isHung: boolean): number
	return if isHung then Tune.HUNG_RADIUS else Tune.FLOOR_RADIUS
end

return MapCrystalsCore
