-- The Bounce Pad as every client sees it (Utils/bouncePadFx, flungBodies): a ball of slime grown in the hands the frame its
-- caster presses and thrown on the server's word, the pad's slap, its throws, the bodies' flights and their splats. And
-- the local player's own bounce, their client's alone as all their moving is: a jump off a pad, or a fall onto one with
-- jump held, sends them up BouncePadCore's arc, steered by the keys faster than they walk; the landing harms nobody.
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NetworkClasses = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkClasses)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local slimeHat = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.slimeHat)
local bouncePadFx = require(script.Parent.Parent.Parent.Parent.Utils.bouncePadFx)
local flungBodies = require(script.Parent.Parent.Parent.Parent.Utils.flungBodies)
local slimeBallFx = require(script.Parent.Parent.Parent.Parent.Utils.slimeBallFx)
local slimeFx = require(script.Parent.Parent.Parent.Parent.Utils.slimeFx)
local BouncePadCore = require(ReplicatedStorage.GlobalShared.Core.BouncePadCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Bodies = require(script.Parent.Parent.Bodies)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local SlimeHands = require(script.Parent.Parent.SlimeHands)
local Steer = require(script.Parent.Parent.Steer)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkBouncePad = NetworkClasses.Server.BouncePad

local PadTune = BouncePadCore.Tune
local FLAT = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis
local HELD = "BouncePad"

local Tune = table.freeze({
	-- The ball in the hands: the pad drawn together is bigger than the Slime Ball.
	HELD_TALL = 3.3,
	THROW_FOV = -2.6,
	THROW_FOV_RETURN = 0.22,
	THROW_BUZZ = 0.3,
	THROW_BUZZ_SECONDS = 0.1,
	-- Its slap shakes the views near it, and its caster's pad buzzes.
	SLAP_SHAKE = 2.6,
	SLAP_SHAKE_SECONDS = 0.4,
	SLAP_NEAR = 14,
	SLAP_REACH = 90,
	SLAP_FOV = 3.2,
	SLAP_FOV_RETURN = 0.4,
	SLAP_BUZZ = 0.7,
	SLAP_BUZZ_SECONDS = 0.18,
	-- Each body come down: a thud, its bounce's worth harder.
	CRASH_SHAKE = 0.55,
	CRASH_SHAKE_SECONDS = 0.2,
	CRASH_NEAR = 8,
	CRASH_REACH = 45,
	CRASH_BUZZ = 0.15,
	CRASH_BUZZ_SECONDS = 0.06,
	-- The crosshair on the floor this near the caster's own feet puts the pad under them (a way out), wherever the crowd is.
	OWN_FEET = 6,
	-- A player's feet under their root, by its half height, and how near the pad's top they are to be on it.
	FEET = 3,
	ON = 2.6,
	-- Their bounce: the lens held wider as they rise, let go before they land; a pad's buzz; a small hop for one who falls
	-- on it with no jump held.
	BOUNCE_FOV = 9,
	BOUNCE_FOV_SECONDS = 0.16,
	BOUNCE_FOV_BACK = 0.3,
	BOUNCE_FOV_UNTIL = 0.7,
	BOUNCE_BUZZ = 0.55,
	BOUNCE_BUZZ_SECONDS = 0.14,
	BOUNCE_SHAKE = 0.9,
	SETTLE_HOP = 20,
	LAND_FROM = 0.55,
	-- A teammate leaving the floor on a pad faster than this bounced on it; not twice in AGAIN seconds.
	SEEN_RISING = 30,
	AGAIN = 0.45,
})

-- The local player's bounce: up from FromY, HEIGHT studs over SECONDS of the match.
type TBounce = { FromY: number, Height: number, Seconds: number, StartAt: number }

local BouncePad = {}

local own: TBounce? = nil
-- When each player's body last bounced as this client saw it (the match's clock).
local bouncedAt: { [Player]: number } = {}

slimeFx.Join()
bouncePadFx.Bodies = {
	GetCFrame = function(id: number): CFrame?
		return Bodies.GetCFrame(id)
	end,
	Shape = function(id: number): (vector?, boolean)
		return Bodies.Shape(id)
	end,
	Fly = function(id: number, driver: (() -> (CFrame?, CFrame?))?)
		Bodies.Fly(id, driver)
	end,
	IdsNear = function(at: Vector3, radius: number): { number }
		return Bodies.IdsNear(at, radius)
	end,
}
Bodies.Killed:Connect(function(id: number)
	flungBodies.Killed(id)
end)

-- The floor at their own feet when they look down at them, else where the pad takes the most, else the crosshair's point.
function BouncePad.AimAt(ability: TData.TAbility, aim: Vector3, root: BasePart): Vector3
	local feet = root.Position - UP * Tune.FEET
	if math.abs(aim.Y - feet.Y) < Tune.FEET and ((aim - feet) * FLAT).Magnitude <= Tune.OWN_FEET then return aim end
	return WeaponController.AreaAim(ability.Radius, ability.Range, false) or aim
end

function BouncePad.CastAhead(_: TData.TAbility, root: BasePart, _: Vector3)
	local character = Local.Character
	slimeBallFx.Hold(HELD, function(): (CFrame?, boolean)
		return SlimeHands.Of(character)
	end, Tune.HELD_TALL)
	SlimeHands.Wind(character)
	Cues.PlayOnPart("BouncePadSwell", root)
	bouncePadFx.Warm()
end

-- ============================== The local player's bounce ==============================

local function feetOf(root: BasePart): Vector3
	return root.Position - UP * (Tune.FEET * root.Size.Y / 2)
end

-- The pad lying under `feet`, or nil.
local function padUnder(feet: Vector3): bouncePadFx.TPad?
	for _, pad in bouncePadFx.Lying() do
		if not pad.IsDown or pad.GoneAt < math.huge then continue end
		local offset = feet - pad.At
		if math.abs(offset.Y) <= Tune.ON and (offset * FLAT).Magnitude <= pad.Radius then return pad end
	end
	return nil
end

local function endBounce()
	if not own then return end
	own = nil
	fovPunch.Hold("BouncePad", 0, Tune.BOUNCE_FOV_BACK)
	-- (One that runs the body has its own pace on it.)
	if not Steer.Way then Steer.Pace = 1 end
end

local function bounce(pad: bouncePadFx.TPad, humanoid: Humanoid, root: BasePart)
	local feet = feetOf(root)
	local height = PadTune.PLAYER_HEIGHT
	local sight = Local.Sight
	if sight then
		local _, room = sight(root.Position, UP * (height + PadTune.ROOF_ROOM))
		height = math.clamp(room - PadTune.ROOF_ROOM / 2, PadTune.LEAST_HEIGHT, height)
	end
	own = {
		FromY = feet.Y,
		Height = height,
		Seconds = PadTune.PLAYER_SECONDS * math.sqrt(height / PadTune.PLAYER_HEIGHT),
		StartAt = TimeCore.GameClock,
	}
	humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	Steer.Pace = PadTune.PLAYER_PACE
	bouncedAt[Players.LocalPlayer] = TimeCore.GameClock
	bouncePadFx.Bounced(pad.Id, feet, false)
	slimeHat.Mood(Local.Character, "Squish")
	Cues.PlayOnPart("BouncePadJump", root)
	fovPunch.Hold("BouncePad", Tune.BOUNCE_FOV, Tune.BOUNCE_FOV_SECONDS)
	GamepadController.Rumble(Tune.BOUNCE_BUZZ, Tune.BOUNCE_BUZZ_SECONDS)
	Cues.ShakeBy(root.Position, Tune.BOUNCE_SHAKE, Tune.SLAP_SHAKE_SECONDS, Tune.SLAP_NEAR, Tune.SLAP_REACH)
end

-- One frame of the local player on a pad or in the air off one: the arc's own rise and fall in place of the engine's
-- gravity, which is the match's while the body's speed is real seconds'.
local function stepOwn()
	local character = Local.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if humanoid then humanoid.RootPart else nil
	if not humanoid or not root or humanoid.Health <= 0 or root.Anchored or Steer.Way then
		endBounce()
		return
	end

	local mine = own
	local velocity = root.AssemblyLinearVelocity
	if mine then
		local share = (TimeCore.GameClock - mine.StartAt) / mine.Seconds
		if share >= 1 or (share > Tune.LAND_FROM and humanoid.FloorMaterial ~= Enum.Material.Air) then
			endBounce()
		else
			if share > Tune.BOUNCE_FOV_UNTIL then fovPunch.Hold("BouncePad", 0, Tune.BOUNCE_FOV_BACK) end
			local climb = 4 * mine.Height * (1 - 2 * share) / mine.Seconds
			root.AssemblyLinearVelocity = Vector3.new(velocity.X, climb * TimeCore.TimeScale, velocity.Z)
			-- Its way down can end on the pad again.
			if share < Tune.LAND_FROM then return end
		end
	end

	local pad = padUnder(feetOf(root))
	if not pad or TimeCore.TimeScale <= 0 then return end
	local isFalling = velocity.Y < -PadTune.PLAYER_FALLING
	local isJumping = humanoid.Jump or humanoid:GetState() == Enum.HumanoidStateType.Jumping
	if isJumping and (isFalling or velocity.Y > -2) then
		bounce(pad, humanoid, root)
	elseif isFalling then
		endBounce()
		root.AssemblyLinearVelocity = Vector3.new(velocity.X, Tune.SETTLE_HOP, velocity.Z)
		bouncePadFx.Bounced(pad.Id, pad.At, true)
		Cues.PlayOnPart("BouncePadCatch", root)
	end
end

-- The teammates' bounces, seen from how their bodies leave the pad.
local function stepOthers(now: number)
	if next(bouncePadFx.Lying()) == nil then return end
	for _, player in Players:GetPlayers() do
		if player == Players.LocalPlayer or now - (bouncedAt[player] or -1) < Tune.AGAIN then continue end
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if not root or not root:IsA("BasePart") or root.AssemblyLinearVelocity.Y < Tune.SEEN_RISING then continue end
		local pad = padUnder(feetOf(root) - UP * Tune.ON) or padUnder(feetOf(root))
		if not pad then continue end
		bouncedAt[player] = now
		bouncePadFx.Bounced(pad.Id, root.Position, false)
		slimeHat.Mood(character, "Squish")
		Cues.PlayOnPart("BouncePadJump", root)
	end
end

function BouncePad.Step(now: number, dt: number)
	slimeFx.Begin(dt)
	flungBodies.Step(TimeCore.EnemyClock)
	bouncePadFx.Step(dt)
	if own or next(bouncePadFx.Lying()) ~= nil then stepOwn() end
	stepOthers(now)
	slimeFx.End()
end

function BouncePad.SelfRemoving()
	slimeBallFx.Release(HELD)
	endBounce()
end

-- ============================== Wiring ==============================

bouncePadFx.OnSlap = function(at: Vector3, isOwn: boolean)
	Cues.Play("BouncePadSlap", at)
	Cues.ShakeBy(at, Tune.SLAP_SHAKE, Tune.SLAP_SHAKE_SECONDS, Tune.SLAP_NEAR, Tune.SLAP_REACH)
	if not isOwn then return end
	fovPunch.Punch(Tune.SLAP_FOV, Tune.SLAP_FOV_RETURN)
	GamepadController.Rumble(Tune.SLAP_BUZZ, Tune.SLAP_BUZZ_SECONDS)
end

bouncePadFx.OnCrash = function(at: Vector3, bounceNumber: number, isOwn: boolean)
	Cues.Play(`BouncePadSplat{bounceNumber}`, at)
	Cues.ShakeBy(at, Tune.CRASH_SHAKE * bounceNumber, Tune.CRASH_SHAKE_SECONDS, Tune.CRASH_NEAR, Tune.CRASH_REACH)
	if isOwn then GamepadController.Rumble(Tune.CRASH_BUZZ * bounceNumber, Tune.CRASH_BUZZ_SECONDS) end
end

bouncePadFx.OnCatch = function(at: Vector3, _: number)
	Cues.Play("BouncePadCatch", at)
end

ServerNetworkBouncePad.Thrown.On(
	function(
		id: number,
		casterId: number,
		at: Vector3,
		yaw: number,
		radius: number,
		_: number,
		flight: number,
		reach: number
	)
		local isOwn = casterId == Local.Id
		local caster = Cues.ModelOf(casterId)
		local from: Vector3? = nil
		if isOwn then from = slimeBallFx.Release(HELD) end
		if not from then
			local hand = SlimeHands.Of(caster)
			from = if hand then hand.Position else nil
		end
		SlimeHands.Throw(caster)
		bouncePadFx.Throw(id, from or at + UP * 6, at, yaw, radius, flight, reach, isOwn)
		local root = if caster then caster:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then Cues.PlayOnPart("BouncePadThrow", root) end
		if not isOwn then return end
		fovPunch.Punch(Tune.THROW_FOV, Tune.THROW_FOV_RETURN)
		GamepadController.Rumble(Tune.THROW_BUZZ, Tune.THROW_BUZZ_SECONDS)
	end
)

ServerNetworkBouncePad.Given.On(function(id: number)
	bouncePadFx.Give(id)
	local pad = bouncePadFx.Lying()[id]
	if pad then Cues.Play("BouncePadGive", pad.At) end
end)

ServerNetworkBouncePad.Flung.On(function(id: number, bounceNumber: number, flung: { bouncePadFx.TFlung })
	bouncePadFx.Fling(id, bounceNumber, flung)
	local pad = bouncePadFx.Lying()[id]
	if pad and #flung > 0 then Cues.Play(`BouncePadFling{bounceNumber}`, pad.At) end
end)

ServerNetworkBouncePad.Gone.On(function(id: number)
	local pad = bouncePadFx.Lying()[id]
	if pad then Cues.Play("BouncePadMelt", pad.At) end
	bouncePadFx.Gone(id)
end)

return BouncePad :: Types.TKind
