-- The mission's drill's colours and which model it is, for what draws it (megaDrillShow, megaDrillRing).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local gemDrillPieces = require(script.Parent.gemDrillPieces)
local megaDrillTune = require(ReplicatedStorage.Shared.Utils.megaDrillTune)

local megaDrillLook = {}

megaDrillLook.Palette = table.freeze({
	Fuel = Color3.fromRGB(255, 176, 48),
	FuelPale = Color3.fromRGB(255, 224, 138),
	-- Its waves and its pillar: solid light, deeper than the fuel or it burns to lemon.
	Blast = Color3.fromRGB(255, 132, 24),
	Down = Color3.fromRGB(255, 56, 56),
	Repair = Color3.fromRGB(96, 240, 146),
	-- A cell not lit and a lamp off: their appearance's Color over grey or amber glass (build_mega.luau's OFF).
	Off = Color3.fromRGB(66, 43, 33),
})

megaDrillLook.MODEL = table.freeze({
	Folder = "Missions",
	Name = "MegaDrill",
	Scale = megaDrillTune.SCALE,
	Cells = megaDrillTune.CELLS,
	CellFirst = Vector3.new(0, 4.055, 2.8),
	CellStep = 0.25,
	CellOff = megaDrillLook.Palette.Off,
	LightRange = 60,
}) :: gemDrillPieces.TSpec

return table.freeze(megaDrillLook)
