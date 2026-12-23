-- MOCK-UP A of the cosmetic boxes' screen, THE STAGE (PlanCosmeticBoxes.md): the box alone in the middle, alive; what is
-- in it and what each piece's chance is at the right, the rarities' odds and the promise at the left. Opened, it hops
-- once a rarity, the light in its mouth climbing a colour each time it lands, then throws its lid and the prize comes out
-- of it (UI/Reveal). Nothing here is in the game (BoxMock). Drawn and filmed by Assets/ui/cosmetic_boxes/render.py.
-- Moment: Rest, Won (after it, WEAR IT up), Film (pressed 0.6 s in). Box: Monster or Toy. Prize: the star or a Common.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local UI = StarterPlayer.StarterPlayerScripts.GlobalClient.UI
local vide = require(ReplicatedStorage.Packages.vide)
local Stories = ReplicatedStorage:WaitForChild("UiStories")
local Mock = require(Stories.BoxMock)
local Components = require(UI.Components)
local ExitButton = require(UI.ExitButton)
local Heading = require(UI.Heading)
local Lettered = require(UI.Lettered)
local Motion = require(UI.Motion)
local Reveal = require(UI.Reveal)
local Showcase = require(UI.Showcase)
local TabBar = require(UI.TabBar)
local Theme = require(UI.Theme)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local CENTRE = Vector2.new(0.5, 0.5)

local Layout = table.freeze({
	PANEL_Y = 196,
	PANEL_HEIGHT = 744,
	-- The star over the odds, a panel each.
	STAR_HEIGHT = 508,
	ODDS_GAP = 30,
	LEFT = 48,
	RIGHT = 1432,
	WIDTH = 440,
	-- The right panel's cards, four across.
	CARD = Vector2.new(92, 98),
	CARD_GAP = 12,
	CARDS_X = 18,
	CARDS_Y = 72,
	BAND = 26,
	BOX = 660,
	FEET = Vector2.new(960, 800),
	OPEN = Vector2.new(960, 880),
})

local Timing = table.freeze({
	AWAY = 0.1,
	-- The first hop, and from one to the next: each a little sooner.
	FIRST = 0.3,
	STEPS = { 0.62, 0.54, 0.46 },
	-- From the last landing to the lid.
	SWELL = 0.62,
	LID = 0.7,
	-- The lid is seen going before the prize comes out after it.
	OUT = 0.2,
	-- After the prize is home.
	BACK = 0.05,
})
-- The light's climb, a rarity a hop.
local CLIMB = { "Common", "Rare", "Epic", "Legendary" }

local function cardAt(index: number): Vector2
	local column, row = (index - 1) % 4, math.floor((index - 1) / 4)
	return Vector2.new(
		Layout.CARDS_X + column * (Layout.CARD.X + Layout.CARD_GAP) + Layout.CARD.X / 2,
		Layout.CARDS_Y + row * (Layout.CARD.Y + Layout.CARD_GAP) + Layout.CARD.Y / 2
	)
end

return {
	vide = vide,
	controls = {
		Moment = { "Rest", "Won", "Film" },
		Box = { "Monster", "Toy" },
		Prize = { "Star", "Common" },
	},
	story = function(props)
		local moment, boxName = props.controls.Moment(), props.controls.Box()
		local items = Mock.BOXES[boxName]
		local prize = if props.controls.Prize() == "Star" then 1 else 20
		local rarity = items[prize].Rarity
		local now = os.clock()
		local pressedAt = if moment == "Film" then now + 0.6 elseif moment == "Won" then now - 30 else math.huge
		local state = Mock.State(pressedAt)
		local t = derive(function(): number
			return if pressedAt == math.huge then -1 else state.Now() - pressedAt
		end)

		-- ============================== When ==============================
		local hops = table.find(CLIMB, rarity) :: number
		local lands = table.create(hops)
		local hopAt = Timing.FIRST
		local starts = table.create(hops)
		for index = 1, hops do
			starts[index] = hopAt
			lands[index] = hopAt + Mock.HOP_LANDS
			hopAt += Timing.STEPS[index] or 0
		end
		local burstAt = lands[hops] + Timing.SWELL
		local times = Reveal.Times(burstAt + Timing.OUT, rarity)
		local backAt = times.EndAt + Timing.BACK
		local struck = function(at: number, seconds: number): number
			return Mock.Struck(t(), at, seconds)
		end

		local owned = derive(function(): { [number]: boolean }
			local has = table.clone(Mock.OWNED)
			if t() >= times.EndAt then has[prize] = true end
			return has
		end)
		local isWon = derive(function(): boolean
			return t() >= times.EndAt
		end)
		local opened = derive(function(): number
			if t() < times.EndAt then return 7 end
			return if rarity == "Legendary" then 0 else 8
		end)
		local shares = derive(function(): { [string]: number }
			return (Mock.Chances(items, owned()))
		end)
		local each = derive(function(): { number }
			local _, tenths = Mock.Chances(items, owned())
			return tenths
		end)
		local away = derive(function(): number
			return Mock.Away(t(), Timing.AWAY, backAt, 0.4)
		end)

		-- ============================== The box ==============================
		local color = derive(function(): Color3
			local shown = Theme.Rarities.Common.Accent:Lerp(Palette.White, 0.3)
			for index, at in lands do
				if t() < at then break end
				shown = Theme.Rarities[CLIMB[index]].Accent
			end
			return if t() < 0 or t() >= backAt then Palette.Violet else shown
		end)
		-- How far the last landing's box is into its swell, 0 to 1.
		local swell = derive(function(): number
			local k = Progress(t(), lands[hops] + 0.16, Timing.SWELL - 0.16)
			return if t() >= burstAt then 0 else k
		end)
		local light = derive(function(): number
			local at = t()
			if at < 0 or at >= backAt then return 0 end
			if at >= burstAt then return math.max(0, 1.2 - 0.35 * (at - burstAt)) end
			local held = 0
			for index, land in lands do
				if at < land then break end
				held = 0.14 + 0.13 * index + 0.5 * struck(land, 0.4)
			end
			return held + 0.55 * swell()
		end)
		local hop = derive(function(): { number }
			local rise, squash = 0, 0
			for index, at in starts do
				local up, flat = Mock.Hop(t(), at)
				rise += up * (34 + 26 * index)
				squash += flat * (0.6 + 0.16 * index)
			end
			-- Breathing at rest; pushed out by the light as it swells; a kick as the lid goes.
			local breath = 0.1 * math.sin(state.Now() * 2.1) * (1 - away())
			local burst = Mock.Struck(t(), burstAt, 0.35)
			-- The lid coming down shuts it.
			local shut = Mock.Struck(t(), backAt + 0.22, 0.3)
			return { rise, squash + breath - 0.9 * swell() + 1.5 * burst + 1.1 * shut }
		end)
		local tremble = derive(function(): number
			return swell() * math.sin(t() * 74) * 2.6
		end)
		local box = Mock.Box({
			Name = boxName,
			Size = Layout.BOX,
			At = function()
				return Layout.FEET + Vector2.new(tremble() * 2.2, 0)
			end,
			Rise = function()
				return hop()[1]
			end,
			Squash = function()
				return hop()[2]
			end,
			Lean = function()
				return tremble()
			end,
			Light = light,
			Color = color,
			Lid = function(): (Vector2, number, number)
				local at = t()
				if at < 0 then return Vector2.zero, 0, 0 end
				if at < burstAt then
					-- Lifted off its teeth a little more with every landing.
					local open = 0
					for _, land in lands do
						open += 10 * struck(land, 0.3)
					end
					return Vector2.new(0, -open - 20 * swell() - 5 * swell() * math.abs(math.sin(at * 60))), 0, 0
				end
				if at < backAt then
					local k = Progress(at, burstAt, Timing.LID)
					return Vector2.new(260 * k, -1150 * Motion.Decelerate(k)), 210 * k, if k >= 1 then 1 else 0
				end
				local k = Progress(at, backAt, 0.24)
				return Vector2.new(0, -520 * (1 - Motion.Accelerate(k))), 0, 0
			end,
			ZIndex = 6,
		})

		-- What each landing throws, bigger the higher the light has climbed, and the lid's.
		local throws = {}
		for index, land in lands do
			table.insert(
				throws,
				Mock.Burst({
					Since = t,
					At = land,
					Center = Layout.FEET - Vector2.new(0, 60),
					Size = 300 + 70 * index,
					Color = Theme.Rarities[CLIMB[index]].Accent,
					Chips = 8 + 6 * index,
					Rings = if index == hops and index > 1 then 1 else 0,
					Glow = 0.2 + 0.12 * index,
					ZIndex = 5,
					Seed = index,
				})
			)
		end
		table.insert(
			throws,
			Mock.Burst({
				Since = t,
				At = burstAt,
				Center = Layout.FEET - Vector2.new(0, 280),
				Size = 760,
				Color = Theme.Rarities[rarity].Accent,
				Chips = 20 + 10 * hops,
				Rings = 0,
				Glow = 0.9,
				ZIndex = 8,
				Seed = 9,
			})
		)

		table.insert(
			throws,
			Mock.Beam(t, burstAt, Layout.FEET - Vector2.new(0, 250), 640, Theme.Rarities[rarity].Accent, 5)
		)

		local shownRays = derive(function(): number
			return if t() >= burstAt and t() < backAt then 0 else 0.55 + 0.45 * math.min(1, light())
		end)
		local rays, motes = Showcase.Build({
			Look = Showcase.Looks.Prize,
			Diameter = 900,
			Floor = 0,
			FloorSize = nil,
			Accent = color,
			Shown = shownRays,
			CheeredAt = function()
				local at = -math.huge
				for _, land in lands do
					if t() >= land then at = pressedAt + land end
				end
				return at
			end,
			IsActive = function()
				return true
			end,
		}, { Position = UDim2.fromOffset(960, 510), ZIndex = 2 }, { Position = UDim2.fromOffset(960, 510), ZIndex = 7 })

		-- ============================== The panels ==============================
		-- The best piece still to win.
		local star = derive(function(): any
			for index, one in items do
				if not owned()[index] then return one end
			end
			return items[1]
		end)
		local left = Components.Panel({ Tall = true, Brackets = true }, {
			Name = "Left",
			Size = UDim2.new(1, 0, 0, Layout.STAR_HEIGHT),
			Components.Tag({
				Accent = Theme.Rarities.Legendary.Accent,
				Text = "LEGENDARY",
				IsInk = true,
				Height = 34,
				TextSize = 22,
			}, {
				Name = "Star",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(Layout.WIDTH / 2, 42),
				ZIndex = 6,
			}),
			Components.Picture(function(): string
				return star().Picture
			end, {
				Name = "StarPicture",
				AnchorPoint = CENTRE,
				Position = function()
					return UDim2.fromOffset(Layout.WIDTH / 2, 150 + math.round(5 * math.sin(state.Now() * 1.7)))
				end,
				Size = Components.PictureBox(196),
				ZIndex = 5,
			}),
			Lettered.Words({
				Name = "StarName",
				AnchorPoint = CENTRE,
				Position = UDim2.fromOffset(Layout.WIDTH / 2, 268),
				Text = function()
					return star().Name
				end,
				Size = 46,
				Color = Theme.Rarities.Legendary.Accent,
				MaxWidth = Layout.WIDTH - 50,
				ZIndex = 5,
			}),
			create("TextLabel")({
				Name = "StarLine",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromOffset(Layout.WIDTH / 2, 300),
				Size = UDim2.fromOffset(Layout.WIDTH - 56, 54),
				BackgroundTransparency = 1,
				FontFace = Theme.Font.DisplayBold,
				TextSize = 21,
				TextColor3 = Palette.White,
				TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Top,
				Text = function()
					return star().Line
				end,
				ZIndex = 5,
			}),
			Heading.Rule({ Width = Layout.WIDTH - 60 }, { Position = UDim2.fromOffset(30, 368) }),
			Mock.Promise(opened, Layout.WIDTH - 60, { Position = UDim2.fromOffset(Layout.WIDTH / 2, 384) }),
		})
		local odds = Mock.Odds(shares, Layout.WIDTH, {
			Position = UDim2.fromOffset(0, Layout.STAR_HEIGHT + Layout.ODDS_GAP),
		})

		local cards = table.create(#items)
		for index, one in items do
			local accent = Theme.Rarities[one.Rarity].Accent
			local has = derive(function(): boolean
				return owned()[index] == true
			end)
			local flash = function(): number
				return if index == prize then struck(times.EndAt, 0.4) else 0
			end
			local at = cardAt(index)
			cards[index] = Components.Card({
				Accent = accent,
				Tint = 0.35,
				Band = Layout.BAND,
				GlowTransparency = function()
					return 0.8 - 0.7 * flash()
				end,
			}, {
				Name = one.Name,
				AnchorPoint = CENTRE,
				Position = UDim2.fromOffset(at.X, at.Y),
				Size = UDim2.fromOffset(Layout.CARD.X, Layout.CARD.Y),
				ZIndex = if index == prize then 6 else 4,
				create("UIScale")({
					Scale = function()
						return 1 + 0.3 * flash()
					end,
				}),
				Components.Picture(one.Picture, {
					AnchorPoint = CENTRE,
					Position = UDim2.fromOffset(Layout.CARD.X / 2, (Layout.CARD.Y - Layout.BAND) / 2 + 1),
					Size = Components.PictureBox(60),
					ImageColor3 = function()
						return if has() then Color3.fromRGB(86, 78, 116) else Palette.White
					end,
					ZIndex = 4,
				}),
				Lettered.Words({
					Name = "Chance",
					AnchorPoint = CENTRE,
					Position = UDim2.new(0.5, 0, 1, -Layout.BAND / 2 - 1),
					Text = function()
						return Mock.Percent(each()[index])
					end,
					IsVerbatim = true,
					Size = 20,
					Color = accent,
					Visible = function()
						return not has()
					end,
					ZIndex = 5,
				}),
				Lettered.Picture({
					Name = "Tick",
					Picture = EIcons.Check,
					Longest = 24,
					LetterSize = 22,
					Weight = Lettered.GLYPH_WEIGHT,
					Color = Palette.Green,
					AnchorPoint = CENTRE,
					Position = UDim2.new(0.5, 0, 1, -Layout.BAND / 2 - 1),
					Visible = has,
					ZIndex = 5,
				}),
			})
		end
		local right = Components.Panel({ Tall = true, Brackets = true }, {
			Name = "Right",
			Size = UDim2.fromScale(1, 1),
			Heading.Title("Section", { Text = "IN THE BOX" }, { Position = UDim2.fromOffset(22, 34) }),
			Heading.Info({
				Text = function()
					return if isWon() then "8 / 24 YOURS" else "7 / 24 YOURS"
				end,
			}, { Position = UDim2.fromOffset(Layout.WIDTH - 22, 34) }),
			cards,
		})

		local function side(name: string, x: number, travel: number, panels: { Frame }): Frame
			return create("Frame")({
				Name = name,
				Position = function()
					return UDim2.fromOffset(x + math.round(travel * away()), Layout.PANEL_Y)
				end,
				Size = UDim2.fromOffset(Layout.WIDTH, Layout.PANEL_HEIGHT),
				BackgroundTransparency = 1,
				ZIndex = 3,
				Components.FadeGroup(name, function(): number
					return 1 - 0.75 * away()
				end, { Size = UDim2.fromScale(1, 1) }, panels),
			})
		end

		-- ============================== The buttons ==============================
		local pressPop = function(): number
			return 0.12 * struck(0, 0.2)
		end
		local grownBack = derive(function(): number
			return if t() < backAt then 0 else Motion.Decelerate(Progress(t(), backAt + 0.1, 0.3))
		end)
		local openGrown = function(): number
			return if t() < 0 then 1 else 1 - Motion.Accelerate(Progress(t(), 0.1, 0.16))
		end
		local none = function(): number
			return 0
		end
		local home = Vector2.new(Layout.RIGHT, Layout.PANEL_Y) + cardAt(prize) - Vector2.new(0, Layout.BAND / 2)

		return Mock.Mount(state, {
			Step = function()
				-- The Gems run down as the box is pressed.
				local at = state.Now() - pressedAt
				local gone = if at < 0 then 0 else Motion.Out(Progress(at, 0.02, 0.4))
				state.Gems(Mock.GEMS - math.round(Mock.PRICE * gone))
			end,
			Jolt = function(): number
				local jolt = 0
				for index, land in lands do
					jolt += (3 + 3 * index) * Mock.Struck(t(), land, 0.22)
				end
				return jolt - 16 * Mock.Struck(t(), burstAt, 0.3)
			end,
			Content = {
				TabBar.Build({
					Tabs = {
						{ Word = "MONSTER BOX", Glyph = EIcons.Skull },
						{ Word = "TOY BOX", Glyph = EIcons.GiftBox },
						{ Word = "SHELF", Glyph = EIcons.Hanger },
					},
					Picked = function()
						return if boxName == "Monster" then 1 else 2
					end,
					PickedAt = function()
						return -math.huge
					end,
					Pick = function() end,
					IsOpen = function()
						return true
					end,
					OpenedAt = function()
						return 0
					end,
					Now = state.Now,
					Elapsed = function()
						return 60
					end,
					Origin = function()
						return Vector2.new(480, 84)
					end,
					Width = 960,
					Centered = true,
				}),
				rays,
				motes,
				box,
				throws,
				side("Left", Layout.LEFT, -60, { left, odds }),
				side("Right", Layout.RIGHT, 60, { right }),
				Lettered.Words({
					Name = "Never",
					AnchorPoint = CENTRE,
					Position = UDim2.fromOffset(960, 218),
					Text = "NEVER THE SAME ONE TWICE",
					Size = 30,
					Color = Palette.Lavender,
					TextTransparency = away,
					ZIndex = 3,
				}),
				Mock.Button({
					Word = "OPEN",
					Kind = "Go",
					Price = Mock.PRICE,
					Center = Layout.OPEN,
					Size = Vector2.new(470, 104),
					TextSize = 50,
					Grown = openGrown,
					Pop = pressPop,
					ZIndex = 9,
				}),
				Mock.Button({
					Word = "WEAR IT",
					Kind = "Gold",
					Center = Layout.OPEN - Vector2.new(222, 0),
					Size = Vector2.new(330, 104),
					TextSize = 46,
					Grown = grownBack,
					Pop = none,
					ZIndex = 9,
				}),
				Mock.Button({
					Word = "OPEN",
					Kind = "Go",
					Price = Mock.PRICE,
					Center = Layout.OPEN + Vector2.new(180, 0),
					Size = Vector2.new(410, 104),
					TextSize = 44,
					Grown = grownBack,
					Pop = none,
					ZIndex = 9,
				}),
				Mock.Caption(),
				ExitButton.Build(away, function() end),
				if moment == "Film"
					then Mock.Reveal({
						Item = items[prize],
						Since = t,
						PressedAt = pressedAt,
						LeaveAt = burstAt + Timing.OUT,
						From = Layout.FEET - Vector2.new(0, 250),
						FromSize = 180,
						To = home,
						ToSize = 60,
						Dark = 0.86,
					})
					else nil,
			},
		})
	end,
}
