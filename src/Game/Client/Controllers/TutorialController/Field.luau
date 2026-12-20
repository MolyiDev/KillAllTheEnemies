-- The tutorial's crystal field as this client draws it (PlanTutorial.md sections 1 and 3): every crystal the server
-- laid (TutorialService/Field) as the meteor shower's own cluster (meteorPieces) at its size, violet, standing under
-- Workspace.Arena so a shot lands on it (sparks and a jolt: WeaponController.OnWall, Strike) and never breaks it, a
-- collider round its foot so nobody walks through it. Bravo's four are the first four: a trooper of theirs inside each
-- (bravoSquad: their kit, their guns, the last stand they were taken in), unseen until the scan's ring reaches them,
-- when their crystals light from within and each body is outlined in a Highlight, seen through the crystal from
-- anywhere (the user's, 2026-12-20: four of them, over the crowd's 255; the tutorial's crowd is never near its cap;
-- the crystal itself stays solid, not a little clear: the outline is what shows them).
-- Knock shivers one from inside and flares its trooper's light. A plain module: TutorialController owns the field and
-- steps it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Scan = require(script.Parent.Scan)
local bravoSquad = require(script.Parent.Parent.Parent.Utils.bravoSquad)
local meteorFx = require(script.Parent.Parent.Parent.Utils.meteorFx)
local meteorPieces = require(script.Parent.Parent.Parent.Utils.meteorPieces)
local siegeFx = require(script.Parent.Parent.Parent.Utils.siegeFx)
local trexFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.trexFx)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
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
	-- Bravo's: where its trooper stands (on the floor under its spire, facing out) and the trooper once made, and its
	-- light from within.
	Stand: CFrame?,
	Trooper: Model?,
	Inner: PointLight?,
	-- The field's clock it bursts up out of the sand at with its effects (Grow from a point), nil once it has.
	BurstAt: number?,
	-- The trooper's outline: how bright it is (0 hidden, 1 at rest once seen, more on a knock) and the step last
	-- written.
	Outline: Highlight?,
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
	-- The field's clock a crystal's burst was last heard at.
	HeardAt: number,
}

local Tune = table.freeze({
	-- Long enough that nothing ever counts down (the crystals never burst).
	FOREVER = 1e9,
	-- A struck crystal's sparks, at most this often.
	HIT_EVERY = 0.07,
	-- Bravo's light from within once revealed.
	INNER = 0.35,
	-- A collider round a crystal's foot (its rock is about 8 across at size 1), as tall as a body.
	COLLIDER = 3.8,
	COLLIDER_HEIGHT = 7,
	-- Grow's run out from the meteor (studs a second), each crystal up to this much later than its distance says.
	GROW_SPEED = 80,
	GROW_JITTER = 0.25,
	-- A crystal bursting up: the chips it throws, the rock it shoulders aside, and how often one is heard.
	BURST_CHIPS = 7,
	BURST_ROCK = Color3.fromRGB(190, 152, 116),
	BURST_HEARD = 0.22,
	-- Lights only on these: Bravo's and the biggest (a light on every crystal is light for nothing at a distance).
	LIT_SIZE = 2.4,
	-- The outline round each trooper: this colour, its fill this clear at rest once seen and on a knock's flare, which
	-- settles back at GLOW_RATE, written in GLOW_STEPS steps; its edge solid.
	OUTLINE = Color3.fromRGB(236, 214, 255),
	OUTLINE_EDGE = Color3.fromRGB(255, 255, 255),
	SHELL_REST = 0.55,
	SHELL_FLARE = 0.1,
	GLOW_RATE = 3,
	GLOW_STEPS = 6,
})

-- A trooper waits this far under its spire until the scan finds it.
local HIDDEN_DEPTH = 600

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
		HeardAt = -math.huge,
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
			Stand = nil,
			Trooper = nil,
			Inner = nil,
			BurstAt = nil,
			Outline = nil,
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
			-- Under its spire (the cluster's first prism, stood upright), their boots on the dig's floor as they stood
			-- when it took them, facing out from the four.
			local spire = crystal.Prisms[1]
			local foot = (CFrame.new(spec.At) * turn * spire.Foot).Position
			local out = Vector3.new(math.sin(spec.Yaw), 0, math.cos(spec.Yaw))
			local at = Vector3.new(foot.X, spec.At.Y + 3, foot.Z)
			entry.Stand = CFrame.lookAt(at, at + out)
			local inner = Instance.new("PointLight")
			inner.Color = TutorialCore.VIOLET
			inner.Range = 10
			inner.Brightness = 0
			inner.Shadows = false
			inner.Parent = crystal.Prisms[1].Part
			entry.Inner = inner
		end
		crystal.Model.Parent = folder
		table.insert(field.Crystals, entry)
	end
	folder.Parent = arena
	return field
end

-- Every crystal of the field under the sand, until Grow (the intro's meteor has not fallen yet).
function Field.Bury(field: TField)
	for _, entry in field.Crystals do
		meteorPieces.Grow(entry.Crystal, math.huge)
	end
end

-- The crystals shoot up out of the sand, the nearest `from` first, running out from it at GROW_SPEED: the field's
-- (`isBravo` false: the meteor's hit) or Bravo's four (true: they are taken, off screen). Nil `from`: all at once.
function Field.Grow(field: TField, from: Vector3?, isBravo: boolean)
	for _, entry in field.Crystals do
		if entry.IsBravo ~= isBravo then continue end
		local away = if from then (entry.Spec.At - from).Magnitude else 0
		local at = field.Clock + away / Tune.GROW_SPEED + math.random() * Tune.GROW_JITTER
		meteorPieces.Grow(entry.Crystal, at)
		-- Seen (the meteor's hit): each bursts up with its own sparkle, chips and torn floor.
		entry.BurstAt = if from then at else nil
	end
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

-- Trooper `entry`'s body made, outlined (unseen until reveal sets its light), and stood in its spire once swept; kept
-- far under the floor until then (a Humanoid's model put back in the Workspace collides again).
local function standTrooper(field: TField, entry: TCrystal)
	local stand = entry.Stand
	if not stand then return end
	local hidden = if entry.IsSwept then stand else stand - Vector3.new(0, HIDDEN_DEPTH, 0)
	if entry.Trooper then
		local root = entry.Trooper:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and root.CFrame ~= hidden then root.CFrame = hidden end
		return
	end
	if not bravoSquad.IsReady() then return end
	local trooper = bravoSquad.New(entry.Index, field.Folder, hidden)
	if not trooper then return end
	entry.Trooper = trooper.Model
	local outline = Instance.new("Highlight")
	outline.FillColor = Tune.OUTLINE
	outline.OutlineColor = Tune.OUTLINE_EDGE
	outline.FillTransparency = 1
	outline.OutlineTransparency = 1
	outline.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	outline.Parent = trooper.Model
	entry.Outline = outline
	entry.GlowShown = -1
end

-- Bravo's four light from within and their troopers' outlines show through the crystal.
local function reveal(field: TField, entry: TCrystal)
	standTrooper(field, entry)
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

-- The outline's fill for glow `glow` (1 at rest, more flaring): written in whole steps, its edge solid once seen.
local function stepGlow(entry: TCrystal, dt: number)
	local outline = entry.Outline
	if entry.Glow <= 0 or not outline then return end
	entry.Glow = 1 + (entry.Glow - 1) * math.exp(-Tune.GLOW_RATE * dt)
	local transparency = math.max(1 - (1 - Tune.SHELL_REST) * entry.Glow, 0)
	local stepped = math.round(transparency * Tune.GLOW_STEPS * 4) / (Tune.GLOW_STEPS * 4)
	if stepped == entry.GlowShown then return end
	entry.GlowShown = stepped
	outline.FillTransparency = stepped
	outline.OutlineTransparency = 0
end

-- Where Bravo's four stand in their crystals' spires, facing out from their middle (the first four's).
function Field.Stands(field: TField): { CFrame }
	local stands = {}
	for _, entry in field.Crystals do
		if entry.Stand then table.insert(stands, entry.Stand) end
	end
	return stands
end

-- Where crystal `index` stands (its feet), and its top.
function Field.At(field: TField, index: number): (Vector3?, Vector3?)
	local entry = field.Crystals[index]
	if not entry then return nil, nil end
	return entry.Spec.At, meteorPieces.TopOf(entry.Crystal)
end

-- Crystal `entry` breaks the sand: its sparkle and ring, chips of it thrown, the floor shouldered up round it.
local function burst(field: TField, entry: TCrystal)
	local feet = entry.Spec.At
	local middle = meteorPieces.MiddleOf(entry.Crystal)
	meteorFx.Grow(feet, middle)
	siegeFx.Chips(feet + Vector3.new(0, 2, 0), math.ceil(Tune.BURST_CHIPS * entry.Spec.Size), TutorialCore.VIOLET)
	trexFx.Burrow(
		feet,
		Vector3.yAxis,
		Tune.BURST_ROCK,
		Vector3.new(math.sin(entry.Spec.Yaw), 0, math.cos(entry.Spec.Yaw))
	)
	for _, item in entry.Crystal.Prisms do
		item.Flash = 1
	end
	if field.Clock - field.HeardAt < Tune.BURST_HEARD then return end
	field.HeardAt = field.Clock
	SoundsCore.PlayFlatNamed("Events", "CrystalGrow")
end

-- One frame of the field: each crystal's shine and jolts, the scan's ring passing, the four lighting.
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
				if entry.IsBravo then reveal(field, entry) end
			end
		end
		local burstAt = entry.BurstAt
		if burstAt and clock >= burstAt then
			entry.BurstAt = nil
			burst(field, entry)
		end
		-- Made as soon as the bodies are (bravoSquad.Warm), hidden until the scan: never built on its beat.
		if entry.IsBravo and not entry.Trooper then standTrooper(field, entry) end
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
