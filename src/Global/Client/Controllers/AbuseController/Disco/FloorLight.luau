-- What the disco's ball throws on the floor (Assets/effects/disco): the square of light each lamp's beam lands as, and
-- two sheets of the mirrors' light turning against each other as the ball's halves do.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local floorWarning = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.floorWarning)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local FloorLight = {}

local MIRRORS = "rbxassetid://127457092900204"
local POOL = "rbxassetid://135702971076420"

local Tune = table.freeze({
	-- How far out the lamps' beams land, near and far in turn so the pools never lie on one ring, and how far each swings
	-- round its own lamp's way.
	REACH = 30,
	REACHES = table.freeze({ 1, 0.72, 0.45 }),
	SWAY = 0.5,
	-- Half a pool's width and half each sheet's; how clear they are fully lit, written in this many steps.
	POOL_HALF = 3.75,
	POOL_CLEAR = 0.2,
	SHEET_HALVES = table.freeze({ 32, 25 }),
	SHEET_CLEAR = 0.35,
	SHEET_SPIN = 0.28,
	STEPS = 20,
	LIFT = 0.08,
	-- A pool's floor is looked for from this far over the player's to this far under it.
	ABOVE = 7,
	BELOW = 11,
	-- Past 1, as the ground warnings are tinted, so it is light and not paint.
	BRIGHT = 1.5,
})

type TSpot = {
	-- Where its beam ends, on the floor part.
	Foot: Attachment,
	Pool: floorWarning.TPiece,
	-- The way its lamp looks from the belt (radians) and how far out it lands.
	Angle: number,
	Reach: number,
	-- The floor under it as last looked for, nil for none flat enough.
	FloorY: number?,
}

export type TFloorLight = {
	Spots: { TSpot },
	Sheets: { floorWarning.TPiece },
	-- The spot whose floor was looked for last: one a frame.
	Looked: number,
}

local castParams = RaycastParams.new()
castParams.FilterType = Enum.RaycastFilterType.Include
local castWorld: Instance? = nil

-- The first of the place's own floors and walls along `direction`, as sightCast answers.
function FloorLight.Cast(origin: Vector3, direction: Vector3): (RaycastResult?, number)
	local world = Workspace:FindFirstChild("Arena") or Workspace:FindFirstChild("Lobby")
	if world ~= castWorld then
		castWorld = world
		castParams.FilterDescendantsInstances = if world then { world } else {}
	end

	return sightCast(origin, direction, castParams)
end

local function newPiece(image: string, name: string, half: number, parent: Instance): floorWarning.TPiece
	local piece = floorWarning.NewPiece(image, name)
	floorWarning.MapTexture(piece.Texture, half, half, -half, half, -half, half)
	floorWarning.ShowPiece(piece, true, parent)
	return piece
end

-- The light of lamps looking `angles` from the belt, in `parent`; their beams end on `floor`, which lies level where
-- FloorLight.Lay is told.
function FloorLight.Build(angles: { number }, floor: BasePart, parent: Instance): TFloorLight
	local spots = table.create(#angles)
	for index, angle in angles do
		local foot = Instance.new("Attachment")
		foot.Parent = floor
		spots[index] = {
			Foot = foot,
			Pool = newPiece(POOL, "Pool", Tune.POOL_HALF, parent),
			Angle = angle,
			Reach = Tune.REACH * Tune.REACHES[(index - 1) % #Tune.REACHES + 1],
			FloorY = nil,
		}
	end

	local sheets = table.create(#Tune.SHEET_HALVES)
	for index, half in Tune.SHEET_HALVES do
		sheets[index] = newPiece(MIRRORS, "Mirrors", half, parent)
	end

	return { Spots = spots, Sheets = sheets, Looked = 0 }
end

local function bright(color: Color3): Color3
	return Color3.new(color.R * Tune.BRIGHT, color.G * Tune.BRIGHT, color.B * Tune.BRIGHT)
end

-- A beat's colours: each spot's and each sheet's.
function FloorLight.Paint(light: TFloorLight, spots: { Color3 }, sheets: { Color3 })
	for index, spot in light.Spots do
		floorWarning.PaintPiece(spot.Pool, bright(spots[index]), spot.Pool.Transparency)
	end
	for index, sheet in light.Sheets do
		floorWarning.PaintPiece(sheet, bright(sheets[index]), sheet.Transparency)
	end
end

-- How clear a piece is that is `clear` at its brightest, lit `share` of that.
local function clearOf(clear: number, share: number): number
	return math.round((1 - (1 - clear) * share) * Tune.STEPS) / Tune.STEPS
end

-- The light round `ground`, `elapsed` into the disco with the belt turned `belt`: `shown` as the ball comes and goes,
-- `pulse` what is left of the last beat.
function FloorLight.Lay(
	light: TFloorLight,
	ground: Vector3,
	elapsed: number,
	belt: number,
	shown: number,
	pulse: number
)
	light.Looked = light.Looked % #light.Spots + 1
	local half = Tune.POOL_HALF
	local poolClear = clearOf(Tune.POOL_CLEAR, shown * (0.55 + 0.45 * pulse))
	for index, spot in light.Spots do
		local angle = spot.Angle + belt + Tune.SWAY * math.sin(elapsed * 1.3 + index * 2.1)
		local reach = spot.Reach * (0.85 + 0.15 * math.sin(elapsed * 1.7 + index))
		local out = Vector3.new(math.sin(angle), 0, math.cos(angle)) * reach
		if index == light.Looked then
			local above = ground + out + Vector3.yAxis * Tune.ABOVE
			local hit = FloorLight.Cast(above, Vector3.yAxis * -(Tune.ABOVE + Tune.BELOW))
			spot.FloorY = if hit and hit.Normal.Y > 0.95 then hit.Position.Y else nil
		end

		local pool, floorY = spot.Pool, spot.FloorY
		local foot = if floorY then out + Vector3.yAxis * (floorY - ground.Y) else out
		spot.Foot.Position = foot
		floorWarning.PaintPiece(pool, pool.Color, if floorY then poolClear else 1)
		if not floorY then continue end
		-- Each a hair over the last: two in one plane flicker.
		local frame = CFrame.new(ground + foot) * CFrame.Angles(0, angle, 0)
		floorWarning.PlacePiece(pool, frame, -half, half, -half, half, Tune.LIFT + index * 0.004)
	end

	local sheetClear = clearOf(Tune.SHEET_CLEAR, shown * (0.7 + 0.3 * pulse))
	for index, sheet in light.Sheets do
		local sheetHalf = Tune.SHEET_HALVES[index]
		local turn = elapsed * Tune.SHEET_SPIN * (if index == 1 then 1 else -1)
		local frame = CFrame.new(ground) * CFrame.Angles(0, turn, 0)
		floorWarning.PlacePiece(sheet, frame, -sheetHalf, sheetHalf, -sheetHalf, sheetHalf, Tune.LIFT - index * 0.02)
		floorWarning.PaintPiece(sheet, sheet.Color, sheetClear)
	end
end

return FloorLight
