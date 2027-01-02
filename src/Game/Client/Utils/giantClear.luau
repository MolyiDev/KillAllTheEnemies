-- What of the map stands between a giant's scene and its lens and can go: its webs, and the posts of rock by the eye or by the line from it to what it is on. They
-- are out of this client's world till the scene lets go.
local Workspace = game:GetService("Workspace")
local giantScenes = require(game:GetService("ReplicatedStorage").Shared.Utils.giantScenes)
local MapParts = require(script.Parent.coreLava.MapParts)

local giantClear = {}

local Tune = table.freeze({
	-- A post goes that stands so near the eye, or the line from it. The map's Posts are its unseen boxes; what is seen is the model all of which stands so near one.
	EYE = 12,
	LINE = 2.5,
	WIDE = 4,
	-- The line is looked at every so many studs, each move of the lens in so many places.
	STUDS = 4,
	PLACES = 3,
	-- Webs that a blow takes: torn off and out from it, so fast and so far up, thinner as they go, and gone.
	BLOWS = 0.5,
	BLOWN_OUT = 95,
	BLOWN_UP = 26,
	BLOWN_TURN = 0.9,
	BLOWN_STEPS = 10,
})
local FLAT = Vector3.new(1, 0, 1)

-- All of `model` is round `at`: a lantern or a needle of rock, and never what a post is only a part of.
local function standsAt(model: Instance, at: Vector3): boolean
	local hasAny = false
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		hasAny = true
		if ((part.Position - at) * FLAT).Magnitude > Tune.WIDE then return false end
	end
	return hasAny
end

local function pointsOf(frame: CFrame, shots: { { giantScenes.TKey } }): ({ Vector3 }, { Vector3 })
	local eyes: { Vector3 }, line: { Vector3 } = {}, {}
	for _, keys in shots do
		for index = 1, #keys - 1 do
			local a, b = keys[index], keys[index + 1]
			for place = 0, Tune.PLACES do
				local eye, look = a.Eye:Lerp(b.Eye, place / Tune.PLACES), a.Look:Lerp(b.Look, place / Tune.PLACES)
				table.insert(eyes, frame * eye)
				local count = math.ceil((look - eye).Magnitude / Tune.STUDS)
				for step = 1, count - 1 do
					table.insert(line, frame * eye:Lerp(look, step / count))
				end
			end
		end
	end
	return eyes, line
end

local function isNear(part: BasePart, points: { Vector3 }, near: number): boolean
	local place, half = part.CFrame, part.Size / 2
	for _, point in points do
		local off = (place:PointToObjectSpace(point):Abs() - half):Max(Vector3.zero)
		if off:Dot(off) < near * near then return true end
	end
	return false
end

type TBlown = { Part: BasePart, Rest: CFrame, Clear: number, Way: Vector3 }
local blown: { TBlown } = {}
local blownFor, blownStep = 0, 0
local blownSilk: Instance? = nil

local function putBack()
	for _, web in blown do
		web.Part.CFrame, web.Part.Transparency = web.Rest, web.Clear
	end
	table.clear(blown)
	blownSilk = nil
end

-- The map's webs torn away by a blow at `at`, in the picture as they go; Step takes them there.
local function blow(silk: Instance, at: Vector3)
	blownFor, blownStep, blownSilk = 0, 0, silk
	for _, part in silk:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		local out = (part.Position - at) * FLAT
		table.insert(blown, {
			Part = part,
			Rest = part.CFrame,
			Clear = part.Transparency,
			Way = if out.Magnitude > 1 then out.Unit else Vector3.zAxis,
		})
	end
end

-- Once a frame while a scene is up, after whatever else swings the webs.
function giantClear.Step(dt: number)
	local silk = blownSilk
	if not silk then return end
	blownFor += dt
	local u = blownFor / Tune.BLOWS
	if u >= 1 then
		-- Out of the world first: nothing is seen to come back.
		MapParts.Out(giantClear, silk)
		putBack()
		return
	end
	local step = math.floor(u * Tune.BLOWN_STEPS)
	for _, web in blown do
		local off = web.Way * Tune.BLOWN_OUT * blownFor + Vector3.yAxis * Tune.BLOWN_UP * blownFor
		web.Part.CFrame = CFrame.new(off)
			* CFrame.new(web.Rest.Position)
			* CFrame.fromAxisAngle(Vector3.yAxis:Cross(web.Way), Tune.BLOWN_TURN * u)
			* web.Rest.Rotation
		if step ~= blownStep then
			web.Part.Transparency = web.Clear + (1 - web.Clear) * (step / Tune.BLOWN_STEPS) ^ 1.5
		end
	end
	blownStep = step
end

-- For `shots` of a scene whose giant stands at `frame`. `isBlown`: in the picture, by his own blow.
function giantClear.Take(frame: CFrame, shots: { { giantScenes.TKey } }, isBlown: boolean?)
	local arena = Workspace:FindFirstChild("Arena")
	local silk = if arena then arena:FindFirstChild("Silk") else nil
	if silk and isBlown then
		blow(silk, frame.Position)
	elseif silk then
		MapParts.Out(giantClear, silk)
	end
	local posts = if arena then arena:FindFirstChild("Posts") else nil
	local island = if arena then arena:FindFirstChild("Island") else nil
	if not posts or not island then return end

	local eyes, line = pointsOf(frame, shots)
	local inWay: { Vector3 } = {}
	for _, part in posts:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		if isNear(part, eyes, Tune.EYE) or isNear(part, line, Tune.LINE) then table.insert(inWay, part.Position) end
	end
	if #inWay == 0 then return end
	for _, model in island:GetChildren() do
		if not model:IsA("Model") then continue end
		for _, at in inWay do
			if not standsAt(model, at) then continue end
			MapParts.Out(giantClear, model)
			break
		end
	end
end

function giantClear.Release()
	putBack()
	MapParts.Release(giantClear)
end

return giantClear
