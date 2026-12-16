--!nonstrict
-- The admin panel's left side: everybody in the server, each a row to pick or let go, and EVERYONE over them. What a
-- press gives flies into its player's row (Flights): the row punches, flashes and throws up what it got. An action for
-- the whole match needs nobody, and dims the list.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Parent.Components)
local Hand = require(script.Parent.Parent.Hand)
local Heading = require(script.Parent.Parent.Heading)
local Motion = require(script.Parent.Parent.Motion)
local ScreenMotion = require(script.Parent.Parent.ScreenMotion)
local Scrollbar = require(script.Parent.Parent.Scrollbar)
local Theme = require(script.Parent.Parent.Theme)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Label = Parts.Label
local Shared = ScreenMotion.Timing

local WIDTH = Parts.Layout.PLAYERS_WIDTH

-- In px from the panel's top left. A row's brackets open 8 out, so rows stand 18 apart.
local Layout = table.freeze({
	TITLE = Vector2.new(28, 48),
	COUNT_RIGHT = WIDTH - 28,
	RULE = Vector2.new(28, 96),
	WINDOW = 106,
	FIRST = 18,
	ROW_X = 24,
	ROW = Vector2.new(WIDTH - 24 - Scrollbar.Room.CONTENT_FROM_RIGHT, 76),
	PITCH = 94,
	FACE = 54,
	NAME_X = 78,
	NAME_TEXT = 25,
	USER_TEXT = 20,
	TICK = 30,
})

local Timing = table.freeze({
	-- A thing landing: the row's flash, its punch, and its tag rising off it and away.
	FLASH = 0.5,
	PUNCH = 0.34,
	PUNCH_SCALE = 0.07,
	TAG = 1.1,
	TAG_RISE = 26,
	-- A row coming in as its player joins.
	JOIN = 0.36,
	PICK_PERIOD = 0.22,
	TICK_DAMPING = 0.55,
	DIM_PERIOD = 0.25,
	DIM = 0.9,
})

local ROW_ACCENT = Color3.fromRGB(118, 93, 180)
local LOSS = Theme.Rarities.Mythic.Accent
local ROW_FACE = Color3.fromRGB(26, 17, 48)

local Players = {}

-- Where player `index`'s row stands in the list (1 the first player, under EVERYONE), its middle, in the canvas's px.
local function rowMiddle(index: number): number
	return Layout.FIRST + Layout.PITCH * index + Layout.ROW.Y / 2
end

-- The middle of `userId`'s row on the page, where a flight lands: held inside the window when it is scrolled out.
function Players.RowAt(state: Types.TAdminState, userId: number): Vector2
	local index = 1
	for at, player in state.Players() do
		if player.UserId == userId then index = at end
	end
	local y = Layout.WINDOW + rowMiddle(index) - state.ListScroll()
	local height = Parts.Height(state)

	return Vector2.new(
		Parts.Layout.PLAYERS_X + Layout.ROW_X + Layout.FACE / 2 + 12,
		state.Top() + math.clamp(y, Layout.WINDOW + 20, height - 30)
	)
end

type TRow = {
	Name: string,
	Y: () -> number,
	Dealt: () -> number,
	IsPicked: () -> boolean,
	Face: Instance,
	Title: string,
	Subtitle: string | () -> string,
	GotAt: (() -> number)?,
	GotText: (() -> string)?,
	IsLoss: (() -> boolean)?,
	Activated: () -> (),
}

local function row(state: Types.TAdminState, spec: TRow): TextButton
	local hand = Hand.React("Operate")
	local picked = Hand.Spring(function(): number
		return if spec.IsPicked() then 1 else 0
	end, Timing.PICK_PERIOD)
	local tick = Hand.Spring(function(): number
		return if spec.IsPicked() then 1 else 0
	end, Timing.PICK_PERIOD, Timing.TICK_DAMPING)
	-- 0 to 1 from the last thing that landed; 1 for a row that never got any, which reads no clock.
	local gotAt = spec.GotAt
	local function since(seconds: number): () -> number
		return derive(function(): number
			local at = if gotAt then gotAt() else -math.huge
			return if at == -math.huge then 1 else Progress(state.Now(), at, seconds)
		end)
	end
	local flash, punch, tag = since(Timing.FLASH), since(Timing.PUNCH), since(Timing.TAG)
	local lit = function(): number
		return (1 - flash()) ^ 2
	end
	-- Green as it gets something, red as something is taken.
	local isLoss = spec.IsLoss
	local gain = function(): Color3
		return if isLoss and isLoss() then LOSS else Palette.Green
	end

	return Components.Button({
		Name = spec.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(Layout.ROW_X + Layout.ROW.X / 2, math.round(spec.Y()))
		end,
		Size = UDim2.fromOffset(Layout.ROW.X, Layout.ROW.Y),
		BackgroundTransparency = 1,
		ZIndex = function()
			return if tag() < 1 then 6 else 3
		end,
		Activated = function()
			hand.Commit()
			spec.Activated()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return Motion.Decelerate(spec.Dealt()) * (hand.Scale() + Timing.PUNCH_SCALE * Motion.Bump(punch()))
			end,
		}),
		Components.Card({
			Accent = ROW_ACCENT,
			Face = ROW_FACE,
			Tint = 0.1,
			Edge = 2,
			Wide = true,
			Glow = function()
				return ROW_ACCENT:Lerp(Palette.Pink, picked()):Lerp(gain(), lit())
			end,
			GlowTransparency = function()
				return 0.8 - 0.35 * picked() - 0.15 * hand.Light() - 0.3 * lit()
			end,
			Brackets = hand.Rise,
			BracketLength = 18,
			BracketTransparency = function()
				return 0.65 - 0.45 * picked() - 0.2 * hand.Light()
			end,
			BracketsClosed = spec.IsPicked,
		}, {
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 6),
			Components.Sheen(hand.Glint, 3),
			create("Frame")({
				Name = "Face",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 12, 0.5, 0),
				Size = UDim2.fromOffset(Layout.FACE, Layout.FACE),
				BackgroundTransparency = 1,
				ZIndex = 4,
				spec.Face,
			}),
			Label({
				Name = "Title",
				Position = UDim2.fromOffset(Layout.NAME_X, 13),
				Size = UDim2.fromOffset(Layout.ROW.X - Layout.NAME_X - 48, Layout.NAME_TEXT),
				TextSize = Layout.NAME_TEXT,
				TextTruncate = Enum.TextTruncate.AtEnd,
				AutoLocalize = false,
				Text = spec.Title,
			}),
			Label({
				Name = "Subtitle",
				Position = UDim2.fromOffset(Layout.NAME_X, 42),
				Size = UDim2.fromOffset(Layout.ROW.X - Layout.NAME_X - 48, Layout.USER_TEXT),
				FontFace = Font.DisplayBold,
				TextSize = Layout.USER_TEXT,
				TextColor3 = Palette.Lavender,
				TextTruncate = Enum.TextTruncate.AtEnd,
				AutoLocalize = false,
				Text = spec.Subtitle,
			}),
			Components.Picture(EIcons.Check, {
				Name = "Tick",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(1, -26, 0.5, 0),
				Size = Components.PictureBox(Layout.TICK),
				ImageColor3 = Palette.Green,
				Visible = function()
					return tick() > 0.02
				end,
				ZIndex = 5,
				create("UIScale")({
					Scale = function()
						return math.max(tick(), 0)
					end,
				}),
			}),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = gain,
				BorderSizePixel = 0,
				ZIndex = 3,
				Visible = function()
					return lit() > 0.01
				end,
				BackgroundTransparency = function()
					return 1 - 0.7 * lit()
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			}),
		}),
		if spec.GotText
			then Components.Tag({
				Accent = gain,
				IsInk = function()
					return not (isLoss and isLoss())
				end,
				Text = spec.GotText,
				Height = 34,
				TextSize = 22,
				AutoLocalize = false,
				Transparency = derive(function(): number
					-- Whole until its last third, then away.
					return math.clamp((tag() - 0.65) / 0.35, 0, 1)
				end),
			}, {
				Name = "Got",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = function()
					return UDim2.new(1, -8, 0, 6 - math.round(Timing.TAG_RISE * Motion.Out(tag())))
				end,
				Visible = function()
					return tag() < 1
				end,
				ZIndex = 9,
				create("UIScale")({
					Scale = function()
						return Motion.OutBack(math.clamp(tag() * Timing.TAG / 0.22, 0, 1))
					end,
				}),
			})
			else nil,
	}) :: TextButton
end

local function headshot(player: Types.TPlayer): Frame
	return create("Frame")({
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Palette.Ink,
		BorderSizePixel = 0,
		ZIndex = 4,
		create("UICorner")({ CornerRadius = UDim.new(0, 5) }),
		create("ImageLabel")({
			Name = "Head",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = Parts.HeadOf(player.UserId),
			ZIndex = 4,
			create("UICorner")({ CornerRadius = UDim.new(0, 5) }),
		}),
		Components.Border(5, { { Name = "Edge", Px = 2, Color = ROW_ACCENT } }, 5),
	})
end

function Players.Build(
	state: Types.TAdminState,
	actions: Types.TAdminActions,
	elapsed: () -> number,
	shown: () -> number
): { any }
	local slide = derive(function(): number
		return ScreenMotion.Title(state.IsOpen(), elapsed(), Shared.TITLE_DELAY)
	end)
	local titleShown = function(): number
		if not state.IsOpen() then return 1 end
		return ScreenMotion.Shown(true, elapsed(), Shared.TITLE_DELAY)
	end
	local count = derive(function(): number
		return #state.Players()
	end)
	local chosenCount = derive(function(): number
		local chosen, total = state.Chosen(), 0
		for _, player in state.Players() do
			if chosen[player.UserId] then
				total += 1
			end
		end
		return total
	end)
	local windowHeight = function(): number
		return Parts.Height(state) - Layout.WINDOW - Scrollbar.Room.BOTTOM
	end
	-- Where the rows stand in the open's wave: EVERYONE the first.
	local function dealt(index: number, bornAt: number?): () -> number
		return derive(function(): number
			if not state.IsOpen() then return 1 end
			local opened = state.ToggledAt() + ScreenMotion.Deal(0, index, 1, nil, 0.3)
			return Progress(state.Now(), math.max(opened, bornAt or -math.huge), Shared.DEAL)
		end)
	end

	-- A player here as the panel was built is in with its wave; one who joins later grows in on their own.
	local isBuilt = false
	local rows = vide.values(state.Players, function(player: Types.TPlayer, index: () -> number): TextButton
		local y = Hand.Spring(function(): number
			return rowMiddle(index())
		end, 0.3, 0.85)
		local bornAt = if isBuilt then vide.untrack(state.Now) else nil
		if bornAt then actions.Stir(Timing.JOIN) end
		return row(state, {
			Name = `Player{player.UserId}`,
			Y = y,
			Dealt = dealt(vide.untrack(index) + 1, bornAt),
			IsPicked = derive(function(): boolean
				return state.Chosen()[player.UserId] == true
			end),
			Face = headshot(player),
			Title = if player.IsSelf then "YOU" else player.DisplayName,
			Subtitle = `@{player.Name}`,
			GotAt = player.GotAt,
			GotText = player.GotText,
			IsLoss = player.IsLoss,
			Activated = function()
				actions.TogglePlayer(player.UserId)
			end,
		})
	end)
	isBuilt = true

	local everyone = row(state, {
		Name = "Everyone",
		Y = function(): number
			return rowMiddle(0)
		end,
		Dealt = dealt(1),
		IsPicked = derive(function(): boolean
			return count() > 0 and chosenCount() == count()
		end),
		Face = Components.Picture(EIcons.Squad, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = Components.PictureBox(48),
			ZIndex = 4,
		}),
		Title = "EVERYONE",
		Subtitle = function(): string
			return if count() == 1 then "1 player here" else `{count()} players here`
		end,
		Activated = actions.ToggleAll,
	})

	local holder, window = Scrollbar.Window({
		Name = "PlayerList",
		Width = WIDTH,
		Top = Layout.WINDOW,
		Height = windowHeight,
		Canvas = function(): number
			return rowMiddle(count()) + Layout.ROW.Y / 2 + Scrollbar.Room.UNDER
		end,
		Shown = shown,
		ZIndex = 3,
	}, { everyone, rows })
	window:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		state.ListScroll(window.CanvasPosition.Y / Scrollbar.Units(window))
	end)

	-- The list gives way while the action needs nobody.
	local isForAll = derive(function(): boolean
		local action = state.Picked()
		return action ~= nil and action.Target == "Server"
	end)
	local dim = Hand.Spring(function(): number
		return if isForAll() then 1 else 0
	end, Timing.DIM_PERIOD)

	return {
		Heading.Title("Panel", {
			Text = "PLAYERS",
			Glyph = EIcons.Squad,
			Slide = slide,
			Shown = titleShown,
		}, {
			Position = UDim2.fromOffset(Layout.TITLE.X, Layout.TITLE.Y),
		}),
		Heading.Info({
			Text = function(): string
				return `{chosenCount()} PICKED`
			end,
			Slide = slide,
			Shown = titleShown,
		}, {
			Position = UDim2.fromOffset(Layout.COUNT_RIGHT, Layout.TITLE.Y),
		}),
		Heading.Rule({
			Width = WIDTH - 2 * Layout.RULE.X,
			Drawn = function(): number
				return ScreenMotion.Rule(state.IsOpen(), elapsed(), Shared.TITLE_DELAY)
			end,
		}, {
			Position = UDim2.fromOffset(Layout.RULE.X, Layout.RULE.Y),
		}),
		holder,
		create("Frame")({
			Name = "NotNeeded",
			Position = UDim2.fromOffset(8, Layout.WINDOW),
			Size = function()
				return UDim2.fromOffset(WIDTH - 16, windowHeight())
			end,
			BackgroundColor3 = Components.PANEL_FACE,
			BackgroundTransparency = function()
				return 1 - Timing.DIM * dim()
			end,
			BorderSizePixel = 0,
			ZIndex = 7,
			Visible = function()
				return dim() > 0.01
			end,
			Label({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					return UDim2.new(0.5, 0, 0.42, math.round(10 * (1 - dim())))
				end,
				Size = UDim2.fromOffset(WIDTH - 80, 64),
				TextSize = 26,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextTransparency = function()
					return 1 - dim()
				end,
				Text = "NOBODY TO PICK FOR THIS ONE",
				ZIndex = 8,
			}),
		}),
	}
end

return Players
