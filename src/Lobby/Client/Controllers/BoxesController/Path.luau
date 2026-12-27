--!nonstrict
-- The box's one promise (the left panel): the rarity on its plate, at most how many boxes until one, and a bar in five
-- parts that leads to the Mythic. A box fills a little of the part it is in, a Legendary all the rest of it, and the
-- fifth, in the Mythic's red, is the Mythic itself: then a light runs along them and they go out. A box with no Mythic
-- has one part and nothing at its end.
local StarterPlayer = game:GetService("StarterPlayer")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local Parts = require(script.Parent.Parts)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Sentence = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Sentence)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local CENTRE = Vector2.new(0.5, 0.5)
local GOLD, RED = Theme.Rarities.Legendary.Accent, Theme.Rarities.Mythic.Accent

local Path = {}

-- Four Legendaries and the Mythic.
local PARTS = 5

local Look = table.freeze({
	-- The words' middle, the bar's and its height, the gap between parts, and the Mythic's picture at its end: its
	-- side, and how far its middle is past the last part's end.
	WORDS_Y = 18,
	BAR_Y = 69,
	HEIGHT = 28,
	GAP = 5,
	PRIZE = 74,
	PRIZE_IN = 40,
	TAG = 30,
	TEXT = 22,
	HEAD = 4,
})
-- A Legendary's fill running to the end of its part; its strike; and the fifth's: each part after the one before, lit,
-- held, gone.
local Timing = table.freeze({ RUN = 0.42, STRIKE = 0.45, AFTER = 0.3, STEP = 0.07, LIT = 0.32, HOLD = 0.4, OUT = 0.35 })

export type TSpec = {
	Width: number,
	-- Seconds from the press.
	Since: () -> number,
	-- Legendaries had since the last Mythic, and how far the bar to the next was, of `Of`, before this press; how far
	-- it is now.
	Had: number,
	Before: number,
	Filled: () -> number,
	Of: number,
	-- When a Legendary's part fills up (nil: none came).
	WonAt: number?,
	-- The Mythic (Types.TItem), nil for a box without one.
	Prize: any?,
}

function Path.Build(spec: TSpec, props: { [any]: any }): Frame
	local count = if spec.Prize then PARTS else 1
	local long = spec.Width - (if spec.Prize then Look.PRIZE_IN else 0)
	local wide = (long - (count - 1) * Look.GAP) / count
	local inner = Look.HEIGHT - 2 * Components.WELL_EDGE
	local wonAt = spec.WonAt or math.huge
	local fullAt = wonAt + Timing.RUN
	local isLast = spec.WonAt ~= nil and spec.Had + 1 >= count
	local runAt = if isLast then fullAt + Timing.AFTER else math.huge
	local offAt = runAt + Timing.STEP * count + Timing.HOLD

	local overAt = (if isLast then offAt else fullAt) + 1
	local since = if spec.WonAt then Parts.Within(spec.Since, wonAt, overAt) else spec.Since

	-- How far along the parts: whole ones had, and the share of the next.
	local along = derive(function(): number
		local t = since()
		local from = spec.Had + spec.Before / spec.Of
		if t < wonAt then return if spec.WonAt then from else spec.Had + spec.Filled() / spec.Of end
		if isLast and t >= offAt + Timing.OUT * 0.5 then return 0 end
		return Motion.Lerp(from, spec.Had + 1, Motion.Out(Progress(t, wonAt, Timing.RUN)))
	end)
	local left = derive(function(): number
		if spec.WonAt and since() < fullAt then return math.max(1, spec.Of - spec.Before) end
		return math.max(1, spec.Of - spec.Filled())
	end)

	local promise = derive(function(): string
		if left() == 1 then return Translate.T("THE NEXT ONE!") end
		return Translate.F("IN {count} BOXES OR LESS", { count = left() })
	end)

	local pieces: { any } = {}
	for index = 1, count do
		local isRed = spec.Prize ~= nil and index == count
		local x = math.round((index - 1) * (wide + Look.GAP))
		local width = math.round((index - 1) * (wide + Look.GAP) + wide) - x
		local function share(): number
			return math.clamp(along() - (index - 1), 0, 1)
		end
		local function flash(): number
			local t = since()
			local struck = if index == spec.Had + 1 then Parts.Struck(t, fullAt, Timing.STRIKE) else 0
			return math.max(
				struck,
				Parts.Struck(t, runAt + Timing.STEP * (index - 1), Timing.LIT),
				Parts.Struck(t, offAt, Timing.OUT)
			)
		end
		table.insert(
			pieces,
			create("Frame")({
				Name = `Part{index}`,
				Position = UDim2.fromOffset(x, Look.BAR_Y - Look.HEIGHT / 2),
				Size = UDim2.fromOffset(width, Look.HEIGHT),
				BackgroundTransparency = 1,
				ZIndex = 5,
				Components.Well({}, { Name = "Track", Size = UDim2.fromScale(1, 1), ZIndex = 5 }),
				-- The fifth is the Mythic's before it is reached.
				if isRed
					then create("Frame")({
						Name = "Red",
						Position = UDim2.fromOffset(1, 1),
						Size = UDim2.new(1, -2, 1, -2),
						BackgroundColor3 = RED,
						BackgroundTransparency = 0.68,
						BorderSizePixel = 0,
						ZIndex = 6,
						create("UICorner")({ CornerRadius = UDim.new(0, Components.WELL_CORNER - 1) }),
					})
					else nil,
				create("Frame")({
					Name = "Fill",
					Position = UDim2.fromOffset(Components.WELL_EDGE, Components.WELL_EDGE),
					Size = function()
						return UDim2.fromOffset(math.round((width - 2) * share()), inner)
					end,
					BackgroundTransparency = 1,
					ClipsDescendants = true,
					ZIndex = 7,
					-- Whole and clipped, never narrowed: its gloss does not slide as it fills.
					Components.Slab(
						{ Kind = if isRed then "Red" else "Gold", GlowTransparency = 1 },
						{ Size = UDim2.fromOffset(width - 2, inner), ZIndex = 7 }
					),
					create("Frame")({
						Name = "Head",
						Visible = function()
							return share() > 0 and share() < 1
						end,
						AnchorPoint = Vector2.new(1, 0),
						Position = UDim2.fromScale(1, 0),
						Size = UDim2.new(0, Look.HEAD, 1, 0),
						BackgroundColor3 = Palette.White,
						BorderSizePixel = 0,
						ZIndex = 9,
					}),
				}),
				create("Frame")({
					Name = "Flash",
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Palette.White,
					BorderSizePixel = 0,
					BackgroundTransparency = function()
						return 1 - 0.85 * flash()
					end,
					ZIndex = 10,
					create("UICorner")({ CornerRadius = UDim.new(0, Components.WELL_CORNER) }),
				}),
			})
		)
		if spec.WonAt and (index == spec.Had + 1 or isLast) then
			table.insert(
				pieces,
				Parts.Burst({
					Since = spec.Since,
					At = if index == spec.Had + 1 and not isLast then fullAt else offAt,
					Center = Vector2.new(x + width / 2, Look.BAR_Y),
					Size = 80,
					Color = if isLast then RED else GOLD,
					Chips = if isLast then 7 else 12,
					Rings = 0,
					Glow = 0.4,
					ZIndex = 12,
					Seed = 5 + index,
				})
			)
		end
	end

	local prize = spec.Prize
	if prize then
		-- Struck as the fifth fills, and again with all of them.
		local function struck(): number
			if not isLast then return 0 end
			local t = since()
			return math.max(Parts.Struck(t, fullAt, 0.5), Parts.Struck(t, offAt, Timing.OUT))
		end
		table.insert(
			pieces,
			create("Frame")({
				Name = "Prize",
				AnchorPoint = CENTRE,
				Position = UDim2.fromOffset(spec.Width - Look.PRIZE / 2 + 8, Look.BAR_Y),
				Size = UDim2.fromOffset(Look.PRIZE, Look.PRIZE),
				BackgroundTransparency = 1,
				ZIndex = 14,
				create("UIScale")({
					Scale = function()
						return 1 + 0.3 * struck()
					end,
				}),
				Parts.Picture(prize, { Name = "Picture", Size = UDim2.fromScale(1, 1), ZIndex = 14 }),
				Parts.White(prize, {
					Size = UDim2.fromScale(1, 1),
					ImageTransparency = function()
						return 1 - 0.9 * struck()
					end,
					ZIndex = 15,
				}),
			})
		)
	end

	return create("Frame")({
		Name = "Promise",
		Size = UDim2.fromOffset(spec.Width, Look.BAR_Y + Look.PRIZE / 2),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Components.Tag({ Accent = GOLD, Text = "LEGENDARY", IsInk = true, Height = Look.TAG }, {
			Name = "What",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(0, Look.WORDS_Y),
			ZIndex = 5,
		}),
		create("TextLabel")({
			Name = "When",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.fromOffset(spec.Width, Look.WORDS_Y),
			Size = UDim2.fromOffset(spec.Width - 145, 30),
			BackgroundTransparency = 1,
			FontFace = Sentence.Font,
			TextSize = TextFit.Fit(promise, Look.TEXT, spec.Width - 145),
			TextColor3 = Sentence.Color,
			TextXAlignment = Enum.TextXAlignment.Right,
			RichText = true,
			AutoLocalize = false,
			Text = function()
				return Sentence.Rich(promise())
			end,
			ZIndex = 5,
		}),
		pieces,
		props,
	})
end

return table.freeze(Path)
