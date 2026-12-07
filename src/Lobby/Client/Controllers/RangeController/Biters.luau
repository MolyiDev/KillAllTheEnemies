-- The range's biters as this client draws them (RangeCore.BITERS): a dummy that turns to whoever comes near and leans
-- in for them (or to a Gargoyle's statue it is biting), and on Range.Swing snarls, rears back glowing red and lunges as
-- a match's zombie's attack clip swings its arms (RangeController plays it, its blow landing when the server's does);
-- and a blow on the local player felt as a match's is. The pose is laid on the dummy's own drawing (RangeController's
-- drawBodies): a turn, lean and lunge about its feet.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local CrosshairController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CrosshairController)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local RangeCore = require(ReplicatedStorage.Shared.Core.RangeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TData = require(ReplicatedStorage.Types.TData)

local BITE = RangeCore.BITE
local FLAT_XZ = Vector3.new(1, 0, 1)
local CharactersQuery = World:query(Components.HumanoidRootPart, Components.Humanoid):with(Tags.Character):cached()

local Tune = table.freeze({
	-- The wind-up (BITE.WINDUP long): the body rearing back this far and drawing this far back, shaking for the last
	-- share of it.
	REAR = math.rad(12),
	DRAW_BACK = 0.25,
	TREMBLE = math.rad(5),
	TREMBLE_SPEED = 55,
	TREMBLE_FROM = 0.65,
	-- The blow: this long to bend forward this far and lunge this far.
	SLAM_SECONDS = 0.08,
	LEAN_IN = math.rad(-18),
	LUNGE = 0.9,
	-- Then back to rest in this long, ringing this fast and dying at this rate.
	RECOVER_SECONDS = 0.55,
	RECOVER_SPEED = 13,
	RECOVER_DAMPER = 7,
	-- Watching a body in BITE.WATCH: turned to it as far as MAX_TURN, at this rate (faster on a wind-up), leaning in
	-- this far; hunger comes and goes at this rate.
	MAX_TURN = math.rad(70),
	TURN_RATE = 8,
	TURN_RATE_SWING = 16,
	REACH_LEAN = math.rad(-5),
	HUNGER_RATE = 4,
	-- A biter last swinging at a statue still watches it this long after: its next bite, with room for the wire.
	STATUE_WATCH = BITE.WINDUP + BITE.COOLDOWN + 0.6,
	-- A turn or a hunger under this is none: the biter rests (and is not drawn again until it moves).
	STILL = 0.001,
	-- Easing steps no further than this in one frame, so a hitch does not throw it past its aim.
	LONGEST_FRAME = 0.1,
	-- The wind-up glows through its Flash at most this much, in this colour.
	GLOW = 0.55,
	GLOW_COLOR = Color3.fromRGB(255, 70, 50),
	FLASH_COLOR = Color3.new(1, 1, 1),
	-- A blow jolts the view as a match's does (HealthController): harder the bigger its share of the range health.
	HEAVY_SHARE = 0.4,
	KICK_LIGHT = 0.2,
	KICK_HEAVY = 0.4,
	KICK_SIDE_SHARE = 0.7,
	RECOIL_FREQUENCY = 18,
	RECOIL_DAMPING = 0.55,
	RECOIL_ROLL = 0.3,
	SHAKE_LIGHT = 1,
	SHAKE_HEAVY = 2.6,
	SHAKE_SECONDS = 0.3,
	SHAKE_SWINGS = 3,
})

local SWING_SECONDS = BITE.WINDUP + Tune.SLAM_SECONDS + Tune.RECOVER_SECONDS
local PEAK_PER_IMPULSE = CameraController.RecoilPeakPerImpulse(Tune.RECOIL_FREQUENCY, Tune.RECOIL_DAMPING)
local SHAKE_ROUGHNESS = 4 * Tune.SHAKE_SECONDS / Tune.SHAKE_SWINGS

export type TBiter = {
	-- os.clock its wind-up began (-inf: none), at the character of TargetId, or with 0 at a statue on TargetAt.
	SwingAt: number,
	TargetId: number,
	TargetAt: Vector3,
	Yaw: number,
	Hunger: number,
	IsGlowing: boolean,
	DrawnAt: number,
}

local Biters = {}

local function smoothstep(u: number): number
	return u * u * (3 - 2 * u)
end

-- A biter's state.
function Biters.New(): TBiter
	return {
		SwingAt = -math.huge,
		TargetId = 0,
		TargetAt = Vector3.zero,
		Yaw = 0,
		Hunger = 0,
		IsGlowing = false,
		DrawnAt = os.clock(),
	}
end

-- Range.Swing: it winds up at the character of `targetId` (0: a statue standing on `spot`), snarling (the stand-in's
-- own attack snarl) from `chest`.
function Biters.Swing(biter: TBiter, targetId: number, spot: Vector3, chest: Vector3, look: TData.TEnemy)
	biter.SwingAt = os.clock()
	biter.TargetId = targetId
	biter.TargetAt = spot
	local sounds = look.Sounds
	if sounds and sounds.Attack then SoundsCore.PlayWorldNamed(sounds.Group, sounds.Attack, chest) end
end

-- The swing `since` seconds in: (whether it is swinging, lean, lunge, glow).
local function swingPose(since: number): (boolean, number, number, number)
	if since < 0 or since >= SWING_SECONDS then return false, 0, 0, 0 end
	if since < BITE.WINDUP then
		local u = since / BITE.WINDUP
		local eased = smoothstep(u)
		local shaking = math.max(u - Tune.TREMBLE_FROM, 0) / (1 - Tune.TREMBLE_FROM)
		local tremble = math.sin(since * Tune.TREMBLE_SPEED) * Tune.TREMBLE * shaking
		return true, Tune.REAR * eased + tremble, -Tune.DRAW_BACK * eased, u
	end

	local slamAt = since - BITE.WINDUP
	if slamAt < Tune.SLAM_SECONDS then
		local v = slamAt / Tune.SLAM_SECONDS
		local fast = v * v
		return true,
			Tune.REAR + (Tune.LEAN_IN - Tune.REAR) * fast,
			-Tune.DRAW_BACK + (Tune.LUNGE + Tune.DRAW_BACK) * fast,
			1 - v
	end

	local r = slamAt - Tune.SLAM_SECONDS
	local settle = math.exp(-r * Tune.RECOVER_DAMPER)
		* math.cos(r * Tune.RECOVER_SPEED)
		* (1 - r / Tune.RECOVER_SECONDS)
	return true, Tune.LEAN_IN * settle, Tune.LUNGE * settle, 0
end

-- The nearest standing body within BITE.WATCH of `feet`: its root's position.
local function watched(feet: Vector3): Vector3?
	local nearest, best = nil, BITE.WATCH
	for _, root, humanoid in CharactersQuery do
		if humanoid.Health <= 0 then continue end
		local offset = root.Position - feet
		local distance = (offset * FLAT_XZ).Magnitude
		if distance < best and math.abs(offset.Y) <= BITE.HEIGHT then
			nearest, best = root.Position, distance
		end
	end

	return nearest
end

local function targetOf(biter: TBiter): Vector3?
	if biter.TargetId == 0 then return biter.TargetAt end
	local entity = CharacterCore.GetCharacterByInstanceId(biter.TargetId)
	local root = if entity then World:get(entity, Components.HumanoidRootPart) else nil
	return if root then root.Position else nil
end

-- One frame of `biter` standing on `feet` (`isUp`: not down from a kill or a knock, `downAt` when it last went down):
-- its body's pose about its feet (turn, lunge, lean) and whether it moves at all. Its Flash (nil while it has no body
-- up) glows through the wind-up unless a hit's white flash is up, and goes back to `restColor` (foam's or a debuff's,
-- nil for the hit's white) at fill `restTransparency` after it.
function Biters.Step(
	biter: TBiter,
	feet: CFrame,
	now: number,
	isUp: boolean,
	downAt: number,
	flash: Highlight?,
	isFlashing: boolean,
	restColor: Color3?,
	restTransparency: number
): (CFrame, boolean)
	local dt = math.min(now - biter.DrawnAt, Tune.LONGEST_FRAME)
	biter.DrawnAt = now

	-- Knocked over or killed after it began, the swing is lost.
	local isSwinging, lean, lunge, glow = false, 0, 0, 0
	if isUp and downAt < biter.SwingAt then
		isSwinging, lean, lunge, glow = swingPose(now - biter.SwingAt)
	end

	local toward = if isSwinging then targetOf(biter) else nil
	if not toward and isUp then toward = watched(feet.Position) end
	-- Between bites on a statue it keeps its eyes on it: the server winds up again once its cooldown is done.
	if not toward and isUp and biter.TargetId == 0 and now - biter.SwingAt < Tune.STATUE_WATCH then
		toward = biter.TargetAt
	end
	local wantsHunger = if toward and not isSwinging then 1 else 0
	biter.Hunger += (wantsHunger - biter.Hunger) * (1 - math.exp(-Tune.HUNGER_RATE * dt))
	local yawTo = 0
	if toward then
		-- Its face is the feet's -Z: a turn of yaw faces (-sin, -cos).
		local seen = feet:PointToObjectSpace(toward)
		yawTo = math.clamp(math.atan2(-seen.X, -seen.Z), -Tune.MAX_TURN, Tune.MAX_TURN)
	end
	local rate = if isSwinging then Tune.TURN_RATE_SWING else Tune.TURN_RATE
	biter.Yaw += (yawTo - biter.Yaw) * (1 - math.exp(-rate * dt))

	local hunger = biter.Hunger
	if hunger > Tune.STILL then
		lean += Tune.REACH_LEAN * hunger
	end

	-- The Flash is the hit's white otherwise: its colour is written only as the glow comes and goes.
	local isGlowing = glow > 0 and not isFlashing and flash ~= nil
	if flash and isGlowing ~= biter.IsGlowing then
		flash.FillColor = if isGlowing then Tune.GLOW_COLOR else restColor or Tune.FLASH_COLOR
		if not isFlashing then flash.FillTransparency = restTransparency end
	end
	biter.IsGlowing = isGlowing
	if flash and isGlowing then flash.FillTransparency = 1 - Tune.GLOW * glow end

	local isMoving = isSwinging or hunger > Tune.STILL or math.abs(biter.Yaw) > Tune.STILL
	local pose = CFrame.Angles(0, biter.Yaw, 0) * CFrame.new(0, 0, -lunge) * CFrame.Angles(lean, 0, 0)
	return pose, isMoving
end

-- A biter's blow on the local player (Range.Struck: `taken` off their range health of `max`): the match's hurt, the
-- crosshair's and the sound's, and the view jolted by its share. A blow a shield took whole is the shield's to show.
function Biters.Struck(taken: number, _health: number, max: number)
	if taken <= 0 then return end
	CrosshairController.Hurt()
	SoundsCore.PlayUINamed("UI", "Hurt")

	local multiplier = CameraController.ShakeMultiplier
	if multiplier <= 0 or max <= 0 then return end
	local weight = math.min(taken / (max * Tune.HEAVY_SHARE), 1)
	local peak = Tune.KICK_LIGHT + (Tune.KICK_HEAVY - Tune.KICK_LIGHT) * weight
	local impulse = peak * multiplier / PEAK_PER_IMPULSE
	local side = if math.random() < 0.5 then -1 else 1
	CameraController.SetRecoilSpring(Tune.RECOIL_FREQUENCY, Tune.RECOIL_DAMPING, Tune.RECOIL_ROLL)
	CameraController.AddRecoil(-impulse, impulse * Tune.KICK_SIDE_SHARE * side)
	CameraController.Shake(
		Tune.SHAKE_LIGHT + (Tune.SHAKE_HEAVY - Tune.SHAKE_LIGHT) * weight,
		SHAKE_ROUGHNESS,
		Tune.SHAKE_SECONDS
	)
end

return Biters
