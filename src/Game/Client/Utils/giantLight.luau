-- The place's own light through a giant's scene (Shared's giantScenes, Light): fog, ambient, the hour, and soft fields of light in the haze he stands
-- before, as the T-Rex's and the Queens' scenes have it and with their parts (storyScene's Light and Air). Here its keys only become what those read.
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local coreLava = require(script.Parent.coreLava)
local giantScenes = require(game:GetService("ReplicatedStorage").Shared.Utils.giantScenes)
local Air = require(script.Parent.storyScene.Air)
local Light = require(script.Parent.storyScene.Light)
local Track = require(script.Parent.storyScene.Track)

local giantLight = {}

local DIGITS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local RATE = 60
local MOST = 65535

export type TLight = { Light: Light.TLight, Air: Air.TAir, Holder: Folder }

local function pack(numbers: { number }): string
	local bytes = {}
	for _, number in numbers do
		table.insert(bytes, number % 256)
		table.insert(bytes, number // 256)
	end
	while #bytes % 3 ~= 0 do
		table.insert(bytes, 0)
	end
	local text = {}
	for index = 1, #bytes, 3 do
		local held = bytes[index] * 65536 + bytes[index + 1] * 256 + bytes[index + 2]
		for _, share in { 262144, 4096, 64, 1 } do
			local digit = held // share % 64 + 1
			table.insert(text, string.sub(DIGITS, digit, digit))
		end
	end
	return table.concat(text)
end

-- `keys` (a second, a number or a colour) as a scene's data module has them (Track). `now`: what "Was" stands for.
local function raw(keys: { { any } }, now: any): Track.TRaw
	local rows: { { number } } = {}
	local times = {}
	for index, key in keys do
		local value = if key[2] == "Was" then now else giantScenes.Resolve(key[2])
		times[index] = math.round(key[1] * RATE)
		rows[index] = if type(value) == "number" then { value } else { value.R * 255, value.G * 255, value.B * 255 }
	end
	local channels = #rows[1]
	local low, step = {}, {}
	for channel = 1, channels do
		local least, most = math.huge, -math.huge
		for _, row in rows do
			least, most = math.min(least, row[channel]), math.max(most, row[channel])
		end
		low[channel], step[channel] = least, (most - least) / MOST
	end
	local values = {}
	for _, row in rows do
		for channel, value in row do
			table.insert(values, if step[channel] > 0 then math.round((value - low[channel]) / step[channel]) else 0)
		end
	end
	return { N = #keys, C = channels, T = pack(times), V = pack(values), Lo = low, Step = step }
end

-- A scene that begins with no cut takes the place's light over from what it was, in this long.
local TAKES_OVER = 0.9

local function valueAt(keys: { { any } }, t: number): any
	if t <= keys[1][1] then return keys[1][2] end
	for index = 1, #keys - 1 do
		local a, b = keys[index], keys[index + 1]
		if t > b[1] then continue end
		local u = (t - a[1]) / (b[1] - a[1])
		return if type(a[2]) == "number" then a[2] + (b[2] - a[2]) * u else a[2]:Lerp(b[2], u)
	end
	return keys[#keys][2]
end

local function takenOver(keys: { { any } }, now: any): { { any } }
	local own: { { any } } = {}
	for index, key in keys do
		own[index] = { key[1], if key[2] == "Was" then now else giantScenes.Resolve(key[2]) }
	end
	local list: { { any } } = { { 0, now }, { TAKES_OVER, valueAt(own, TAKES_OVER) } }
	for _, key in own do
		if key[1] > TAKES_OVER then table.insert(list, key) end
	end
	return list
end

local function noPace() end

-- `frame`: his Root's place, looking the way he looks. Nil where the scene has none of its own on `mapName`.
function giantLight.New(scene: giantScenes.TScene, mapName: string, frame: CFrame): TLight?
	local place = if scene.Light then scene.Light[mapName] else nil
	if not place then return nil end
	coreLava.HoldLight(true)
	local data: { [string]: { [string]: Track.TRaw } } = {}
	for on, list in place.Keys do
		local owner: any = if on == "Lighting" then Lighting else Lighting:FindFirstChild(on)
		if not owner then continue end
		data[on] = {}
		for name, keys: any in list do
			-- A name for keys: the same as that one's.
			local own = if type(keys) == "string" then (list :: any)[keys] else keys
			data[on][name] = raw(if scene.Glide then takenOver(own, owner[name]) else own, owner[name])
		end
	end
	local glows = table.create(#place.Glows)
	for index, glow in place.Glows do
		glows[index] = {
			At = glow.At,
			Up = Vector3.yAxis,
			Long = glow.Long,
			Wide = glow.Wide,
			Emission = glow.Emission or 0.8,
			Color = giantScenes.Resolve(glow.Color),
			Bright = raw(if scene.Glide then takenOver(glow.Bright, 0) else glow.Bright, 0),
		}
	end
	local holder = Instance.new("Folder")
	holder.Name = "GiantLight"
	holder.Parent = Workspace
	local light = Light.New(data, false)
	Light.Begin(light)
	local air = Air.New({ Glows = glows } :: any, holder, noPace)
	Air.Begin(air, frame, 0)
	return { Light = light, Air = air, Holder = holder }
end

function giantLight.Step(light: TLight, clock: number, dt: number)
	Light.Step(light.Light, clock, false)
	Air.Step(light.Air, clock, dt)
end

-- As it was found, whatever stage of the map is on.
function giantLight.Release(light: TLight)
	Air.End(light.Air)
	Light.End(light.Light)
	light.Holder:Destroy()
	coreLava.HoldLight(false)
end

return giantLight
