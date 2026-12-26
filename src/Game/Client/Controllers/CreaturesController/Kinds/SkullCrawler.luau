-- The Cave Scorpion as this client draws it: its crouch, the leap carried along the server's own arc (leapArc) between
-- two packets, its landing, being shot out of the air, and the grit of its zigzag. There can be hundreds of them, so
-- only a body in the middle of a leap costs anything a frame; its skids are looked for a few bodies at a time.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EnemiesController = require(script.Parent.Parent.Parent.EnemiesController)
local creatureFx = require(script.Parent.Parent.Parent.Parent.Utils.creatureFx)
local skullCrawlerFx = require(script.Parent.Parent.Parent.Parent.Utils.skullCrawlerFx)
local Types = require(script.Parent.Parent.Types)
local leapArc = require(ReplicatedStorage.Shared.Utils.leapArc)
local TData = require(ReplicatedStorage.Types.TData)

local FLAT = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis

local Tune = table.freeze({
	-- Its eyes off its Skull bone (the bbmodel's, over the bone's pivot): to each side, up, ahead.
	EYE_SIDE = 0.48,
	EYE_UP = -0.09,
	EYE_AHEAD = 1.47,
	-- How far the server may have it from its arc before the leap is over for this client too: thrown or carried off it.
	-- Its packets run a few studs behind.
	LOST = 11,
	-- Its middle over its feet in the air, for a burst (standing it is lower).
	MIDDLE = 2.2,
	-- The skids: bodies looked at a frame, how near they must be, the least turn between two looks (radians), the least
	-- way made between them (studs), and the least time between two skids of all of them.
	LOOKS = 4,
	SKID_NEAR = 48,
	SKID_TURN = 0.13,
	SKID_WAY = 0.8,
	LOOK_EVERY = 0.1,
	SKID_EVERY = 0.045,
	-- Dust shaken out of its crouch, seconds into it.
	CROUCH_AT = table.freeze({ 0.12, 0.26, 0.38 }),
})

type TLeap = {
	Attack: TData.TEnemyAttack,
	StartAt: number,
	LeaveAt: number,
	LandAt: number,
	To: Vector3,
	-- Where it left from, set as it leaves, and how high its arc goes.
	From: Vector3?,
	Height: number,
	Way: Vector3,
	At: Vector3,
	Eyes: skullCrawlerFx.TEyes?,
	Crouched: number,
	IsLost: boolean,
}
-- What a body's last look found, for its next.
type TGait = { At: Vector3, Way: Vector3, Turn: number, LookedAt: number }

local SkullCrawler: Types.TCreatureKind = {}

local pounces: { [number]: TData.TEnemyAttack } = {}
local leaps: { [number]: TLeap } = {}
local gaits: { [number]: TGait } = {}
-- Every body of its, in a list to be gone round, and where each is in it.
local ids: { number } = {}
local slots: { [number]: number } = {}
local cursor = 0
local clock = 0
local skidAt = 0

local function pounceOf(enemyData: TData.TEnemy): TData.TEnemyAttack?
	for _, attack in enemyData.Attacks do
		if attack.Kind == "Pounce" then return attack end
	end
	return nil
end

function SkullCrawler.Added(id: number, enemyData: TData.TEnemy)
	local attack = pounceOf(enemyData)
	if attack then pounces[id] = attack end
	table.insert(ids, id)
	slots[id] = #ids
end

local function endLeap(id: number)
	local leap = leaps[id]
	if not leap then return end
	leaps[id] = nil
	if leap.Eyes then skullCrawlerFx.FreeEyes(leap.Eyes) end
end

function SkullCrawler.Removed(id: number, _: Vector3?, isKilled: boolean)
	local leap = leaps[id]
	-- Shot between leaving the floor and landing on it: the answer to it, so it is worth the most.
	if leap and isKilled and leap.From and not leap.IsLost then
		skullCrawlerFx.ShotDown(leap.At + UP * Tune.MIDDLE, -leap.Way)
	end
	endLeap(id)
	pounces[id] = nil
	gaits[id] = nil

	local slot = slots[id]
	if not slot then return end
	local last = ids[#ids]
	ids[slot] = last
	slots[last] = slot
	ids[#ids] = nil
	slots[id] = nil
end

function SkullCrawler.Shown(id: number, warning: Types.TWarning)
	local attack = pounces[id]
	local at = EnemiesController.GetPosition(id)
	if not attack or not at then return end
	endLeap(id)
	local flat = (warning.Center - at) * FLAT
	local way = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis
	leaps[id] = {
		Attack = attack,
		StartAt = clock,
		LeaveAt = clock + warning.Seconds * (attack.LeaveShare or 0),
		LandAt = clock + warning.Seconds,
		To = warning.Center,
		From = nil,
		Height = leapArc.Height(attack, flat.Magnitude),
		Way = way,
		At = at,
		Eyes = if creatureFx.IsNear(at, 70) then skullCrawlerFx.TakeEyes() else nil,
		Crouched = 0,
		IsLost = false,
	}
end

function SkullCrawler.Hurt(id: number, at: Vector3, from: Vector3?): boolean
	local leap = leaps[id]
	if leap and leap.From then
		local away = if from then (at - from) * FLAT else -leap.Way
		skullCrawlerFx.HitInAir(at, if away.Magnitude > 1e-3 then away.Unit else -leap.Way)
	end
	-- The usual burst and jolt besides.
	return false
end

-- Its feet `share` of the way through its leap.
local function onArc(leap: TLeap, share: number): Vector3
	local from = leap.From or leap.At
	return from:Lerp(leap.To, share) + UP * leapArc.Lift(leap.Height, share)
end

local function leave(id: number, leap: TLeap)
	local cframe = EnemiesController.GetCFrame(id)
	local from = if cframe then cframe.Position else EnemiesController.GetPosition(id)
	if not from then return end
	leap.From = from
	leap.At = from
	skullCrawlerFx.Leap(from, leap.Way)
	if leap.Eyes then skullCrawlerFx.Streak(leap.Eyes, true) end
	-- Between packets a leap of half a second is five steps: drawn on its arc instead, until it lands or is taken off it.
	local facing = CFrame.Angles(0, math.atan2(leap.Way.X, leap.Way.Z), 0)
	EnemiesController.Drive(id, function(): CFrame?
		if leaps[id] ~= leap or leap.IsLost or clock >= leap.LandAt then return nil end
		return facing + leap.At
	end)
end

local function stepLeap(id: number, leap: TLeap)
	local crouches = Tune.CROUCH_AT
	local since = clock - leap.StartAt
	while leap.Crouched < #crouches and since >= crouches[leap.Crouched + 1] and not leap.From do
		leap.Crouched += 1
		if creatureFx.IsNear(leap.At, 45) then skullCrawlerFx.Crouch(leap.At, leap.Way) end
	end
	if clock >= leap.LeaveAt and not leap.From then leave(id, leap) end

	local isUp = leap.From ~= nil
	if isUp and not leap.IsLost then
		local share = math.clamp((clock - leap.LeaveAt) / math.max(leap.LandAt - leap.LeaveAt, 1e-3), 0, 1)
		leap.At = onArc(leap, share)
		local told = EnemiesController.GetPosition(id)
		if told and ((told - leap.At) * FLAT).Magnitude > Tune.LOST then leap.IsLost = true end
	end

	local eyes = leap.Eyes
	if eyes then
		local bone = EnemiesController.BoneOf(id, "Skull")
		if bone then
			local middle = bone.Position + bone.ZVector * Tune.EYE_AHEAD + bone.YVector * Tune.EYE_UP
			local side = bone.XVector * Tune.EYE_SIDE
			local fill = math.clamp((clock - leap.StartAt) / math.max(leap.LeaveAt - leap.StartAt, 1e-3), 0, 1)
			skullCrawlerFx.PlaceEyes(eyes, middle + side, middle - side, fill * fill)
		end
	end

	if clock < leap.LandAt and not leap.IsLost then return end
	if leap.From and not leap.IsLost then
		EnemiesController.Say(id, "Land", leap.To)
		if creatureFx.IsNear(leap.To, 80) then skullCrawlerFx.Land(leap.To, leap.Way) end
	end
	endLeap(id)
end

-- A look at one body: whether its zigzag has just turned over, its points thrown out to the side it was going.
local function lookAt(id: number)
	if leaps[id] then return end
	local cframe = EnemiesController.GetCFrame(id)
	if not cframe or not creatureFx.IsNear(cframe.Position, Tune.SKID_NEAR) then
		gaits[id] = nil
		return
	end
	local at = cframe.Position
	local gait = gaits[id]
	if not gait then
		gaits[id] = { At = at, Way = Vector3.zero, Turn = 0, LookedAt = clock }
		return
	end
	if clock - gait.LookedAt < Tune.LOOK_EVERY then return end

	local moved = (at - gait.At) * FLAT
	local before = gait.Way
	gait.At = at
	gait.LookedAt = clock
	if moved.Magnitude < Tune.SKID_WAY then
		gait.Way = Vector3.zero
		gait.Turn = 0
		return
	end
	local way = moved.Unit
	gait.Way = way
	if before == Vector3.zero then return end
	local turn = math.asin(math.clamp(before:Cross(way).Y, -1, 1))
	local last = gait.Turn
	if math.abs(turn) < Tune.SKID_TURN then return end
	gait.Turn = turn
	if last * turn >= 0 or clock < skidAt then return end
	skidAt = clock + Tune.SKID_EVERY
	-- Turning left, its points push out to the right of where it was going.
	local out = before:Cross(UP) * (if turn > 0 then 1 else -1)
	skullCrawlerFx.Skid(at + out * 1.2, (out + before * 0.6).Unit)
end

function SkullCrawler.Step(dt: number)
	clock += dt
	for id, leap in leaps do
		stepLeap(id, leap)
	end

	local count = #ids
	for _ = 1, math.min(Tune.LOOKS, count) do
		cursor = cursor % count + 1
		lookAt(ids[cursor])
	end
	skullCrawlerFx.Step(dt)
end

return SkullCrawler
