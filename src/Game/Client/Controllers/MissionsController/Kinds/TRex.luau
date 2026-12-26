-- Defeat the T-Rex (MissionsService/Kinds/TRex) on this client: an ambush as the HUD shows it. His body, his attack and his
-- armor's looks are BossController's; here is the piece's bar on the mission's plate, the mark that says where he is
-- (EdgeMarkController), and the crack paid out over him.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage.Packages.Signal)
local PieceEvents = require(script.Parent.Parent.PieceEvents)
local CoinsController = require(script.Parent.Parent.Parent.CoinsController)
local EdgeMarkController = require(script.Parent.Parent.Parent.EdgeMarkController)
local EnemiesController = require(script.Parent.Parent.Parent.EnemiesController)
local DamageNumbersController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.DamageNumbersController)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local LocalPlayer = Players.LocalPlayer
local REX = DataCore.Enemies.ById[EEnemiesIds.CrystalTRex]

local Tune = table.freeze({
	MARK_KEY = "TRexAmbush",
	ACCENT = Color3.fromRGB(74, 235, 120),
	-- His mark's height over his feet (his back), and the studs off the camera's focus it shows from: up close he is
	-- hard to miss.
	MARK_UP = Vector3.new(0, 17, 0),
	MARK_FROM = 45,
	MARK_HIT_SECONDS = 0.5,
	-- Where his Gold comes out of him, and the view's answer to a crack.
	CHEST_UP = Vector3.new(0, 9, 0),
	PUNCH = 3,
	PUNCH_SECONDS = 0.5,
})

-- The bar's word (MissionPanel): what to do about him, or how it went.
local EStand = table.freeze({ Out = 0, Cracked = 1, Gone = 2 })

local TRex = {}

TRex.Name = "TRex"
TRex.EStand = EStand
-- One bar: what is left of the piece he is out with (its number in BossesCore.ARMOR).
TRex.Bar = {
	IsUp = false,
	Places = { { State = 0, Health = 1 } },
	Piece = 1,
	Stand = EStand.Out,
}
-- (), as he comes; and as he goes under, cracked or not (true), or is taken away (false).
TRex.OnStarted = Signal.new()
TRex.OnEnded = Signal.new()

local bar = TRex.Bar
-- What the server last said of a piece, taken on the next frame: it may come in before which mission the run has.
local saidPiece, saidHealth = 0, 0
-- His body's instance id, 0 until this client has been shown it, and where it last was.
local bodyId = 0
local lastAt: Vector3? = nil
local markHitAt = -math.huge

local function findBody(): number
	for instanceId, data in EnemiesController.Bosses do
		if data.Id == EEnemiesIds.CrystalTRex then return instanceId end
	end
	return 0
end

local function whereIs(): Vector3?
	if bodyId == 0 or not EnemiesController.Bosses[bodyId] then bodyId = findBody() end
	local feet = if bodyId ~= 0 then EnemiesController.GetPosition(bodyId) else nil
	if feet then lastAt = feet end
	return lastAt
end

local function start(piece: number, health: number)
	bar.IsUp = true
	bar.Piece = piece
	bar.Stand = EStand.Out
	bar.Places[1].Health = health
	bodyId, lastAt = 0, nil
	EdgeMarkController.Add(Tune.MARK_KEY, {
		Picture = if REX and REX.Boss then REX.Boss.Icon else EIcons.CrystalTRex,
		Accent = Tune.ACCENT,
		ShowFrom = Tune.MARK_FROM,
		Height = Tune.MARK_UP.Y,
		Where = function(): Vector3?
			local at = whereIs()
			return if at then at + Tune.MARK_UP else nil
		end,
	})
	TRex.OnStarted:Fire()
end

local function finish(stand: number, outcome: "Done" | "Lost")
	bar.Stand = stand
	bar.IsUp = false
	EdgeMarkController.End(Tune.MARK_KEY, outcome)
	TRex.OnEnded:Fire(true)
end

local function take(piece: number, health: number)
	if health < 0 then
		if bar.IsUp then finish(EStand.Gone, "Lost") end
		return
	end
	if not bar.IsUp then
		start(piece, health)
		return
	end
	local place = bar.Places[1]
	local now = os.clock()
	if health < place.Health and now - markHitAt >= Tune.MARK_HIT_SECONDS then
		markHitAt = now
		EdgeMarkController.Hit(Tune.MARK_KEY)
	end
	place.Health = health
end

PieceEvents.OnHealth:Connect(function(piece: number, health: number)
	saidPiece, saidHealth = piece, health
end)

PieceEvents.OnBroken:Connect(
	function(piece: number, at: Vector3, takers: { Player }, golds: { number }, _: boolean, speed: number)
		if speed > 0 then return end
		saidPiece = 0
		-- One who came in on the blow that cracked it has its plate opened by it.
		if not bar.IsUp then start(piece, 0) end
		bar.Places[1].Health = 0
		finish(EStand.Cracked, "Done")

		local chest = (whereIs() or at) + Tune.CHEST_UP
		fovPunch.Punch(Tune.PUNCH, Tune.PUNCH_SECONDS)
		for index, taker in takers do
			local gold = golds[index] or 0
			if gold <= 0 then continue end
			CoinsController.Throw(chest, gold, false, "Fountain", taker)
			if taker == LocalPlayer then DamageNumbersController.ShowGold(chest, gold) end
		end
	end
)

-- Once a frame from MissionsController's step (PreRender).
function TRex.Step()
	if saidPiece == 0 or PieceEvents.Mission ~= TRex.Name then return end
	local piece = saidPiece
	saidPiece = 0
	take(piece, saidHealth)
end

function TRex.Clear()
	saidPiece = 0
	if not bar.IsUp then return end
	bar.IsUp = false
	EdgeMarkController.End(Tune.MARK_KEY, "Gone")
	TRex.OnEnded:Fire(false)
end

return TRex
