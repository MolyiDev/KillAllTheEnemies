-- What the map lies on (the dig's sea and the bed of it) out of the picture while a scene's lens is under the ground: a
-- hole deep enough for the lens to go down goes through both.
local Workspace = game:GetService("Workspace")
local Types = require(script.Parent.Types)

local Under = {}

-- Window: the second it goes, and the second it is back.
export type TUnder = { Window: { number }?, Sheets: { BasePart }, IsOut: boolean }

-- The map's scenery stands outside the arena once it is placed (arenaMap).
local function seaOf(): Instance?
	local arena = Workspace:FindFirstChild("Arena")
	local backdrop = Workspace:FindFirstChild("Backdrop") or (if arena then arena:FindFirstChild("Backdrop") else nil)
	return if backdrop then backdrop:FindFirstChild("Sea") else nil
end

function Under.New(data: Types.TScene): TUnder
	return { Window = data.Under, Sheets = {}, IsOut = false }
end

local function set(under: TUnder, isOut: boolean)
	if under.IsOut == isOut then return end
	under.IsOut = isOut
	for _, sheet in under.Sheets do
		sheet.LocalTransparencyModifier = if isOut then 1 else 0
	end
end

function Under.Begin(under: TUnder)
	local sea = if under.Window then seaOf() else nil
	if not sea then return end
	for _, sheet in sea:GetDescendants() do
		if sheet:IsA("BasePart") then table.insert(under.Sheets, sheet) end
	end
end

function Under.Step(under: TUnder, t: number)
	local window = under.Window
	if not window then return end
	set(under, t >= window[1] and t < window[2])
end

function Under.End(under: TUnder)
	set(under, false)
	table.clear(under.Sheets)
end

return Under
