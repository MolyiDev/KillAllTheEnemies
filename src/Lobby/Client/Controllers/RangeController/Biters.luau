-- The range's biters as this client draws them (RangeCore.BITERS): a dummy that turns to whoever comes near and reaches
-- for them, and on Range.Swing snarls, rears back with its arms over its head glowing red, and brings them down in a
-- lunge (the server lands the blow as they come down); and a blow on the local player felt as a match's is. The pose is
-- laid on the dummy's own drawing (RangeController's drawBodies): a turn, lean and lunge about its feet, and its arms
-- turned at the shoulders.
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
	-- The wind-up (BITE.WINDUP long): arms raised this far over straight ahead, the body rearing back this far and
	-- drawing this far back, shaking for the last share of it.
	RAISE = math.rad(150),
	REAR = math.rad(12),
	DRAW_BACK = 0.25,
	TREMBLE = math.rad(5),
	TREMBLE_SPEED = 55,
	TREMBLE_FROM = 0.65,
	-- The blow: this long to bring the arms down past straight ahead to SLAM, bent forward this far and lunged this far.
	SLAM_SECONDS = 0.08,
	SLAM = math.rad(-45),
	LEAN_IN = math.rad(-18),
	LUNGE = 0.9,
	-- Then back to rest in this long, ringing this fast and dying at this rate.
	RECOVER_SECONDS = 0.55,
	RECOVER_SPEED = 13,
	RECOVER_DAMPER = 7,
	-- Watching a body in BITE.WATCH: turned to it as far as MAX_TURN, at this rate (faster on a wind-up), arms reaching
	-- and clawing this far either side this fast, leaning in this far; hunger comes and goes at this rate.
	MAX_TURN = math.rad(70),
	TURN_RATE = 8,
	TURN_RATE_SWING = 16,
	REACH_SWING = math.rad(9),
	REACH_SPEED = 6,
	REACH_LEAN = math.rad(-5),
	HUNGER_RATE = 4,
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

export type TArm = { Pivot: CFrame, Rest: CFrame }

export type TBiter = {
	-- Its arms by their index in the dummy's Parts: turned about the shoulder (Pivot, in the dummy's Home space).
	Arms: { [number]: TArm },
	-- Its own offset into the reach's clawing, so three never claw in step.
	Phase: number,
	-- os.clock its wind-up began (-inf: none), at the character of TargetId.
	SwingAt: number,
	TargetId: number,
	Yaw: number,
	Hunger: number,
	IsGlowing: boolean,
	DrawnAt: number,
}

local Biters = {}

local function smoothstep(u: number): number
	return u * u * (3 - 2 * u)
end

-- A biter's state for `dummy`, its arms found by name.
function Biters.New(dummy: RangeCore.TDummy): TBiter
	local torsoAt = Vector3.zero
	for index, part in dummy.Parts do
		if part.Name == "Torso" then torsoAt = dummy.Offsets[index].Position end
	end

	local arms = {}
	for index, part in dummy.Parts do
		if part.Name ~= "Right Arm" and part.Name ~= "Left Arm" then continue end
		local offset = dummy.Offsets[index]
		-- The shoulder is the end of its length nearer the torso's middle.
		local along = offset.UpVector * (part.Size.Y / 2)
		local ends = { offset.Position + along, offset.Position - along }
		local shoulder = if ((ends[1] - torsoAt) * FLAT_XZ).Magnitude < ((ends[2] - torsoAt) * FLAT_XZ).Magnitude
			then ends[1]
			else ends[2]
		local pivot = CFrame.new(shoulder)
		arms[index] = { Pivot = pivot, Rest = pivot:Inverse() * offset }
	end

	return {
		Arms = arms,
		Phase = dummy.Index * 1.7,
		SwingAt = -math.huge,
		TargetId = 0,
		Yaw = 0,
		Hunger = 0,
		IsGlowing = false,
		DrawnAt = os.clock(),
	}
end

-- Range.Swing: it winds up at the character of `targetId`, snarling (the stand-in's own attack snarl) from `chest`.
function Biters.Swing(biter: TBiter, targetId: number, chest: Vector3, look: TData.TEnemy)
	biter.SwingAt = os.clock()
	biter.TargetId = targetId
	local sounds = look.Sounds
	if sounds and sounds.Attack then SoundsCore.PlayWorldNamed(sounds.Group, sounds.Attack, chest) end
end

-- The swing `since` seconds in: (arms, lean, lunge, glow), arms nil once it has settled.
local function swingPose(since: number): (number?, number, number, number)
	if since < 0 or since >= SWING_SECONDS then return nil, 0, 0, 0 end
	if since < BITE.WINDUP then
		local u = since / BITE.WINDUP
		local eased = smoothstep(u)
		local shaking = math.max(u - Tune.TREMBLE_FROM, 0) / (1 - Tune.TREMBLE_FROM)
		local tremble = math.sin(since * Tune.TREMBLE_SPEED) * Tune.TREMBLE * shaking
		return Tune.RAISE * eased + tremble, Tune.REAR * eased, -Tune.DRAW_BACK * eased, u
	end

	local slamAt = since - BITE.WINDUP
	if slamAt < Tune.SLAM_SECONDS then
		local v = slamAt / Tune.SLAM_SECONDS
		local fast = v * v
		return Tune.RAISE + (Tune.SLAM - Tune.RAISE) * fast,
			Tune.REAR + (Tune.LEAN_IN - Tune.REAR) * fast,
			-Tune.DRAW_BACK + (Tune.LUNGE + Tune.DRAW_BACK) * fast,
			1 - v
	end

	local r = slamAt - Tune.SLAM_SECONDS
	local settle = math.exp(-r * Tune.RECOVER_DAMPER)
		* math.cos(r * Tune.RECOVER_SPEED)
		* (1 - r / Tune.RECOVER_SECONDS)
	return Tune.SLAM * settle, Tune.LEAN_IN * settle, Tune.LUNGE * settle, 0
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
	local entity = CharacterCore.GetCharacterByInstanceId(biter.TargetId)
	local root = if entity then World:get(entity, Components.HumanoidRootPart) else nil
	return if root then root.Position else nil
end

-- One frame of `biter` standing on `feet` (`isUp`: not down from a kill or a knock, `downAt` when it last went down):
-- its body's pose about its feet (turn, lunge, lean), its arms' turn at the shoulders up from straight ahead, and
-- whether it moves at all. Its Flash glows through the wind-up unless a hit's white flash is up.
function Biters.Step(
	biter: TBiter,
	feet: CFrame,
	now: number,
	isUp: boolean,
	downAt: number,
	flash: Highlight,
	isFlashing: boolean
): (CFrame, CFrame, boolean)
	local dt = math.min(now - biter.DrawnAt, Tune.LONGEST_FRAME)
	biter.DrawnAt = now

	-- Knocked over or killed after it began, the swing is lost.
	local swung, lean, lunge, glow = nil, 0, 0, 0
	if isUp and downAt < biter.SwingAt then
		swung, lean, lunge, glow = swingPose(now - biter.SwingAt)
	end
	local isSwinging = swung ~= nil
	local arms = swung or 0

	local toward = if isSwinging then targetOf(biter) else nil
	if not toward and isUp then toward = watched(feet.Position) end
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
		arms += math.sin(now * Tune.REACH_SPEED + biter.Phase) * Tune.REACH_SWING * hunger
		lean += Tune.REACH_LEAN * hunger
	end

	-- The Flash is the hit's white otherwise: its colour is written only as the glow comes and goes.
	local isGlowing = glow > 0 and not isFlashing
	if isGlowing ~= biter.IsGlowing then
		biter.IsGlowing = isGlowing
		flash.FillColor = if isGlowing then Tune.GLOW_COLOR else Tune.FLASH_COLOR
		if not isFlashing then flash.FillTransparency = 1 end
	end
	if isGlowing then flash.FillTransparency = 1 - Tune.GLOW * glow end

	local isMoving = isSwinging or hunger > Tune.STILL or math.abs(biter.Yaw) > Tune.STILL
	local pose = CFrame.Angles(0, biter.Yaw, 0) * CFrame.new(0, 0, -lunge) * CFrame.Angles(lean, 0, 0)
	return pose, CFrame.Angles(arms, 0, 0), isMoving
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
