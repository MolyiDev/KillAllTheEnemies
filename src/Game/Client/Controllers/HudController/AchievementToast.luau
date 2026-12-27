--!nonstrict
-- An achievement finished in the match (Achievements.Completed), its prizes waiting in ORDERS, on the big notice
-- (StruckCard): its medal comes in still a blank and is struck, lit in its rarity's colour. No stamp: the medal is the
-- stamp.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Medal = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Medal)
local PrizeParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PrizeParts)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local AchievementsCore = require(ReplicatedStorage.GlobalShared.Core.AchievementsCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local saidWords = require(script.Parent.Parent.Parent.Utils.saidWords)
local StruckCard = require(script.Parent.StruckCard)
local Types = require(script.Parent.Types)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)

local derive = vide.derive

local NO_PRIZES: { PrizesCore.TPrize } = table.freeze({})

local AchievementToast = {}

-- The notice's card for an achievement, up while `isMine` says the notice is of one.
function AchievementToast.Build(state: Types.THudState, isMine: () -> boolean): Frame
	local entry = derive(function(): AchievementsCore.TAchievement?
		return if isMine() then AchievementsCore.ById[state.Order.Id()] else nil
	end)
	local rarity = derive(function()
		local current = entry()
		return Theme.Rarities[if current then current.Rarity else "Common"]
	end)
	-- A Common medal is silver, as on the lobby's wall.
	local accent = derive(function(): Color3
		local look = rarity()
		return if look == Theme.Rarities.Common then Theme.Palette.Steel else look.Accent
	end)

	local prizes = derive(function(): { PrizesCore.TPrize }
		local current = entry()
		return if current then current.Prizes else NO_PRIZES
	end)
	-- One with a prize that has a name (an aura) can be longer than the widest card: it is drawn smaller.
	local stripWidth = derive(function(): number
		return PrizeParts.RowWidth(prizes(), StruckCard.STRIP_ITEM, StruckCard.STRIP_TEXT)
	end)
	local stripFit = derive(function(): number
		return math.min(1, StruckCard.STRIP_ROOM / math.max(stripWidth(), 1))
	end)

	return StruckCard.Build(state, {
		Name = "AchievementToast",
		IsMine = function(): boolean
			return entry() ~= nil
		end,
		Accent = accent,
		Header = function(): string
			return rarity().Text
		end,
		HeaderKind = function(): string
			local current = entry()
			-- Which title is told in the lobby, where its name is struck into it.
			return Translate.T(if current and current.GivesTitle then "ACHIEVEMENT + TITLE" else "ACHIEVEMENT")
		end,
		IsInk = function(): boolean
			return rarity().IsInk
		end,
		Title = function(): string
			local current = entry()
			if not current then return "" end
			-- A story scene has just landed the word itself: here, what it was for.
			return if saidWords.IsLately(current.Name) then current.Description else current.Title
		end,
		-- The strike the lobby's stage has.
		Sound = { "UI.Achievements", "Strike" },
		Emblem = function(moment: StruckCard.TMoment)
			return Medal.Build({
				Size = StruckCard.EMBLEM,
				Accent = accent,
				Picture = function(): string
					local current = entry()
					return if current then current.Picture else AchievementsCore.LIST[1].Picture
				end,
				Fill = function(): number
					return if moment.IsStruck() then 1 else 0.95 * moment.Rise()
				end,
				Flash = moment.Flash,
				Halo = function(): number
					return if moment.IsStruck() then 0.85 else 0
				end,
			}, {
				Position = UDim2.fromScale(0.5, 0.5),
			})
		end,
		Power = function(): number
			local current = entry()
			return ERarities[if current then current.Rarity else "Common"]
		end,
		StripWidth = function(): number
			return math.min(stripWidth(), StruckCard.STRIP_ROOM)
		end,
		Strip = function(flash: (order: number) -> number)
			return PrizeParts.Row({
				Prizes = prizes,
				Size = StruckCard.STRIP_ITEM,
				TextSize = StruckCard.STRIP_TEXT,
				Scale = stripFit,
				Flash = flash,
				ZIndex = 5,
			}, {
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, StruckCard.STRIP_HEIGHT),
			})
		end,
	})
end

return AchievementToast
