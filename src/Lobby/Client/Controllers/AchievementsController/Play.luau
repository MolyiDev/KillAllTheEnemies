--!nonstrict
-- Plays a look's beats (Parts.Replay) as its clock reaches them: the wall scrolled to what is next, the medal's way off
-- it and home, each strike, each prize thrown, and the controller told once all of it has played (Over; the server
-- paid as the look began). The pieces draw themselves off the same replay; this is what happens once at a moment. What
-- it does is handed in (THooks), so the story plays the very beats the game does.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AchievementsCore = require(ReplicatedStorage.GlobalShared.Core.AchievementsCore)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Types)

local Beat = Parts.Beat
local LIST = AchievementsCore.LIST

-- The ticks under a medal filling on the stage (one of the hardest's), and under the wall's as they fill.
local CHARGE_TICKS = 6
local HARDEST_TICKS = 14
local FILL_TICKS = 5
-- Sent home this soon after its last prize has left, at the soonest.
local SKIP_AFTER = 0.12

export type TCue = "Fill" | "Quick" | "Leave" | "Rise" | "Charge" | "Strike" | "Forge" | "Land"
export type THooks = {
	-- `step` counts the ticks of a run, 0 the first; `index` is the achievement it is about.
	Sound: (cue: TCue, index: number, step: number) -> (),
	-- The wall brought to the medal at `index`, and where that medal is now.
	Follow: (index: number) -> (),
	Locate: (index: number) -> { At: Vector2, Size: number }?,
	-- Prize `order` of the one on the stage leaves; every prize of those struck on the wall leaves together.
	Pay: (index: number, order: number) -> (),
	PayTogether: (indexes: { number }) -> (),
	Over: () -> (),
}

export type TPlay = {
	-- A new replay is in the state: its beats start over.
	Start: () -> (),
	Step: (now: number) -> (),
	-- A press on the stage: the one on it goes home now, or as soon as its prizes have left. Returns whether there is one.
	Skip: (now: number) -> boolean,
	-- The look was cut short: whatever is left is let through silently, and it counts as seen.
	Settle: () -> (),
	IsPlaying: () -> boolean,
}

local Play = {}

function Play.New(state: Types.TAchievementsState, hooks: THooks): TPlay
	-- What has happened already, by a word of its own.
	local fired: { [string]: true } = {}
	local isSkipWanted = false
	local isOver = true

	-- True the first time `at` is reached.
	local function reached(now: number, at: number, word: string): boolean
		if now < at or fired[word] then return false end
		fired[word] = true
		return true
	end

	local function pick(index: number, now: number)
		state.Picked(index)
		state.PickedAt(now)
	end

	local function locate(index: number)
		local place = hooks.Locate(index)
		if place then state.Place(place) end
	end

	local function stepStaged(finish: Types.TFinish, order: number, now: number)
		local index = finish.Index
		if reached(now, finish.StartAt - Beat.SCROLL, `{order}Follow`) then hooks.Follow(index) end
		if reached(now, finish.StartAt, `{order}Leave`) then
			locate(index)
			pick(index, now)
			hooks.Sound("Leave", index, 0)
		end
		if reached(now, finish.StrikeAt - Beat.RISE, `{order}Rise`) then hooks.Sound("Rise", index, 0) end
		local chargeAt = finish.StartAt + Beat.FLY
		local ticks = if LIST[index].IsHardest then HARDEST_TICKS else CHARGE_TICKS
		for tick = 1, ticks do
			-- Closer together as it fills.
			local share = 1 - (1 - (tick - 1) / ticks) ^ 1.6
			if reached(now, chargeAt + Parts.ChargeOf(index) * share, `{order}Charge{tick}`) then
				hooks.Sound("Charge", index, tick - 1)
			end
		end
		if reached(now, finish.StrikeAt, `{order}Strike`) then hooks.Sound("Strike", index, 0) end
		for prize in LIST[index].Prizes do
			if reached(now, Parts.PrizeAt(finish, prize), `{order}Prize{prize}`) then hooks.Pay(index, prize) end
		end
		local forgeAt = Parts.ForgeAt(finish)
		if forgeAt and reached(now, forgeAt, `{order}Forge`) then hooks.Sound("Forge", index, 0) end
		if reached(now, finish.LeaveAt, `{order}Home`) then
			locate(index)
			hooks.Sound("Leave", index, 1)
		end
		if reached(now, finish.LandAt, `{order}Land`) then hooks.Sound("Land", index, 0) end
	end

	-- The staged one on show now, and its place in the replay.
	local function onStage(now: number): (Types.TFinish?, number)
		local replay = state.Replay()
		if replay then
			for order, finish in replay.Finishes do
				if finish.IsStaged and now >= finish.StartAt and now < finish.LeaveAt then return finish, order end
			end
		end

		return nil, 0
	end

	-- Everything from the one at `order` leaving the stage on comes `by` sooner.
	local function bring(order: number, by: number)
		local replay = state.Replay() :: Types.TReplay
		local sooner = table.clone(replay)
		sooner.Finishes = table.clone(replay.Finishes)
		for each = order, #replay.Finishes do
			local finish = table.clone(replay.Finishes[each])
			if each > order then
				finish.StartAt -= by
				finish.StrikeAt -= by
				finish.PaidAt -= by
			end
			finish.LeaveAt -= by
			finish.LandAt -= by
			sooner.Finishes[each] = finish
		end
		sooner.EndsAt -= by
		state.Replay(sooner)
	end

	local play = {}

	function play.Start()
		table.clear(fired)
		isSkipWanted = false
		isOver = state.Replay() == nil
	end

	function play.IsPlaying(): boolean
		return not isOver
	end

	function play.Skip(now: number): boolean
		if isOver or not onStage(now) then return false end
		isSkipWanted = true
		return true
	end

	function play.Step(now: number)
		local replay = state.Replay()
		if isOver or not replay then return end

		local isMoving = false
		for index, from in replay.From do
			if from < (state.Progress()[index] or 0) and not Parts.FinishOf(replay, index) then
				isMoving = true
				break
			end
		end
		if isMoving then
			for tick = 1, FILL_TICKS do
				if reached(now, replay.FillAt + Beat.FILL * (tick - 1) / FILL_TICKS, `Fill{tick}`) then
					hooks.Sound("Fill", 0, tick - 1)
				end
			end
		end

		local together = {}
		local lastStruckAt = math.huge
		for order, finish in replay.Finishes do
			if finish.IsStaged then
				stepStaged(finish, order, now)
				continue
			end
			table.insert(together, finish.Index)
			lastStruckAt = finish.StrikeAt
			if reached(now, finish.StrikeAt - Beat.ROW_STEP * 0.8, `{order}Follow`) then hooks.Follow(finish.Index) end
			if reached(now, finish.StrikeAt, `{order}Strike`) then
				pick(finish.Index, now)
				hooks.Sound("Quick", finish.Index, order - 1)
			end
		end
		if #together > 0 and reached(now, lastStruckAt + Beat.QUICK_PAY, "Together") then
			hooks.PayTogether(together)
		end

		if isSkipWanted then
			local finish, order = onStage(now)
			if not finish then
				isSkipWanted = false
			elseif now >= Parts.PrizeAt(finish, #LIST[finish.Index].Prizes) + SKIP_AFTER then
				isSkipWanted = false
				bring(order, finish.LeaveAt - now)
			end
		end

		if now >= (state.Replay() :: Types.TReplay).EndsAt then
			isOver = true
			hooks.Over()
		end
	end

	function play.Settle()
		if isOver then return end
		isOver = true
		hooks.Over()
	end

	return play
end

return Play
