-- This player's weapon pad (WeaponPadService, WeaponPadCore; PlanMonetization.md section 6): one, drawn for them alone
-- (weaponPadShow) at the nearest to them of the map's points, so it follows them round the map: as another point gets
-- nearer it sinks away and comes up there. Its prompt, held, opens the purchase, the pad's lights coming on meanwhile;
-- nothing is ever bought without Roblox's own dialog. Bought, the weapon bursts into their hands with the ladder's own
-- celebration. It sounds only for what they do at it: it moves with them all match, so it comes up, moves and changes its
-- weapon in silence.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local PromptController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.PromptController)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiComponents = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local WorldPrompt = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.WorldPrompt)
local StoryScenesController = require(script.Parent.StoryScenesController)
local glowView = require(script.Parent.Parent.Utils.glowView)
local padPrompt = require(script.Parent.Parent.Utils.padPrompt)
local weaponPadShow = require(script.Parent.Parent.Utils.weaponPadShow)
local bodyFit = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.bodyFit)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local RunProductsCore = require(ReplicatedStorage.GlobalShared.Core.RunProductsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local WeaponPadCore = require(ReplicatedStorage.Shared.Core.WeaponPadCore)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local TData = require(ReplicatedStorage.Types.TData)

local LocalPlayer = Players.LocalPlayer
local ServerNetworkPads = NetworkMeta.Server.WeaponPads
local ClientNetworkPads = NetworkMeta.Client.WeaponPads
local EVENTS = "Events"
-- What every weapon on it costs, in Robux.
local PRICE = UiComponents.Commas(RunProductsCore.ById[WeaponPadCore.PRODUCT].Robux)

local Tune = table.freeze({
	-- Its lights go out this many times as fast as they came on, its prompt let go.
	DRAIN = 2.5,
	-- Its prompt's plate stands under it: the pad's half height round the prompt's point, PROMPT_UP over the floor.
	AROUND = 1,
	PROMPT_UP = 0.8,
	-- A purchase whose close is never heard is taken to be over after this long.
	ASK_SECONDS = 20,
	-- It moves to a point this many studs nearer than the one it is at (so between two it never goes back and forth), no
	-- sooner than REST seconds after it came up, looked at every LOOK seconds.
	MOVE_GAIN = 14,
	REST = 2.5,
	LOOK = 0.25,
	-- How much each level of its lights raises their cue.
	LEVEL_CLIMB = 0.12,
	-- A step up celebrated within this long is this purchase's own.
	SAID_SECONDS = 1,
})

local WeaponPadController = {}

-- `Spot` is where it stands or is going (nil: sinking for good), `IsUp` whether it is up, `Held` how far its
-- lights are on (0 to 1), `IsHeld` whether its prompt is held now and `Reach` the reach its prompt was given.
type TShown = {
	Pad: weaponPadShow.TPad,
	Prompt: ProximityPrompt,
	Reach: number,
	Spot: Vector3?,
	IsUp: boolean,
	Held: number,
	IsHeld: boolean,
	CameAt: number,
}

-- Their pad, the points it may stand at and the weapon it offers.
local shown: TShown? = nil
local spots: { Vector3 } = {}
local offered: TData.TGun? = nil
local lookedAt = -math.huge
local selfRoot: BasePart? = nil
local clock = 0
local lastFrameAt = os.clock()
-- A purchase is open (since, os.clock): the lights stay on and the prompt is gone until it closes.
local isAsking = false
local askedAt = 0

-- Its prompt, there while it can be pressed, and its lights: on as the prompt is held and while its purchase is open,
-- out otherwise.
local function stepHold(entry: TShown, dt: number)
	if isAsking and os.clock() - askedAt > Tune.ASK_SECONDS then isAsking = false end
	local canPress = entry.IsUp and not isAsking
	if entry.Prompt.Enabled ~= canPress then entry.Prompt.Enabled = canPress end
	if isAsking then return end
	if not entry.IsHeld or not entry.IsUp then
		entry.Held = math.max(entry.Held - dt * Tune.DRAIN / WeaponPadCore.HOLD, 0)
		return
	end
	local levels = weaponPadShow.LEVELS
	local before = math.floor(entry.Held * levels + 1e-3)
	entry.Held = math.min(entry.Held + dt / WeaponPadCore.HOLD, 1)
	local level = math.floor(entry.Held * levels + 1e-3)
	-- The pods' strips: each level a whole tone over the last.
	if level > before then
		SoundsCore.PlayWorldClimb(EVENTS, "PodCharge", entry.Pad.Spot, 1 + Tune.LEVEL_CLIMB * (level - 1))
	end
end

-- Its prompt's reach, shrunk beside a pod's prompts (padPrompt), and whether this player stands in it with the prompt
-- up, which puts it before the pods'.
local function stepReach(entry: TShown)
	local spot = entry.Pad.Spot
	local reach = padPrompt.ReachAt(spot)
	if entry.Reach ~= reach then
		entry.Reach = reach
		entry.Prompt.MaxActivationDistance = reach
	end
	local root = selfRoot
	-- Measured as the engine measures the prompt's: from its point over the pad.
	padPrompt.IsInReach = root ~= nil
		and entry.IsUp
		and not isAsking
		and (root.Position - (spot + Vector3.yAxis * Tune.PROMPT_UP)).Magnitude <= reach
end

-- Its prompt held through: the server opens the purchase.
local function ask(entry: TShown)
	if isAsking or not entry.IsUp then return end
	entry.Held, entry.IsHeld = 1, false
	isAsking, askedAt = true, os.clock()
	SoundsCore.PlayWorldNamed(EVENTS, "PodUnlatch", entry.Pad.Spot)
	ClientNetworkPads.Ask.Fire()
end

-- Their pad, coming up at `spot` with `gun` on it, and its prompt over its emitter.
local function newShown(spot: Vector3, gun: TData.TGun): TShown
	local pad = weaponPadShow.New(spot, gun, LocalPlayer:WaitForChild("PlayerGui"), clock, bodyFit.Of(selfRoot))
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = WeaponPadCore.PROMPT
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.ActionText = Translate.Mark("BUY")
	prompt.ObjectText = PRICE
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	-- X and the face buttons are abilities and the jump; the stick's press is free (the pod's).
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonL3
	prompt.HoldDuration = WeaponPadCore.HOLD
	prompt.MaxActivationDistance = WeaponPadCore.REACH
	prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally
	WorldPrompt.SetGun(prompt, gun)
	prompt.Parent = weaponPadShow.PointOver(pad, Tune.PROMPT_UP)

	local entry: TShown = {
		Pad = pad,
		Prompt = prompt,
		Reach = WeaponPadCore.REACH,
		Spot = spot,
		IsUp = false,
		Held = 0,
		IsHeld = false,
		CameAt = clock,
	}
	prompt.PromptButtonHoldBegan:Connect(function()
		entry.IsHeld = true
	end)
	prompt.PromptButtonHoldEnded:Connect(function()
		entry.IsHeld = false
	end)
	prompt.Triggered:Connect(function()
		ask(entry)
	end)
	return entry
end

-- Where this player is, or the camera with no body.
local function eyeOf(): Vector3
	local camera = Workspace.CurrentCamera
	local root = selfRoot
	return if root then root.Position elseif camera then camera.CFrame.Position else Vector3.zero
end

-- Their pad sinks away for good.
local function leave()
	local entry = shown
	if not entry or not entry.Spot then return end
	entry.Spot = nil
	isAsking = false
	weaponPadShow.Sink(entry.Pad, clock)
end

-- Their pad at the nearest point to them: it comes up there, or moves there once it is nearer enough than where it is.
local function settle(gun: TData.TGun)
	if #spots == 0 then return end
	local entry = shown
	local here = if entry then entry.Spot else nil
	if entry and here and (entry.Held > 0 or isAsking or clock - entry.CameAt < Tune.REST) then return end
	local eye = eyeOf()
	local nearest, best = spots[1], math.huge
	for _, spot in spots do
		local distance = (spot - eye).Magnitude
		if distance < best then
			nearest, best = spot, distance
		end
	end
	if not entry then
		shown = newShown(nearest, gun)
		return
	end
	if here and (here == nearest or (here - eye).Magnitude - best < Tune.MOVE_GAIN) then return end
	entry.Spot = nearest
	entry.CameAt = clock
	WorldPrompt.SetGun(entry.Prompt, gun)
	weaponPadShow.Sink(entry.Pad, clock, nearest, gun)
end

local function step()
	local real = os.clock()
	local dt = math.min(real - lastFrameAt, 1 / 15) * TimeCore.TimeScale
	lastFrameAt = real
	clock += dt
	-- A story scene has the picture. Kept whole for its end: made again there, it was one long frame.
	local isScene = StoryScenesController.IsPlaying()
	if shown then weaponPadShow.SetHidden(shown.Pad, isScene) end
	if isScene then
		padPrompt.IsInReach = false
		return
	end
	local gun = offered
	if gun and clock - lookedAt >= Tune.LOOK then
		lookedAt = clock
		settle(gun)
	end
	local entry = shown
	local camera = Workspace.CurrentCamera
	if not entry or not camera then
		padPrompt.IsInReach = false
		return
	end
	stepHold(entry, dt)
	stepReach(entry)
	weaponPadShow.StepFrame(TimeCore.TimeScale)
	local pad = entry.Pad
	local distance = (eyeOf() - pad.Spot).Magnitude
	local isInReach = distance <= entry.Reach
	if not weaponPadShow.Step(pad, clock, dt, glowView.Frame(camera), distance, entry.Held, isInReach) then
		weaponPadShow.Free(pad)
		shown = nil
		return
	end
	entry.IsUp = weaponPadShow.IsUp(pad)
end

ServerNetworkPads.Offer.On(function(gunId: number, points: { Vector3 }, ahead: { number })
	-- Fetched before the pad shows them (a weapon nobody holds came up blank on it). Never let go: a run sees a few,
	-- and one bought is the ladder's (WeaponRunController) under the same name.
	for _, aheadId in ahead do
		warmAssets.Gun(aheadId, 0)
	end

	local gun = DataCore.Weapons.ById[gunId]
	local last = offered
	offered, spots = gun, points
	local entry = shown
	if not entry or not entry.Spot then return end
	-- Nothing to offer, or another run's points.
	if not gun or not table.find(points, entry.Spot) then
		leave()
	elseif gun ~= last then
		weaponPadShow.Swap(entry.Pad, gun, clock)
		WorldPrompt.SetGun(entry.Prompt, gun)
	end
end)

ServerNetworkPads.Bought.On(function(_gunId: number)
	-- The ladder's celebration: a buy from its last step is no step up, so it is said here, unless it was already.
	local now = os.clock()
	if now - WeaponController.UpgradedAt > Tune.SAID_SECONDS then WeaponController.UpgradedAt = now end
	local entry = shown
	if not entry then return end
	weaponPadShow.Buy(entry.Pad, selfRoot, clock)
	SoundsCore.PlayWorldNamed(EVENTS, "CrusherPay", entry.Pad.Spot)
end)

MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId: number)
	if userId == LocalPlayer.UserId then isAsking = false end
end)

WeaponPadController.OnSelfCharacterAdded = function(character)
	selfRoot = character.HumanoidRootPart
end :: TCharacterEvents.OnCharacterAdded

WeaponPadController.OnSelfCharacterRemoving = function()
	selfRoot = nil
end :: TCharacterEvents.OnCharacterRemoving

WeaponPadController.OnStart = function()
	PromptController.Draw(WeaponPadCore.PROMPT, nil, {
		Around = Tune.AROUND,
		SubLead = "Robux",
	})
	RunService.PreRender:Connect(frameLabel("WeaponPadController", step))
end

return Ignis.Register(WeaponPadController)
