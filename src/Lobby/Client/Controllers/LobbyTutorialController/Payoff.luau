--!nonstrict
-- What a gift was worth, told in the middle of the page as it lands: what it is slammed in, squares thrown off it, and
-- the one number it changes counted up from what the player had to what they have now, its gain stamped after it.
-- The page alone never says it: the gun's panel shows no other gun's number, and an ability's goes on to its next level.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Progress = Motion.Progress

export type TWorth = {
	-- Over the name, small: what happened. Source words, translated as they are drawn.
	Kicker: string,
	Name: string,
	Color: Color3,
	-- The stat: its picture (EIcons), its caption, what it was and what it is.
	Picture: string,
	Caption: string,
	From: number,
	To: number,
}

local Tune = table.freeze({
	-- Px at 1080.
	KICKER = 30,
	NAME = 104,
	STAT = 58,
	CAPTION = 28,
	PICTURE = 60,
	GAIN = 34,
	KICKER_Y = -96,
	STAT_Y = 88,
	WIDTH = 720,
	-- Seconds: the name falls onto its place and presses into it; the stat comes in under it and counts; its gain lands
	-- on the number's last step.
	FALL = 0.14,
	FROM = 2,
	PRESS = 0.16,
	DIP = 0.05,
	KICKER_AT = 0.1,
	STAT_AT = 0.26,
	STAT_IN = 0.18,
	COUNT_AT = 0.42,
	COUNT = 0.5,
	TICKS = 9,
	GAIN_POP = 0.22,
	LEAVE = 0.18,
	-- The squares thrown as the name lands.
	SQUARES = 18,
	SQUARE = 15,
	REACH_X = 400,
	REACH_Y = 150,
	SQUARE_SECONDS = 0.7,
	DROP = 90,
	-- One line out of the name each way as it lands.
	LINE = 6,
	LINE_REACH = 330,
	LINE_SECONDS = 0.45,
})

local Payoff = {}

-- From the slam to the gain landed and the words cooled.
local SECONDS = Tune.COUNT_AT + Tune.COUNT + Tune.GAIN_POP + 1

-- 0 to 1 for square `index`, the same throw every time.
local function scatter(index: number, salt: number): number
	local x = math.sin(index * 12.9898 + salt * 78.233) * 43758.5453
	return x - math.floor(x)
end

local function squares(spec: TWorth, landed: () -> number): { Frame }
	local pieces = table.create(Tune.SQUARES)
	for index = 1, Tune.SQUARES do
		local angle = (index + scatter(index, 1) * 0.8) / Tune.SQUARES * 2 * math.pi
		local reach = 0.55 + 0.45 * scatter(index, 2)
		local to = Vector2.new(math.cos(angle) * Tune.REACH_X, math.sin(angle) * Tune.REACH_Y) * reach
		local side = math.round(Tune.SQUARE * (0.6 + 0.8 * scatter(index, 3)))
		pieces[index] = create("Frame")({
			Name = "Square",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local t = landed()
				local at = to * Motion.Decelerate(t)
				return UDim2.new(0.5, math.round(at.X), 0.5, math.round(at.Y + Tune.DROP * t * t))
			end,
			Size = function()
				local grown = math.round(side * (1 - Motion.Accelerate(landed())))
				return UDim2.fromOffset(grown, grown)
			end,
			BackgroundColor3 = if index % 3 == 0 then Palette.White else spec.Color,
			BorderSizePixel = 0,
			Visible = derive(function(): boolean
				return landed() > 0 and landed() < 1
			end),
			ZIndex = 1,
		})
	end

	return pieces
end

-- Shows `spec` now in a gui of its own at `order`, at the page's `scale` round `middle` (screen px); the answer takes it
-- away.
function Payoff.Show(order: number, spec: TWorth, scale: number, middle: Vector2): () -> ()
	local leave: () -> ()
	local unmount = vide.root(function()
		local at = UiClock.Now()
		local now = source(at)
		local stir = UiClock.Motion(now)
		local goneAt = source(math.huge)
		stir(at + SECONDS)

		local since = derive(function(): number
			return now() - at
		end)
		local fallen = derive(function(): number
			return Progress(since(), 0, Tune.FALL)
		end)
		local landed = derive(function(): number
			return Progress(since(), Tune.FALL, Tune.SQUARE_SECONDS)
		end)
		local statIn = derive(function(): number
			return Progress(since(), Tune.STAT_AT, Tune.STAT_IN)
		end)
		-- In steps, so the number is written, and heard, a few times on its way up.
		local counted = derive(function(): number
			local t = Motion.Out(Progress(since(), Tune.COUNT_AT, Tune.COUNT))
			return math.floor(t * Tune.TICKS + 1e-3)
		end)
		local gained = derive(function(): number
			return Progress(since(), Tune.COUNT_AT + Tune.COUNT, Tune.GAIN_POP)
		end)
		local bumped = derive(function(): number
			return math.max(
				0.12 * Motion.Bump(Progress(since(), Tune.COUNT_AT, Tune.COUNT)),
				0.3 * Motion.Bump(gained())
			)
		end)
		vide.effect(function()
			local step = counted()
			if step > 0 and step < Tune.TICKS then uiSounds.Count(step, Tune.TICKS) end
			if step == Tune.TICKS then uiSounds.Play("CountLand") end
		end)
		local leaving = derive(function(): number
			return Progress(now(), goneAt(), Tune.LEAVE)
		end)

		local gui = create("ScreenGui")({
			Name = "TutorialPayoff",
			ResetOnSpawn = false,
			DisplayOrder = order,
			ScreenInsets = Enum.ScreenInsets.None,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			create("Frame")({
				Name = "Payoff",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(math.round(middle.X), math.round(middle.Y)),
				Size = UDim2.fromOffset(Tune.WIDTH, Tune.NAME),
				BackgroundTransparency = 1,
				Visible = derive(function(): boolean
					return leaving() < 1
				end),
				create("UIScale")({
					Scale = function()
						return scale * (1 - Motion.InBack(leaving()))
					end,
				}),
				squares(spec, landed),
				create("Frame")({
					Name = "Line",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = function()
						local t = Progress(since(), Tune.FALL, Tune.LINE_SECONDS)
						local thick = math.round(Tune.LINE * (1 - Motion.Accelerate(t)))
						return UDim2.fromOffset(math.round(2 * Tune.LINE_REACH * Motion.Decelerate(t)), thick)
					end,
					BackgroundColor3 = spec.Color:Lerp(Palette.White, 0.4),
					BorderSizePixel = 0,
					ZIndex = 1,
				}),
				create("Frame")({
					Name = "Kicker",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0.5, 0, 0.5, Tune.KICKER_Y),
					Size = UDim2.fromOffset(Tune.WIDTH, Tune.KICKER),
					BackgroundTransparency = 1,
					Visible = derive(function(): boolean
						return since() >= Tune.KICKER_AT
					end),
					ZIndex = 3,
					create("UIScale")({
						Scale = function()
							return 0.7 + 0.3 * Motion.OutBack(Progress(since(), Tune.KICKER_AT, 0.24))
						end,
					}),
					Lettered.Tracked({
						Text = spec.Kicker,
						Size = Tune.KICKER,
						Tracking = 4,
						Color = Palette.Gold,
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						ZIndex = 3,
					}),
				}),
				create("Frame")({
					Name = "Name",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 4,
					create("UIScale")({
						Scale = function()
							local t = fallen()
							if t < 1 then return Tune.FROM + (1 - Tune.FROM) * Motion.Accelerate(t) end
							return 1 - Tune.DIP * Motion.Bump(Progress(since(), Tune.FALL, Tune.PRESS))
						end,
					}),
					Lettered.Words({
						Text = spec.Name,
						Size = Tune.NAME,
						Color = spec.Color,
						Clock = now,
						SlamAt = function(): number
							return at
						end,
						MaxWidth = Tune.WIDTH,
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						ZIndex = 4,
					}),
				}),
				create("Frame")({
					Name = "Stat",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0.5, 0, 0.5, Tune.STAT_Y),
					Size = UDim2.fromOffset(Tune.WIDTH, Tune.PICTURE),
					BackgroundTransparency = 1,
					Visible = derive(function(): boolean
						return statIn() > 0
					end),
					ZIndex = 3,
					create("UIScale")({
						Scale = function()
							return 0.6 + 0.4 * Motion.OutBack(statIn())
						end,
					}),
					create("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 14),
					}),
					Lettered.Picture({
						Picture = spec.Picture,
						Longest = Tune.PICTURE,
						LetterSize = Tune.STAT,
						Color = spec.Color,
						LayoutOrder = 1,
						ZIndex = 3,
					}),
					Lettered.Words({
						Text = spec.Caption,
						Size = Tune.CAPTION,
						Color = Palette.Lavender,
						LayoutOrder = 2,
						ZIndex = 3,
					}),
					create("Frame")({
						Name = "Number",
						LayoutOrder = 3,
						Size = UDim2.fromOffset(#Components.Commas(math.round(spec.To)) * 42, Tune.STAT),
						BackgroundTransparency = 1,
						ZIndex = 3,
						create("UIScale")({
							Scale = function()
								return 1 + bumped()
							end,
						}),
						Lettered.Words({
							Text = function(): string
								local share = counted() / Tune.TICKS
								return Components.Commas(math.round(spec.From + (spec.To - spec.From) * share))
							end,
							IsVerbatim = true,
							Size = Tune.STAT,
							Color = function(): Color3
								return if gained() > 0 then Palette.Green else Palette.White
							end,
							AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromScale(0.5, 0.5),
							ZIndex = 3,
						}),
					}),
					create("Frame")({
						Name = "Gain",
						LayoutOrder = 4,
						Size = UDim2.fromOffset(104, Tune.STAT),
						BackgroundTransparency = 1,
						ZIndex = 3,
						Lettered.Words({
							Text = `+{math.round((spec.To / spec.From - 1) * 100)}%`,
							IsVerbatim = true,
							Size = Tune.GAIN,
							Color = Palette.Green,
							AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromScale(0.5, 0.5),
							Visible = derive(function(): boolean
								return gained() > 0
							end),
							ZIndex = 3,
							create("UIScale")({
								Scale = function()
									return 1 + 0.9 * (1 - Motion.Decelerate(gained()))
								end,
							}),
						}),
					}),
				}),
			}),
		})
		gui.Parent = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		vide.cleanup(function()
			task.defer(gui.Destroy, gui)
		end)
		leave = function()
			goneAt(UiClock.Now())
			stir(UiClock.Now() + Tune.LEAVE + 0.1)
		end
	end)

	return function()
		leave()
		task.delay(Tune.LEAVE + 0.2, unmount)
	end
end

return Payoff
