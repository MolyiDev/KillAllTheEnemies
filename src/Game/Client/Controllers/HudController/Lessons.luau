--!nonstrict
-- A player's first run brings the HUD's buttons in one at a time, each the moment it is of use, and GOOBER says what it is
-- for with an arrow on it (the user's, 2026-12-26: thirteen buttons at once met a new player). Nothing waits for a press:
-- the line and the arrow go by themselves, at once if the button is pressed. A button pressed by its key before its turn, or
-- needed before it, comes in at once. What sells Gold comes in with nothing said. Which run is the first is the server's
-- word (Squad.FirstRun); every other run has all of them from the start.
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local AbilityController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AbilityController)
local ProfileController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.ProfileController)
local DialogueController = require(script.Parent.Parent.DialogueController)
local HealthController = require(script.Parent.Parent.HealthController)
local MatchController = require(script.Parent.Parent.MatchController)
local AbilityColumn = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.AbilityColumn)
local Spotlight = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Spotlight)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local hudLocks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.hudLocks)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local tutorialPrompt = require(script.Parent.Parent.Parent.Utils.tutorialPrompt)
local Types = require(script.Parent.Types)

-- Seconds on UiClock, but where said.
local Tune = table.freeze({
	-- The button comes in, then the line and the arrow, up this long together: the longest voice and a moment to read.
	SAY_AFTER = 0.3,
	UP = 3.3,
	-- Longer than that, so the line never leaves before the arrow.
	HOLD = 30,
	-- A button that is not drawn by then is let be, unsaid.
	GIVE_UP = 1.5,
	-- Between one and the next, and how long nothing else must have been told of before one comes.
	GAP = 8,
	SETTLE = 1.5,
	-- Cut short before this, it is said again in its turn: nobody has read it.
	READ = 1.8,
	-- Over the HUD, under the squad and settings screens.
	ORDER = 1,
})

-- What the run opens with: the gun and the ability the tutorial taught, and what comes in only when it is needed.
local KEPT: { hudLocks.TName } = { "Weapon", "Ability1", "Items", "ChargeNow" }

type TRun = {
	-- When it began, on os.clock() (the Controllers' stamps) and on UiClock (the HUD's).
	StartedAt: number,
	UiStartedAt: number,
	-- The lessons begun or not needed, by lock: none of them comes again, but one cut short (drop).
	Done: { [string]: boolean? },
	-- No lesson comes before this.
	QuietUntil: number,
	Up: TUp?,
}

type TUp = {
	Lesson: TLesson,
	At: number,
	-- The line's place among those said, nil until it is.
	LineId: number?,
}

type TLesson = {
	Lock: hudLocks.TName,
	-- The button's own name (tutorialPrompt.HudCard) and where the arrow stands by it. None, and it comes in unsaid.
	Card: string?,
	Side: Spotlight.TSide?,
	Clear: number?,
	Mood: string?,
	Text: string?,
	IsDue: (state: Types.THudState, run: TRun) -> boolean,
	-- It is needed now, whatever else is on the screen; its line still waits its turn.
	IsNeeded: ((state: Types.THudState, run: TRun) -> boolean)?,
	-- Pressed already, or its line fits no more: it comes in, and nothing is said.
	IsKnown: (state: Types.THudState, run: TRun) -> boolean,
}

-- What init tells of the rest of the HUD.
type TWatch = {
	-- Something else is told of, or a fight wants every eye: no lesson comes now.
	IsBusy: (now: number) -> boolean,
	-- The HUD is out of sight, or a screen is over it: the one up goes at once.
	IsHidden: () -> boolean,
}

export type TLessons = {
	Begin: (now: number) -> (),
	-- One HUD step: whether a lesson is up.
	Step: (now: number) -> boolean,
	End: () -> (),
}

local Lessons = {}

local function wasUsed(slot: number, since: number): boolean
	local held = AbilityController.Slots[slot]
	return held ~= nil and (held.UsedAt > since or held.DeniedAt > since)
end

local function hasVoted(run: TRun): boolean
	return MatchController.VotedAt > run.StartedAt
end

-- HEAL ALL or NUKE ALL stands where `lesson`'s arrow would: every button but HEALTH is on that side.
local function isInTheWay(state: Types.THudState, lesson: TLesson): boolean
	return lesson.Side ~= "Right" and state.AskedItem() ~= ""
end

-- In the order a new player meets them: with several due, the first goes first.
local LESSONS: { TLesson } = {
	{
		Lock = "Health",
		Card = "Health",
		Side = "Right",
		Mood = "Worried",
		Text = Translate.Mark("That hurt! This gives you <font color='#FFC13B'>more health.</font>"),
		IsDue = function(_, run)
			return HealthController.HurtAt > run.StartedAt
		end,
		IsKnown = function(_, run)
			if HealthController.UpgradeAskedAt > run.StartedAt or HealthController.UpgradeDeniedAt > run.StartedAt then
				return true
			end
			-- Never hurt by now: there is Gold to spend all the same.
			return MatchController.Round >= 5 and HealthController.HurtAt <= run.StartedAt
		end,
	},
	{
		Lock = "Ability2",
		Card = "Ability2",
		Side = "Left",
		Mood = "Glad",
		Text = Translate.Mark("A <font color='#FFC13B'>second ability!</font> It costs Gold too."),
		IsDue = function()
			return MatchController.Round >= 2
		end,
		IsKnown = function(state, run)
			return wasUsed(state.Abilities[2].Slot, run.StartedAt)
		end,
	},
	{
		Lock = "Skip",
		Card = "SkipWave",
		Side = "Under",
		Mood = "Wink",
		Text = Translate.Mark("Too easy? This calls the <font color='#FFC13B'>next wave.</font>"),
		-- Said while it can be pressed: it is grey through the countdown and while a wave still pours in.
		IsDue = function(state)
			return MatchController.Round >= 4 and state.CanSkip()
		end,
		-- A squadmate wants to skip, and the wave waits on this player's vote.
		IsNeeded = function()
			return MatchController.Votes > 0
		end,
		IsKnown = function(_, run)
			return hasVoted(run)
		end,
	},
	{
		Lock = "Ultimate",
		Card = "Ultimate",
		Side = "Left",
		Clear = AbilityColumn.CHARGE_LEFT - AbilityColumn.RIGHT,
		Mood = "Determined",
		Text = Translate.Mark("Kill monsters to charge your <font color='#FFC13B'>ultimate!</font>"),
		IsDue = function()
			return MatchController.Round >= 5
		end,
		-- Full before its wave: it is theirs to use, and how it fills need not be said.
		IsKnown = function(state, run)
			return state.Ultimate.IsReady() or wasUsed(state.Ultimate.Slot, run.StartedAt)
		end,
	},
	{
		Lock = "AutoSkip",
		Card = "AutoSkip",
		Side = "Under",
		Mood = "Wink",
		Text = Translate.Mark("Turn this on and I'll <font color='#FFC13B'>skip for you.</font>"),
		-- Once they have skipped a wave.
		IsDue = function(_, run)
			return hasVoted(run) and MatchController.Round > MatchController.VotedRound
		end,
		IsKnown = function()
			return ProfileController.IsAutoSkip
		end,
	},
	{
		Lock = "GoldPacks",
		IsDue = function()
			return MatchController.Round >= 6
		end,
		IsKnown = function(state, run)
			return state.GoldDeniedAt() > run.UiStartedAt
		end,
	},
}

function Lessons.New(state: Types.THudState, watch: TWatch): TLessons
	local run: TRun? = nil
	local light: Spotlight.TSpotlight? = nil

	-- Brings `lesson`'s button in, `isSaid` with a line to come: a card pressed for or needed comes in without a sound.
	local function open(lesson: TLesson, now: number, isSaid: boolean)
		if hudLocks.Shown(lesson.Lock) then return end
		hudLocks.Open(lesson.Lock, now)
		if isSaid then uiSounds.Unlock() end
	end

	-- The one up goes: its button was pressed ("Taken"), its time is over ("Read"), or something came over it ("Cut": it
	-- comes again if it was not read). Another's line in its place is left alone.
	local function drop(current: TRun, now: number, how: "Taken" | "Read" | "Cut")
		local up = current.Up
		if not up then return end
		current.Up = nil
		current.QuietUntil = now + Tune.GAP
		if how == "Cut" and (not up.LineId or now < up.At + Tune.READ) then current.Done[up.Lesson.Lock] = nil end
		if not up.LineId then return end
		if light then
			if how == "Taken" then
				light.Clear()
			else
				light.Leave()
			end
		end
		if DialogueController.LineId == up.LineId then DialogueController.End() end
	end

	-- The line and the arrow, once the button is in. False when it never came.
	local function say(up: TUp, now: number): boolean
		local lesson = up.Lesson
		local card = tutorialPrompt.HudCard(lesson.Card :: string)
		if not card then return now < up.At + Tune.GIVE_UP end

		DialogueController.Begin(function(): number
			return 0
		end, true)
		DialogueController.Goober(lesson.Text :: string, lesson.Mood :: any, Tune.HOLD)
		uiSounds.Play("Radio")
		up.LineId = DialogueController.LineId
		up.At = now
		local spotlight = light or Spotlight.New(Tune.ORDER)
		light = spotlight
		spotlight.Point(card, Theme.Palette.Gold, lesson.Side :: Spotlight.TSide, lesson.Clear)
		spotlight.SetLineFrom(DialogueController.GooberFrame())

		return true
	end

	local function stepUp(current: TRun, up: TUp, now: number)
		local isCut = watch.IsHidden()
			or isInTheWay(state, up.Lesson)
			or (up.LineId ~= nil and DialogueController.LineId ~= up.LineId)
		if isCut then
			drop(current, now, "Cut")
			return
		end

		local isOver = false
		if up.LineId then
			isOver = now >= up.At + Tune.UP
		elseif now >= up.At + Tune.SAY_AFTER then
			isOver = not say(up, now)
		end
		if isOver then drop(current, now, "Read") end
	end

	-- What needs no lesson, or cannot wait for its turn: pressed while it is explained, pressed before, needed now.
	local function stepPressed(current: TRun, now: number)
		for _, lesson in LESSONS do
			local isKnown = lesson.IsKnown(state, current)
			if current.Done[lesson.Lock] then
				local up = current.Up
				if isKnown and up and up.Lesson == lesson then drop(current, now, "Taken") end
			elseif isKnown then
				current.Done[lesson.Lock] = true
				open(lesson, now, false)
			elseif lesson.IsNeeded and lesson.IsNeeded(state, current) then
				open(lesson, now, false)
			end
		end
	end

	-- The first due comes up. One already in unsaid (needed, or cut short) is due.
	local function startNext(current: TRun, now: number)
		for _, lesson in LESSONS do
			if current.Done[lesson.Lock] then continue end
			if not hudLocks.Shown(lesson.Lock) and not lesson.IsDue(state, current) then continue end
			local isSaid = lesson.Text ~= nil
			if isSaid and isInTheWay(state, lesson) then continue end
			current.Done[lesson.Lock] = true
			open(lesson, now, isSaid)
			if isSaid then current.Up = { Lesson = lesson, At = now, LineId = nil } end
			return
		end
	end

	local function stop()
		local current = run
		if not current then return end
		run = nil
		drop(current, 0, "Read")
		if light then light.Destroy() end
		light = nil
		hudLocks.Release()
	end

	return {
		Begin = function(now: number)
			stop()
			hudLocks.LockAll(KEPT)
			run = {
				StartedAt = os.clock(),
				UiStartedAt = now,
				Done = {},
				QuietUntil = now + Tune.SETTLE,
				Up = nil,
			}
		end,
		Step = function(now: number): boolean
			local current = run
			if not current then return false end

			stepPressed(current, now)
			local up = current.Up
			if up then
				stepUp(current, up, now)
			elseif watch.IsHidden() or watch.IsBusy(now) or DialogueController.IsSpeaking() then
				current.QuietUntil = math.max(current.QuietUntil, now + Tune.SETTLE)
			elseif now >= current.QuietUntil then
				startNext(current, now)
			end

			return current.Up ~= nil
		end,
		End = stop,
	}
end

return Lessons
