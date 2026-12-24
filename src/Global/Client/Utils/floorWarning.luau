-- How a warning on the floor looks, for an enemy's attack (the match's TelegraphController, which cuts it over the
-- floor the hit covers) and a player's own (an ability's aim, one flat piece where it will land): the pictures, the
-- flat pieces that carry them and how a picture is laid across them, each shape's extent, and the look over its life
-- (it lands a little big and settles, its outline pulses faster as the blow nears while its fill grows to full, it
-- heats over its last moment, and the blow flashes it white-hot). Only the colour says whose it is. A Texture on plain
-- parts, never a Highlight: those are the enemies' budget (EnemiesCore.MAX_ALIVE).
-- A piece keeps what it was last given, so a frame that changes nothing writes nothing (a property write is an engine
-- call).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)

local floorWarning = {}

-- Assets/effects/telegraphs/make_telegraph_textures.py draws these, white, so a Texture's colour tints them;
-- Assets/effects/telegraphs/images.json keeps the ids.
floorWarning.IMAGES = table.freeze({
	CircleSmall = "rbxassetid://140491701742263",
	CircleLarge = "rbxassetid://92058474447737",
	CircleSweep = "rbxassetid://135245758643779",
	Ring = "rbxassetid://103238288994473",
	Line = "rbxassetid://132711588212726",
	LineSweep = "rbxassetid://134085922202910",
	Cone15 = "rbxassetid://101638395810265",
	Cone15Sweep = "rbxassetid://104657103642046",
	Cone60 = "rbxassetid://94713198383836",
	Cone60Sweep = "rbxassetid://78130968304852",
	Cone90 = "rbxassetid://72156579558830",
	Cone90Sweep = "rbxassetid://79608212025328",
	Cone120 = "rbxassetid://78444503641106",
	Cone120Sweep = "rbxassetid://98434016153407",
})

-- Above 1 brightens a Texture, the way a Decal's Color3 does.
-- selene: allow(roblox_incorrect_color3_new_bounds)
floorWarning.WHITE_HOT = Color3.new(2.4, 2.1, 2.3)

floorWarning.Look = table.freeze({
	-- Above the floor, and the fill above the outline, so neither fights the surface under it.
	LIFT = 0.05,
	SWEEP_LIFT = 0.03,
	THICKNESS = 0.05,
	-- The share of its picture's half-width a shape fills (make_telegraph_textures.py FILL): the rest is the rim's
	-- stroke and glow.
	IMAGE_FILL = 0.94,
	-- How dark the fill is drawn under its white front (make_telegraph_textures.py FILL_LIGHT): tinted with the
	-- warning's colour over this, the fill is that colour and the front burns white.
	FILL_LIGHT = 0.25,
	-- From this radius a circle takes the thinner rim: a texture's rim grows with its shape.
	LARGE_RADIUS = 16,
	-- Lands slightly too big and settles: the eye catches a thing that moves when it appears.
	POP_SECONDS = 0.14,
	POP_SCALE = 1.18,
	-- The glow pulses faster as the blow nears.
	PULSE_HZ_START = 1.5,
	PULSE_HZ_END = 7,
	GLOW_BASE = 1,
	GLOW_PULSE = 0.35,
	-- The last stretch heats toward white.
	WARN_SECONDS = 0.18,
	WARN_HEAT = 0.55,
	-- The blow: a white-hot flash that swells a little and fades.
	IMPACT_SECONDS = 0.32,
	IMPACT_SWELL = 0.07,
})

local Look = floorWarning.Look
local IMAGES = floorWarning.IMAGES

export type TPiece = {
	Part: Part,
	Texture: Texture,
	IsShown: boolean,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Transparency: number,
}

-- A player's warning: one flat piece for its outline and one for its fill, and how far its pulse has turned.
export type TFlat = { Body: TPiece, Sweep: TPiece, Phase: number, Kind: number, Folder: Instance }

-- ============================== Pieces

-- A piece showing `image`, unparented (ShowPiece puts it in a folder), out of every query.
function floorWarning.NewPiece(image: string, name: string?): TPiece
	local part = Instance.new("Part")
	part.Name = name or "Warning"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	local texture = Instance.new("Texture")
	texture.Face = Enum.NormalId.Top
	texture.Texture = image
	texture.Parent = part
	return {
		Part = part,
		Texture = texture,
		IsShown = false,
		Size = part.Size,
		CFrame = part.CFrame,
		Color = texture.Color3,
		Transparency = texture.Transparency,
	}
end

function floorWarning.ShowPiece(piece: TPiece, isShown: boolean, folder: Instance)
	if piece.IsShown == isShown then return end
	piece.IsShown = isShown
	piece.Part.Parent = if isShown then folder else nil
end

-- Puts a piece over [x0, x1] x [z0, z1] of `frame`, `dy` above its origin. The part's axes are the frame's, which is
-- what MapTexture assumes. A fill growing round its centre keeps its pieces' centres, so CFrame and Size are written
-- apart. True when its size changed.
function floorWarning.PlacePiece(
	piece: TPiece,
	frame: CFrame,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	dy: number
): boolean
	local size = Vector3.new(x1 - x0, Look.THICKNESS, z1 - z0)
	local isResized = size ~= piece.Size
	if isResized then
		piece.Size = size
		piece.Part.Size = size
	end
	local cframe = frame * CFrame.new((x0 + x1) / 2, dy, (z0 + z1) / 2)
	if cframe ~= piece.CFrame then
		piece.CFrame = cframe
		piece.Part.CFrame = cframe
	end
	return isResized
end

-- Lays the picture that covers [ix0, ix1] x [iz0, iz1] of the frame onto a piece whose +X edge is at x1 and +Z edge
-- at z1. On a Top face a Texture is anchored at the part's +X +Z corner, U runs toward -X and V toward -Z, and an
-- offset adds; so the picture's top is the part's +Z, the warning's forward. No document says so: it was read off a
-- calibration row in play (2026-10-24), after two guesses each drew every piece's slice flipped.
function floorWarning.MapTexture(
	texture: Texture,
	x1: number,
	z1: number,
	ix0: number,
	ix1: number,
	iz0: number,
	iz1: number
)
	texture.StudsPerTileU = ix1 - ix0
	texture.StudsPerTileV = iz1 - iz0
	texture.OffsetStudsU = ix1 - x1
	texture.OffsetStudsV = iz1 - z1
end

function floorWarning.PaintPiece(piece: TPiece, color: Color3, transparency: number)
	local texture = piece.Texture
	if piece.Color ~= color then
		piece.Color = color
		texture.Color3 = color
	end
	if piece.Transparency ~= transparency then
		piece.Transparency = transparency
		texture.Transparency = transparency
	end
end

function floorWarning.Paint(pieces: { TPiece }, color: Color3, transparency: number)
	for _, piece in pieces do
		floorWarning.PaintPiece(piece, color, transparency)
	end
end

-- ============================== Shapes

-- The picture's extent in the warning's frame at `scale`, scaled from the shape's anchor (its centre, or a line's
-- start), which is the frame's origin. `size` is a round shape's radius or a line's length, `width` a line's width.
function floorWarning.ImageRect(
	kind: number,
	size: number,
	width: number,
	scale: number
): (number, number, number, number)
	if kind == ETelegraphs.Line then
		local halfX, halfZ = width / 2 / Look.IMAGE_FILL, size / 2 / Look.IMAGE_FILL
		return -halfX * scale, halfX * scale, (size / 2 - halfZ) * scale, (size / 2 + halfZ) * scale
	end

	local half = size / Look.IMAGE_FILL * scale
	return -half, half, -half, half
end

-- The fill's extent `progress` of the way to full: grown from the anchor, a line along its length only (at its full
-- width from the start: it fills from where the blow comes).
function floorWarning.FillRect(
	kind: number,
	size: number,
	width: number,
	progress: number
): (number, number, number, number)
	local x0, x1, z0, z1 = floorWarning.ImageRect(kind, size, width, progress)
	if kind ~= ETelegraphs.Line then return x0, x1, z0, z1 end
	local halfX = width / 2 / Look.IMAGE_FILL
	return -halfX, halfX, z0, z1
end

function floorWarning.BodyImage(kind: number, size: number, width: number): string
	if kind == ETelegraphs.Line then return IMAGES.Line end
	if kind == ETelegraphs.Cone then return IMAGES[`Cone{width}`] end
	return if size >= Look.LARGE_RADIUS then IMAGES.CircleLarge else IMAGES.CircleSmall
end

function floorWarning.SweepImage(kind: number, width: number): string
	if kind == ETelegraphs.Line then return IMAGES.LineSweep end
	if kind == ETelegraphs.Cone then return IMAGES[`Cone{width}Sweep`] end
	return IMAGES.CircleSweep
end

-- ============================== The look

-- How big the outline is drawn `elapsed` seconds after it appeared: a little too big, settling.
function floorWarning.PopScale(elapsed: number): number
	local pop = math.clamp(elapsed / Look.POP_SECONDS, 0, 1)
	return Look.POP_SCALE + (1 - Look.POP_SCALE) * (1 - (1 - pop) ^ 3)
end

-- How see-through the outline is `elapsed` seconds after it appeared: it fades in as it settles.
function floorWarning.PopClear(elapsed: number): number
	return 1 - math.clamp(elapsed / Look.POP_SECONDS, 0, 1)
end

-- The pulse's rate `progress` of the way to the blow.
function floorWarning.PulseHz(progress: number): number
	return Look.PULSE_HZ_START + (Look.PULSE_HZ_END - Look.PULSE_HZ_START) * progress * progress
end

-- How hot (0 to WARN_HEAT) with `left` seconds to the blow.
function floorWarning.Heat(left: number): number
	return math.clamp(1 - left / Look.WARN_SECONDS, 0, 1) * Look.WARN_HEAT
end

-- The outline's tint: `color` brightened by the pulse at `phase` (`glowPulse` deep), `heat` of the way to white-hot.
function floorWarning.OutlineTint(color: Color3, phase: number, glowPulse: number, heat: number): Color3
	local glow = Look.GLOW_BASE + glowPulse * (0.5 + 0.5 * math.cos(phase))
	return Color3.new(color.R * glow, color.G * glow, color.B * glow):Lerp(floorWarning.WHITE_HOT, heat)
end

-- The fill's tint: `color` `heat` of the way to white-hot, over FILL_LIGHT (the fill is drawn that dark). The fill
-- never pulses: the outline breathes, the fill only ever grows.
function floorWarning.FillTint(color: Color3, heat: number): Color3
	local fill = color:Lerp(floorWarning.WHITE_HOT, heat)
	return Color3.new(fill.R / Look.FILL_LIGHT, fill.G / Look.FILL_LIGHT, fill.B / Look.FILL_LIGHT)
end

-- `t` (0 to 1) through the blow's flash: how much it has swollen, its tint from white-hot back to `color`, and how
-- see-through it is.
function floorWarning.Impact(color: Color3, t: number): (number, Color3, number)
	local eased = 1 - (1 - t) ^ 3
	return 1 + Look.IMPACT_SWELL * eased, floorWarning.WHITE_HOT:Lerp(color, t), eased
end

-- ============================== A player's warning (one flat piece, no floor cut)

-- A warning of `kind` (ETelegraphs: Circle or Line; a Circle's `size` its radius, which picks its rim) drawn in
-- `folder`, its parts named `name` with Body and Sweep after it.
function floorWarning.NewFlat(name: string, kind: number, size: number, folder: Instance): TFlat
	local body = floorWarning.NewPiece(floorWarning.BodyImage(kind, size, 0), `{name}Body`)
	local sweep = floorWarning.NewPiece(floorWarning.SweepImage(kind, 0), `{name}Sweep`)
	return { Body = body, Sweep = sweep, Phase = 0, Kind = kind, Folder = folder }
end

function floorWarning.FreeFlat(flat: TFlat)
	flat.Body.Part:Destroy()
	flat.Sweep.Part:Destroy()
end

-- Turns `flat`'s pulse on by `dt` at `hz` and returns its outline's tint in `color`, `heat` of the way to white-hot.
function floorWarning.Pulse(flat: TFlat, color: Color3, dt: number, hz: number, heat: number): Color3
	flat.Phase += 2 * math.pi * hz * dt
	return floorWarning.OutlineTint(color, flat.Phase, Look.GLOW_PULSE, heat)
end

-- Draws `flat` in `frame` (on the floor; +Z a line's way, its origin a line's start or a circle's centre) as a shape
-- `size` by `width` (ImageRect's): its outline at `scale`, `bodyClear` clear in `bodyTint`; its fill grown `filled`
-- of the way, `sweepClear` clear in `sweepTint` (FillTint's), hidden while nothing is filled.
function floorWarning.DrawFlat(
	flat: TFlat,
	frame: CFrame,
	size: number,
	width: number,
	scale: number,
	bodyTint: Color3,
	bodyClear: number,
	filled: number,
	sweepTint: Color3,
	sweepClear: number
)
	local lifted = frame * CFrame.new(0, Look.LIFT, 0)
	-- Each piece carries its whole picture, so its texture is laid again only when its size changes.
	local x0, x1, z0, z1 = floorWarning.ImageRect(flat.Kind, size, width, scale)
	if floorWarning.PlacePiece(flat.Body, lifted, x0, x1, z0, z1, 0) then
		floorWarning.MapTexture(flat.Body.Texture, x1, z1, x0, x1, z0, z1)
	end
	floorWarning.PaintPiece(flat.Body, bodyTint, bodyClear)
	floorWarning.ShowPiece(flat.Body, true, flat.Folder)

	local isFilled = filled > 0.005
	if isFilled then
		local fx0, fx1, fz0, fz1 = floorWarning.FillRect(flat.Kind, size, width, filled)
		if floorWarning.PlacePiece(flat.Sweep, lifted, fx0, fx1, fz0, fz1, Look.SWEEP_LIFT) then
			floorWarning.MapTexture(flat.Sweep.Texture, fx1, fz1, fx0, fx1, fz0, fz1)
		end
		floorWarning.PaintPiece(flat.Sweep, sweepTint, sweepClear)
	end
	floorWarning.ShowPiece(flat.Sweep, isFilled, flat.Folder)
end

return floorWarning
