-- The Slime Blaster on the lobby's range: SlimeBlasterCore's rule run on the dummies as the match's WeaponService/Spells/Blob
-- runs it on the monsters. A dummy is held to its stand, so a pop shoves none. RangeService owns the dummies and pays the
-- blows out: it hands this what it needs (rangeSpecials.THost).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local NetworkClasses = require(ServerScriptService.GlobalServer.NetworkClasses)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local SlimeBlasterCore = require(ReplicatedStorage.GlobalShared.Core.SlimeBlasterCore)
local TData = require(ReplicatedStorage.Types.TData)
local rangeSpecials = require(script.Parent.rangeSpecials)

local ServerNetworkBlaster = NetworkClasses.Server.SlimeBlaster
local BlasterTune = SlimeBlasterCore.Tune

local rangeBlaster = {}

local host: rangeSpecials.THost = nil :: any
local standing: { [number]: Vector3 } = {}
local now = 0
local blows: { [number]: number } = {}
local critRandom = Random.new()

local function feetOf(index: number): Vector3?
	local feet = standing[index]
	return if feet and host.Health(index) > 0 then feet else nil
end

local rule = SlimeBlasterCore.New({
	Feet = feetOf,
	Radius = function(index: number): number
		return host.Aim(index).z
	end,
	IsBoss = function(): boolean
		return false
	end,
	Near = function(at: Vector3, radius: number, into: { number })
		table.clear(into)
		for index, feet in standing do
			if host.Health(index) <= 0 or math.abs(feet.Y - at.Y) > BlasterTune.HEIGHT then continue end
			local far = radius + host.Aim(index).z
			local dx, dz = feet.X - at.X, feet.Z - at.Z
			if dx * dx + dz * dz <= far * far then into[#into + 1] = index end
		end
	end,
	Deal = function(shot, indices: { number }, damage: number, link: number)
		table.clear(blows)
		for _, index in indices do
			blows[index] = damage
		end
		local gun = shot.Gun
		-- As the match's: a pop another set off lays no marks.
		if link > 0 and gun.Marks then
			gun = table.clone(gun)
			gun.Marks = nil
		end
		host.Pay(shot.Caster, now, shot.IsCrit, gun, blows)
	end,
	Shove = function() end,
	OnFed = function(index: number, load: number)
		ServerNetworkBlaster.Stuck.FireAll(index, load)
	end,
	OnPopped = function(pop)
		local fed = table.create(#pop.Fed)
		for index, each in pop.Fed do
			fed[index] = { Body = each.Body, Load = each.Load, After = math.round(each.After * 1000) }
		end
		ServerNetworkBlaster.Popped.FireAll(pop.Shot.Caster, pop.Body, pop.At, pop.Radius, pop.Load, pop.Link, fed)
	end,
	OnDried = function(index: number)
		ServerNetworkBlaster.Dried.FireAll(index)
	end,
})

function rangeBlaster.Bind(own: rangeSpecials.THost)
	host = own
end

-- Shot number `count` of `gun` (its level on its Damage) from the head at `origin` toward `aimPoint`, as `instanceId`'s.
function rangeBlaster.Cast(instanceId: number, gun: TData.TGun, origin: Vector3, aimPoint: Vector3, count: number)
	now = os.clock()
	standing = host.Gather(now)
	local offset = aimPoint - origin
	if offset.Magnitude > gun.Range then aimPoint = origin + offset.Unit * gun.Range end
	local aimed, bestWay = nil, BlasterTune.AIM_REACH
	for index, feet in standing do
		if math.abs(feet.Y - aimPoint.Y) > BlasterTune.AIM_HEIGHT then continue end
		local way = math.sqrt((feet.X - aimPoint.X) ^ 2 + (feet.Z - aimPoint.Z) ^ 2) - host.Aim(index).z
		if way < bestWay then
			aimed, bestWay = index, way
		end
	end

	local at = if aimed then standing[aimed] + Vector3.yAxis * host.Aim(aimed).x else aimPoint
	local seconds = SlimeBlasterCore.LandsIn(gun, (at - origin).Magnitude)
	local isCrit = critRandom:NextNumber() < GunsCore.CritChance(gun)
	SlimeBlasterCore.Shoot(rule, {
		Caster = instanceId,
		Gun = gun,
		IsCrit = isCrit,
		CritScale = if isCrit then GunsCore.CritMultiplier(gun) else 1,
	}, aimed, at, now + seconds)
	ServerNetworkBlaster.Spat.FireAll(instanceId, count, aimed or 0, at, math.round(seconds * 1000))
end

function rangeBlaster.Step(at: number)
	if #rule.Blobs == 0 and next(rule.Stuck) == nil then return end
	now = at
	standing = host.Gather(at)
	SlimeBlasterCore.Step(rule, at)
end

return rangeBlaster
