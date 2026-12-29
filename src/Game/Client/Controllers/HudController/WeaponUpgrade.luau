--!nonstrict
-- The show of a bought weapon upgrade, over the rest of the HUD: the gun leaves the weapon card (Upgrades), arcs down
-- into the hands of the player's body (or of first person), ringing as it lands, and the price comes off the money
-- plate; its name is told by Toast, as a relic found is. Every piece runs off state.Weapon.BoughtAt and Timing, so the
-- card and these stay in step.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local Hotbar = require(script.Parent.Hotbar)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local storyRun = require(script.Parent.Parent.Parent.Utils.storyRun)
local Types = require(script.Parent.Types)

local create = vide.create

-- A step bought lands this long after its press at the most (the server's answer).
local ASKED_WITHIN = 3

local WeaponUpgrade = {}

-- Seconds from the server's word (state.Weapon.BoughtAt) unless named otherwise.
WeaponUpgrade.Timing = table.freeze({
	-- The card punches and flashes.
	PUNCH = 0.42,
	-- The bought gun is thrown out of the card against drag until THROW, hangs, then is pulled into the hands,
	-- accelerating, and lands at FLIGHT. The upgrade sound's landing hit is part of its file at 0.66 s: moving FLIGHT
	-- means rebuilding it (Assets/sounds/Review/Upgrade/make_round1.py, LAND_MS).
	THROW = 0.18,
	FLIGHT = 0.66,
	-- The next offer deals up into the card, and its price counts up from nothing.
	DEAL_AT = 0.34,
	DEAL = 0.3,
	ROLL_AT = 0.4,
	ROLL = 0.36,
	SPEND = 0.95,
	-- The ring it throws as it lands in the hands.
	RING = 0.32,
	-- Everything above is over by this.
	TOTAL = 1.5,
	-- From their own stamps: the card dips on an ask, a light sweeps it as it becomes affordable, a refusal jolts it.
	PRESS = 0.14,
	READY = 0.6,
	JOLT = 0.16,
	DENIED = 0.5,
})
local Timing = WeaponUpgrade.Timing

-- The flight, in design px: the hang point off the card's picture, and the pull's control point past it along the
-- throw, so the gun keeps going the way it was thrown before it turns into the hands.
local THROW_OFFSET = UDim2.fromOffset(110, -80)
local PULL_OFFSET = UDim2.fromOffset(170, -10)
local THROW_SCALE = 1.5
local THROW_TURN = 8
-- As it lands: its size, a share of the card's picture, and its lean; the ring's radius from and to, and its line.
local LAND_SCALE = 0.45
local LAND_TURN = -30
local RING_FROM = 26
local RING_TO = 74
local RING_LINE = 6

-- Seconds since the last buy (huge at rest).
local function since(state: Types.THudState): number
	return state.Weapon.Clock() - state.Weapon.BoughtAt()
end

-- Where the bought gun is on its flight `t` seconds in: false and 0 to 1 through the throw, or true and 0 to 1 through
-- the pull.
local function stage(t: number): (boolean, number)
	if t < Timing.THROW then return false, Motion.Decelerate(t / Timing.THROW) end
	local u = math.clamp((t - Timing.THROW) / (Timing.FLIGHT - Timing.THROW), 0, 1)
	return true, u * u
end

-- The bought gun, from the card's picture to the hands (state.Weapon.HandAt). `from` is the card picture's centre now,
-- `size` its side and `tilt` its rotation.
local function flight(state: Types.THudState, from: () -> UDim2, size: number, tilt: number): Frame
	-- The card's render (no ViewportFrame), turned in the card's plane.
	return GunPicture.Gun(function()
		local held = state.Weapon.Held()
		return if held then DataCore.Weapons.ById[held.Gun] else nil
	end, {
		Rotation = function()
			local isPull, k = stage(since(state))
			return if isPull then Motion.Lerp(THROW_TURN, LAND_TURN, k) else Motion.Lerp(tilt, THROW_TURN, k)
		end,
		Even = true,
		Rim = GunPicture.DARK_RIM,
	}, {
		Name = "Flight",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		ZIndex = 3,
		Visible = function()
			local t = since(state)
			return t >= 0 and t < Timing.FLIGHT
		end,
		Position = function()
			local isPull, k = stage(since(state))
			local start = from()
			local hang = start + THROW_OFFSET
			if not isPull then return start:Lerp(hang, k) end
			local pull = hang + PULL_OFFSET
			-- The hands move with the camera, so the pull is aimed at where they are now.
			local finish = state.Weapon.HandAt()
			return hang:Lerp(pull, k):Lerp(pull:Lerp(finish, k), k)
		end,
		create("UIScale")({
			Scale = function()
				local isPull, k = stage(since(state))
				return if isPull then Motion.Lerp(THROW_SCALE, LAND_SCALE, k) else Motion.Lerp(1, THROW_SCALE, k)
			end,
		}),
	})
end

-- The ring the gun throws as it lands in the hands: square, as every echo of the UI, thinning as it opens.
local function landing(state: Types.THudState): Frame
	local opened = vide.derive(function(): number
		return Motion.Progress(since(state), 0, Timing.RING, Timing.FLIGHT)
	end)

	return create("Frame")({
		Name = "Landing",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return state.Weapon.HandAt()
		end,
		Size = function()
			local across = 2 * math.round(Motion.Lerp(RING_FROM, RING_TO, Motion.Decelerate(opened())))
			return UDim2.fromOffset(across, across)
		end,
		BackgroundTransparency = 1,
		ZIndex = 3,
		Visible = function()
			local t = opened()
			return t > 0 and t < 1
		end,
		create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
		create("UIStroke")({
			Color = Color3.new(1, 1, 1),
			Thickness = function()
				return RING_LINE * (1 - opened())
			end,
			Transparency = function()
				return 0.1 + 0.9 * opened() * opened()
			end,
		}),
	})
end

-- The overlay. `from` is the weapon card picture's centre now, `size` its side and `tilt` its rotation (Upgrades).
function WeaponUpgrade.Build(state: Types.THudState, from: () -> UDim2, size: number, tilt: number): Frame
	return create("Frame")({
		Name = "WeaponUpgrade",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		-- Over the HUD's calm pieces, which the gun flies across.
		ZIndex = 5,
		Visible = function()
			return state.Phase() ~= "Ended"
		end,
		Hotbar.Spend(function()
			-- A story's gun given with no press for it (the tutorial's minigun) cost nothing: no price leaves the counter.
			local weapon = state.Weapon
			local isGift = storyRun.IsOn() and weapon.BoughtAt() - weapon.AskedAt() > ASKED_WITHIN
			return if isGift then -1 else since(state)
		end, function()
			local held = state.Weapon.Held()
			return if held then held.Price else 0
		end, Timing.SPEND),
		flight(state, from, size, tilt),
		landing(state),
	})
end

return WeaponUpgrade
