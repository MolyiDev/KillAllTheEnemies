-- The breaker's square frames, as Doomsday's and the Orbital Cannon's seals are drawn (doomRayFx's TSeal): the house's
-- square ring on both faces of a flat unseen part, lit past white, turned as it goes. One is drawn by hand each frame for
-- as long as its owner likes (New, Draw: those across the fork's aim), or thrown to open and fade by itself (Throw: a
-- strike's, and a blow's along the floor). Its owner steps the thrown (Step).
local Workspace = game:GetService("Workspace")

local breakerFrames = {}

-- The house's rings (Assets/effects/pistol/images.json): the fat one, and the thin one for what runs far.
breakerFrames.FAT = "rbxassetid://75984748419851"
breakerFrames.THIN = "rbxassetid://95964908646384"
-- How much of its picture each is, side to side.
local FILLS = 0.78

-- `color` past white, for a picture to shine under the place's bloom.
local function lit(r: number, g: number, b: number, times: number): Color3
	return Color3.new(r / 255 * times, g / 255 * times, b / 255 * times)
end
breakerFrames.HOT = lit(206, 236, 255, 1.6)
breakerFrames.ICE = lit(70, 170, 255, 1.75)
breakerFrames.BLUE = lit(38, 104, 255, 1.7)
breakerFrames.VIOLET = lit(170, 92, 255, 1.7)
breakerFrames.NIGHT = Color3.fromRGB(20, 40, 128)

local Tune = table.freeze({
	-- Of a thrown one's life: white-hot for its first HOT, clear by CLEAR at its birth, HALF at its middle, gone at its end.
	HOT = 0.12,
	CLEAR = 0.08,
	HALF = 0.42,
	STEPS = 24,
})

export type TFrame = {
	Part: Part,
	Top: Texture,
	Bottom: Texture,
	IsShown: boolean,
	Across: number,
	Clear: number,
	Color: Color3,
	Picture: string,
}

type TThrown = {
	Frame: TFrame,
	At: CFrame,
	From: number,
	To: number,
	Born: number,
	Seconds: number,
	Color: Color3,
	Spin: number,
	IsSteady: boolean,
}

local folder: Folder? = nil
local spare: { TFrame } = {}
local thrown: { TThrown } = {}
local clock = 0

local function holder(): Folder
	local found = folder
	if found then return found end
	local made = Instance.new("Folder")
	made.Name = "BreakerFrames"
	made.Parent = Workspace
	folder = made
	return made
end

-- A frame out of sight.
function breakerFrames.New(): TFrame
	local part = Instance.new("Part")
	part.Name = "Frame"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.new(1, 0.05, 1)
	local function face(normal: Enum.NormalId): Texture
		local texture = Instance.new("Texture")
		texture.Face = normal
		texture.Texture = breakerFrames.FAT
		texture.StudsPerTileU, texture.StudsPerTileV = 1, 1
		texture.Transparency = 1
		texture.Parent = part
		return texture
	end
	return {
		Part = part,
		Top = face(Enum.NormalId.Top),
		Bottom = face(Enum.NormalId.Bottom),
		IsShown = false,
		Across = 1,
		Clear = 1,
		Color = Color3.new(1, 1, 1),
		Picture = breakerFrames.FAT,
	}
end

-- `frame` lying across `at`'s up, `size` studs from side to side as it is seen, `clear` see-through (1: away), in `color`.
function breakerFrames.Draw(frame: TFrame, at: CFrame, size: number, clear: number, color: Color3, picture: string?)
	local isShown = clear < 0.99 and size > 0.1
	if isShown ~= frame.IsShown then
		frame.IsShown = isShown
		frame.Part.Parent = if isShown then holder() else nil
	end
	if not isShown then return end

	local wanted = picture or breakerFrames.FAT
	if wanted ~= frame.Picture then
		frame.Picture = wanted
		frame.Top.Texture, frame.Bottom.Texture = wanted, wanted
	end
	-- One tile a face whatever its size: the picture never slides or repeats.
	local across = math.round(size / FILLS * 10) / 10
	if across ~= frame.Across then
		frame.Across = across
		frame.Part.Size = Vector3.new(across, 0.05, across)
		frame.Top.StudsPerTileU, frame.Top.StudsPerTileV = across, across
		frame.Bottom.StudsPerTileU, frame.Bottom.StudsPerTileV = across, across
	end
	local stepped = math.round(clear * Tune.STEPS) / Tune.STEPS
	if stepped ~= frame.Clear then
		frame.Clear = stepped
		frame.Top.Transparency, frame.Bottom.Transparency = stepped, stepped
	end
	if color ~= frame.Color then
		frame.Color = color
		frame.Top.Color3, frame.Bottom.Color3 = color, color
	end
	frame.Part.CFrame = at
end

function breakerFrames.Free(frame: TFrame)
	frame.Part:Destroy()
end

-- A frame thrown open across `at`'s up from `from` to `to` studs over `seconds`, `after` seconds from now, turning `spin`
-- radians a second. It slows as it opens; `isSteady`, it runs at one speed (a burst that takes each body as it comes to
-- it).
function breakerFrames.Throw(
	at: CFrame,
	from: number,
	to: number,
	seconds: number,
	color: Color3,
	options: { After: number?, Spin: number?, IsSteady: boolean?, IsThin: boolean? }?
)
	local frame = table.remove(spare) or breakerFrames.New()
	local asked: { After: number?, Spin: number?, IsSteady: boolean?, IsThin: boolean? } = options or {}
	local picture = if asked.IsThin then breakerFrames.THIN else breakerFrames.FAT
	if frame.Picture ~= picture then
		frame.Picture = picture
		frame.Top.Texture, frame.Bottom.Texture = picture, picture
	end
	table.insert(thrown, {
		Frame = frame,
		At = at,
		From = from,
		To = to,
		Born = clock + (asked.After or 0),
		Seconds = seconds,
		Color = color,
		Spin = asked.Spin or 0,
		IsSteady = asked.IsSteady == true,
	})
end

-- A blow's square along the floor from `at` out to `reach` studs at its sides, square with `way`. Thin: the fat one is a
-- slab over the crowd at a blow's size.
function breakerFrames.Floor(
	at: Vector3,
	way: Vector3,
	reach: number,
	seconds: number,
	color: Color3,
	options: { After: number?, IsSteady: boolean? }?
)
	local flat = way * Vector3.new(1, 0, 1)
	local frame = CFrame.new(at + Vector3.new(0, 0.12, 0))
	if flat.Magnitude > 1e-3 then frame = CFrame.lookAt(frame.Position, frame.Position + flat) end
	local asked: { After: number?, IsSteady: boolean? } = options or {}
	breakerFrames.Throw(frame, 3, reach * 2, seconds, color, {
		After = asked.After,
		IsSteady = asked.IsSteady,
		IsThin = true,
	})
end

-- Once a frame, `dt` seconds of the match on.
function breakerFrames.Step(dt: number)
	clock += dt
	for index = #thrown, 1, -1 do
		local one = thrown[index]
		local age = clock - one.Born
		if age < 0 then continue end
		local t = age / one.Seconds
		if t >= 1 then
			breakerFrames.Draw(one.Frame, one.At, 0, 1, one.Color, one.Frame.Picture)
			table.insert(spare, one.Frame)
			table.remove(thrown, index)
			continue
		end
		local open = if one.IsSteady then t else 1 - (1 - t) ^ 3
		local clear = if t < 0.5
			then Tune.CLEAR + (Tune.HALF - Tune.CLEAR) * t * 2
			else Tune.HALF + (1 - Tune.HALF) * (t - 0.5) * 2
		breakerFrames.Draw(
			one.Frame,
			one.At * CFrame.Angles(0, one.Spin * age, 0),
			one.From + (one.To - one.From) * open,
			clear,
			if t < Tune.HOT then breakerFrames.HOT else one.Color,
			one.Frame.Picture
		)
	end
end

-- Every one gone at once.
function breakerFrames.Clear()
	for _, one in thrown do
		one.Frame.Part:Destroy()
	end
	for _, frame in spare do
		frame.Part:Destroy()
	end
	table.clear(thrown)
	table.clear(spare)
	local held = folder
	folder = nil
	if held then held:Destroy() end
end

return breakerFrames
