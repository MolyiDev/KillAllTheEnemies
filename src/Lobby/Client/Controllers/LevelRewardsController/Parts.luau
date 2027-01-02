--!nonstrict
-- What the level rewards screen's pieces share: where the road's rows and columns stand, each row's colours, how a
-- reward is pictured and worded, the label, and the clock every piece's entrance reads.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local PrizeParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PrizeParts)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local LevelRewardsCore = require(ReplicatedStorage.Shared.Core.LevelRewardsCore)
local TData = require(ReplicatedStorage.Types.TData)
local panelTop = require(script.Parent.Parent.Parent.Utils.panelTop)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font

local Parts = {}

-- His panel's top in px at 1080 (the orders' and the daily screen's window, so they stand in one place), and how far
-- it is raised to just under the top bar, its bottom staying put: the header rides up with its top and the road's
-- window grows into the room.
local PANEL_TOP = 169
Parts.Lift = panelTop.Lift(PANEL_TOP)

-- In px at 1080, from the panel's top left; the road's rows from the top of its canvas.
Parts.Layout = table.freeze({
	PANEL = Vector2.new(301, PANEL_TOP),
	PANEL_SIZE = Vector2.new(1318, 772),
	-- The header, as every window's (Heading's Window title): the title row's left and middle, the rule 31 in from both
	-- sides, and the gold words' right end and middle.
	TITLE_ROW = Vector2.new(32, 48),
	RULE = Vector2.new(31, 96),
	RULE_WIDTH = 1256,
	INFO = Vector2.new(1287, 48),
	-- What waits in ORDERS, left of them with room for the longest level.
	WAITING = Vector2.new(920, 48),
	-- The columns' heads under the rule: their middle line, UNLOCK's size, its Robux glyph and words.
	HEADS_Y = 139,
	UNLOCK_SIZE = Vector2.new(236, 56),
	UNLOCK_TEXT = 24,
	UNLOCK_GLYPH = 24,
	-- The road's window from under the heads to over CLAIM ALL (Scrollbar.Window's Room.BOTTOM is its own margin).
	WINDOW_TOP = 172,
	WINDOW_BOTTOM = 658,
	-- A row: the level's node in the left column, its middle on the road's line, and the two reward cards, 15 px
	-- apart, ending where every window's content ends (Scrollbar.Room.CONTENT_FROM_RIGHT). The node stands at the
	-- column's left, so the XP into the next level has room right of the line, between the two nodes (XP_X: its left,
	-- clear of the line; XP_TEXT, the least a word may be).
	NODE_X = 62,
	NODE = 72,
	NODE_LV = 8,
	NODE_LV_TEXT = 17,
	NODE_NUMBER = 44,
	NODE_NUMBER_TEXT = 36,
	-- Four digits at 36 run past the node's face.
	NODE_NUMBER_TEXT_LONG = 26,
	LINE = 10,
	XP_X = 77,
	XP_TEXT = 20,
	FREE_X = 230,
	PREMIUM_X = 761,
	CARD = Vector2.new(516, 96),
	-- From one row's top to the next one's; the first row's top under the canvas's top (a press's brackets reach out).
	ROW_STEP = 112,
	ROW_TOP = 14,
	-- The plate of the prize at the road's end (Goal), over the window's foot: the road's window ends GOAL_GAP over it,
	-- room for the picture breaking out of its top.
	GOAL_X = 31,
	GOAL_SIZE = Vector2.new(1246, 108),
	GOAL_GAP = 30,
	-- CLAIM ALL, every screen's primary slab, where the orders screen has it; its bottom his 917.
	CLAIM_ALL = Vector2.new(26, 670),
	CLAIM_ALL_SIZE = Vector2.new(1266, 78),
	CLAIM_ALL_TEXT = 30,
	CLAIM_ALL_CHECK = 30,
})
local Layout = Parts.Layout

-- How many levels past the player's the road shows, so what comes next is always in view.
Parts.LOOKAHEAD = 10

-- Each row's colour: the free row his steel, the premium row his gold. A claimed card goes to his grey violet.
Parts.ACCENTS = table.freeze({ Free = Palette.Steel, Premium = Palette.Gold } :: { [Types.TRow]: Color3 })
Parts.CLAIMED = Color3.fromRGB(100, 88, 116)
-- The road's line: its track a violet a step over the panel's face (the panel's own ink read as no line at all, so the
-- stretch to the next level did not read as a bar), and its fill in the HUD's XP bar's pinks (Hud's FILL_KEYS).
Parts.XP_TRACK = Color3.fromRGB(58, 45, 98)
Parts.XP_FILL = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 122, 184)),
	ColorSequenceKeypoint.new(0.4, Palette.Pink),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(196, 19, 95)),
})
-- A picture the player cannot have yet is dimmed this far into the face (ImageColor3 multiplies, so a colour cannot be
-- painted on: UI.md "Icons").
Parts.DIM_PICTURE = Color3.fromRGB(120, 112, 140)

-- The row's number on the wire (LevelRewards.Claim), and back.
Parts.ROW_NUMBERS = table.freeze({ Free = 1, Premium = 2 } :: { [Types.TRow]: number })

-- Gems by how many, the daily rewards' climb in pictures (DailyRewardsController's Cards): the more the bigger.
local GEM_PICTURES = table.freeze({
	{ 100, EIcons.Gem },
	{ 200, EIcons.GemTrio },
	{ 400, EIcons.GemPouch },
	{ 800, EIcons.GemPile },
	{ 1500, EIcons.GemHeap },
	{ 3000, EIcons.GemChest },
})

function Parts.Label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		ZIndex = 4,
		props,
	})
end

-- His dark plaque: an unpicked button's plate (Components.DarkPlate), `props` sized to his drawn rect.
function Parts.Plaque(props: { [any]: any }): Frame
	return Components.DarkPlate({}, props)
end

-- The class a reward is, nil for any other.
function Parts.ClassOf(reward: LevelRewardsCore.TReward): TData.TClass?
	local prize = reward[1]
	return if prize.Kind == "Class" then DataCore.Classes.ById[prize.ClassId :: number] else nil
end

-- What `level` pays on `row` for the player as the server last told it. A class they own already is its worth in Gems
-- (GlobalServer.Utils.prizes), until it is claimed: from then on it may be this reward that gave it.
function Parts.RewardOf(state: Types.TLevelsState, level: number, row: Types.TRow): LevelRewardsCore.TReward
	local reward = LevelRewardsCore.RewardAt(level, row, state.IsRestricted())
	local class = Parts.ClassOf(reward)
	if not class or level <= state.Free() or not state.OwnedClasses()[class.Id] then return reward end
	return { PrizesCore.Gems(class.Price or 0) }
end

-- A prize's picture: its Gems' pile by how many, the spin's and the brew's of the road, else its own (PrizeParts). A
-- reward's is its first prize's.
function Parts.PictureOf(prize: PrizesCore.TPrize): string
	if prize.Kind == "Spins" then return EIcons.SpinPlus end
	if prize.Kind == "Brews" then return EIcons.PotionBottle end
	if prize.Kind ~= "Gems" then return PrizeParts.PictureOf(prize) end
	for _, step in GEM_PICTURES do
		if (prize.Amount :: number) < step[1] then return step[2] end
	end

	return EIcons.GemVault
end

-- Whether level `level` brings an emote: owned as the level is reached (EmotesCore.Owns), never claimed, so it stands
-- under the free row's reward.
function Parts.HasEmote(level: number): boolean
	for _, emote in DataCore.Emotes.All do
		if emote.From.Kind == "Level" and emote.From.Level == level then return true end
	end

	return false
end

-- How many rewards wait on both rows now. Reads sources.
function Parts.ReadyCount(state: Types.TLevelsState): number
	return LevelRewardsCore.ReadyCount(state.Level(), state.Free(), state.Premium(), state.HasPremium())
end

-- How many premium rewards are reached and wait behind the pass. Reads sources.
function Parts.LockedCount(state: Types.TLevelsState): number
	if state.HasPremium() then return 0 end
	return math.max(state.Level() - state.Premium(), 0)
end

-- The last level the road shows. Reads sources.
function Parts.LastLevel(state: Types.TLevelsState): number
	return math.max(state.Level(), state.Free(), state.Premium(), LevelRewardsCore.FIRST_LEVEL) + Parts.LOOKAHEAD
end

-- The class the furthest level gives (TClass.LevelPrize), nil when none does.
export type TGoal = { Level: number, Class: TData.TClass }
Parts.Goal = (function(): TGoal?
	local goal: TGoal? = nil
	for level, class in AbilitiesCore.PrizeAtLevel do
		if not goal or level > goal.Level then goal = { Level = level, Class = class } end
	end
	return goal
end)()

-- It while its own row is past the road's last and it is not theirs yet, and not switched off live: what the plate at the
-- road's foot shows. Reads sources.
function Parts.GoalOf(state: Types.TLevelsState): TGoal?
	local goal = Parts.Goal
	if not goal or goal.Level <= Parts.LastLevel(state) or state.OwnedClasses()[goal.Class.Id] then return nil end
	return if SwitchesCore.IsOn("Classes", goal.Class.Name) then goal else nil
end

-- The road's window's height, in px at 1080: it grows with the panel's lift, and ends over the plate at its foot.
function Parts.WindowHeight(state: Types.TLevelsState): number
	local under = if Parts.GoalOf(state) then Layout.GOAL_SIZE.Y + Layout.GOAL_GAP else 0
	return Layout.WINDOW_BOTTOM - Layout.WINDOW_TOP + Parts.Lift() - under
end

-- The road's first row, set as the screen opens: KEEP_CLAIMED rows over the first reward waiting (the free row's, or
-- the premium row's once it is owned), or over the next level when none waits. What was claimed before it is gone from
-- the road, so its length is what waits and what comes next, never the player's whole level: at level 999 with
-- everything claimed it is 14 rows.
local KEEP_CLAIMED = 3

function Parts.RoadStart(level: number, free: number, premium: number, hasPremium: boolean): number
	local waiting = level + 1
	if free < level then waiting = free + 1 end
	if hasPremium and premium < level then waiting = math.min(waiting, premium + 1) end
	return math.max(waiting - KEEP_CLAIMED, LevelRewardsCore.FIRST_LEVEL)
end

-- A level's row's top in the road's canvas, and its middle. Read state.RoadFrom.
function Parts.RowTop(state: Types.TLevelsState, level: number): number
	return Layout.ROW_TOP + (level - state.RoadFrom()) * Layout.ROW_STEP
end

function Parts.RowMiddle(state: Types.TLevelsState, level: number): number
	return Parts.RowTop(state, level) + Layout.CARD.Y / 2
end

-- The level whose row reaches `y` px into the canvas (rows past either end included).
function Parts.LevelAt(state: Types.TLevelsState, y: number): number
	return state.RoadFrom() + math.floor((y - Layout.ROW_TOP) / Layout.ROW_STEP)
end

-- Seconds since the screen opened or shut, held once every gesture of the open is over, so the clock ticking for a
-- later gesture works none of it out again.
function Parts.Elapsed(state: Types.TLevelsState): () -> number
	return derive(function(): number
		return math.min(state.Now() - state.ToggledAt(), ScreenMotion.Timing.SETTLED)
	end)
end

-- How far from its place a piece is, as a share of its travel, decelerating in after `delay`; 0 while the screen
-- shuts, when it leaves with everything else.
function Parts.Away(state: Types.TLevelsState, elapsed: () -> number, delay: number): () -> number
	return derive(function(): number
		return 1 - ScreenMotion.Arrived(state.IsOpen(), elapsed(), delay)
	end)
end

-- How transparent a piece is: its fade in after `delay`, an even fade out.
function Parts.Faded(state: Types.TLevelsState, elapsed: () -> number, delay: number): () -> number
	return derive(function(): number
		return 1 - ScreenMotion.Shown(state.IsOpen(), elapsed(), delay)
	end)
end

return Parts
