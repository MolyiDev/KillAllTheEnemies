-- GOOBER's loaners as this client knows them (LoanerCore, PlanLoaner.md): which weapon is coming to this player and on
-- what wave, and every player's on now. It alone hears the server's word and tells what a loan makes of its weapon
-- (lentGuns); loanerShow draws the capsule and what is round the body, HudController/Loaner the rest.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local MatchController = require(script.Parent.MatchController)
local loanerShow = require(script.Parent.Parent.Utils.loanerShow)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local wornEquipment = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wornEquipment)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local lentGuns = require(ReplicatedStorage.GlobalShared.Utils.lentGuns)
local LoanerCore = require(ReplicatedStorage.Shared.Core.LoanerCore)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local LocalPlayer = Players.LocalPlayer
local ServerNetworkLoaners = NetworkMeta.Server.Loaners
local GUNS = DataCore.Weapons.ById
-- What GOOBER says of a loan (HudController/Loaner), by its voices' names.
local VOICES = table.freeze({ "LoanerTry", "LoanerDelivery", "LoanerBigOne", "LoanerOut", "LoanerAllItHad" })

-- Times are TimeCore.GameClock's. `At` is the floor the capsule lands on; `StartedAt` and `EndsAt` come with the charge
-- running, `EndedAt` and `Why` (LoanerCore.EEnds) as it is over.
export type TLoan = {
	Gun: TData.TGun,
	At: Vector3,
	LandAt: number,
	HeldAt: number,
	StartedAt: number?,
	EndsAt: number?,
	EndedAt: number?,
	Why: number?,
}
export type TChange = "Next" | "Dropped" | "Started" | "Ended"

local LoanerController = {}

-- What GOOBER has for this player next (nil: none), and the wave it comes on.
LoanerController.Next = { Gun = nil :: TData.TGun?, Wave = 0 }
-- Every player's loan, kept once it is over until their next: what is drawn of its end reads it.
LoanerController.Loans = {} :: { [Player]: TLoan }
-- (player, TChange), after the state has changed.
LoanerController.OnChanged = Signal.new()

-- How much of `player`'s charge is left, 1 to 0: whole until it begins to run.
function LoanerController.Charge(player: Player): number
	local loan = LoanerController.Loans[player]
	if not loan or loan.EndedAt then return 0 end
	if not loan.StartedAt or not loan.EndsAt then return 1 end
	return math.clamp((loan.EndsAt - TimeCore.GameClock) / (loan.EndsAt - loan.StartedAt), 0, 1)
end

-- Whether `player` has theirs in hand now.
function LoanerController.IsHeld(player: Player): boolean
	local loan = LoanerController.Loans[player]
	return loan ~= nil and loan.EndedAt == nil and TimeCore.GameClock >= loan.HeldAt
end

ServerNetworkLoaners.Next.On(function(gunId: number, wave: number)
	LoanerController.Next = { Gun = GUNS[gunId], Wave = wave }
	LoanerController.OnChanged:Fire(LocalPlayer, "Next")
end)

ServerNetworkLoaners.Dropped.On(function(player: Player, gunId: number, at: Vector3, seconds: number, added: { number })
	local gun = GUNS[gunId]
	if not gun or not player then return end

	local passives: { [TData.TPassive]: number } = {}
	for index, name in LoanerCore.BOOSTED do
		local thousandths = added[index] or 0
		if thousandths ~= 0 then passives[name :: any] = thousandths / 1000 end
	end
	-- The damage is the server's alone.
	lentGuns.Set(player, gunId, { Damage = 1, Passives = passives })
	wornEquipment.Reshape(player)

	local landAt = TimeCore.GameClock + seconds
	LoanerController.Loans[player] = {
		Gun = gun,
		At = at,
		LandAt = landAt,
		HeldAt = landAt + LoanerCore.OPEN_SECONDS + LoanerCore.FLY_SECONDS,
	}
	LoanerController.OnChanged:Fire(player, "Dropped")
end)

ServerNetworkLoaners.Started.On(function(player: Player, seconds: number)
	local loan = LoanerController.Loans[player]
	if not loan or loan.EndedAt then return end
	loan.StartedAt = TimeCore.GameClock
	loan.EndsAt = TimeCore.GameClock + seconds
	LoanerController.OnChanged:Fire(player, "Started")
end)

ServerNetworkLoaners.Ended.On(function(player: Player, why: number)
	local loan = LoanerController.Loans[player]
	if not loan or loan.EndedAt then return end
	loan.EndedAt = TimeCore.GameClock
	loan.Why = why
	lentGuns.Clear(player)
	wornEquipment.Reshape(player)
	LoanerController.OnChanged:Fire(player, "Ended")
end)

-- The wave its sounds were last asked for on.
local heardRound = -1

-- Its sounds, fetched or what the client has let go of since.
local function fetchSounds()
	local cues = ReplicatedStorage.Sounds.Events:FindFirstChild("Loaner")
	local sounds: { Instance } = if cues then { cues } else {}
	for _, name in VOICES do
		local voice = SoundsCore.FindNamed("Voices.Goober", name)
		if voice then table.insert(sounds, voice) end
	end
	warmAssets.Set("Loaner", {}, {}, {}, nil, sounds)
	-- Ahead of all else that waits: nothing the first time, when the list is only being read.
	warmAssets.Next("Set Loaner")
end

-- They are asked for the wave before one comes and again on its own: never at the join, and none a phone has let go of by then.
local function hearAhead()
	local coming, round = LoanerController.Next, MatchController.Round
	if not coming.Gun or round == heardRound or round < coming.Wave - 1 or round > coming.Wave then return end
	heardRound = round
	fetchSounds()
end

LoanerController.OnPlayerDisconnected = function(player: Player)
	LoanerController.Loans[player] = nil
	lentGuns.Clear(player)
	loanerShow.Leave(player)
end :: TPlayerEvents.OnPlayerDisconnected

LoanerController.OnStart = function()
	-- The show reads the rest (its charge, its end) off the loan itself, frame by frame.
	LoanerController.OnChanged:Connect(function(player: Player, change: string)
		if change == "Next" then
			loanerShow.Ready(LoanerController.Next.Gun)
		elseif change == "Dropped" then
			loanerShow.Drop(player, LoanerController.Loans[player])
		end
	end)
	MatchController.OnChanged:Connect(hearAhead)
	RunService.PreRender:Connect(frameLabel("LoanerController", function()
		loanerShow.Step(TimeCore.GameClock, TimeCore.TimeScale)
	end))
end

return Ignis.Register(LoanerController)
