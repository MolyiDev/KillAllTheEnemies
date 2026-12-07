-- A champion as a statue (a board's #1 of all time, or one #1 on both): their own avatar as Roblox shows it, R15 with their body, layered clothing and
-- all (never the R6 body the match cuts equipment to: layered clothing wears only on R15), built here (an avatar built
-- on a client lost its clothes and face: the description did not load there), a quarter over life size, standing on
-- the plinth's Stand. Nothing collides with it or finds it; every client poses it and dresses it in its aura
-- (LeaderboardController's Statue). Yields on the web.
local Players = game:GetService("Players")

local Statues = {}

Statues.SCALE = 1.25
-- What a client finds the statue by, and the one going (it sinks it into the plinth before it is gone).
Statues.NAME = "Champion"
Statues.LEAVING = "ChampionLeaving"
local LEAVE_SECONDS = 1.5

-- How far the model's pivot stands over its feet (the body's own parts: a handle is not on its joint yet).
local function liftOf(model: Model): number
	model:PivotTo(CFrame.identity)
	local lowest = 0
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then lowest = math.min(lowest, part.Position.Y - part.Size.Y / 2) end
	end
	return -lowest
end

local function buildAsync(userId: number): Model?
	local fetched, description = false, nil
	if userId > 0 then
		fetched, description = pcall(Players.GetHumanoidDescriptionFromUserIdAsync, Players, userId)
	end
	if not fetched then description = Instance.new("HumanoidDescription") end

	local built, model =
		pcall(Players.CreateHumanoidModelFromDescriptionAsync, Players, description, Enum.HumanoidRigType.R15)
	if not built or not model then
		warn(`[LeaderboardService] no statue for {userId}: {model}`)
		return nil
	end
	for _, child in model:GetDescendants() do
		if child:IsA("LuaSourceContainer") then child:Destroy() end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		-- Clients write its joints' Transform (LeaderboardController's Pose), which an Animator would write over.
		local animator = humanoid:FindFirstChildOfClass("Animator")
		if animator then animator:Destroy() end
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		humanoid.EvaluateStateMachine = false
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Anchored = true
		model.PrimaryPart = root
	end
	model:ScaleTo(Statues.SCALE)
	return model
end

-- Stands `userId` on `holder`'s plinth (0 for nobody), the one there going. False when `isCurrent()` says another
-- came while it was built.
function Statues.Stand(holder: Instance, userId: number, isCurrent: () -> boolean): boolean
	local model = if userId ~= 0 then buildAsync(userId) else nil
	if not isCurrent() then
		if model then model:Destroy() end
		return false
	end

	local old = holder:FindFirstChild(Statues.NAME)
	if old then
		old.Name = Statues.LEAVING
		task.delay(LEAVE_SECONDS, old.Destroy, old)
	end
	if not model then return true end

	local pedestal = holder:FindFirstChild("Pedestal")
	local stand = pedestal and pedestal:FindFirstChild("Stand")
	if not (stand and stand:IsA("BasePart")) then
		model:Destroy()
		return true
	end
	local lift = liftOf(model)
	model:PivotTo(stand.CFrame * CFrame.new(0, -stand.Size.Y / 2 + lift, 0))
	model.Name = Statues.NAME
	-- Sent whole and kept, as the boards are: a body whose limbs streamed in later stood bare on some clients.
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	model.Parent = holder
	-- Set once it is in the Workspace: a body put in collides until its parts are told otherwise. Only its root is
	-- anchored: its limbs hang on their joints, which clients turn.
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end

	return true
end

return Statues
