--!nonstrict
-- An achievement finished in the match (Achievements.Completed), and already paid: the missions' notice (QuestToast) made
-- bigger and rarer, in the same corner and the same queue. Its card slides in with its medal still a blank, breaking out
-- of the card's end; the medal is struck, bursting out lit in its rarity's colour with rays turning behind it, a ring
-- and chips thrown off it, and the card takes the colour; its prizes flash after it. No stamp: the medal is the stamp.
--
-- It runs off the notice's own clock (state.Quest), so it waits under a boss's scene as a mission's does.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Medal = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Medal)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local PrizeParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PrizeParts)
local QuestLook = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.QuestLook)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local AchievementsCore = require(ReplicatedStorage.GlobalShared.Core.AchievementsCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

-- In px at 1080: the card's place (a mission's, its foot on the same line) and size, the medal's middle and width, and
-- the words from the card's top left.
local Layout = table.freeze({
	LEFT = 40,
	-- On a touch screen a mission's place is under the thumb on the stick: the card's middle stands this far left of
	-- the screen's, clear of the Gold counter, and past the stick wherever the screen is wide enough.
	TOUCH_FROM_MIDDLE = 470,
	TOP = 864,
	SIZE = Vector2.new(540, 136),
	MEDAL = Vector2.new(86, 68),
	MEDAL_SIZE = 168,
	RAYS = 430,
	WORDS_X = 188,
	KICKER_Y = 14,
	KICKER_TEXT = 21,
	TITLE_Y = 40,
	TITLE_SIZE = Vector2.new(336, 38),
	TITLE_TEXT = 36,
	STRIP_Y = 88,
	STRIP_HEIGHT = 34,
	STRIP_PAD = 12,
	PRIZE = 27,
})

-- Seconds from the card's start: in as a mission's, then the medal draws in over WIND and is struck at STRIKE.
local Timing = table.freeze({
	SLIDE = 0.34,
	STRIKE = 0.86,
	WIND = 0.14,
	DRAWN = 0.84,
	BURST = 1.42,
	SETTLE = 0.34,
	FLASH = 0.45,
	MARK = 0.2,
	RING = 0.55,
	RING_REACH = 84,
	RAYS_IN = 0.4,
	-- The rays stay this long after the strike, then go with no hurry.
	RAYS_STAY = 2.6,
	RAYS_OUT = 0.8,
	RAYS_TURN = 12,
	DIP = 6,
	DIP_SECONDS = 0.2,
	PRIZES_AFTER = 0.28,
	PRIZE_STEP = 0.1,
	PRIZE_FLASH = 0.35,
	LEAVE = 0.3,
	HOLD = 5.4,
	SHORT_HOLD = 3.2,
})
local AWAY = Layout.LEFT + Layout.SIZE.X + 80
local TOUCH_AWAY = 1200
local CHIPS = 16
local Chip = table.freeze({ SIZE_MIN = 7, SIZE_MAX = 14, SPEED = 900, DRAG = 4.2, FALL = 240, SPIN = 300, LIFE = 0.9 })
-- The card's colour until the strike, as a medal not earned hangs on the lobby's wall.
local LOCKED = Color3.fromRGB(96, 80, 152)
local NO_PRIZES: { PrizesCore.TPrize } = table.freeze({})

local AchievementToast = {}

AchievementToast.HOLD = Timing.HOLD
AchievementToast.SHORT_HOLD = Timing.SHORT_HOLD

-- A card's whole life, for one held `hold` seconds past its strike.
function AchievementToast.Seconds(hold: number): number
	return Timing.STRIKE + hold + Timing.LEAVE
end

-- 1 at `at`, gone `length` later with no overshoot.
local function punch(now: number, at: number, length: number): number
	local t = (now - at) / length
	if t < 0 or t > 1 then return 0 end
	return (1 - t) * (1 - t)
end

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 5,
		props,
	})
end

-- One square chip thrown off the medal's rim as it is struck.
local function chip(since: () -> number, accent: () -> Color3, index: number): Frame
	local size = Chip.SIZE_MIN + (Chip.SIZE_MAX - Chip.SIZE_MIN) * (((index * 37) % 10) / 10)
	local speed = Chip.SPEED * (0.5 + 0.5 * (((index * 59) % 10) / 10))
	local angle = (index + 0.3 * (index % 3)) / CHIPS * math.pi * 2
	local isOut = derive(function(): boolean
		local t = since()
		return t >= 0 and t < Chip.LIFE
	end)

	return create("Frame")({
		Name = "Chip",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(math.round(size), math.round(size)),
		BackgroundColor3 = function()
			return accent():Lerp(Palette.White, if index % 3 == 0 then 0.75 else 0.3)
		end,
		BorderSizePixel = 0,
		ZIndex = 8,
		Visible = isOut,
		Position = function()
			local t = math.max(since(), 0)
			local out = Layout.MEDAL_SIZE * 0.53 + speed / Chip.DRAG * (1 - math.exp(-Chip.DRAG * t))
			return UDim2.fromOffset(
				math.round(Layout.MEDAL.X + math.cos(angle) * out),
				math.round(Layout.MEDAL.Y + math.sin(angle) * out + Chip.FALL * t * t)
			)
		end,
		Rotation = function()
			return math.max(since(), 0) * Chip.SPIN * (if index % 2 == 0 then 1 else -1)
		end,
		BackgroundTransparency = function()
			return math.clamp((since() / Chip.LIFE - 0.45) / 0.55, 0, 1)
		end,
	})
end

-- The notice's card for an achievement, up while `isMine` says the notice is of one.
function AchievementToast.Build(state: Types.THudState, isMine: () -> boolean): Frame
	local notice = state.Quest
	local entry = derive(function(): AchievementsCore.TAchievement?
		return if isMine() then AchievementsCore.ById[notice.Id()] else nil
	end)
	-- Seconds into the card, held at its end so a card gone reads as gone; not read while the notice is a mission's.
	local elapsed = derive(function(): number
		if not entry() then return 0 end
		return math.clamp(notice.Clock() - notice.At(), 0, AchievementToast.Seconds(notice.Hold()))
	end)
	local since = derive(function(): number
		return elapsed() - Timing.STRIKE
	end)
	local leaveAt = derive(function(): number
		return Timing.STRIKE + notice.Hold()
	end)
	local away = derive(function(): number
		local t = elapsed()
		if t >= leaveAt() then return Motion.Accelerate(Progress(t, leaveAt(), Timing.LEAVE)) end
		return 1 - Motion.Decelerate(Progress(t, 0, Timing.SLIDE))
	end)
	local isStruck = derive(function(): boolean
		return since() >= 0 and entry() ~= nil
	end)
	local rarity = derive(function()
		local current = entry()
		return Theme.Rarities[if current then current.Rarity else "Common"]
	end)
	-- A Common medal is silver, as on the lobby's wall.
	local accent = derive(function(): Color3
		local look = rarity()
		return if look == Theme.Rarities.Common then Palette.Steel else look.Accent
	end)
	local cardAccent = derive(function(): Color3
		return LOCKED:Lerp(accent(), Progress(elapsed(), Timing.STRIKE, Timing.MARK))
	end)
	local isShown = derive(function(): boolean
		return entry() ~= nil and elapsed() > 0
	end)

	vide.effect(function()
		local shown = isShown()
		vide.untrack(function()
			if shown then SoundsCore.PlayUINamed("UI.UpgradePick", "Deal") end
		end)
	end)
	-- The weekly stamp's blow under its rarity's reveal, until the moment has a sound of its own (the lobby's the same).
	vide.effect(function()
		local isOn = isStruck()
		vide.untrack(function()
			local current = entry()
			if not isOn or not current then return end
			SoundsCore.PlayUINamed("UI.Quest", "StampWeekly")
			if AchievementsCore.RARITY_ORDER[current.Rarity] >= AchievementsCore.RARITY_ORDER.Epic then
				SoundsCore.PlayUINamed("UI.UpgradePick", `Reveal{current.Rarity}`)
			end
		end)
	end)

	local rays = derive(function(): number
		local t = since()
		return Progress(t, 0, Timing.RAYS_IN) * (1 - Progress(t, Timing.RAYS_STAY, Timing.RAYS_OUT))
	end)
	local ring = derive(function(): number
		return Progress(since(), 0, Timing.RING)
	end)
	local chips = {}
	for index = 1, CHIPS do
		chips[index] = chip(since, accent, index)
	end
	local medalScale = derive(function(): number
		local t = since()
		if t >= 0 then return 1 + (Timing.BURST - 1) * (1 - Motion.Decelerate(math.clamp(t / Timing.SETTLE, 0, 1))) end
		return 1 - (1 - Timing.DRAWN) * Motion.Out(math.clamp((t + Timing.WIND) / Timing.WIND, 0, 1))
	end)

	return create("Frame")({
		Name = "AchievementToast",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local dip = Timing.DIP * punch(since(), 0, Timing.DIP_SECONDS)
			local y = Layout.TOP + Layout.SIZE.Y / 2 + math.round(dip)
			if Pad.IsTouch() then
				return UDim2.new(0.5, -Layout.TOUCH_FROM_MIDDLE - math.round(TOUCH_AWAY * away()), 0, y)
			end
			return UDim2.fromOffset(Layout.LEFT + Layout.SIZE.X / 2 - math.round(AWAY * away()), y)
		end,
		Size = UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y),
		BackgroundTransparency = 1,
		Visible = isShown,
		-- Behind the card: the light the medal throws.
		create("ImageLabel")({
			Name = "Rays",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.MEDAL.X, Layout.MEDAL.Y),
			Size = function()
				local side = math.round(Layout.RAYS * (0.5 + 0.5 * Motion.Decelerate(rays())))
				return UDim2.fromOffset(side, side)
			end,
			BackgroundTransparency = 1,
			Image = Icons.SHOWCASE,
			ImageRectOffset = Icons.ShowcaseCells.Rays.Offset,
			ImageRectSize = Icons.ShowcaseCells.Rays.Size,
			ImageColor3 = function()
				return accent():Lerp(Palette.White, 0.25)
			end,
			ImageTransparency = function()
				return 1 - 0.75 * rays()
			end,
			Rotation = function()
				return since() * Timing.RAYS_TURN
			end,
			Visible = function()
				return rays() > 0
			end,
			ZIndex = 1,
		}),
		Components.Card({
			Accent = cardAccent,
			GlowTransparency = function()
				return (if isStruck() then 0.45 else 0.7) - 0.45 * punch(since(), 0, Timing.FLASH)
			end,
			Tint = 0.34,
		}, {
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			ZIndex = 2,
			Components.Sheen(function(): number
				return Progress(since(), 0.08, 0.6)
			end, 4, Layout.SIZE.X / Layout.SIZE.Y),
			label({
				Name = "Kicker",
				Position = UDim2.fromOffset(Layout.WORDS_X, Layout.KICKER_Y),
				Size = UDim2.fromOffset(Layout.TITLE_SIZE.X, Layout.KICKER_TEXT),
				TextSize = Layout.KICKER_TEXT,
				TextColor3 = function()
					return Palette.Lavender:Lerp(
						accent():Lerp(Palette.White, 0.3),
						Progress(elapsed(), Timing.STRIKE, Timing.MARK)
					)
				end,
				Text = function()
					return `{rarity().Text} ACHIEVEMENT`
				end,
			}),
			label({
				Name = "Title",
				Position = UDim2.fromOffset(Layout.WORDS_X, Layout.TITLE_Y),
				Size = UDim2.fromOffset(Layout.TITLE_SIZE.X, Layout.TITLE_SIZE.Y),
				TextScaled = true,
				Text = function()
					local current = entry()
					return if current then current.Title else ""
				end,
				create("UITextSizeConstraint")({ MaxTextSize = Layout.TITLE_TEXT }),
			}),
			create("Frame")({
				Name = "Strip",
				Position = UDim2.fromOffset(Layout.WORDS_X, Layout.STRIP_Y),
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, Layout.STRIP_HEIGHT),
				BackgroundColor3 = QuestLook.PLAQUE_FACE,
				BackgroundTransparency = 0.1,
				BorderSizePixel = 0,
				ZIndex = 4,
				create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
				create("UIPadding")({
					PaddingLeft = UDim.new(0, Layout.STRIP_PAD),
					PaddingRight = UDim.new(0, Layout.STRIP_PAD),
				}),
				create("UIListLayout")({ FillDirection = Enum.FillDirection.Horizontal }),
				PrizeParts.Row({
					Prizes = derive(function(): { PrizesCore.TPrize }
						local current = entry()
						return if current then current.Prizes else NO_PRIZES
					end),
					Size = Layout.PRIZE,
					Flash = function(order: number): number
						return punch(since(), Timing.PRIZES_AFTER + Timing.PRIZE_STEP * (order - 1), Timing.PRIZE_FLASH)
					end,
					ZIndex = 5,
				}, {
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, Layout.STRIP_HEIGHT),
				}),
			}),
		}),
		create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.MEDAL.X, Layout.MEDAL.Y),
			Size = function()
				local side = Layout.MEDAL_SIZE + 2 * math.round(Timing.RING_REACH * Motion.Out(ring()))
				return UDim2.fromOffset(side, side)
			end,
			BackgroundTransparency = 1,
			Visible = function()
				return ring() > 0 and ring() < 1
			end,
			ZIndex = 7,
			create("UICorner")({ CornerRadius = UDim.new(1, 0) }),
			create("UIStroke")({
				Color = function()
					return accent():Lerp(Palette.White, 0.45)
				end,
				Thickness = 5,
				Transparency = function()
					return 0.05 + 0.95 * ring()
				end,
			}),
		}),
		chips,
		create("Frame")({
			Name = "MedalPlace",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.MEDAL.X, Layout.MEDAL.Y),
			Size = UDim2.fromOffset(Layout.MEDAL_SIZE, Layout.MEDAL_SIZE),
			BackgroundTransparency = 1,
			ZIndex = 9,
			create("UIScale")({ Scale = medalScale }),
			Medal.Build({
				Size = Layout.MEDAL_SIZE,
				Accent = accent,
				Picture = function(): string
					local current = entry()
					return if current then current.Picture else AchievementsCore.LIST[1].Picture
				end,
				-- Its colour rises the last of the way as the card comes to rest.
				Fill = function(): number
					if isStruck() then return 1 end
					return 0.95
						* Motion.Out(Progress(elapsed(), Timing.SLIDE * 0.6, Timing.STRIKE - Timing.SLIDE * 0.6))
				end,
				Flash = function(): number
					return punch(since(), 0, Timing.FLASH)
				end,
				Halo = function(): number
					return if isStruck() then 0.85 else 0
				end,
			}, {
				Position = UDim2.fromScale(0.5, 0.5),
			}),
		}),
	})
end

return AchievementToast
