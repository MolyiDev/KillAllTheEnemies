-- The Drum Sticks on the lobby's range: DrumCore's waves run over the dummies as the match's WeaponService/Spells/Drum runs them over
-- the monsters. A dummy is held to its stand, so nothing is shoved. RangeService owns the dummies and pays the blows out: it hands
-- this what it needs (rangeSpecials.THost).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DrumCore = require(ReplicatedStorage.GlobalShared.Core.DrumCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local TData = require(ReplicatedStorage.Types.TData)
local rangeSpecials = require(script.Parent.rangeSpecials)

type TWave = {
	InstanceId: number,
	Gun: TData.TGun,
	Beat: number,
	At: Vector3,
	Way: Vector3,
	Damage: number,
	ShotAt: number,
	IsCrit: boolean,
	Struck: { [number]: true },
}

local FEET_UNDER_EYE = 3 + GunsCore.Tune.EYE_HEIGHT

local rangeDrums = {}

local host: rangeSpecials.THost = nil :: any
local waves: { TWave } = {}
local blows: { [number]: number } = {}

function rangeDrums.Bind(own: rangeSpecials.THost)
	host = own
end

-- Shot number `count` of `gun` (its level on its Damage) from the head at `origin` toward `aimPoint`, as `instanceId`'s, who looks
-- along `look`.
function rangeDrums.Cast(
	instanceId: number,
	gun: TData.TGun,
	origin: Vector3,
	aimPoint: Vector3,
	look: Vector3,
	count: number,
	isCrit: boolean
)
	local beat = DrumCore.BeatOf(count, gun)
	waves[#waves + 1] = {
		InstanceId = instanceId,
		Gun = gun,
		Beat = beat,
		At = origin - Vector3.yAxis * FEET_UNDER_EYE,
		Way = DrumCore.Way(origin, aimPoint, look),
		Damage = gun.Damage * DrumCore.Share(beat) * (if isCrit then GunsCore.CritMultiplier(gun) else 1),
		ShotAt = os.clock(),
		IsCrit = isCrit,
		Struck = {},
	}
end

function rangeDrums.Step(now: number)
	if #waves == 0 then return end
	local standing = host.Gather(now)
	for index = #waves, 1, -1 do
		local wave = waves[index]
		local age = now - wave.ShotAt
		local front = DrumCore.HitFront(wave.Beat, age, wave.Gun)
		if front <= 0 then continue end
		table.clear(blows)
		for dummy, feet in standing do
			if wave.Struck[dummy] or math.abs(feet.Y - wave.At.Y) > DrumCore.Tune.HEIGHT then continue end
			local offset = feet - wave.At
			local radius = host.Aim(dummy).z
			if not DrumCore.InWave(wave.Beat, offset.X, offset.Z, radius, wave.Way.X, wave.Way.Z, front) then
				continue
			end
			wave.Struck[dummy] = true
			blows[dummy] = wave.Damage
		end
		if next(blows) then host.Pay(wave.InstanceId, now, wave.IsCrit, wave.Gun, blows) end
		if not DrumCore.IsOut(wave.Beat, age) then continue end
		waves[index] = waves[#waves]
		waves[#waves] = nil
	end
end

return rangeDrums
