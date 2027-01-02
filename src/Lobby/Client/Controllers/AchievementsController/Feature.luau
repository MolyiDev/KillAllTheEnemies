--!nonstrict
-- The picked achievement's card, left of the wall: an order's card (OrdersController/Card.Face) with the medal where
-- its picture goes, its rarity over it (and how many players have it, once Roblox's count of its badge says), the day
-- it was earned in place of its count and, for one that gives a title, the title as its wearer will have it. A secret
-- one tells only its hint until it is done. Nothing is stamped on it: a done one is read as often as any (what was that
-- one for?), and a stamp lay over the words. It wears the seal (Medal.Seal) on its medal, and the day, instead.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Medal = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Medal)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Stamp = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Stamp)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local TitleText = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TitleText)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local AchievementsCore = require(ReplicatedStorage.GlobalShared.Core.AchievementsCore)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local Card = require(script.Parent.Parent.OrdersController.Card)
local OrderParts = require(script.Parent.Parent.OrdersController.Parts)
local Finals = require(script.Parent.Finals)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local Beat = Parts.Beat
local Layout = OrderParts.Card
local LIST = AchievementsCore.LIST

-- From the card's top left, in px at 1080: the rarity's tag (its middle), the medal's width, the title's middle between
-- the count and the prizes.
local Look = table.freeze({
	TAG_Y = 30,
	TAG_HEIGHT = 28,
	MEDAL = 166,
	MEDAL_DROP = 12,
	-- The seal's middle from the medal's, on its lower right corner, and its height.
	SEAL = Vector2.new(66, 40),
	SEAL_SIZE = 56,
	TITLE_Y = 458,
	TITLE_TEXT = 23,
	TITLE_PLATE = 32,
	TITLE_PAD = 10,
	-- A pick turns the card over to another: its medal pops.
	POP = 0.16,
	POP_PERIOD = 0.32,
	POP_DAMPING = 0.5,
	-- Its bar fills in the last of the medal's way home.
	FILL = 0.4,
})
local SECRET_NOTE = "A secret one. Find out how."
-- The months' short names, translated where the day is drawn (os.date's are English).
local MONTHS = table.freeze({
	Translate.Mark("JAN"),
	Translate.Mark("FEB"),
	Translate.Mark("MAR"),
	Translate.Mark("APR"),
	Translate.Mark("MAY"),
	Translate.Mark("JUN"),
	Translate.Mark("JUL"),
	Translate.Mark("AUG"),
	Translate.Mark("SEP"),
	Translate.Mark("OCT"),
	Translate.Mark("NOV"),
	Translate.Mark("DEC"),
})

local Feature = {}

-- Everything the shared card reads (Card.TCardMotion), of whichever achievement is picked.
local function motionOf(state: Types.TAchievementsState): Card.TCardMotion
	local entry = derive(function(): AchievementsCore.TAchievement
		return LIST[state.Picked()] or LIST[1]
	end)
	local isDone = derive(function(): boolean
		return state.Done()[entry().Id] == true
	end)
	local finish = derive(function(): Types.TFinish?
		return Parts.FinishOf(state.Replay(), state.Picked())
	end)
	-- Told only once it is done and its moment has played.
	local isSecret = derive(function(): boolean
		if not entry().Hint then return false end
		local its = finish()
		return not isDone() or (its ~= nil and state.Now() < its.StrikeAt)
	end)
	local goal = derive(function(): number
		return if isSecret() then 1 else AchievementsCore.TargetOf(entry())
	end)
	local reached = derive(function(): number
		return if isSecret() then 0 else math.min(state.Progress()[state.Picked()] or 0, goal())
	end)
	local from = derive(function(): number
		local replay = state.Replay()
		local its = finish()
		-- One struck on the wall is on the card only from its strike: it comes up whole.
		if not replay or isSecret() or (its and not its.IsStaged) then return reached() end
		return math.min(replay.From[state.Picked()] or 0, reached())
	end)
	local fillAt = derive(function(): number
		local its = finish()
		if its then return its.LandAt - (if its.IsStaged then Look.FILL else 0) end
		local replay = state.Replay()
		return if replay then replay.FillAt else -math.huge
	end)
	local fillSeconds = derive(function(): number
		return if finish() then Look.FILL else Beat.FILL
	end)
	local isFilling = derive(function(): boolean
		return from() < reached()
	end)
	local count = derive(function(): number
		if not isFilling() then return reached() end
		local start = from()
		return start + (reached() - start) * OrderParts.FillCurve((state.Now() - fillAt()) / fillSeconds())
	end)
	local function timeOf(value: number): number?
		local start, last = from(), reached()
		if value <= start or value > last then return nil end
		return fillAt() + fillSeconds() * OrderParts.FillTimeOf((value - start) / (last - start))
	end
	local stampAt = derive(function(): number?
		if not isDone() then return nil end
		local its = finish()
		return if its then its.LandAt else -math.huge
	end)
	local marked = derive(function(): number
		local at = stampAt()
		if not at then return 0 end
		if at == -math.huge then return 1 end
		return Progress(state.Now(), at + Stamp.LANDS_AFTER, OrderParts.Beat.MARK)
	end)
	-- Reads the clock only for a moment of this look: a card at rest follows no tick.
	local function pulse(at: number?, length: number): number
		if not at or at == -math.huge then return 0 end
		return Parts.Punch(state.Now(), at, length)
	end

	return {
		Order = derive(function(): Card.TWords?
			local current = entry()
			-- Its missions stand where the tip and the bar do.
			if current.Name == TitlesCore.FINAL then
				return {
					Title = current.Title,
					Description = current.Description,
					Note = "",
					Picture = current.Picture,
				}
			end
			if not isSecret() then return current end
			return {
				Title = "???",
				Description = current.Hint or "",
				Note = SECRET_NOTE,
				Picture = current.Picture,
			}
		end),
		Goal = goal,
		Prizes = derive(function()
			return entry().Prizes
		end),
		IsPaid = isDone,
		Count = count,
		Progress = reached,
		TimeOf = timeOf,
		TickAt = derive(function(): number
			if not isFilling() then return -math.huge end
			return timeOf(math.floor(count() + 1e-6)) or -math.huge
		end),
		FullAt = derive(function(): number?
			if not isFilling() or reached() < goal() then return nil end
			return fillAt() + fillSeconds()
		end),
		StampAt = stampAt,
		Marked = marked,
		Lit = function(_: number): number
			return if marked() > 0 then 1 else 0
		end,
		Flash = function(order: number): number
			local at = stampAt()
			return if at and at ~= -math.huge
				then pulse(
					at + Stamp.LANDS_AFTER + OrderParts.Beat.PRIZE_STEP * (order - 1),
					OrderParts.Beat.PRIZE_FLASH
				)
				else 0
		end,
		Wash = function(): number
			local at = stampAt()
			return if at then pulse(at + Stamp.LANDS_AFTER, OrderParts.Beat.WASH) else 0
		end,
		FullFlash = function(): number
			local at = stampAt()
			return if at then pulse(at, OrderParts.Beat.FULL_FLASH) else 0
		end,
		Dip = function(): number
			local at = stampAt()
			return if at then OrderParts.Beat.DIP * pulse(at + Stamp.LANDS_AFTER, OrderParts.Beat.DIP_SECONDS) else 0
		end,
		Accent = derive(function(): Color3
			return Parts.AccentOf(state.Picked()):Lerp(Parts.DONE, marked())
		end),
		Dealt = function(): number?
			return nil
		end,
		-- The day it was earned, once it is stamped: "10,000 / 10,000" says nothing the bar does not.
		Caption = function(): string?
			local at = state.DoneAt()[entry().Id]
			if not at or at <= 0 or marked() <= 0 then return nil end
			local day = os.date("*t", at)
			return Translate.F(
				"{month} {day}, {year}",
				{ month = Translate.T(MONTHS[day.month]), day = string.format("%02d", day.day), year = day.year }
			)
		end,
	}
end

-- How far the medal at `index` has its colour now (the wall's, the card's): filling from where it was last seen, whole
-- from its strike, and a secret one's never told before that.
function Feature.FillOf(state: Types.TAchievementsState, index: number): number
	local entry = LIST[index]
	local target = AchievementsCore.TargetOf(entry)
	local finish = Parts.FinishOf(state.Replay(), index)
	local isDone = state.Done()[entry.Id] == true
	if isDone and (not finish or state.Now() >= finish.StrikeAt) then return 1 end
	if entry.Hint then return 0 end

	local replay = state.Replay()
	local reached = state.Progress()[index] or 0
	if replay then
		local from = replay.From[index] or 0
		if finish then
			reached = from
		elseif from < reached then
			local t = (state.Now() - replay.FillAt) / Beat.FILL
			reached = from + (reached - from) * OrderParts.FillCurve(t)
		end
	end

	-- Short of its goal it never looks whole, and the first step toward it is seen.
	return if reached > 0 then math.clamp(reached / target, 0.07, 0.95) else 0
end

-- The card, placed by its middle by `props`. `grown` is its way in and out with the tab (0 to 1).
function Feature.Build(
	state: Types.TAchievementsState,
	actions: Types.TAchievementsActions,
	grown: () -> number,
	props: { [any]: any }
): Frame
	local hand = Hand.React("Operate")
	local motion = motionOf(state)
	local pop, strikePop = Hand.Kick(Look.POP_PERIOD, Look.POP_DAMPING)
	vide.effect(function()
		local at = state.PickedAt()
		vide.untrack(function()
			if at > state.ShownAt() then strikePop(Look.POP) end
		end)
	end)
	local entry = derive(function(): AchievementsCore.TAchievement
		return LIST[state.Picked()] or LIST[1]
	end)
	local accent = derive(function(): Color3
		return Parts.AccentOf(state.Picked())
	end)

	-- The rarity's word, and beside it how many players have it once that is known.
	local share = derive(function(): number?
		return state.Shares()[state.Picked()]
	end)
	local rarityTag = {
		Accent = accent,
		Text = function(): string
			return Translate.T(Theme.Rarities[entry().Rarity].Text)
		end,
		-- Its pair's half is a share alone (5%).
		AutoLocalize = false,
		IsInk = function(): boolean
			return Theme.Rarities[entry().Rarity].IsInk
		end,
		Height = Look.TAG_HEIGHT,
		TextSize = 20,
	}
	local tagPlace = {
		Name = "Rarity",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.SIZE.X / 2, Look.TAG_Y),
		ZIndex = 6,
	}

	local medal = create("Frame")({
		Name = "MedalPlace",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, Look.MEDAL_DROP),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		create("UIScale")({
			Scale = function()
				return 1 + pop()
			end,
		}),
		Medal.Build({
			Size = Look.MEDAL,
			Accent = accent,
			Picture = function(): string
				return entry().Picture
			end,
			Fill = function(): number
				return Feature.FillOf(state, state.Picked())
			end,
			IsSecret = function(): boolean
				return entry().Hint ~= nil
			end,
			Halo = function(): number
				return if Feature.FillOf(state, state.Picked()) >= 1 then 0.45 else 0
			end,
			ZIndex = 3,
		}, {
			Position = UDim2.fromScale(0.5, 0.5),
		}),
		Medal.Seal(Look.SEAL_SIZE, {
			Name = "Earned",
			Position = UDim2.new(0.5, Look.SEAL.X, 0.5, Look.SEAL.Y),
			Visible = function()
				return motion.Marked() > 0
			end,
			ZIndex = 14,
			create("UIScale")({
				Scale = function()
					return math.max(Motion.OutBack(motion.Marked()), 0.01)
				end,
			}),
		}),
	})

	-- Each title some achievement gives, built as one that gives it is picked.
	local titles = {}
	for _, each in LIST do
		local title = if each.GivesTitle then TitlesCore.ByName[each.GivesTitle] else nil
		if not title then continue end
		titles[title.Name] = function()
			local width = TitleText.Width(title, Look.TITLE_TEXT, true)
			return create("Frame")({
				Name = "Title",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(Layout.SIZE.X / 2, Look.TITLE_Y),
				Size = UDim2.fromOffset(Layout.SIZE.X, Look.TITLE_PLATE),
				BackgroundTransparency = 1,
				ZIndex = 6,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 8),
				}),
				OrderParts.Label({
					Name = "Caption",
					LayoutOrder = 1,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, 20),
					TextSize = 20,
					TextColor3 = Palette.Lavender,
					Text = "TITLE",
					ZIndex = 6,
				}),
				create("Frame")({
					Name = "Plate",
					LayoutOrder = 2,
					Size = function()
						return UDim2.fromOffset(width() + 2 * Look.TITLE_PAD, Look.TITLE_PLATE)
					end,
					BackgroundColor3 = Palette.Ink,
					BorderSizePixel = 0,
					ZIndex = 6,
					create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
					Components.Border(4, { { Name = "Edge", Px = 2, Color = Theme.Rarities[title.Rarity].Accent } }, 8),
					TitleText.Build({
						Title = title,
						TextSize = Look.TITLE_TEXT,
						Clock = state.Now,
						IsAnimated = function(): boolean
							return false
						end,
						-- Its medal is the card's own.
						IsBare = true,
					}, {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						ZIndex = 7,
					}),
				}),
			})
		end
	end

	return create("Frame")({
		Name = "Feature",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y),
		BackgroundTransparency = 1,
		ZIndex = 4,
		create("UIScale")({
			Scale = function()
				return math.max(grown() * hand.Scale(), 0.001)
			end,
		}),
		Components.Button({
			Name = "Hit",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			-- It picks nothing: it only answers the hand, as an order's card does, and is no stop for a pad.
			Selectable = false,
			Activated = hand.Commit,
			hand.Events,
		}),
		create("Frame")({
			Name = "Dipped",
			Size = UDim2.fromScale(1, 1),
			Position = function()
				return UDim2.fromOffset(0, math.round(motion.Dip()))
			end,
			BackgroundTransparency = 1,
			Interactable = false,
			Card.Face({
				Motion = motion,
				Now = state.Now,
				Hand = hand,
				Picture = medal,
				IsStamped = false,
				HasBar = function(): boolean
					return entry().Name ~= TitlesCore.FINAL
				end,
				Mark = function(order: number, picture: GuiObject)
					actions.MarkPrize("Card", order, picture)
				end,
				Children = {
					vide.switch(function(): string
						return if share() then "Shared" else "Alone"
					end)({
						Alone = function()
							return Components.Tag(rarityTag, tagPlace)
						end,
						Shared = function()
							local pair = table.clone(rarityTag)
							pair.Kind = function(): string
								return Parts.ShareWords(share() or 0)
							end
							return Components.TagPair(pair, tagPlace)
						end,
					}),
					vide.show(function(): boolean
						return entry().Name == TitlesCore.FINAL
					end, function()
						return Finals.Build(state)
					end),
					-- The title it gives, as the head tag draws it. It stands: nothing here keeps a clock running.
					vide.switch(function(): string
						return entry().GivesTitle or ""
					end)(titles),
				},
			}),
		}),
		props,
	})
end

return Feature
