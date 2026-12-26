--!nonstrict
-- A gun drawn as its own model with its shadow under it: two ViewportFrames holding a copy each, framed side on with
-- the barrel to the right, the lower one drawn black. One frame draws its contents once, so the shadow has to be a
-- second frame. A gun or a look shown still is its render instead (Gun: TGun.Icon, Look: TLook.Icon, no
-- ViewportFrame), at the size this framing gives it; the live picture is for what is painted.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local equipmentPieces = require(script.Parent.Parent.Utils.equipmentPieces)
local lookPaint = require(script.Parent.Parent.Utils.lookPaint)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local TData = require(ReplicatedStorage.Types.TData)

local create = vide.create
local Palette = Theme.Palette
local GUNS = DataCore.Weapons.ById
-- A piece of equipment is seen from its front-left a little above, as it would be worn: a body's front is -Z, so the
-- camera swings half a turn and a little more round it.
local EQUIPMENT_YAW_DEG = 205
local EQUIPMENT_PITCH_DEG = 14
-- A pair (the shoulders) is pulled this far in across the body, so it fills its picture.
local EQUIPMENT_SPREAD = 0.5

-- A long lens, so the gun reads flat like the designer's glyphs, with this much air round it.
local FOV = 12
local MARGIN = 1.2
local AMBIENT = Color3.fromRGB(200, 200, 200)
local LIGHT = Color3.fromRGB(196, 188, 172)
-- Where the key light travels in the camera's own frame: past it, down and to the right, so it always comes over the
-- camera's left shoulder.
local KEY_LIGHT = Vector3.new(0.44, -0.64, -0.63).Unit
-- A viewport blends its edge pixels toward its BackgroundColor3 even when the background is transparent, so the
-- default white leaves a light line round the model.
local FRINGE = Color3.new()
-- The shadow falls straight down by this share of the picture, and is this far from solid. A share, so a small icon
-- and a big stage sit as close over theirs: 10 px under the Index stage's 340 px enemy, as close as a chest's.
local SHADOW_DROP = 10 / 340
local SHADOW_TRANSPARENCY = 0.3

-- What to draw: a model (copied, never touched), where its axes sit and which way its barrel and top face.
export type TPicture = {
	Model: Model,
	Origin: Vector3,
	Barrel: Vector3,
	Up: Vector3,
}

local GunPicture = {}

-- A light that is nearly flat, for a model made of plain coloured parts (an ability's, an upgrade's): every face
-- keeps its own colour on a dark card. Passed as a picture's `Ambient` and `Light`.
GunPicture.FLAT_AMBIENT = Color3.fromRGB(236, 236, 236)
GunPicture.FLAT_LIGHT = Color3.fromRGB(150, 146, 136)
-- How far a gun on a card is turned in its own plane, in degrees (a `Rotation`): the barrel climbs to the right.
-- One value, so a gun stands the same on the weapon upgrade card in a match and on the lobby's weapons screen.
GunPicture.CARD_TILT = -18
-- The ring (Gun's Rim) round a gun on a dark card: most are nearly black, and lost on it.
GunPicture.DARK_RIM = Palette.Steel:Lerp(Palette.White, 0.35)
-- The standard fitted box: a gun leaned FIT_LEAN in a box this shape is drawn as big as its leaned outline lets it, so a
-- long gun fills the width and a short one the height and they read the same size side by side (in a square a revolver
-- came out twice a rifle). Each gun's `Even` picture puts its shadow as far under it on screen as any other's and its
-- `Rim` picture rings it, both baked for this box's shape (Assets/ui/rendered/guns/even.py): a box of another shape or
-- lean draws them unevenly again. UI.md, "Guns in the standard box".
GunPicture.FIT = Vector2.new(252, 132)
GunPicture.FIT_LEAN = -GunPicture.CARD_TILT
-- The shadow's drop and fade, for another picture drawn the same way (an enemy's in the Index).
GunPicture.SHADOW_DROP = SHADOW_DROP
GunPicture.SHADOW_TRANSPARENCY = SHADOW_TRANSPARENCY

-- By gun record (a look's is its own: GunsCore.Look).
local gunCache: { [TData.TGun]: TPicture | false } = {}

-- The picture of `gun`'s model (a record in its look, as GunsCore.Look gives it), or nil when the place has no model
-- for it.
function GunPicture.OfGun(gun: TData.TGun): TPicture?
	local cached = gunCache[gun]
	if cached ~= nil then return cached or nil end

	local model = GunsCore.GetModel(gun)
	local picture: TPicture | false = false
	if model then
		local view = gun.PictureView
		if view then
			picture = GunPicture.FromModel(model, view.YawDeg, view.PitchDeg, view.RollDeg)
		else
			local axes = GunsCore.FindAxes(model, gun)
			picture = { Model = model, Origin = axes.Position, Barrel = axes.XVector, Up = axes.YVector }
		end

		local tiltDeg = gun.PictureTiltDeg
		if picture and tiltDeg then
			-- The camera's right turned down from the barrel, so the barrel climbs on the screen.
			local cos, sin = math.cos(math.rad(tiltDeg)), math.sin(math.rad(tiltDeg))
			local barrel, up = picture.Barrel, picture.Up
			picture.Barrel = barrel * cos - up * sin
			picture.Up = up * cos + barrel * sin
		end
	end

	gunCache[gun] = picture
	return picture or nil
end

-- The picture of gun `gunId`'s model in its look number `look` (GunsCore.Look; its own without one), or nil when the
-- place has no model for it.
function GunPicture.FromGun(gunId: number, look: number?): TPicture?
	local base = GUNS[gunId]
	return if base then GunPicture.OfGun(GunsCore.Look(base, look or 0)) else nil
end

-- The picture of `model`, one built with its front to +Z, looked at from `yawDeg` round it from its front and
-- `pitchDeg` over it. With `rollDeg`, its up is first turned that far about its +Z: a model built lying down along X
-- stands on its +X end at 90, and the turn and the tilt then go round it standing.
function GunPicture.FromModel(model: Model, yawDeg: number, pitchDeg: number, rollDeg: number?): TPicture
	-- The camera stands off the picture's right crossed with its up.
	local frame = CFrame.Angles(0, 0, math.rad(rollDeg or 0))
		* CFrame.Angles(0, math.rad(yawDeg), 0)
		* CFrame.Angles(-math.rad(pitchDeg), 0, 0)
	return { Model = model, Origin = model:GetBoundingBox().Position, Barrel = frame.XVector, Up = frame.YVector }
end

-- What a twin's name ends in (the Shark Launcher's black giant, the Frog Launcher's purple bullfrog).
local TWIN_ENDINGS = table.freeze({ "Black", "Bull" })

-- Whether `name` is a twin of a piece `model` also has.
local function isTwin(model: Model, name: string): boolean
	for _, ending in TWIN_ENDINGS do
		local length = #ending
		if string.sub(name, -length) == ending and model:FindFirstChild(string.sub(name, 1, -length - 1)) then
			return true
		end
	end
	return false
end

-- A piece's twin (the Shark Launcher's giant, "SharkBlack" beside "Shark"; the Frog Launcher's bullfrog, "FrogBull"
-- beside "Frog": GunsCore.PIECES) lies exactly on its piece and is shown only while the giant is next; in a picture of
-- a copy of the gun (a viewport's, the armoury's) the piece is drawn, never both fighting in one place.
function GunPicture.HideTwins(model: Model)
	for _, piece in model:GetChildren() do
		if not isTwin(model, piece.Name) then continue end
		for _, part in piece:GetDescendants() do
			if part:IsA("BasePart") then part.Transparency = 1 end
		end
	end
end

-- By look Id.
local fromEquipmentCache: { [number]: TPicture | false } = {}

-- The picture of an equipment look by its Id (EquipmentCore.TLook: a piece's Id is its own look's, so a piece's Id
-- draws the piece), its accessories laid out as worn (equipmentPieces.Arrange), or nil when the place has no model for
-- it.
function GunPicture.FromEquipment(lookId: number): TPicture?
	local key = lookId
	local cached = fromEquipmentCache[key]
	if cached ~= nil then return cached or nil end

	local look = EquipmentCore.LookById[lookId]
	-- An aura has no model (TCosmetic.Picture is drawn in its place).
	local accessories = if look and look.ModelName ~= "" then equipmentPieces.CloneModel(look.ModelName) else {}
	local picture: TPicture | false = false
	if #accessories > 0 then
		picture = GunPicture.FromModel(
			equipmentPieces.Arrange(accessories, EQUIPMENT_SPREAD),
			EQUIPMENT_YAW_DEG,
			EQUIPMENT_PITCH_DEG
		)
	end

	fromEquipmentCache[key] = picture
	return picture or nil
end

-- How far the gun's parts reach along an axis from `origin`, both ways. A part named Unframed is passed over (a posed
-- skinned mesh, whose own box does not follow its bones: an unseen box stands for what it shows).
local function reach(model: Model, origin: Vector3, axis: Vector3): (number, number)
	local low, high = math.huge, -math.huge
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") or part.Name == "Unframed" then continue end
		local cframe, size = part.CFrame, part.Size
		local along = (cframe.Position - origin):Dot(axis)
		local half = math.abs(cframe.RightVector:Dot(axis)) * size.X / 2
			+ math.abs(cframe.UpVector:Dot(axis)) * size.Y / 2
			+ math.abs(cframe.LookVector:Dot(axis)) * size.Z / 2
		low = math.min(low, along - half)
		high = math.max(high, along + half)
	end

	return low, high
end

-- Where the camera stands for `picture`: side on, rolled so the barrel climbs `leanDeg` to the right. The fit is of
-- the leaned gun WITH its shadow: a gun as tall as it is long (a pistol) grows past a box fitted to it lying flat once
-- it is turned, and sits off the middle of it; and the shadow under the gun is part of what is seen, so the two
-- together are centred, not the gun. With `aspect` (the box's width over its height) the gun is fitted inside the box
-- both ways instead of to its height alone. `drop` lowers the picture by that share of the box (the camera rises),
-- for a box with more room under its middle than over it. Also returns the point a turn of the camera goes round.
local function framing(picture: TPicture, leanDeg: number, aspect: number?): (Vector3, Vector3, number, Vector3)
	local lean = math.rad(leanDeg)
	local barrel, up, origin, model = picture.Barrel, picture.Up, picture.Origin, picture.Model
	local right = barrel * math.cos(lean) - up * math.sin(lean)
	local top = barrel * math.sin(lean) + up * math.cos(lean)
	local leftX, rightX = reach(model, origin, right)
	local downY, upY = reach(model, origin, top)
	-- The box's height in studs: the gun's width, or its height and the shadow's drop under it (a share of this side).
	local span = math.max((rightX - leftX) / (aspect or 1), (upY - downY) / (1 - SHADOW_DROP * MARGIN)) * MARGIN
	local center = origin + right * (leftX + rightX) / 2 + top * ((downY + upY) / 2 - SHADOW_DROP * span / 2)
	return right, top, span, center
end

local function stand(picture: TPicture, leanDeg: number, aspect: number?, drop: number?): (CFrame, Vector3)
	local right, top, span, center = framing(picture, leanDeg, aspect)
	local distance = span / 2 / math.tan(math.rad(FOV / 2))
	local eye = center + top * (drop or 0) * span + right:Cross(top) * distance
	return CFrame.fromMatrix(eye, right, top), center
end

-- One of the two frames. The shadow is lit by nothing and multiplied to black on the way out, so Neon, which ignores
-- the light, is black too.
local function layer(isShadow: boolean, ambient: Color3, light: Color3, props: { [any]: any }): ViewportFrame
	local camera = create("Camera")({ FieldOfView = FOV })
	return create("ViewportFrame")({
		Name = if isShadow then "Shadow" else "Art",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BackgroundColor3 = FRINGE,
		Ambient = if isShadow then FRINGE else ambient,
		LightColor = if isShadow then FRINGE else light,
		ImageColor3 = if isShadow then FRINGE else Palette.White,
		ZIndex = if isShadow then 1 else 2,
		CurrentCamera = camera,
		camera,
		props,
	}) :: ViewportFrame
end

-- A box drawing whatever `picture` returns (nil draws nothing), redrawn when it changes. `spec.Lean` is how far the
-- barrel climbs at rest, in degrees, fitted to the box (stand). `spec.Fit` is the box's size when the gun must stay
-- inside it (a ViewportFrame clips to itself): without it the gun is fitted to the box's height alone and a box
-- narrower than the gun cuts its ends off. The rest of `spec` may be sources: Rotation (a turn of the picture in its
-- own plane on top of that, in degrees, about the box's middle) and Transparency (0 shown, 1 gone), Tint (multiplies
-- the gun's colours, white by default: grey for one not yet owned), Yaw (the camera swung this many degrees round the
-- gun's up, for a gun turning on a stand) and Pitch (the camera swung this many degrees over it first, round the
-- picture's own across, so a tip is toward the viewer whatever the turn). `spec.Ambient` and `spec.Light` replace the
-- light the picture is drawn under. `spec.Drop` lowers the picture by that share of the box (stand). `spec.Paint` (a
-- source) repaints an equipment look's copy (lookPaint): { Model = its model's name, Paints = a ColorsCore.TPaint a
-- colour slot }, or nil for its own colours. They go to the two frames rather than the box: the shadow turns about its
-- own middle, so it falls straight down whatever the turn, and it fades with the gun. `props` are the box's own;
-- scaling the box moves the shadow out with the gun.
function GunPicture.Build(picture: () -> TPicture?, spec: { [any]: any }, props: { [any]: any }): Frame
	local fade = spec.Transparency
	local leanDeg = spec.Lean or 0
	local aspect = if spec.Fit then spec.Fit.X / spec.Fit.Y else nil
	local faded = function(): number
		return if type(fade) == "function" then fade() else fade or 0
	end

	local ambient, lightColor = spec.Ambient or AMBIENT, spec.Light or LIGHT
	local shadow = layer(true, ambient, lightColor, {
		Position = UDim2.fromScale(0.5, 0.5 + SHADOW_DROP),
		Rotation = spec.Rotation,
		ImageTransparency = function()
			return SHADOW_TRANSPARENCY + (1 - SHADOW_TRANSPARENCY) * faded()
		end,
	})
	local art = layer(false, ambient, lightColor, {
		Position = UDim2.fromScale(0.5, 0.5),
		Rotation = spec.Rotation,
		ImageTransparency = faded,
		ImageColor3 = spec.Tint,
	})

	-- The two frames and the copy each holds; the copies are replaced when the picture changes.
	local frames = { shadow, art }
	local copies: { Model } = {}
	-- The camera at rest and what it looks at, for a Yaw to swing it round.
	local rest, pivot = CFrame.identity, Vector3.zero
	local up = Vector3.yAxis
	local yaw, pitch = spec.Yaw, spec.Pitch
	local function aim()
		local cframe = rest
		if yaw or pitch then
			local turn = if yaw then CFrame.fromAxisAngle(up, math.rad(yaw())) else CFrame.identity
			if pitch then
				turn *= CFrame.fromAxisAngle(rest.XVector, math.rad(pitch()))
			end
			cframe = CFrame.new(pivot) * turn * (CFrame.new(-pivot) * rest)
		end
		for _, viewport in frames do
			(viewport.CurrentCamera :: Camera).CFrame = cframe
		end
	end
	local function clear()
		for _, copy in copies do
			copy:Destroy()
		end
		table.clear(copies)
	end
	-- The drawn copy painted as `spec.Paint` says; the shadow is black whatever its colours.
	local paint = spec.Paint
	local function painted()
		local drawn = copies[2]
		local wanted = if paint and drawn then paint() else nil
		if not wanted then return end
		local parts = {}
		for _, part in drawn:GetDescendants() do
			if part:IsA("BasePart") then table.insert(parts, part) end
		end
		-- On a phone's screen a card is a few dozen px of model: the far size, a quarter of the memory and less time.
		local isSmall = GuiService.ViewportDisplaySize == Enum.DisplaySize.Small
		lookPaint.Paint(parts, wanted.Model, wanted.Paints, if isSmall then lookPaint.FAR_SCALE else nil)
	end

	vide.effect(function()
		local current = picture()
		vide.untrack(function()
			clear()
			if not current then return end
			local frame, center = stand(current, leanDeg, aspect, spec.Drop)
			rest, pivot, up = frame, center, current.Up
			aim()
			local light = frame:VectorToWorldSpace(KEY_LIGHT)
			for index, viewport in frames do
				viewport.LightDirection = light
				local copy = current.Model:Clone()
				GunPicture.HideTwins(copy)
				copy.Parent = viewport
				copies[index] = copy
			end
			painted()
		end)
	end)
	vide.cleanup(clear)
	local function repaint()
		if not paint then return end
		paint()
		vide.untrack(painted)
	end
	if paint then vide.effect(repaint) end
	-- The camera follows the turn on its own, without copying the gun again.
	local function follow()
		if yaw then yaw() end
		if pitch then pitch() end
		vide.untrack(aim)
	end
	if yaw or pitch then vide.effect(follow) end

	return create("Frame")({
		BackgroundTransparency = 1,
		shadow,
		art,
		props,
	}) :: Frame
end

-- The side of a still gun's render (its level picture in a square box) as a share of the box's height, for the gun
-- drawn as Build would fit it at `leanDeg` in a box `aspect` times as wide as tall: the two framings' spans compared.
local function stillSize(picture: TPicture?, leanDeg: number, aspect: number?): number
	if not picture then return 1 end
	local _, _, level = framing(picture, 0)
	local _, _, leaned = framing(picture, leanDeg, aspect)
	return level / leaned
end

-- The gun `gun()` returns (a record in its look, GunsCore.Look; nil draws nothing) as its render (TGun.Icon: no
-- ViewportFrame), the size Build fits its live picture to and turned by its lean: the render is the level picture of a
-- square box, so it is drawn as big as the leaned fit makes the gun, measured from the model's parts (no camera, no
-- copy). `spec` is Build's: Lean, Fit, and the sources Rotation, Transparency and Tint; Yaw and Pitch turn nothing
-- (the render is still). In the standard box (FIT, FIT_LEAN), `Even` draws the gun's Even picture (its shadow as far under
-- it as every other gun's) and `Rim`, a colour (or a source of one), rings it in that colour, faded by `RimTransparency`
-- (a source; Transparency's by default). A gun with no such picture draws its own and no rim. `Wash` (a source, 0 to 1:
-- a pressed card's Hand.Wash) whitens the Even picture as much as the card it is on, its white twin faded in over it
-- and its rim taken to white: a tint cannot whiten a picture in colour. `props` are the box's own.
function GunPicture.Gun(gun: () -> TData.TGun?, spec: { [any]: any }, props: { [any]: any }): Frame
	local leanDeg = spec.Lean or 0
	local aspect = if spec.Fit then spec.Fit.X / spec.Fit.Y else nil
	local rotation = spec.Rotation
	local isEven = spec.Even == true
	local rim = spec.Rim
	local wash = spec.Wash
	-- Level in a square box it is the render as it was taken; anything else is measured off the gun's parts.
	local size = if leanDeg == 0 and aspect == nil
		then UDim2.fromScale(1, 1)
		else function(): UDim2
			local current = gun()
			local scale = if current then stillSize(GunPicture.OfGun(current), leanDeg, aspect) else 1
			return UDim2.fromScale(scale, scale)
		end

	local turned = if type(rotation) == "function"
		then function(): number
			return rotation() - leanDeg
		end
		else (rotation or 0) - leanDeg
	-- One of the gun's pictures by its Icon and a suffix, the gun's own where it has none.
	local function named(suffix: string, fallback: boolean): () -> string?
		return function()
			local current = gun()
			if not current then return nil end
			-- The rim and the white twin are outlines: a gold gun's are its own look's.
			local icon = if current.IsGold and suffix ~= "Even"
				then string.sub(current.Icon, 1, -#"Gold" - 1)
				else current.Icon
			local wanted = `{icon}{suffix}`
			if Icons.Pictures[wanted] then return wanted end
			return if fallback then current.Icon else nil
		end
	end

	return create("Frame")({
		BackgroundTransparency = 1,
		props,
		if rim
			then Components.Picture(named("Rim", false), {
				Name = "Rim",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				SizeConstraint = Enum.SizeConstraint.RelativeYY,
				Size = size,
				Rotation = turned,
				ImageTransparency = spec.RimTransparency or spec.Transparency,
				ImageColor3 = if wash
					then function(): Color3
						local color = if type(rim) == "function" then rim() else rim
						return color:Lerp(Palette.White, math.clamp(wash(), 0, 1))
					end
					else rim,
			})
			else nil,
		Components.Picture(
			if isEven
				then named("Even", true)
				else function()
					local current = gun()
					return if current then current.Icon else nil
				end,
			{
				Name = "Render",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				-- As Build's camera: the box's height sets the scale.
				SizeConstraint = Enum.SizeConstraint.RelativeYY,
				Size = size,
				Rotation = turned,
				ImageTransparency = spec.Transparency,
				ImageColor3 = spec.Tint,
			}
		),
		if wash and isEven
			then Components.Picture(named("EvenWhite", false), {
				Name = "Washed",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				SizeConstraint = Enum.SizeConstraint.RelativeYY,
				Size = size,
				Rotation = turned,
				Visible = function()
					return wash() > 0.001
				end,
				ImageTransparency = function()
					return 1 - math.clamp(wash(), 0, 1)
				end,
			})
			else nil,
	}) :: Frame
end

-- The equipment look `lookId()` returns (EquipmentCore.TLook's Id; 0 draws nothing) as its render (TLook.Icon: no
-- ViewportFrame), as Build drew FromEquipment in a square box, its shadow in it. `spec` takes the sources Rotation,
-- Transparency and Tint. `props` are the box's own (square).
function GunPicture.Look(lookId: () -> number, spec: { [any]: any }, props: { [any]: any }): Frame
	return create("Frame")({
		BackgroundTransparency = 1,
		props,
		Components.Picture(function()
			local look = EquipmentCore.LookById[lookId()]
			return if look then look.Icon else nil
		end, {
			Name = "Render",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			Rotation = spec.Rotation,
			ImageTransparency = spec.Transparency,
			ImageColor3 = spec.Tint,
		}),
	}) :: Frame
end

return GunPicture
