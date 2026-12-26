-- What stands loose in a story scene: its crystals, each on a way of its own and changing looks, its lamps, its rays of
-- light and the meteor's violet crystals round the dig.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local meteorFx = require(script.Parent.Parent.meteorFx)
local meteorPieces = require(script.Parent.Parent.meteorPieces)
local Ground = require(script.Parent.Ground)
local Piece = require(script.Parent.Piece)
local Track = require(script.Parent.Track)
local Types = require(script.Parent.Types)

local Props = {}

local PARK = Piece.PARK

local Tune = table.freeze({
	-- A crystal's glow is rounded to this; finer in a scene with no more than FEW of them alight besides what is IsKept,
	-- where one close to the lens is seen to step.
	SHINE_STEP = 0.25,
	FEW = 12,
	FEW_SHINE_STEP = 0.04,
	-- Below High one in so many of the smaller crystals is left out, by tier, and how small that is (studs of its
	-- longest side).
	LEFT_OUT = table.freeze({ 2, 3 }),
	SMALL = 7,
	-- A lamp's brightness is rounded to this: they are made for the place's own light, a tenth of the films' and less.
	LAMP_STEP = 0.004,
	-- The crystals standing round a scene, by tier: the nearest the lens first.
	FIELD = table.freeze({ 8, 14, 24 }),
	FIELD_LEVEL = 1.5,
	-- A ray as a chest's column is made (chestBeam): a soft halo, its paint, a white core.
	HALO = "rbxassetid://73630841936567",
	RAY_LEAST = 0.06,
})
local RAY = table.freeze({
	table.freeze({ Wide = 4.2, Texture = Tune.HALO, Emission = 0.6, Bright = 1.6, Fade = { 0.35, 0.55, 1 } }),
	table.freeze({ Wide = 1, Texture = "", Emission = 0.2, Bright = 1.2, Fade = { 0.1, 0.35, 1 } }),
	table.freeze({ Wide = 0.3, Texture = "", Emission = 1, Bright = 2.2, Fade = { 0, 0.3, 1 } }),
})

type TLook = { At: number, Part: MeshPart, Surface: SurfaceAppearance?, Rest: number, Glow: number }
type TProp = {
	Data: Types.TProp,
	Way: Track.TTrack,
	Shine: Track.TTrack?,
	Looks: { TLook },
	Shown: TLook?,
	Next: number,
	-- Come to the end of its way: written no more.
	IsStill: boolean,
	IsGone: boolean,
}
type TLamp = { Pod: number?, Part: Part, Light: any, IsAimed: boolean, Way: Track.TTrack, Written: number }
type TRay = { Data: Types.TRay, Way: Track.TTrack, Low: Attachment, Top: Attachment, Beams: { Beam }, IsOn: boolean }
export type TProps = {
	Props: { TProp },
	-- What their glow is rounded to.
	GlowStep: number,
	Lamps: { TLamp },
	Rays: { TRay },
	Field: { { Part: BasePart, Rest: CFrame, Foot: Vector3 } },
	-- Whether that stands on the map's floor; its surfaces, how they glow by the clock and what was written last.
	IsOnMap: boolean,
	Lit: { { Surface: SurfaceAppearance, Rest: number } },
	Shine: Track.TTrack?,
	Shone: number,
	Stage: CFrame,
	MoveParts: { BasePart },
	MoveFrames: { CFrame },
}

local function storyOf(): Instance?
	local models = ReplicatedStorage:FindFirstChild("Models")
	return if models then models:FindFirstChild(Types.HIS) else nil
end

local missing: { [string]: boolean } = {}

local function newLook(story: Instance, look: Types.TLook, size: number, holder: Folder): TLook?
	local template = story:FindFirstChild(look.Model)
	if not template or not template:IsA("MeshPart") then
		if not missing[look.Model] then
			missing[look.Model] = true
			warn(`[storyScene] no ReplicatedStorage.Models.TRexStory.{look.Model}`)
		end
		return nil
	end
	local part = template:Clone()
	local picture = look.Picture
	if picture then
		local floods = story:FindFirstChild("Floods")
		local own = if floods then floods:FindFirstChild(look.Model) else nil
		local source = if own then own:FindFirstChild(picture) else nil
		if source then
			local old = part:FindFirstChildOfClass("SurfaceAppearance")
			if old then old:Destroy() end
			source:Clone().Parent = part
		end
	end
	Piece.Loosen(part)
	part.Size *= size
	part.CFrame = PARK
	part.Parent = holder
	local surface = part:FindFirstChildOfClass("SurfaceAppearance")
	local rest = if surface then surface.EmissiveStrength else 0
	return { At = look.At, Part = part, Surface = surface, Rest = rest, Glow = 1 }
end

local function newRay(data: Types.TRay, holder: Folder): TRay
	local anchor = Piece.Unseen("Ray", Vector3.one * 0.2, holder)
	anchor.CFrame = CFrame.identity
	local low, top = Instance.new("Attachment"), Instance.new("Attachment")
	low.Parent, top.Parent = anchor, anchor
	local beams = table.create(#RAY)
	for i, look in RAY do
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = low, top
		beam.FaceCamera, beam.Segments = true, 1
		beam.LightInfluence, beam.LightEmission, beam.Brightness = 0, look.Emission, look.Bright
		beam.Texture, beam.TextureMode = look.Texture, Enum.TextureMode.Stretch
		-- Its colours are the core's first.
		beam.Color = ColorSequence.new(data.Colors[#RAY + 1 - i])
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, look.Fade[1]),
			NumberSequenceKeypoint.new(0.55, look.Fade[2]),
			NumberSequenceKeypoint.new(1, look.Fade[3]),
		})
		beam.ZOffset = 0.05 * i
		beam.Enabled = false
		beam.Parent = anchor
		beams[i] = beam
	end
	return { Data = data, Way = Track.Read(data.Way), Low = low, Top = top, Beams = beams, IsOn = false }
end

-- Each layout of the meteor's crystals grown at size 1 about the origin, to be stood at any size.
type TMold = { { Part: BasePart, Rest: CFrame, Size: Vector3 } }
local molds: { [string]: TMold } = {}
local function moldOf(look: number, palette: string?): TMold
	local key = `{look}{palette or ""}`
	local found = molds[key]
	if found then return found end
	-- Grown out of sight: it twinkles as it is stepped.
	local crystal = meteorPieces.NewCrystal(9900 + look, look, PARK.Position, CFrame.identity, 100, nil, palette)
	meteorPieces.Show(crystal)
	local parts: { BasePart }, frames: { CFrame } = {}, {}
	local count = meteorPieces.Step(crystal, 10, 1 / 30, 100, 100, parts, frames, 0)
	for i = 1, count do
		parts[i].CFrame = frames[i]
	end
	local mold: TMold = {}
	local function take(source: BasePart, size: Vector3)
		local part = source:Clone()
		for _, item in part:GetDescendants() do
			if not item:IsA("SurfaceAppearance") then item:Destroy() end
		end
		Piece.Loosen(part)
		table.insert(mold, { Part = part, Rest = PARK:ToObjectSpace(source.CFrame), Size = size })
	end
	take(crystal.Rock, crystal.Rock.Size)
	for _, prism in crystal.Prisms do
		take(prism.Part, prism.Size)
	end
	-- Its hum goes back to the shower's, still.
	meteorFx.FreeHum(crystal.Hum)
	crystal.Model:Destroy()
	molds[key] = mold
	return mold
end

local function newField(data: Types.TScene, holder: Folder, props: TProps, pace: () -> ())
	local field = data.Field
	if not field then return end
	-- The nearest to where the lens opens first: a phone stands only those.
	local lens = Track.Read(data.Lens[1])
	local eye = Track.VectorAt(lens, 0, 1)
	local order = table.clone(field)
	table.sort(order, function(a, b)
		return (a.At - eye).Magnitude / a.Size < (b.At - eye).Magnitude / b.Size
	end)
	for i = 1, math.min(#order, Tune.FIELD[GraphicsQualityController.Tier()]) do
		local one = order[i]
		local up = one.Up
		local lean = if up then CFrame.fromRotationBetweenVectors(Vector3.yAxis, up) else CFrame.identity
		local at = CFrame.new(one.At) * lean * CFrame.Angles(0, one.Turn, 0)
		for _, source in moldOf(one.Look, one.Palette) do
			local part = source.Part:Clone()
			part.Size = source.Size * one.Size
			part.CFrame = PARK
			part.Parent = holder
			local rest = at * CFrame.new(source.Rest.Position * one.Size) * source.Rest.Rotation
			table.insert(props.Field, { Part = part, Rest = rest, Foot = one.At })
			local surface = if data.FieldShine then part:FindFirstChildOfClass("SurfaceAppearance") else nil
			if surface then table.insert(props.Lit, { Surface = surface, Rest = surface.EmissiveStrength }) end
		end
		pace()
	end
end

function Props.New(data: Types.TScene, holder: Folder, pace: () -> ()): TProps
	local props: TProps = {
		Props = {},
		GlowStep = Tune.FEW_SHINE_STEP,
		Lamps = {},
		Rays = {},
		Field = {},
		IsOnMap = data.HasMap,
		Lit = {},
		Shine = if data.FieldShine then Track.Read(data.FieldShine) else nil,
		Shone = 1,
		Stage = CFrame.identity,
		MoveParts = {},
		MoveFrames = {},
	}
	local tier = GraphicsQualityController.Tier()
	local isFew = tier ~= GraphicsQualityController.HIGH
	local leftOut = Tune.LEFT_OUT[tier]
	local small, alight = 0, 0
	local story = storyOf()
	for _, one in if story then data.Props or {} else {} do
		if isFew and one.IsSpare then continue end
		local looks = table.create(#one.Looks)
		for _, look in one.Looks do
			local made = newLook(story :: Instance, look, one.Size, holder)
			if made then table.insert(looks, made) end
		end
		local first = looks[1]
		if not first then continue end
		-- Of many alike, some of the smaller ones.
		local size = first.Part.Size
		if
			isFew
			and not one.IsKept
			and #looks == 1
			and math.max(size.X, size.Y, size.Z) < Tune.SMALL
			and #(data.Props or {}) > 40
		then
			small += 1
			if small % leftOut == 0 then
				first.Part:Destroy()
				continue
			end
		end
		table.insert(props.Props, {
			Data = one,
			Way = Track.Read(one.Way),
			Shine = if one.Shine then Track.Read(one.Shine) else nil,
			Looks = looks,
			Shown = nil,
			Next = 1,
			IsStill = false,
			IsGone = false,
		})
		if one.Shine and not one.IsKept then
			alight += 1
		end
		pace()
	end
	if alight > Tune.FEW then props.GlowStep = Tune.SHINE_STEP end

	for _, one in data.Lamps or {} do
		if one.IsSpare and tier == GraphicsQualityController.LOW then continue end
		local part = Piece.Unseen("Lamp", Vector3.one * 0.2, holder)
		local angle = one.Angle
		local light: any
		if angle then
			local spot = Instance.new("SpotLight")
			spot.Angle, spot.Face = angle, Enum.NormalId.Front
			light = spot
		else
			light = Instance.new("PointLight")
		end
		light.Color, light.Range = one.Color, one.Range
		light.Shadows = one.HasShadows == true and not isFew
		light.Brightness, light.Enabled = 0, false
		light.Parent = part
		table.insert(props.Lamps, {
			Pod = one.Pod,
			Part = part,
			Light = light,
			IsAimed = angle ~= nil,
			Way = Track.Read(one.Way),
			Written = 0,
		})
	end
	for _, one in data.Rays or {} do
		table.insert(props.Rays, newRay(one, holder))
	end
	pace()
	newField(data, holder, props, pace)
	return props
end

function Props.Begin(props: TProps, stage: CFrame)
	props.Stage = stage
	local last: Vector3?, up = nil, 0
	for _, one in props.Field do
		local foot = one.Foot
		if props.IsOnMap and foot ~= last then
			last = foot
			local base = Ground.At(stage, foot.X, foot.Z)
			-- One whose floor is gone since the film stays away.
			up = if base and math.abs(base - foot.Y) <= Tune.FIELD_LEVEL then base - foot.Y else -math.huge
		end
		if up > -math.huge then one.Part.CFrame = stage * CFrame.new(0, up, 0) * one.Rest end
	end
end

-- The scene's `pod`th pod does not come this time: nor does its light.
function Props.Hush(props: TProps, pod: number)
	for i = #props.Lamps, 1, -1 do
		if props.Lamps[i].Pod == pod then table.remove(props.Lamps, i) end
	end
end

local function glow(look: TLook, shine: number, step: number)
	shine = math.round(shine / step) * step
	if shine == look.Glow then return end
	look.Glow = shine
	local surface = look.Surface
	if surface then surface.EmissiveStrength = look.Rest * shine end
end

local function shineField(props: TProps, t: number)
	local track = props.Shine
	if not track then return end
	local share = math.round(Track.At(track, t) / Tune.SHINE_STEP) * Tune.SHINE_STEP
	if share == props.Shone then return end
	props.Shone = share
	for _, one in props.Lit do
		one.Surface.EmissiveStrength = one.Rest * share
	end
end

function Props.Step(props: TProps, t: number)
	shineField(props, t)
	local parts, frames, stage = props.MoveParts, props.MoveFrames, props.Stage
	local count = 0
	for _, prop in props.Props do
		if prop.IsGone or t < prop.Data.At then continue end
		local till = prop.Data.Till
		if till and t >= till then
			prop.IsGone = true
			local shown = prop.Shown
			if shown then
				count += 1
				parts[count], frames[count] = shown.Part, PARK
			end
			continue
		end
		local was = prop.Shown
		while prop.Looks[prop.Next] and t >= prop.Looks[prop.Next].At do
			prop.Shown = prop.Looks[prop.Next]
			prop.Next += 1
		end
		local shown = prop.Shown
		if not shown then continue end
		if shown ~= was then
			prop.IsStill = false
			if was then
				count += 1
				parts[count], frames[count] = was.Part, PARK
			end
		end
		if not prop.IsStill then
			count += 1
			parts[count], frames[count] = shown.Part, stage * Track.FrameAt(prop.Way, t)
			prop.IsStill = t >= Track.EndsAt(prop.Way)
		end
		local shine = prop.Shine
		if shine then glow(shown, Track.At(shine, t), props.GlowStep) end
	end
	if count > 0 then
		for i = #parts, count + 1, -1 do
			parts[i], frames[i] = nil :: any, nil :: any
		end
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end

	for _, lamp in props.Lamps do
		local bright = math.round(Track.At(lamp.Way, t, 4) / Tune.LAMP_STEP) * Tune.LAMP_STEP
		if bright > 0 and (lamp.Way.N > 1 or lamp.Written == 0) then
			local at = Track.VectorAt(lamp.Way, t, 1)
			lamp.Part.CFrame = stage
				* (if lamp.IsAimed then CFrame.lookAt(at, Track.VectorAt(lamp.Way, t, 5)) else CFrame.new(at))
		end
		if bright == lamp.Written then continue end
		if (bright > 0) ~= (lamp.Written > 0) then lamp.Light.Enabled = bright > 0 end
		lamp.Written = bright
		lamp.Light.Brightness = bright
	end

	for _, ray in props.Rays do
		local wide = if t >= ray.Data.At and t < ray.Data.Till then Track.At(ray.Way, t, 8) else 0
		-- Under it nothing but a hair of a ray is left.
		local isOn = wide > Tune.RAY_LEAST
		if isOn ~= ray.IsOn then
			ray.IsOn = isOn
			for _, beam in ray.Beams do
				beam.Enabled = isOn
			end
		end
		if not isOn then continue end
		local from = stage * Track.VectorAt(ray.Way, t, 1)
		local way = stage:VectorToWorldSpace(Track.VectorAt(ray.Way, t, 4))
		-- Its anchor stands at the world's middle.
		ray.Low.Position, ray.Top.Position = from, from + way * Track.At(ray.Way, t, 7)
		for i, beam in ray.Beams do
			beam.Width0, beam.Width1 = RAY[i].Wide * wide * ray.Data.Taper, RAY[i].Wide * wide * 1.5
		end
	end
end

return Props
