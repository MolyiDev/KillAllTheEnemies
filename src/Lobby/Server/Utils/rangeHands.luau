-- The Giant Hands on the lobby's range: GiantHandsCore's plan dealt on the dummies as the match's WeaponService/Spells/Hands
-- deals it on the monsters, out of the hall's own floor. A dummy is held to its stand, so nothing is swept, hopped or shoved.
-- RangeService owns the dummies and pays the blows out: it hands this what it needs (rangeSpecials.THost).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local NetworkClasses = require(ServerScriptService.GlobalServer.NetworkClasses)
local GiantHandsCore = require(ReplicatedStorage.GlobalShared.Core.GiantHandsCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local TData = require(ReplicatedStorage.Types.TData)
local rangeSpecials = require(script.Parent.rangeSpecials)

local ServerNetworkHands = NetworkClasses.Server.GiantHands

type THand = {
	InstanceId: number,
	Gun: TData.TGun,
	Plan: GiantHandsCore.TPlan,
	CastAt: number,
	Next: number,
	-- Whom its two hands met on, and the ring has come to since.
	Met: { [number]: true },
	IsCrit: boolean,
}

local rangeHands = {}

local host: rangeSpecials.THost = nil :: any
local hands: { THand } = {}
local blows: { [number]: number } = {}

function rangeHands.Bind(own: rangeSpecials.THost)
	host = own
end

-- Shot number `count` of `gun` (its level on its Damage) from the head at `origin` toward `aimPoint`, as `instanceId`'s;
-- `cast` meets the hall.
function rangeHands.Cast(
	instanceId: number,
	gun: TData.TGun,
	origin: Vector3,
	aimPoint: Vector3,
	count: number,
	isCrit: boolean,
	cast: GiantHandsCore.TCast
)
	local floor, way, spots = GiantHandsCore.Ground(gun, count, origin, aimPoint, cast)
	hands[#hands + 1] = {
		InstanceId = instanceId,
		Gun = gun,
		Plan = GiantHandsCore.Plan(gun, count, floor, way, spots),
		CastAt = os.clock(),
		Next = 1,
		Met = {},
		IsCrit = isCrit,
	}
	ServerNetworkHands.Raised.FireAll(instanceId, count, floor, way, spots)
end

local function damageOf(hand: THand, share: number): number
	return hand.Gun.Damage * share * (if hand.IsCrit then GunsCore.CritMultiplier(hand.Gun) else 1)
end

-- The blows of `hand`'s next second: a dummy in two of them takes one.
local function strike(hand: THand, now: number)
	local list = hand.Plan.Blows
	local first = list[hand.Next]
	local damage = damageOf(hand, first.Share)
	local standing = host.Gather(now)
	table.clear(blows)
	while hand.Next <= #list and list[hand.Next].At == first.At do
		local blow = list[hand.Next]
		hand.Next += 1
		for index, feet in standing do
			local aim = host.Aim(index)
			if not GiantHandsCore.InBlow(blow, feet.X, feet.Y, feet.Z, aim.z, aim.y) then continue end
			blows[index] = damage
			if first.Beat == "Meet" then hand.Met[index] = true end
		end
	end
	if next(blows) then host.Pay(hand.InstanceId, now, hand.IsCrit, hand.Gun, blows) end
end

-- The ring's front runs on over the dummies it comes to; false once it is all out.
local function run(hand: THand, ring: GiantHandsCore.TRing, now: number): boolean
	local front = GiantHandsCore.RingFront(ring, now - hand.CastAt)
	table.clear(blows)
	for index, feet in host.Gather(now) do
		if hand.Met[index] then continue end
		local aim = host.Aim(index)
		if not GiantHandsCore.InRing(ring, math.max(front, 0), feet.X, feet.Y, feet.Z, aim.z, aim.y) then continue end
		hand.Met[index] = true
		blows[index] = damageOf(hand, ring.Share)
	end
	if next(blows) then host.Pay(hand.InstanceId, now, hand.IsCrit, hand.Gun, blows) end
	return front < ring.Radius
end

function rangeHands.Step(now: number)
	for index = #hands, 1, -1 do
		local hand = hands[index]
		local list = hand.Plan.Blows
		while hand.Next <= #list and now - hand.CastAt >= list[hand.Next].At do
			strike(hand, now)
		end
		if hand.Next <= #list then continue end
		local ring = hand.Plan.Ring
		if ring and run(hand, ring, now) then continue end
		hands[index] = hands[#hands]
		hands[#hands] = nil
	end
end

return rangeHands
