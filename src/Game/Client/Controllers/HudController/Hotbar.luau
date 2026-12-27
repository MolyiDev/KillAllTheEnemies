--!nonstrict
-- The bottom of the HUD: the bought abilities' row (Charges, mounted in a root of its own) under the Gold counter
-- (Gold, mounted in the live layer), and the health bar first person shows in the bottom left corner, where the
-- overhead bar cannot be seen. The gun has no slot: it is seen in hand, and nothing here is ever equipped.
local StarterPlayer = game:GetService("StarterPlayer")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Charges = require(script.Parent.Charges)
local Gold = require(script.Parent.Gold)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local PlayerBar = require(script.Parent.PlayerBar)
local Types = require(script.Parent.Types)

local create = vide.create
local Palette = Theme.Palette

-- First person's health bar at 1080: the overhead bar (PlayerBar), drawn bigger, at one length whatever the max
-- health. Its left edge is the UPGRADES column's, and it lies along the screen's bottom, low enough to clear a phone's
-- thumbstick at rest (which ends 56 over the bottom).
local Health = table.freeze({
	LEFT = 40,
	BOTTOM = 16,
	WIDTH = 400,
	HEIGHT = 36,
})
-- A price leaving the Gold counter (Hotbar.Spend): its text and how far it rises.
local SPEND_TEXT = 34
local SPEND_RISE = 40

local Hotbar = {}

-- The bought abilities' slots (mounted in a root of their own: they move on their own clock).
Hotbar.Charges = Charges
-- First person's health bar: its size, and its middle for what flies to it.
Hotbar.HEALTH_SIZE = Vector2.new(Health.WIDTH, Health.HEIGHT)
Hotbar.HEALTH = UDim2.new(0, Health.LEFT + Health.WIDTH / 2, 1, -Health.BOTTOM - Health.HEIGHT / 2)

-- A price leaving the Gold counter as it drops by it, for the show of a buy. `since` is the seconds since that buy,
-- `price` its Gold and `seconds` how long the price takes to go.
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
			return Gold.CountTop()
				+ UDim2.fromOffset(0, -SPEND_TEXT / 2 - math.round(SPEND_RISE * Motion.Decelerate(progress())))
		end,
		TextTransparency = function()
			return Motion.Accelerate(math.clamp(progress() * 2 - 1, 0, 1))
		end,
	})
end

function Hotbar.Build(state: Types.THudState): Frame
	return create("Frame")({
		Name = "Hotbar",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = function()
			return state.Phase() ~= "Ended"
		end,
		PlayerBar.Own(state, Health.WIDTH, Health.HEIGHT, state.IsFirstPerson, {
			Name = "Health",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = Hotbar.HEALTH,
			Visible = state.IsFirstPerson,
		}),
	})
end

return Hotbar
