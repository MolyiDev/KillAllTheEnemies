-- A crowd of up to 740 bodies built on this client alone, for the benchmark's `flash/` cases: how the hit flash can
-- stay on with more bodies than the engine draws Highlights (255). Studio's own probe and what it found:
-- performance/crowd-740-2026-12-18. Nothing of the game's crowd is touched: the bodies are rigs the case owns, walked
-- by their Root bone, and destroyed as it ends.
--
-- Kinds:
--   own   every body owning a bound Highlight (the game today), at most 255
--   swap  plain rigs for all and rigs owning a Highlight worn by the nearest: a far body takes one by its Root.Transform
--   pool  a Humanoid in every body's model (its own cluster), a pool of Highlights re-aimed at whoever is hit
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local FlashCrowd = {}

local Tune = table.freeze({
	TEMPLATE = "Mummy4",
	CLIP_SET = "Mummy",
	HOME_SPACING = 1024,
	-- Out past the game's own homes (EnemiesController's grid is 16 x 16 round the origin).
	HOME_FROM = 20,
	RIGS_PER_HOME = 16,
	HIGHLIGHT_CAP = 255,
	NEAR = 200,
	POOL = 64,
	-- The game's animated sets (EnemiesController's MAX_ANIMATED and TOUCH_MAX_ANIMATED).
	ANIMATED = 100,
	TOUCH_ANIMATED = 50,
	FLASH_FRAMES = 4,
	BUILD_A_FRAME = 40,
	NEAREST = 14,
	FARTHEST = 164,
	FAN_DEGREES = 70,
	WALK_RADIUS = 2,
	WALK_TURN = 0.8,
})

local FAR_AWAY = CFrame.new(0, 2 ^ 24, 0)

type TRig = {
	Model: Model,
	Root: Bone,
	Base: CFrame,
	Flash: Highlight?,
}

type TBody = {
	At: Vector3,
	Phase: number,
	Rig: TRig,
	Plain: TRig?,
	IsNear: boolean,
}

local kind = "own"
local folder: Folder? = nil
local bodies: { TBody } = {}
local pool: { Highlight } = {}
local poolNext = 1
local fading: { [Highlight]: number } = {}
local frame = 0
local walkClock = 0
local swapDebt = 0
local homes = 0
-- The first so many bodies walk with their clip; the swap kind never takes their rigs.
local animatedCount = 0
local random = Random.new(7)
local connection: RBXScriptConnection? = nil

-- How many Highlights the place holds before the crowd is built (the game's parked rigs and corpses keep theirs).
local function highlightsIn(): number
	local count = 0
	for _, item in Workspace:GetDescendants() do
		if item:IsA("Highlight") then
			count += 1
		end
	end
	return count
end

local function nextHome(): Vector3
	local row = 8
	local index = homes
	homes += 1
	return Vector3.new(Tune.HOME_FROM + index % row, 0, Tune.HOME_FROM + index // row) * Tune.HOME_SPACING
end

local function newFlash(): Highlight
	local flash = Instance.new("Highlight")
	flash.FillColor = Color3.new(1, 1, 1)
	flash.FillTransparency = 1
	flash.OutlineTransparency = 1
	flash.DepthMode = Enum.HighlightDepthMode.Occluded
	return flash
end

local function makeRig(parent: Folder, home: Vector3, hasFlash: boolean, hasHumanoid: boolean): TRig
	local model = (ReplicatedStorage.Models.Enemies :: any)[Tune.TEMPLATE]:Clone() :: Model
	local mesh = model.PrimaryPart :: MeshPart
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CFrame += home
			part.CastShadow = false
		end
	end
	local flash = nil
	if hasFlash then
		flash = newFlash()
		flash.Parent = model
	end
	if hasHumanoid then
		local humanoid = Instance.new("Humanoid")
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		humanoid.EvaluateStateMachine = false
		humanoid.Parent = model
	end
	local root = mesh:FindFirstChild("Root") :: Bone
	root.Transform = FAR_AWAY
	model.Parent = parent
	return { Model = model, Root = root, Base = (mesh.CFrame * root.CFrame):Inverse(), Flash = flash }
end

-- `count` rigs, Tune.RIGS_PER_HOME a home, a few a frame (each parented rebuilds its home).
local function makeRigs(parent: Folder, count: number, hasFlash: boolean, hasHumanoid: boolean): { TRig }
	local rigs = table.create(count)
	local home = nextHome()
	for index = 1, count do
		if (index - 1) % Tune.RIGS_PER_HOME == 0 and index > 1 then home = nextHome() end
		rigs[index] = makeRig(parent, home, hasFlash, hasHumanoid)
		if index % Tune.BUILD_A_FRAME == 0 then task.wait() end
	end
	return rigs
end

local function place(body: TBody)
	local angle = walkClock * Tune.WALK_TURN + body.Phase
	local at = body.At + Vector3.new(math.cos(angle), 0, math.sin(angle)) * Tune.WALK_RADIUS
	local facing = Vector3.new(-math.sin(angle), 0, math.cos(angle))
	local rig = body.Rig
	rig.Root.Transform = rig.Base * CFrame.lookAt(at, at + facing)
end

-- Spots in a fan before the camera, nearest first.
local function spots(count: number, feet: Vector3): { TBody }
	local look = Workspace.CurrentCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
	local yaw = math.atan2(look.X, look.Z)
	local list = table.create(count)
	for index = 1, count do
		local distance = Tune.NEAREST + (Tune.FARTHEST - Tune.NEAREST) * math.sqrt(index / count)
		local angle = yaw + (random:NextNumber() - 0.5) * math.rad(Tune.FAN_DEGREES)
		list[index] = {
			At = feet + Vector3.new(math.sin(angle), 0, math.cos(angle)) * distance,
			Phase = random:NextNumber() * math.pi * 2,
			Rig = nil :: any,
			Plain = nil,
			IsNear = false,
		}
	end
	return list
end

-- Builds the crowd of `count` bodies of `crowdKind` before the camera, standing at `feet`: what it built, for the log.
function FlashCrowd.Build(crowdKind: string, count: number, feet: Vector3): string
	FlashCrowd.Destroy()
	kind = crowdKind
	random = Random.new(7)
	homes = 0
	frame = 0
	swapDebt = 0
	local room = Tune.HIGHLIGHT_CAP - highlightsIn()
	local made = Instance.new("Folder")
	made.Name = "BenchFlashCrowd"
	made.Parent = Workspace
	folder = made

	if kind == "own" then count = math.min(count, room) end
	bodies = spots(count, feet)
	local near = math.min(Tune.NEAR, room, count)
	if kind == "own" then
		for index, rig in makeRigs(made, count, true, false) do
			bodies[index].Rig = rig
		end
	elseif kind == "swap" then
		local plains = makeRigs(made, count, false, false)
		local flashes = makeRigs(made, near, true, false)
		for index, body in bodies do
			body.Plain = plains[index]
			body.IsNear = index <= near
			body.Rig = if body.IsNear then flashes[index] else plains[index]
		end
	else
		for index, rig in makeRigs(made, count, false, true) do
			bodies[index].Rig = rig
		end
		local flashes = Instance.new("Folder")
		flashes.Name = "Flashes"
		for _ = 1, math.min(Tune.POOL, room) do
			local flash = newFlash()
			flash.Parent = flashes
			table.insert(pool, flash)
		end
		flashes.Parent = made
	end

	local walk = (ReplicatedStorage.Animations.Enemies :: any)[Tune.CLIP_SET]:FindFirstChild("Walk")
	local animated = if UserInputService.TouchEnabled then Tune.TOUCH_ANIMATED else Tune.ANIMATED
	animatedCount = math.min(animated, #bodies)
	for index = 1, animatedCount do
		local controller = bodies[index].Rig.Model:FindFirstChildOfClass("AnimationController")
		local animator = if controller then controller:FindFirstChildOfClass("Animator") else nil
		if walk and animator then animator:LoadAnimation(walk):Play(0) end
	end

	connection = RunService.RenderStepped:Connect(frameLabel("Bench.flashCrowd", function(dt: number)
		frame += 1
		walkClock += dt
		for _, body in bodies do
			place(body)
		end
		for flash, endFrame in fading do
			if frame < endFrame then continue end
			flash.FillTransparency = 1
			fading[flash] = nil
		end
	end))

	return `{kind}: {#bodies} bodies, {homes} homes, {highlightsIn()} Highlights in the place ({Tune.HIGHLIGHT_CAP - room} before), {if kind
			== "swap"
		then near
		else 0} near`
end

local function hit()
	local body = bodies[random:NextInteger(1, #bodies)]
	if kind == "swap" and not body.IsNear then return end
	local flash = body.Rig.Flash
	if kind == "pool" then
		local pooled = pool[poolNext]
		poolNext = poolNext % #pool + 1
		pooled.Adornee = body.Rig.Model
		flash = pooled
	end
	if not flash then return end
	flash.FillTransparency = 0
	fading[flash] = frame + Tune.FLASH_FRAMES
end

-- A far body takes a near one's Highlight rig by its Root alone; the near one goes back to its plain rig.
local function swap()
	local far, near = nil, nil
	for _ = 1, 20 do
		local body = bodies[random:NextInteger(animatedCount + 1, #bodies)]
		if not far and not body.IsNear then far = body end
		if not near and body.IsNear then near = body end
	end
	if not far or not near then return end
	local flashRig = near.Rig
	near.Rig = near.Plain :: TRig
	near.IsNear = false
	far.Rig.Root.Transform = FAR_AWAY
	far.Rig = flashRig
	far.IsNear = true
	place(near)
	place(far)
end

-- A phase's `Each`: `hits` bodies flashed a frame and, for the swap kind, `swaps` swaps a frame (fractions carry over).
function FlashCrowd.Work(hits: number, swaps: number): (elapsed: number) -> ()
	return function()
		for _ = 1, hits do
			hit()
		end
		swapDebt += swaps
		while swapDebt >= 1 do
			swapDebt -= 1
			swap()
		end
	end
end

function FlashCrowd.Destroy()
	if connection then connection:Disconnect() end
	connection = nil
	if folder then folder:Destroy() end
	folder = nil
	table.clear(bodies)
	table.clear(pool)
	table.clear(fading)
	poolNext = 1
end

return FlashCrowd
