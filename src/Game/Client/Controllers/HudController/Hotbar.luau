--!nonstrict
-- The bottom centre (UIMatt.md, Round Money and Hotbar): the slots that hold something, centred under the Gold counter
-- (Gold, mounted in the live layer). An empty slot is not drawn: the gun's stands alone in the middle until abilities
-- bought at the stall line up after it (Charges, mounted in a root of its own), the row centred as a whole.
-- In first person, where the overhead bar cannot be seen, a health bar shows above the Gold instead.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Charges = require(script.Parent.Charges)
local Gold = require(script.Parent.Gold)
local HealthBar = require(script.Parent.HealthBar)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local SlotFrame = require(script.Parent.SlotFrame)
local hudLine = require(script.Parent.Parent.Parent.Utils.hudLine)
local Types = require(script.Parent.Types)
local TData = require(ReplicatedStorage.Types.TData)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette

-- His drawn rects at 1080, x from the screen's centre: a slot ending 24 above the bottom, its key in the corner, and
-- the white frame round the slot in hand. The slot is 156, not his 96: at 96 it drew 35 pt on a phone, under a finger's
-- 44 (Survive a Million Monkeys' is 77).
local Layout = table.freeze({
	SLOT = 156,
	SLOTS_BOTTOM = 24,
	KEY = 6,
	KEY_SIZE = 30,
	HELD_OUTSET = 4,
	-- The gun's picture, as a share of its slot, and its lean (deg, as a Rotation): laid from the bottom left to the
	-- top right, the slot's longest line, so a long gun is drawn bigger than it could be lying flat.
	GUN_SHARE = 0.95,
	GUN_TILT = -30,
	-- The overhead bar's shape (HealthBar), drawn bigger, at one length whatever the max health, and this far over the
	-- Gold counter, on every device alike (the user's, 2026-12-23); GOOBER's line stands over it (hudLine).
	HEALTH_WIDTH = 300,
	HEALTH_HEIGHT = 30,
	HEALTH_GAP = 14,
	-- On a pad, the shoulders that turn the slot in hand stand either side of the row, this far off its edge.
	SHOULDER_SIZE = 30,
	SHOULDER_GAP = 16,
})
local SWAP_SECONDS = 0.35
-- A bought upgrade landing in the gun's slot hits harder than a plain swap, and for longer.
local LAND_SECONDS = 0.5
local LAND_PUNCH = 0.2
local LAND_FLASH = 0.8
-- The slot coming in as the gun is first held and leaving when it is not: a loose spring, whose overshoot is the
-- punch.
local Arrive = table.freeze({
	PERIOD = 0.39,
	DAMPING = 0.52,
	-- It starts this far below its line (design px) and this far turned (deg), at no size.
	RISE = 26,
	SPIN = -40,
	-- Under this much of its size the slot is not drawn.
	GONE = 0.02,
})
-- What a gun arriving does to its picture and its slot. The picture grows (its shadow falls further with it) and
-- swings in its own plane, a damped swing that dies inside the gesture; the slot is knocked down the way the bought
-- gun came in and comes back, a light crosses its face, and its white frame throws a copy of itself outward.
local Knock = table.freeze({
	SWAP_POP = 0.14,
	SWAP_SPIN = 9,
	LAND_POP = 0.3,
	LAND_SPIN = 16,
	LAND_DIP = 9,
	SHEEN_SECONDS = 0.45,
	ECHO_SECONDS = 0.4,
	ECHO_REACH = 22,
	ECHO_TRANSPARENCY = 0.25,
})
-- A price leaving the Gold counter (Hotbar.Spend): its text and how far it rises.
local SPEND_TEXT = 34
local SPEND_RISE = 40
local HELD = Color3.fromRGB(110, 74, 204)

local Hotbar = {}

-- Where the Gold counter's top sits above the screen's bottom edge, for anything that must stay clear of it.
Hotbar.HEIGHT = Gold.HEIGHT
-- The middle of the Gold count's top edge, the gun's slot's centre and the size and lean of the gun's picture in it,
-- for what flies to them.
Hotbar.MONEY_TOP = Gold.COUNT_TOP
-- GUN_SLOT is where it stands alone; with bought abilities after it the row moves it left (GunSlotAt).
Hotbar.GUN_SLOT = UDim2.new(0.5, 0, 1, -Layout.SLOTS_BOTTOM - Layout.SLOT / 2)
Hotbar.GUN_SIZE = Layout.SLOT
Hotbar.GUN_PICTURE = Layout.SLOT * Layout.GUN_SHARE
Hotbar.GUN_TILT = Layout.GUN_TILT
-- The bought abilities' slots after the gun's (mounted in a root of their own: they move on their own clock).
Hotbar.Charges = Charges
-- The middle of the first-person health bar, for what flies to it.
Hotbar.HEALTH = UDim2.new(0.5, 0, 1, -(Hotbar.HEIGHT + Layout.HEALTH_GAP + Layout.HEALTH_HEIGHT / 2))

-- The gun's slot's middle with `count` bought abilities after it, the row at rest.
function Hotbar.GunSlotAt(count: number): UDim2
	return Hotbar.GUN_SLOT + UDim2.fromOffset(Charges.GunOffset(count, Layout.SLOT), 0)
end

-- A price leaving the Gold counter as it drops by it, for the show of a buy. `since` is the seconds since
-- that buy, `price` its Gold and `seconds` how long the price takes to go.
function Hotbar.Spend(since: () -> number, price: () -> number, seconds: number): Frame
	local progress = function(): number
		return Motion.Progress(since(), 0, seconds)
	end

	return Lettered.Words({
		Name = "Spend",
		Text = function()
			return `-${Components.Commas(price())}`
		end,
		Size = SPEND_TEXT,
		Color = Palette.Gold,
		IsLeaning = true,
		-- Slams off the counter as the buy lands.
		Clock = since,
		SlamAt = function()
			return 0
		end,
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 2,
		Visible = function()
			local t = since()
			return t >= 0 and t < seconds
		end,
		Position = function()
			return Hotbar.MONEY_TOP
				+ UDim2.fromOffset(0, -SPEND_TEXT / 2 - math.round(SPEND_RISE * Motion.Decelerate(progress())))
		end,
		TextTransparency = function()
			return Motion.Accelerate(math.clamp(progress() * 2 - 1, 0, 1))
		end,
	})
end

-- ============================== Health (first person) ==============================

local function healthBar(state: Types.THudState): Frame
	vide.effect(function()
		hudLine.Raised = if state.IsFirstPerson() then Layout.HEALTH_GAP + Layout.HEALTH_HEIGHT else 0
	end)

	return HealthBar.Build(state, {
		Name = "Health",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = Hotbar.HEALTH,
		Size = UDim2.fromOffset(Layout.HEALTH_WIDTH, Layout.HEALTH_HEIGHT),
		Visible = state.IsFirstPerson,
	})
end

-- ============================== The gun's slot ==============================

local function gunSlot(state: Types.THudState): Frame
	local weapon = state.Weapon

	-- The gestures' clocks, derived so that a frame which does not move them redraws nothing here: state.Now ticks
	-- for every gesture on the HUD, and all of these hold one value at rest.
	-- 0 to 1 through a swap of the gun in hand; 1 at rest.
	local swapped = derive(function(): number
		return Motion.Progress(state.Now(), state.GunAt(), SWAP_SECONDS)
	end)
	-- Seconds since the bought gun landed: negative while it is in the air, huge at rest.
	local landedFor = derive(function(): number
		return weapon.Clock() - weapon.LandAt()
	end)
	-- The bought gun is in the air: the slot keeps its place, empty.
	local isAwaiting = derive(function(): boolean
		local now = weapon.Clock()
		return now >= weapon.BoughtAt() and now < weapon.LandAt()
	end)

	-- The gun last held stays in the slot after it is put away, so it shrinks out of the row with the slot instead of
	-- vanishing as the slot starts to leave. A derive passes on only a change, so the gun going away copies nothing.
	local lastGun: TData.TGun? = nil
	local shown = derive(function(): TData.TGun?
		local held = state.Gun()
		if held then lastGun = held end
		return lastGun
	end)

	-- 0 out of the row, 1 in it, past 1 for a moment on the way in.
	local presence = Hand.Spring(function(): number
		return if state.Gun() ~= nil or isAwaiting() then 1 else 0
	end, Arrive.PERIOD, Arrive.DAMPING)
	-- The row it leads, laid out for the bought abilities after it, and its dip as that row is pushed.
	local spread = Charges.Spread(state)
	local flinch = Charges.Flinch(state)

	-- 0 to 1 over `seconds` from the landing; 0 while the gun is in the air, 1 at rest.
	local landing = function(seconds: number): number
		return math.clamp(landedFor() / seconds, 0, 1)
	end

	-- 1 as the gun is swapped or a bought one lands, fading; 0 at rest, and before the landing.
	local swap = function(): number
		local k = 1 - swapped()
		return k * k
	end

	local landed = function(): number
		local t = landing(LAND_SECONDS)
		if t <= 0 then return 0 end
		return (1 - t) * (1 - t)
	end

	-- Anchored at its centre, so it grows and is punched from the middle.
	return Components.Card({
		Accent = HELD,
		Tint = 0.45,
		GlowTransparency = function()
			return 0.7 - math.max(0.3 * swap(), 0.6 * landed())
		end,
	}, {
		Name = "GunSlot",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(Layout.SLOT, Layout.SLOT),
		Visible = function()
			return presence() > Arrive.GONE
		end,
		Position = function()
			local rise = Arrive.RISE * (1 - presence())
			local dip = Knock.LAND_DIP * math.sin(landing(LAND_SECONDS) * math.pi * 2) * landed()
			local y = math.round(rise + dip + flinch())
			return Hotbar.GUN_SLOT + UDim2.fromOffset(Charges.GunOffset(spread(), Layout.SLOT), y)
		end,
		create("UIScale")({
			Scale = function()
				return math.max(presence(), 0) * (1 + 0.1 * swap() + LAND_PUNCH * landed())
			end,
		}),
		SlotFrame.Round(Layout.HELD_OUTSET, 0.09, { Name = "Held" }),
		SlotFrame.Round(function()
			return Layout.HELD_OUTSET + Knock.ECHO_REACH * Motion.Decelerate(landing(Knock.ECHO_SECONDS))
		end, function()
			return Motion.Lerp(Knock.ECHO_TRANSPARENCY, 1, landing(Knock.ECHO_SECONDS))
		end, {
			Name = "Echo",
			Visible = function()
				local t = landing(Knock.ECHO_SECONDS)
				return t > 0 and t < 1
			end,
		}),
		-- Its render (no ViewportFrame), leaned along the slot and as big as the leaned fit makes it.
		GunPicture.Gun(shown, {
			Lean = -Layout.GUN_TILT,
			Rotation = function()
				return Arrive.SPIN * (1 - presence())
					+ Knock.SWAP_SPIN * Motion.Swing(swapped())
					+ Knock.LAND_SPIN * Motion.Swing(landing(LAND_SECONDS))
			end,
			Transparency = function()
				return if isAwaiting() then 1 else 0
			end,
			Even = true,
			Rim = GunPicture.DARK_RIM,
		}, {
			Name = "Gun",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(Layout.GUN_SHARE, Layout.GUN_SHARE),
			ZIndex = 2,
			create("UIScale")({
				Scale = function()
					return 1 + Knock.SWAP_POP * swap() + Knock.LAND_POP * landed()
				end,
			}),
		}),
		Components.KeyBadge(state.Keys.Gun, Layout.KEY_SIZE, {
			Position = UDim2.fromOffset(Layout.KEY, Layout.KEY),
			ZIndex = 3,
			-- A pad turns the slots with its shoulders, not a key per slot; a touch screen taps them.
			Visible = function()
				return not Pad.IsActive() and not Pad.IsTouch() and state.Keys.Gun() ~= nil
			end,
		}),
		Components.Sheen(function()
			local land = landing(Knock.SHEEN_SECONDS)
			return if land < 1 then land else swapped()
		end, 4),
		create("Frame")({
			Name = "Flash",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			ZIndex = 4,
			BackgroundTransparency = function()
				return 1 - math.max(0.5 * swap(), LAND_FLASH * landed())
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		}),
	})
end

-- LB and RB either side of the row, on a pad while the row holds something.
local function shoulders(state: Types.THudState): { Frame }
	local reach = Layout.SLOT / 2 + Layout.SHOULDER_GAP + Layout.SHOULDER_SIZE / 2
	local list = {}
	for index, key in { state.PadKeys.Previous, state.PadKeys.Next } do
		local side = if index == 1 then -1 else 1
		list[index] = Components.PadGlyph(key, Layout.SHOULDER_SIZE, {
			Name = if index == 1 then "Previous" else "Next",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = Hotbar.GUN_SLOT + UDim2.fromOffset(side * reach, 0),
			-- RB casts the first bought ability while there is one, standing where the right shoulder's glyph would.
			Visible = function()
				return Pad.IsActive() and state.Gun() ~= nil and #state.Charges.Abilities() == 0
			end,
		})
	end

	return list
end

function Hotbar.Build(state: Types.THudState): Frame
	return create("Frame")({
		Name = "Hotbar",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = function()
			return state.Phase() ~= "Ended"
		end,
		gunSlot(state),
		shoulders(state),
		healthBar(state),
	})
end

return Hotbar
