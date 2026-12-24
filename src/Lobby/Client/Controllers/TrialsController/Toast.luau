--!nonstrict
-- A free trial the player may start, told on a toast in the surprise gift's place on the right, the gift's sibling
-- (UI/ToastParts' Offer: one up at a time): a card in the offer's colour under FREE TRIAL, the offer's picture breaking
-- out of it, "Try <offer> for free!", TRY and how long it lasts, and an X. Nothing is decided here: the controller opens
-- the offer.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BurstCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BurstCard)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local ToastParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ToastParts)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local derive = vide.derive
local Palette = Theme.Palette

-- Px at 1080, and the seconds the light takes across TRY.
local TRY_WIDTH = 124
local CALL_SECONDS = 0.7

local Toast = {}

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
	return ToastParts.Offer({
		Name = "TrialToast",
		State = state,
		Taken = "Try",
		Press = actions.Try,
		Close = actions.Close,
		CallAt = state.CallAt,
		CallSeconds = CALL_SECONDS,
		Accent = derive(function(): Color3
			local look = state.Look()
			return if look then look.Accent else Palette.Gold
		end),
		Header = "FREE TRIAL",
		HeaderAccent = Palette.Gold,
		Content = function(fade: () -> number)
			return BurstCard.Icon(function(): string
				local look = state.Look()
				return if look then look.Picture else EIcons.Stopwatch
			end, fade)
		end,
		Line = derive(function(): string
			local look = state.Look()
			return Translate.F("Try {offer} for free!", { offer = if look then look.Title else "" })
		end),
		Button = "TRY",
		ButtonWidth = TRY_WIDTH,
		PayIcon = EIcons.Stopwatch,
		PayText = function(): string
			local look = state.Look()
			return Translate.F("{hours} HOURS", { hours = if look then look.Hours else 0 })
		end,
		PayColor = Palette.Gold,
	})
end

return Toast
