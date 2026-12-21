-- The tutorial's crystal field as this client draws it (PlanTutorial.md sections 1 and 3): every crystal the server
-- laid (TutorialService/Field) as the meteor shower's own cluster (meteorPieces) at its size, violet, standing under
-- Workspace.Arena so a shot lands on it (sparks and a jolt: WeaponController.OnWall, Strike) and never breaks it, a
-- collider round its foot so nobody walks through it. Bravo's four are the first four: a trooper of theirs inside each
-- (bravoSquad: their kit, each frozen in the move it was taken in, its gun held, caught beside it or gone: SHUT),
-- unseen until the scan's ring reaches them, when their crystals light from within and each body is outlined in a
-- Highlight, seen through the crystal from anywhere (the user's, 2026-12-20: four of them, over the crowd's 255; the
-- tutorial's crowd is never near its cap; the crystal itself stays solid, not a little clear: the outline is what
-- shows them).
-- Knock shivers one from inside and flares its trooper's light. A plain module: TutorialController owns the field and
-- steps it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Scan = require(script.Parent.Scan)
local Commander = require(script.Parent.Parent.StationController.Commander)
local bravoFace = require(script.Parent.Parent.Parent.Utils.bravoFace)
local bravoSquad = require(script.Parent.Parent.Parent.Utils.bravoSquad)
local meteorFx = require(script.Parent.Parent.Parent.Utils.meteorFx)
local meteorPieces = require(script.Parent.Parent.Parent.Utils.meteorPieces)
local mummyFx = require(script.Parent.Parent.Parent.Utils.mummyFx)
local raiseShard = require(script.Parent.Parent.Parent.Utils.raiseShard)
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
	-- Raising its dead (Raise): the field's clock its beat began quickening and the one it lets go on, nil when it is
	-- not.
	ChargeFrom: number?,
	RaiseAt: number?,
	-- Its prisms gone white (the raise's flash, the user's, 2026-12-20: "they go white"): a white copy of each, made at
	-- the first, how white they are now (0 to 1, settling at WHITE_RATE) and the step last written.
	Whites: { BasePart }?,
	White: number,
	WhiteShown: number,
	-- The field's clock a knock's strain leaves the trooper's face at (back to the held fright), nil when none is.
	StrainUntil: number?,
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
	-- The field's clock a crystal's burst was last heard at, its take and pitch, its voice, and the voice before it
	-- fading out under it (its volume then, and the field's clock it began fading at).
	HeardAt: number,
	HeardTake: number,
	HeardSpeed: number,
	Voice: Sound?,
	Fading: Sound?,
	FadingFrom: number,
	FadingAt: number,
	-- The field's clock a raise's tick was last heard at.
	TickAt: number,
}

local Tune = table.freeze({
	-- Long enough that nothing ever counts down (the crystals never burst).
	FOREVER = 1e9,
	-- A struck crystal's sparks, at most this often.
	HIT_EVERY = 0.07,
	-- A knock's strain on the trooper's face before it holds still again.
	STRAIN_SECONDS = 0.9,
	-- Bravo's light from within once revealed.
	INNER = 0.35,
	-- A collider round a crystal's foot (its rock is about 8 across at size 1), as tall as a body.
	COLLIDER = 3.8,
	COLLIDER_HEIGHT = 7,
	-- Grow's run out from the meteor (studs a second), each crystal up to this much later than its distance says.
	GROW_SPEED = 80,
	GROW_JITTER = 0.25,
	-- A crystal bursting up: the chips it throws (the floor it shoulders aside is the floor's own colour).
	BURST_CHIPS = 7,
	-- Each burst is heard from its crystal, one voice at a time (the user's, 2026-12-20: like the coins, never over
	-- each other): none within BURST_HEARD of the last (dropped, never stacked), and the last fading out under the new
	-- one over VOICE_FADE. Never the last's take, and pitched by its size (a big one deeper: SPEED_AT_1 at size 1,
	-- SPEED_BY_SIZE less a size more, held to SPEED_MIN and SPEED_MAX) give or take SPEED_JITTER, at least SPEED_APART
	-- off the last's.
	BURST_HEARD = 0.26,
	VOICE_FADE = 0.12,
	SPEED_AT_1 = 1.1,
	SPEED_BY_SIZE = 0.14,
	SPEED_MIN = 0.84,
	SPEED_MAX = 1.2,
	SPEED_JITTER = 0.04,
	SPEED_APART = 0.05,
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
	-- A crystal raising its dead (Raise) beats as the mission's giant crystal does toward its raise
	-- (MissionsController/Kinds/Crystals): a fuse of RAISE_FUSE seconds run down to RAISE_LEFT, then let go on the
	-- raise in a breath, a ring of RAISE_RING studs and a flash; its tick heard once in RAISE_HEARD.
	RAISE_FUSE = 13,
	RAISE_LEFT = 3,
	RAISE_RING = 10,
	RAISE_HEARD = 0.2,
	-- Each lets go up to this much after the time asked (never all on one frame).
	RAISE_JITTER = 0.12,
	-- Raising, a crystal goes white: up to WHITE_CHARGE of it as its beat quickens, all of it on the raise, settling
	-- back at WHITE_RATE (a second's share), written in WHITE_STEPS steps; its white copy WHITE_GROW times its prism.
	WHITE_CHARGE = 0.45,
	WHITE_RATE = 3.2,
	WHITE_STEPS = 12,
	WHITE_GROW = 1.05,
	-- A crystal letting go of a shard (Shard) flashes SHARD_WHITE white and its prisms SHARD_FLASH, SHARD_GLINTS glints
	-- out of it; where the shard goes in, the sand is kicked up as a body SHARD_KICK studs tall climbing out kicks it
	-- (mummyFx.Rise) and a ring runs SHARD_RING studs out over the floor.
	SHARD_WHITE = 0.9,
	SHARD_FLASH = 0.85,
	SHARD_GLINTS = 6,
	SHARD_KICK = 3.5,
	SHARD_RING = 4.5,
	-- One of the dead already climbing out (Link): the crystal nearest it within LINK_REACH lets go of a shard that
	-- flies LINK_SECONDS.
	LINK_REACH = 26,
	LINK_SECONDS = 0.35,
})

-- A trooper waits this far under its spire until the scan finds it.
local HIDDEN_DEPTH = 600
local FLAT = Vector3.new(1, 0, 1)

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
		HeardTake = 0,
		HeardSpeed = 0,
		Voice = nil,
		Fading = nil,
		FadingFrom = 0,
		FadingAt = 0,
		TickAt = -math.huge,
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
			ChargeFrom = nil,
			RaiseAt = nil,
			Whites = nil,
			White = 0,
			WhiteShown = 0,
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

-- Crystal `entry`'s prisms at least `level` white (its white copies made on its first).
local function whiten(entry: TCrystal, level: number)
	if not entry.Whites then
		local whites = {}
		for _, item in entry.Crystal.Prisms do
			local white = item.Part:Clone()
			white:ClearAllChildren()
			white.Name = "White"
			white.Material = Enum.Material.Neon
			white.Color = Color3.new(1, 1, 1)
			white.Transparency = 1
			white.Size *= Tune.WHITE_GROW
			white.Anchored = false
			white.CanCollide, white.CanQuery, white.CanTouch, white.Massless = false, false, false, true
			white.CastShadow = false
			white.CFrame = item.Part.CFrame
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = item.Part, white
			weld.Parent = white
			white.Parent = item.Part
			table.insert(whites, white)
		end
		entry.Whites = whites
	end
	entry.White = math.max(entry.White, level)
end

-- Crystal `entry`'s white settling back, written only on a new step.
local function stepWhite(entry: TCrystal, dt: number)
	local whites = entry.Whites
	if not whites then return end
	entry.White *= math.exp(-Tune.WHITE_RATE * dt)
	if entry.White < 0.02 then entry.White = 0 end
	local shown = math.round(entry.White * Tune.WHITE_STEPS) / Tune.WHITE_STEPS
	if shown == entry.WhiteShown then return end
	entry.WhiteShown = shown
	for _, white in whites do
		white.Transparency = 1 - shown
	end
end

-- The field's crystals within `reach` of `from` (never Bravo's four) raise their dead: each beats quicker and brighter
-- for `seconds`, then lets go in a pulse (raise, each within RAISE_JITTER of the rest), as the dead climb out beside
-- it.
function Field.Raise(field: TField, from: Vector3, reach: number, seconds: number)
	for _, entry in field.Crystals do
		if entry.IsBravo then continue end
		local away = (entry.Spec.At - from) * FLAT
		if away.Magnitude > reach then continue end
		entry.ChargeFrom = field.Clock
		entry.RaiseAt = field.Clock + seconds + math.random() * Tune.RAISE_JITTER
	end
end

-- Where a shard goes into the sand (raiseShard's landing): the sand kicked up as a body's climb kicks it and a ring of
-- the crystal's light run out over it, as the body under it starts to climb.
local function shardIn(at: Vector3)
	mummyFx.Rise(at, Tune.SHARD_KICK)
	siegeFx.Wave(at + Vector3.new(0, 0.2, 0), Tune.SHARD_RING, 0.3, TutorialCore.VIOLET, 1, true)
end

-- Crystal `entry` lets go of a shard: it flashes white, glints, and the shard (raiseShard) dives into the floor at `at`
-- over `seconds`.
local function letGo(entry: TCrystal, at: Vector3, seconds: number)
	whiten(entry, Tune.SHARD_WHITE)
	for _, item in entry.Crystal.Prisms do
		item.Flash = math.max(item.Flash, Tune.SHARD_FLASH)
	end
	local middle = meteorPieces.MiddleOf(entry.Crystal)
	siegeFx.Glints(middle, Tune.SHARD_GLINTS, TutorialCore.VIOLET)
	raiseShard.Fly(middle, at, seconds, shardIn)
end

-- The field's crystal nearest `at` within `reach` (never Bravo's four), or nil.
local function nearestTo(field: TField, at: Vector3, reach: number): TCrystal?
	local nearest, nearestAt = nil, reach
	for _, entry in field.Crystals do
		if entry.IsBravo then continue end
		local away = ((entry.Spec.At - at) * FLAT).Magnitude
		if away < nearestAt then
			nearest, nearestAt = entry, away
		end
	end
	return nearest
end

-- One of the dead woken at `at` (the floor it climbs out of): the crystal standing at `from` (its foot, never Bravo's
-- four) lets go of a shard into the sand there over `seconds` (TutorialService flies it as the body comes: it climbs
-- out as the shard lands).
function Field.Shard(field: TField, from: Vector3, at: Vector3, seconds: number)
	local entry = nearestTo(field, from, math.huge)
	if entry then letGo(entry, at, seconds) end
end

-- One of the dead already climbing out at `at`: the crystal nearest it within LINK_REACH lets go of a shard into it
-- after the fact (LINK_SECONDS). Nothing with none near.
function Field.Link(field: TField, at: Vector3)
	local entry = nearestTo(field, at, Tune.LINK_REACH)
	if entry then letGo(entry, at, Tune.LINK_SECONDS) end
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

-- `tutorial scene <n>` past the scan: every crystal as the scan leaves it (swept, Bravo's four lit from within), on the
-- next step, with none of its wave.
function Field.Reveal(field: TField, from: Vector3)
	field.ScanFrom = from
	field.ScanAt = field.Clock - 1
	field.ScanReach, field.ScanSeconds = 1e5, 1e-3
end

-- How each of Bravo's four was taken (the user's, 2026-12-20: never one stance for all four, and not every gun still in
-- the hands): Commander's pose, and the gun held (Reyes, the leader, firing to the last), torn away and caught in the
-- crystal (Flung: the handle's place from the root), slipping out of the open hand (Slipping: from where the hand
-- would hold it), or gone (Mira's rifle was knocked onto the sand in the dig).
local SHUT = table.freeze({
	{ Pose = "ShutReyes", Gun = "Held" },
	{ Pose = "ShutKane", Gun = "Flung", At = CFrame.new(2.4, 1.5, -0.6) * CFrame.Angles(0.9, 2.6, 1.4) },
	{ Pose = "ShutMira", Gun = "Gone" },
	{ Pose = "ShutDoc", Gun = "Slipping", At = CFrame.Angles(1.1, 0, 0.35) * CFrame.new(0, -0.3, 0.4) },
})

-- Trooper `trooper` (crystal `index`) frozen in the move it was taken in: its joints written once, with nothing left in
-- it that writes them again (its Animator taken out), so it stands still in the crystal for nothing a frame.
local function shut(trooper: bravoSquad.TTrooper, index: number)
	local spec = SHUT[index]
	if not spec then return end
	local humanoid = trooper.Model:FindFirstChildOfClass("Humanoid")
	local animator = if humanoid then humanoid:FindFirstChildOfClass("Animator") else nil
	if animator then animator:Destroy() end
	local body = Commander.New(trooper.Model, nil)
	Commander.Snap(body, (Commander.POSES :: any)[spec.Pose])
	Commander.Step(body, 1 / 60)
	local gun = trooper.Gun
	if spec.Gun == "Gone" then
		bravoSquad.Loose(trooper, nil)
	elseif spec.Gun == "Flung" then
		bravoSquad.Loose(trooper, spec.At)
	elseif spec.Gun == "Slipping" and gun then
		local held = Commander.HandNow(body) * CFrame.Angles(-math.pi / 2, 0, 0)
		bravoSquad.Loose(trooper, body.Frame:ToObjectSpace(held * spec.At * gun.Grip:Inverse()))
	end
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
	local trooper = bravoSquad.New(entry.Index, field.Folder, hidden, true)
	if not trooper then return end
	shut(trooper, entry.Index)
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
	-- Shut in mid-fright: the face held still as the crystal took them.
	bravoFace.SetMood(entry.Index, "Scared")
	bravoFace.SetStill(entry.Index, true)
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
	-- The face inside strains with the blow.
	if entry.IsBravo and entry.Trooper then
		bravoFace.SetStill(index, false)
		bravoFace.SetMood(index, "Effort")
		entry.StrainUntil = field.Clock + Tune.STRAIN_SECONDS
	end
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

-- Crystal `entry`'s burst heard from where it stands (Tune.BURST_HEARD): a take and a pitch of its own, the last
-- voice let go under it.
local function hear(field: TField, entry: TCrystal, middle: Vector3)
	if field.Clock - field.HeardAt < Tune.BURST_HEARD then return end
	local takes = SoundsCore.FindTakes("Events", "CrystalGrow")
	if not takes or #takes == 0 then return end
	field.HeardAt = field.Clock
	local index = math.random(#takes)
	if #takes > 1 and index == field.HeardTake then index = index % #takes + 1 end
	field.HeardTake = index
	local speed = math.clamp(
		Tune.SPEED_AT_1 - Tune.SPEED_BY_SIZE * (entry.Spec.Size - 1),
		Tune.SPEED_MIN,
		Tune.SPEED_MAX
	) + (math.random() * 2 - 1) * Tune.SPEED_JITTER
	if math.abs(speed - field.HeardSpeed) < Tune.SPEED_APART then
		speed += if speed < field.HeardSpeed then -Tune.SPEED_APART else Tune.SPEED_APART
	end
	field.HeardSpeed = speed
	-- The one still fading is let go now: never more than two at once, and the older on its way out.
	local fading = field.Fading
	if fading then fading.Volume = 0 end
	local last = field.Voice
	field.Fading = if last and last.Parent then last else nil
	if last then
		field.FadingFrom, field.FadingAt = last.Volume, field.Clock
	end
	local voice = SoundsCore.PlayWorldSound(takes[index], middle)
	voice.PlaybackSpeed *= speed
	field.Voice = voice
end

-- Crystal `entry` breaks the sand: its sparkle and ring, chips of it thrown, the floor shouldered up round it.
local function burst(field: TField, entry: TCrystal)
	local feet = entry.Spec.At
	local middle = meteorPieces.MiddleOf(entry.Crystal)
	meteorFx.Grow(feet, middle)
	siegeFx.Chips(feet + Vector3.new(0, 2, 0), math.ceil(Tune.BURST_CHIPS * entry.Spec.Size), TutorialCore.VIOLET)
	-- The floor's colour just past its foot (a ray at its feet would find the crystal itself: shots land on it).
	local past = Vector3.new(TutorialCore.CRYSTAL_FOOT * entry.Spec.Size + 1, 6, 0)
	local _, normal, color = trexFx.FloorUnder(feet + past)
	trexFx.Burrow(feet, normal, color, Vector3.new(math.sin(entry.Spec.Yaw), 0, math.cos(entry.Spec.Yaw)))
	for _, item in entry.Crystal.Prisms do
		item.Flash = 1
	end
	hear(field, entry, middle)
end

-- Crystal `entry` lets go of its dead: its breath, a ring out over the floor and every prism flashing, its tick heard
-- (one at a time, as the mission's crystal's raise).
local function raise(field: TField, entry: TCrystal)
	local crystal = entry.Crystal
	local middle = meteorPieces.MiddleOf(crystal)
	meteorFx.Breath(middle, crystal.Tint)
	meteorFx.Sparkle(middle, 6)
	siegeFx.Wave(entry.Spec.At, Tune.RAISE_RING * entry.Spec.Size, 0.45, TutorialCore.VIOLET, 1.4, true)
	for _, item in crystal.Prisms do
		item.Flash = 1
	end
	whiten(entry, 1)
	if field.Clock - field.TickAt < Tune.RAISE_HEARD then return end
	field.TickAt = field.Clock
	SoundsCore.PlayWorldNamed("Events", "CrystalTick", middle)
end

-- The voice let go under the newest burst, fading out (Tune.VOICE_FADE).
local function stepFading(field: TField)
	local fading = field.Fading
	if not fading then return end
	local share = (field.Clock - field.FadingAt) / Tune.VOICE_FADE
	if share >= 1 or not fading.Parent then
		fading.Volume = 0
		field.Fading = nil
		return
	end
	fading.Volume = field.FadingFrom * (1 - share)
end

-- One frame of the field: each crystal's shine and jolts, the scan's ring passing, the four lighting.
function Field.Step(field: TField, dt: number)
	field.Clock += dt
	local clock = field.Clock
	for _, entry in field.Crystals do
		local strain = entry.StrainUntil
		if not strain or clock < strain then continue end
		entry.StrainUntil = nil
		bravoFace.SetMood(entry.Index, "Scared")
		bravoFace.SetStill(entry.Index, true)
	end
	bravoFace.Step()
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
		-- Raising: its fuse run down toward its raise, let go on it.
		local left, fuse = Tune.FOREVER, Tune.FOREVER
		local raiseAt, chargeFrom = entry.RaiseAt, entry.ChargeFrom
		if raiseAt and chargeFrom then
			if clock >= raiseAt then
				entry.RaiseAt, entry.ChargeFrom = nil, nil
				raise(field, entry)
			else
				local share = (clock - chargeFrom) / math.max(raiseAt - chargeFrom, 1e-3)
				left, fuse = Tune.RAISE_FUSE - (Tune.RAISE_FUSE - Tune.RAISE_LEFT) * share, Tune.RAISE_FUSE
				whiten(entry, Tune.WHITE_CHARGE * share * share)
			end
		end
		stepWhite(entry, dt)
		count = meteorPieces.Step(entry.Crystal, clock, dt, left, fuse, parts, frames, count)
	end
	if count > 0 then Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged) end
	if from and scanned > field.ScanSeconds then field.ScanFrom = nil end
	stepFading(field)
	raiseShard.Step(dt)
end

function Field.Destroy(field: TField)
	raiseShard.Clear()
	for _, entry in field.Crystals do
		-- Its white copies go with it: a crystal freed is used again.
		local whites = entry.Whites
		if whites then
			for _, white in whites do
				white:Destroy()
			end
		end
		meteorPieces.FreeCrystal(entry.Crystal)
	end
	field.Folder:Destroy()
	table.clear(field.Crystals)
	table.clear(field.ByPart)
end

return Field
