-- A body spat out by the T-Rex (reviveFx.Spill): how its bricks come to rest. Runs the game's own module.
return function(Context)
	local RunService = game:GetService("RunService")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local reviveFx = require(ReplicatedStorage.Fx.Client.Utils.reviveFx)
	local floor = Instance.new("Part"); floor.Anchored = true; floor.Size = Vector3.new(200, 1, 200); floor.Position = Vector3.new(0, -0.5, 0)
	local arena = Instance.new("Folder"); arena.Name = "Arena"; arena.Parent = workspace; floor.Parent = arena
	local function body()
		local m = Instance.new("Model")
		local sizes = { Torso = Vector3.new(2, 2, 1), Head = Vector3.new(2, 1, 1), ["Left Arm"] = Vector3.new(1, 2, 1), ["Right Arm"] = Vector3.new(1, 2, 1), ["Left Leg"] = Vector3.new(1, 2, 1), ["Right Leg"] = Vector3.new(1, 2, 1) }
		local spots = { Torso = Vector3.new(0, 0, 0), Head = Vector3.new(0, 1.5, 0), ["Left Arm"] = Vector3.new(-1.5, 0, 0), ["Right Arm"] = Vector3.new(1.5, 0, 0), ["Left Leg"] = Vector3.new(-0.5, -2, 0), ["Right Leg"] = Vector3.new(0.5, -2, 0) }
		for name, size in sizes do
			local p = Instance.new("Part"); p.Name = name; p.Size = size; p.Anchored = true
			p.CFrame = CFrame.new(Vector3.new(0, 14, 17) + spots[name]); p.Parent = m
		end
		-- Context.Label "worn": a big hat, a pack and a cape too, about twice the bricks.
		if Context.Label == "worn" then
			for name, size in { Hat = Vector3.new(3, 2, 3), Pack = Vector3.new(2, 2, 1), Cape = Vector3.new(2, 3, 1) } do
				local accessory = Instance.new("Accessory"); accessory.Name = name
				local handle = Instance.new("Part"); handle.Name = "Handle"; handle.Size = size; handle.Anchored = true
				handle.CFrame = CFrame.new(Vector3.new(0, 14, 17) + (if name == "Hat" then Vector3.new(0, 3, 0) else Vector3.new(0, 0, 1.2)))
				handle.Parent = accessory; accessory.Parent = m
			end
		end
		m.Parent = workspace
		return m
	end
	local runs, done = 12, 0
	local players = {}
	for i = 1, runs do
		players[i] = { Name = "P" .. i }
	end
	local mouth, onto = Vector3.new(-0.4, 6.7, 24), Vector3.new(-0.4, 0, 28.75)
	local index = 0
	local started = os.clock()
	local totalStacked, totalBricks, tallest, widest = 0, 0, 0, 0
	local sum, within = Vector3.zero, 0
	local function nextRun()
		index += 1
		if index > runs then
			local mean = sum / totalBricks
			print(string.format("spill: %d runs, %.1f bricks each, %.1f resting on another (%.0f%%), tallest %.2f studs, farthest %.1f from the pile's middle, %.0f%% within 5; they lie (%.1f, %.1f) off it on average (x, z: z is on from the mouth)", runs, totalBricks / runs, totalStacked / runs, 100 * totalStacked / totalBricks, tallest, widest, 100 * within / totalBricks, mean.X, mean.Z))
			return
		end
		local m = body()
		reviveFx.Spill(players[index] :: any, m, mouth, onto)
		m:Destroy()
		started = os.clock()
	end
	nextRun()
	RunService.Heartbeat:Connect(function(dt)
		reviveFx.Step(dt)
		if index > runs or os.clock() - started < 2.5 then return end
		local folder = workspace:FindFirstChild("ReviveBricks")
		for _, brick in folder:GetChildren() do
			totalBricks += 1
			local bottom = brick.Position.Y - brick.Size.Y / 2
			if bottom > 0.1 then totalStacked += 1 end
			tallest = math.max(tallest, brick.Position.Y + brick.Size.Y / 2)
			local off = (brick.Position - onto) * Vector3.new(1, 0, 1)
			widest = math.max(widest, off.Magnitude)
			sum += off
			if off.Magnitude <= 5 then within += 1 end
		end
		reviveFx.Clear(players[index] :: any)
		nextRun()
	end)
end
