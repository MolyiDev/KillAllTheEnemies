-- The tutorial's crystal field as this client draws it (PlanTutorial.md sections 1 and 3): every crystal the server
-- laid (TutorialService/Field) as the meteor shower's own cluster (meteorPieces) at its size, violet, standing under
-- Workspace.Arena so a shot lands on it (sparks and a jolt: WeaponController.OnWall, Strike) and never breaks it, a
-- collider round its foot so nobody walks through it. Bravo's four are the first four: a trooper stood inside each, dark
-- and unseen until the scan's ring reaches them, when their crystals turn mostly clear and light from within, and a
-- glowing shell round each body shows it from anywhere (no Highlight: the 255 are the crowd's). Knock shivers one from
-- inside and flares its trooper's glow. A plain module: TutorialController owns the field and steps it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Scan = require(script.Parent.Scan)
local meteorFx = require(script.Parent.Parent.Parent.Utils.meteorFx)
local meteorPieces = require(script.Parent.Parent.Parent.Utils.meteorPieces)
local siegeFx = require(script.Parent.Parent.Parent.Utils.siegeFx)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)

local Field = {}

export type TSpec = { At: Vector3, Yaw: number, Size: number, Look: number }

type TCrystal = {
	Index: number,
	Spec: TSpec,
	Crystal: meteorPieces.TCrystal,
	Collider: Part,
	IsBravo: boolean,
	-- The ring's reach of it (studs from where the scan rang out), and whether it has flickered.
	IsSwept: boolean,
	HitAt: number,
	-- Bravo's: the trooper inside, how clear the crystal is (0 to 1 written in steps) and its light from within.
	Trooper: Model?,
	Clear: number,
	ClearGoal: number,
	Inner: PointLight?,
	-- The trooper's glowing shell: its parts, how bright it is (0 hidden, 1 at rest once seen, more on a knock) and
	-- the step last written.
	Shell: { BasePart },
	Glow: number,
	GlowShown: number,
}

export type TField = {
	Crystals: { TCrystal },
	ByPart: { [BasePart]: TCrystal },
	Folder: Folder,
	Clock: number,
	Parts: { BasePart },
	Frames: { CFrame },
	-- The scan's wave: where it rang out, when (the field's clock), how far it runs and over how long (Scan's curve).
	ScanFrom: Vector3?,
	ScanAt: number,
	ScanReach: number,
	ScanSeconds: number,
	IsRevealed: boolean,
}

local Tune = table.freeze({
	-- Long enough that nothing ever counts down (the crystals never burst).
	FOREVER = 1e9,
	-- A struck crystal's sparks, at most this often.
	HIT_EVERY = 0.07,
	-- Mostly clear once revealed (prisms' Transparency), written in this many steps; its light from within.
	CLEAR = 0.72,
	CLEAR_SECONDS = 0.6,
	CLEAR_STEPS = 6,
	INNER = 0.35,
	-- A collider round a crystal's foot (its rock is about 8 across at size 1), as tall as a body.
	COLLIDER = 3.8,
	COLLIDER_HEIGHT = 7,
	-- Lights only on these: Bravo's and the biggest (a light on every crystal is light for nothing at a distance).
	LIT_SIZE = 2.4,
	-- The shell round each trooper's parts: this much bigger, this colour, this clear at rest once seen and on a knock's
	-- flare, which settles back at GLOW_RATE, written in GLOW_STEPS steps.
	SHELL_GROW = 0.28,
	SHELL = Color3.fromRGB(232, 206, 255),
	SHELL_REST = 0.5,
	SHELL_FLARE = 0.15,
	GLOW_RATE = 3,
	GLOW_STEPS = 6,
	-- Bravo's kit, one colour of squad uniform, dark inside the crystal.
	SUIT = Color3.fromRGB(64, 74, 58),
	SKIN = Color3.fromRGB(150, 118, 96),
	GEAR = Color3.fromRGB(38, 42, 36),
})

local function still(part: BasePart, isQueried: boolean)
	part.Anchored = true
	part.CanCollide, part.CanTouch = false, false
	part.CanQuery = isQueried
	part.CastShadow = false
end

-- A trooper of Bravo's, standing at `feet` facing out along `out`, rifle up: R6's parts in squad kit, posed still,
-- each body part in a glowing shell (hidden until the scan), handed back too.
local function newTrooper(feet: Vector3, out: Vector3): (Model, { BasePart })
	local model = Instance.new("Model")
	model.Name = "Trooper"
	local torso = CFrame.lookAt(feet + Vector3.new(0, 3, 0), feet + Vector3.new(0, 3, 0) + out)
	local function part(name: string, size: Vector3, frame: CFrame, color: Color3): Part
		local made = Instance.new("Part")
		made.Name = name
		made.Size = size
		made.CFrame = frame
		made.Color = color
		made.Material = Enum.Material.SmoothPlastic
		made.Transparency = 1
		still(made, false)
		made.Parent = model
		return made
	end
	part("Torso", Vector3.new(2, 2, 1), torso, Tune.SUIT)
	local head = part("Head", Vector3.new(2, 1, 1), torso * CFrame.new(0, 1.5, 0), Tune.SKIN)
	local round = Instance.new("SpecialMesh")
	round.MeshType = Enum.MeshType.Head
	round.Scale = Vector3.one * 1.25
	round.Parent = head
	part("Helmet", Vector3.new(1.35, 0.5, 1.35), torso * CFrame.new(0, 2.05, 0), Tune.GEAR)
	part("Pack", Vector3.new(1.6, 1.6, 0.6), torso * CFrame.new(0, 0.1, 0.8), Tune.GEAR)
	-- Both arms up and ahead on the rifle, the last stand they were taken in.
	local aim = math.rad(82)
	part(
		"Right Arm",
		Vector3.new(1, 2, 1),
		torso * CFrame.new(1.5, 1, 0) * CFrame.Angles(aim, 0, 0) * CFrame.new(0, -1, 0),
		Tune.SUIT
	)
	part(
		"Left Arm",
		Vector3.new(1, 2, 1),
		torso * CFrame.new(-1.5, 1, 0) * CFrame.Angles(aim, 0.5, 0) * CFrame.new(0.4, -1, 0),
		Tune.SUIT
	)
	part("Rifle", Vector3.new(0.3, 0.45, 3), torso * CFrame.new(0.6, 0.85, -2.2), Tune.GEAR)
	part("Right Leg", Vector3.new(1, 2, 1), torso * CFrame.new(0.55, -2, 0) * CFrame.Angles(0, 0, -0.06), Tune.SUIT)
	part("Left Leg", Vector3.new(1, 2, 1), torso * CFrame.new(-0.55, -2, 0.1) * CFrame.Angles(0.12, 0, 0.06), Tune.SUIT)
	local shell: { BasePart } = {}
	for _, item in model:GetChildren() do
		if not item:IsA("BasePart") or item.Name == "Rifle" or item.Name == "Pack" then continue end
		local glow = Instance.new("Part")
		glow.Name = `{item.Name}Glow`
		glow.Size = item.Size + Vector3.one * Tune.SHELL_GROW
		glow.CFrame = item.CFrame
		glow.Color = Tune.SHELL
		glow.Material = Enum.Material.Neon
		glow.Transparency = 1
		still(glow, false)
		if item.Name == "Head" then
			local glowRound = Instance.new("SpecialMesh")
			glowRound.MeshType = Enum.MeshType.Head
			glowRound.Scale = Vector3.one * 1.25
			glowRound.Parent = glow
		end
		glow.Parent = model
		table.insert(shell, glow)
	end
	return model, shell
end

-- Every crystal of `specs` stood up at once, grown (the dig has been like this since the meteor).
function Field.New(specs: { TSpec }): TField
	local arena = Workspace:FindFirstChild("Arena") or Workspace
	local folder = Instance.new("Folder")
	folder.Name = "TutorialField"
	local field: TField = {
		Crystals = {},
		ByPart = {},
		Folder = folder,
		Clock = 0,
		Parts = {},
		Frames = {},
		ScanFrom = nil,
		ScanAt = 0,
		ScanReach = 0,
		ScanSeconds = 1,
		IsRevealed = false,
	}
	for i, spec in specs do
		local turn = CFrame.Angles(0, spec.Yaw, 0)
		local crystal = meteorPieces.NewCrystal(9000 + i, spec.Look, spec.At, turn, Tune.FOREVER, spec.Size)
		meteorPieces.Show(crystal)
		local isBravo = i <= 4
		local isLit = isBravo or spec.Size >= Tune.LIT_SIZE
		crystal.Light.Enabled = isLit
		-- Shots land on it (sightCast takes the arena's parts), its chips in its colour.
		local entry: TCrystal = {
			Index = i,
			Spec = spec,
			Crystal = crystal,
			Collider = Instance.new("Part"),
			IsBravo = isBravo,
			IsSwept = false,
			HitAt = 0,
			Trooper = nil,
			Clear = 0,
			ClearGoal = 0,
			Inner = nil,
			Shell = {},
			Glow = 0,
			GlowShown = 0,
		}
		for _, item in crystal.Model:GetDescendants() do
			if item:IsA("BasePart") and item.Transparency < 1 then
				item.CanQuery = true
				item.Color = TutorialCore.VIOLET
				field.ByPart[item] = entry
			end
		end
		local collider = entry.Collider
		collider.Name = "Collider"
		collider.Shape = Enum.PartType.Cylinder
		collider.Size =
			Vector3.new(Tune.COLLIDER_HEIGHT * spec.Size, Tune.COLLIDER * 2 * spec.Size, Tune.COLLIDER * 2 * spec.Size)
		collider.CFrame = CFrame.new(spec.At + Vector3.new(0, Tune.COLLIDER_HEIGHT * spec.Size / 2, 0))
			* CFrame.Angles(0, 0, math.pi / 2)
		collider.Transparency = 1
		collider.Anchored = true
		collider.CanCollide, collider.CanQuery, collider.CanTouch = true, false, false
		collider.Parent = folder
		if isBravo then
			-- Inside its spire (the cluster's first prism, stood upright), facing out from the four.
			local spire = crystal.Prisms[1]
			local foot = (CFrame.new(spec.At) * turn * spire.Foot).Position
			local out = Vector3.new(math.sin(spec.Yaw), 0, math.cos(spec.Yaw))
			local trooper, shell = newTrooper(foot, out)
			trooper.Parent = folder
			entry.Trooper = trooper
			entry.Shell = shell
			local inner = Instance.new("PointLight")
			inner.Color = TutorialCore.VIOLET
			inner.Range = 10
			inner.Brightness = 0
			inner.Shadows = false
			inner.Parent = trooper:FindFirstChild("Torso")
			entry.Inner = inner
		end
		crystal.Model.Parent = folder
		table.insert(field.Crystals, entry)
	end
	folder.Parent = arena
	return field
end

-- A shot landed on `part` from `from`: its crystal jolts and throws sparks, never a mark. Returns whether it was one
-- of Bravo's four.
function Field.Strike(field: TField, part: BasePart, at: Vector3, from: Vector3): boolean?
	local entry = field.ByPart[part]
	if not entry then return nil end
	if field.Clock - entry.HitAt < Tune.HIT_EVERY then return entry.IsBravo end
	entry.HitAt = field.Clock
	meteorPieces.Strike(entry.Crystal, 0, at, from)
	meteorFx.Hit(entry.Spec.At, at)
	return entry.IsBravo
end

-- The scan rings out from `from` to `reach` over `seconds` (Scan's wave): rings of light run over the floor with its
-- front, each crystal flickering as the front passes it.
function Field.Scan(field: TField, from: Vector3, reach: number, seconds: number)
	field.ScanFrom = from
	field.ScanAt = field.Clock
	field.ScanReach, field.ScanSeconds = reach, seconds
	siegeFx.Wave(from, reach, seconds, TutorialCore.VIOLET, 5, true)
	siegeFx.Wave(from, reach * 0.55, seconds * 0.55, Color3.new(1, 1, 1), 2.5, true)
end

-- Bravo's four light from within, half clear: the troopers are seen.
local function reveal(entry: TCrystal)
	entry.ClearGoal = Tune.CLEAR
	local trooper = entry.Trooper
	if trooper then
		for _, item in trooper:GetChildren() do
			if item:IsA("BasePart") and not string.find(item.Name, "Glow$") then item.Transparency = 0 end
		end
	end
	-- Seen with a flare that settles to the shell's rest.
	entry.Glow = 1 + (Tune.SHELL_REST - Tune.SHELL_FLARE) / (1 - Tune.SHELL_REST)
	for _, item in entry.Crystal.Prisms do
		item.Flash = 1
	end
	entry.Crystal.IsAwake = true
	local inner = entry.Inner
	if inner then inner.Brightness = 0.8 end
	meteorFx.Burst(entry.Spec.At, meteorPieces.MiddleOf(entry.Crystal), 4)
end

-- A knock from inside crystal `index`: it shivers, its light with it.
function Field.Knock(field: TField, index: number)
	local entry = field.Crystals[index]
	if not entry then return end
	local crystal = entry.Crystal
	local middle = meteorPieces.MiddleOf(crystal)
	local from = middle + Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 2
	meteorPieces.Strike(crystal, 0, middle + (middle - from), middle)
	for _, item in crystal.Prisms do
		item.Flash = math.max(item.Flash, 0.65)
	end
	local inner = entry.Inner
	if inner then inner.Brightness = 0.8 end
	if entry.Glow > 0 then entry.Glow = 1 + (Tune.SHELL_REST - Tune.SHELL_FLARE) / (1 - Tune.SHELL_REST) end
	meteorFx.Hit(entry.Spec.At, middle)
end

-- The shell's transparency for glow `glow` (1 at rest, more flaring): written in whole steps.
local function stepGlow(entry: TCrystal, dt: number)
	if entry.Glow <= 0 then return end
	entry.Glow = 1 + (entry.Glow - 1) * math.exp(-Tune.GLOW_RATE * dt)
	local transparency = 1 - (1 - Tune.SHELL_REST) * entry.Glow
	local stepped = math.round(transparency * Tune.GLOW_STEPS * 4) / (Tune.GLOW_STEPS * 4)
	if stepped == entry.GlowShown then return end
	entry.GlowShown = stepped
	for _, part in entry.Shell do
		part.Transparency = stepped
	end
end

-- Where crystal `index` stands (its feet), and its top.
function Field.At(field: TField, index: number): (Vector3?, Vector3?)
	local entry = field.Crystals[index]
	if not entry then return nil, nil end
	return entry.Spec.At, meteorPieces.TopOf(entry.Crystal)
end

local function writeClear(entry: TCrystal, clear: number)
	for _, item in entry.Crystal.Prisms do
		item.Part.Transparency = clear
	end
end

-- One frame of the field: each crystal's shine and jolts, the scan's ring passing, the four clearing.
function Field.Step(field: TField, dt: number)
	field.Clock += dt
	local clock = field.Clock
	local parts, frames = field.Parts, field.Frames
	table.clear(parts)
	table.clear(frames)
	local count = 0
	local from = field.ScanFrom
	local scanned = clock - field.ScanAt
	local reach = Scan.ReachAt(field.ScanReach, field.ScanSeconds, scanned)
	for _, entry in field.Crystals do
		if from and not entry.IsSwept then
			local away = entry.Spec.At - from
			if Vector3.new(away.X, 0, away.Z).Magnitude <= reach then
				entry.IsSwept = true
				for _, item in entry.Crystal.Prisms do
					item.Flash = math.max(item.Flash, if entry.IsBravo then 1 else 0.7)
				end
				entry.Crystal.IsAwake = true
				if entry.IsBravo then reveal(entry) end
			end
		end
		if entry.Clear ~= entry.ClearGoal then
			local stepSize = Tune.CLEAR / Tune.CLEAR_STEPS
			local next = math.min(entry.Clear + Tune.CLEAR * dt / Tune.CLEAR_SECONDS, entry.ClearGoal)
			-- Written in whole steps: a few writes on one beat.
			if math.floor(next / stepSize) ~= math.floor(entry.Clear / stepSize) or next == entry.ClearGoal then
				writeClear(entry, math.floor(next / stepSize + 1e-6) * stepSize)
			end
			entry.Clear = next
		end
		stepGlow(entry, dt)
		local inner = entry.Inner
		if inner and entry.IsSwept then
			inner.Brightness = Tune.INNER + (inner.Brightness - Tune.INNER) * math.exp(-dt * 3)
		end
		count = meteorPieces.Step(entry.Crystal, clock, dt, Tune.FOREVER, Tune.FOREVER, parts, frames, count)
	end
	if count > 0 then Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged) end
	if from and scanned > field.ScanSeconds then field.ScanFrom = nil end
end

function Field.Destroy(field: TField)
	for _, entry in field.Crystals do
		meteorPieces.FreeCrystal(entry.Crystal)
	end
	field.Folder:Destroy()
	table.clear(field.Crystals)
	table.clear(field.ByPart)
end

return Field
