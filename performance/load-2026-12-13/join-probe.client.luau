-- The join probe (2026-12-13): a throwaway LocalScript put in StarterPlayer.StarterPlayerScripts for one Studio
-- playtest of the Game place, deleted after. Prints once a second: how many of ReplicatedStorage.Sounds' Sounds are
-- loaded (and of them Events' and Guns'), Studio's Sounds memory tag, the worst frame and how many went past 50 ms, the
-- copies warmAssets has staged, and when the loading screen's assets are in and it lifts (LoadingGate). Studio has
-- every asset cached, so this shows what is fetched and when, never how long a phone takes to download it; and the
-- memory tags count the playtest's server and client together.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Stats = game:GetService("Stats")

local t0 = os.clock()

local function log(message: string)
	print(string.format("[JoinProbe %6.2f] %s", os.clock() - t0, message))
end

local function census(): string
	local sounds = ReplicatedStorage:FindFirstChild("Sounds")
	if not sounds then return "no Sounds yet" end
	local count, loaded, events, guns = 0, 0, 0, 0
	for _, sound in sounds:GetDescendants() do
		if not sound:IsA("Sound") then continue end
		count += 1
		if not sound.IsLoaded then continue end
		loaded += 1
		if sound:IsDescendantOf(sounds.Events) then
			events += 1
		end
		if sound:IsDescendantOf(sounds.Guns) then
			guns += 1
		end
	end
	local warm = workspace:FindFirstChild("WarmAssets")
	return string.format(
		"loaded %d/%d (events %d, guns %d) Sounds=%.0fMB staged=%d",
		loaded,
		count,
		events,
		guns,
		Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.Sounds),
		if warm then #warm:GetChildren() else 0
	)
end

log("start " .. census())
if not game:IsLoaded() then game.Loaded:Wait() end
log("game.Loaded " .. census())
task.spawn(function()
	local ui = StarterPlayer.StarterPlayerScripts:WaitForChild("GlobalClient"):WaitForChild("UI")
	local gate = require(ui:WaitForChild("LoadingGate")) :: any
	gate.OnLoaded(function()
		log("gate: assets loaded")
	end)
	gate.OnLifted(function()
		log("gate: lifted")
	end)
end)

local worst, hitches = 0, 0
RunService.Heartbeat:Connect(function(dt: number)
	worst = math.max(worst, dt)
	if dt > 0.05 then
		hitches += 1
	end
end)
for _ = 1, 40 do
	task.wait(1)
	log(string.format("worst=%.0fms hitches>50ms=%d %s", worst * 1000, hitches, census()))
	worst, hitches = 0, 0
end
