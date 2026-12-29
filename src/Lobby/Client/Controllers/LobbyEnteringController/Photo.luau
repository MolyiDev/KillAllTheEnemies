-- The squad's old photo on the tutorial's results, with them in it, theirs to share (UI/PhotoOffer): at the bottom
-- left, the stats column's mirror, its button across from LOBBY.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local PhotoOffer = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PhotoOffer)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local Types = require(script.Parent.Types)

-- Px at 1080, from the screen's left. The button's middle is LOBBY's (Stats' LOBBY_Y and LOBBY_HEIGHT); on a touch
-- screen it all stands over Roblox's thumbstick, as OffBoards does.
local Layout = table.freeze({
	LEFT = 40,
	WIDTH = 437,
	TILT = -4,
	BOTTOM = 996,
	TOUCH_BOTTOM = 800,
})

local Photo = {}

Photo.WIDTH = Layout.WIDTH

-- When it lands at the soonest, in seconds after the screen went up: with the first cards, so there is time to share it
-- (the user, 2026-12-29).
Photo.LANDS_AT = 0.6

function Photo.Build(state: Types.TState, clock: Types.TClock, actions: Types.TActions): Frame
	local x = Layout.LEFT + PhotoOffer.BoxOf(Layout.WIDTH, Layout.TILT).X / 2

	return vide.create("Frame")({
		Name = "Photo",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 3,
		vide.show(function()
			return state.Figure() ~= nil
		end, function()
			return PhotoOffer.Build({
				Foot = function(): Vector2
					return Vector2.new(x, if Pad.IsTouch() then Layout.TOUCH_BOTTOM else Layout.BOTTOM)
				end,
				Width = Layout.WIDTH,
				Tilt = Layout.TILT,
				IsOpen = state.IsOpen,
				Elapsed = clock.Elapsed,
				LandsAt = vide.untrack(state.PhotoAt),
				Figure = vide.untrack(state.Figure) :: Model,
				MayShare = state.MayShare,
				Activated = actions.OpenPicker,
			})
		end),
	}) :: Frame
end

function Photo.Score(state: Types.TState, score: uiSounds.TScore)
	score.Add(state.PhotoAt, function()
		uiSounds.Play("Deal")
	end)
end

return Photo
