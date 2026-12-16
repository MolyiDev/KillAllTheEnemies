-- GEM RAIN and GOLD RAIN: they pour out of the sky round the local player, bounce, and fly into them. A picture of what
-- AbuseService pays in the same seconds: nothing is counted here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Types = require(script.Parent.Types)

local Tune = table.freeze({
	-- Drops a second and the most at once, at graphics scale 1; a bigger sum pours harder, up to twice this.
	RATE = 16,
	POOL = 60,
	RADIUS = 34,
	NEAR = 5,
	HEIGHT = 48,
	FALL = 60,
	ACCEL = 90,
	SPIN = 5,
	-- It bounces this high over this long, waits, and is pulled in, faster and faster.
	BOUNCE = 2.2,
	BOUNCE_SECONDS = 0.4,
	REST_MIN = 0.1,
	REST_MAX = 0.7,
	PULL = 0.42,
	SIZE = 2.1,
	-- No more landings than this are heard a second, and each one taken is a step higher than the last, starting over
	-- after a gap.
	LAND_GAP = 0.1,
	STEPS = 12,
	STEP_GAP = 0.6,
})

type TDrop = {
	Part: BasePart,
	From: Vector3,
	Floor: number,
	At: number,
	Lands: number,
	Rest: number,
	HasLanded: boolean,
	Yaw: number,
}

-- The lobby's place has no Gem of its own: the mesh its gift shop's Gems are.
local GEM_MESH = "rbxassetid://101779841256294"

local Rain = {}

-- A rain of `kind`, its sounds `landing` (Sounds.Gem or Sounds.Coin's) as each lands.
function Rain.New(kind: "Gem" | "Coin"): Types.TEffect
	local rain = {}
	local drops: { TDrop } = {}
	local pool: { BasePart } = {}
	local template: BasePart? = nil
	local isOn = false
	local rate = 0
	local owed = 0
	local heardAt, takenAt = 0, 0
	local step = 0

	local function build(): BasePart
		local models = ReplicatedStorage:FindFirstChild("Models")
		local found = if models then models:FindFirstChild(kind) else nil
		local part: BasePart
		if found and found:IsA("BasePart") then
			part = found:Clone()
			part.Size *= Tune.SIZE / math.max(part.Size.X, part.Size.Y, part.Size.Z)
		else
			part = Instance.new("Part")
			part.Size = Vector3.one * Tune.SIZE
			part.Color = Color3.fromRGB(80, 205, 255)
			part.Material = Enum.Material.Neon
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.FileMesh
			mesh.MeshId = GEM_MESH
			mesh.Parent = part
		end
		part.Name = `Abuse{kind}`
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false

		return part
	end

	local function root(): BasePart?
		local character = Players.LocalPlayer.Character
		local found = if character then character:FindFirstChild("HumanoidRootPart") else nil
		return if found and found:IsA("BasePart") then found else nil
	end

	local function drop(now: number, body: BasePart)
		local angle = math.random() * 2 * math.pi
		local reach = Tune.NEAR + (Tune.RADIUS - Tune.NEAR) * math.sqrt(math.random())
		local over = body.Position + Vector3.new(math.cos(angle) * reach, 0, math.sin(angle) * reach)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { body.Parent :: Instance }
		-- From just over their head: a rain that starts over a roof still lands by them.
		local hit = Workspace:Raycast(over + Vector3.new(0, 4, 0), Vector3.new(0, -40, 0), params)
		local floor = if hit then hit.Position.Y else body.Position.Y - 3
		local from = Vector3.new(over.X, body.Position.Y + Tune.HEIGHT, over.Z)
		local fall = from.Y - floor
		local lands = (-Tune.FALL + math.sqrt(Tune.FALL * Tune.FALL + 2 * Tune.ACCEL * fall)) / Tune.ACCEL
		local part = table.remove(pool)
		if not part then
			template = template or build()
			part = (template :: BasePart):Clone()
		end
		part.CFrame = CFrame.new(from)
		part.Parent = Workspace
		table.insert(drops, {
			Part = part,
			From = from,
			Floor = floor + Tune.SIZE / 2,
			At = now,
			Lands = lands,
			Rest = Tune.REST_MIN + (Tune.REST_MAX - Tune.REST_MIN) * math.random(),
			HasLanded = false,
			Yaw = math.random() * 2 * math.pi,
		})
	end

	local function take(now: number, at: Vector3)
		step = if now - takenAt > Tune.STEP_GAP then 0 else math.min(step + 1, Tune.STEPS)
		takenAt = now
		SoundsCore.PlayWorldClimb(kind, if kind == "Gem" then "Land" else "Clink", at, 2 ^ (step / 12))
	end

	function rain.Start(start: Types.TStart)
		isOn = true
		local big = if kind == "Gem" then 2500 else 100000
		rate = Tune.RATE * GraphicsQualityController.Scale() * (1 + math.min(start.Amount / big, 1))
	end

	function rain.Stop()
		isOn = false
	end

	function rain.Step(now: number, dt: number): boolean
		local body = root()
		owed = if isOn and body then math.min(owed + rate * dt, 3) else 0
		while owed >= 1 and body do
			owed -= 1
			if #drops < Tune.POOL then drop(now, body) end
		end

		for index = #drops, 1, -1 do
			local each = drops[index]
			local age = now - each.At
			local spin = CFrame.Angles(0, each.Yaw + age * Tune.SPIN, 0)
			if age < each.Lands then
				local y = each.From.Y - Tune.FALL * age - Tune.ACCEL * age * age / 2
				each.Part.CFrame = CFrame.new(each.From.X, y, each.From.Z) * spin
				continue
			end
			local landed = age - each.Lands
			local spot = Vector3.new(each.From.X, each.Floor, each.From.Z)
			if not each.HasLanded then
				each.HasLanded = true
				if now - heardAt > Tune.LAND_GAP then
					heardAt = now
					SoundsCore.PlayWorldNamed(kind, if kind == "Gem" then "Land" else "Thump", spot, 0.6)
				end
			end
			local bounce = math.min(landed / Tune.BOUNCE_SECONDS, 1)
			spot += Vector3.new(0, Tune.BOUNCE * 4 * bounce * (1 - bounce), 0)
			local pulled = math.clamp((landed - Tune.BOUNCE_SECONDS - each.Rest) / Tune.PULL, 0, 1)
			if pulled < 1 then
				if pulled > 0 and body then spot = spot:Lerp(body.Position, pulled * pulled * pulled) end
				each.Part.CFrame = CFrame.new(spot) * spin
				continue
			end
			if body then take(now, body.Position) end
			each.Part.Parent = nil
			table.insert(pool, each.Part)
			drops[index] = drops[#drops]
			drops[#drops] = nil
		end

		return isOn or #drops > 0
	end

	return rain
end

return Rain
