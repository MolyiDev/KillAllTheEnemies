-- The place answers a giant's scene: with every knock of the view (Shared's giantScenes, Jolts) grit comes off the roof and jumps off the floor, loose stones hop, the
-- platforms rock, the webs swing and the living crystal in the walls flares. One rule for all of them, so nothing shakes alone. All of it is as it was at End.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local coreLava = require(script.Parent.coreLava)
local mapSilk = require(script.Parent.mapSilk)
local Grains = require(script.Parent.storyScene.Grains)
local Ground = require(script.Parent.storyScene.Ground)
local Piece = require(script.Parent.storyScene.Piece)

local giantPlace = {}

local rgb = Color3.fromRGB
local V = Vector3.new
local UP = Vector3.yAxis
local Tune = table.freeze({
	-- Grit: so many grains and so many more for a whole knock, off the floor and off the roof; none of it for one softer than this.
	FLOOR = NumberRange.new(5, 40),
	ROOF = NumberRange.new(3, 20),
	LEAST = 0.6,
	MOST = 1.7,
	-- The loose stones: how many by tier, where round him, how big, how a knock throws them, how they fall and how much of it they keep.
	STONES = table.freeze({ 12, 26, 48 }),
	STONE_OUT = NumberRange.new(19, 40),
	STONE_WIDE = 1.9,
	STONE_SIZE = NumberRange.new(0.35, 1.05),
	STONE_UP = NumberRange.new(5, 13),
	STONE_FALL = 60,
	STONE_KEEPS = 0.32,
	-- The webs: how far one 60 studs wide is swung by a whole knock (radians a second), how stiff it hangs, how it stills, how far at the most.
	WEB = 0.55,
	WEB_AS = 60,
	WEB_STIFF = 70,
	WEB_STILLS = 2.2,
	WEB_MOST = 0.12,
	WEB_MORE = 1.8,
	-- The crystals that flare: how many, how near, how bright, and how fast that goes.
	FLARES = 6,
	FLARE_NEAR = 130,
	FLARE = 1.5,
	FLARE_RANGE = 26,
	FLARE_GOES = 0.26,
	FLARE_COLOR = rgb(176, 84, 255),
	SKY = 34,
	EYE_CLEAR = 13,
})
-- Where the grit jumps, one after another: round what the lens sees of the floor, in his frame.
local FLOOR_AT = table.freeze({
	V(-15, 0.5, 21),
	V(16, 0.5, 22),
	V(-24, 0.5, 9),
	V(6, 0.5, 30),
	V(25, 0.5, 11),
	V(-9, 0.5, 29),
	V(-28, 0.5, 24),
	V(28, 0.5, 26),
})
local ROOF_AT = table.freeze({ V(-16, 0, 14), V(14, 0, 18), V(2, 0, 25), V(-26, 0, 2), V(24, 0, 4), V(-4, 0, 8) })
local DUST = table.freeze({ rgb(86, 100, 124), rgb(120, 132, 158) })
local FIRE = table.freeze({ rgb(255, 138, 40), rgb(255, 86, 20) })

type TStone = {
	Part: Part,
	At: Vector3,
	Floor: number,
	Up: number,
	Own: number,
	Spin: CFrame,
	Turn: Vector3,
	IsUp: boolean,
}
type TWeb = {
	Part: BasePart,
	Rest: CFrame,
	Pivot: CFrame,
	Loose: number,
	X: number,
	Z: number,
	SpeedX: number,
	SpeedZ: number,
	Own: number,
}
type TFlare = { Light: PointLight, Host: Attachment, Lit: number }
export type TPlace = {
	Frame: CFrame,
	Dry: Grains.TGrains,
	Wet: Grains.TGrains,
	Roof: Grains.TGrains,
	Next: number,
	Stones: { TStone },
	Webs: { TWeb },
	Flares: { TFlare },
	Parts: { BasePart },
	Frames: { CFrame },
}

local random = Random.new()
local function noPace() end

local function grit(
	places: { Vector3 },
	isRoof: boolean,
	colors: { Color3 },
	isLit: boolean,
	holder: Folder
): Grains.TGrains
	local list = {}
	for _, place in places do
		table.insert(list, {
			At = math.huge,
			Place = if isRoof then place + UP * Tune.SKY else place,
			Box = if isRoof then V(24, 2, 18) else V(11, 0.6, 9),
			Way = if isRoof then -UP else UP,
			-- Over the count its second colour takes: how many is said as it is thrown.
			Count = 14,
			Colors = colors,
			Size = if isRoof then { 0.16, 0.55 } elseif isLit then { 0.14, 0.42 } else { 0.16, 0.62 },
			Life = if isRoof then { 1.2, 1.7 } else { 0.5, 1.05 },
			Speed = if isRoof then { 4, 14 } else { 11, 27 },
			Spread = if isRoof then 7 else 32,
			Fall = if isRoof then 30 else 58,
			IsLit = isLit,
		})
	end
	return Grains.New(list :: any, not isLit, holder, noPace)
end

local function stones(frame: CFrame, holder: Folder): { TStone }
	local made = {}
	local own = Random.new(17)
	for _ = 1, Tune.STONES[GraphicsQualityController.Tier()] * 2 do
		if #made >= Tune.STONES[GraphicsQualityController.Tier()] then break end
		local turn, out =
			own:NextNumber(-Tune.STONE_WIDE, Tune.STONE_WIDE), own:NextNumber(Tune.STONE_OUT.Min, Tune.STONE_OUT.Max)
		local at = frame * V(math.sin(turn) * out, 0, math.cos(turn) * out)
		local base, floor = Ground.At(CFrame.new(at), 0, 0)
		if not base or not floor or math.abs(base) > 3 then continue end
		local lava = coreLava.TopAt(at.X, at.Z)
		if lava and lava > at.Y + base - 0.1 then continue end
		local size = own:NextNumber(Tune.STONE_SIZE.Min, Tune.STONE_SIZE.Max)
		local part =
			Piece.New("Loose", V(size, size * own:NextNumber(0.5, 0.9), size * own:NextNumber(0.7, 1.2)), holder)
		part.Material, part.MaterialVariant = Enum.Material.Plastic, ""
		part.Color = floor.Color:Lerp(Color3.new(), own:NextNumber(0.05, 0.4))
		local y = at.Y + base + part.Size.Y / 2
		local stone: TStone = {
			Part = part,
			At = V(at.X, y, at.Z),
			Floor = y,
			Up = 0,
			Own = own:NextNumber(0.55, 1.2),
			Spin = CFrame.Angles(0, own:NextNumber(0, 6.2), 0),
			Turn = Vector3.zero,
			IsUp = false,
		}
		part.CFrame = CFrame.new(stone.At) * stone.Spin
		table.insert(made, stone)
	end
	return made
end

local function webs(): { TWeb }
	local arena = Workspace:FindFirstChild("Arena")
	local silk = if arena then arena:FindFirstChild("Silk") else nil
	local made = {}
	if not silk then return made end
	for _, part in silk:GetChildren() do
		if not part:IsA("BasePart") then continue end
		-- It hangs by its top, wherever it is turned.
		local rest = part.CFrame
		local size = part.Size
		local wide = math.max(size.X, size.Y, size.Z)
		table.insert(made, {
			Part = part,
			Rest = rest,
			Pivot = CFrame.new(rest.Position + UP * size.Y / 2),
			Loose = math.clamp(Tune.WEB_AS / wide, 0.5, 2.4),
			X = 0,
			Z = 0,
			SpeedX = 0,
			SpeedZ = 0,
			Own = random:NextNumber(0.8, 1.25),
		})
	end
	return made
end

local function flares(at: Vector3): { TFlare }
	local living = coreLava.Living()
	table.sort(living, function(a, b)
		return (a.At - at).Magnitude < (b.At - at).Magnitude
	end)
	local made = {}
	for index = 1, math.min(#living, Tune.FLARES) do
		if (living[index].At - at).Magnitude > Tune.FLARE_NEAR then break end
		local host = Instance.new("Attachment")
		host.Name = "GiantFlare"
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Shadows = Tune.FLARE_COLOR, Tune.FLARE_RANGE, 0, false
		light.Parent = host
		host.Parent = Workspace.Terrain
		host.WorldPosition = living[index].At
		table.insert(made, { Light = light, Host = host, Lit = 0 })
	end
	return made
end

function giantPlace.New(frame: CFrame, holder: Folder): TPlace
	mapSilk.Hold()
	return {
		Frame = frame,
		Dry = grit(FLOOR_AT, false, DUST, false, holder),
		Wet = grit(FLOOR_AT, false, FIRE, true, holder),
		Roof = grit(ROOF_AT, true, DUST, false, holder),
		Next = 0,
		Stones = stones(frame, holder),
		Webs = webs(),
		Flares = flares(frame.Position),
		Parts = {},
		Frames = {},
	}
end

local function throw(grains: Grains.TGrains, index: number, frame: CFrame, count: number, eye: Vector3, clear: number)
	local burst = grains.Bursts[index]
	if not burst then return end
	local at = frame * CFrame.new(burst.Data.Place)
	-- None right before the lens.
	local off = (at.Position - eye) * V(1, 0, 1)
	-- And while a scene keeps the air before his face, none of its whole box there.
	local box = burst.Data.Box
	if off.Magnitude < Tune.EYE_CLEAR then return end
	if clear > 0 and off.Magnitude - math.max(box.X, box.Z) / 2 < clear then return end
	-- A roof's own turned over, as Grains turns one that goes down.
	burst.Part.CFrame = if burst.Data.Way.Y < 0 then at * CFrame.Angles(math.pi, 0, 0) else at
	for _, emitter in burst.Emitters do
		fxBudget.Emit(emitter, math.ceil(count / #burst.Emitters), at.Position)
	end
end

local function among(range: NumberRange, size: number): number
	return math.round(range.Min + (range.Max - range.Min) * size)
end

local function swing(place: TPlace, size: number)
	for _, web in place.Webs do
		local push = Tune.WEB * size * web.Loose
		web.SpeedX += push * random:NextNumber(0.4, 1) * (if random:NextNumber() < 0.5 then -1 else 1)
		web.SpeedZ += push * random:NextNumber(-0.5, 0.5)
	end
end

-- A knock of `size` (the scene's own number; 1 a hard blow).
function giantPlace.Knock(place: TPlace, size: number, clear: number)
	-- One that only goes through the floor (a long voice): the webs swing, and here and there a grain comes down.
	if size < Tune.LEAST then
		swing(place, size * Tune.WEB_MORE)
		place.Next += 1
		throw(
			place.Roof,
			place.Next % #ROOF_AT + 1,
			place.Frame,
			Tune.ROOF.Min,
			Workspace.CurrentCamera.CFrame.Position,
			clear
		)
		return
	end
	size = math.min(size, Tune.MOST)
	coreLava.Rattle(size)
	place.Next += 1
	local eye = Workspace.CurrentCamera.CFrame.Position
	local index = place.Next
	-- Both sides of the picture at a hard one; else one after another.
	for step = 0, if size > 0.7 then 2 else 0 do
		local slot = (index + step * 3 - 1) % #FLOOR_AT + 1
		local at = place.Frame * FLOOR_AT[slot]
		local lava = coreLava.TopAt(at.X, at.Z)
		local isWet = lava ~= nil and lava > at.Y - 1.6
		throw(
			if isWet then place.Wet else place.Dry,
			slot,
			place.Frame,
			among(Tune.FLOOR, size) // (step + 1),
			eye,
			clear
		)
	end
	for step = 0, if size > 0.7 then 1 else 0 do
		throw(place.Roof, (index + step * 2 - 1) % #ROOF_AT + 1, place.Frame, among(Tune.ROOF, size), eye, clear)
	end
	for _, stone in place.Stones do
		if (stone.At - eye).Magnitude < math.max(Tune.EYE_CLEAR, clear) then continue end
		if random:NextNumber() > 0.35 + size then continue end
		stone.Up = math.max(
			stone.Up,
			random:NextNumber(Tune.STONE_UP.Min, Tune.STONE_UP.Max) * stone.Own * math.min(size, 1.2)
		)
		stone.Turn = random:NextUnitVector() * random:NextNumber(2, 9) * size
		stone.IsUp = true
	end
	swing(place, size)
	for _, flare in place.Flares do
		flare.Lit = math.max(flare.Lit, Tune.FLARE * size)
	end
end

function giantPlace.Step(place: TPlace, dt: number)
	if dt <= 0 then return end
	dt = math.min(dt, 1 / 20)
	local parts, frames, count = place.Parts, place.Frames, 0
	for _, stone in place.Stones do
		if not stone.IsUp then continue end
		stone.Up -= Tune.STONE_FALL * dt
		local y = stone.At.Y + stone.Up * dt
		stone.Spin = CFrame.Angles(stone.Turn.X * dt, stone.Turn.Y * dt, stone.Turn.Z * dt) * stone.Spin
		if y <= stone.Floor then
			y = stone.Floor
			-- A last small hop, and it lies.
			stone.Up = if stone.Up < -6 then -stone.Up * Tune.STONE_KEEPS else 0
			stone.Turn *= 0.4
			stone.IsUp = stone.Up > 0
		end
		stone.At = V(stone.At.X, y, stone.At.Z)
		count += 1
		parts[count], frames[count] = stone.Part, CFrame.new(stone.At) * stone.Spin
	end
	for _, web in place.Webs do
		if web.X == 0 and web.Z == 0 and web.SpeedX == 0 and web.SpeedZ == 0 then continue end
		local stiff = Tune.WEB_STIFF * web.Own
		web.SpeedX += (-stiff * web.X - Tune.WEB_STILLS * web.SpeedX) * dt
		web.SpeedZ += (-stiff * web.Z - Tune.WEB_STILLS * web.SpeedZ) * dt
		web.X = math.clamp(web.X + web.SpeedX * dt, -Tune.WEB_MOST, Tune.WEB_MOST)
		web.Z = math.clamp(web.Z + web.SpeedZ * dt, -Tune.WEB_MOST, Tune.WEB_MOST)
		if math.abs(web.X) + math.abs(web.Z) < 4e-4 and math.abs(web.SpeedX) + math.abs(web.SpeedZ) < 4e-3 then
			web.X, web.Z, web.SpeedX, web.SpeedZ = 0, 0, 0, 0
		end
		count += 1
		parts[count] = web.Part
		frames[count] = web.Pivot * CFrame.Angles(web.X, 0, web.Z) * web.Pivot:ToObjectSpace(web.Rest)
	end
	for _, flare in place.Flares do
		if flare.Lit <= 0 then continue end
		flare.Lit *= math.exp(-dt / Tune.FLARE_GOES)
		if flare.Lit < 0.02 then flare.Lit = 0 end
		flare.Light.Brightness = math.round(flare.Lit * 50) / 50
	end
	if count == 0 then return end
	for index = #parts, count + 1, -1 do
		parts[index], frames[index] = nil :: any, nil :: any
	end
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

function giantPlace.End(place: TPlace)
	for _, web in place.Webs do
		if web.Part.Parent then web.Part.CFrame = web.Rest end
	end
	for _, flare in place.Flares do
		flare.Host:Destroy()
	end
	mapSilk.Free()
end

return giantPlace
