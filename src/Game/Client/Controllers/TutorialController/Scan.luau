-- The scan's wave (PlanTutorial.md section 3, the scan; the user's, 2026-12-18: "a big shockwave, mostly like the scan
-- for materials of Satisfactory"): a see-through dome of the dome kit's shell (domeFx.NewShell, VFX.md 89: double-sided
-- flat facets, a honeycomb painted whole over them that grows with the wave, and a climbing scanline)
-- thrown out from the caller over the whole field at one speed (a front that travels, the crystals lighting one after
-- another as it reaches them), its foot a band of light burning white then the crystals' violet where it runs over the
-- ground, everything fading as it reaches out. A rare moment: the
-- shell's Size is written as it grows (VFX.md 5, "a dome is for a rare moment only").
-- A plain module: TutorialController makes one, steps it and lets it go.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local domeFx = require(script.Parent.Parent.Parent.Parent.GlobalClient.Utils.domeFx)

local Scan = {}

export type TScan = {
	At: Vector3,
	Reach: number,
	Seconds: number,
	Color: Color3,
	Age: number,
	Model: Model,
	Shell: BasePart,
	Rim: BasePart,
	Sweeps: { Texture },
	-- The scanline's climb in tile pixels, and the whole pixels last written.
	SweepV: number,
	LastSweepV: number,
	-- What the step last wrote, so a frame that changes nothing writes nothing.
	LastRadius: number,
	LastLook: number,
}

local Tune = table.freeze({
	-- The dome's height for its reach: lower than a ball, so it reads as a wave over the ground.
	HEIGHT = 0.62,
	-- The band of light at its foot, studs tall at the start and at the end; its colour white for this share of the
	-- run, then the scan's.
	RIM_FROM = 2.4,
	RIM_TO = 0.5,
	RIM_WHITE = 0.18,
	-- See-through at the start (honeycomb and its glass, scanline, band) and gone by the end, the band holding longest.
	CELLS = 0.02,
	SWEEP = 0.05,
	RIM = 0,
	RIM_HOLD = 0.55,
	-- The honeycomb's glow, and how much brighter than its colour the scanline is drawn (a Texture's Color3 above 1
	-- brightens it).
	CELLS_GLOW = 2,
	SWEEP_BRIGHT = 2.4,
	-- Tile pixels a second: the scanline climbs fast (it is the scan).
	SWEEP_SPEED = 130,
	-- A step of the radius worth writing (the shell's Size is a geometry rebuild).
	RADIUS_STEP = 0.6,
})

-- The scanline's tile (dome.py): its height in pixels, and its width as a share of that.
local SWEEP_PX, SWEEP_ACROSS = 96, 1 / 6
local WHITE = Color3.new(1, 1, 1)

local function bright(color: Color3, scale: number): Color3
	-- selene: allow(roblox_incorrect_color3_new_bounds)
	return Color3.new(color.R * scale, color.G * scale, color.B * scale)
end

local function still(part: BasePart)
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
end

-- How far out its front is at `age` seconds: one speed, as the floor shockwaves run with it (siegeFx.Wave, steady).
function Scan.ReachAt(reach: number, seconds: number, age: number): number
	return reach * math.clamp(age / seconds, 0, 1)
end

-- A wave out from `at` (on the floor) to `reach` over `seconds`, in `color`; nil with no dome kit in the place.
function Scan.New(at: Vector3, reach: number, seconds: number, color: Color3): TScan?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local events = if models then models:FindFirstChild("Events") else nil
	local kit = if events then events:FindFirstChild("Dome") else nil
	local rimTemplate = if kit then kit:FindFirstChild("Rim") else nil
	local shell, look, sweeps = domeFx.NewShell(reach)
	if not shell or not look or not rimTemplate then return nil end

	local model = Instance.new("Model")
	model.Name = "TutorialScan"
	look.Color = color
	look.EmissiveTint = color
	look.EmissiveStrength = Tune.CELLS_GLOW
	shell.Parent = model
	local rim = rimTemplate:Clone() :: BasePart
	still(rim)
	rim.Material = Enum.Material.Neon
	rim.Parent = model

	local sweepColor = bright(color:Lerp(WHITE, 0.35), Tune.SWEEP_BRIGHT)
	for _, texture in sweeps do
		texture.Color3 = sweepColor
	end
	model.Parent = Workspace

	local made: TScan = {
		At = at,
		Reach = reach,
		Seconds = seconds,
		Color = color,
		Age = 0,
		Model = model,
		Shell = shell,
		Rim = rim,
		Sweeps = sweeps,
		SweepV = 0,
		LastSweepV = -1,
		LastRadius = -1,
		LastLook = -1,
	}
	Scan.Step(made, 0)
	return made
end

-- One frame `dt` on; false once it has run out (Destroy it then).
function Scan.Step(scan: TScan, dt: number): boolean
	scan.Age += dt
	local u = scan.Age / scan.Seconds
	if u >= 1 then return false end
	local radius = math.max(Scan.ReachAt(scan.Reach, scan.Seconds, scan.Age), 1)
	local at = scan.At
	if math.abs(radius - scan.LastRadius) >= Tune.RADIUS_STEP then
		scan.LastRadius = radius
		local height = radius * Tune.HEIGHT
		scan.Shell.Size = Vector3.new(2 * radius, height, 2 * radius)
		scan.Shell.CFrame = CFrame.new(at.X, at.Y + height / 2, at.Z)
		-- One bar of it climbs the wave at a time.
		for _, texture in scan.Sweeps do
			texture.StudsPerTileU, texture.StudsPerTileV = height * SWEEP_ACROSS, height
			texture.OffsetStudsV = -scan.LastSweepV * height / SWEEP_PX
		end
		local rimHeight = Tune.RIM_FROM + (Tune.RIM_TO - Tune.RIM_FROM) * u
		scan.Rim.Size = Vector3.new(2 * radius * 1.02, rimHeight, 2 * radius * 1.02)
		scan.Rim.CFrame = CFrame.new(at.X, at.Y + rimHeight / 2, at.Z)
	end

	-- Its look in twentieths of the run: a few writes a second, never one a frame.
	local look = math.floor(u * 20) / 20
	if look ~= scan.LastLook then
		scan.LastLook = look
		local fade = look ^ 0.8
		scan.Shell.Transparency = Tune.CELLS + (1 - Tune.CELLS) * fade
		local rimFade = math.clamp((look - Tune.RIM_HOLD) / (1 - Tune.RIM_HOLD), 0, 1)
		scan.Rim.Transparency = Tune.RIM + (1 - Tune.RIM) * rimFade
		scan.Rim.Color = WHITE:Lerp(scan.Color, math.clamp(look / Tune.RIM_WHITE, 0, 1))
	end

	-- A whole pixel at a time, as the dome kit steps, fading out before the shell's sides end.
	scan.SweepV = (scan.SweepV + dt * Tune.SWEEP_SPEED) % SWEEP_PX
	local sweepV = math.floor(scan.SweepV)
	if sweepV ~= scan.LastSweepV then
		scan.LastSweepV = sweepV
		local offset = -sweepV * scan.LastRadius * Tune.HEIGHT / SWEEP_PX
		local clear = Tune.SWEEP + (1 - Tune.SWEEP) * math.max(look ^ 0.8, domeFx.SweepFade(sweepV / SWEEP_PX))
		for _, texture in scan.Sweeps do
			texture.OffsetStudsV = offset
			texture.Transparency = clear
		end
	end

	return true
end

function Scan.Destroy(scan: TScan)
	scan.Model:Destroy()
end

return Scan
