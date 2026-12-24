-- The T-Rex's dead eyes catching, the tutorial's last picture (scene 13): one pixel of light far down in the socket as
-- everything round it goes dark, held, then the glint of his own fight's stare locking on (his kit's), a line of light in
-- flat steps clean across the picture, and out of it an ember of a few big square pixels in his green round a white-hot
-- heart, square pixels streaming off its outer corner. The ember stands in the socket for real, on his crystal's pupil.
-- He lies on his crown, so all of it is laid in the SKULL's frame and never by what is up in the picture. The boss's own
-- stare (trexFx.Glare) is made to be seen from across the arena: from nine studs it burnt the whole skull yellow.
-- A plain module: Escape makes it, steps it and lets it go.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Curve = require(script.Parent.Curve)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local trexFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.trexFx)

local EyeFire = {}

-- His kit's green (Assets/effects/trex), with next to no red in it: over his red bone it would read yellow.
local HOT = Color3.fromRGB(232, 255, 236)
local GREEN = Color3.fromRGB(0, 205, 72)
local DEEP = Color3.fromRGB(0, 84, 44)
local LIGHT = Color3.fromRGB(36, 255, 170)
-- The air as it goes dark, and what is black: the socket behind the ember, the dark behind him.
local NIGHT = Color3.fromRGB(16, 20, 24)
local BLACK = Color3.fromRGB(3, 7, 9)

-- THE SKULL'S FRAME (his Head bone): +Z his snout, +Y his crown, -Y his teeth, X across him, his middle at MIDDLE. His bone
-- is painted and cut along the axes AHEAD and CROWN in his side, a little off Z and Y. Read off his mesh, in those axes:
-- the socket runs from 0.9 (its outer end) to 3.9 ahead and from -1.4 to 0.95 toward the crown; its brow is the edge on the
-- crown's side, level to 2.8 ahead and from there down to the snout; the pupil of his crystal stands in it at HEART.
local MIDDLE = -0.43
local AHEAD = Vector3.new(0, -0.2558, 0.9667)
local CROWN = Vector3.new(0, 0.9667, 0.2558)

-- The ember, a cell a pixel: where it is (pixels ahead of the heart, and toward the crown), its tone; "." is
-- none. Its heart is on his pupil, where his eye is seen before it lights (the user's, 2026-12-21: along the brow it stood
-- off his eye).
local PIXEL = 0.3
local HEART = Vector2.new(2.9, -0.2)
local EMBER = table.freeze({
	-- From the crown's side down; the outer end first in each row, the snout's last.
	"dggg..",
	"dggwwg",
	".dgwwg",
})
local TONES: { [string]: Color3 } = table.freeze({ w = HOT, g = GREEN, d = DEEP })
-- The heart's own place in it (its column and row, between its four).
local HEART_AT = Vector2.new(4.5, 2.5)

local Tune = table.freeze({
	-- A socket turned from the lens further than this (the cosine) is not seen; the far eye catches this long after.
	SEEN = 0.12,
	FAR_LATE = 0.12,
	-- The one pixel held before the snap, and the ember bursting out of it: this long, thrown this far past its size.
	HOLD = 0.13,
	OPEN = 0.12,
	THROWN = 0.16,
	-- How deep the ember stands: its middle off the skull's (studs, at the heart), nearer him the further ahead, and how
	-- thick a pixel of it is. Behind the brow's face, before the crystal.
	DEEP = 2.2,
	NARROWS = 0.28,
	THICK = 0.24,
	-- It burns by steps: its pixels are thrown anew this often (a second), each this much smaller or bigger.
	BURNS = 12,
	FLICKER = 0.14,
	-- The pixels off its outer corner: where, off its heart (ahead, toward the crown), how many a second, how
	-- fast they leave, back along his skull; how big, against the fight's.
	CORNER = Vector2.new(-1.17, 0.26),
	SHED = 18,
	SPEED = NumberRange.new(3.2, 5.6),
	SHED_SIZE = 0.36,
	-- Everything round it dark, over so long: the place's own light down to this share of it and its sun to this, the air
	-- with it, a little of a grade, and a black curtain stood this far behind him: whatever the sky does, the eye burns
	-- before the dark.
	DARK_OVER = 0.13,
	DARK = 0.26,
	SUN = 0.05,
	SKY = -0.04,
	CONTRAST = 0.16,
	SATURATION = -0.1,
	CURTAIN = 46,
	CURTAIN_SIZE = Vector3.new(420, 260, 1),
	-- Its light on the bone, one an eye, in the mouth of the socket (as deep as the ember and this far out): his brow and
	-- the socket's walls take it, the rest of him falls off into the dark. Its flicker, the snap's flash.
	LIGHT = 0.3,
	LIGHT_OUT = 0.7,
	FLICKER_LIGHT = 0.07,
	FLASH = 0.7,
	RANGE = 6,
	-- The glint: its heart's and its pixels' size against the fight's, how many of those.
	GLINT_HEART = 0.55,
	GLINT_PIXELS = 0.34,
	GLINT_COUNT = 9,
	-- The line of light, laid level across the picture this far before the lens (nothing of him stands before it): over
	-- so long, stepped thinner this often (a second); with the heave again, this much of it.
	LINE_NEAR = 2.5,
	LINE_SECONDS = 0.3,
	LINE_STEPS = 24,
	LINE_SURGE = 0.6,
	-- The last heave: how much bigger the ember burns.
	SURGE = 0.3,
})

-- What closes the socket behind the ember, black with the dark (his crystal's face in there is a lit green wall): that
-- face and its pupil's, by a corner of each and its two neighbours', as his mesh has them, and how far past those it is
-- laid (shares of the way to each: from, to; studs thick).
type TPane = { From: Vector3, Along: Vector3, Up: Vector3, Ahead: NumberRange, High: NumberRange, Thick: number }
local PANES: { TPane } = table.freeze({
	{
		From = Vector3.new(1.65, 1.14, 0.93),
		Along = Vector3.new(1.12, 0.3, 3.13),
		Up = Vector3.new(1.78, -1.64, -0.09),
		Ahead = NumberRange.new(-0.25, 1.5),
		High = NumberRange.new(-0.05, 1.5),
		Thick = 0.02,
	},
	{
		From = Vector3.new(1.61, -0.51, 2.56),
		Along = Vector3.new(1.54, -0.73, 3.15),
		Up = Vector3.new(1.64, -1.11, 2.33),
		Ahead = NumberRange.new(-0.05, 1.05),
		High = NumberRange.new(-0.05, 1.05),
		Thick = 0.5,
	},
})

-- The line's steps, each a flat piece over the last: how long and how thick (studs, as at the ember), and its tone.
local LINE = table.freeze({
	{ Long = 60, Thick = 0.1, Color = GREEN },
	{ Long = 15, Thick = 0.24, Color = GREEN },
	{ Long = 9, Thick = 0.24, Color = HOT },
	{ Long = 4, Thick = 0.48, Color = HOT },
	-- Across it, the glint's own upright.
	{ Long = 0.5, Thick = 2.6, Color = HOT },
})

type TPixel = { Part: Part, Offset: CFrame, Size: Vector3, IsHeart: boolean, Share: number }
type TEye = {
	-- Its side of the skull: 1 its +X, -1 the other.
	Side: number,
	Late: number,
	Folder: Folder,
	Pixels: { TPixel },
	Panes: { Part },
	Lamp: Part,
	Light: PointLight,
	-- Where its pixels stream from, and the fight's own emitter for them (nil while his kit is not in the place).
	Corner: Part,
	Shed: ParticleEmitter?,
	Glints: { ParticleEmitter },
	Line: { Part },
	Owed: number,
	BurntAt: number,
	IsLit: boolean,
}
export type TEyeFire = {
	Eyes: { TEye },
	Clock: number,
	Curtain: Part,
	Grade: ColorCorrectionEffect,
	-- The place's light as it was, and how far it is down.
	Day: {
		Brightness: number,
		Ambient: Color3,
		OutdoorAmbient: Color3,
		Diffuse: number,
		Air: Atmosphere?,
		AirColor: Color3,
		AirDecay: Color3,
		Glare: number,
	},
	Dark: number,
	-- Its catch is not heard: the scene has a sound of its own for it (the boss's story scenes).
	IsSilent: boolean,
}

-- A place in the socket on the skull's `side` (its own frame): `at` ahead and toward the crown, `out` studs off his middle
-- at the heart, nearer it further ahead as the socket's mouth is.
local function inSocket(side: number, at: Vector2, out: number): Vector3
	local off = out - Tune.NARROWS * (at.X - HEART.X)
	return AHEAD * at.X + CROWN * at.Y + Vector3.xAxis * (MIDDLE + side * off)
end

-- The ember's heart in the socket on the skull's +X side (`side` 1) or the other (-1), the skull at `skull`.
function EyeFire.Socket(skull: CFrame, side: number): Vector3
	return skull * inSocket(side, HEART, Tune.DEEP)
end

local function newPart(name: string, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	part.Parent = parent
	return part
end

-- The ember's pixels, along his bone's own axes, unseen.
local function newPixels(side: number, folder: Folder): { TPixel }
	local pixels = {}
	for row, cells in EMBER do
		for column = 1, #cells do
			local tone = string.sub(cells, column, column)
			local color = TONES[tone]
			if not color then continue end
			local at = HEART + Vector2.new(column - HEART_AT.X, HEART_AT.Y - row) * PIXEL
			local part = newPart("Ember", folder)
			part.Material, part.Color = Enum.Material.Neon, color
			table.insert(pixels, {
				Part = part,
				Offset = CFrame.fromMatrix(inSocket(side, at, Tune.DEEP), Vector3.xAxis, CROWN),
				Size = Vector3.new(Tune.THICK, PIXEL, PIXEL),
				IsHeart = tone == "w",
				Share = 1,
			})
		end
	end
	return pixels
end

-- An emitter of his kit's (the fight's, made to be seen across the arena) cut down to `share` of its size for nine studs
-- off, in this fire's green; nil while the kit is not in the place.
local function ofKit(name: string, layer: string, share: number, from: Color3, parent: Instance): ParticleEmitter?
	local emitter = trexFx.Emitter(name, layer)
	if not emitter then return nil end
	emitter.Enabled = false
	emitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, from),
		ColorSequenceKeypoint.new(0.4, GREEN),
		ColorSequenceKeypoint.new(1, DEEP),
	})
	local sizes = {}
	for i, key in emitter.Size.Keypoints do
		sizes[i] = NumberSequenceKeypoint.new(key.Time, key.Value * share, key.Envelope * share)
	end
	emitter.Size = NumberSequence.new(sizes)
	emitter.Parent = parent
	return emitter
end

-- The trail off his eyes, let stream by hand.
local function newShed(corner: Part): ParticleEmitter?
	local shed = ofKit("Glare", "Trail", Tune.SHED_SIZE, GREEN, corner)
	if not shed then return nil end
	shed.EmissionDirection = Enum.NormalId.Front
	shed.Speed = Tune.SPEED
	shed.SpreadAngle = Vector2.new(9, 9)
	shed.Lifetime = NumberRange.new(0.4, 0.7)
	shed.Drag = 1.2
	shed.ZOffset = 0
	return shed
end

-- Lit in the sockets of the skull at `skull` seen from `lens`, the near one first; `isSilent`: unheard as it catches.
function EyeFire.New(skull: CFrame, lens: Vector3, isSilent: boolean?): TEyeFire
	-- Glowing black, so no light of the place's shows on it.
	local curtain = newPart("EyeDark", Workspace)
	curtain.Material, curtain.Color = Enum.Material.Neon, BLACK
	curtain.Size = Tune.CURTAIN_SIZE
	local away = (skull.Position - lens) * Vector3.new(1, 0, 1)
	away = if away.Magnitude > 1e-3 then away.Unit else Vector3.zAxis
	curtain.CFrame = CFrame.lookAt(skull.Position + away * Tune.CURTAIN, skull.Position + away * (Tune.CURTAIN + 1))
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "StationRage"
	grade.Parent = Lighting
	local air = Lighting:FindFirstChildWhichIsA("Atmosphere")
	local lit: { TEye } = {}
	local near = if skull:PointToObjectSpace(lens).X >= MIDDLE then 1 else -1
	for i, side in { near, -near } do
		local toLens = (lens - EyeFire.Socket(skull, side)).Unit
		if i > 1 and (skull.XVector * side):Dot(toLens) < Tune.SEEN then continue end
		local folder = Instance.new("Folder")
		folder.Name = "Eye"
		folder.Parent = Workspace
		local panes = {}
		for k in PANES do
			local pane = newPart("Pane", folder)
			pane.Material, pane.Color = Enum.Material.Neon, BLACK
			panes[k] = pane
		end
		local lamp, corner = newPart("Lamp", folder), newPart("Corner", folder)
		local glints = {}
		local heart = ofKit("Glint", "Core", Tune.GLINT_HEART, HOT, lamp)
		local pixels = ofKit("Glint", "Pixels", Tune.GLINT_PIXELS, HOT, lamp)
		if heart and pixels then
			table.insert(glints, heart)
			table.insert(glints, pixels)
		end
		local line = {}
		for k, step in LINE do
			local piece = newPart("Line", folder)
			piece.Material, piece.Color = Enum.Material.Neon, step.Color
			line[k] = piece
		end
		local light = Instance.new("PointLight")
		light.Color = LIGHT
		light.Range = Tune.RANGE
		light.Brightness = 0
		light.Shadows = false
		light.Parent = lamp
		table.insert(lit, {
			Side = side,
			Late = if i == 1 then 0 else Tune.FAR_LATE,
			Folder = folder,
			Pixels = newPixels(side, folder),
			Panes = panes,
			Lamp = lamp,
			Light = light,
			Corner = corner,
			Shed = newShed(corner),
			Glints = glints,
			Line = line,
			Owed = 0,
			BurntAt = -math.huge,
			IsLit = false,
		})
	end
	return {
		Eyes = lit,
		Clock = 0,
		Curtain = curtain,
		Grade = grade,
		Day = {
			Brightness = Lighting.Brightness,
			Ambient = Lighting.Ambient,
			OutdoorAmbient = Lighting.OutdoorAmbient,
			Diffuse = Lighting.EnvironmentDiffuseScale,
			Air = air,
			AirColor = if air then air.Color else NIGHT,
			AirDecay = if air then air.Decay else NIGHT,
			Glare = if air then air.Glare else 0,
		},
		Dark = 0,
		IsSilent = isSilent == true,
	}
end

-- The black in `eye`'s socket where the skull is now, `dark` of the way there.
local function shut(eye: TEye, skull: CFrame, dark: number)
	local function at(point: Vector3): Vector3
		return skull * Vector3.new(MIDDLE + eye.Side * (point.X - MIDDLE), point.Y, point.Z)
	end
	for k, pane in eye.Panes do
		local spec = PANES[k]
		local from = at(spec.From)
		local along, up = at(spec.Along) - from, at(spec.Up) - from
		local right = along.Unit
		local out = right:Cross(up).Unit
		out = if out:Dot(skull.XVector) * eye.Side > 0 then out else -out
		local high = up - right * up:Dot(right)
		local ahead, tall = spec.Ahead, spec.High
		pane.Size =
			Vector3.new(along.Magnitude * (ahead.Max - ahead.Min), high.Magnitude * (tall.Max - tall.Min), spec.Thick)
		-- Its face a hair before his.
		pane.CFrame = CFrame.fromMatrix(
			from
				+ along * (ahead.Min + ahead.Max) / 2
				+ high * (tall.Min + tall.Max) / 2
				+ out * (0.04 - spec.Thick / 2),
			right,
			high.Unit
		)
		pane.Transparency = 1 - dark
	end
end

-- The place's light `dark` of the way down (0 to 1), written when it moves.
local function dim(fire: TEyeFire, dark: number)
	if dark == fire.Dark then return end
	fire.Dark = dark
	local left = 1 - (1 - Tune.DARK) * dark
	local day = fire.Day
	Lighting.Brightness = day.Brightness * (1 - (1 - Tune.SUN) * dark)
	Lighting.Ambient = Color3.new():Lerp(day.Ambient, left)
	Lighting.OutdoorAmbient = Color3.new():Lerp(day.OutdoorAmbient, left)
	Lighting.EnvironmentDiffuseScale = day.Diffuse * left
	local air = day.Air
	if air then
		air.Color = NIGHT:Lerp(day.AirColor, 1 - dark)
		air.Decay = NIGHT:Lerp(day.AirDecay, 1 - dark)
		air.Glare = day.Glare * (1 - dark)
	end
	fire.Curtain.Transparency = 1 - dark
	local grade = fire.Grade
	grade.Brightness = Tune.SKY * dark
	grade.Contrast = Tune.CONTRAST * dark
	grade.Saturation = Tune.SATURATION * dark
end

-- The ember's pixels where the skull is, `age` seconds after the snap (before it: one pixel of its heart alone).
local function burn(eye: TEye, skull: CFrame, clock: number, age: number, surge: number)
	-- Its edges jump, its heart never.
	local isThrown = clock - eye.BurntAt >= 1 / Tune.BURNS
	if isThrown then eye.BurntAt = clock end
	local open = math.clamp(age / Tune.OPEN, 0, 1)
	local size = open * (1 + Tune.THROWN * (1 - Curve.Ease((age - Tune.OPEN) / 0.2)) + Tune.SURGE * surge)
	-- The point of light: the first pixel of its heart alone.
	local isFirst = age < 0
	for _, pixel in eye.Pixels do
		if isThrown and not pixel.IsHeart then pixel.Share = 1 + (math.random() * 2 - 1) * Tune.FLICKER end
		local share = size * pixel.Share
		if isFirst and pixel.IsHeart then
			share, isFirst = 0.8, false
		end
		pixel.Part.Transparency = if share > 0.02 then 0 else 1
		-- As thick as ever: grown toward him or the lens it came through his brow.
		pixel.Part.Size =
			Vector3.new(pixel.Size.X, pixel.Size.Y * math.max(share, 0.02), pixel.Size.Z * math.max(share, 0.02))
		pixel.Part.CFrame = skull * pixel.Offset
	end
end

-- The line of light through the heart at `heart`, `left` of it (1 whole, 0 gone), level with the picture `lens` takes.
local function draw(eye: TEye, heart: Vector3, lens: CFrame, left: number)
	left = math.ceil(left * Tune.LINE_SECONDS * Tune.LINE_STEPS) / (Tune.LINE_SECONDS * Tune.LINE_STEPS)
	local to = heart - lens.Position
	local near = math.min(Tune.LINE_NEAR / to.Magnitude, 1)
	local at = CFrame.fromMatrix(lens.Position + to * near, lens.RightVector, lens.UpVector)
	for k, piece in eye.Line do
		local step = LINE[k]
		-- The short thick steps go first, the long thin one last.
		local size = math.clamp(left * #LINE - (k - 1) * 0.8, 0, 1)
		piece.Transparency = if size > 0 then 0 else 1
		if size <= 0 then continue end
		piece.Size = Vector3.new(step.Long * near * (0.5 + 0.5 * size), step.Thick * near * size, 0.01)
		piece.CFrame = at * CFrame.new(0, 0, 0.012 * k)
	end
end

-- A frame of it on the skull at `skull`, seen by `lens`; `surge` (0 to 1) how far into its last heave it is.
function EyeFire.Step(fire: TEyeFire, dt: number, skull: CFrame, lens: CFrame, surge: number)
	fire.Clock += dt
	local t = fire.Clock
	-- Dark round it from the first pixel of light; the snap throws it back up for a frame or two.
	local down = Curve.Ease(t / Tune.DARK_OVER)
	local snap = if t >= Tune.HOLD then math.exp((Tune.HOLD - t) * 14) else 0
	dim(fire, math.round(down * (1 - 0.6 * snap) * 40) / 40)

	for i, eye in fire.Eyes do
		local heart = EyeFire.Socket(skull, eye.Side)
		shut(eye, skull, down)
		local age = t - Tune.HOLD - eye.Late
		burn(eye, skull, t, age, surge)
		eye.Lamp.CFrame = CFrame.new(skull * inSocket(eye.Side, HEART, Tune.DEEP + Tune.LIGHT_OUT))
		if age < 0 then continue end
		if not eye.IsLit then
			eye.IsLit = true
			for k, glint in eye.Glints do
				fxBudget.Emit(glint, if k == 1 then 1 else Tune.GLINT_COUNT, heart)
			end
			if i == 1 and not fire.IsSilent then SoundsCore.PlayFlatNamed("Station.Photo", "EyeCatches") end
		end
		draw(eye, heart, lens, math.max(1 - age / Tune.LINE_SECONDS, Tune.LINE_SURGE * surge * surge))
		local flicker = math.sin(t * 9.3 + i * 2) * 0.6 + math.sin(t * 15.1 + i) * 0.4
		eye.Light.Brightness = Tune.LIGHT
			+ Tune.FLICKER_LIGHT * flicker
			+ (Tune.FLASH - Tune.LIGHT) * math.max(math.exp(-age * 12), surge * surge * 0.6)

		-- Back along his skull off the ember's outer corner, left where it was by every move of the head.
		local shed = eye.Shed
		if not shed then continue end
		local from = skull * inSocket(eye.Side, HEART + Tune.CORNER, Tune.DEEP + 0.25)
		eye.Corner.CFrame = CFrame.lookAlong(from, skull:VectorToWorldSpace(-AHEAD + Vector3.xAxis * eye.Side * 0.3))
		eye.Owed += Tune.SHED * (1 + surge) * dt
		local count = math.floor(eye.Owed)
		eye.Owed -= count
		if count > 0 then fxBudget.Emit(shed, count, from) end
	end
end

-- How much of the way it has caught (0 to 1): his crystals wake with it.
function EyeFire.Caught(fire: TEyeFire): number
	return Curve.Span(fire.Clock, Tune.HOLD, Tune.HOLD + 0.25)
end

function EyeFire.Destroy(fire: TEyeFire)
	dim(fire, 0)
	for _, eye in fire.Eyes do
		eye.Folder:Destroy()
	end
	fire.Curtain:Destroy()
	fire.Grade:Destroy()
	table.clear(fire.Eyes)
end

return EyeFire
