--!nonstrict
-- What comes next for them, on the WELCOME BACK screen: the weapon their Gems nearly pay for, its bar running up with
-- the gift's as it is taken; with none close, their next level and what it pays.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local PrizeParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PrizeParts)
local SegmentBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.SegmentBar)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local LevelRewardsCore = require(ReplicatedStorage.Shared.Core.LevelRewardsCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local Pieces = require(script.Parent.Pieces)
local Timing = require(script.Parent.Timing)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local Taken = Timing.Taken
local CENTRE = Vector2.new(0.5, 0.5)

-- The guns' standard box (GunPicture.FIT), which every gun is fitted whole inside, long or tall: how much of the card's
-- height it takes beside the words, and over them.
local BESIDE = 0.86
local OVER = 0.54
-- Px over the tall card's picture: the box has air of its own round the gun.
local OVER_TOP = 10
local NAME = 38
local LINE = 24

local Goal = {}

-- The card, its middle at `center`: the picture over its name and bar where `isTall`, else beside them.
function Goal.Build(
	view: Types.TView,
	open: () -> number,
	taken: () -> number,
	center: Vector2,
	size: Vector2,
	isTall: boolean
): Frame
	local gun = view.Gun
	local fit = GunPicture.FIT
	local boxHeight = math.round(size.Y * (if isTall then OVER else BESIDE))
	local box = Vector2.new(math.round(boxHeight * fit.X / fit.Y), boxHeight)
	local left = if isTall then 32 else box.X + 74
	local top = if isTall then size.Y - 62 else math.round(size.Y / 2) + 9
	local pictureAt = if isTall
		then Vector2.new(size.X / 2, OVER_TOP + box.Y / 2)
		else Vector2.new(40 + box.X / 2, size.Y / 2 + 4)
	local barWidth = size.X - left - 32

	local gift = 0
	for _, prize in view.Prizes do
		if prize.Kind == "Gems" then
			gift += prize.Amount
		end
	end
	-- The bar's whole and how full it is: Gems to the gun's price, or XP into the level.
	local whole = if gun then gun.Price else PrizesCore.XpOf(view.Level)
	local from = if gun then view.Gems else view.Xp
	local to = if gun then math.min(view.Gems + gift, whole) else from
	local shown = derive(function(): number
		if to == from then return from end
		return from + (to - from) * Motion.Out(Progress(taken(), Taken.FILL, Taken.FILL_SECONDS))
	end)
	local lit = derive(function(): number
		return if gun then Timing.Struck(taken(), Taken.FILL + 0.5 * Taken.FILL_SECONDS, 0.45) else 0
	end)
	local isFull = derive(function(): boolean
		return shown() >= whole
	end)
	-- Gems are still missing for the gun.
	local function isShort(): boolean
		return gun ~= nil and not isFull()
	end
	local reward = LevelRewardsCore.RewardAt(view.Level + 1, "Free", false)

	local picture = if gun
		then GunPicture.Gun(function()
			return gun
		end, { Lean = GunPicture.FIT_LEAN, Fit = fit, Even = true }, {
			Name = "Gun",
			AnchorPoint = CENTRE,
			Position = UDim2.fromOffset(pictureAt.X, pictureAt.Y),
			Size = UDim2.fromOffset(box.X, box.Y),
			ZIndex = 4,
			create("UIScale")({
				Scale = function()
					return 1 + 0.06 * lit()
				end,
			}),
		})
		else Components.Picture(PrizeParts.KINDS[reward[1].Kind].Picture, {
			Name = "Reward",
			AnchorPoint = CENTRE,
			Position = UDim2.fromOffset(pictureAt.X, pictureAt.Y),
			Size = Components.PictureBox(math.round(box.Y * 0.86)),
			ZIndex = 4,
		})

	return Pieces.WideCard({
		Name = "Goal",
		Accent = Palette.Violet,
		Tag = if gun then "ALMOST YOURS" else "COMING NEXT",
		Center = center,
		Size = size,
		Since = open,
		BornAt = Timing.Open.GOAL,
		ZIndex = 5,
		Content = {
			picture,
			Lettered.Words({
				Name = "Next",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(left, top - 29),
				Text = if gun
					then Translate.T(string.upper(gun.Name))
					else Translate.F("LEVEL {level}", { level = view.Level + 1 }),
				IsVerbatim = true,
				Size = NAME,
				Color = Palette.Violet,
				MaxWidth = barWidth,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 5,
			}),
			SegmentBar.Build({
				Width = barWidth,
				Now = taken,
				Of = function()
					return whole
				end,
				Count = shown,
				Goal = function(): number
					return if taken() >= Taken.FILL then to else from
				end,
				TimeOf = function()
					return nil
				end,
				FullAt = function(): number?
					return if isFull() and to > from then Taken.FILL + Taken.FILL_SECONDS else nil
				end,
				ZIndex = 4,
			}, { Position = UDim2.fromOffset(left, top) }),
			Lettered.Amount({
				Name = "Left",
				Lead = EIcons.Gem,
				HasLead = isShort,
				Before = "ONLY",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(left, top + 37),
				Text = function(): string
					if isFull() then return Translate.T("YOU CAN BUY IT NOW!") end
					local rest = Components.Commas(math.ceil(whole - shown()))
					if gun then return Translate.F("{gems} TO GO", { gems = rest }) end
					return Translate.F("ONLY {xp} XP TO GO", { xp = rest })
				end,
				Size = LINE,
				Color = function(): Color3
					return (if isFull() then Palette.Green else Palette.Gold):Lerp(Palette.White, 0.7 * lit())
				end,
				-- The Gem and the word before it take their room only while they show.
				MaxWidth = function(): number
					return if isShort() then barWidth - 6 * LINE else barWidth
				end,
				ZIndex = 4,
			}),
		},
	})
end

return table.freeze(Goal)
