-- The debuffs on the bodies this client holds, as DebuffsService tells them (Enemies.Debuffed): each body's own
-- Highlight tinted for the debuffs on it, the first of DebuffsCore.TINTS that is (EnemiesController.SetTint, never a
-- new Highlight), until they run out on the enemy clock, a burning body carrying flames too (flareFx) and a chilled
-- one frost, its tint deeper the further it is chilled (freezeFx). A full shock's strike is drawn as arcs from the
-- body it went from to each it hit, a fire caught or passed on as flame leaping from the body it went from to each that
-- caught it, and a shatter as shards of ice flying from the body that shattered into each it hit (Enemies.DebuffBurst).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local flareFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.flareFx)
local freezeFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.freezeFx)
local lightningFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.lightningFx)
local EnemiesController = require(script.Parent.EnemiesController)
local DebuffsCore = require(ReplicatedStorage.GlobalShared.Core.DebuffsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local EnemyWorldRef = require(ReplicatedStorage.GlobalShared.ECS.References.EnemyWorldRef)
local TData = require(ReplicatedStorage.Types.TData)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local ServerNetworkEnemies = Network.Server.Enemies

-- Seconds between two looks for debuffs run out: a tint a tenth of a second late is not seen.
local CHECK_SECONDS = 0.1

local DebuffsController = {}

-- Each tinted body's debuffs, by name, and the enemy clock each runs out at; and the tint each was last given.
local active: { [number]: { [TData.TDebuff]: number } } = {}
local shownTint: { [number]: Color3? } = {}
-- Each chilled body's level as last told (DebuffsCore.ChillLevel, THROUGH frozen), and the fill its tint was given.
local chillLevels: { [number]: number } = {}
local shownFill: { [number]: number? } = {}
local nextCheckAt = 0

-- The tint `instanceId` shows now, the first of TINTS on it, and its debuff: nil for none.
local function tintOf(debuffs: { [TData.TDebuff]: number }, now: number): (Color3?, TData.TDebuff?)
	for _, tint in DebuffsCore.TINTS do
		local untilAt = debuffs[tint.Debuff]
		if untilAt and untilAt > now then return tint.Color, tint.Debuff end
	end

	return nil, nil
end

local function refresh(instanceId: number, now: number)
	-- Gone from this client: EnemiesController forgot its tint with it.
	if not EnemyWorldRef:Search(instanceId) then
		active[instanceId] = nil
		shownTint[instanceId] = nil
		shownFill[instanceId] = nil
		chillLevels[instanceId] = nil
		return
	end
	local debuffs = active[instanceId]
	local color, debuff = nil, nil
	if debuffs then
		color, debuff = tintOf(debuffs, now)
	end
	if not color then
		active[instanceId] = nil
		chillLevels[instanceId] = nil
	end
	local fill = DebuffsCore.TINT_TRANSPARENCY
	-- A chill deepens as it builds (DebuffsCore.ChillTint).
	local level = chillLevels[instanceId]
	if color and debuff == "Chill" and level then
		color, fill = DebuffsCore.ChillTint(level, color)
	end
	if shownTint[instanceId] == color and shownFill[instanceId] == fill then return end
	shownTint[instanceId] = color
	shownFill[instanceId] = if color then fill else nil
	EnemiesController.SetTint(instanceId, color, fill)
end

-- A body's chest, wherever it is drawn now; nil once this client no longer holds it.
local function chestOf(instanceId: number): lightningFx.TPointOf
	return function(): Vector3?
		local entity = EnemyWorldRef:Search(instanceId)
		if not entity then return nil end
		local cframe = EnemyWorld:get(entity, Components.CFrame)
		local aim = EnemyWorld:get(entity, Components.AimShape)
		if not cframe or not aim then return nil end
		return cframe.Position + Vector3.new(0, aim.x, 0)
	end
end

ServerNetworkEnemies.Debuffed.On(function(ids: { number }, debuffId: number, level: number, seconds: number)
	local debuff = DebuffsCore.NAMES[debuffId]
	if not debuff then return end
	local now = TimeCore.EnemyClock
	local isThrough = debuff == "Chill" and level >= DebuffsCore.THROUGH
	for _, instanceId in ids do
		local debuffs = active[instanceId]
		if not debuffs then
			debuffs = {}
			active[instanceId] = debuffs
		end
		-- Frozen through, the chill's time is the brittle's: what was built before it is spent.
		debuffs[debuff] = if isThrough then now + seconds else math.max(debuffs[debuff] or 0, now + seconds)
		if debuff == "Chill" then
			chillLevels[instanceId] = level
			freezeFx.Chilled(instanceId, DebuffsCore.LevelShare(level), now + seconds, isThrough, now)
		end
		refresh(instanceId, now)
		if debuff == "Burn" then flareFx.Burning(instanceId, now + seconds) end
	end
end)

ServerNetworkEnemies.DebuffBurst.On(function(debuffId: number, fromId: number, ids: { number })
	local debuff = DebuffsCore.NAMES[debuffId]
	-- A fire caught by a crowd pressed round a burning body comes several at once; one passed on comes alone.
	if debuff == "Burn" then
		flareFx.Leap(fromId, ids, #ids > 1)
		return
	end
	if debuff == "Chill" then
		freezeFx.Shards(fromId, ids)
		return
	end
	if debuff ~= "Shock" then return end
	local from = chestOf(fromId)
	for _, instanceId in ids do
		lightningFx.Chain({ from, chestOf(instanceId) }, 0, nil)
	end
end)

RunService.Heartbeat:Connect(frameLabel("DebuffsController", function()
	local now = TimeCore.EnemyClock
	if now < nextCheckAt and nextCheckAt - now <= CHECK_SECONDS then return end
	nextCheckAt = now + CHECK_SECONDS
	for instanceId in active do
		refresh(instanceId, now)
	end
	for instanceId in shownTint do
		if active[instanceId] then continue end
		shownTint[instanceId] = nil
		shownFill[instanceId] = nil
	end
end))

return Ignis.Register(DebuffsController)
