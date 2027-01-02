-- The Slime Ball as every client sees it (Utils/slimeBallFx): grown in its thrower's hand the frame they press and thrown
-- on the server's word, each hit and split, the last ones' pops, each heard higher than the one before (its cues by
-- generation), and every one felt by whoever threw it, harder as they count up. A Giant Slime's are spat out of its mouth.
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NetworkClasses = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkClasses)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local giantSlimeFx = require(script.Parent.Parent.Parent.Parent.Utils.giantSlimeFx)
local slimeBallFx = require(script.Parent.Parent.Parent.Parent.Utils.slimeBallFx)
local slimeFx = require(script.Parent.Parent.Parent.Parent.Utils.slimeFx)
local SlimeBallCore = require(ReplicatedStorage.GlobalShared.Core.SlimeBallCore)
local Bodies = require(script.Parent.Parent.Bodies)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local SlimeHands = require(script.Parent.Parent.SlimeHands)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkSlimeBall = NetworkClasses.Server.SlimeBall

local HELD = "SlimeBall"

local Tune = table.freeze({
	-- The throw, felt by its thrower.
	THROW_FOV = -2.2,
	THROW_FOV_RETURN = 0.2,
	THROW_BUZZ = 0.25,
	THROW_BUZZ_SECONDS = 0.08,
	-- In the hand: smaller than it flies.
	HELD_TALL = 3.3,
	-- Each hit of a throw as its thrower feels it, the first, what each one after adds, and the most (it lands 15 times, the
	-- last eight in a third of a second): the shake, the lens and the pad's buzz. Another's shakes the view by OTHERS of it.
	SHAKE = table.freeze({ First = 0.5, Each = 0.07, Most = 1.3 }),
	FOV = table.freeze({ First = 0.7, Each = 0.12, Most = 2.2 }),
	BUZZ = table.freeze({ First = 0.2, Each = 0.03, Most = 0.5 }),
	OTHERS = 0.4,
	SHAKE_SECONDS = 0.16,
	SHAKE_NEAR = 24,
	SHAKE_REACH = 70,
	BUZZ_SECONDS = 0.06,
	FOV_RETURN = 0.14,
	-- The body the crosshair is near enough to: a smart aim this wide (the ability's own splat is about a body).
	AIM_RADIUS = 4,
})

local SlimeBall = {}

slimeFx.Join()
slimeBallFx.Bodies = {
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

-- At the body under the crosshair, else the best of those near it, else the crosshair's point.
function SlimeBall.AimAt(ability: TData.TAbility, aim: Vector3): Vector3
	return WeaponController.AimOnBody or WeaponController.AreaAim(Tune.AIM_RADIUS, ability.Range, false) or aim
end

function SlimeBall.CastAhead(_: TData.TAbility, root: BasePart, _: Vector3)
	local character = Local.Character
	-- From the giant they ride: its mouth opens on the press.
	if giantSlimeFx.Mouth(Local.Id) then
		giantSlimeFx.Spit(Local.Id)
		return
	end
	slimeBallFx.Hold(HELD, function(): (CFrame?, boolean)
		return SlimeHands.Of(character)
	end, Tune.HELD_TALL)
	SlimeHands.Wind(character)
	Cues.PlayOnPart("SlimeBallSwell", root)
end

function SlimeBall.Step(_: number, dt: number)
	slimeFx.Begin(dt)
	SlimeHands.Step()
	slimeBallFx.Step(dt)
	slimeFx.End()
end

function SlimeBall.SelfRemoving()
	slimeBallFx.Release(HELD)
end

local function grown(of: { First: number, Each: number, Most: number }, count: number): number
	return math.min(of.First + of.Each * (count - 1), of.Most)
end

-- Hit number `count` of a throw, felt.
local function feel(at: Vector3, isOwn: boolean, count: number)
	local shake = grown(Tune.SHAKE, count) * (if isOwn then 1 else Tune.OTHERS)
	Cues.ShakeBy(at, shake, Tune.SHAKE_SECONDS, Tune.SHAKE_NEAR, Tune.SHAKE_REACH)
	if not isOwn then return end
	GamepadController.Rumble(grown(Tune.BUZZ, count), Tune.BUZZ_SECONDS)
	fovPunch.Punch(grown(Tune.FOV, count), Tune.FOV_RETURN)
end

slimeBallFx.OnSplat = function(at: Vector3, generation: number, isOwn: boolean, count: number)
	Cues.Play(`SlimeBallSplit{generation}`, at)
	feel(at, isOwn, count)
end

slimeBallFx.OnPop = function(at: Vector3, isOwn: boolean, count: number)
	Cues.Play("SlimeBallPop", at)
	feel(at, isOwn, count)
end

slimeBallFx.OnSit = function(at: Vector3, _: number)
	Cues.Play("SlimeBallSit", at)
end

slimeBallFx.OnLeap = function(at: Vector3, _: number)
	Cues.Play("SlimeBallLeap", at)
end

ServerNetworkSlimeBall.Thrown.On(
	function(id: number, casterId: number, bodyId: number, spot: Vector3, seconds: number, reach: number, giant: number)
		local isOwn = casterId == Local.Id
		local caster = Cues.ModelOf(casterId)
		local from: Vector3?, size = nil, 1
		local mouth = if giant > 1 then giantSlimeFx.Mouth(casterId) else nil
		if mouth then
			-- (Its own rider's opened as they pressed.)
			if not isOwn then giantSlimeFx.Spit(casterId) end
			from, size = mouth.Position, 0.5
		elseif isOwn then
			from, size = slimeBallFx.Release(HELD)
		end
		if not from then
			local hand = SlimeHands.Of(caster)
			from = if hand then hand.Position else nil
		end
		if not from then return end
		if not mouth then SlimeHands.Throw(caster) end
		local held = size * Tune.HELD_TALL / SlimeBallCore.GENERATIONS[1].Tall
		slimeBallFx.Throw(id, from, held, bodyId, spot, seconds, reach, isOwn, giant)
		local root = if caster then caster:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then Cues.PlayOnPart("SlimeBallThrow", root) end
		if not isOwn then return end
		fovPunch.Punch(Tune.THROW_FOV, Tune.THROW_FOV_RETURN)
		GamepadController.Rumble(Tune.THROW_BUZZ, Tune.THROW_BUZZ_SECONDS)
	end
)

ServerNetworkSlimeBall.Landed.On(
	function(id: number, generation: number, at: Vector3, isHit: boolean, halves: { slimeBallFx.THalf })
		slimeBallFx.Land(id, generation, at, isHit, halves)
	end
)

ServerNetworkSlimeBall.Turned.On(function(id: number, bodyId: number, spot: Vector3, seconds: number)
	slimeBallFx.Turn(id, bodyId, spot, seconds)
end)

ServerNetworkSlimeBall.Sat.On(function(id: number, at: Vector3)
	slimeBallFx.Sit(id, at)
end)

return SlimeBall :: Types.TKind
