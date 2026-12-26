-- Throwaway: every emote on this client, its errors, its long frames, what it asks to hear and how far a leg stands off its hip.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local LogService = game:GetService("LogService")
local player = Players.LocalPlayer
local client = player:WaitForChild("PlayerScripts"):WaitForChild("GlobalClient")
local EmotesController = require(client.Controllers.EmotesController)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Ids = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)
local say = function(...)
	print("EMOTEPROBE|", ...)
end
local errors = 0
LogService.MessageOut:Connect(function(text, kind)
	if kind == Enum.MessageType.MessageError then
		errors += 1
		if errors < 12 then say("ERROR", text) end
	end
end)
local heard = {}
for _, name in { "PlayWorldNamed", "PlayFlatNamed" } do
	local was = SoundsCore[name]
	SoundsCore[name] = function(group, cue, ...)
		local a, b, c = was(group, cue, ...)
		if group == "Emotes" or group == "BravoHome" then
			local key = `{group}/{cue}{if a or b then "" else " (none)"}`
			heard[key] = (heard[key] or 0) + 1
		end
		return a, b, c
	end
end
local longest, gap = 0, 0
RunService.PreRender:Connect(function(dt)
	longest = math.max(longest, dt)
end)
RunService.PreRender:Connect(function()
	local body = player.Character
	local torso = body and body:FindFirstChild("Torso")
	if not torso then return end
	for side, x in { Right = 0.5, Left = -0.5 } do
		local leg = body:FindFirstChild(`{side} Leg`)
		if leg then
			gap =
				math.max(gap, ((leg.CFrame * Vector3.new(0, 1, 0)) - (torso.CFrame * Vector3.new(x, -1, 0))).Magnitude)
		end
	end
end)
local function run(name, seconds, begin)
	longest, gap = 0, 0
	table.clear(heard)
	local before, ok, answer = errors, pcall(begin)
	task.wait(0.4)
	local isOn = EmotesController.Of(player) ~= nil
	task.wait(seconds)
	local cues = {}
	local root = player.Character and player.Character.PrimaryPart
	local far = root and math.round((root.Position - workspace.CurrentCamera.CFrame.Position).Magnitude)
	for key, n in heard do
		table.insert(cues, `{key} x{n}`)
	end
	table.sort(cues)
	say(
		name,
		"health",
		player.Character
			and player.Character:FindFirstChildOfClass("Humanoid")
			and math.round(player.Character.Humanoid.Health),
		"ok",
		ok,
		answer,
		"on",
		isOn,
		"errors",
		errors - before,
		"longest ms",
		math.round(longest * 1000),
		"lens at",
		far,
		"leg off hip",
		math.round(gap * 100) / 100,
		"|",
		table.concat(cues, ", ")
	)
	EmotesController.Stop()
	task.wait(2)
end
repeat
	task.wait(0.5)
until player.Character and EmotesController.CanPlay()
task.wait(4)
-- The lobby's title screen looks from far over the map, where no emote is drawn (Bodies' RANGE): off it, as PLAY does.
local own = player.PlayerScripts:FindFirstChild("Client")
local entering = own and own.Controllers:FindFirstChild("LobbyEnteringController")
if entering then
	local controller = require(entering)
	if controller.IsOpen() then controller.Close() end
	task.wait(4)
end
say("start")
-- The dances first: in a match the waves have an idle body down within a minute.
for name, seconds in { SixSeven = 9, Gangnam = 7, Dab = 3 } do
	run(name, seconds, function()
		ReplicatedStorage:WaitForChild("EmoteProbeAsk"):FireServer(Ids[name])
	end)
end
for luck, name in { "plain", "super", "mega" } do
	run(`dap {name}`, 8, function()
		return EmotesController.ShowPair(Ids.Dap, luck)
	end)
end
run("rps", 9, function()
	return EmotesController.ShowPair(Ids.RockPaperScissors)
end)
say("end, errors", errors)
