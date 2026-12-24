--!nonstrict
-- The surprise gift's toast on the right of the lobby (the HUD's rail has the left; UI/ToastParts' Offer: one up at a
-- time): a green card under SURPRISE GIFT, the friend standing out of their frame (or the gift's picture with none
-- named), their name, INVITE and what their first join pays, and an X. Nothing is decided here: the controller sends the
-- invite.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BurstCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BurstCard)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local ToastParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ToastParts)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local derive = vide.derive
local Palette = Theme.Palette

-- Px at 1080.
local INVITE_WIDTH = 152
local CALL_SECONDS = 0.7

local Toast = {}

-- Every gesture of its arrival is over by then, and its leaving; a call's light crosses INVITE in CALL_SECONDS.
Toast.ARRIVE_SECONDS = ToastParts.OFFER_ARRIVE
Toast.LEAVE_SECONDS = ToastParts.LEAVE_SECONDS
Toast.CALL_SECONDS = CALL_SECONDS
-- The picture lands this long after the toast starts coming in: the controller sounds the stamp then.
Toast.STAMP_SECONDS = ToastParts.OFFER_STRIKE
Toast.LAPSE_SECONDS = ToastParts.Timing.LAPSE
-- The highest the toast reaches on the 1080 page, for what shares the right of the screen with it (the player list).
Toast.TOP = ToastParts.OFFER_TOP
Toast.PAD_KEY = ToastParts.PAD_KEY

function Toast.Build(state: Types.TToastState, actions: Types.TToastActions): ScreenGui
	local friend = state.Friend

	return ToastParts.Offer({
		Name = "InviteGift",
		State = state,
		Taken = "Invite",
		Press = actions.Invite,
		Close = actions.Close,
		CallAt = state.CallAt,
		CallSeconds = CALL_SECONDS,
		Accent = function(): Color3
			return Palette.Green
		end,
		Header = "SURPRISE GIFT",
		HeaderAccent = Palette.Green,
		Content = function(fade: () -> number)
			return {
				ToastParts.Portrait({
					UserId = function(): number?
						local current = friend()
						return if current then current.UserId else nil
					end,
					Accent = Palette.Green,
					IsOnline = function(): boolean
						local current = friend()
						return current ~= nil and current.IsOnline
					end,
					Fade = fade,
				}),
				BurstCard.Icon(function(): string?
					return if friend() then nil else EIcons.InviteGift
				end, fade),
			}
		end,
		Line = derive(function(): string
			local current = friend()
			if not current then return Translate.T("Invite a friend to play!") end
			return Translate.F("Invite @{name} to play!", { name = current.Username })
		end),
		Button = "INVITE",
		ButtonWidth = INVITE_WIDTH,
		PayIcon = EIcons.Gem,
		PayText = function(): string
			return `+{Components.Commas(state.Gems())}`
		end,
		PayColor = Palette.White,
	})
end

return Toast
