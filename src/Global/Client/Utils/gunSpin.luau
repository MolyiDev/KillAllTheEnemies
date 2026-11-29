-- A minigun's barrels turning while it fires and glowing hotter the longer it does: the `Spin` Weld buildGunTool
-- leaves on the Handle of a gun whose model has a `Spin` Model, and the emissive SurfaceAppearance on that piece. Each
-- shot spins it up and adds heat; once the shots stop it coasts down and cools. A picture only, written on this client
-- for every gun it sees fire: nothing replicates. The first-person copy reads the same state (`Get`).
local gunSpin = {}

gunSpin.Tune = table.freeze({
	-- Degrees a second at full speed. Six barrels repeat every 60 degrees, so a frame must turn well under 30 or the
	-- eye reads them going backwards: 900 is 15 a frame at 60 fps.
	TOP_SPEED_DEG = 900,
	-- Seconds from rest to full speed, and from full speed back to rest once the shots stop.
	SPIN_UP_SECONDS = 0.3,
	SPIN_DOWN_SECONDS = 1.1,
	-- A shot keeps the barrels driven this long: past the gun's interval, so a stream never lets them coast.
	DRIVE_SECONDS = 0.15,
	-- Heat a shot adds (1 is the hottest): 80 shots, four seconds of the Starter Minigun's stream.
	HEAT_PER_SHOT = 1 / 80,
	-- After the last shot the heat holds this long, then halves every COOL_HALF_LIFE seconds.
	COOL_DELAY_SECONDS = 0.35,
	COOL_HALF_LIFE = 0.9,
	-- EmissiveStrength at full heat, and the curve to it: little glow for a short burst, red fast in a long one.
	MAX_STRENGTH = 18,
	STRENGTH_POWER = 1.8,
	-- A strength change smaller than this is not written (a write re-renders the surface).
	STRENGTH_STEP = 0.05,
})

local Tune = gunSpin.Tune
local TOP_SPEED = math.rad(Tune.TOP_SPEED_DEG)

type TSpin = {
	Weld: Weld?,
	-- Read once, when the gun first fires: a C0 read later may be mid-turn.
	Rest: CFrame,
	Surfaces: { SurfaceAppearance },
	Angle: number,
	Speed: number,
	Heat: number,
	Strength: number,
	ShotAt: number,
	SteppedAt: number,
	IsActive: boolean,
}

-- false: a gun already looked at that has no spinning piece
local spins: { [Tool]: TSpin | false } = {}
local active: { TSpin } = {}

local function find(tool: Tool): TSpin | false
	local handle = tool:FindFirstChild("Handle")
	local weld = if handle then handle:FindFirstChild("Spin") else nil
	local model = tool:FindFirstChild("Model")
	local piece = if model then model:FindFirstChild("Spin") else nil
	local surfaces = {}
	if piece then
		for _, item in piece:GetDescendants() do
			if item:IsA("SurfaceAppearance") then surfaces[#surfaces + 1] = item end
		end
	end
	if not (weld and weld:IsA("Weld")) and #surfaces == 0 then return false end

	return {
		Weld = if weld and weld:IsA("Weld") then weld else nil,
		Rest = if weld and weld:IsA("Weld") then weld.C0 else CFrame.identity,
		Surfaces = surfaces,
		Angle = 0,
		Speed = 0,
		Heat = 0,
		Strength = 0,
		ShotAt = 0,
		SteppedAt = 0,
		IsActive = false,
	}
end

-- The turn (radians) and the glow (EmissiveStrength) of `tool`'s spinning piece now, for a copy drawn elsewhere.
function gunSpin.Get(tool: Tool): (number, number)
	local spin = spins[tool]
	if not spin then return 0, 0 end
	return spin.Angle, spin.Strength
end

function gunSpin.Kick(tool: Tool)
	local spin = spins[tool]
	if spin == nil then
		spin = find(tool)
		spins[tool] = spin
		tool.Destroying:Once(function()
			spins[tool] = nil
		end)
	end
	if not spin then return end

	local now = os.clock()
	spin.ShotAt = now
	spin.Heat = math.min(1, spin.Heat + Tune.HEAT_PER_SHOT)
	if spin.IsActive then return end
	spin.IsActive = true
	spin.SteppedAt = now
	active[#active + 1] = spin
end

-- How far up to speed (0 to 1) reads as how fast: eased both ways, so it winds up and coasts out.
local function ease(speed: number): number
	return speed * speed * (3 - 2 * speed)
end

function gunSpin.Step(now: number)
	for index = #active, 1, -1 do
		local spin = active[index]
		local dt = now - spin.SteppedAt
		spin.SteppedAt = now
		local isDriven = now - spin.ShotAt < Tune.DRIVE_SECONDS
		spin.Speed = if isDriven
			then math.min(1, spin.Speed + dt / Tune.SPIN_UP_SECONDS)
			else math.max(0, spin.Speed - dt / Tune.SPIN_DOWN_SECONDS)
		spin.Angle = (spin.Angle + TOP_SPEED * ease(spin.Speed) * dt) % (2 * math.pi)
		local weld = spin.Weld
		if weld then weld.C0 = spin.Rest * CFrame.Angles(spin.Angle, 0, 0) end

		if now - spin.ShotAt > Tune.COOL_DELAY_SECONDS then
			spin.Heat *= 0.5 ^ (dt / Tune.COOL_HALF_LIFE)
			if spin.Heat < 0.005 then spin.Heat = 0 end
		end

		local strength = Tune.MAX_STRENGTH * spin.Heat ^ Tune.STRENGTH_POWER
		if math.abs(strength - spin.Strength) >= Tune.STRENGTH_STEP or (strength == 0 and spin.Strength ~= 0) then
			spin.Strength = strength
			for _, surface in spin.Surfaces do
				surface.EmissiveStrength = strength
			end
		end
		if spin.Speed > 0 or spin.Heat > 0 then continue end

		spin.IsActive = false
		active[index] = active[#active]
		active[#active] = nil
	end
end

return gunSpin
