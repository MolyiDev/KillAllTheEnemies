--!nonstrict
-- The admin panel's cards: the search and the GIVE and TAKE switch over them, and what the tab (or the search, across every
-- tab) holds as a grid in sections. A card is everything there is to pick: the thing and what is done with it, and in its
-- corner how much of it the player picked has.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local AdminCore = require(ReplicatedStorage.GlobalShared.Core.AdminCore)
local Components = require(script.Parent.Parent.Components)
local Hand = require(script.Parent.Parent.Hand)
local Heading = require(script.Parent.Parent.Heading)
local ItemCard = require(script.Parent.Parent.ItemCard)
local Kept = require(script.Parent.Parent.Kept)
local Motion = require(script.Parent.Parent.Motion)
local ScreenMotion = require(script.Parent.Parent.ScreenMotion)
local Scrollbar = require(script.Parent.Parent.Scrollbar)
local Theme = require(script.Parent.Parent.Theme)
local UiClock = require(script.Parent.Parent.UiClock)
local Options = require(script.Parent.Options)
local Parts = require(script.Parent.Parts)
local Profile = require(script.Parent.Profile)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local Label = Parts.Label
local Shared = ScreenMotion.Timing

local WIDTH = Parts.Layout.CARDS_WIDTH

-- In px from the panel's top left. Cards stand 25 apart: their brackets under a press (UI.md, "Brackets").
local Layout = table.freeze({
	SEARCH = Vector2.new(28, 112),
	SEARCH_SIZE = Vector2.new(540, 50),
	SWITCH_STEP = 140,
	SWITCH_SIZE = Vector2.new(130, 50),
	SEARCH_TEXT = 24,
	WINDOW = 172,
	LEFT = 28,
	COLUMNS = 4,
	CARD = Vector2.new(190, 172),
	STEP = Vector2.new(215, 197),
	PICTURE = 92,
	-- On a card that says how much they have, under its tag.
	PICTURE_UNDER_TAG = 82,
	TAG_DROP = 12,
	-- The profile's room over the first section.
	PROFILE_GAP = 6,
	TITLE_Y = 26,
	TITLE_ROOM = 62,
	SECTION_GAP = 16,
	RULE_WIDTH = 836,
})

local Timing = table.freeze({
	-- The cards going shrink away over this before the ones coming grow in.
	SWEEP = 0.12,
	WAVE_CAP = 0.36,
	BUMP = 0.3,
	BUMP_DAMPING = 0.4,
	BUMP_SCALE = 0.3,
})

local SEARCH = "Search"
-- A page picked off is kept this long, to shrink away.
local LEAVE = Timing.SWEEP + 0.02

local Cards = {}

-- The sections `query` finds in `tabs`: every action whose name, tag or tab holds each of its words, under its tab.
local function found(tabs: { AdminCore.TTab }, query: string): { AdminCore.TSection }
	local words = string.split(string.lower(query), " ")
	local function isFound(text: string): boolean
		for _, word in words do
			if not string.find(text, word, 1, true) then return false end
		end
		return true
	end

	local sections = {}
	for _, tab in tabs do
		local actions = {}
		for _, section in tab.Sections do
			for _, action in section.Actions do
				local text = `{action.Name} {action.Tag or ""} {action.Verb} {tab.Word} {section.Name}`
				if isFound(string.lower(text)) then table.insert(actions, action) end
			end
		end
		if #actions > 0 then table.insert(sections, { Name = tab.Word, Actions = actions }) end
	end

	return sections
end

local function card(
	state: Types.TAdminState,
	actions: Types.TAdminActions,
	action: AdminCore.TAction,
	middle: Vector2,
	dealt: () -> number
): TextButton
	local hand = Hand.React("Take")
	local isPicked = derive(function(): boolean
		local current = state.Picked()
		return current ~= nil and current.Id == action.Id
	end)

	local words = derive(function(): string
		return Parts.HeldWords(state, action)
	end)
	-- With the switch on TAKE, what there is none of to take stands back.
	local isOut = derive(function(): boolean
		return state.IsTaking() and action.Take ~= nil and Parts.HeldOf(state, action) == 0
	end)
	local order = if action.Order
		then derive(function()
			return Parts.Order(state, action)
		end)
		else nil
	-- What they have changed under the panel: the chip pops.
	local bump, strike = Hand.Kick(Timing.BUMP, Timing.BUMP_DAMPING)
	local before: string? = nil
	vide.effect(function()
		local now = words()
		if before and before ~= "" and now ~= "" and now ~= before then
			vide.untrack(function()
				strike(Timing.BUMP_SCALE)
			end)
		end
		before = now
	end)

	return ItemCard.Build({
		Name = action.Id,
		Size = Layout.CARD,
		Position = UDim2.fromOffset(middle.X, middle.Y),
		Hand = hand,
		Accent = Parts.Accent(action),
		Title = if order
			then function(): string
				local current = order()
				return if current then current.Title else action.Name
			end
			else action.Name,
		IsSelected = isPicked,
		Grown = dealt,
		Picture = Components.Picture(
			if order
				then function(): string?
					local current = order()
					return if current then current.Picture else action.Icon
				end
				else action.Icon,
			{
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					return UDim2.new(0.5, 0, 0.5, if words() ~= "" then Layout.TAG_DROP else 0)
				end,
				Size = function()
					return Components.PictureBox(if words() ~= "" then Layout.PICTURE_UNDER_TAG else Layout.PICTURE)
				end,
				ImageColor3 = action.Tint,
				ImageTransparency = function()
					return if isOut() then 0.6 else 0
				end,
			}
		),
		Children = if action.Held
			then {
				Components.Tag({
					Accent = Parts.Accent(action),
					IsQuiet = true,
					Text = words,
					Height = 28,
					TextSize = 20,
					AutoLocalize = false,
				}, {
					Name = "Has",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(Layout.CARD.X / 2, 20),
					Visible = function()
						return words() ~= ""
					end,
					ZIndex = 6,
					create("UIScale")({
						Scale = function()
							return 1 + bump()
						end,
					}),
				}),
			}
			else nil,
		Activated = function()
			actions.Pick(action)
		end,
	})
end

-- One page of sections, the player's profile over them when `hasProfile`. `present` is false once another page is picked;
-- `key` names its window.
local function page(
	state: Types.TAdminState,
	actions: Types.TAdminActions,
	key: string,
	sections: { AdminCore.TSection },
	hasProfile: boolean,
	present: () -> boolean,
	shown: () -> number,
	windowHeight: () -> number
): Frame
	local builtAt = UiClock.Now()
	actions.Stir(Timing.SWEEP + Timing.WAVE_CAP + Shared.DEAL + 0.1)
	-- Where each section starts in the canvas (`y` ends at its bottom) and the one it was opened on, which it opens
	-- scrolled to: known before anything is built, so what is out of the window as it opens comes in already.
	local jumpTo = vide.untrack(state.JumpTo)
	local opensAt = 0
	local sectionTops = table.create(#sections)
	local y = if hasProfile then 14 + Profile.HEIGHT + Layout.PROFILE_GAP else 0
	for sectionIndex, section in sections do
		sectionTops[sectionIndex] = y
		if section.Name == jumpTo then opensAt = y end
		y += (if sectionIndex > 1 then Layout.SECTION_GAP else 0) + Layout.TITLE_ROOM
		y += Layout.STEP.Y * math.ceil(#section.Actions / Layout.COLUMNS)
	end
	local window: ScrollingFrame? = nil
	local isSeen = Scrollbar.Seen(function()
		return window
	end, windowHeight, state.ToggledAt, opensAt)
	-- 0 to 1 as what stands on `row` and `column` of the wave comes in, and back as the page goes. Given its span of
	-- the canvas, one out of the window as it comes in stands at 1 and reads no clock.
	local function dealtAt(row: number, column: number, top: number?, bottom: number?): () -> number
		return derive(function(): number
			if top and bottom and not isSeen(top, bottom) then return 1 end
			if not present() then return 1 - Motion.Accelerate(Progress(state.Now(), state.TabAt(), Timing.SWEEP)) end
			if not state.IsOpen() then return 1 end
			local opened = state.ToggledAt()
				+ ScreenMotion.Deal(ScreenMotion.PanelDelay(2), row, column, nil, Timing.WAVE_CAP)
			local wave = math.min(Shared.DEAL_STAGGER * (row + column - 2), Timing.WAVE_CAP)
			local at = math.max(opened, builtAt + Timing.SWEEP + wave)
			return Motion.Decelerate(Progress(state.Now(), at, Shared.DEAL))
		end)
	end

	local pieces: { any } = {}
	local row = 0
	if hasProfile then
		table.insert(
			pieces,
			Profile.Build(state, actions, dealtAt(1, 1, 14, 14 + Profile.HEIGHT), Vector2.new(Layout.LEFT, 14))
		)
		row += 2
	end
	for sectionIndex, section in sections do
		row += 1
		local top = sectionTops[sectionIndex] + (if sectionIndex > 1 then Layout.SECTION_GAP else 0)
		local came = dealtAt(row, 1, top, top + Layout.TITLE_ROOM)
		table.insert(
			pieces,
			Heading.Title("Section", {
				Text = section.Name,
				Slide = function(): number
					return -Shared.TITLE_SLIDE * (1 - came())
				end,
				Shown = came,
			}, {
				Position = UDim2.fromOffset(Layout.LEFT, top + Layout.TITLE_Y),
			})
		)
		table.insert(
			pieces,
			Heading.Rule({ Width = Layout.RULE_WIDTH, Drawn = came }, {
				Position = UDim2.fromOffset(Layout.LEFT, top + Layout.TITLE_Y + Heading.Look.SECTION_RULE_GAP - 12),
			})
		)
		local cardsTop = top + Layout.TITLE_ROOM

		for index, action in section.Actions do
			local column = (index - 1) % Layout.COLUMNS
			local line = (index - 1) // Layout.COLUMNS
			local middle = Vector2.new(
				Layout.LEFT + Layout.STEP.X * column + Layout.CARD.X / 2,
				cardsTop + Layout.STEP.Y * line + Layout.CARD.Y / 2 + 8
			)
			local cardTop, cardBottom = middle.Y - Layout.CARD.Y / 2, middle.Y + Layout.CARD.Y / 2
			local dealt = dealtAt(row + line, column + 1, cardTop, cardBottom)
			-- Out of the window as the page comes up: a moment later (Kept.Soon).
			table.insert(
				pieces,
				Kept.Soon(function(): TextButton
					return card(state, actions, action, middle, dealt)
				end, function(): boolean
					return isSeen(cardTop, cardBottom)
				end)
			)
		end
		row += math.ceil(#section.Actions / Layout.COLUMNS)
	end
	local whole = dealtAt(1, 1)
	if #sections == 0 then
		table.insert(
			pieces,
			Label({
				Name = "Nothing",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromOffset(Layout.LEFT + Layout.RULE_WIDTH / 2, 120),
				Size = UDim2.fromOffset(Layout.RULE_WIDTH, 30),
				TextSize = 26,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = Palette.Lavender,
				TextTransparency = function()
					return 1 - whole()
				end,
				Text = "NOTHING CALLED THAT",
			})
		)
	end

	local holder, scroller = Scrollbar.Window({
		Name = `Cards{key}`,
		Width = WIDTH,
		Top = Layout.WINDOW,
		Height = windowHeight,
		Canvas = y + Scrollbar.Room.UNDER,
		Shown = function(): number
			return shown() * whole()
		end,
		ZIndex = 3,
	}, pieces)
	window = scroller
	if opensAt > 0 then
		-- Once it is laid out: until then its canvas has no height to scroll.
		task.defer(function()
			scroller.CanvasPosition = Vector2.new(0, opensAt * Scrollbar.Units(scroller))
		end)
	end
	-- Destroyed after vide has unparented it: a destroyed instance's Parent is locked.
	vide.cleanup(function()
		task.defer(holder.Destroy, holder)
	end)

	return holder
end

-- The search over the cards, a magnifier at its left.
local function search(state: Types.TAdminState, actions: Types.TAdminActions, elapsed: () -> number): Frame
	local came = derive(function(): number
		return ScreenMotion.Piece(state.IsOpen(), elapsed(), ScreenMotion.PanelDelay(2) + 0.06)
	end)
	local box: TextBox? = nil
	-- Shut, or another tab picked, the keys go back to the game and nothing is searched.
	vide.effect(function()
		state.IsOpen()
		state.Tab()
		vide.untrack(function()
			if not box then return end
			box:ReleaseFocus()
			box.Text = ""
		end)
	end)

	return Parts.Field({
		Position = UDim2.fromOffset(54, 0),
		Size = UDim2.new(1, -70, 1, 0),
		TextSize = Layout.SEARCH_TEXT,
		TextXAlignment = Enum.TextXAlignment.Left,
		PlaceholderText = "SEARCH EVERYTHING",
		PlaceholderColor3 = Parts.PLACEHOLDER,
		Text = "",
		vide.action(function(instance: Instance)
			local current = instance :: TextBox
			box = current
			current:GetPropertyChangedSignal("Text"):Connect(function()
				actions.Search(current.Text)
			end)
		end),
	}, {
		Name = "Search",
		Position = UDim2.fromOffset(
			Layout.SEARCH.X + Layout.SEARCH_SIZE.X / 2,
			Layout.SEARCH.Y + Layout.SEARCH_SIZE.Y / 2
		),
		Size = UDim2.fromOffset(Layout.SEARCH_SIZE.X, Layout.SEARCH_SIZE.Y),
		create("UIScale")({ Scale = came }),
		Components.Picture(EIcons.Magnifier, {
			Name = "Magnifier",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, 28, 0.5, 0),
			Size = Components.PictureBox(26),
			ZIndex = 5,
		}),
	})
end

-- GIVE and TAKE, over every card: green, and red while it takes.
local function switch(state: Types.TAdminState, actions: Types.TAdminActions, elapsed: () -> number): Frame
	local came = derive(function(): number
		return ScreenMotion.Piece(state.IsOpen(), elapsed(), ScreenMotion.PanelDelay(2) + 0.1)
	end)
	local width = Layout.SWITCH_STEP + Layout.SWITCH_SIZE.X

	return create("Frame")({
		Name = "Switch",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(
			Layout.LEFT + Layout.RULE_WIDTH - width / 2,
			Layout.SEARCH.Y + Layout.SEARCH_SIZE.Y / 2
		),
		Size = UDim2.fromOffset(width, Layout.SWITCH_SIZE.Y),
		BackgroundTransparency = 1,
		ZIndex = 4,
		create("UIScale")({ Scale = came }),
		Options.Words({
			Name = "Way",
			Count = 2,
			Middle = Vector2.new(width / 2, Layout.SWITCH_SIZE.Y / 2),
			Size = Layout.SWITCH_SIZE,
			Step = Layout.SWITCH_STEP,
			Picked = function(): number
				return if state.IsTaking() then 2 else 1
			end,
			Pick = function(index: number)
				actions.SetTaking(index == 2)
			end,
		}, function(index: number): string
			return if index == 1 then "GIVE" else "TAKE"
		end, function(): string
			return if state.IsTaking() then "Red" else "Go"
		end, 25),
	})
end

function Cards.Build(
	state: Types.TAdminState,
	actions: Types.TAdminActions,
	elapsed: () -> number,
	shown: () -> number
): { any }
	local windowHeight = function(): number
		return Parts.Height(state) - Layout.WINDOW - Scrollbar.Room.BOTTOM
	end
	-- One page a tab, made as it is first shown, and one for the search.
	local pages = {}
	for index, tab in vide.untrack(state.Tabs) do
		pages[tostring(index)] = function(present)
			return page(state, actions, tab.Word, tab.Sections, tab.HasProfile == true, present, shown, windowHeight),
				LEAVE
		end
	end
	pages[SEARCH] = function(present)
		return create("Frame")({
			Name = SEARCH,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 3,
			derive(function()
				local query = state.Query()
				return vide.untrack(function()
					if query == "" then return nil end
					local sections = found(state.Tabs(), query)
					return page(state, actions, SEARCH, sections, false, present, shown, windowHeight)
				end)
			end),
		}),
			LEAVE
	end
	local key = derive(function(): string
		return if state.Query() ~= "" then SEARCH else tostring(state.Tab())
	end)

	return {
		search(state, actions, elapsed),
		switch(state, actions, elapsed),
		vide.switch(key)(pages),
	}
end

return Cards
