--!nonstrict
-- What the ACHIEVEMENTS tab's pieces share: the wall's and the stage's layout, the beats of a look and working one out,
-- and the colours an achievement is drawn in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local OrderLook = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.OrderLook)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local AchievementsCore = require(ReplicatedStorage.GlobalShared.Core.AchievementsCore)
local Types = require(script.Parent.Types)

local Parts = {}

local LIST = AchievementsCore.LIST

-- The wall, in px at 1080 from the tab's top left (its first order card's corner, OrdersController/Screen): the
-- picked one's card stands where DAILY's first card does, and the medals fill the rest, COLUMNS to a row. The gaps are
-- a Take card's reach (UI.md, "Brackets, picked and side by side").
Parts.Wall = table.freeze({
	COLUMNS = 6,
	TILE = Vector2.new(190, 180),
	STEP = Vector2.new(215, 205),
	MEDAL = 120,
	-- The seal in a tile's corner.
	SEAL = 36,
	-- The wall's own panel space (Scrollbar.Window): its left edge from the tab's, its width, and the first tile's
	-- corner in it.
	LEFT = 304,
	WIDTH = 1334,
	FIRST = Vector2.new(24, 18),
})

-- The stage, in px at 1080 of the page: the medal's middle and width, then each line's middle down from it.
Parts.Stage = table.freeze({
	MEDAL = Vector2.new(960, 392),
	SIZE = 330,
	RAYS = 1180,
	GLOW = 900,
	KICKER_Y = 604,
	KICKER_TEXT = 26,
	NAME_Y = 662,
	NAME_TEXT = 76,
	GOAL_Y = 728,
	GOAL_TEXT = 28,
	PRIZES_Y = 800,
	PRIZE = 46,
	PRIZES_SIZE = Vector2.new(560, 74),
	-- One that gives a title: its name is struck into it, as big as TITLE_TEXT, and NEW TITLE stands at TITLE_Y.
	TITLE_TEXT = 104,
	TITLE_Y = 886,
	TITLE_TAG = 44,
})

-- The beats of a look (UiClock seconds). The wall grows in all at once; what moved since the last look fills
-- over FILL. Then the ones finished: up to MOST_STAGED of them, the rarest, have the screen to themselves one after
-- another, the others are struck where they hang first, STEP apart.
Parts.Beat = table.freeze({
	ENTER = 0.6,
	FILL = 0.6,
	AFTER_FILL = 0.1,
	MOST_STAGED = 3,
	-- Struck on the wall: each QUICK_STEP after the last, ROW_STEP more when the wall has to scroll to it, and their
	-- prizes fly together QUICK_PAY after the last.
	QUICK_STEP = 0.2,
	ROW_STEP = 0.34,
	QUICK_PAY = 0.2,
	QUICK_TAIL = 0.85,
	-- Staged: the wall scrolls to it over SCROLL, it comes off it over FLY as the room goes dark, its colour rises to the
	-- rim over CHARGE while it shakes harder and harder, it draws in over WIND, and is struck.
	SCROLL = 0.45,
	FLY = 0.44,
	CHARGE = 0.5,
	WIND = 0.13,
	-- What is heard of it charging starts this long before the strike, and stops just short of it.
	RISE = 1.067,
	-- From the strike: it bursts out of BURST times its size and settles over SETTLE, lit white over FLASH, one ring
	-- and its chips thrown off it; its words land after it, and its prizes flash and fly.
	BURST = 1.32,
	SETTLE = 0.34,
	FLASH = 0.42,
	RING = 0.6,
	RING_REACH = 210,
	RAYS_IN = 0.5,
	SHAKE = 0.4,
	NAME = 0.1,
	NAME_FALL = 0.15,
	NAME_LIT = 0.24,
	GOAL = 0.26,
	PRIZES = 0.42,
	PRIZE_STEP = 0.12,
	PRIZE_FLASH = 0.35,
	PIECE = 0.3,
	-- One that gives a title, from the strike: once its prizes have left, its name goes white and swells over
	-- FORGE_WIND, and at FORGE it is struck a second time into the title as it is worn: the page jolts, a bar of light
	-- runs out along it, chips fly off the word. NEW TITLE comes FORGE_TAG after, and it is read for READ at least.
	FORGE = 1.3,
	FORGE_WIND = 0.26,
	FORGE_SETTLE = 0.32,
	FORGE_LIT = 0.75,
	FORGE_BAR = 0.5,
	FORGE_JOLT = 0.34,
	FORGE_TAG = 0.3,
	READ = 2,
	-- One of the hardest (AchievementsCore.IsHardest): its colour takes this long to rise, light pulled into it all the
	-- while, and its title is read for longer.
	HARDEST_CHARGE = 1.45,
	HARDEST_READ = 2.9,
	-- Then it stays HOLD (longer the rarer), its words go, and it flies home over HOME: the next one leaves the wall
	-- as it lands.
	WORDS_OUT = 0.16,
	HOME = 0.42,
	-- Home: its place flashes, throws its ring, and the light runs out from it over every medal earned.
	LAND_FLASH = 0.4,
	LAND_RING = 0.5,
	LAND_POP = 0.2,
	RIPPLE_STEP = 0.045,
	RIPPLE = 0.5,
	-- A look's last beat to the end of every gesture it started, flights included.
	TAIL = 2.4,
})
local Beat = Parts.Beat

-- How long each rarity holds the stage from its strike, how hard the page is shaken by it, in px, and how many chips it
-- throws.
Parts.HOLD = table.freeze({ Common = 1.75, Uncommon = 1.85, Rare = 2, Epic = 2.2, Legendary = 2.5, Mythic = 2.8 })
Parts.SHAKES = table.freeze({ Common = 4, Uncommon = 5, Rare = 6, Epic = 8, Legendary = 10, Mythic = 13 })
Parts.CHIPS = table.freeze({ Common = 18, Uncommon = 22, Rare = 26, Epic = 32, Legendary = 38, Mythic = 46 })
-- The hardest ones' shake and chips, whatever their rarity.
Parts.HARDEST_SHAKE = 18
Parts.HARDEST_CHIPS = 72

Parts.Timing = ScreenMotion.Timing

-- A medal not earned yet hangs on a plate in this; earned, in its rarity's colour.
Parts.LOCKED = Color3.fromRGB(96, 80, 152)
Parts.DONE = OrderLook.BAR_FULL

-- The metal of the medal at `index`: its rarity's colour. A Common one is silver: the rarity's grey beside a blank's
-- read as one not earned.
function Parts.AccentOf(index: number): Color3
	local rarity = LIST[index].Rarity
	return if rarity == "Common" then Theme.Palette.Steel else Theme.Rarities[rarity].Accent
end

-- How hard the page shakes at the strike of the one at `index`, its chips, and how long its colour takes to rise.
function Parts.ShakeOf(index: number): number
	return if LIST[index].IsHardest then Parts.HARDEST_SHAKE else Parts.SHAKES[LIST[index].Rarity]
end

function Parts.ChipsOf(index: number): number
	return if LIST[index].IsHardest then Parts.HARDEST_CHIPS else Parts.CHIPS[LIST[index].Rarity]
end

function Parts.ChargeOf(index: number): number
	return if LIST[index].IsHardest then Beat.HARDEST_CHARGE else Beat.CHARGE
end

local function holdOf(index: number): number
	local entry = LIST[index]
	local hold = Parts.HOLD[entry.Rarity]
	if not entry.GivesTitle then return hold end
	return math.max(hold, Beat.FORGE + (if entry.IsHardest then Beat.HARDEST_READ else Beat.READ))
end

-- The row and column (1 the first) of the medal at `index`, and its tile's middle in the wall's canvas.
function Parts.CellOf(index: number): (number, number)
	return (index - 1) // Parts.Wall.COLUMNS + 1, (index - 1) % Parts.Wall.COLUMNS + 1
end

function Parts.MiddleOf(index: number): Vector2
	local Wall = Parts.Wall
	local row, column = Parts.CellOf(index)
	return Vector2.new(
		Wall.FIRST.X + (column - 1) * Wall.STEP.X + Wall.TILE.X / 2,
		Wall.FIRST.Y + (row - 1) * Wall.STEP.Y + Wall.TILE.Y / 2
	)
end

-- A share of the players in thousandths, as a kid reads it: "12%", "0.4%".
function Parts.ShareWords(thousandths: number): string
	if thousandths >= 50 then return `{math.floor(thousandths / 10 + 0.5)}%` end
	return `{math.max(thousandths, 1) / 10}%`
end

-- Whether the one at `index` was finished and has not been shown so: its moment is still to play.
function Parts.IsUnseen(done: { [number]: boolean }, seen: { number }, index: number): boolean
	local entry = LIST[index]
	return done[entry.Id] == true and (seen[index] or 0) < AchievementsCore.TargetOf(entry)
end

-- The unfinished one nearest its goal, by share, for the card to open on; the last one when all are done. One not
-- started is no nearer than another, so the first of those comes before it.
function Parts.Nearest(done: { [number]: boolean }, progress: { number }): number
	local nearest, best = #LIST, -1
	for index, entry in LIST do
		-- What a secret one asks for is not to be told by how near it is.
		if done[entry.Id] or entry.Hint then continue end
		local share = (progress[index] or 0) / AchievementsCore.TargetOf(entry)
		if share > best then
			nearest, best = index, share
		end
	end

	return nearest
end

-- What a look starting at `at` has to show: `progress` and `done` as they stand, `seen` as they were last shown, at
-- most `mostStaged` of the finished on the stage.
function Parts.Replay(
	done: { [number]: boolean },
	progress: { number },
	seen: { number },
	at: number,
	mostStaged: number?
): Types.TReplay
	local from = table.create(#LIST, 0)
	local unseen = {}
	local hasMoved = false
	for index in LIST do
		local now = progress[index] or 0
		from[index] = math.min(seen[index] or 0, now)
		if Parts.IsUnseen(done, seen, index) then
			table.insert(unseen, index)
		elseif now > from[index] then
			hasMoved = true
		end
	end

	-- The rarest take the stage, the rarest of all last; the rest are struck on the wall in its own order.
	local staged = math.min(#unseen, mostStaged or Beat.MOST_STAGED)
	local fillAt = at + Beat.ENTER
	local cursor = fillAt + (if hasMoved then Beat.FILL + Beat.AFTER_FILL else 0)
	local finishes = table.create(#unseen)
	local quick = #unseen - staged
	local lastRow = 1
	for order, index in unseen do
		if order > quick then break end
		local row = Parts.CellOf(index)
		cursor += if row == lastRow then Beat.QUICK_STEP else Beat.ROW_STEP
		lastRow = row
		table.insert(finishes, {
			Index = index,
			IsStaged = false,
			StartAt = cursor,
			StrikeAt = cursor,
			PaidAt = cursor,
			LeaveAt = cursor,
			LandAt = cursor,
		})
	end
	if quick > 0 then
		cursor += Beat.QUICK_TAIL
	end
	for order = quick + 1, #unseen do
		local index = unseen[order]
		-- What moved fills while the wall scrolls to the first.
		local startAt = if order == 1 then math.max(cursor, at + Beat.ENTER + Beat.SCROLL) else cursor + Beat.SCROLL
		local strikeAt = startAt + Beat.FLY + Parts.ChargeOf(index) + Beat.WIND
		local leaveAt = strikeAt + holdOf(index)
		cursor = leaveAt + Beat.HOME
		table.insert(finishes, {
			Index = index,
			IsStaged = true,
			StartAt = startAt,
			StrikeAt = strikeAt,
			PaidAt = strikeAt + Beat.PRIZES,
			LeaveAt = leaveAt,
			LandAt = cursor,
		})
	end

	return {
		At = at,
		FillAt = fillAt,
		From = from,
		Finishes = finishes,
		EndsAt = if #finishes > 0 then cursor + Beat.LAND_RING else cursor,
	}
end

-- The finish of the one at `index` in `replay`, nil when it has none.
function Parts.FinishOf(replay: Types.TReplay?, index: number): Types.TFinish?
	if not replay then return nil end
	for _, finish in replay.Finishes do
		if finish.Index == index then return finish end
	end

	return nil
end

-- When a staged finish's name is struck into its title: nil for one that gives none, or that was sent home first.
function Parts.ForgeAt(finish: Types.TFinish): number?
	local at = finish.StrikeAt + Beat.FORGE
	return if LIST[finish.Index].GivesTitle and at < finish.LeaveAt then at else nil
end

-- When prize `order` of a staged finish flashes and flies.
function Parts.PrizeAt(finish: Types.TFinish, order: number): number
	return finish.PaidAt + Beat.PRIZE_STEP * (order - 1)
end

-- 1 at `at`, gone `length` later with no overshoot; 0 before it.
function Parts.Punch(now: number, at: number, length: number): number
	local t = (now - at) / length
	if t < 0 or t > 1 then return 0 end
	return (1 - t) * (1 - t)
end

-- A medal's way between its place and the stage, 0 to 1 as `t` runs 0 to 1: away gently, home gathering speed.
function Parts.FlyCurve(t: number): number
	return t * t * (3 - 2 * t)
end

-- The point `share` of the way from `from` to `to` on a path that bows to one side by a share of its length, so a
-- medal swings to the stage and back rather than sliding (UI.md 5j).
function Parts.Bowed(from: Vector2, to: Vector2, share: number): Vector2
	local across = to - from
	local side = Vector2.new(across.Y, -across.X) * (if across.X >= 0 then 0.16 else -0.16)
	return from:Lerp(to, share) + side * Motion.Bump(share)
end

return Parts
