--!nonstrict
-- An emote just won, told on a toast in the surprise gift's place on the right, one of its family (UI/ToastParts' Offer:
-- one up at a time): a card in its rarity's colour under NEW EMOTE, its picture striking it as hard as it is rare, whose
-- it is now, TRY IT, and an X. Nothing is decided here: the controller opens the locker on it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BurstCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BurstCard)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local ToastParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ToastParts)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local TData = require(ReplicatedStorage.Types.TData)

local derive = vide.derive
local Palette = Theme.Palette

-- Px at 1080, and the seconds the light takes across TRY IT.
local TRY_WIDTH = 156
local CALL_SECONDS = 0.7

local Toast = {}

Toast.ARRIVE_SECONDS = ToastParts.OFFER_ARRIVE
Toast.LEAVE_SECONDS = ToastParts.LEAVE_SECONDS
Toast.CALL_SECONDS = CALL_SECONDS
-- The picture lands this long after the toast starts coming in: the controller sounds it then.
Toast.STAMP_SECONDS = ToastParts.OFFER_STRIKE
Toast.LAPSE_SECONDS = ToastParts.Timing.LAPSE
-- The highest the toast reaches on the 1080 page, for what shares the right of the screen with it (the player list).
Toast.TOP = ToastParts.OFFER_TOP
Toast.PAD_KEY = ToastParts.PAD_KEY

function Toast.Build(state: Types.TToastState, actions: Types.TToastActions): ScreenGui
	local emote = derive(function(): TData.TEmote?
		return DataCore.Emotes.ById[state.Emote()]
	end)
	local rarity = derive(function(): string
		local current = emote()
		return if current then current.Rarity else "Common"
	end)

	return ToastParts.Offer({
		Name = "EmoteToast",
		State = state,
		Taken = "Try",
		Press = actions.Try,
		Close = actions.Close,
		CallAt = state.CallAt,
		CallSeconds = CALL_SECONDS,
		Accent = derive(function(): Color3
			return Theme.Rarities[rarity()].Accent
		end),
		Power = function(): number
			return ERarities[rarity()]
		end,
		Header = "NEW EMOTE",
		HeaderAccent = Palette.Gold,
		Content = function(fade: () -> number)
			return BurstCard.Icon(function(): string
				local current = emote()
				return if current then current.Icon else EIcons.DapUp
			end, fade)
		end,
		Line = derive(function(): string
			local current = emote()
			return Translate.F(
				"{emote} is yours to play!",
				{ emote = if current then Translate.T(current.Title) else "" }
			)
		end),
		Button = "TRY IT",
		ButtonWidth = TRY_WIDTH,
	})
end

return Toast
