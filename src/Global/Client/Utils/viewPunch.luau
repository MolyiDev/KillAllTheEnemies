-- What a shot does to the player's own view in first person: it is thrown up and tipped to a side, and is home again before a
-- gun's next shot, so the middle of the screen never lies about where that one goes. A look only: shots are aimed off
-- CameraController.AimCFrame, which has none of this in it. CameraController lays it on; WeaponController kicks it, and a
-- melee weapon's blow its own way (Blow: MeleeController).
local recoilSpring = require(script.Parent.recoilSpring)

local rad = math.rad

local Tune = table.freeze({
	-- Degrees thrown up and tipped at the peak: a base and so much a degree of the gun's kick, up to a most.
	UP_BASE = 0.3,
	UP_PER_DEG = 0.6,
	UP_MOST = 2.2,
	TIP_BASE = 0.35,
	TIP_PER_DEG = 0.5,
	TIP_MOST = 1.8,
	-- The share left to a stream, and with the aim held.
	STREAM = 0.6,
	FOCUSED = 0.75,
	UP_RATE = 30,
	UP_DAMPING = 0.62,
	TIP_RATE = 21,
	TIP_DAMPING = 0.4,
	TURN_RATE = 21,
	TURN_DAMPING = 0.62,
	REST = 1e-5,
})

local viewPunch = {}

local up, upSpeed, tip, tipSpeed, turn, turnSpeed = 0, 0, 0, 0, 0, 0
local shots = 0

local UP_SPEED = recoilSpring.SpeedFor(Tune.UP_RATE, Tune.UP_DAMPING)
local TIP_SPEED = recoilSpring.SpeedFor(Tune.TIP_RATE, Tune.TIP_DAMPING)
local TURN_SPEED = recoilSpring.SpeedFor(Tune.TURN_RATE, Tune.TURN_DAMPING)

-- `isStream`: the gun fires again too soon for a whole throw (WeaponController's SHAKE_SECONDS).
function viewPunch.Shot(kickDeg: number, isStream: boolean, isFocused: boolean)
	shots += 1
	local share = (if isStream then Tune.STREAM else 1) * (if isFocused then Tune.FOCUSED else 1)
	local thrown = rad(math.min(Tune.UP_BASE + kickDeg * Tune.UP_PER_DEG, Tune.UP_MOST))
	local tipped = rad(math.min(Tune.TIP_BASE + kickDeg * Tune.TIP_PER_DEG, Tune.TIP_MOST))
	upSpeed += thrown * share * UP_SPEED
	tipSpeed += tipped * share * recoilSpring.Side(shots) * TIP_SPEED
end

-- A blow of a melee weapon landing: the view goes with it, `kick` degrees at the peak (X up, Y to the left, Z tipped left).
function viewPunch.Blow(kick: Vector3)
	upSpeed += rad(kick.X) * UP_SPEED
	turnSpeed += rad(kick.Y) * TURN_SPEED
	tipSpeed += rad(kick.Z) * TIP_SPEED
end

-- This frame's throw, tip and turn, in radians (all 0 at rest).
function viewPunch.Step(dt: number): (number, number, number)
	if up == 0 and upSpeed == 0 and tip == 0 and tipSpeed == 0 and turn == 0 and turnSpeed == 0 then return 0, 0, 0 end
	up, upSpeed = recoilSpring.Settle(up, upSpeed, 0, Tune.UP_RATE, Tune.UP_DAMPING, dt)
	tip, tipSpeed = recoilSpring.Settle(tip, tipSpeed, 0, Tune.TIP_RATE, Tune.TIP_DAMPING, dt)
	turn, turnSpeed = recoilSpring.Settle(turn, turnSpeed, 0, Tune.TURN_RATE, Tune.TURN_DAMPING, dt)
	if
		math.abs(up) + math.abs(tip) + math.abs(turn) < Tune.REST
		and math.abs(upSpeed) + math.abs(tipSpeed) + math.abs(turnSpeed) < Tune.REST * 100
	then
		up, upSpeed, tip, tipSpeed, turn, turnSpeed = 0, 0, 0, 0, 0, 0
	end

	return up, tip, turn
end

return viewPunch
