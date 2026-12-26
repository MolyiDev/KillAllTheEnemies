-- The crosshair on the mouse (the lock, a pad and a touch screen hold it at the middle), in place of CameraController's
-- dot, answering the local player's shots, aim, focus (the cone closes and the screen's edges dim), hits, kills
-- (targetHits, in both places) and hurts. Turrets credit their owner's character too, so a hit or kill counts as the
-- player's only within HIT_WINDOW of their own last shot.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local CharacterController = require(script.Parent.CharacterController)
local WeaponController = require(script.Parent.WeaponController)
local targetHits = require(script.Parent.Parent.Utils.targetHits)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local Crosshair = require(script.Crosshair)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local TData = require(ReplicatedStorage.Types.TData)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local LocalPlayer = Players.LocalPlayer

local Tune = table.freeze({
	-- The crosshair is drawn for a screen this tall and scaled with the real one's height, never under MIN_UNIT;
	-- under MIN_UNIT_TOUCH on a touch screen, whose points are finer: at 0.6 it covered a far body's whole torso there.
	DESIGN_HEIGHT = 1080,
	MIN_UNIT = 0.6,
	MIN_UNIT_TOUCH = 0.45,
	-- A shot throws the corners out this many design pixels, plus this many per degree of the gun's kick, at most
	-- KICK_MAX.
	KICK_BASE = 3,
	KICK_PER_DEG = 3,
	KICK_MAX = 8,
	-- The gun's cone is drawn to this step of a design pixel, so a field of view punch redraws it in steps.
	SPREAD_STEP = 0.5,
	-- A blow this long after the player's own shot is theirs.
	HIT_WINDOW = 0.75,
	-- Hits closer together than STREAK_SECONDS are one streak; the marker restarts no sooner than RESTART_SECONDS, so
	-- a volley's blows are one answer.
	STREAK_SECONDS = 0.35,
	RESTART_SECONDS = 0.08,
	-- Focused (WeaponController.Focus), the screen's edges dim to this at the very edge, over these shares of its
	-- width and height: the eye is left on the middle. Drawn under the HUD, which stays as bright as it was.
	FOCUS_DIM = 0.5,
	FOCUS_DIM_SIDE = 0.3,
	FOCUS_DIM_TOP = 0.34,
	FOCUS_DIM_ORDER = -4,
})

local CrosshairController = {}

local state = Crosshair.State()
-- The clock runs while a gesture is under way.
local stir = UiClock.Motion(state.Now)
local lastMouse = Vector2.new(-1, -1)
-- What the damage events said since the last frame, written into the sources once a frame.
local hitAt = -math.huge
local streak = 1
local killAt = -math.huge
local isOverkill = false
local hurtAt = -math.huge
-- The gun's last shot as WeaponController stamped it (os.clock()): the kick is stamped on this clock when it is seen.
local seenFiredAt = -math.huge
-- Whether the place wants the crosshair now: always in a match; in the lobby, only in the shooting range.
local isShown = true
local selfCharacterId: number? = nil
-- The gun the drawn cone is for; the cone is worked out again only for a new gun, field of view or screen.
local spreadGun: TData.TGun? = nil
local isSpreadStale = true
-- The focus the cone and the dim were last drawn for.
local focusDim = vide.source(0)

-- The local player was hurt (the match's HealthController): the crosshair flinches with the view.
function CrosshairController.Hurt()
	hurtAt = UiClock.Now()
end

-- Draws the crosshair in place of the pointer, or takes it away and gives the pointer back (the lobby, which has the
-- crosshair only in its shooting range).
function CrosshairController.SetShown(shown: boolean)
	isShown = shown
	CameraController.SetPointerHidden(shown)
end

local function wake(now: number)
	stir(now + Crosshair.LONGEST)
end

local function isOwnBlow(attackerId: number): boolean
	if attackerId == 0 or os.clock() - WeaponController.FiredAt > Tune.HIT_WINDOW then return false end
	if not selfCharacterId then selfCharacterId = CharacterController.GetLocalCharacterId() end
	return attackerId == selfCharacterId
end

local function markSpreadStale()
	isSpreadStale = true
end

local function resize()
	local height = Workspace.CurrentCamera.ViewportSize.Y
	local least = if CameraController.IsTouchAim() then Tune.MIN_UNIT_TOUCH else Tune.MIN_UNIT
	state.Unit(math.max(height / Tune.DESIGN_HEIGHT, least))
	markSpreadStale()
end

-- The gun's cone at the screen, in design pixels: the widest a pellet goes (GunsCore.ReachDeg: the cone's half-angle,
-- round a fan's outer pellets), closing to a focused shot's as the focus comes on.
local function spreadOf(camera: Camera, gun: TData.TGun?, focus: number): number
	if not gun then return 0 end
	local reachDeg = GunsCore.ReachDeg(gun, false)
	if reachDeg <= 0 then return 0 end
	local focal = camera.ViewportSize.Y * 0.5 / math.tan(math.rad(camera.FieldOfView) * 0.5)
	local spreadDeg = reachDeg + (GunsCore.ReachDeg(gun, true) - reachDeg) * focus
	local pixels = math.tan(math.rad(spreadDeg)) * focal / state.Unit()
	return math.round(pixels / Tune.SPREAD_STEP) * Tune.SPREAD_STEP
end

-- Run inside a batch: the sources are written together, and only those that changed redraw anything.
local function updateFrame()
	local now = UiClock.Now()
	-- Told while hidden too: a touch screen hides an unarmed crosshair, and it opens again as a gun comes to hand.
	local isArmed = WeaponController.IsArmed
	if isArmed ~= state.IsArmed() then
		state.IsArmed(isArmed)
		state.ArmedAt(now)
		wake(now)
	end

	-- A touch screen has no pointer to stand in for, so its crosshair is there only with a gun to aim: no dot left in
	-- the middle of an unarmed view.
	local hasAim = if CameraController.IsTouchAim()
		then isArmed
		else UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
			or UserInputService.MouseEnabled
			or CameraController.IsPadAim()
	-- A screen that freed the mouse has Roblox's pointer on it instead, and so does Roblox's own menu.
	local isVisible = isShown
		and hasAim
		and not CameraController.IsMouseFreed()
		and not CameraController.IsPointing
		and not GuiService.MenuIsOpen
	state.IsVisible(isVisible)
	local focus = WeaponController.Focus
	if focus ~= focusDim() then
		focusDim(focus)
		isSpreadStale = true
	end
	if not isVisible then return end

	state.SightsUp(WeaponController.SightsUp())
	local mouse = CameraController.Pointer()
	if mouse ~= lastMouse then
		lastMouse = mouse
		state.Position(UDim2.fromOffset(mouse.X, mouse.Y))
	end

	local gun = WeaponController.Gun
	if gun ~= spreadGun or isSpreadStale then
		spreadGun = gun
		isSpreadStale = false
		state.Spread(spreadOf(Workspace.CurrentCamera, gun, focus))
	end

	local isOnTarget = WeaponController.IsOnEnemy
	if isOnTarget ~= state.IsOnTarget() then
		state.IsOnTarget(isOnTarget)
		state.TargetAt(now)
		wake(now)
	end

	local firedAt = WeaponController.FiredAt
	if firedAt ~= seenFiredAt and gun then
		seenFiredAt = firedAt
		state.FiredAt(now)
		state.Kick(math.min(Tune.KICK_BASE + Tune.KICK_PER_DEG * GunsCore.KickDeg(gun), Tune.KICK_MAX))
		wake(now)
	end

	if hurtAt ~= state.HurtAt() then
		state.HurtAt(hurtAt)
		wake(now)
	end

	if hitAt ~= state.HitAt() then
		state.HitAt(hitAt)
		state.Streak(streak)
		wake(now)
	end

	if killAt ~= state.KillAt() then
		state.KillAt(killAt)
		wake(now)
	end
	state.IsOverkill(isOverkill)
end

targetHits.Damaged:Connect(function(_, attackerId: number)
	if not isOwnBlow(attackerId) then return end
	local now = UiClock.Now()
	if now - hitAt < Tune.RESTART_SECONDS then return end
	streak = if now - hitAt < Tune.STREAK_SECONDS then streak + 1 else 1
	hitAt = now
end)

targetHits.Killed:Connect(function(_, killerId: number, _, isOverkillBlow: boolean)
	if not isOwnBlow(killerId) then return end
	local now = UiClock.Now()
	if now - killAt < Tune.RESTART_SECONDS then
		isOverkill = isOverkill or isOverkillBlow
		return
	end

	killAt = now
	isOverkill = isOverkillBlow
end)

-- One edge of the focus's dim: black fading from the screen's edge inward.
local function dimEdge(rotation: number, props: { [any]: any }): Frame
	return vide.create("Frame")({
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		BackgroundTransparency = function()
			return 1 - focusDim() * Tune.FOCUS_DIM
		end,
		vide.create("UIGradient")({
			Rotation = rotation,
			Transparency = NumberSequence.new(0, 1),
		}),
		props,
	})
end

CrosshairController.OnSelfCharacterRemoving = function()
	selfCharacterId = nil
end :: TCharacterEvents.OnCharacterRemoving

CrosshairController.OnStart = function()
	CameraController.HideDot()
	resize()
	local camera = Workspace.CurrentCamera
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(resize)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(resize)
	-- A punched field of view (an upgrade landing) changes the cone on screen.
	camera:GetPropertyChangedSignal("FieldOfView"):Connect(markSpreadStale)

	vide.mount(function()
		return vide.create("ScreenGui")({
			Name = "Crosshair",
			-- The mouse location counts from the window's top, under the top bar.
			IgnoreGuiInset = true,
			ResetOnSpawn = false,
			DisplayOrder = 1000,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			Enabled = UiFade.IsUp,
			UiFade.Group({ Crosshair.Build(state) }),
		})
	end, LocalPlayer:WaitForChild("PlayerGui"))

	-- Off while there is nothing to dim: a ScreenGui that shows nothing still lays out.
	vide.mount(function()
		local side, top = Tune.FOCUS_DIM_SIDE, Tune.FOCUS_DIM_TOP
		return vide.create("ScreenGui")({
			Name = "FocusDim",
			ScreenInsets = Enum.ScreenInsets.None,
			ResetOnSpawn = false,
			DisplayOrder = Tune.FOCUS_DIM_ORDER,
			Enabled = function()
				return focusDim() > 0
			end,
			dimEdge(0, { Size = UDim2.fromScale(side, 1) }),
			dimEdge(
				180,
				{ AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromScale(side, 1) }
			),
			dimEdge(90, { Size = UDim2.fromScale(1, top) }),
			dimEdge(
				270,
				{ AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, top) }
			),
		})
	end, LocalPlayer:WaitForChild("PlayerGui"))

	RunService.PreRender:Connect(frameLabel("CrosshairController", function()
		vide.batch(updateFrame)
	end))
end

return Ignis.Register(CrosshairController)
