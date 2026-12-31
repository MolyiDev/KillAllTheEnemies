-- The special melee weapons (TGun.Spell "Special") on the lobby's range: each one's rule (Core/MeleeRules) run on the
-- dummies as the match's WeaponService/Spells/Special runs it on the monsters. A dummy is held to its stand, so a shove or a
-- hop moves none. RangeService owns the dummies and pays the blows out: it hands this what it needs (THost).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local MeleeCore = require(ReplicatedStorage.GlobalShared.Core.MeleeCore)
local MeleeRules = require(ReplicatedStorage.GlobalShared.Core.MeleeRules)
local MeleeField = require(ReplicatedStorage.GlobalShared.Core.MeleeRules.MeleeField)
local strikeStand = require(ServerScriptService.GlobalServer.Utils.strikeStand)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TData = require(ReplicatedStorage.Types.TData)

local ServerNetworkMelee = NetworkMeta.Server.SpecialMelee

-- As the match's.
local LIVE_SECONDS = 6
local WAIT_EARLY = 0.15

export type THost = {
	-- Each standing dummy's feet by its index, gathered anew.
	Gather: (now: number) -> { [number]: Vector3 },
	-- (its chest over its feet, its height, its half width), its health now and whole.
	Aim: (index: number) -> vector,
	Health: (index: number) -> (number, number),
	-- Every one of `damage` (by index) paid out as `instanceId`'s blow.
	Pay: (instanceId: number, now: number, isCrit: boolean, gun: TData.TGun, damage: { [number]: number }) -> (),
}

type THolder = {
	Caster: jecs.Entity<any>,
	InstanceId: number,
	Gun: TData.TGun,
	Rule: MeleeRules.TRule,
	State: any,
	Way: Vector3,
	CastAt: number,
	-- The last number its rule told its holder.
	Told: number,
}

local rangeSpecials = {}

local host: THost = nil :: any
local holders: { [jecs.Entity<any>]: THolder } = {}
local current: THolder = nil :: any
local standing: { [number]: Vector3 } = {}
local critRandom = Random.new()
local seen: { MeleeField.TSeen } = {}
local blows: { [number]: number } = {}

local function look(index: number): MeleeField.TSeen?
	local feet = standing[index]
	if not feet then return nil end
	local health, whole = host.Health(index)
	if health <= 0 then return nil end
	local aim = host.Aim(index)
	return {
		Id = index,
		Feet = feet,
		Chest = feet + Vector3.new(0, aim.x, 0),
		Radius = aim.z,
		Health = health,
		MaxHealth = whole,
		IsBoss = false,
	}
end

-- Named first: its own functions read it.
local field: MeleeField.TField = nil :: any
field = {
	Now = 0,
	Dt = 0,
	Feet = Vector3.zero,
	Way = -Vector3.zAxis,
	Speed = 0,
	Near = function(at: Vector3, radius: number): { MeleeField.TSeen }
		table.clear(seen)
		for index, feet in standing do
			if math.abs(feet.Y - field.Feet.Y) > MeleeCore.Tune.HEIGHT then continue end
			local own = look(index)
			if not own then continue end
			local dx, dz = feet.X - at.X, feet.Z - at.Z
			local far = radius + own.Radius
			if dx * dx + dz * dz <= far * far then seen[#seen + 1] = own end
		end
		return seen
	end,
	Find = look,
	Deal = function(ids: { any }, damage: number, died: { MeleeField.TSeen }?)
		table.clear(blows)
		local isCrit = critRandom:NextNumber() < GunsCore.CritChance(current.Gun)
		local before = {}
		for _, id in ids do
			local own = look(id)
			if not own then continue end
			if not blows[id] then before[#before + 1] = own end
			blows[id] = (blows[id] or 0) + damage * (if isCrit then GunsCore.CritMultiplier(current.Gun) else 1)
		end
		if #before == 0 or damage <= 0 then return end
		host.Pay(current.InstanceId, field.Now, isCrit, current.Gun, blows)
		for _, own in before do
			if host.Health(own.Id) > 0 then continue end
			standing[own.Id] = nil
			if died then died[#died + 1] = own end
		end
	end,
	Push = function() end,
	Hop = function() end,
	Tell = function(code: number, value: number, spot: Vector3?)
		current.Told = value
		ServerNetworkMelee.Told.FireAll(current.InstanceId, code, value, spot)
	end,
}

local function stand(holder: THolder, now: number, dt: number): boolean
	if not World:contains(holder.Caster) then return false end
	local root = World:get(holder.Caster, Components.HumanoidRootPart)
	if not root then return false end
	current = holder
	field.Now, field.Dt = now, dt
	field.Feet, field.Way = strikeStand(root, holder.Way)
	holder.Way = field.Way
	local velocity = root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	field.Speed = if speed == speed then speed else 0
	return true
end

function rangeSpecials.Bind(by: THost)
	host = by
end

-- `gun` as its shooter holds it, its Damage at their level.
function rangeSpecials.Cast(
	caster: jecs.Entity<any>,
	instanceId: number,
	gun: TData.TGun,
	aimPoint: Vector3,
	count: number,
	isAsked: boolean,
	now: number
)
	local rule = MeleeRules.Of(gun)
	if not rule then return end
	local holder = holders[caster]
	if not holder or holder.Gun.Id ~= gun.Id or count == 1 then
		holder = {
			Caster = caster,
			InstanceId = instanceId,
			Gun = gun,
			Rule = rule,
			State = rule.New(gun),
			Way = -Vector3.zAxis,
			CastAt = -math.huge,
			Told = 0,
		}
		holders[caster] = holder
	end
	local wait = if rule.Wait then rule.Wait(gun) else 0
	if now < holder.CastAt + wait - WAIT_EARLY then return end
	holder.Gun = gun
	standing = host.Gather(now)
	if not stand(holder, now, 0) then return end
	holder.CastAt = now
	isAsked = isAsked and rule.Asks ~= nil and rule.Asks(gun, holder.Told)
	rule.Cast(holder.State, field, gun, {
		Count = count,
		Kind = rule.Pick(gun, count, isAsked),
		Aim = aimPoint,
		IsAsked = isAsked,
	})
end

function rangeSpecials.Step(now: number, dt: number)
	local isGathered = false
	for caster, holder in holders do
		if not World:contains(caster) then
			holders[caster] = nil
			continue
		end
		if now - holder.CastAt > LIVE_SECONDS then continue end
		if not isGathered then
			isGathered = true
			standing = host.Gather(now)
		end
		if stand(holder, now, dt) then holder.Rule.Step(holder.State, field, holder.Gun) end
	end
end

return rangeSpecials
