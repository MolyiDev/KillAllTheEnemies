-- The line of light an eye throws as it catches in the dark: level across the picture in flat steps, white in its middle, gone in a moment (the T-Rex's eyes,
-- EyeFire; the giants', coreGiantFx).
local EyeLine = {}

-- Each a flat piece over the last: how long and how thick (studs, as at the eye).
local STEPS = table.freeze({
	{ Long = 60, Thick = 0.1, IsHot = false },
	{ Long = 15, Thick = 0.24, IsHot = false },
	{ Long = 9, Thick = 0.24, IsHot = true },
	{ Long = 4, Thick = 0.48, IsHot = true },
	-- Across it, the glint's own upright.
	{ Long = 0.5, Thick = 2.6, IsHot = true },
})
local Tune = table.freeze({
	-- Laid this far before the lens: nothing of him stands before it.
	NEAR = 2.5,
	SECONDS = 0.3,
	-- Stepped thinner this often (a second).
	STEPS = 24,
})
EyeLine.SECONDS = Tune.SECONDS

export type TLine = { Part }

function EyeLine.New(parent: Instance, hue: Color3, hot: Color3): TLine
	local line = {}
	for index, step in STEPS do
		local piece = Instance.new("Part")
		piece.Name = "Line"
		piece.Anchored, piece.CanCollide, piece.CanQuery, piece.CanTouch = true, false, false, false
		piece.CastShadow = false
		piece.Transparency = 1
		piece.Size = Vector3.one * 0.2
		piece.Material, piece.Color = Enum.Material.Neon, if step.IsHot then hot else hue
		piece.Parent = parent
		line[index] = piece
	end
	return line
end

-- Through the eye at `heart`, `left` of it (1 whole, 0 gone), in the picture `lens` takes: `size` times as big, turned `roll` (radians) with the head; `thin` times as thick (1 unless said).
function EyeLine.Draw(
	line: TLine,
	heart: Vector3,
	lens: CFrame,
	left: number,
	size: number,
	roll: number,
	thin: number?
)
	left = math.ceil(left * Tune.SECONDS * Tune.STEPS) / (Tune.SECONDS * Tune.STEPS)
	local to = heart - lens.Position
	local near = math.min(Tune.NEAR / to.Magnitude, 1)
	local at = CFrame.fromMatrix(lens.Position + to * near, lens.RightVector, lens.UpVector) * CFrame.Angles(0, 0, roll)
	for index, piece in line do
		local step = STEPS[index]
		-- The short thick steps go first, the long thin one last.
		local whole = math.clamp(left * #STEPS - (index - 1) * 0.8, 0, 1)
		piece.Transparency = if whole > 0 then 0 else 1
		if whole <= 0 then continue end
		local by = near * size
		local fine = by * (thin or 1)
		piece.Size = if index < #STEPS
			then Vector3.new(step.Long * by * (0.5 + 0.5 * whole), step.Thick * fine * whole, 0.01)
			else Vector3.new(step.Long * fine * (0.5 + 0.5 * whole), step.Thick * by * whole, 0.01)
		piece.CFrame = at * CFrame.new(0, 0, 0.012 * index)
	end
end

return EyeLine
