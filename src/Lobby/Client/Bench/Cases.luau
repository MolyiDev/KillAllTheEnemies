-- The lobby's cases (GlobalClient/Bench): its places stood in and looked round, every screen, the party made on a pad,
-- the last run's results, and the range with every gun, ability, look and trick.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local GlobalBench = Players.LocalPlayer.PlayerScripts.GlobalClient.Bench
local Common = require(GlobalBench.Common)
local Kit = require(GlobalBench.Kit)
local Types = require(GlobalBench.Types)
local LobbyController = require(script.Parent.Parent.Controllers.LobbyController)
local LobbyEnteringController = require(script.Parent.Parent.Controllers.LobbyEnteringController)
local RangeController = require(script.Parent.Parent.Controllers.RangeController)
local ProfileController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.ProfileController)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local PadsCore = require(ReplicatedStorage.Shared.Core.PadsCore)
local RangeCore = require(ReplicatedStorage.Shared.Core.RangeCore)

local Cases = {}

local LOOK_SECONDS = 5

local function spawnFrame(): CFrame
	local at = Workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	return if at then at.CFrame * CFrame.new(0, 4, 0) else CFrame.new(0, 5, 0)
end

-- The places worth standing in, by the prompts that stand in the lobby (each room a player walks up to has one), the
-- spawn, the range and the pads: a new room with a prompt is a new case.
local function spots(): { { Name: string, At: CFrame } }
	local list = { { Name = "spawn", At = spawnFrame() }, { Name = "range", At = RangeCore.BOOTHS[1] } }
	local pads = PadsCore.GetPads()
	if pads[1] then table.insert(list, { Name = "pads", At = pads[1].CFrame * CFrame.new(0, 4, 22) }) end
	local taken: { [string]: true } = {}
	for _, item in Workspace:GetDescendants() do
		if not item:IsA("ProximityPrompt") or taken[item.Name] then continue end
		local holder = item.Parent
		local at = if holder and holder:IsA("Attachment")
			then holder.WorldPosition
			elseif holder and holder:IsA("BasePart") then holder.Position
			else nil
		if not at or at.Magnitude > 2000 then continue end
		taken[item.Name] = true
		table.insert(list, { Name = item.Name, At = CFrame.new(at + Vector3.new(0, 3, 6)) })
	end

	return list
end

local function tidy(): string?
	if LobbyEnteringController.IsOpen() then LobbyEnteringController.Close() end
	return nil
end

local function inRange(): string?
	tidy()
	if not RangeController.IsInside() then
		Kit.Stand(RangeCore.BOOTHS[1])
		task.wait(2.5)
	end
	local root = Kit.Root()
	if root and (root.Position - RangeCore.BOOTHS[1].Position).Magnitude > 3 then Kit.Stand(RangeCore.BOOTHS[1]) end
	return if RangeController.IsInside() then nil else "not in the range"
end

local function addParty(cases: { Types.TCase })
	local function onPad(): string?
		local pad = PadsCore.GetPads()[1]
		if not pad then return "no pad" end
		Kit.Stand(pad.CFrame * CFrame.new(0, 4, 0))
		return nil
	end
	local phases: { Types.TPhase } = {
		{
			Name = "step on",
			Seconds = 4,
			Run = function()
				onPad()
			end,
		},
		{
			Name = "next mission",
			Seconds = 2.5,
			Run = function()
				LobbyController.StepMission(1)
			end,
		},
		{
			Name = "create",
			Seconds = 4,
			Run = function()
				-- The step may have come to a mission not open yet.
				LobbyController.PickMission(MissionsCore.FirstFor(ProfileController.Level).Id)
				LobbyController.StartParty()
			end,
		},
	}
	-- A live server would send the player into a match.
	if RunService:IsStudio() then
		table.insert(phases, { Name = "launch", Seconds = 12, Run = LobbyController.StartNow })
	end
	table.insert(cases, {
		Name = "party/create",
		Times = 2,
		Before = function()
			tidy()
			Kit.Stand(spawnFrame())
			task.wait(2)
			return nil
		end,
		Phases = phases,
		After = function()
			LobbyController.Leave()
			task.wait(1)
			Kit.Stand(spawnFrame())
			task.wait(2)
		end,
	})
end

function Cases.Build(): { Types.TCase }
	local cases: { Types.TCase } = {}
	for _, spot in spots() do
		table.insert(cases, {
			Name = `place/{spot.Name}`,
			Before = function()
				tidy()
				Kit.Stand(spot.At)
				task.wait(2)
				return nil
			end,
			Phases = {
				{ Name = "look round", Seconds = LOOK_SECONDS, Each = Kit.Spin(1 / LOOK_SECONDS) },
				{
					Name = "walk",
					Seconds = 3,
					Run = function()
						Kit.Walk(true)
					end,
				},
			},
			After = function()
				Kit.Walk(false)
			end,
		})
	end
	local screensFrom = #cases + 1
	Common.Screens(cases, {
		Party = true,
		PadExit = true,
		-- Plates and confirms over a screen, the invites (no window of their own).
		unnamed = true,
	})
	for index = screensFrom, #cases do
		local before = cases[index].Before
		cases[index].Before = function()
			tidy()
			if RangeController.IsInside() then
				Kit.Stand(spawnFrame())
				task.wait(1.5)
			end
			return if before then before() else nil
		end
	end
	addParty(cases)
	table.insert(cases, {
		Name = "results/stage",
		Before = tidy,
		Phases = {
			{
				Name = "open",
				Seconds = 6,
				Run = function()
					task.spawn(Kit.Command, "results 4")
				end,
			},
			{ Name = "stand", Seconds = 4 },
			{ Name = "close", Seconds = 3, Run = LobbyEnteringController.Close },
		},
	})
	Common.Guns(cases, inRange, function(_: string, id: number)
		RangeController.Try(id)
		task.wait(1.5)
	end)
	Common.Abilities(cases, inRange, function()
		task.wait(RangeCore.ABILITY_QUICK_SECONDS)
	end)
	Common.Looks(cases, inRange)
	Common.Paint(cases)

	return cases
end

return Cases
