-- One of the six cocoons in the black market's lair: a net bag of silk (the lair's webs' own threads, Maps.md 17)
-- round the weapon it holds, hung by its knot on its line from the roof. It sways, is pulled out toward the
-- player while picked, is reeled up and dropped by a restock and cut open by a sale. Lair makes them, says what
-- happens to them and steps them.
--
-- Everything that never moves against the rest is welded to the shell, so a frame places a cocoon with one write. Its
-- silk, its body and its bead are a mesh each (tools/lobby/web_models.py's cocoon, which shares HEIGHT, KNOT and
-- BEAD_UNDER; cocoon_models.luau writes them with their pivots on the cocoon's middle).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local LairCore = require(ReplicatedStorage.Shared.Core.LairCore)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local houseFire = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.houseFire)
local backGunModel = require(script.Parent.Parent.Parent.Utils.backGunModel)
local TData = require(ReplicatedStorage.Types.TData)
local Timing = require(script.Parent.Timing)

local Cocoon = {}

local SOUNDS = "Bosses.SpiderQueen"
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new()
-- Silk a little short of white: full white blooms into a bar.
local SILK = Color3.fromRGB(206, 210, 220)
local SILK_OWNED = Color3.fromRGB(96, 98, 110)
-- What a cocoon's silk goes toward while another is picked: out of the light, never gone.
local SHADE = Color3.fromRGB(30, 28, 44)

local HEIGHT = 6.2
local HALF = HEIGHT / 2
-- Its knot (where its line is tied) over its top, and its bead's middle under its tip.
local KNOT = 1.1
local TOP = HALF + KNOT
local BEAD_UNDER = 0.755

local Tune = table.freeze({
	LINE = 0.1,
	-- What a cut line leaves hanging, in studs.
	STUB = 3,
	SHELL_FADE = 0.88,

	-- The pendulum: its pull back to rest, its drag, and how far it breathes on its line with nothing done to it
	-- (radians). No run of shoves swings it faster than MOST_SWING (radians a second), and none brings it nearer to the
	-- Queen than TOWARD studs past its rest.
	SWING_PULL = 5.2,
	SWING_DRAG = 0.9,
	SWAY = 0.035,
	SWAY_RATE = 0.9,
	MOST_SWING = 0.55,
	TOWARD = 1,
	-- Dropped on its line it lands swinging this fast, this far into its fall.
	DROP_SWING = 0.32,
	LANDS_AT = 0.8,

	-- Picked: pulled out toward the door by OUT studs on a spring that carries a little past. A spring between two
	-- places and never a shove: shoves add up, and hovered on and off a cocoon swung right into her (the user,
	-- 2026-12-15). Standing among them it comes out less, down to OUT_LEAST: never past CLEAR studs from the camera.
	OUT = 5.5,
	OUT_LEAST = 1,
	CLEAR = 9,
	OUT_PULL = 95,
	OUT_DRAG = 9.5,
	-- The share of the line's slant its body takes then: lying back with the line it would hide its weapon.
	OUT_TILT = 0.3,

	-- The streak of light that runs down its line as it is picked: how long it takes, its size, how far up it starts.
	PULSE = 0.13,
	PULSE_SIZE = Vector3.new(0.26, 0.26, 3.2),
	PULSE_FROM = 15,
	FLARE = 0.75,
	BURST = 16,
	BURST_GAP = 0.3,

	-- A light that stays peaks at 0.35 with everything added in (VFX.md 86); a flash at 0.8.
	LIGHT = 0.16,
	LIGHT_PICKED = 0.35,
	LIGHT_FLASH = 0.8,
	LIGHT_RANGE = 14,
	FLASH_FADE = 1.6,
	-- How fast it takes its picked look, and the look of one passed over; how far each takes its silk (toward its
	-- rarity, toward SHADE); and the steps they are painted in.
	GLOW_RATE = 14,
	DIM_RATE = 9,
	PICKED_TINT = 0.9,
	OTHERS_SHADE = 0.62,
	LOOK_STEPS = 24,

	-- The weapon: no longer than this, tipped up this far, turning this fast (radians a second). Picked it grows, and
	-- turns its side to the camera at FACE a second with a slow wobble.
	GUN_LENGTH = 4.3,
	GUN_TILT = math.rad(52),
	GUN_TURN = 0.7,
	GUN_GROWN = 1.28,
	GUN_STEPS = 40,
	GUN_FACE = 9,
	GUN_WOBBLE = 0.22,
	-- The dark pane that comes up behind it, so it reads over her pale bones: how far behind, how see-through at its
	-- fullest, how much of its rarity is left in its dark.
	PANE_BEHIND = 1.7,
	PANE_FADE = 0.2,
	PANE_TINT = 0.16,
	PANE_THICK = 0.06,

	-- Where a sale hauls it to: this far in front of her, this high over her dais; and how far out of the cut silk its
	-- weapon rises, over how long.
	HAUL_TO = CFrame.new(0, 7.2, -10.5) * CFrame.Angles(0, math.pi, 0),
	RISE = 1.8,
	RISE_SECONDS = 0.5,
	FLIGHT_ARC = 2.5,
})

export type TCocoon = {
	Index: number,
	Rest: CFrame,
	-- Where its line is tied to the roof, how long the line is, and the way out from the Queen along the floor.
	Tie: Vector3,
	Length: number,
	Outward: Vector3,

	Model: Model,
	-- What a frame places (unseen: its light and sparks are on it), and what is welded to it.
	Shell: BasePart,
	Body: BasePart,
	Net: BasePart,
	Bead: BasePart,
	Line: BasePart,
	Pulse: BasePart,
	Pane: BasePart,
	Light: PointLight,
	Sparks: ParticleEmitter,

	Gun: Model?,
	GunHandle: BasePart?,
	GunData: TData.TGun?,
	-- The weapon's turn (radians), its model's own scale, and the share of that it was last scaled to.
	GunYaw: number,
	GunBase: number,
	GunScale: number,

	Color: Color3,
	IsOwned: boolean,
	IsGone: boolean,
	IsPicked: boolean,
	-- 0 to 1: how far it has its picked look, the look of one passed over, and its flash left.
	Glow: number,
	Dim: number,
	Flash: number,
	-- The step of Glow and Dim its silk is painted at, -1 for not painted since it was filled.
	Look: number,

	Swing: Vector2,
	SwingSpeed: Vector2,
	Phase: number,
	-- How far it is pulled out toward the door, 0 to 1 (and a little past, on its spring).
	Out: number,
	OutSpeed: number,
	-- When light last set off down its line, whether it has still to arrive, and when it last threw its pixels.
	PulseAt: number,
	IsFlareDue: boolean,
	BurstAt: number,

	-- How far up its line it is reeled, 0 (hanging) to 1 (in the dark of the roof), and where that is going.
	Reel: number,
	ReelFrom: number,
	ReelTo: number,
	ReelAt: number,
	ReelSeconds: number,
	LandsAt: number?,
	-- What it will hold once it has been reeled up out of sight (a restock), and when.
	Next: { At: number, Gun: TData.TGun?, IsOwned: boolean }?,
	-- A sale: when it is hauled to her and cut open, and where its weapon then flies.
	HaulAt: number?,
	CutAt: number?,
	FlyTo: (() -> Vector3)?,
}

-- ============================== Building ==============================

local function silkPart(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	return part
end

local function newSparks(): ParticleEmitter
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "Sparks"
	sparks.Texture = houseFire.Sprites.BLOCK
	sparks.Enabled = false
	sparks.LightInfluence = 0
	sparks.LightEmission = 0.7
	sparks.Brightness = 2
	sparks.Rotation = NumberRange.new(0)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Speed = NumberRange.new(7, 15)
	sparks.Drag = 3.5
	sparks.Acceleration = Vector3.new(0, -7, 0)
	sparks.Lifetime = NumberRange.new(0.4, 0.85)
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3, 0.12),
		NumberSequenceKeypoint.new(0.6, 0.2, 0.08),
		NumberSequenceKeypoint.new(1, 0),
	})
	return sparks
end

-- The cocoon at place `index` (LairCore.COCOONS), hanging empty in `folder`.
function Cocoon.New(folder: Folder, index: number): TCocoon
	local rest = LairCore.COCOONS[index]
	local model = Instance.new("Model")
	model.Name = `Cocoon{index}`

	local shell = silkPart("Shell", Vector3.one, SILK, Enum.Material.SmoothPlastic)
	shell.Transparency = 1
	shell.Anchored = true
	shell.CFrame = rest
	local light = Instance.new("PointLight")
	light.Range = Tune.LIGHT_RANGE
	light.Brightness = 0
	light.Shadows = false
	light.Parent = shell
	local sparks = newSparks()
	sparks.Parent = shell

	-- Its body: a faint drop of silk under the net, so the net is a thing and not a cage of wire.
	local body = ReplicatedStorage.Models.CocoonShell:Clone()
	body.Name = "Body"
	body:PivotTo(rest)
	local net = ReplicatedStorage.Models.Cocoon:Clone()
	net.Name = "Net"
	net:PivotTo(rest)
	-- The bead its threads are gathered into burns in its weapon's rarity, as its light does.
	local bead = ReplicatedStorage.Models.CocoonBead:Clone()
	bead.Name = "Bead"
	bead.CFrame = rest * CFrame.new(0, -HALF - BEAD_UNDER, 0)
	for _, part in { body, net, bead } do
		local joint = Instance.new("WeldConstraint")
		joint.Part0 = shell
		joint.Part1 = part
		joint.Parent = part
		part.Parent = model
	end

	-- Plain silk, as the net is: alight it read thicker than the cocoon it holds and took the eye off it.
	local line = silkPart("Line", Vector3.new(Tune.LINE, Tune.LINE, 1), SILK, Enum.Material.SmoothPlastic)
	local pulse = silkPart("Pulse", Tune.PULSE_SIZE, WHITE, Enum.Material.Neon)
	pulse.Transparency = 1
	-- The body's own drop pressed flat, so what shows behind the weapon is the cocoon's outline, never a disc. Its
	-- pivot stays on the cocoon's middle (drawPane places it with PivotTo).
	local pane = ReplicatedStorage.Models.CocoonShell:Clone()
	pane.Name = "Pane"
	pane.Size = Vector3.new(pane.Size.X, pane.Size.Y, Tune.PANE_THICK)
	pane.Color = BLACK
	pane.Transparency = 1
	for _, part in { line, pulse, pane } do
		part.Anchored = true
		part.Parent = model
	end
	shell.Parent = model
	model.Parent = folder

	local tie = Vector3.new(rest.Position.X, LairCore.TIES[index], rest.Position.Z)
	local fromHer = rest.Position - LairCore.QUEEN.Position
	return {
		Index = index,
		Rest = rest,
		Tie = tie,
		Length = tie.Y - rest.Position.Y - TOP,
		Outward = Vector3.new(fromHer.X, 0, fromHer.Z).Unit,

		Model = model,
		Shell = shell,
		Body = body,
		Net = net,
		Bead = bead,
		Line = line,
		Pulse = pulse,
		Pane = pane,
		Light = light,
		Sparks = sparks,

		GunYaw = index * 1.7,
		GunBase = 1,
		GunScale = 1,

		Color = WHITE,
		IsOwned = false,
		IsGone = false,
		IsPicked = false,
		Glow = 0,
		Dim = 0,
		Flash = 0,
		Look = -1,

		Swing = Vector2.zero,
		SwingSpeed = Vector2.zero,
		Phase = index * 1.7,
		Out = 0,
		OutSpeed = 0,
		PulseAt = -math.huge,
		IsFlareDue = false,
		BurstAt = -math.huge,

		Reel = 0,
		ReelFrom = 0,
		ReelTo = 0,
		ReelAt = 0,
		ReelSeconds = 0,
	}
end

-- ============================== What happens to one ==============================

function Cocoon.Sound(name: string, at: Vector3, volume: number?)
	SoundsCore.PlayWorldNamed(SOUNDS, name, at, volume)
end

-- The net and its body seen or not: a cocoon cut down is only its line's stub.
local function showNet(cocoon: TCocoon, isShown: boolean)
	local seen = if isShown then 0 else 1
	cocoon.Net.Transparency = seen
	cocoon.Bead.Transparency = seen
	cocoon.Body.Transparency = if isShown then Tune.SHELL_FADE else 1
end

-- Puts `gun` in it (nil: none), as owned or for sale, or leaves it cut down.
function Cocoon.Fill(cocoon: TCocoon, gun: TData.TGun?, isOwned: boolean, isGone: boolean)
	if cocoon.Gun then cocoon.Gun:Destroy() end
	cocoon.Gun, cocoon.GunHandle, cocoon.GunData = nil, nil, gun
	cocoon.HaulAt, cocoon.CutAt, cocoon.FlyTo = nil, nil, nil
	cocoon.IsOwned = isOwned
	cocoon.IsGone = isGone or gun == nil
	showNet(cocoon, not cocoon.IsGone)

	local rarity = if gun then (Theme.Rarities :: any)[gun.Rarity] else nil
	local color = if rarity then rarity.Accent else WHITE
	cocoon.Color = color
	cocoon.Look = -1
	cocoon.Light.Color = color
	cocoon.Pulse.Color = color:Lerp(WHITE, 0.55)
	cocoon.Pane.Color = BLACK:Lerp(color, Tune.PANE_TINT)
	cocoon.Sparks.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, color:Lerp(WHITE, 0.75)),
		ColorSequenceKeypoint.new(0.3, color),
		ColorSequenceKeypoint.new(1, color:Lerp(BLACK, 0.6)),
	})
	if not gun or cocoon.IsGone then return end

	local model = backGunModel.Build(gun)
	local handle = if model then model:FindFirstChild("Handle") :: BasePart? else nil
	if not model or not handle then return end
	if gun.Length > Tune.GUN_LENGTH then model:ScaleTo(model:GetScale() * Tune.GUN_LENGTH / gun.Length) end
	handle.Anchored = true
	model.Parent = cocoon.Model
	cocoon.Gun, cocoon.GunHandle = model, handle
	cocoon.GunBase, cocoon.GunScale = model:GetScale(), 1
end

-- A shove (radians a second), held to what a cocoon may swing.
function Cocoon.Shove(cocoon: TCocoon, by: Vector2)
	local speed = cocoon.SwingSpeed + by
	cocoon.SwingSpeed = if speed.Magnitude > Tune.MOST_SWING then speed.Unit * Tune.MOST_SWING else speed
end

-- Light sets off down its line: it was just picked.
function Cocoon.Pulse(cocoon: TCocoon, now: number)
	cocoon.PulseAt = now
	cocoon.IsFlareDue = true
	Cocoon.Sound("Click", cocoon.Shell.Position, 0.5)
end

-- A restock: reeled up into the dark from `upAt`, and dropped from `downAt` holding `gun`.
function Cocoon.Swap(cocoon: TCocoon, gun: TData.TGun?, isOwned: boolean, upAt: number, downAt: number)
	cocoon.ReelFrom, cocoon.ReelTo = cocoon.Reel, 1
	cocoon.ReelAt, cocoon.ReelSeconds = upAt, Timing.REEL
	cocoon.Next = { At = downAt, Gun = gun, IsOwned = isOwned }
end

-- A sale from `now`: hauled to her, and cut open at Timing.CUT_AT (Cocoon.Cut), its weapon then flying to `flyTo`.
function Cocoon.Haul(cocoon: TCocoon, now: number, flyTo: () -> Vector3)
	cocoon.HaulAt = now
	cocoon.CutAt = now + Timing.CUT_AT
	cocoon.FlyTo = flyTo
end

-- Cut open: the net is gone, and the weapon is left in its light.
function Cocoon.Cut(cocoon: TCocoon)
	showNet(cocoon, false)
	cocoon.IsGone = true
	cocoon.Flash = 1
end

-- ============================== A frame of one ==============================

local function ease(share: number): number
	local t = math.clamp(share, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Up its line and down again, taking what it holds next while it is out of sight.
local function stepReel(cocoon: TCocoon, now: number)
	local next = cocoon.Next
	if next and now >= next.At then
		cocoon.Next = nil
		Cocoon.Fill(cocoon, next.Gun, next.IsOwned, false)
		cocoon.Flash = 1
		cocoon.Reel, cocoon.ReelFrom, cocoon.ReelTo = 1, 1, 0
		cocoon.ReelAt, cocoon.ReelSeconds = now, Timing.DROP
		cocoon.LandsAt = now + Timing.DROP * Tune.LANDS_AT
	end
	if cocoon.Reel ~= cocoon.ReelTo and now >= cocoon.ReelAt then
		local share = math.clamp((now - cocoon.ReelAt) / cocoon.ReelSeconds, 0, 1)
		-- Up: slow off the mark, then gone. Down: a fall caught by its line.
		local eased = if cocoon.ReelTo > cocoon.ReelFrom then share ^ 2 else 1 - (1 - share) ^ 3
		cocoon.Reel = cocoon.ReelFrom + (cocoon.ReelTo - cocoon.ReelFrom) * eased
	end
	if cocoon.LandsAt and now >= cocoon.LandsAt then
		cocoon.LandsAt = nil
		local side = if cocoon.Index % 2 == 0 then -1 else 1
		Cocoon.Shove(cocoon, Vector2.new(Tune.DROP_SWING, Tune.DROP_SWING * 0.55 * side))
		Cocoon.Sound("Taut", cocoon.Shell.Position, 0.8)
	end
end

-- Where it hangs: its middle, its window toward the door, or toward `eye` as it is pulled out.
local function hang(cocoon: TCocoon, eye: Vector3, dt: number, now: number): CFrame
	cocoon.SwingSpeed -= (cocoon.Swing * Tune.SWING_PULL + cocoon.SwingSpeed * Tune.SWING_DRAG) * dt
	cocoon.Swing += cocoon.SwingSpeed * dt
	local isOut = cocoon.IsPicked and not cocoon.IsGone and not cocoon.HaulAt
	local outTo = if isOut then 1 else 0
	cocoon.OutSpeed += ((outTo - cocoon.Out) * Tune.OUT_PULL - cocoon.OutSpeed * Tune.OUT_DRAG) * dt
	cocoon.Out += cocoon.OutSpeed * dt

	local swingX = cocoon.Swing.X + math.sin(now * Tune.SWAY_RATE + cocoon.Phase) * Tune.SWAY
	local swingY = cocoon.Swing.Y + math.sin(now * Tune.SWAY_RATE * 0.77 + cocoon.Phase * 1.9) * Tune.SWAY
	local hung = cocoon.Length * (1 - cocoon.Reel) + TOP
	local out = cocoon.Out * (1 - cocoon.Reel)
	local reach = math.clamp((eye - cocoon.Rest.Position).Magnitude - Tune.CLEAR, Tune.OUT_LEAST, Tune.OUT)

	-- How far off its place it hangs along the floor, in studs, never much nearer to her than its place is.
	local off = Vector3.new(swingX, 0, -swingY) * hung + LairCore.QUEEN.LookVector * (reach * out)
	local toward = -off:Dot(cocoon.Outward)
	if toward > Tune.TOWARD then
		off += cocoon.Outward * (toward - Tune.TOWARD)
	end
	local middle = cocoon.Tie + CFrame.Angles(-off.Z / hung, 0, off.X / hung) * Vector3.new(0, -hung, 0)

	local share = math.clamp(out, 0, 1)
	local tilt = (1 - (1 - Tune.OUT_TILT) * share) / hung
	local toEye = (eye - middle) * Vector3.new(1, 0, 1)
	local facing = cocoon.Rest.LookVector:Lerp(toEye.Unit, share)
	-- The eye right over it, or dead behind it halfway out, gives no way to face.
	local turned = if facing.Magnitude > 0.05 then CFrame.lookAlong(Vector3.zero, facing) else cocoon.Rest.Rotation
	local frame = CFrame.new(middle) * CFrame.Angles(-off.Z * tilt, 0, off.X * tilt) * turned

	local haulAt = cocoon.HaulAt
	if not haulAt then return frame end
	-- A sale: hauled to in front of her blades, a little more with each pull of her two.
	local pulled = math.clamp((now - haulAt) / Timing.HAUL, 0, 1)
	local hauled = ease(pulled) + 0.035 * math.sin(pulled * math.pi * 4) * (1 - pulled)
	return frame:Lerp(LairCore.QUEEN * Tune.HAUL_TO, hauled)
end

-- Its line from the roof to its knot (or a stub, cut down), and the light that runs down it as it is picked.
local function drawLine(cocoon: TCocoon, frame: CFrame, now: number)
	local tie = cocoon.Tie
	local foot = if cocoon.IsGone then tie - Vector3.new(0, Tune.STUB, 0) else frame * Vector3.new(0, TOP, 0)
	local length = (foot - tie).Magnitude
	if length < 0.05 then return end
	cocoon.Line.Size = Vector3.new(Tune.LINE, Tune.LINE, length)
	cocoon.Line.CFrame = CFrame.lookAt((foot + tie) / 2, foot)

	if not cocoon.IsFlareDue then return end
	local run = (now - cocoon.PulseAt) / Tune.PULSE
	if run < 1 and not cocoon.IsGone then
		local up = (tie - foot).Unit
		cocoon.Pulse.CFrame = CFrame.lookAlong(foot + up * math.min(Tune.PULSE_FROM, length) * (1 - run), up)
		cocoon.Pulse.Transparency = 0
		return
	end

	cocoon.IsFlareDue = false
	cocoon.Pulse.Transparency = 1
	-- A hand only passing over it has already left: no flare for a cocoon let go.
	if not cocoon.IsPicked or cocoon.IsGone then return end
	cocoon.Flash = math.max(cocoon.Flash, Tune.FLARE)
	if now - cocoon.BurstAt < Tune.BURST_GAP then return end
	cocoon.BurstAt = now
	fxBudget.Emit(cocoon.Sparks, Tune.BURST, frame.Position)
end

-- Its silk at how far it is picked or passed over, painted only as that moves a step.
local function paint(cocoon: TCocoon)
	local steps = Tune.LOOK_STEPS
	local glow, dim = math.round(cocoon.Glow * steps), math.round(cocoon.Dim * steps)
	local look = glow * (steps + 1) + dim
	if cocoon.IsGone or cocoon.Look == look then return end
	cocoon.Look = look

	local picked, passed = glow / steps, Tune.OTHERS_SHADE * dim / steps
	local silk = if cocoon.IsOwned then SILK_OWNED else SILK
	local color = silk:Lerp(SHADE, passed):Lerp(cocoon.Color:Lerp(WHITE, 0.2), Tune.PICKED_TINT * picked)
	cocoon.Net.Color = color
	cocoon.Line.Color = color
	cocoon.Body.Color = color
	-- Clearer while picked: the body is in front of the weapon.
	cocoon.Body.Transparency = Tune.SHELL_FADE + 0.08 * picked
	cocoon.Bead.Color = if cocoon.IsOwned then SILK_OWNED:Lerp(cocoon.Color, picked) else cocoon.Color
end

-- Its light: its rarity's, full while picked (one owned too: it answers the hand as any other), flaring as it is
-- picked, lands or is cut, out when owned and at rest.
local function light(cocoon: TCocoon, isPassed: boolean, dt: number)
	cocoon.Glow += ((if cocoon.IsPicked then 1 else 0) - cocoon.Glow) * math.min(dt * Tune.GLOW_RATE, 1)
	cocoon.Dim += ((if isPassed and not cocoon.HaulAt then 1 else 0) - cocoon.Dim) * math.min(dt * Tune.DIM_RATE, 1)
	cocoon.Flash = math.max(cocoon.Flash - dt * Tune.FLASH_FADE, 0)
	paint(cocoon)

	local brightness = 0
	if cocoon.Gun and cocoon.Reel < 0.97 then
		local rest = if cocoon.IsOwned and not cocoon.CutAt then 0 else Tune.LIGHT
		local lit = rest * (1 - 0.7 * cocoon.Dim) + (Tune.LIGHT_PICKED - rest) * cocoon.Glow
		brightness = math.round((lit + (Tune.LIGHT_FLASH - lit) * cocoon.Flash) * 100) / 100
	end
	if cocoon.Light.Brightness ~= brightness then cocoon.Light.Brightness = brightness end
end

-- The pane behind the weapon, square to the eye and upright along the cocoon, there only while it is pulled out.
local function drawPane(cocoon: TCocoon, frame: CFrame, eye: Vector3)
	local isShown = cocoon.Glow > 0.01 and not cocoon.IsGone
	local fade = if isShown then 1 - (1 - Tune.PANE_FADE) * cocoon.Glow else 1
	if cocoon.Pane.Transparency ~= fade then cocoon.Pane.Transparency = fade end
	if not isShown then return end
	local sight = (eye - frame.Position).Unit
	cocoon.Pane:PivotTo(CFrame.lookAlong(frame.Position - sight * Tune.PANE_BEHIND, sight, frame.UpVector))
end

-- The weapon cut out of its silk: risen into its light, then flown to its buyer and gone.
local function flyGun(cocoon: TCocoon, handle: BasePart, held: CFrame, since: number)
	local rise = Tune.RISE * (1 - (1 - math.min(since / Tune.RISE_SECONDS, 1)) ^ 3)
	local risen = held * CFrame.Angles(0, since * 5, 0) + Vector3.new(0, rise, 0)
	local flown = (since - Timing.SHOW) / Timing.FLY
	local flyTo = cocoon.FlyTo
	if flown < 0 or not flyTo then
		handle.CFrame = risen
		return
	end
	if flown < 1 then
		local t = flown * flown
		local arc = Vector3.new(0, math.sin(t * math.pi) * Tune.FLIGHT_ARC, 0)
		handle.CFrame = risen.Rotation + risen.Position:Lerp(flyTo(), t) + arc
		return
	end

	if cocoon.Gun then cocoon.Gun:Destroy() end
	cocoon.Gun, cocoon.GunHandle = nil, nil
	cocoon.CutAt, cocoon.HaulAt = nil, nil
end

-- The weapon: turning in the net; picked, grown and showing its side as its card does (the barrel up to the right).
local function stepGun(cocoon: TCocoon, frame: CFrame, eye: Vector3, dt: number, now: number)
	local model, handle = cocoon.Gun, cocoon.GunHandle
	if not model or not handle then return end

	local share = math.clamp(cocoon.Out, 0, 1)
	if share > 0.02 then
		local to = eye - frame.Position
		local side = math.atan2(-to.X, -to.Z) + math.pi + math.sin(now * 1.7) * Tune.GUN_WOBBLE
		local turn = (side - cocoon.GunYaw + math.pi) % (2 * math.pi) - math.pi
		cocoon.GunYaw += turn * math.min(dt * Tune.GUN_FACE * share, 1)
	end
	cocoon.GunYaw += Tune.GUN_TURN * dt * (1 - share)

	-- Scaled in steps: each one lays out the whole model again.
	local grown = 1 + (Tune.GUN_GROWN - 1) * math.clamp(cocoon.Out, 0, 1.25)
	local scale = math.round(grown * Tune.GUN_STEPS) / Tune.GUN_STEPS
	if scale ~= cocoon.GunScale then
		cocoon.GunScale = scale
		model:ScaleTo(cocoon.GunBase * scale)
	end

	local held = CFrame.new(frame.Position) * CFrame.Angles(0, cocoon.GunYaw, 0) * CFrame.Angles(0, 0, Tune.GUN_TILT)
	local cutAt = cocoon.CutAt
	if cutAt and now >= cutAt then
		flyGun(cocoon, handle, held, now - cutAt)
	else
		handle.CFrame = held
	end
end

-- One frame of it, seen from `eye`. `isPassed`: the hand is on another one.
function Cocoon.Step(cocoon: TCocoon, eye: Vector3, isPassed: boolean, dt: number, now: number)
	stepReel(cocoon, now)
	local frame = hang(cocoon, eye, dt, now)
	cocoon.Shell.CFrame = frame
	drawLine(cocoon, frame, now)
	light(cocoon, isPassed, dt)
	drawPane(cocoon, frame, eye)
	stepGun(cocoon, frame, eye, dt, now)
end

return Cocoon
