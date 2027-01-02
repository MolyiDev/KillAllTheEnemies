-- The Crystal Giant's own moves (a kind of BossController's Giant): his dive and the light that goes round, the crystal he throws, and
-- the Drink that floods his pool's edge. Utils/coreGiantShow draws him.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EnemiesController = require(script.Parent.Parent.EnemiesController)
local coreGiantCrack = require(script.Parent.Parent.Parent.Utils.coreGiantCrack)
local coreGiantFx = require(script.Parent.Parent.Parent.Utils.coreGiantFx)
local coreGiantShow = require(script.Parent.Parent.Parent.Utils.coreGiantShow)
local coreGiantSpear = require(script.Parent.Parent.Parent.Utils.coreGiantSpear)
local giantSounds = require(script.Parent.Parent.Parent.Utils.giantSounds)
local GiantCore = require(ReplicatedStorage.Shared.Core.GiantCore)
local setAimPieces = require(ReplicatedStorage.Shared.Utils.setAimPieces)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local EnemyWorldRef = require(ReplicatedStorage.GlobalShared.ECS.References.EnemyWorldRef)
local EBossMoves = require(ReplicatedStorage.Types.Enums.EBossMoves)
local GiantTypes = require(script.Parent.GiantTypes)
local Types = require(script.Parent.Types)

type TGiant = GiantTypes.TGiant
type TBoss = Types.TBoss
type TApi = Types.TApi

local CRYSTAL = GiantCore.Crystal

local Tune = table.freeze({
	-- Nothing of him is over the lava this long before Under ends.
	HIDES_BEFORE = 0.05,
	-- Lava this near where his crystal was aimed is the crystal's.
	SPEAR_NEAR = 3,
	-- A pool already over its edge, as who comes late finds it, is laid in this long.
	LIES_IN = 0.3,
	-- The platforms' tops stand up to 1.2 over his floor (field's course.py): his pool lies over them.
	OVER_PLATFORMS = 1.2,
})

-- The number of the lava round his crystal, which breaks as it cools; whether his pool is over its edge.
local spearLava: number? = nil
local hasFlood = false

local GiantCrystal = {
	Name = "Crystal",
	Rise = CRYSTAL.Rise.Length,
	Death = CRYSTAL.Death.Length,
	Looks = table.freeze({ Body = { "Bone" }, Arms = { "Bone" }, Heart = { "Heart" }, Eyes = { "Eyes" } }),
	Glass = table.freeze({}),
	Loop = "Drink",
	Play = coreGiantShow.Play,
	Stand = coreGiantShow.Stand,
	Step = coreGiantShow.Step,
	Warm = coreGiantFx.Warm,
}

function GiantCrystal.Host(host: coreGiantShow.THost, pool: any)
	spearLava = nil
	hasFlood = false
	coreGiantShow.Be(nil)
	coreGiantShow.SetHost(host, pool)
end

function GiantCrystal.Clear()
	coreGiantShow.Clear()
end

-- His crystal in the air, or in his hand still.
function GiantCrystal.Where(giant: TGiant, name: string): (Vector3 | false)?
	if name ~= "Spear" then return nil end
	local stone = giant.Bones.Stone
	return coreGiantSpear.Flying() or if stone then stone.TransformedWorldCFrame.Position else false
end

-- What the guns here hit of him, as the server has it (Kinds/Crystal): low while he drinks.
local function setPieces(boss: TBoss, isDrinking: boolean)
	local entity = EnemyWorldRef:Search(boss.InstanceId)
	if entity then setAimPieces(entity, if isDrinking then CRYSTAL.Drink.Pieces else nil) end
end

function GiantCrystal.Attack(
	api: TApi,
	boss: TBoss,
	giant: TGiant,
	clip: string,
	from: Vector3,
	to: Vector3,
	yaw: number,
	tempo: number,
	order: any
)
	local id = boss.InstanceId
	setPieces(boss, clip == "Drink")
	if string.sub(clip, 1, 4) == "Slam" then
		local along = to - from
		local off = math.atan2(along.X, along.Z) - yaw
		order.Aim = math.deg(math.atan2(math.sin(off), math.cos(off)))
	elseif string.sub(clip, 1, 5) == "Spear" then
		order.Target = to
		order.Landed = function(at: Vector3)
			giantSounds.At("SpearLands", at, 0)
		end
	elseif clip == "DrinkIn" then
		hasFlood = true
	elseif clip == "Under" then
		local now = TimeCore.EnemyClock
		api.Schedule(boss, now + CRYSTAL.Dive.Gone * tempo, function()
			boss.IsBuried = true
			EnemiesController.SetBuried(id, true)
		end)
		api.Schedule(boss, now + (CRYSTAL.Dive.UnderLength - Tune.HIDES_BEFORE) * tempo, function()
			giant.IsHidden = true
			EnemiesController.Hide(id, true)
		end)
	end
end

function GiantCrystal.Move(
	api: TApi,
	boss: TBoss,
	giant: TGiant,
	move: number,
	attack: number,
	from: Vector3,
	to: Vector3,
	value: number,
	tempo: number
)
	if move == EBossMoves.BreakOff then
		setPieces(boss, false)
	elseif move == EBossMoves.GiantUnder then
		boss.IsBuried = true
		-- Who came late never saw him go.
		if #boss.Timeline == 0 then
			giant.IsHidden = true
			EnemiesController.Hide(boss.InstanceId, true)
			EnemiesController.SetBuried(boss.InstanceId, true)
		end
		local ahead = (to - from) * Vector3.new(1, 0, 1)
		if ahead.Magnitude > 0.01 then coreGiantShow.Circle(ahead.Unit, value, tempo > 0) end
		giantSounds.At("CirclesUnder", from, value)
	elseif move == EBossMoves.GiantThrow then
		giant.Order.Target = to
	elseif move == EBossMoves.GiantWell then
		api.Schedule(boss, TimeCore.EnemyClock + value, function()
			coreGiantShow.Burst({ { At = to, Radius = tempo } })
			giantSounds.At("Well", to, 0)
		end)
	elseif move == EBossMoves.PoolRises then
		-- His own Drink floods it on every client that saw it begin.
		if hasFlood then
			if attack > 0 then coreGiantCrack.FloodTo(attack, Tune.OVER_PLATFORMS) end
			return
		end
		hasFlood = true
		local edge = giant.Root
		-- `tempo`: how far out it is by now.
		local isRising = value > 0
		-- Who came late never saw him begin: he drinks still.
		if isRising then setPieces(boss, true) end
		local farthest = if attack > 0 then attack else CRYSTAL.Drink.To
		coreGiantCrack.Flood(
			edge,
			edge.Y - giant.Pool.At.Y,
			if isRising then tempo else giant.Pool.Radius,
			if isRising then farthest else tempo,
			if isRising then (farthest - tempo) / value else Tune.LIES_IN,
			CRYSTAL.Drink.Stays,
			coreGiantFx.EdgeCreeps
		)
		if attack > 0 then coreGiantCrack.FloodTo(if isRising then farthest else tempo, Tune.OVER_PLATFORMS) end
	elseif move == EBossMoves.PoolFalls then
		hasFlood = false
		coreGiantCrack.Drain(value)
	end
end

function GiantCrystal.OnWell(giant: TGiant, number: number, at: Vector3?)
	if at then
		giantSounds.At("Well", at, 0)
		local crystal = giant.Order.Target
		if crystal and (crystal - at).Magnitude < Tune.SPEAR_NEAR then spearLava = number end
	elseif spearLava == number then
		spearLava = nil
		coreGiantShow.BreakSpear()
	end
end

return GiantCrystal
