-- The planet under the station in the tutorial's fall: the lobby's own (ReplicatedStorage.Models.Planet,
-- Assets/models/Lobby/Planet) and the crystals' light running out over it (Models.PlanetSpread, Assets/models/Station/
-- spread: one shell a step, each holding every step before it, so one is shown at a time and they never stack). Its
-- frame is the model's: +Y toward the station, the dig right under it.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Impacts = require(script.Parent.Impacts)
-- Through PlayerScripts, the copy that runs.
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)

local Planet = {}

-- The ground's radius, and how far over it a meteor's burst is drawn.
Planet.RADIUS = 984
local OVER = 8
-- The dig, out of its middle in its own frame: on the desert island, where the first meteor and the pod come down, the
-- Cannon fires and the lobby's missions stand (Assets/models/Lobby/Planet/isle.py: change both).
Planet.DIG = Vector3.new(72, 981, 0).Unit
-- The island on it is the map from above, its pit (the map's middle) the dig: a stud of the map in radians of the ground
-- (planet.py's DIG_FROM_ABOVE: a cell is 27.1 studs of the map and a pixel, 6.04 studs, of the planet).
local MAP_SCALE = 6.04 / 27.1 / Planet.RADIUS
local LEVEL = CFrame.Angles(0, 0, math.asin(Planet.DIG.X))
-- Where the engine draws less far (GraphicsQualityController.DrawnStuds), the planet's nearest ground is brought inside
-- this share of it, toward the eye and as much smaller (Fit), in steps of FIT_STEP: the same picture, drawn.
local FIT = 0.96
local FIT_STEP = 0.01
-- Unseen before the lens (Ghost): this see-through, this share of its size, this far ahead with its top to the lens.
local GHOST = table.freeze({
	CLEAR = 0.995,
	SHARE = 1 / 984,
	AT = CFrame.new(0, 0, -3.2) * CFrame.Angles(math.pi / 2, 0, 0),
	-- How many shells stream in at a time (WarmUnder): all eighteen before the lens at once would tint the shot.
	SHELLS = 3,
})

export type TImpact = { At: Vector3, Out: Vector3, When: number }
export type TPlanet = {
	Model: Model,
	Frame: CFrame,
	Shells: { BasePart },
	Shown: number,
	-- Every part of it (each stands at Frame), its size as made, where they are all drawn (Drawn, and once a part for
	-- BulkMoveTo; nil while it is a ghost), and the share of its distance and size it is drawn at (Fit).
	Parts: { BasePart },
	Sizes: { Vector3 },
	Frames: { CFrame },
	Drawn: CFrame?,
	Fit: number,
	-- While it is drawn as a ghost (Ghost): each part's see-through before it, and the ones with a picture. Nil otherwise.
	Clear: { number }?,
	Ghosts: { BasePart },
	-- When every picture of it was fetched (the globe's, the clouds', each shell's), nil until then: the station's
	-- opening waits on it.
	LoadedAt: number?,
	-- The lot of shells being streamed in under another shot (WarmUnder; 0 before the first), and since when (os.clock).
	Lot: number,
	LotAt: number,
}

local function still(part: BasePart)
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
end

-- How the planet is turned for the ground at `position` (the map's) to be at its top (+Y).
function Planet.Topped(position: Vector3): CFrame
	local out = (Planet.DIG + Vector3.new(-position.Z, 0, position.X) * MAP_SCALE).Unit
	local axis = out:Cross(Planet.DIG)
	if axis.Magnitude < 1e-6 then return LEVEL end
	return LEVEL * CFrame.fromAxisAngle(axis.Unit, math.asin(math.min(axis.Magnitude, 1)))
end

-- The planet at `frame`, its light not yet run out and its model not yet in the world (its Model is parented by the
-- caller); nil when the place has no copy of it. With `isOver`, the light has run out over all of it for good: its last
-- shell alone, shown.
function Planet.New(frame: CFrame, isOver: boolean?): TPlanet?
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
	local shells = {}
	for step = if isOver then Impacts.Steps else 1, Impacts.Steps do
		local shell = spread:FindFirstChild(tostring(step)):Clone() :: BasePart
		still(shell)
		shell.CFrame = frame
		shell.Transparency = if isOver then 0 else 1
		shell.Parent = model
		table.insert(shells, shell)
	end
	local parts: { BasePart }, sizes: { Vector3 } = {}, {}
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		table.insert(parts, part)
		table.insert(sizes, part.Size)
	end
	local made: TPlanet = {
		Model = model,
		Frame = frame,
		Shells = shells,
		Shown = if isOver then 1 else 0,
		Parts = parts,
		Sizes = sizes,
		Frames = table.create(#parts, frame),
		Drawn = frame,
		Fit = 1,
		Clear = nil,
		Ghosts = {},
		LoadedAt = nil,
		Lot = 0,
		LotAt = 0,
	}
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

local function place(planet: TPlanet, at: CFrame)
	if at == planet.Drawn then return end
	planet.Drawn = at
	for index in planet.Parts do
		planet.Frames[index] = at
	end
	Workspace:BulkMoveTo(planet.Parts, planet.Frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Drawn before the lens at `view` too small and faint to be seen, for its pictures to stream in at full size under
-- another shot (Warm's reason: what is not drawn never does); nil puts it back as it was made, at its Frame.
function Planet.Ghost(planet: TPlanet, view: CFrame?)
	local clear, ghosts = planet.Clear, planet.Ghosts
	if not view then
		if not clear then return end
		planet.Clear = nil
		planet.Fit = 1
		table.clear(ghosts)
		for index, part in planet.Parts do
			part.Transparency = clear[index]
			part.Size = planet.Sizes[index]
		end
		place(planet, planet.Frame)
		return
	end

	if not clear then
		clear = table.create(#planet.Parts)
		for index, part in planet.Parts do
			clear[index] = part.Transparency
			-- Its rims have no picture to stream in.
			local hasPicture = part.Transparency < 1 and part:FindFirstChildOfClass("SurfaceAppearance") ~= nil
			part.Transparency = if hasPicture then GHOST.CLEAR else 1
			if not hasPicture then continue end
			part.Size = planet.Sizes[index] * GHOST.SHARE
			table.insert(ghosts, part)
		end
		planet.Clear = clear
		planet.Drawn = nil
	end
	local frame = view * GHOST.AT
	for _, part in ghosts do
		part.CFrame = frame
	end
end

-- Out of the world, as it was made: whatever it was streamed in under is over.
function Planet.EndWarm(planet: TPlanet)
	Planet.Ghost(planet, nil)
	Planet.Warm(planet, false)
	planet.Model.Parent = nil
end

-- Its pictures streamed in at full size under another shot seen from `view`, in `parent`: once their files are here, a
-- few shells at a time (GHOST.SHELLS), each lot drawn unseen for `seconds`. Whether they all have been, and it is out
-- of the world again (EndWarm); called once a frame until then.
function Planet.WarmUnder(planet: TPlanet, view: CFrame, seconds: number, parent: Instance): boolean
	if not planet.LoadedAt then return false end
	local now = os.clock()
	if planet.Lot == 0 or now - planet.LotAt >= seconds then
		local last = planet.Lot * GHOST.SHELLS
		if last >= #planet.Shells then
			Planet.EndWarm(planet)
			return true
		end
		planet.Lot += 1
		planet.LotAt = now
		-- Set while it is no ghost: a ghost draws only what was not see-through before it.
		Planet.Ghost(planet, nil)
		for step, shell in planet.Shells do
			local isInLot = step > last and step <= last + GHOST.SHELLS
			shell.Transparency = if isInLot or step == planet.Shown then 0 else 1
		end
		planet.Model.Parent = parent
	end
	Planet.Ghost(planet, view)

	return false
end

-- The camera (frame, field of view) it warms under: low over the dig, the ground filling the view, as the fall sees it.
function Planet.WarmView(planet: TPlanet): (CFrame, number)
	local frame = planet.Frame
	local eye = frame:PointToWorldSpace(Vector3.new(0, Planet.RADIUS + 260, 160))
	return CFrame.lookAt(eye, frame:PointToWorldSpace(Vector3.new(0, Planet.RADIUS, -200))), 70
end

-- Drawn at its Frame for a camera at `eye` this frame: as it is, or nearer and smaller about the eye where its ground would be past
-- what the engine draws. Whatever lands on it (meteors, a ray) is placed on the planet as it is: the two differ only in
-- the station's last shot and the fall's first second, before anything lands.
function Planet.Fit(planet: TPlanet, eye: Vector3)
	if not planet.Model.Parent then return end
	local frame = planet.Frame
	local near = (frame.Position - eye).Magnitude - Planet.RADIUS
	local reach = GraphicsQualityController.DrawnStuds() * FIT
	local fit = if near > reach then math.floor(reach / near / FIT_STEP) * FIT_STEP else 1
	if fit ~= planet.Fit then
		planet.Fit = fit
		for index, part in planet.Parts do
			part.Size = planet.Sizes[index] * fit
		end
	end
	place(planet, if fit == 1 then frame else frame.Rotation + eye + (frame.Position - eye) * fit)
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
