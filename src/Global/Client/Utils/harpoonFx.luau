-- The Harpoon Gun's shot as it is seen (VFX.md 73 has every layer and why): the air letting go at the muzzle, a copy of
-- the gun's own harpoon flying down the line with a streak and a wake of spray, the red line whipping out behind it from
-- the muzzle, a thunk through every body it reaches, the bodies it carries skewered on the shaft and dragged (each drawn
-- where the harpoon is: Bodies.Drive, since it outruns the crowd's packets), dust and chips kicked up under them, then
-- the head biting into the wall or the floor, the pile crushed onto it and the slam in beats (its ring, a crater of the
-- floor's chunks, bricks, a flash, a wet stain), the survivors dropped, and the harpoon torn out and reeled home into the
-- muzzle (Client/Utils/harpoonAction). Timed on HarpoonCore's numbers from the server's word (Weapons.Harpooned), so a
-- body is thrown onto the shaft and the slam lands as they are dealt.
-- The look is on templates at ReplicatedStorage.Effects.HarpoonFx, a place instance, not Rojo, made by
-- Assets/effects/harpoon (its README.md); a template the place lacks is skipped, so this ships before they are pasted.
-- No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local blasts = require(script.Parent.blasts)
local brokenFloor = require(script.Parent.brokenFloor)
local builtAhead = require(script.Parent.builtAhead)
local burstLayers = require(script.Parent.burstLayers)
local fxLater = require(script.Parent.fxLater)
local harpoonAction = require(script.Parent.harpoonAction)
local heldFx = require(script.Parent.heldFx)
local kitLayers = require(script.Parent.kitLayers)
local thrownPieces = require(script.Parent.thrownPieces)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local HarpoonCore = require(ReplicatedStorage.GlobalShared.Core.HarpoonCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local TData = require(ReplicatedStorage.Types.TData)

local harpoonFx = {}

type TLayers = kitLayers.TLayers

-- The bodies the harpoon goes through and carries, as the place draws them (AbilityController's Bodies leaf, which the
-- match's EnemiesController and the range's RangeController fill): where one stands (its ground frame, facing its own
-- +Z), its shape (chest height, height, half width) and whether it is a boss, and drawing it where a driver says.
export type TBodies = {
	GetCFrame: (id: number) -> CFrame?,
	Shape: (id: number) -> (vector?, boolean),
	Drive: (id: number, driver: (() -> CFrame?)?) -> (),
}
harpoonFx.Bodies = nil :: TBodies?
-- Called as the slam lands, with where and how far it reaches (the holder's view shakes by how near it is), and as a
-- shot of the local player's own goes through a body (its jolt).
harpoonFx.OnSlam = nil :: ((at: Vector3, radius: number, carried: number, isOwn: boolean) -> ())?
harpoonFx.OnThunk = nil :: ((at: Vector3, isOwn: boolean) -> ())?
-- A harpoon's other beats, for its sounds (Client/Utils/harpoonSounds through HarpoonController): this module plays
-- none, so its previews run with no bank. Fired at the muzzle; the first body taken onto the shaft (the drag starts);
-- the head stuck at the stop (the line and the drag end); torn out, with the seconds until it is home; home in the
-- muzzle; and gone, whether home or dropped with its holder.
harpoonFx.OnLaunch = nil :: ((harpoon: THarpoon, at: Vector3) -> ())?
harpoonFx.OnDrag = nil :: ((harpoon: THarpoon, at: Vector3) -> ())?
harpoonFx.OnBite = nil :: ((harpoon: THarpoon, at: Vector3) -> ())?
harpoonFx.OnRip = nil :: ((harpoon: THarpoon, at: Vector3, seconds: number) -> ())?
harpoonFx.OnSeat = nil :: ((harpoon: THarpoon, at: Vector3) -> ())?
harpoonFx.OnFinish = nil :: ((harpoon: THarpoon) -> ())?

local emit = burstLayers.Emit
local rollCount = burstLayers.Roll

local KIT = "HarpoonFx"
local HarpoonTune = HarpoonCore.Tune
local UP = Vector3.yAxis
local FLAT_XZ = Vector3.new(1, 0, 1)
local LIGHT_COLOR = Color3.fromRGB(196, 248, 240)
-- The gun's harpoon piece in its own units (make_harpoongun.py: the Harpoon group's box is 10 units long, its tip and
-- its eye where the line is tied given from the box's middle), so the copy's points come off its size.
local PIECE_UNITS = 10
local PIECE_TIP = Vector3.new(-5, 0.375, 0)
local PIECE_EYE = Vector3.new(2, -0.375, 0)
-- Where the two blades' outer points are across the shaft (the tall pair), for the streak's two ends.
local PIECE_BLADE = 2.5

local Tune = table.freeze({
	-- Counts a burst throws, by template and layer.
	LAUNCH = {
		Core = NumberRange.new(1, 1),
		Bars = NumberRange.new(3, 4),
		RingFat = NumberRange.new(1, 1),
		Spray = NumberRange.new(7, 10),
		Shade = NumberRange.new(3, 4),
		Mist = NumberRange.new(3, 5),
		Sparks = NumberRange.new(3, 5),
	},
	THUNK = {
		Core = NumberRange.new(1, 1),
		Bars = NumberRange.new(4, 6),
		DarkBars = NumberRange.new(2, 3),
		Sparks = NumberRange.new(5, 8),
		Spray = NumberRange.new(5, 8),
		Shade = NumberRange.new(2, 4),
		Chips = NumberRange.new(4, 7),
	},
	SINK_BURST = {
		Core = NumberRange.new(1, 1),
		Sparks = NumberRange.new(8, 12),
		Chips = NumberRange.new(6, 9),
		Puffs = NumberRange.new(3, 5),
	},
	RIP = { Chips = NumberRange.new(5, 8), Spray = NumberRange.new(4, 6), Puffs = NumberRange.new(2, 3) },
	SEAT = { Core = NumberRange.new(1, 1), Sparks = NumberRange.new(3, 5), Mist = NumberRange.new(1, 2) },
	-- The slam's burst in beats: its first frame's picture, then what the flash throws.
	SLAM_STAGES = {
		{
			At = 0,
			Layers = {
				Core = NumberRange.new(1, 1),
				Slit = NumberRange.new(4, 5),
				DarkSlit = NumberRange.new(1, 2),
				Rays = NumberRange.new(12, 15),
				DarkRays = NumberRange.new(4, 5),
			},
		},
		{
			At = 0.04,
			Layers = {
				Afterglow = NumberRange.new(1, 1),
				Streaks = NumberRange.new(10, 14),
				Splash = NumberRange.new(8, 11),
				SplashShade = NumberRange.new(3, 5),
				Body = NumberRange.new(4, 5),
			},
		},
		{
			At = 0.07,
			Layers = {
				Shell = NumberRange.new(9, 12),
				ShellShade = NumberRange.new(4, 5),
				Chips = NumberRange.new(12, 16),
				Pops = NumberRange.new(3, 4),
			},
		},
		{
			At = 0.1,
			Layers = {
				Glints = NumberRange.new(5, 7),
				Puffs = NumberRange.new(6, 8),
				Mist = NumberRange.new(3, 5),
				Stain = NumberRange.new(1, 1),
			},
		},
	},
	RING = {
		Under = NumberRange.new(1, 1),
		Wash = NumberRange.new(1, 1),
		Shock = NumberRange.new(1, 1),
		Echo = NumberRange.new(1, 1),
	},
	RING_CRUMBS = { Pixels = NumberRange.new(1, 2), Shade = NumberRange.new(0, 1) },
	DUST_FLAT = { Dust = NumberRange.new(1, 1) },
	-- The slam's Slam and Ring are drawn for SLAM_DRAWN studs (the generator's) and grown to its reach. Its ring leaves
	-- RING_AT after the flash, the floor breaks at FLOOR_AT, DUST_PUFFS puffs of dust go flat at DUST_AT, the ring ends
	-- as pixels at CRUMBS_AT.
	SLAM_DRAWN = 14,
	RING_AT = 0.04,
	FLOOR_AT = 0.06,
	DUST_AT = 0.08,
	DUST_PUFFS = 9,
	CRUMBS_AT = 0.34,
	FLOOR_HEIGHT = 0.12,
	-- A wake, and the dust under a dragged pile: particles a second, by the pile's size.
	WAKE_RATE = 40,
	DRAG_RATE = 26,
	DRAG_RATE_PER_BODY = 8,
	-- The flying harpoon is FLY_SCALE times the gun's own, so it reads at range; from first person it grows to that over
	-- its first GROW studs from the muzzle (and back as it comes home). It turns ROLL radians a second about its line.
	FLY_SCALE = 1.5,
	GROW = 6,
	ROLL = 3,
	-- Its head bites SINK studs into what stopped it, and shivers about its point (SHIVER radians, a swing
	-- SHIVER_SWING seconds long, gone over SHIVER_FADE).
	SINK = 0.5,
	SHIVER = math.rad(5),
	SHIVER_SWING = 0.05,
	SHIVER_FADE = 0.2,
	-- A body reached is thrown onto the shaft over CATCH_EASE, riding there leaning LEAN back off it, wobbling WOBBLE
	-- about it at WOBBLE_RATE. At the stop the pile is crushed onto the head over HarpoonCore's CRUSH (each next body CRUSH_SLOT
	-- behind the one before instead of HarpoonCore's SLOT, the first CRUSH_BACK behind the tip), then each survivor
	-- drops to its feet over DROP and is given back. At most THUNKS bursts a shot.
	CATCH_EASE = 0.07,
	LEAN = math.rad(32),
	WOBBLE = math.rad(7),
	WOBBLE_RATE = 13,
	CRUSH_BACK = 1.2,
	CRUSH_SLOT = 1.1,
	DROP = 0.22,
	THUNKS = 6,
	-- A body killed on the shaft is thrown on ahead of it: a small blast this far behind its chest (blasts).
	THROW_BEHIND = 1.4,
	THROW_RADIUS = 3,
	-- The line: SEGMENTS Beams from the muzzle to the eye. It whips out behind the harpoon in a wave WHIP studs at its
	-- widest, WHIP_WAVES along it, dying over WHIP_FADE; while the harpoon drags it hums HUM studs at HUM_RATE. When the
	-- harpoon stops the line runs on and goes slack, SLACK of its length at most, easing in over SLACK_IN, and the reel
	-- takes it taut again over SLACK_OUT as it is torn out (the user, 2026-12-06: curved in a snap and made straight in
	-- another, it read as a glitch). In first person its near end is CLOSE_WIDTH wide.
	SEGMENTS = 14,
	WHIP = 0.9,
	WHIP_WAVES = 2.5,
	WHIP_FADE = 0.35,
	HUM = 0.06,
	HUM_RATE = 70,
	SLACK = 0.045,
	SLACK_IN = 0.12,
	SLACK_OUT = 0.1,
	CLOSE_WIDTH = 0.05,
	-- The floor the slam breaks: a crater CRATER studs round the stop and CRATER_PER_BODY more for each body it carried
	-- (at most CRATER_MOST), standing CRATER_HOLD (at a shot every 0.6 s a crater of its whole reach filled the floor
	-- round the holder with rubble); bricks thrown
	-- BRICKS_THROWN (more for each body on the pile), BRICK_OUT and BRICK_LIFT studs a second. At most SLABS and BRICKS
	-- out at once, none for a slam over SLAB_RANGE studs from the camera.
	CRATER = 3,
	CRATER_PER_BODY = 0.8,
	CRATER_MOST = 8,
	CRATER_HOLD = 0.8,
	SLABS = 120,
	SLAB_RANGE = 140,
	BRICKS = 30,
	BRICKS_THROWN = NumberRange.new(6, 9),
	BRICKS_PER_BODY = 1,
	BRICK_OUT = NumberRange.new(10, 26),
	BRICK_LIFT = NumberRange.new(22, 40),
	FLOOR_COLOR = Color3.fromRGB(150, 150, 150),
	-- The slam's light: this bright (more for each body on the pile), this far, gone in LIGHT_SECONDS; none past
	-- LIGHT_REACH from the camera.
	LIGHT_BRIGHTNESS = 0.43,
	LIGHT_PER_BODY = 0.15,
	LIGHT_RANGE = 30,
	LIGHT_SECONDS = 0.4,
	LIGHT_UP = 3,
	LIGHT_REACH = 120,
	-- First person draws the launch at this size.
	CLOSE_SCALE = 0.3,
})
harpoonFx.Tune = Tune

-- A body on the shaft: its id, its place on it (1 the first taken), when it was taken and where it stood then, the
-- floor it walked on, its chest height, and a seed for its wobble.
type THeld = { Id: number, Slot: number, CaughtAt: number, From: CFrame, Floor: number, Chest: number, Seed: number }

-- One harpoon out, on heldFx.Now: its holder and the tool it left, the line it flies (the head it left from, its unit way
-- and how far out it stops, as the server said or this client's own guess until then; where it stops and the way it is
-- drawn flying from the muzzle there, kept from those), its speed, the bodies on its line and how far out each is (the
-- next yet to be reached), when it was fired, where its tip started (the muzzle's harpoon), the drawn harpoon's scale at
-- the muzzle, the bodies it carries, and its beats once known.
-- A copy of the gun's harpoon to fly (its streak's two ends on the blades, the eye the line is tied to, the streak), and
-- the piece it was cloned from: copies are kept for the next shot of the same piece.
-- Size is the copy's size as made: a spare comes back at the size it was last drawn, so its part's Size is never it.
type TCopy = { Part: BasePart, Eye: Attachment, Streak: Trail?, Source: BasePart, Size: Vector3 }

-- The line: SEGMENTS Beams joining SEGMENTS + 1 Attachments, kept for the next shot, its template's width, and whether
-- its Beams are shown.
type TLine = { Beams: { Beam }, Ends: { Attachment }, Width: number, IsShown: boolean }

type THarpoon = {
	Holder: Model,
	Tool: Tool?,
	Gun: TData.TGun,
	IsOwn: boolean,
	Muzzle: () -> Attachment?,
	Origin: Vector3,
	Way: Vector3,
	Stop: number,
	StopAt: Vector3,
	DrawnWay: Vector3,
	Speed: number,
	First: number?,
	Ids: { number },
	Alongs: { number },
	Next: number,
	-- The tool's own pieces follow this shot of it (harpoonAction).
	Shot: number,
	-- How far out the drawn tip is this frame (advanceTip).
	Drawn: number,
	Thunks: number,
	StartAt: number,
	Start: Vector3,
	StartMuzzle: Vector3,
	NearScale: number,
	Heap: { THeld },
	SlamAt: number?,
	HasSlammed: boolean,
	HasRipped: boolean,
	RipAt: number,
	ArriveAt: number,
	IsDone: boolean,
	-- Drawn: the harpoon's copy (kept for the next shot), its wake and the dust under its pile, and the line.
	Copy: TCopy?,
	Size: Vector3,
	Wake: TLayers?,
	Drag: TLayers?,
	Line: TLine?,
}

local kit = heldFx.Kit(kitLayers.New({ Stain = true, Under = true, Wash = true, Shock = true, Echo = true }))
local slabs = brokenFloor.NewPool("HarpoonSlabs", Tune.SLABS)
local bricks = thrownPieces.NewPool("HarpoonBricks", Tune.BRICKS)
bricks.Landed = thrownPieces.BrickLanded
local rubble: { BasePart } = {}
local debris: { BasePart } = {}
local harpoons: { THarpoon } = {}
-- The wakes and the dust under dragged piles, kept for the next harpoon: each copy's emitters are the kit's for good
-- (kitLayers.CopyOf), so they are never made one a shot.
local spareWakes: { TLayers } = {}
local spareDrags: { TLayers } = {}
-- Copies of each harpoon piece and lines, kept for the next shot: a shot of each would make and destroy some thirty
-- Instances.
local spareCopies: { [BasePart]: { TCopy } } = {}
local spareLines: { TLine } = {}
local laters: fxLater.TCalls = {}
local light: PointLight? = nil
local lightHolder: Attachment? = nil
local lightFrom, lightPeak = 0, 0
local random = Random.new()
-- The lobby's world: in the lobby the range's floor and walls are what a slam lands on and breaks.
local lobbyParams: RaycastParams? = nil

local function later(delay: number, run: () -> ())
	fxLater.Add(laters, heldFx.Now() + delay, run)
end

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local folder = if effects then effects:FindFirstChild(KIT) else nil
	kit.Templates = folder
	return folder
end

local function template(name: string): Instance?
	local folder = templates()
	return if folder then folder:FindFirstChild(name) else nil
end

-- A copy of template `name` placed at `at` (+Y along `up`), grown to `size`, or nil when the place lacks it.
local function place(name: string, at: Vector3, up: Vector3?, size: number?): TLayers?
	if not template(name) then return nil end
	return kitLayers.PlaceSized(kit, name, size or 1, at, up)
end

local function burst(name: string, counts: { [string]: NumberRange }, at: Vector3, up: Vector3?, size: number?)
	local layers = place(name, at, up, size)
	if not layers then return end
	for layer, range in counts do
		emit(layers, layer, rollCount(range))
	end
end

-- The kit's parts under folder `name`, in name order, kept in `into` once found (empty while the place lacks them).
local function partsOf(name: string, into: { BasePart }): { BasePart }
	if #into > 0 and into[1].Parent then return into end
	table.clear(into)
	local found = template(name)
	if not found then return into end
	for _, child in found:GetChildren() do
		if child:IsA("BasePart") then into[#into + 1] = child end
	end
	table.sort(into, function(a, b)
		return a.Name < b.Name
	end)
	return into
end

-- What a harpoon stops on and a slam breaks: the arena in a match (sightCast's own: nil), the lobby's world in the
-- lobby (the range's floor and walls).
function harpoonFx.CastParams(): RaycastParams?
	if Workspace:FindFirstChild("Arena") then return nil end
	if lobbyParams then return lobbyParams end
	local lobby = Workspace:FindFirstChild("Lobby")
	if not lobby then return nil end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { lobby }
	lobbyParams = params
	return params
end

-- The floor under `at` within the slam's DROP and its colour, or `at` itself and a grey.
local function floorUnder(at: Vector3): (Vector3, Color3)
	local hit = sightCast(at + UP, -UP * (HarpoonTune.DROP + 1), harpoonFx.CastParams())
	if not hit then return at, Tune.FLOOR_COLOR end
	local part = hit.Instance
	return hit.Position, if part:IsA("BasePart") and not part:IsA("Terrain") then part.Color else Tune.FLOOR_COLOR
end

local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- ================================================================ The line it flies

-- How far out the tip is at `now` on the server's beats (studs along the line from the head).
local function dealtTip(harpoon: THarpoon, now: number): number
	return HarpoonCore.TipAt(now - harpoon.StartAt, harpoon.First, harpoon.Speed, harpoon.Stop)
end

-- The drawn tip this frame, kept in Drawn: the dealt one, but never back. The shooter's own harpoon flies ahead of the
-- server's word on the bodies it meets; told late, it stalls where it is until the dealt tip catches it up (a hitch on
-- the impact) rather than jumping back.
local function advanceTip(harpoon: THarpoon, now: number)
	harpoon.Drawn = math.max(dealtTip(harpoon, now), harpoon.Drawn)
end

-- The drawn point `along` studs out: from the muzzle's harpoon to the stop, so it leaves the gun and lands where it is
-- dealt.
local function pointAt(harpoon: THarpoon, along: number): Vector3
	local share = if harpoon.Stop > 1e-3 then math.clamp(along / harpoon.Stop, 0, 1) else 1
	return harpoon.Start + (harpoon.StopAt - harpoon.Start) * share
end

-- Where `harpoon` stops and the way it is drawn flying there, from its line as last told.
local function aim(harpoon: THarpoon)
	harpoon.StopAt = harpoon.Origin + harpoon.Way * harpoon.Stop
	local offset = harpoon.StopAt - harpoon.Start
	harpoon.DrawnWay = if offset.Magnitude > 1e-3 then offset.Unit else harpoon.Way
end

-- A spare copy of the rated template `name` (its emitters off), or a new one; nil while the place lacks it.
local function takeRated(name: string, spares: { TLayers }): TLayers?
	local spare = table.remove(spares)
	if spare then return spare end
	local found = template(name)
	if not found then return nil end
	return kitLayers.CopyOf(kit, found)
end

-- `layers` back with `spares`, its emitters off, on the Terrain.
local function giveRated(layers: TLayers?, spares: { TLayers })
	if not layers then return end
	for _, emitter in layers.Emitters do
		emitter.Enabled = false
	end
	layers.Attachment.Parent = Workspace.Terrain
	spares[#spares + 1] = layers
end

-- ================================================================ The harpoon's copy

-- The piece a copy is made from: the held tool's own harpoon (at its size), or the gun's model's grown to its Length
-- when the tool has none, and that growth; nil with neither.
local function sourceOf(harpoon: THarpoon): (BasePart?, number)
	local tool = harpoon.Tool
	local body = if tool then harpoonAction.Harpoon(tool) else nil
	if body then return body, 1 end
	local model = GunsCore.GetModel(harpoon.Gun)
	local frame = if model then model.PrimaryPart else nil
	local source = if model then model:FindFirstChild("Harpoon") else nil
	local piece = if source and source:IsA("Model") then source.PrimaryPart else nil
	if not piece or not frame then return nil, 1 end
	return piece, harpoon.Gun.Length / frame.Size.X
end

-- A copy of `source` (its own mesh and paint) grown `scale`, its Attachments and joints gone, with its eye and its
-- streak on the blades; a spare one when there is.
local function takeCopy(source: BasePart, scale: number): TCopy
	local spares = spareCopies[source]
	local spare = if spares then table.remove(spares) else nil
	if spare then return spare end

	local part = source:Clone()
	for _, child in part:GetChildren() do
		if child:IsA("Attachment") or child:IsA("JointInstance") then child:Destroy() end
	end
	part.Size *= scale
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 0
	part.LocalTransparencyModifier = 0
	part.Name = "Harpoon"
	local unit = part.Size.X / PIECE_UNITS
	local eye = Instance.new("Attachment")
	eye.Name = "Eye"
	eye.Parent = part
	local streak: Trail? = nil
	local streakTemplate = template("Streak")
	if streakTemplate and streakTemplate:IsA("Trail") then
		local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
		top.Position = (PIECE_TIP + Vector3.new(2, PIECE_BLADE, 0)) * unit
		bottom.Position = (PIECE_TIP + Vector3.new(2, -PIECE_BLADE, 0)) * unit
		top.Parent = part
		bottom.Parent = part
		local made = streakTemplate:Clone()
		made.Attachment0 = top
		made.Attachment1 = bottom
		made.Parent = part
		streak = made
	end
	return { Part = part, Eye = eye, Streak = streak, Source = source, Size = part.Size }
end

local function giveCopy(copy: TCopy?)
	if not copy then return end
	-- Its piece already gone (its tool put away while it flew): nothing will clone it again.
	if not copy.Source.Parent then
		copy.Part:Destroy()
		return
	end
	local streak = copy.Streak
	if streak then streak.Enabled = false end
	copy.Part.Parent = nil
	local spares = spareCopies[copy.Source]
	if not spares then
		spares = {}
		spareCopies[copy.Source] = spares
		-- A piece gone (its tool put away) takes its spares with it.
		copy.Source.Destroying:Once(function()
			for _, kept in spareCopies[copy.Source] do
				kept.Part:Destroy()
			end
			spareCopies[copy.Source] = nil
		end)
	end
	spares[#spares + 1] = copy
end

-- The copy's frame with its tip at `tip` pointing along `way`, `scale` times the gun's own size, rolled `roll`
-- about its line. The piece's -X is its point.
local function copyFrame(harpoon: THarpoon, tip: Vector3, way: Vector3, scale: number, roll: number): CFrame
	local unit = harpoon.Size.X / PIECE_UNITS * scale
	local side = way:Cross(UP)
	if side.Magnitude < 1e-3 then side = way:Cross(Vector3.xAxis) end
	local up = side.Unit:Cross(way).Unit
	local frame = CFrame.fromMatrix(Vector3.zero, -way, up) * CFrame.Angles(roll, 0, 0)
	return frame + (tip - frame:VectorToWorldSpace(PIECE_TIP * unit))
end

-- The copy, its wake and its eye for the line, drawn from the muzzle's harpoon at its size there.
local function launchCopy(harpoon: THarpoon)
	local source, scale = sourceOf(harpoon)
	if not source then return end
	local copy = takeCopy(source, scale)
	harpoon.Copy = copy
	harpoon.Size = copy.Size
	local part = copy.Part
	-- Its size is the drawn one: stepCopy grows it from the gun's own (scale 1) to FLY_SCALE.
	part.Size = harpoon.Size * harpoon.NearScale
	copy.Eye.Position = PIECE_EYE * (harpoon.Size.X / PIECE_UNITS * harpoon.NearScale)
	part.CFrame = copyFrame(harpoon, harpoon.Start, harpoon.DrawnWay, harpoon.NearScale, 0)
	part.Parent = Workspace.Terrain
	local streak = copy.Streak
	if streak then
		streak:Clear()
		streak.Enabled = true
	end

	local unit = harpoon.Size.X / PIECE_UNITS
	local wake = takeRated("Wake", spareWakes)
	if wake then
		wake.Attachment.Parent = part
		wake.Attachment.Position = PIECE_TIP * unit * 0.6
		for _, emitter in wake.Emitters do
			emitter.Rate = Tune.WAKE_RATE * (if emitter.Name == "Mist" then 0.4 else 1)
			emitter.Enabled = true
		end
		harpoon.Wake = wake
	end
end

-- ================================================================ The line

-- The line's SEGMENTS Beams from the muzzle to the eye, on Attachments this module places along it (stepLine puts the
-- first Beam's start on the muzzle itself); a spare one when there is, nil while the place lacks the template. It comes
-- hidden until stepLine lays it: a spare's ends are where its last shot left them, its first at the world's origin.
local function takeLine(): TLine?
	local spare = table.remove(spareLines)
	if spare then return spare end

	local found = template("Line")
	if not found or not found:IsA("Beam") then return nil end
	local ends = table.create(Tune.SEGMENTS + 1)
	for index = 1, Tune.SEGMENTS + 1 do
		local attachment = Instance.new("Attachment")
		attachment.Parent = Workspace.Terrain
		ends[index] = attachment
	end
	local beams = table.create(Tune.SEGMENTS)
	for index = 1, Tune.SEGMENTS do
		local beam = found:Clone()
		beam.Enabled = false
		beam.Attachment0 = ends[index]
		beam.Attachment1 = ends[index + 1]
		beam.Parent = Workspace.Terrain
		beams[index] = beam
	end
	return { Beams = beams, Ends = ends, Width = found.Width0, IsShown = false }
end

-- `line` hidden and kept, its first Beam back on its own start at its own width (first person thins it).
local function giveLine(line: TLine?)
	if not line then return end
	for _, beam in line.Beams do
		beam.Enabled = false
	end
	local first = line.Beams[1]
	first.Attachment0 = line.Ends[1]
	first.Width0 = line.Width
	line.IsShown = false
	spareLines[#spareLines + 1] = line
end

-- The line from the muzzle to the eye at `now`: whipping out behind the harpoon as it leaves, humming while it drags,
-- sagging once it has stopped, taut again as it is reeled in.
local function stepLine(harpoon: THarpoon, now: number, eyeAt: Vector3, isReeling: boolean)
	local line = harpoon.Line
	if not line then return end
	local ends = line.Ends
	local firstBeam = line.Beams[1]
	local muzzle = harpoon.Muzzle()
	local from = if muzzle then muzzle.WorldPosition else harpoon.Start
	-- The first Beam starts on the muzzle itself when there is one, so the line never trails the gun.
	if muzzle then
		if firstBeam.Attachment0 ~= muzzle then firstBeam.Attachment0 = muzzle end
	else
		if firstBeam.Attachment0 ~= ends[1] then firstBeam.Attachment0 = ends[1] end
		ends[1].WorldPosition = from
	end

	local span = eyeAt - from
	local length = span.Magnitude
	local way = if length > 1e-3 then span / length else harpoon.Way
	local side = way:Cross(UP)
	side = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis
	local lift = side:Cross(way)
	local age = now - harpoon.StartAt
	local whip = Tune.WHIP * math.max(1 - age / Tune.WHIP_FADE, 0) ^ 2
	local slamAt = harpoon.SlamAt
	local isStopped = slamAt ~= nil and now >= slamAt
	local sag = 0
	if slamAt and isStopped then
		local slack = ease((now - slamAt) / Tune.SLACK_IN)
		local taut = if isReeling then ease((now - harpoon.RipAt) / Tune.SLACK_OUT) else 0
		sag = Tune.SLACK * length * slack * (1 - taut)
	end
	local hum = if not isStopped and harpoon.First and harpoon.Drawn > (harpoon.First :: number) then Tune.HUM else 0

	for index = 2, Tune.SEGMENTS do
		local s = (index - 1) / Tune.SEGMENTS
		local bulge = math.sin(s * math.pi)
		local wave = math.sin((s * Tune.WHIP_WAVES - age * 9) * 2 * math.pi) * whip * s * (1 - s) * 4
		local buzz = math.sin(now * Tune.HUM_RATE + s * 17) * hum * bulge
		ends[index].WorldPosition = from + span * s + side * wave + lift * buzz - UP * (sag * bulge)
	end
	ends[Tune.SEGMENTS + 1].WorldPosition = eyeAt
	if not line.IsShown then
		line.IsShown = true
		for _, beam in line.Beams do
			beam.Enabled = true
		end
	end

	-- From the eye a rope thins toward the camera's near end in first person, where its true width would fill the view.
	if harpoon.NearScale < 1 and firstBeam.Width0 ~= Tune.CLOSE_WIDTH then firstBeam.Width0 = Tune.CLOSE_WIDTH end
end

-- ================================================================ Bodies on the shaft

-- Where a body on the shaft is drawn: its chest on the line, leaning back off it as it is dragged (feet trailing, the
-- face to the gun), wobbling; crushed onto the head at the stop, then dropped back onto its feet.
local function heldFrame(harpoon: THarpoon, held: THeld, now: number): CFrame?
	local flat = harpoon.DrawnWay * FLAT_XZ
	flat = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis
	local slamAt = harpoon.SlamAt
	local back = HarpoonCore.SlotBack(held.Slot)
	if slamAt and now >= slamAt then
		local crushed = Tune.CRUSH_BACK + Tune.CRUSH_SLOT * (held.Slot - 1)
		back += (crushed - back) * ease((now - slamAt) / HarpoonTune.CRUSH)
	end
	local chest = pointAt(harpoon, math.max(harpoon.Drawn - back, 0))

	local t = now - held.CaughtAt
	local lean = Tune.LEAN + math.sin(t * Tune.WOBBLE_RATE + held.Seed) * Tune.WOBBLE
	local roll = math.sin(t * Tune.WOBBLE_RATE * 0.7 + held.Seed * 2) * Tune.WOBBLE
	local front = -flat
	local up = (UP * math.cos(lean) + flat * math.sin(lean)).Unit
	local face = (front * math.cos(lean) + UP * math.sin(lean)).Unit
	local feet = chest - up * held.Chest
	-- Never through the floor it walked on: a line near the floor lifts the body onto it.
	if feet.Y < held.Floor then
		chest += UP * (held.Floor - feet.Y)
		feet = chest - up * held.Chest
	end
	local frame = CFrame.fromMatrix(feet, up:Cross(face), up, face) * CFrame.Angles(0, roll, 0)

	-- Dropped back onto its feet once the pile is crushed: upright where it fell.
	if slamAt and now >= slamAt + HarpoonTune.CRUSH then
		local share = ease((now - slamAt - HarpoonTune.CRUSH) / Tune.DROP)
		local stood = CFrame.lookAlong(Vector3.new(feet.X, held.Floor, feet.Z), front)
		-- A rig faces its own +Z: lookAlong faces -Z, so it is turned half round.
		stood *= CFrame.Angles(0, math.pi, 0)
		frame = frame:Lerp(stood, share)
	end

	-- Thrown onto the shaft from where it stood.
	local catch = t / Tune.CATCH_EASE
	if catch < 1 then frame = held.From:Lerp(frame, ease(catch)) end
	return frame
end

-- The bodies on the line the tip has reached by `now`: each goes through with a thunk, and the first Most that this
-- client draws ride the shaft.
local function reach(harpoon: THarpoon, now: number)
	local bodies = harpoonFx.Bodies
	if not bodies then return end
	local way = harpoon.DrawnWay
	local most = HarpoonCore.Most(harpoon.Gun)
	while harpoon.Next <= #harpoon.Ids and harpoon.Alongs[harpoon.Next] <= harpoon.Drawn do
		local id = harpoon.Ids[harpoon.Next]
		harpoon.Next += 1
		local at = bodies.GetCFrame(id)
		if not at then continue end
		local shape, isBoss = bodies.Shape(id)
		local chestHeight = if shape then shape.x else 2.5
		local chest = at.Position + UP * chestHeight
		if harpoon.Thunks < Tune.THUNKS then
			harpoon.Thunks += 1
			burst("Thunk", Tune.THUNK, chest, way)
			local thunked = harpoonFx.OnThunk
			if thunked then thunked(chest, harpoon.IsOwn) end
		end
		-- What it kills on the shaft is thrown on ahead of it.
		blasts.Add(chest - way * Tune.THROW_BEHIND, Tune.THROW_RADIUS)
		if isBoss or #harpoon.Heap >= most then continue end

		local held: THeld = {
			Id = id,
			Slot = #harpoon.Heap + 1,
			CaughtAt = now,
			From = at,
			Floor = at.Position.Y,
			Chest = chestHeight,
			Seed = random:NextNumber(0, 6.28),
		}
		harpoon.Heap[#harpoon.Heap + 1] = held
		local dragged = harpoonFx.OnDrag
		if dragged and #harpoon.Heap == 1 then dragged(harpoon, at.Position) end
		bodies.Drive(id, function()
			return heldFrame(harpoon, held, heldFx.Now())
		end)
	end
end

-- Every body on the shaft given back to the place.
local function letGo(harpoon: THarpoon)
	local bodies = harpoonFx.Bodies
	for _, held in harpoon.Heap do
		if bodies then bodies.Drive(held.Id, nil) end
	end
	table.clear(harpoon.Heap)
end

-- ================================================================ The slam

local function flash(at: Vector3, strength: number)
	local made, holder = light, lightHolder
	if not made or not holder then
		holder = Instance.new("Attachment")
		holder.Name = "HarpoonLight"
		holder.Parent = Workspace.Terrain
		made = Instance.new("PointLight")
		made.Shadows = false
		made.Color = LIGHT_COLOR
		made.Parent = holder
		light, lightHolder = made, holder
	end
	holder.WorldPosition = at + UP * Tune.LIGHT_UP
	made.Range = Tune.LIGHT_RANGE
	-- A flash: never over 0.8 however many bodies it carried (VFX.md 86).
	local peak = math.min(Tune.LIGHT_BRIGHTNESS * strength, 0.8)
	made.Brightness = peak
	made.Enabled = true
	lightFrom, lightPeak = heldFx.Now(), peak
end

-- The floor broken round the stop: a crater of its own chunks, and bricks thrown out of it, more for a bigger pile.
local function breakFloor(at: Vector3, color: Color3, carried: number, way: Vector3)
	local distance = (at - Workspace.CurrentCamera.CFrame.Position).Magnitude
	local params = harpoonFx.CastParams()
	local thrown = partsOf("Debris", debris)
	if #thrown > 0 then
		bricks.FloorParams = params
		local wanted = rollCount(Tune.BRICKS_THROWN) + Tune.BRICKS_PER_BODY * carried
		local flat = way * FLAT_XZ
		flat = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis
		for _ = 1, thrownPieces.Allowed(bricks, wanted, distance) do
			local angle = random:NextNumber(0, 2 * math.pi)
			local out = (Vector3.new(math.cos(angle), 0, math.sin(angle)) + flat * 0.6).Unit
			thrownPieces.Throw(
				bricks,
				thrown[random:NextInteger(1, #thrown)],
				color,
				at + out * random:NextNumber(0, 1.5) + UP * 0.6,
				out * random:NextNumber(Tune.BRICK_OUT.Min, Tune.BRICK_OUT.Max)
					+ UP * random:NextNumber(Tune.BRICK_LIFT.Min, Tune.BRICK_LIFT.Max),
				at.Y
			)
		end
	end

	local chunks = partsOf("Rubble", rubble)
	if #chunks == 0 or distance > Tune.SLAB_RANGE then return end
	slabs.Params = params
	brokenFloor.Crater(
		slabs,
		chunks,
		at,
		color,
		math.min(Tune.CRATER + Tune.CRATER_PER_BODY * carried, Tune.CRATER_MOST),
		Tune.CRATER_HOLD
	)
end

-- The pile crushed onto the head at the stop: the head bites in, then the slam in beats sized to its reach.
local function slam(harpoon: THarpoon)
	local stopAt = harpoon.StopAt
	local way = harpoon.DrawnWay
	local carried = #harpoon.Heap
	local radius = HarpoonCore.Slam(harpoon.Gun, carried)
	local floor, color = floorUnder(stopAt)
	local size = radius / Tune.SLAM_DRAWN
	burst("Sink", Tune.SINK_BURST, stopAt, -way)
	blasts.Add(floor + UP * 1.5, radius)

	for _, stage in Tune.SLAM_STAGES do
		if stage.At == 0 then
			burst("Slam", stage.Layers, floor, UP, size)
		else
			later(stage.At, function()
				burst("Slam", stage.Layers, floor, UP, size)
			end)
		end
	end
	if (floor - Workspace.CurrentCamera.CFrame.Position).Magnitude <= Tune.LIGHT_REACH then
		flash(floor, 1 + Tune.LIGHT_PER_BODY * carried)
	end
	later(Tune.RING_AT, function()
		burst("Ring", Tune.RING, floor + UP * Tune.FLOOR_HEIGHT, UP, size)
	end)
	later(Tune.FLOOR_AT, function()
		breakFloor(floor, color, carried, way)
	end)
	later(Tune.DUST_AT, function()
		for index = 1, Tune.DUST_PUFFS do
			local angle = (index + random:NextNumber()) / Tune.DUST_PUFFS * 2 * math.pi
			burst("DustFlat", Tune.DUST_FLAT, floor + UP * 0.9, Vector3.new(math.cos(angle), 0.05, math.sin(angle)))
		end
	end)
	later(Tune.CRUMBS_AT, function()
		local half = radius * 0.7071
		for edge = 0, 3 do
			for step = -1, 1 do
				local along = step * half * 0.62 + random:NextNumber(-0.6, 0.6)
				local offset = if edge == 0
					then Vector3.new(along, 0, half)
					elseif edge == 1 then Vector3.new(along, 0, -half)
					elseif edge == 2 then Vector3.new(half, 0, along)
					else Vector3.new(-half, 0, along)
				burst("RingCrumbs", Tune.RING_CRUMBS, floor + offset + UP * 0.3, UP)
			end
		end
	end)

	local slammed = harpoonFx.OnSlam
	if slammed then slammed(floor, radius, carried, harpoon.IsOwn) end
end

-- ================================================================ A harpoon's frame

-- The drawn copy at `now`: flying out, stuck and shivering, coming home. Returns where its eye is (the line's end).
local function stepCopy(harpoon: THarpoon, now: number): Vector3?
	local copy = harpoon.Copy
	if not copy then return nil end
	local part = copy.Part
	local way = harpoon.DrawnWay
	local roll = (now - harpoon.StartAt) * Tune.ROLL
	local tip: Vector3
	local slamAt = harpoon.SlamAt
	if harpoon.HasRipped then
		local share = math.clamp((now - harpoon.RipAt) / math.max(harpoon.ArriveAt - harpoon.RipAt, 1e-3), 0, 1)
		local stuck = pointAt(harpoon, harpoon.Stop) + way * Tune.SINK
		local muzzle = harpoon.Muzzle()
		local home = harpoon.Start
		if muzzle then
			-- Home is where the muzzle is now, the harpoon's own length ahead of it, as it was when fired.
			home = muzzle.WorldPosition + (harpoon.Start - harpoon.StartMuzzle)
		end
		tip = stuck:Lerp(home, share * share)
	elseif slamAt and now >= slamAt then
		tip = pointAt(harpoon, harpoon.Stop) + way * Tune.SINK
		local shiver = Tune.SHIVER * math.max(1 - (now - slamAt) / Tune.SHIVER_FADE, 0)
		roll = (slamAt - harpoon.StartAt) * Tune.ROLL
		way = (way + way:Cross(UP) * math.sin((now - slamAt) / Tune.SHIVER_SWING * math.pi) * shiver).Unit
	else
		tip = pointAt(harpoon, harpoon.Drawn)
	end

	-- From first person it grows out of the gun's small one and shrinks back into it.
	local out = (tip - harpoon.Start).Magnitude
	local scale = harpoon.NearScale + (Tune.FLY_SCALE - harpoon.NearScale) * math.clamp(out / Tune.GROW, 0, 1)
	local size = harpoon.Size * scale
	if part.Size ~= size then
		part.Size = size
		copy.Eye.Position = PIECE_EYE * (harpoon.Size.X / PIECE_UNITS * scale)
	end
	part.CFrame = copyFrame(harpoon, tip, way, scale, roll)
	return copy.Eye.WorldPosition
end

local function stepHarpoon(harpoon: THarpoon, now: number): boolean
	advanceTip(harpoon, now)
	reach(harpoon, now)
	local tip = harpoon.Drawn
	if not harpoon.SlamAt and dealtTip(harpoon, now) >= harpoon.Stop then
		harpoon.SlamAt = now
		-- On HarpoonCore's beats, so the harpoon is home when the server takes the next shot (HomeAfter).
		harpoon.RipAt = now + HarpoonTune.CRUSH + HarpoonTune.HOLD
		harpoon.ArriveAt = harpoon.RipAt + HarpoonCore.ReturnTime(harpoon.Stop)
		local bit = harpoonFx.OnBite
		if bit then bit(harpoon, pointAt(harpoon, harpoon.Stop)) end
		local tool = harpoon.Tool
		if tool then harpoonAction.Retime(tool, harpoon.Shot, harpoon.ArriveAt + HarpoonTune.SEAT) end
		local wake = harpoon.Wake
		if wake then
			for _, emitter in wake.Emitters do
				emitter.Enabled = false
			end
		end
		giveRated(harpoon.Drag, spareDrags)
		harpoon.Drag = nil
	end
	local slamAt = harpoon.SlamAt
	if slamAt and not harpoon.HasSlammed and now >= slamAt + HarpoonTune.CRUSH then
		harpoon.HasSlammed = true
		slam(harpoon)
	end
	if slamAt and now >= slamAt + HarpoonTune.CRUSH + Tune.DROP and #harpoon.Heap > 0 then letGo(harpoon) end
	if slamAt and not harpoon.HasRipped and now >= harpoon.RipAt then
		harpoon.HasRipped = true
		burst("Rip", Tune.RIP, pointAt(harpoon, harpoon.Stop), -harpoon.DrawnWay)
		local ripped = harpoonFx.OnRip
		if ripped then ripped(harpoon, pointAt(harpoon, harpoon.Stop), harpoon.ArriveAt - harpoon.RipAt) end
	end

	-- Dust, chips and scraping sparks under the dragged pile, from the first body taken to the last.
	if #harpoon.Heap > 0 and not slamAt then
		local drag = harpoon.Drag
		if not drag then
			drag = takeRated("Drag", spareDrags)
			harpoon.Drag = drag
			if drag then
				local rate = Tune.DRAG_RATE + Tune.DRAG_RATE_PER_BODY * #harpoon.Heap
				for _, emitter in drag.Emitters do
					emitter.Rate = rate * (if emitter.Name == "Dust" then 0.5 else 1)
					emitter.Enabled = true
				end
			end
		end
		if drag then
			local last = harpoon.Heap[#harpoon.Heap]
			local under = pointAt(harpoon, math.max(tip - HarpoonCore.SlotBack(last.Slot) * 0.5, 0))
			drag.Attachment.WorldCFrame = CFrame.new(under.X, last.Floor + 0.2, under.Z)
		end
	end

	local eyeAt = stepCopy(harpoon, now)
	if eyeAt then stepLine(harpoon, now, eyeAt, harpoon.HasRipped) end

	if harpoon.HasRipped and now >= harpoon.ArriveAt then
		local muzzle = harpoon.Muzzle()
		if muzzle then
			burst("Seat", Tune.SEAT, muzzle.WorldPosition, muzzle.WorldCFrame.LookVector, harpoon.NearScale)
		end
		local seated = harpoonFx.OnSeat
		if seated then seated(harpoon, if muzzle then muzzle.WorldPosition else harpoon.Start) end
		return false
	end
	return true
end

-- Everything a harpoon drew, gone.
local function finish(harpoon: THarpoon)
	harpoon.IsDone = true
	local finished = harpoonFx.OnFinish
	if finished then finished(harpoon) end
	letGo(harpoon)
	giveRated(harpoon.Wake, spareWakes)
	giveRated(harpoon.Drag, spareDrags)
	harpoon.Wake, harpoon.Drag = nil, nil
	giveCopy(harpoon.Copy)
	harpoon.Copy = nil
	giveLine(harpoon.Line)
	harpoon.Line = nil
end

-- How many studs of line are out at `now`: the tip's way out, then back to nothing as it is reeled home (the copy's
-- own ease in, stepCopy).
local function lineOut(harpoon: THarpoon, now: number): number
	if now < harpoon.RipAt then return harpoon.Drawn end
	local share = math.clamp((now - harpoon.RipAt) / math.max(harpoon.ArriveAt - harpoon.RipAt, 1e-3), 0, 1)
	return harpoon.Stop * (1 - share * share)
end

-- ================================================================ Public

export type TShot = {
	-- Who fired it, the tool it left (its pieces are posed: harpoonAction), as they hold it.
	Holder: Model,
	Tool: Tool?,
	Gun: TData.TGun,
	IsOwn: boolean,
	-- The muzzle it is drawn leaving, each frame (first person's copy's while that is drawn).
	Muzzle: () -> Attachment?,
	-- The muzzle's harpoon is this many times the held gun's (first person's copy is smaller).
	NearScale: number,
	-- The line: the head it left from, its unit way, how far out it stops, and the bodies on it and how far out each
	-- is (empty until the server's word, for the shooter's own shot).
	Origin: Vector3,
	Way: Vector3,
	Stop: number,
	Ids: { number },
	Alongs: { number },
}

export type THandle = THarpoon

-- A harpoon fired now. Returns its handle, for the server's word (Confirm).
function harpoonFx.Fire(shot: TShot): THandle
	local now = heldFx.Now()
	local muzzle = shot.Muzzle()
	local muzzleAt = if muzzle then muzzle.WorldPosition else shot.Origin
	local muzzleWay = if muzzle then muzzle.WorldCFrame.LookVector else shot.Way
	-- The muzzle's harpoon stands this far out of it at rest (the piece's tip ahead of the Muzzle attachment).
	local tipOut = 0
	local tool = shot.Tool
	local body = if tool then harpoonAction.Harpoon(tool) else nil
	if body then tipOut = body.Size.X / PIECE_UNITS * 8.25 * shot.NearScale end
	local harpoon: THarpoon = {
		Holder = shot.Holder,
		Tool = shot.Tool,
		Gun = shot.Gun,
		IsOwn = shot.IsOwn,
		Muzzle = shot.Muzzle,
		Origin = shot.Origin,
		Way = shot.Way,
		Stop = shot.Stop,
		StopAt = shot.Origin,
		DrawnWay = shot.Way,
		Speed = HarpoonCore.Speed(shot.Gun),
		First = shot.Alongs[1],
		Ids = shot.Ids,
		Alongs = shot.Alongs,
		Next = 1,
		Shot = 0,
		Drawn = 0,
		Thunks = 0,
		StartAt = now,
		Start = muzzleAt + muzzleWay * tipOut,
		StartMuzzle = muzzleAt,
		NearScale = shot.NearScale,
		Heap = {},
		SlamAt = nil,
		HasSlammed = false,
		HasRipped = false,
		RipAt = math.huge,
		ArriveAt = math.huge,
		IsDone = false,
		Copy = nil,
		Size = Vector3.one,
		Wake = nil,
		Drag = nil,
		Line = nil,
	}
	aim(harpoon)
	harpoons[#harpoons + 1] = harpoon

	burst("Launch", Tune.LAUNCH, muzzleAt, muzzleWay, if shot.NearScale < 1 then Tune.CLOSE_SCALE else 1)
	local launched = harpoonFx.OnLaunch
	if launched then launched(harpoon, muzzleAt) end
	launchCopy(harpoon)
	harpoon.Line = takeLine()
	-- Laid now: the shooter's own shot is fired after this frame's Step (WeaponController's PreRender runs later).
	local copy = harpoon.Copy
	if copy then stepLine(harpoon, now, copy.Eye.WorldPosition, false) end
	if tool then
		harpoon.Shot = harpoonAction.Fire(tool, function(at: number): number
			return lineOut(harpoon, at)
		end, math.huge)
	end
	return harpoon
end

-- The server's word on a harpoon this client fired ahead of it: where it really stops and the bodies on its line. A
-- body the drawn tip has already passed is reached at once.
function harpoonFx.Confirm(
	harpoon: THandle,
	origin: Vector3,
	way: Vector3,
	stop: number,
	ids: { number },
	alongs: { number }
)
	if harpoon.IsDone or harpoon.SlamAt then return end
	harpoon.Origin = origin
	harpoon.Way = way
	harpoon.Stop = stop
	harpoon.Ids = ids
	harpoon.Alongs = alongs
	harpoon.Next = 1
	harpoon.First = alongs[1]
	aim(harpoon)
end

builtAhead.Add("HarpoonFx", slabs, bricks, function()
	return partsOf("Rubble", rubble), partsOf("Debris", debris)
end)

-- When `holder`'s harpoons are all home (heldFx.Now): never while one is still flying out, 0 with none out. The next
-- shot waits for it (HarpoonController), as the server does.
function harpoonFx.HomeAt(holder: Model): number
	local latest = 0
	for _, harpoon in harpoons do
		if harpoon.Holder ~= holder then continue end
		if not harpoon.SlamAt then return math.huge end
		latest = math.max(latest, harpoon.ArriveAt + HarpoonTune.SEAT)
	end
	return latest
end

-- Every harpoon of `holder` gone at once (it went down, or put the gun away), its bodies given back.
function harpoonFx.Drop(holder: Model)
	for index = #harpoons, 1, -1 do
		local harpoon = harpoons[index]
		if harpoon.Holder ~= holder then continue end
		finish(harpoon)
		harpoons[index] = harpoons[#harpoons]
		harpoons[#harpoons] = nil
	end
end

-- `timeScale` runs the broken floor and the bricks slower (a match's clock); nil is real time.
function harpoonFx.Step(timeScale: number?)
	local now = heldFx.Now()
	if #laters > 0 then fxLater.Step(laters, now) end
	brokenFloor.Step(slabs, timeScale)
	thrownPieces.Step(bricks, timeScale)
	local made = light
	if made and made.Enabled then
		local left = 1 - (now - lightFrom) / Tune.LIGHT_SECONDS
		if left <= 0 then
			made.Enabled = false
		else
			made.Brightness = lightPeak * left * left
			made.Range = Tune.LIGHT_RANGE * (1 + 0.45 * (1 - left))
		end
	end
	for index = #harpoons, 1, -1 do
		local harpoon = harpoons[index]
		if stepHarpoon(harpoon, now) then continue end
		finish(harpoon)
		harpoons[index] = harpoons[#harpoons]
		harpoons[#harpoons] = nil
	end
	kitLayers.EndFrame(kit)
end

return harpoonFx
