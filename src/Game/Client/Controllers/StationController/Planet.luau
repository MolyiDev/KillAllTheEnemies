-- The planet under the station in the tutorial's fall: the lobby's own (ReplicatedStorage.Models.Planet,
-- Assets/models/Lobby/Planet) and the crystals' light running out over it (Models.PlanetSpread, Assets/models/Station/
-- spread: one shell a step, each holding every step before it, so one is shown at a time and they never stack). Its
-- frame is the model's: +Y toward the station, the dig right under it.
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Impacts = require(script.Parent.Impacts)

local Planet = {}

-- The ground's radius, and how far over it a meteor's burst is drawn.
Planet.RADIUS = 984
local OVER = 8

export type TImpact = { At: Vector3, Out: Vector3, When: number }
export type TPlanet = {
	Model: Model,
	Frame: CFrame,
	Shells: { BasePart },
	Shown: number,
	-- When every picture of it was fetched (the globe's, the clouds', each shell's), nil until then: the station's
	-- opening waits on it.
	LoadedAt: number?,
}

local function still(part: BasePart)
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
end

-- The planet at `frame`, its light not yet run out and its model not yet in the world (its Model is parented by the
-- caller); nil when the place has no copy of it.
function Planet.New(frame: CFrame): TPlanet?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local source = if models then models:FindFirstChild("Planet") else nil
	local spread = if models then models:FindFirstChild("PlanetSpread") else nil
	if not source or not spread then return nil end

	local model = source:Clone() :: Model
	for _, part in model:GetChildren() do
		if not part:IsA("BasePart") then continue end
		still(part)
		part.CFrame = frame
	end
	local shells = table.create(Impacts.Steps)
	for step = 1, Impacts.Steps do
		local shell = spread:FindFirstChild(tostring(step)):Clone() :: BasePart
		still(shell)
		shell.CFrame = frame
		shell.Transparency = 1
		shell.Parent = model
		shells[step] = shell
	end
	local made: TPlanet = { Model = model, Frame = frame, Shells = shells, Shown = 0, LoadedAt = nil }
	-- Every picture fetched before the hatch opens on it (the shells are in the model): the globe's map streamed in
	-- in stripes on screen, and a shell not yet fetched comes in blank.
	task.spawn(function()
		ContentProvider:PreloadAsync({ model })
		made.LoadedAt = os.clock()
	end)
	return made
end

-- Every shell drawn (true) or only the one the light has run out to. Textures stream in at the size they are drawn and
-- only once drawn, and a shell at Transparency 1 is not: each step came in as a blur of its picture's smallest copy
-- (PreloadAsync only fetches the file). The scene draws it whole under its opening black, filling the lens.
function Planet.Warm(planet: TPlanet, isOn: boolean)
	for step, shell in planet.Shells do
		shell.Transparency = if isOn or step == planet.Shown then 0 else 1
	end
end

-- The camera (frame, field of view) it warms under: low over the dig, the ground filling the view, as the fall sees it.
function Planet.WarmView(planet: TPlanet): (CFrame, number)
	local frame = planet.Frame
	local eye = frame:PointToWorldSpace(Vector3.new(0, Planet.RADIUS + 260, 160))
	return CFrame.lookAt(eye, frame:PointToWorldSpace(Vector3.new(0, Planet.RADIUS, -200))), 70
end

-- How far the light has run out over it, 0 to 1.
function Planet.Spread(planet: TPlanet, share: number)
	local shells = planet.Shells
	local step = math.clamp(math.floor(share * #shells + 0.5), 0, #shells)
	if step == planet.Shown then return end
	if planet.Shown > 0 then shells[planet.Shown].Transparency = 1 end
	if step > 0 then shells[step].Transparency = 0 end
	planet.Shown = step
end

-- Where the meteors come down on it (world space) and at what share of the spread; the dig's, long down, is first.
function Planet.Impacts(planet: TPlanet): { TImpact }
	local list = {}
	for i, row in Impacts do
		if type(i) ~= "number" then continue end
		local out = planet.Frame:VectorToWorldSpace(row[1])
		local when: number = row[2] :: any
		list[i] = { At = planet.Frame.Position + out * (Planet.RADIUS + OVER), Out = out, When = when }
	end
	return list
end

function Planet.Destroy(planet: TPlanet)
	planet.Model:Destroy()
end

return Planet
