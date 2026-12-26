-- The cave's webs as this client draws them (the map's `Silk`, tools/maps/webs.py): each is there twice, solid and as
-- `<name>Far`, a picture of the same threads on a sheet of a few dozen triangles, and one of the two is in the world. The
-- solid one from near on High graphics alone, and for as long as a story scene holds it (its lens goes up to them, it
-- moves the den and hides the great web by name).
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)

local mapSilk = {}

local Tune = table.freeze({
	-- Solid within this many studs of a web's box (times the graphics' Scale), and until SLACK past it. At 20 from its
	-- sheet the picture still passes for the web.
	REACH = 25,
	SLACK = 8,
	-- How often it is asked.
	EVERY = 0.25,
	-- The beads of light on the great web stay with its picture: its hub is the map's landmark.
	KEPT = "ThroneBeads",
	FAR = "Far$",
})

type TWeb = {
	Far: BasePart,
	Solid: { BasePart },
	Middle: Vector3,
	Half: Vector3,
	IsFar: boolean,
	-- What the last change took out of the picture, left in it for a step: a mesh first drawn is blank for a moment.
	Leaving: { BasePart }?,
}

local webs: { TWeb } = {}
local home: Instance?
-- The pictures are here: until then every web stays solid.
local isReady = false
local holds = 0
local nextAt = 0

local function dropLeaving(web: TWeb)
	local leaving = web.Leaving
	if not leaving then return end
	web.Leaving = nil
	for _, part in leaving do
		part.Parent = nil
	end
end

local function show(web: TWeb, isFar: boolean)
	dropLeaving(web)
	if web.IsFar == isFar then return end
	web.IsFar = isFar
	-- It stands in the map unseen, for the server and Studio.
	if isFar then web.Far.Transparency = 0 end
	local coming, leaving = web.Solid, { web.Far }
	if isFar then
		coming, leaving = leaving, coming
	end
	for _, part in coming do
		part.Parent = home
	end
	web.Leaving = leaving
end

-- How far `at` is from the web's box, which stands square to the world.
local function distanceTo(web: TWeb, at: Vector3): number
	return ((at - web.Middle):Abs() - web.Half):Max(Vector3.zero).Magnitude
end

-- The map's webs, once it is whole.
function mapSilk.Take(arena: Instance)
	local silk = arena:FindFirstChild("Silk")
	if not silk or home then return end
	home = silk
	local all: { Instance } = {}
	for _, far in silk:GetChildren() do
		if not far:IsA("BasePart") or not string.find(far.Name, Tune.FAR) then continue end
		local name = string.gsub(far.Name, Tune.FAR, "")
		local solid: { BasePart } = {}
		for _, own in { name, `{name}Beads` } do
			local part = if own ~= Tune.KEPT then silk:FindFirstChild(own) else nil
			if part and part:IsA("BasePart") then table.insert(solid, part) end
		end
		table.insert(all, far)
		table.insert(webs, {
			Far = far,
			Solid = solid,
			Middle = far.Position,
			Half = far.Size / 2,
			IsFar = false,
			Leaving = nil,
		})
		far.Parent = nil
	end
	if #all == 0 then return end
	task.spawn(function()
		ContentProvider:PreloadAsync(all)
		isReady = true
	end)
end

function mapSilk.Step(now: number)
	if not isReady or holds > 0 or now < nextAt then return end
	nextAt = now + Tune.EVERY
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local at = camera.CFrame.Position
	local isHigh = GraphicsQualityController.Tier() >= GraphicsQualityController.HIGH
	local reach = Tune.REACH * GraphicsQualityController.Scale()
	for _, web in webs do
		local limit = if web.IsFar then reach else reach + Tune.SLACK
		show(web, not isHigh or distanceTo(web, at) > limit)
	end
end

-- Every web solid, at once, until Free.
function mapSilk.Hold()
	holds += 1
	for _, web in webs do
		show(web, false)
		dropLeaving(web)
	end
end

function mapSilk.Free()
	holds = math.max(holds - 1, 0)
end

return mapSilk
