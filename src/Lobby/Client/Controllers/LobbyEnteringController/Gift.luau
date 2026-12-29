--!nonstrict
-- What waits behind the tutorial's results, over the button that leads to it: GOOBER's gun slams down on a burst card,
-- FREE WEAPON across its top edge, and the button under it says GET IT (Stats). Of 190 new players back from the tutorial
-- 24 left on these results, half of them over 11 s in, with nothing on them but LOBBY to say what came next (2026-12-29).
--
-- The press strikes the card once more, and the results go. Left alone, the button fills with light over its last seconds
-- and presses itself (init's `lead`).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BurstCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BurstCard)
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Sentence = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Sentence)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local TData = require(ReplicatedStorage.Types.TData)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette

-- Px at 1080, on the card, which is as wide as the column it closes.
local Layout = table.freeze({
	HEIGHT = 128,
	PICTURE = 158,
	PICTURE_AT = Vector2.new(84, 60),
	-- Clear of the picture at its pop.
	HEADER_AT = Vector2.new(176, 0),
	WORDS_X = 174,
	WORDS_RIGHT = 18,
	NAME_Y = 56,
	NAME_TEXT = 42,
	LINE_Y = 96,
	LINE_TEXT = 22,
	-- The light filling the button: its front, brighter than what is behind it.
	FRONT = 26,
})

local Timing = table.freeze({
	-- The button's face struck white as it is pressed.
	FLASH = 0.24,
})

-- It throws as an Epic does, whatever the gun's own rarity: it is the first one they are ever given.
local POWER = ERarities.Epic
local CHARGE = 0.2
local CHARGE_FRONT = 0.7
local FLASH = 0.8

local Gift = {}

-- When it comes down at the soonest, in seconds after the screen goes up (with the cards dealt, a beat before the button
-- lands), and at the latest, its pictures in or not: a phone still loading the lobby showed the card with no gun on it.
Gift.COMES = 0.95
Gift.LATEST = 6
-- From there, its strike.
Gift.FALL = BurstCard.Timing.FALL
-- What it draws, to be held ready (UI/HeldPictures), and px a side of a whole page of them at the size it draws it.
Gift.PAGE = 4 * Layout.PICTURE

function Gift.PicturesOf(gun: TData.TGun): { string }
	return { Icons.Pictures[gun.Icon].Image, Icons.SHOWCASE, Icons.Pictures[EIcons.Arrow].Image }
end

-- Whether the results lead to a gift: the tutorial's own, with one still to be had.
function Gift.IsLed(state: Types.TState): boolean
	local record = state.Record()
	return record ~= nil and record.TutorialGold ~= nil and state.Gift() ~= nil
end

-- Built once it is due (`state.GiftAt`).
function Gift.Build(state: Types.TState, width: number, props: { [any]: any }): Frame
	-- The close stamps ToggledAt again: the burst goes on from when it came.
	local openedAt = state.ToggledAt()
	local cameAt = derive(function(): number
		if state.IsOpen() then openedAt = state.ToggledAt() end
		return openedAt + state.GiftAt()
	end)
	local function accent(): Color3
		local gun = state.Gift()
		return (Theme.Rarities[if gun then gun.Rarity else "Common"] or Theme.Rarities.Common).Accent
	end
	local room = width - Layout.WORDS_X - Layout.WORDS_RIGHT

	local burst: BurstCard.TBurst = {
		Clock = state.Now,
		At = cameAt,
		Fall = function(): number
			return Gift.FALL
		end,
		StrikeAt = derive(function(): number
			local takenAt = state.TakenAt()
			return if takenAt < math.huge then takenAt else cameAt() + Gift.FALL
		end),
		Accent = accent,
		Power = POWER,
		Picture = Layout.PICTURE,
		PictureAt = Layout.PICTURE_AT,
	}

	return create("Frame")({
		Name = "Gift",
		Size = UDim2.fromOffset(width, Layout.HEIGHT),
		BackgroundTransparency = 1,
		props,
		create("Frame")({
			Name = "Dipped",
			Position = function()
				return UDim2.fromOffset(0, math.round(BurstCard.Dip(burst)))
			end,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			BurstCard.Build({
				Name = "GiftCard",
				Burst = burst,
				Size = Vector2.new(width, Layout.HEIGHT),
				LeaveAt = function(): number
					return if state.IsOpen() then math.huge else state.ToggledAt() - cameAt()
				end,
				LeaveSeconds = function(): number
					return ScreenMotion.Timing.OUT
				end,
				HeaderAt = Layout.HEADER_AT,
				Header = {
					Text = function(): string
						return "FREE WEAPON"
					end,
					Accent = function(): Color3
						return Palette.Gold
					end,
					IsInk = function(): boolean
						return true
					end,
				},
				Content = function(fade: () -> number)
					return GunPicture.Gun(state.Gift, {
						Rotation = GunPicture.CARD_TILT,
						Transparency = fade,
					}, {
						Name = "Gun",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.fromScale(1, 1),
						ZIndex = 2,
					})
				end,
				Words = function(slid)
					local nameSlide, nameFade = slid(0)
					local lineSlide, lineFade = slid(1)
					return {
						Lettered.Words({
							Name = "Name",
							AnchorPoint = Vector2.new(0, 0.5),
							Position = function()
								return UDim2.fromOffset(Layout.WORDS_X + nameSlide(), Layout.NAME_Y)
							end,
							Size = Layout.NAME_TEXT,
							Color = accent,
							MaxWidth = room,
							TextXAlignment = Enum.TextXAlignment.Left,
							TextTransparency = nameFade,
							ZIndex = 4,
							Text = function(): string
								local gun = state.Gift()
								return if gun then string.upper(gun.Name) else ""
							end,
						}),
						create("TextLabel")({
							Name = "Line",
							Sentence.Props,
							AnchorPoint = Vector2.new(0, 0.5),
							Position = function()
								return UDim2.fromOffset(Layout.WORDS_X + lineSlide(), Layout.LINE_Y)
							end,
							Size = UDim2.fromOffset(room, 2 * Layout.LINE_TEXT + 4),
							TextSize = Layout.LINE_TEXT,
							TextTransparency = lineFade,
							Text = function(): string
								return Translate.T("GOOBER's gift to you")
							end,
							ZIndex = 4,
						}),
					}
				end,
			}),
		}),
	}) :: Frame
end

-- The light on the button, under its words: filling it from its left as it is about to press itself (`state.Charge`), and
-- the whole face struck white as it is pressed.
function Gift.Charge(state: Types.TState, zIndex: number): Frame
	local charge = state.Charge
	local isTaken = derive(function(): boolean
		return state.TakenAt() < math.huge
	end)
	local struck = derive(function(): number
		return if isTaken() then BurstCard.Struck(state.Now(), state.TakenAt(), Timing.FLASH) else 0
	end)
	return create("Frame")({
		Name = "Charge",
		Size = function()
			return UDim2.fromScale(if isTaken() then 1 else Motion.Lerp(0.02, 1, charge()), 1)
		end,
		BackgroundColor3 = Palette.White,
		BackgroundTransparency = function()
			return 1 - (if isTaken() then FLASH * struck() else CHARGE)
		end,
		BorderSizePixel = 0,
		Visible = function()
			return if isTaken() then struck() > 0 else charge() > 0
		end,
		ZIndex = zIndex,
		create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
		create("Frame")({
			Name = "Front",
			Visible = function()
				return not isTaken()
			end,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0, Layout.FRONT, 1, 0),
			BackgroundColor3 = Palette.White,
			BackgroundTransparency = 1 - CHARGE_FRONT,
			BorderSizePixel = 0,
			create("UIGradient")({ Transparency = NumberSequence.new(1, 0) }),
		}),
	}) :: Frame
end

return Gift
