-- The places a map keeps for what comes down to it (<Map>.stall.json's `places`): the drop pods' before the trader robot's
-- stall, an arrangement for each size of squad so one pod or four stand evenly about the stall's own middle, and, under a
-- rock roof, the upgrade pod's (several, one drawn at a time) and GOOBER's. arenaMap reads them by name out of the map's
-- Places folder, each an empty Model whose pivot is where that thing stands: `Pod<of how many>_<which>`, `Upgrade<n>`,
-- `Robot`.
local roblox = require("@lune/roblox")
local stall = require("./stall")

local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame
local V = Vector3.new

local places = {}

export type TPlace = { Name: string, At: any, Yaw: number }

-- Each pod's place about the pods' middle, by how many there are: right of it and toward the stall (studs, whole ground
-- cells of 4, so a shaft under any of them is cut on the cells), and its turn (degrees), its door toward the stall.
local PODS = {
	{ { 0, 0, 0 } },
	{ { -8, 0, 0 }, { 8, 0, 0 } },
	{ { 0, 0, 0 }, { -16, 4, -20 }, { 16, 4, 20 } },
	{ { -8, 0, 0 }, { 8, 0, 0 }, { -24, 8, -30 }, { 24, 8, 30 } },
}

function places.Read(layout: stall.TLayout): { TPlace }
	local list: { TPlace } = {}
	for name, place in (layout :: any).places or {} do
		if type(place) ~= "table" then continue end
		local at = V(place.at[1], place.at[2], place.at[3])
		if name ~= "Pods" then
			table.insert(list, { Name = name, At = at, Yaw = place.yaw })
			continue
		end
		local turn = math.rad(place.yaw)
		-- CFrame.Angles(0, yaw, 0)'s own right and front.
		local right, front = V(math.cos(turn), 0, -math.sin(turn)), V(-math.sin(turn), 0, -math.cos(turn))
		for count, pods in PODS do
			for index, pod in pods do
				local stands = at + right * pod[1] + front * pod[2]
				-- No crumbs of a quarter turn's sine.
				stands = V(math.round(stands.X * 100) / 100, stands.Y, math.round(stands.Z * 100) / 100)
				table.insert(list, { Name = `Pod{count}_{index}`, At = stands, Yaw = place.yaw + pod[3] })
			end
		end
	end
	table.sort(list, function(a, b)
		return a.Name < b.Name
	end)
	return list
end

function places.Lay(map: any, list: { TPlace })
	local folder = Instance.new("Folder")
	folder.Name = "Places"
	folder.Parent = map
	for _, place in list do
		local model = Instance.new("Model")
		model.Name = place.Name
		model.WorldPivotData = CFrame.new(place.At) * CFrame.Angles(0, math.rad(place.Yaw), 0)
		model.Parent = folder
	end
end

return places
