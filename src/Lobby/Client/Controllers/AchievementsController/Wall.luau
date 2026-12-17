--!nonstrict
-- The wall of medals: every achievement in AchievementsCore.LIST's order, the easiest first, each on a card of the house
-- grid (UI/ItemCard) whose medal has risen with its colour as far as its goal has been got. Earned, its plate takes the
-- rarity's colour; a secret one hangs as a ? with no name. A press puts it on the card beside the wall.
--
-- One struck flashes, throws the card's ring and pops, and the light runs out from it over every medal already earned.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local ItemCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ItemCard)
local Medal = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Medal)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Scrollbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Scrollbar)
local AchievementsCore = require(ReplicatedStorage.GlobalShared.Core.AchievementsCore)
local Feature = require(script.Parent.Feature)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Progress = Motion.Progress
local Layout = Parts.Wall
local Beat = Parts.Beat
local LIST = AchievementsCore.LIST

local UNKNOWN = "???"
-- The light round a medal already earned.
local HALO = 0.35
local TICK = ItemCard.TopRight(Layout.TILE.X)
local FIRST_MIDDLE = Layout.FIRST.X + Layout.TILE.X / 2
local LAST_MIDDLE = FIRST_MIDDLE + (Layout.COLUMNS - 1) * Layout.STEP.X

local Wall = {}

-- `entrance`: From (when the cards start growing in), Dealt (0 to 1 as they grow in together) and Away (0 to 1 as
-- another tab is picked).
export type TEntrance = {
	From: () -> number,
	Dealt: () -> number,
	Away: () -> number,
}

local function tile(
	state: Types.TAchievementsState,
	actions: Types.TAchievementsActions,
	index: number,
	titleMax: () -> number,
	room: () -> number,
	drop: () -> number,
	isInView: (row: number) -> boolean,
	shared: { Dealt: () -> number, Grown: () -> number }
): TextButton
	local entry = LIST[index]
	local row, column = Parts.CellOf(index)
	-- Only a card in view grows in and goes; the rest stand at full size and read no clock.
	local isMoving = derive(function(): boolean
		return isInView(row)
	end)
	local dealt = derive(function(): number
		return if isMoving() then shared.Dealt() else 1
	end)
	local middle = Parts.MiddleOf(index)
	local accent = Parts.AccentOf(index)
	local hand = Hand.React("Take")
	local finish = derive(function(): Types.TFinish?
		return Parts.FinishOf(state.Replay(), index)
	end)
	local isDone = derive(function(): boolean
		return state.Done()[entry.Id] == true
	end)
	local fill = derive(function(): number
		return Feature.FillOf(state, index)
	end)
	-- Home and struck: 0 before, 1 after, over a moment as it lands. The clock is read only by one finished on this look.
	local earned = derive(function(): number
		if not isDone() then return 0 end
		local its = finish()
		return if its then Progress(state.Now(), its.LandAt, 0.2) else 1
	end)
	local isAway = derive(function(): boolean
		local its = finish()
		if not its or not its.IsStaged then return false end
		local now = state.Now()
		return now >= its.StartAt and now < its.LandAt
	end)
	-- Since it landed, 0 to 1 over `seconds`; 1 for one that did not on this look.
	local function since(seconds: number): number
		local its = finish()
		return if its then Progress(state.Now(), its.LandAt, seconds) else 1
	end
	local flash = derive(function(): number
		local t = since(Beat.LAND_FLASH)
		return if t > 0 and t < 1 then (1 - t) * (1 - t) else 0
	end)
	local pop, strikePop = Hand.Kick(0.34, 0.5)
	local hasLanded = derive(function(): boolean
		local its = finish()
		return its ~= nil and state.Now() >= its.LandAt
	end)
	vide.effect(function()
		if not hasLanded() then return end
		vide.untrack(function()
			strikePop(Beat.LAND_POP)
		end)
	end)
	-- The light crossing it: as it is dealt, then as a medal lands near it, the later the further off it hangs.
	local light = derive(function(): number
		local growing = dealt()
		if growing < 1 then return growing end
		local replay = state.Replay()
		if not replay or not isDone() then return 1 end
		for _, its in replay.Finishes do
			if its.Index == index then continue end
			local itsRow, itsColumn = Parts.CellOf(its.Index)
			local steps = math.max(math.abs(itsRow - row), math.abs(itsColumn - column))
			local t = Progress(state.Now(), its.LandAt + Beat.RIPPLE_STEP * steps, Beat.RIPPLE)
			if t > 0 and t < 1 then return t end
		end

		return 1
	end)
	local isSecret = derive(function(): boolean
		return entry.Hint ~= nil and fill() < 1
	end)

	return ItemCard.Build({
		Name = `Achievement{index}`,
		Size = Layout.TILE,
		Position = function()
			return UDim2.fromOffset(Scrollbar.Spread(middle.X, FIRST_MIDDLE, LAST_MIDDLE, room()), middle.Y + drop())
		end,
		-- Its ring and its light over its neighbours while it is struck.
		ZIndex = function()
			return if flash() > 0 then 5 else 3
		end,
		Hand = hand,
		Accent = function()
			return Parts.LOCKED:Lerp(accent, earned())
		end,
		Title = function()
			return if isSecret() then UNKNOWN else entry.Title
		end,
		TitleMax = titleMax,
		IsSelected = function()
			return state.Picked() == index
		end,
		Grown = function()
			return if isMoving() then shared.Grown() else 1
		end,
		Pop = pop,
		Flash = flash,
		Ring = function()
			return since(Beat.LAND_RING)
		end,
		GlowLift = function()
			return 0.12 * earned()
		end,
		Sheen = light,
		Picture = Medal.Build({
			Size = Layout.MEDAL,
			Accent = function()
				return accent
			end,
			Picture = function()
				return entry.Picture
			end,
			Fill = fill,
			IsSecret = if entry.Hint
				then function()
					return true
				end
				else nil,
			Halo = function()
				return HALO * earned()
			end,
		}, {
			Position = UDim2.fromScale(0.5, 0.5),
			Visible = function()
				return not isAway()
			end,
			vide.action(function(instance: Instance)
				actions.MarkMedal(index, instance :: GuiObject)
			end),
		}),
		Children = {
			-- The seal of one earned, struck on as its medal lands.
			Medal.Seal(Layout.SEAL, {
				Name = "Earned",
				Position = UDim2.fromOffset(TICK.X, TICK.Y),
				Visible = function()
					return earned() > 0
				end,
				ZIndex = 6,
				create("UIScale")({
					Scale = function()
						return math.max(Motion.Decelerate(earned()), 0.01)
					end,
				}),
			}),
		},
		Activated = function()
			actions.Pick(index)
		end,
	})
end

-- The wall in the panel's right side: `height` is the panel's, `top` where its window starts under the header's rule,
-- and `drop` how much lower the first row stands, so it is level with the card beside it.
function Wall.Build(
	state: Types.TAchievementsState,
	actions: Types.TAchievementsActions,
	top: number,
	height: () -> number,
	drop: () -> number,
	entrance: TEntrance
): Frame
	local titles = table.create(#LIST)
	for index, entry in LIST do
		titles[index] = entry.Title
	end
	local titleMax = ItemCard.TitleFit(titles, Layout.TILE)
	local room = source(1)
	local rows = math.ceil(#LIST / Layout.COLUMNS)
	local function windowHeight(): number
		return height() - top - Scrollbar.Room.BOTTOM
	end
	-- The first and last rows in the window as the cards start growing in, worked out once a deal: 43 cards scaled
	-- together every frame lagged the open (the user, 2026-12-17). A Vector2 so the derive tells the cards only when it
	-- changed; before the window is laid out it is at its top.
	local window: ScrollingFrame? = nil
	local shownRows = derive(function(): Vector2
		entrance.From()
		return vide.untrack(function(): Vector2
			local viewTop = if window then window.CanvasPosition.Y / Scrollbar.Units(window) else 0
			local viewBottom = viewTop + windowHeight()
			local firstTop = Layout.FIRST.Y + drop()
			local shown = Vector2.new(rows + 1, 0)
			for row = 1, rows do
				local rowTop = firstTop + (row - 1) * Layout.STEP.Y
				if rowTop + Layout.TILE.Y <= viewTop or rowTop >= viewBottom then continue end
				shown = Vector2.new(math.min(shown.X, row), row)
			end
			return shown
		end)
	end)
	local function isInView(row: number): boolean
		local shown = shownRows()
		return row >= shown.X and row <= shown.Y
	end
	-- One scale for the cards in view, as they grow in and go together.
	local shared = {
		Dealt = entrance.Dealt,
		Grown = derive(function(): number
			return math.max(Motion.Decelerate(entrance.Dealt()) * (1 - Motion.Accelerate(entrance.Away())), 0.001)
		end),
	}
	local tiles = table.create(#LIST)
	for index in LIST do
		tiles[index] = tile(state, actions, index, titleMax, room, drop, isInView, shared)
	end

	local holder, scroller = Scrollbar.Window({
		Name = "Wall",
		Width = Layout.WIDTH,
		Top = top,
		Height = windowHeight,
		Canvas = function(): number
			return Layout.FIRST.Y + drop() + (rows - 1) * Layout.STEP.Y + Layout.TILE.Y + Scrollbar.Room.UNDER
		end,
		Shown = function(): number
			return entrance.Dealt() * (1 - entrance.Away())
		end,
		Room = room,
	}, tiles)
	window = scroller
	actions.MarkWindow(scroller)

	return holder
end

-- The part of the canvas, from its top to its bottom in px at 1080, the medal at `index` needs in view, its ring and the
-- light round it included.
function Wall.SpanOf(index: number, drop: number): (number, number)
	local middle = Parts.MiddleOf(index)
	local reach = Layout.TILE.Y / 2 + Layout.FIRST.Y
	return middle.Y + drop - reach, middle.Y + drop + reach
end

return Wall
