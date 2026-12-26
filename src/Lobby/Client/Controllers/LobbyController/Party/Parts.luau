--!nonstrict
-- What the party's pieces share (the mission map's screen, the queue and the board over a pad): the curves of an open
-- and shut, his label and dark plaque, what is open to this player, a mission's picture on its light, a difficulty's
-- tag, the countdown's bar, and the reactions every readout uses (a punch on a change).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local DifficultyLook = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.DifficultyLook)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Switched = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Switched)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local padlock = require(script.Parent.Parent.Parent.Parent.Utils.padlock)
local Types = require(script.Parent.Parent.Types)
local TData = require(ReplicatedStorage.Types.TData)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

local Parts = {}

-- The open and shut is every screen's (ScreenMotion): the panel drops into place and its pieces are dealt onto it from
-- the top down; it lifts on the way out, or, sent off by CREATE, lifts away further and faster.
local Shared = ScreenMotion.Timing
Parts.Timing = table.freeze({
	DIM = Shared.DIM,
	CLOSE = Shared.OUT,
	LAUNCH = 0.3,
	LAUNCH_RISE = 46,
	DEAL = Shared.DEAL,
	SETTLED = Shared.SETTLED,
	-- A countdown's bar drains toward each second as it is told.
	BAR_PERIOD = 0.9,
})

-- His dark plaque (the tab not on show): a dim pink edge round an ink face.
Parts.PLAQUE_EDGE = Color3.fromRGB(116, 26, 72)
Parts.PLAQUE_FACE = Color3.fromRGB(10, 7, 21)
-- What is locked, as white under the dark.
Parts.LOCKED = Color3.fromRGB(100, 88, 116)
-- A countdown bar's empty track, his bar track's dark lavender.
Parts.BAR_TRACK = Color3.fromRGB(58, 50, 86)
-- How long the screen takes to heat or cool to a new difficulty.
local HEAT_PERIOD = 0.45
-- The soft light a mission's picture stands on.
Parts.SOFT = "rbxassetid://131076345923453"

-- A difficulty unlocking on its card, seconds: the first starts this long after the screen comes in, or after its
-- mission is put on the page; each next one STEP later. What the one after it asks for is told TOLD_AFTER its padlock
-- has gone, over TOLD. LAST is one card's whole moment.
Parts.Unlock = table.freeze({
	AFTER_OPEN = 0.85,
	AFTER_TURN = 0.45,
	STEP = 1.35,
	TOLD_AFTER = 0.42,
	TOLD = 0.32,
	LAST = 2.4,
})

-- A mission unlocking on its page and its badge, seconds. Its padlock starts to give this long after the screen comes in,
-- its page is turned to, or it was bought with the page up; the rest from the padlock going: UNLOCKED! falls onto the
-- page, then CREATE has its whole width and is lit. LAST is the whole moment, padlock and all.
Parts.MissionUnlock = table.freeze({
	AFTER_OPEN = 0.95,
	AFTER_TURN = 0.7,
	AFTER_BUY = 0.3,
	STAMP_AT = 0.26,
	READY_AT = 0.56,
	LAST = 2.4,
})

-- A party by its size.
Parts.PARTY_NAMES = table.freeze({ "SOLO", "DUO", "TRIO", "QUAD" })
-- Room either side of a difficulty tag's word (DifficultyTag), both sides together.
Parts.TAG_PAD = 16
Parts.DIFFICULTY_PICTURES = DifficultyLook.PICTURES
Parts.DIFFICULTY_COLORS = DifficultyLook.COLORS
-- How hot each difficulty burns the screen (its panel's edge and glow, its rule, the map's picture), 0 to 1.
Parts.DIFFICULTY_HEAT = table.freeze({ Normal = 0.15, Hard = 0.45, Nightmare = 0.75, Hell = 1 })
-- Each difficulty's slab.
Parts.DIFFICULTY_SLABS = table.freeze({ Normal = "Go", Hard = "Gold", Nightmare = "Violet", Hell = "Red" })

function Parts.PickedMission(state: Types.TLobbyState): TData.TMission
	return MissionsCore.Of(state.PickMission()) or MissionsCore.LIST[1]
end

-- The mission pad `pad` is for.
function Parts.MissionOf(pad: Types.TPadView): TData.TMission
	return MissionsCore.Of(pad.Mission()) or MissionsCore.LIST[1]
end

-- What opens missions for this player (MissionsCore). Read again as a mission is switched off or on live.
function Parts.Standing(state: Types.TLobbyState): MissionsCore.TStanding
	Switched.Track()
	local beaten = {}
	for name, bests in state.DifficultyBests() do
		beaten[name] = MapsCore.HasKilledBoss(bests)
	end
	return { Level = state.Level(), Done = state.MissionsDone(), Beaten = beaten, Bought = state.MissionsBought() }
end

-- Whether this player may host mission `id`: the story and its level (or its Robux) open it, and its map is open to them.
function Parts.IsMissionOpen(state: Types.TLobbyState, id: number): boolean
	local mission = MissionsCore.Of(id)
	if not mission or not MissionsCore.IsOpenBy(mission, Parts.Standing(state)) then return false end
	return MapsCore.IsUnlockedBy(MissionsCore.MapOf(mission), state.Level(), state.BossKills())
end

-- Whether mission `id` is open to this player and they have not seen it unlock. The story's first is open from the start.
function Parts.IsMissionNews(state: Types.TLobbyState, id: number): boolean
	local mission = MissionsCore.Of(id)
	if not mission or mission == MissionsCore.STORY[1] or state.MissionsShown()[mission.Name] then return false end
	return Parts.IsMissionOpen(state, id)
end

-- A mission's whole name in the player's language, its lines translated as its page's are.
function Parts.MissionName(mission: TData.TMission): string
	local lines = table.create(#mission.Title)
	for index, line in mission.Title do
		lines[index] = Translate.T(line)
	end
	return table.concat(lines, " ")
end

-- The boss of `gate` in the player's language, when he is all that is left of it to finish.
local function bossLeft(state: Types.TLobbyState, gate: TData.TMission): string?
	local boss = MissionsCore.BossOf(gate)
	local isLeft = MissionsCore.LeftOf(gate, Parts.Standing(state)) == "Boss"
	return if boss and isLeft then Translate.T(boss) else nil
end

-- What is left of `gate`, the mission to finish before the one on the page, for the slab: its goal, or its boss.
function Parts.GateWord(state: Types.TLobbyState, gate: TData.TMission): string
	local boss = bossLeft(state, gate)
	if boss then return Translate.F("DEFEAT THE {boss}", { boss = string.upper(boss) }) end
	return Translate.F("FINISH {mission}", { mission = Parts.MissionName(gate) })
end

-- The word on a mission nobody can play now: one still to come, or one switched off live.
function Parts.ShutWord(mission: TData.TMission): string
	return if mission.Enabled then Translate.T("CLOSED") else Translate.T("COMING SOON")
end

-- What a mission shut to this player asks for, in a sentence.
function Parts.LockSentence(state: Types.TLobbyState, mission: TData.TMission): string
	local lock = MissionsCore.LockOf(mission, Parts.Standing(state))
	local gate = MissionsCore.GateOf(mission)
	if lock == "Story" and gate then
		local boss = bossLeft(state, gate)
		if boss then return Translate.F("Defeat the {boss} first", { boss = boss }) end
		return Translate.F("Finish {mission} first", { mission = Parts.MissionName(gate) })
	elseif lock == "Level" then
		return Translate.F("Reach level {level} for this mission", { level = mission.Level })
	end
	return Translate.T("This mission is closed for now")
end

-- Whether difficulty `index` (MapsCore.DIFFICULTIES) is open to this player on `mission`. Read every frame by the pads.
function Parts.IsDifficultyOpen(state: Types.TLobbyState, mission: TData.TMission, index: number): boolean
	return MapsCore.IsDifficultyOpenBy(index, state.DifficultyBests()[mission.Name])
end

-- How long `count` unlocks one after the other take.
function Parts.UnlockSeconds(count: number): number
	return Parts.Unlock.STEP * (count - 1) + Parts.Unlock.LAST
end

export type TLock = {
	-- Seconds into its padlock's opening (Utils/padlock): 0 shut, past its end once gone.
	Unlocking: () -> number,
	-- Drawn locked: shut for this player, or its padlock still to give.
	IsLocked: () -> boolean,
	-- Its padlock has just given on the page: false for one open from before.
	HasPopped: () -> boolean,
	-- When it gave (-math.huge from before, math.huge still shut), and seconds since.
	PoppedAt: () -> number,
	Since: () -> number,
	-- 0 to 1: how much of what it asks for is told, only once the one before it is open; and when that starts.
	Told: () -> number,
	ToldAt: () -> number,
	-- It is being told on the page: false for one told from before.
	IsTelling: () -> boolean,
}

-- Whether an unlock's moment is one that plays, not one past (-math.huge) or still shut (math.huge).
local function isPlayed(at: number): boolean
	return at ~= -math.huge and at ~= math.huge
end

-- How difficulty `order` of the mission on the page is drawn as its unlocks play (state.UnlockAt).
function Parts.DifficultyLock(state: Types.TLobbyState, order: number): TLock
	local Unlock = Parts.Unlock
	-- When the padlock of `index` starts to give.
	local function startOf(index: number): number
		if not Parts.IsDifficultyOpen(state, Parts.PickedMission(state), index) then return math.huge end
		local at, from = state.UnlockAt(), state.UnlockFrom()
		if at == -math.huge or index <= from then return -math.huge end
		return at + Unlock.STEP * (index - from - 1)
	end
	local startAt = derive(function(): number
		return startOf(order)
	end)
	local poppedAt = derive(function(): number
		return startAt() + padlock.OPEN_SECONDS
	end)
	local toldAt = derive(function(): number
		local gate = MapsCore.DifficultyGate(order)
		return if gate then startOf(gate) + padlock.OPEN_SECONDS + Unlock.TOLD_AFTER else -math.huge
	end)
	-- Read off the clock only between its two ends, so a card at rest is never worked out again.
	local unlocking = derive(function(): number
		local at = startAt()
		if at == math.huge then return 0 end
		if at == -math.huge then return Unlock.LAST end
		return math.clamp(state.Now() - at, 0, Unlock.LAST)
	end)
	local isLocked = derive(function(): boolean
		return unlocking() < padlock.OPEN_SECONDS
	end)
	local told = derive(function(): number
		local at = toldAt()
		if at == math.huge then return 0 end
		if at == -math.huge then return 1 end
		return Motion.Decelerate(Progress(state.Now(), at, Unlock.TOLD))
	end)

	return {
		Unlocking = unlocking,
		IsLocked = isLocked,
		HasPopped = derive(function(): boolean
			-- isPlayed holds back a card shut on the new mission: as it turns, isLocked is the last one's for a pass.
			return state.IsChoosing() and isPlayed(startAt()) and not isLocked()
		end),
		PoppedAt = poppedAt,
		Since = derive(function(): number
			return unlocking() - padlock.OPEN_SECONDS
		end),
		Told = told,
		ToldAt = toldAt,
		IsTelling = derive(function(): boolean
			return state.IsChoosing() and isPlayed(toldAt()) and isLocked() and told() > 0
		end),
	}
end

export type TMissionLock = {
	-- Seconds into its padlock's opening (Utils/padlock): 0 shut, past its end once gone.
	Unlocking: () -> number,
	-- Drawn locked: shut for this player, or its padlock still to give.
	IsLocked: () -> boolean,
	-- Its padlock has just given on the page: false for one open from before.
	HasPopped: () -> boolean,
	-- When it gave (-math.huge from before, math.huge still shut), and seconds since (LAST at most).
	PoppedAt: () -> number,
	Since: () -> number,
}

-- How mission `id()` is drawn as it unlocks (state.MissionOpenAt). One open that its host has not seen unlock stays drawn
-- shut until it is on the page and plays.
function Parts.MissionLock(state: Types.TLobbyState, id: () -> number): TMissionLock
	local last = Parts.MissionUnlock.LAST
	local startAt = derive(function(): number
		local mission = id()
		if not Parts.IsMissionOpen(state, mission) then return math.huge end
		if not state.IsHost() then return -math.huge end
		if state.PickMission() == mission and isPlayed(state.MissionOpenAt()) then return state.MissionOpenAt() end
		return if Parts.IsMissionNews(state, mission) then math.huge else -math.huge
	end)
	local unlocking = derive(function(): number
		local at = startAt()
		if at == math.huge then return 0 end
		if at == -math.huge then return last end
		return math.clamp(state.Now() - at, 0, last)
	end)
	local isLocked = derive(function(): boolean
		return unlocking() < padlock.OPEN_SECONDS
	end)

	return {
		Unlocking = unlocking,
		IsLocked = isLocked,
		HasPopped = derive(function(): boolean
			return state.IsChoosing() and isPlayed(startAt()) and not isLocked()
		end),
		PoppedAt = derive(function(): number
			return startAt() + padlock.OPEN_SECONDS
		end),
		Since = derive(function(): number
			return unlocking() - padlock.OPEN_SECONDS
		end),
	}
end

export type TChips = {
	Count: number,
	Color: Color3,
	-- What they are thrown off, px, and seconds since.
	From: Vector2,
	Since: () -> number,
	-- Px, and px a second.
	SizeMin: number,
	SizeMax: number,
	Speed: number,
	Life: number,
}
local Chip = table.freeze({ DRAG = 4.2, FALL = 260, SPIN = 280 })

-- Square chips thrown off a thing as its padlock goes, about their parent's top left.
function Parts.Chips(props: TChips): { Frame }
	local since, from = props.Since, props.From
	local chips = table.create(props.Count)
	for index = 1, props.Count do
		local side = math.round(props.SizeMin + (props.SizeMax - props.SizeMin) * (((index * 37) % 10) / 10))
		local speed = props.Speed * (0.5 + 0.5 * (((index * 59) % 10) / 10))
		local angle = (index + 0.3 * (index % 3)) / props.Count * math.pi * 2
		local way = Vector2.new(math.cos(angle), math.sin(angle))
		-- Off its edge, whichever side it leaves by.
		local edge = 0.4 * math.min(from.X / math.max(math.abs(way.X), 0.01), from.Y / math.max(math.abs(way.Y), 0.01))
		chips[index] = create("Frame")({
			Name = "Chip",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(side, side),
			BackgroundColor3 = props.Color:Lerp(Palette.White, if index % 3 == 0 then 0.75 else 0.25),
			BorderSizePixel = 0,
			Position = function()
				local t = math.max(since(), 0)
				local out = edge + speed / Chip.DRAG * (1 - math.exp(-Chip.DRAG * t))
				return UDim2.fromOffset(math.round(way.X * out), math.round(way.Y * out + Chip.FALL * t * t))
			end,
			Rotation = function()
				return since() * Chip.SPIN * (if index % 2 == 0 then 1 else -1)
			end,
			BackgroundTransparency = function()
				return math.clamp((since() / props.Life - 0.45) / 0.55, 0, 1)
			end,
		})
	end
	return chips
end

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

-- A mission's picture (`mission` a source) with its light behind it, its middle at (`x`, `y`) of its parent's top right
-- and `size` px across: the pieces, for the caller to place over its own.
function Parts.MissionPicture(mission: () -> TData.TMission, x: number, y: () -> number, size: number): { Instance }
	return {
		create("ImageLabel")({
			Name = "Light",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, x, 0, math.round(y() + 12)),
			Size = UDim2.fromOffset(size * 1.36, size * 1.36),
			BackgroundTransparency = 1,
			Image = Parts.SOFT,
			ImageColor3 = function()
				return mission().Accent
			end,
			ImageTransparency = 0.55,
			ZIndex = 5,
		}),
		create("ImageLabel")({
			Name = "Subject",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.new(1, x, 0, y())
			end,
			Size = UDim2.fromOffset(size, size),
			BackgroundTransparency = 1,
			Image = function()
				return mission().Picture
			end,
			ZIndex = 7,
		}),
	}
end

-- What a mission pays at difficulty `index`, as its two readouts' words: Gems, then XP.
function Parts.PrizeWords(mission: TData.TMission, index: number): (string, string)
	local gems, xp = MissionsCore.PrizeOf(mission, index)
	return `+{Components.Commas(gems)}`, `+{xp}`
end
Parts.PRIZE_PICTURES = table.freeze({ EIcons.Gem, EIcons.Rank })
-- Each prize's lettered colour, beside its picture: the Gems' blue and the XP's gold.
Parts.PRIZE_COLORS = table.freeze({ Theme.Color.Gem, Palette.Gold })

-- A difficulty's name on its own slab `size` big, `props` placing it: wider for a word longer in the player's language
-- (from its left), never narrower.
function Parts.DifficultyTag(difficulty: () -> string, textSize: number, size: Vector2, props: { [any]: any }): Frame
	return Components.Slab({
		Kind = function()
			return Parts.DIFFICULTY_SLABS[difficulty()] or "Go"
		end,
	}, {
		Name = "Difficulty",
		ZIndex = 6,
		Size = function()
			local words = TextFit.Width(Translate.T(string.upper(difficulty())), textSize)
			return UDim2.fromOffset(math.max(size.X, math.ceil(words) + Parts.TAG_PAD), size.Y)
		end,
		Parts.Label({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextSize = textSize,
			ZIndex = 8,
			Text = function()
				return string.upper(difficulty())
			end,
		}),
		props,
	})
end

-- How much of a pad's wait is left, 0 to 1, of `total` (what it ran down from as it was last set), draining toward each
-- second as it is told; nothing once the party is going.
function Parts.CountdownShare(seconds: () -> number, total: () -> number, isGoing: () -> boolean): () -> number
	return Hand.Spring(function(): number
		if isGoing() then return 0 end
		return math.clamp(math.max(seconds(), 0) / math.max(total(), 1), 0, 1)
	end, Parts.Timing.BAR_PERIOD)
end

-- A countdown's bar: `share` of `size` filled in `color` over his dark track, `props` placing it.
function Parts.CountdownBar(share: () -> number, size: Vector2, color: any, props: { [any]: any }): Frame
	return create("Frame")({
		Name = "Track",
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundColor3 = Parts.BAR_TRACK,
		BorderSizePixel = 0,
		ZIndex = 4,
		create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		create("Frame")({
			Name = "Fill",
			Size = function()
				return UDim2.fromOffset(math.round(size.X * share()), size.Y)
			end,
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			ZIndex = 5,
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		}),
		props,
	})
end

-- Runs `react(current, last)` on every change of `value` after its first reading: a punch, a flash, a tick.
function Parts.OnChange<T>(value: () -> T, react: (current: T, last: T) -> ())
	local isRead = false
	local last: T
	vide.effect(function()
		local current = value()
		vide.untrack(function()
			if isRead and current ~= last then react(current, last) end
			isRead = true
			last = current
		end)
	end)
end

-- Seconds since the screen opened (below 0 while it is still to come) or shut, held once every gesture is over, so the clock ticking for a later gesture
-- works none of the open out again.
function Parts.Elapsed(state: Types.TLobbyState): () -> number
	return derive(function(): number
		return math.min(state.Now() - state.ChoosingAt(), Parts.Timing.SETTLED)
	end)
end

-- How far a piece has grown onto its place, 0 to 1: decelerating in after `delay` as the screen opens, held while it
-- shuts so it rides out with its panel.
function Parts.Dealt(state: Types.TLobbyState, elapsed: () -> number, delay: number): () -> number
	return derive(function(): number
		if not state.IsChoosing() then return 1 end
		return Motion.Decelerate(Progress(elapsed(), delay, Parts.Timing.DEAL))
	end)
end

-- A colour gliding to `target` on a spring pinned where it is at each change of target, as Hand.Spring pins a number:
-- vide settles a spring within a ten-thousandth of how far it was last put from its goal, so one never put (put at 0)
-- can step for ever, rewriting everything hung off it (UI.md, "A vide spring that returns to ZERO never settles").
function Parts.ColorSpring(target: () -> Color3, period: number): () -> Color3
	local goal = derive(function(): Color3
		return target()
	end)
	local value, configure = vide.spring(goal, period, 1)
	vide.effect(function()
		goal()
		vide.untrack(function()
			configure({ position = value() })
		end)
	end)

	return value
end

-- How hot the picked difficulty burns the screen, 0 to 1, and its colour, both gliding to a new pick.
function Parts.Heat(state: Types.TLobbyState): (() -> number, () -> Color3)
	local heat = Hand.Spring(function(): number
		return Parts.DIFFICULTY_HEAT[state.PickDifficulty()] or 0
	end, HEAT_PERIOD)
	local color = Parts.ColorSpring(function(): Color3
		return Parts.DIFFICULTY_COLORS[state.PickDifficulty()] or Palette.Green
	end, HEAT_PERIOD)
	return heat, color
end

-- The clock for words that land at `at()` (Lettered's Clock), held once they have: at rest nothing hung off it is worked
-- out again.
function Parts.LandingClock(state: Types.TLobbyState, at: () -> number): () -> number
	return derive(function(): number
		local landsAt = at()
		if not isPlayed(landsAt) then return 0 end
		return math.min(state.Now(), landsAt + Lettered.LAND_SECONDS)
	end)
end

-- 0 to 1 over `seconds` from the stamp `at()` (and `delay` after it), read off the clock only while it runs.
function Parts.Since(state: Types.TLobbyState, at: () -> number, seconds: number, delay: number?): () -> number
	return derive(function(): number
		return Progress(state.Now(), at(), seconds, delay)
	end)
end

return Parts
