--!nonstrict
-- A difficulty of the run's mission opened by the boss just killed (Achievements.DifficultyOpened), on the big notice
-- (StruckCard), which says whose it is, as each mission has its own: its
-- skull comes in dark under a padlock that strains, and the strike knocks the padlock off and lights the skull.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local DifficultyLook = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.DifficultyLook)
local PrizeParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PrizeParts)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local StruckCard = require(script.Parent.StruckCard)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette

-- Shares of the emblem's side, and the strip's gap in px at 1080.
local Look = table.freeze({
	SKULL = 0.98,
	PADLOCK = 0.56,
	PADLOCK_Y = 0.54,
	-- The skull under the lock.
	LOCKED = Color3.fromRGB(92, 80, 124),
	GAP = 8,
})
-- The padlock strains for its last STRAIN seconds, then is thrown (px a second) and falls, turning, for LIFE.
local Lock = table.freeze({
	STRAIN = 0.36,
	STRAIN_DEGREES = 11,
	THROW = Vector2.new(250, -430),
	FALL = 1500,
	SPIN = 420,
	LIFE = 0.75,
})

-- How much each throws as it opens, as a rarity's.
local POWERS: { [string]: number } = table.freeze({
	Hard = ERarities.Epic,
	Nightmare = ERarities.Legendary,
	Hell = ERarities.Mythic,
})

local DifficultyToast = {}

local function padlock(moment: StruckCard.TMoment): ImageLabel
	return Components.Picture(EIcons.Lock, {
		Name = "Padlock",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local t = math.max(moment.Since(), 0)
			return UDim2.new(
				0.5,
				math.round(Lock.THROW.X * t),
				Look.PADLOCK_Y,
				math.round(Lock.THROW.Y * t + Lock.FALL * t * t)
			)
		end,
		Size = Components.PictureBox(math.round(StruckCard.EMBLEM * Look.PADLOCK)),
		Rotation = function()
			local t = moment.Since()
			if t >= 0 then return Lock.SPIN * t end
			local strain = math.clamp(1 + t / Lock.STRAIN, 0, 1)
			return Lock.STRAIN_DEGREES * strain * math.sin(strain * math.pi * 6)
		end,
		ImageTransparency = function()
			return math.clamp((moment.Since() / Lock.LIFE - 0.5) / 0.5, 0, 1)
		end,
		Visible = function()
			return moment.Since() < Lock.LIFE
		end,
		ZIndex = 3,
	})
end

-- The notice's card for a difficulty (its place in MapsCore.DIFFICULTIES), up while `isMine` says the notice is of one.
function DifficultyToast.Build(state: Types.THudState, isMine: () -> boolean): Frame
	local index = derive(function(): number?
		local id = state.Order.Id()
		return if isMine() and MapsCore.DIFFICULTIES[id] then id else nil
	end)
	local difficulty = derive(function(): string
		return MapsCore.DIFFICULTIES[index() or 1]
	end)

	local function prizesText(): string
		return Translate.F("PRIZES x{scale}", { scale = MissionsCore.PRIZE_SCALES[index() or 1] })
	end

	return StruckCard.Build(state, {
		Name = "DifficultyToast",
		IsMine = function(): boolean
			return index() ~= nil
		end,
		Accent = function(): Color3
			return DifficultyLook.COLORS[difficulty()]
		end,
		Header = function(): string
			return Translate.T("UNLOCKED")
		end,
		HeaderKind = function(): string
			local mission = MissionsCore.Of(state.Mission.Id())
			if not mission then return Translate.T("NEW DIFFICULTY") end
			return Translate.F("ON {mission}", { mission = Translate.T(mission.Short) })
		end,
		-- Ink on gold, white on the others.
		IsInk = function(): boolean
			return difficulty() == "Hard"
		end,
		Title = function(): string
			return string.upper(difficulty())
		end,
		Sound = { "UI.Shared", "Stamp" },
		Emblem = function(moment: StruckCard.TMoment)
			return {
				Components.Picture(function(): string
					return DifficultyLook.PICTURES[difficulty()]
				end, {
					Name = "Skull",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = Components.PictureBox(math.round(StruckCard.EMBLEM * Look.SKULL)),
					ImageColor3 = function()
						return if moment.IsStruck() then Palette.White else Look.LOCKED
					end,
					ZIndex = 2,
				}),
				padlock(moment),
			}
		end,
		-- The harder, the more.
		Power = function(): number
			return POWERS[difficulty()] or ERarities.Rare
		end,
		StripWidth = function(): number
			return Components.PictureBox(StruckCard.STRIP_ITEM).X.Offset
				+ Look.GAP
				+ TextFit.Width(prizesText(), StruckCard.STRIP_TEXT)
		end,
		-- What a harder one is for: the cards' own words in the lobby.
		Strip = function(flash: (order: number) -> number)
			return create("Frame")({
				Name = "Prizes",
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, StruckCard.STRIP_HEIGHT),
				BackgroundTransparency = 1,
				ZIndex = 5,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, Look.GAP),
				}),
				Components.Picture(EIcons.Gem, {
					Name = "Gem",
					LayoutOrder = 1,
					Size = Components.PictureBox(StruckCard.STRIP_ITEM),
					ZIndex = 5,
				}),
				create("TextLabel")({
					Name = "Words",
					LayoutOrder = 2,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromScale(0, 1),
					BackgroundTransparency = 1,
					FontFace = Theme.Font.Display,
					TextSize = StruckCard.STRIP_TEXT,
					TextColor3 = function()
						return Palette.Gold:Lerp(Palette.White, PrizeParts.FLASH_WHITE * flash(1))
					end,
					AutoLocalize = false,
					Text = prizesText,
					ZIndex = 5,
				}),
			})
		end,
	})
end

return DifficultyToast
