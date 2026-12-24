-- A story scene's light, laid over the place's: the tutorial's dusk, which the T-Rex's films were lit over, then the
-- scene's own numbers by its clock (the Spider Queen's have all of them: no dusk). All of it is put back as it was found.
local Lighting = game:GetService("Lighting")
local Dusk = require(script.Parent.Parent.Parent.Controllers.TutorialController.Dusk)
local Track = require(script.Parent.Track)

local Light = {}

-- A number this near the one written last is not written again.
local LEAST = 1e-3
-- A grade of the scene's own, over the place's.
local GRADE = "SceneGrade"

type TProperty = { Owner: any, Name: string, Track: Track.TTrack, Was: any, Number: number }
export type TLight = {
	Properties: { { On: string, Name: string, Track: Track.TTrack } },
	Laid: { TProperty },
	Undo: { () -> () }?,
	HasDusk: boolean,
	Grade: ColorCorrectionEffect?,
}

function Light.New(data: { [string]: { [string]: Track.TRaw } }, hasDusk: boolean): TLight
	local properties = {}
	for on, list in data do
		for name, raw in list do
			table.insert(properties, { On = on, Name = name, Track = Track.Read(raw) })
		end
	end
	return { Properties = properties, Laid = {}, Undo = nil, HasDusk = hasDusk, Grade = nil }
end

function Light.Begin(light: TLight)
	if light.HasDusk then light.Undo = Dusk.On() end
	for _, property in light.Properties do
		if property.On == GRADE and not light.Grade then
			local grade = Instance.new("ColorCorrectionEffect")
			grade.Name = GRADE
			grade.Parent = Lighting
			light.Grade = grade
		end
		local owner: any = if property.On == "Lighting" then Lighting else Lighting:FindFirstChild(property.On)
		if not owner then continue end
		table.insert(light.Laid, {
			Owner = owner,
			Name = property.Name,
			Track = property.Track,
			Was = owner[property.Name],
			Number = math.huge,
		})
	end
end

-- `isForced`: written whether it moved or not, for what else writes the same light this frame (his eyes catching).
function Light.Step(light: TLight, t: number, isForced: boolean)
	for _, property in light.Laid do
		local track = property.Track
		if track.N == 1 and property.Number ~= math.huge and not isForced then continue end
		if track.C == 3 then
			local color = Track.VectorAt(track, t, 1)
			local sum = color.X + color.Y * 256 + color.Z * 65536
			if not isForced and math.abs(sum - property.Number) < LEAST then continue end
			property.Number = sum
			property.Owner[property.Name] = Color3.new(color.X / 255, color.Y / 255, color.Z / 255)
		else
			local value = Track.At(track, t)
			if not isForced and math.abs(value - property.Number) < LEAST then continue end
			property.Number = value
			property.Owner[property.Name] = value
		end
	end
end

function Light.End(light: TLight)
	for i = #light.Laid, 1, -1 do
		local property = light.Laid[i]
		property.Owner[property.Name] = property.Was
	end
	table.clear(light.Laid)
	local grade = light.Grade
	light.Grade = nil
	if grade then grade:Destroy() end
	local undo = light.Undo
	light.Undo = nil
	if undo then Dusk.Off(undo) end
end

return Light
