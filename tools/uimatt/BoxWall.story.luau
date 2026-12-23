-- MOCK-UP B of the cosmetic boxes' screen, THE WALL (PlanCosmeticBoxes.md): all 24 pieces on one wall, each with its
-- name, its picture and its own chance, the ones owned ticked; the box small at the right with the promise and the odds.
-- Opened, the pieces still to win light up and are knocked out half at a time until one is left, which comes out of its
-- own card (UI/Reveal) and goes back into it, won. Nothing here is in the game (BoxMock). Drawn and filmed by
-- Assets/ui/cosmetic_boxes/render.py.
-- Moment: Rest, Won (after it, WEAR IT up), Film (pressed 0.6 s in). Box: Monster or Toy. Prize: the star or a Common.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local UI = StarterPlayer.StarterPlayerScripts.GlobalClient.UI
local vide = require(ReplicatedStorage.Packages.vide)
local Mock = require(ReplicatedStorage:WaitForChild("UiStories").BoxMock)
local Components = require(UI.Components)
local ExitButton = require(UI.ExitButton)
local Hand = require(UI.Hand)
local ItemCard = require(UI.ItemCard)
local Lettered = require(UI.Lettered)
local Motion = require(UI.Motion)
local Reveal = require(UI.Reveal)
local TabBar = require(UI.TabBar)
local Theme = require(UI.Theme)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local CENTRE = Vector2.new(0.5, 0.5)

local Layout = table.freeze({
	WALL = Vector2.new(48, 104),
	WALL_SIZE = Vector2.new(1370, 836),
	COLUMNS = 6,
	CARD = Vector2.new(196, 160),
	GAP = Vector2.new(20, 17),
	CARDS_X = 47,
	CARDS_Y = 116,
	SIDE_X = 1448,
	SIDE_WIDTH = 424,
	BOX_HEIGHT = 606,
	ODDS_GAP = 24,
})

local Timing = table.freeze({
	-- The light runs over what is still to win, a step a diagonal.
	LIT = 0.12,
	LIT_STEP = 0.03,
	-- Each knock-out, how many are left after it, and how long the last one stands alone.
	KNOCKS = { 0.75, 1.3, 1.8, 2.25, 2.8 },
	LEFT = { 9, 5, 3, 2, 1 },
	ALONE = 0.5,
	OUT = 0.26,
	BACK = 0.05,
})

local function cardAt(index: number): Vector2
	local column, row = (index - 1) % Layout.COLUMNS, math.floor((index - 1) / Layout.COLUMNS)
	return Vector2.new(
		Layout.CARDS_X + column * (Layout.CARD.X + Layout.GAP.X) + Layout.CARD.X / 2,
		Layout.CARDS_Y + row * (Layout.CARD.Y + Layout.GAP.Y) + Layout.CARD.Y / 2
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
		local struck = function(at: number, seconds: number): number
			return Mock.Struck(t(), at, seconds)
		end

		-- ============================== When ==============================
		-- Who is knocked out when: a plain shuffle, so what is left near the end says nothing about what comes.
		local order = {}
		for index in items do
			if not Mock.OWNED[index] and index ~= prize then table.insert(order, index) end
		end
		Random.new(5):Shuffle(order)
		local outAt: { [number]: number } = {}
		local knocked = 0
		for knock, at in Timing.KNOCKS do
			local until_ = #order + 1 - Timing.LEFT[knock]
			for place = knocked + 1, until_ do
				outAt[order[place]] = at
			end
			knocked = until_
		end
		local aloneAt = Timing.KNOCKS[#Timing.KNOCKS]
		local leaveAt = aloneAt + Timing.ALONE
		local times = Reveal.Times(leaveAt, rarity)
		local backAt = times.EndAt + Timing.BACK

		local owned = derive(function(): { [number]: boolean }
			local has = table.clone(Mock.OWNED)
			if t() >= times.EndAt then has[prize] = true end
			return has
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
		local isBusy = derive(function(): boolean
			return t() >= 0 and t() < backAt
		end)
		local away = derive(function(): number
			return Mock.Away(t(), 0.1, backAt, 0.3)
		end)

		-- ============================== The wall ==============================
		local cards = table.create(#items)
		for index, one in items do
			local accent = Theme.Rarities[one.Rarity].Accent
			local column, row = (index - 1) % Layout.COLUMNS, math.floor((index - 1) / Layout.COLUMNS)
			local litAt = Timing.LIT + Timing.LIT_STEP * (column + row)
			local has = derive(function(): boolean
				return owned()[index] == true
			end)
			local at = cardAt(index)
			local gone = outAt[index]
			-- 0 bright to 1 dark: out of it, or owned while the rest are played for.
			local dark = derive(function(): number
				if not isBusy() then return if has() then 0.55 else 0 end
				if Mock.OWNED[index] then return 0.55 + 0.2 * away() end
				if gone and t() >= gone then return 0.8 * Motion.Out(Progress(t(), gone, 0.16)) end
				return 0
			end)
			local isIn = derive(function(): boolean
				return isBusy() and not Mock.OWNED[index] and (gone == nil or t() < gone)
			end)
			local flash = function(): number
				if index == prize then
					return math.max(struck(litAt, 0.3) * 0.7, struck(aloneAt, 0.4), struck(times.EndAt, 0.45))
				end
				return if Mock.OWNED[index] then 0 else struck(litAt, 0.3) * 0.7
			end
			local pop = function(): number
				if Mock.OWNED[index] or not isBusy() then
					return if index == prize then 0.22 * struck(times.EndAt, 0.4) else 0
				end
				-- Knocked out it drops back; every knock survived stands it out a little more.
				if gone and t() >= gone then return -0.1 * Motion.Out(Progress(t(), gone, 0.16)) end
				local lift = 0.05 * struck(litAt, 0.3)
				for _, knock in Timing.KNOCKS do
					lift += 0.07 * struck(knock, 0.35)
				end
				if index == prize then
					lift += 0.1 * Motion.Out(Progress(t(), aloneAt, 0.2)) + 0.02 * math.sin((t() - aloneAt) * 40) * Progress(
						t(),
						aloneAt,
						Timing.ALONE
					)
				end
				return lift
			end
			cards[index] = ItemCard.Build({
				Name = one.Name,
				Size = Layout.CARD,
				Position = UDim2.fromOffset(at.X, at.Y),
				ZIndex = function()
					return if index == prize and t() >= 0 then 6 else 4
				end,
				Hand = Hand.React("Operate"),
				Accent = accent,
				Title = one.Name,
				Pop = pop,
				Flash = flash,
				Ring = if index == prize
					then function()
						if t() < aloneAt then return 0 end
						return Progress(t(), if t() < times.EndAt then aloneAt else times.EndAt, 0.45)
					end
					else nil,
				GlowLift = function()
					return if isIn() then 0.45 else 0
				end,
				Picture = Components.Picture(one.Picture, {
					AnchorPoint = CENTRE,
					Position = UDim2.new(0.5, 26, 0.5, 2),
					Size = Components.PictureBox(98),
					-- Out of its card while the reveal has it.
					Visible = function()
						return not (index == prize and t() >= leaveAt and t() < times.EndAt)
					end,
					ZIndex = 4,
				}),
				Children = {
					create("Frame")({
						Name = "Dark",
						Size = UDim2.fromScale(1, 1),
						BackgroundColor3 = Color3.fromRGB(8, 5, 20),
						BorderSizePixel = 0,
						BackgroundTransparency = function()
							return 1 - dark()
						end,
						Visible = function()
							return dark() > 0.01
						end,
						ZIndex = 6,
						create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
					}),
					Lettered.Words({
						Name = "Chance",
						AnchorPoint = Vector2.new(0, 0.5),
						Position = UDim2.fromOffset(13, 26),
						Text = function()
							return Mock.Percent(each()[index])
						end,
						IsVerbatim = true,
						Size = 24,
						Color = accent,
						TextXAlignment = Enum.TextXAlignment.Left,
						Visible = function()
							return not has() and not isBusy()
						end,
						ZIndex = 5,
					}),
					Lettered.Picture({
						Name = "Tick",
						Picture = EIcons.Check,
						Longest = 38,
						LetterSize = 34,
						Weight = Lettered.GLYPH_WEIGHT,
						Color = Palette.Green,
						Tint = Palette.Green,
						AnchorPoint = CENTRE,
						Position = UDim2.fromOffset(30, 30),
						Visible = has,
						ZIndex = 8,
						create("UIScale")({
							Scale = function()
								return if index == prize then 1 + 1.2 * struck(times.EndAt, 0.3) else 1
							end,
						}),
					}),
				},
			})
		end

		-- ============================== The box ==============================
		local color = derive(function(): Color3
			return if t() >= aloneAt and t() < backAt then Theme.Rarities[rarity].Accent else Palette.Violet
		end)
		local hop = derive(function(): { number }
			local rise, squash = 0, 0
			for index, at in Timing.KNOCKS do
				local up, flat = Mock.Hop(t(), at - Mock.HOP_LANDS)
				rise += up * (10 + 5 * index)
				squash += flat * 0.8
			end
			return { rise, squash + 0.1 * math.sin(state.Now() * 2.1) * (1 - away()) + struck(leaveAt, 0.35) }
		end)
		-- WEAR IT comes in under the box, which makes room for it.
		local won = derive(function(): number
			return if t() < backAt then 0 else Motion.Out(Progress(t(), backAt, 0.3))
		end)
		local side = {
			Components.Panel({ Tall = true, Brackets = true }, {
				Name = "BoxPanel",
				Position = UDim2.fromOffset(Layout.SIDE_X, Layout.WALL.Y),
				Size = UDim2.fromOffset(Layout.SIDE_WIDTH, Layout.BOX_HEIGHT),
				ZIndex = 3,
				Mock.Promise(opened, Layout.SIDE_WIDTH - 60, {
					Position = UDim2.fromOffset(Layout.SIDE_WIDTH / 2, 22),
				}),
				Mock.Box({
					Name = boxName,
					Size = 340,
					At = function()
						return Vector2.new(Layout.SIDE_WIDTH / 2, 476 - 106 * won())
					end,
					Rise = function()
						return hop()[1]
					end,
					Squash = function()
						return hop()[2]
					end,
					Light = function()
						local held = 0
						for index, at in Timing.KNOCKS do
							if t() >= at and t() < backAt then held = 0.12 * index + 0.3 * struck(at, 0.3) end
						end
						return held
					end,
					Color = color,
					Lid = function(): (Vector2, number, number)
						if t() < leaveAt or t() >= backAt + 0.24 then return Vector2.zero, 0, 0 end
						if t() < backAt then
							local k = Progress(t(), leaveAt, 0.6)
							return Vector2.new(110 * k, -560 * Motion.Decelerate(k)), 160 * k, if k >= 1 then 1 else 0
						end
						return Vector2.new(0, -200 * (1 - Motion.Accelerate(Progress(t(), backAt, 0.24)))), 0, 0
					end,
					ZIndex = 5,
				}),
			}),
			Mock.Odds(shares, Layout.SIDE_WIDTH, {
				Position = UDim2.fromOffset(Layout.SIDE_X, Layout.WALL.Y + Layout.BOX_HEIGHT + Layout.ODDS_GAP),
				ZIndex = 3,
			}),
		}
		local buttonAt = Vector2.new(Layout.SIDE_X + Layout.SIDE_WIDTH / 2, Layout.WALL.Y + Layout.BOX_HEIGHT - 66)
		local wearAt = buttonAt - Vector2.new(0, 106)

		return Mock.Mount(state, {
			Step = function()
				local at = state.Now() - pressedAt
				local gone = if at < 0 then 0 else Motion.Out(Progress(at, 0.02, 0.4))
				state.Gems(Mock.GEMS - math.round(Mock.PRICE * gone))
			end,
			Jolt = function(): number
				local jolt = 10 * struck(leaveAt, 0.25)
				for index, at in Timing.KNOCKS do
					jolt += (2 + 1.5 * index) * struck(at, 0.2)
				end
				return jolt
			end,
			Content = {
				Components.Panel({ Tall = true, Brackets = true }, {
					Name = "Wall",
					Position = UDim2.fromOffset(Layout.WALL.X, Layout.WALL.Y),
					Size = UDim2.fromOffset(Layout.WALL_SIZE.X, Layout.WALL_SIZE.Y),
					ZIndex = 3,
				}),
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
						return Layout.WALL
					end,
					Width = Layout.WALL_SIZE.X,
					Info = function()
						return if t() >= times.EndAt then "8 / 24 YOURS" else "7 / 24 YOURS"
					end,
					HasRule = true,
				}),
				create("Frame")({
					Name = "Cards",
					Position = UDim2.fromOffset(Layout.WALL.X, Layout.WALL.Y),
					Size = UDim2.fromOffset(Layout.WALL_SIZE.X, Layout.WALL_SIZE.Y),
					BackgroundTransparency = 1,
					ZIndex = 5,
					cards,
				}),
				side,
				Mock.Button({
					Word = "OPEN",
					Kind = "Go",
					Price = Mock.PRICE,
					Center = buttonAt,
					Size = Vector2.new(364, 88),
					TextSize = 40,
					Grown = function()
						return if isBusy()
							then 1 - Motion.Accelerate(Progress(t(), 0.1, 0.16))
							elseif t() < 0 then 1
							else Motion.Decelerate(Progress(t(), backAt + 0.1, 0.3))
					end,
					Pop = function()
						return 0.12 * struck(0, 0.2)
					end,
					ZIndex = 9,
				}),
				Mock.Button({
					Word = "WEAR IT",
					Kind = "Gold",
					Center = wearAt,
					Size = Vector2.new(364, 82),
					TextSize = 44,
					Grown = function()
						return if t() < backAt then 0 else Motion.Decelerate(Progress(t(), backAt + 0.1, 0.3))
					end,
					Pop = function()
						return 0
					end,
					ZIndex = 9,
				}),
				Mock.Caption(),
				ExitButton.Build(away, function() end),
				if moment == "Film"
					then Mock.Reveal({
						Item = items[prize],
						Since = t,
						PressedAt = pressedAt,
						LeaveAt = leaveAt,
						From = Layout.WALL + cardAt(prize) + Vector2.new(26, -20),
						FromSize = 98,
						To = Layout.WALL + cardAt(prize) + Vector2.new(26, -20),
						ToSize = 98,
						Dark = 0.86,
					})
					else nil,
			},
		})
	end,
}
