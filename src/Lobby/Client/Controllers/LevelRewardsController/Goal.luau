--!nonstrict
-- The prize at the end of the road (a class: Parts.Goal) while its level is past the rows the road shows: a plate held at
-- the road's foot, under every row, so it is seen from the first level. The class, that it is one, and how far the
-- player is on the way to it. Once its level is on the road its own card there takes over (Card), and the road takes
-- the plate's room back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local SegmentBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.SegmentBar)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local CENTRE = Vector2.new(0.5, 0.5)

-- In px at 1080, from the plate's top left.
local Layout = table.freeze({
	PICTURE = Vector2.new(98, 46),
	-- Taller than the plate: it breaks out over its top.
	PICTURE_LONGEST = 162,
	TEXT_X = 204,
	NAME_Y = 38,
	NAME_TEXT = 46,
	NAME_WIDTH = 330,
	TAG = Vector2.new(204, 68),
	TAG_HEIGHT = 28,
	TAG_TEXT = 20,
	TAG_PAD = 14,
	BAR_RIGHT = 40,
	BAR_WIDTH = 470,
	BAR_Y = 66,
	LEVEL_Y = 36,
	LEVEL_TEXT = 28,
})

local Timing = table.freeze({
	-- After the rows, before CLAIM ALL.
	DELAY = ScreenMotion.Deal(0, 6),
	DROP = ScreenMotion.Timing.PIECE_DROP,
	-- The bar fills as the road does, once the plate stands.
	FILL_DELAY = 0.35,
	FILL = 0.8,
	-- Its picture turns this far about its place as it lands (deg).
	SWING = 8,
	SWING_SECONDS = 0.7,
	-- Every gesture of it is over by now.
	SETTLED = 1.2,
})

local Goal = {}

-- `elapsed`: seconds since the screen opened or shut (Parts.Elapsed). In the panel's frame, as the road's window is.
function Goal.Build(state: Types.TLevelsState, elapsed: () -> number): () -> any
	return vide.show(function(): boolean
		return Parts.GoalOf(state) ~= nil
	end, function(): Instance
		local goal = Parts.Goal :: Parts.TGoal
		local class = goal.Class
		local rarity = Theme.Rarities[class.Rarity]
		local accent = rarity.Accent
		local size = Parts.Layout.GOAL_SIZE
		local away = Parts.Away(state, elapsed, Timing.DELAY)
		local since = derive(function(): number
			-- At rest while the screen shuts: it leaves with everything else.
			if not state.IsOpen() then return Timing.SETTLED end
			return math.min(state.Now() - state.OpenedAt() - Timing.DELAY, Timing.SETTLED)
		end)
		local filled = derive(function(): number
			return state.Level() * Motion.Out(math.clamp((since() - Timing.FILL_DELAY) / Timing.FILL, 0, 1))
		end)
		local swing = derive(function(): number
			return Timing.SWING * Motion.Swing(math.clamp(since() / Timing.SWING_SECONDS, 0, 1))
		end)
		local barLeft = size.X - Layout.BAR_RIGHT - Layout.BAR_WIDTH

		return create("Frame")({
			Name = "Goal",
			AnchorPoint = CENTRE,
			Position = function()
				return UDim2.fromOffset(
					Parts.Layout.GOAL_X + size.X / 2,
					Parts.Layout.WINDOW_BOTTOM + Parts.Lift() - size.Y / 2 - math.round(Timing.DROP * away())
				)
			end,
			Size = UDim2.fromOffset(size.X, size.Y),
			BackgroundTransparency = 1,
			ZIndex = 5,
			create("UIScale")({
				Scale = function()
					return 1 - away()
				end,
			}),
			Components.Card({
				Accent = accent:Lerp(Color3.new(), 0.15),
				Glow = accent,
				GlowTransparency = 0.55,
				Tint = 0.34,
				Wide = true,
			}, {
				Name = "Card",
				Size = UDim2.fromScale(1, 1),
				Lettered.Words({
					Name = "ClassName",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.fromOffset(Layout.TEXT_X, Layout.NAME_Y),
					Text = string.upper(class.Name),
					Size = Layout.NAME_TEXT,
					MaxWidth = Layout.NAME_WIDTH,
					Color = accent,
					TextXAlignment = Enum.TextXAlignment.Left,
					ZIndex = 5,
				}),
				Components.Tag({
					Accent = accent,
					Text = Translate.F("{rarity} CLASS", { rarity = Translate.T(rarity.Text) }),
					IsInk = rarity.IsInk,
					Height = Layout.TAG_HEIGHT,
					TextSize = Layout.TAG_TEXT,
					Pad = Layout.TAG_PAD,
				}, {
					Name = "Tag",
					Position = UDim2.fromOffset(Layout.TAG.X, Layout.TAG.Y),
					ZIndex = 5,
				}),
				Lettered.Words({
					Name = "Level",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.fromOffset(barLeft, Layout.LEVEL_Y),
					Text = function()
						return Translate.F("LEVEL {level} / {goal}", { level = state.Level(), goal = goal.Level })
					end,
					IsVerbatim = true,
					Size = Layout.LEVEL_TEXT,
					MaxWidth = Layout.BAR_WIDTH,
					Color = Palette.Gold,
					TextXAlignment = Enum.TextXAlignment.Left,
					ZIndex = 5,
				}),
				create("Frame")({
					Name = "Bar",
					Position = UDim2.fromOffset(barLeft, Layout.BAR_Y),
					Size = UDim2.fromOffset(Layout.BAR_WIDTH, SegmentBar.HEIGHT),
					BackgroundTransparency = 1,
					ZIndex = 5,
					SegmentBar.Build({
						Width = Layout.BAR_WIDTH,
						Now = state.Now,
						Of = function(): number
							return goal.Level
						end,
						Count = filled,
						Goal = state.Level,
						TimeOf = function(): number?
							return nil
						end,
						FullAt = function(): number?
							return nil
						end,
						ZIndex = 5,
					}, {}),
				}),
			}),
			-- Over the card, which clips nothing of it.
			Components.Picture(class.Icon, {
				Name = "Picture",
				AnchorPoint = CENTRE,
				Position = UDim2.fromOffset(Layout.PICTURE.X, Layout.PICTURE.Y),
				Size = Components.PictureBox(Layout.PICTURE_LONGEST),
				Rotation = swing,
				ZIndex = 7,
			}),
		})
	end)
end

return Goal
