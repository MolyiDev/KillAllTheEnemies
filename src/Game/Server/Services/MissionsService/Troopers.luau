-- Bravo's four once freed (Kinds/Bravo): each goes with the squad for the rest of the run and shoots (Utils/gunners has
-- how: monsters pay them no mind, they cannot be hurt, and each deals SHARE of what the squad does; the user's,
-- 2026-12-24). A leaf: Kinds/Bravo owns who is free and steps it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local gunners = require(ServerScriptService.Server.Utils.gunners)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local breakerTune = require(ReplicatedStorage.Shared.Utils.breakerTune)

local ServerNetworkMissions = NetworkMeta.Server.Missions

-- Each one's own way round the player they follow (radians).
local WAYS = table.freeze({ math.rad(35), math.rad(145), math.rad(215), math.rad(325) })
-- Of what the squad deals, each trooper's part.
local SHARE = 0.1
-- Their steps and looks are taken this often.
local TICK = 0.1

local Troopers = {}

local troopers: { gunners.TGunner } = {}
local tickAccumulator = 0
local sentWho: { number } = {}
local sentAt: { vector } = {}
local sentYaw: { number } = {}

function Troopers.Count(): number
	return #troopers
end

-- Whether Rescue Bravo's four are all out and with the squad.
function Troopers.IsWhole(): boolean
	return #troopers == #TutorialCore.BRAVO
end

-- Trooper `index` is out, standing at `at` facing `yaw`, and goes with the squad from the game clock `freeAt`.
function Troopers.Add(index: number, at: vector, yaw: number, freeAt: number)
	for _, one in troopers do
		if one.Index == index then return end
	end
	local one = gunners.New(index, gunners.BRAVO[index], SHARE, WAYS[index], breakerTune.WALK_SPEED)
	one.At, one.Yaw, one.FreeAt, one.ShootAt = at, yaw, freeAt, freeAt
	table.insert(troopers, one)
end

local function trooperOf(index: number): gunners.TGunner?
	for _, one in troopers do
		if one.Index == index then return one end
	end
	return nil
end

-- Trooper `index` goes to `at` and fights from there, off the squad, looking along `yaw` with nothing to shoot, until
-- they are stood somewhere else (Stand).
function Troopers.Post(index: number, at: vector, yaw: number)
	local one = trooperOf(index)
	if not one then return end
	one.Post, one.PostYaw = at, yaw
end

-- Trooper `index` is at `at` (nil: where they are) looking along `yaw`, their gun down, and goes with the squad from
-- the game clock `freeAt`: a scene has them (bravoHome).
function Troopers.Stand(index: number, at: vector?, yaw: number, freeAt: number)
	local one = trooperOf(index)
	if not one then return end
	one.Post, one.Target = nil, nil
	one.At, one.Yaw, one.FreeAt = at or one.At, yaw, freeAt
	one.IsWalking = false
end

function Troopers.Clear()
	table.clear(troopers)
	tickAccumulator = 0
end

-- What each trooper deals a second.
function Troopers.Rate(): number
	return gunners.Rate(SHARE)
end

local function onVolley(one: gunners.TGunner, instanceId: number)
	ServerNetworkMissions.BravoShots.FireAll(one.Index, instanceId, one.Gun.Rounds)
end

-- Sends where they stand to everybody.
local function send()
	table.clear(sentWho)
	table.clear(sentAt)
	table.clear(sentYaw)
	for i, one in troopers do
		sentWho[i] = one.Index
		sentAt[i] = one.At
		sentYaw[i] = gunners.PackYaw(one.Yaw)
	end
	ServerNetworkMissions.BravoMoves.FireAll(sentWho, sentAt :: any, sentYaw)
end

-- Once a frame, with the match's game clock; `isHeld`: a rest or a boss's arrival, when they walk and hold their fire.
function Troopers.Step(now: number, dt: number, isHeld: boolean)
	if #troopers == 0 then return end
	tickAccumulator += dt
	if tickAccumulator < TICK then return end
	local step = tickAccumulator
	tickAccumulator = 0

	gunners.Step(troopers, now, step, isHeld, onVolley)
	send()
end

gunners.HearKills()

return Troopers
