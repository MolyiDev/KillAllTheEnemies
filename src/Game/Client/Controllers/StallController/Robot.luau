-- ECHO at its stall (StallController; PlanMonetization.md section 8, Animations.md 65): which of its clips plays. An
-- act is a clip and what its events do. A busy act (arriving, conducting the stands up, stocking the stall, dealing a
-- new counter) is never cut: a second one waits its turn. A reaction (a bow at a buy, a shrug at a refusal, a sad
-- shake at a sale, a snap that sets a good down again) cuts the idle or another reaction, and is let go (its OnCancel)
-- while a busy act plays. Leaving cuts everything. Between acts it idles, and now and then welcomes whoever stands at
-- its counter or does its little dance. Its face follows each clip's moods. The clips run on the stall's clock (Rig),
-- and without a rig its events still come on time. Plain functions over the show they make.
local Clips = require(script.Parent.Clips)
local Cues = require(script.Parent.Cues)
local Rig = require(script.Parent.Rig)

local Robot = {}

local CLIPS = Clips.Robot

local Tune = table.freeze({
	-- An idle fidget every FIDGET seconds, give or take; its dance one time in DANCE_ODDS.
	FIDGET = NumberRange.new(14, 24),
	DANCE_ODDS = 4,
	-- Its thruster's power: its bell's speed up or down (studs a second) for full power, eased toward it at this rate.
	FULL_SPEED = 24,
	EASE = 10,
})

export type TAct = {
	Clip: string,
	IsBusy: boolean,
	IsLeave: boolean?,
	OnEvent: ((event: string) -> ())?,
	OnEnd: (() -> ())?,
	OnCancel: (() -> ())?,
}

export type TShow = {
	Rig: Rig.TRig?,
	Act: TAct?,
	Queue: { TAct },
	-- The clip playing on its own clock (Idle between acts), its start and how far the last step was.
	Clip: string,
	ClipAt: number,
	ClipLast: number,
	NextFidgetAt: number,
	OnFace: (mood: string) -> (),
	-- Its thruster: where its bell was last frame, and the power eased to.
	BellY: number?,
	Power: number,
	-- Its sounds (its clips' cues, its arm servo, its hum).
	Cues: Cues.TState,
}

local random = Random.new()

local function play(show: TShow, name: string, clock: number, blend: number?)
	Cues.Cut(show.Cues)
	show.Clip, show.ClipAt, show.ClipLast = name, clock, -1e-6
	local rig = show.Rig
	if rig then Rig.Play(rig, name, clock, blend) end
end

local function idle(show: TShow, clock: number)
	show.Act = nil
	play(show, "Idle", clock)
	show.NextFidgetAt = clock + random:NextNumber(Tune.FIDGET.Min, Tune.FIDGET.Max)
end

-- The robot's show on `rig` (nil: a stand-in, still timed), its face's moods handed to `onFace`.
function Robot.New(rig: Rig.TRig?, onFace: (mood: string) -> (), clock: number): TShow
	if rig then Rig.Warm(rig) end
	return {
		Rig = rig,
		Act = nil,
		Queue = {},
		Clip = "Idle",
		ClipAt = clock,
		ClipLast = 0,
		NextFidgetAt = math.huge,
		OnFace = onFace,
		BellY = nil,
		Power = 0,
		Cues = Cues.New(),
	}
end

-- Whether a busy act plays or waits.
function Robot.IsBusy(show: TShow): boolean
	local act = show.Act
	return (act ~= nil and act.IsBusy) or #show.Queue > 0
end

-- Whether it idles.
function Robot.IsIdle(show: TShow): boolean
	return show.Act == nil and #show.Queue == 0
end

local function begin(show: TShow, act: TAct, clock: number)
	show.Act = act
	play(show, act.Clip, clock)
end

-- `act` from `clock`: a busy one now or after the busy ones before it, a reaction now unless a busy act plays (then
-- let go: false), leaving at once whatever plays.
function Robot.Start(show: TShow, act: TAct, clock: number): boolean
	local current = show.Act
	if act.IsLeave then
		for _, waiting in show.Queue do
			if waiting.OnCancel then waiting.OnCancel() end
		end
		table.clear(show.Queue)
		if current and current.OnCancel then current.OnCancel() end
		begin(show, act, clock)
		return true
	end
	if current and current.IsLeave then
		if act.OnCancel then act.OnCancel() end
		return false
	end
	if act.IsBusy then
		if current and current.IsBusy then
			table.insert(show.Queue, act)
			return true
		end
		if current and current.OnCancel then current.OnCancel() end
		begin(show, act, clock)
		return true
	end
	if Robot.IsBusy(show) then
		if act.OnCancel then act.OnCancel() end
		return false
	end
	if current and current.OnCancel then current.OnCancel() end
	begin(show, act, clock)
	return true
end

-- One frame at `clock` (`dt` on): its clip's time, events and moods, the next act once one runs out, a fidget when
-- it has idled long enough (`fidget` picks it: nil for none now).
function Robot.Step(show: TShow, clock: number, dt: number, fidget: (() -> TAct?)?)
	local clip = CLIPS[show.Clip]
	local act = show.Act
	if clip then
		local into = clock - show.ClipAt
		Rig.Passed(clip, show.ClipLast, into, if act then act.OnEvent else nil, show.OnFace)
		local body = if show.Rig then show.Rig.Parts.Root else nil
		if body then Cues.Passed(show.Cues, "Robot", show.Clip, show.ClipLast, into, body) end
		show.ClipLast = into
		if not clip.IsLooped and into >= clip.Seconds then
			show.Act = nil
			if act and act.OnEnd then act.OnEnd() end
			-- An OnEnd may have started the next act itself.
			if show.Act == nil then
				local waiting = table.remove(show.Queue, 1)
				if waiting then
					begin(show, waiting, clock)
				elseif not (act and act.IsLeave) then
					idle(show, clock)
				end
			end
		end
	end
	if show.Act == nil and show.Clip == "Idle" and clock >= show.NextFidgetAt then
		show.NextFidgetAt = clock + random:NextNumber(Tune.FIDGET.Min, Tune.FIDGET.Max)
		local picked = if fidget then fidget() else nil
		if picked then begin(show, picked, clock) end
	end
	local rig = show.Rig
	if rig then Rig.Step(rig, clock) end

	-- Its hum while it hovers: from the stop at the end of its fall to its launch.
	local into = clock - show.ClipAt
	local isHovering = not (show.Clip == "Arrive" and into < CLIPS.Arrive.Events.Stop)
		and not (show.Clip == "Leave" and into >= CLIPS.Leave.Events.Launch)
	Cues.Hum(show.Cues, if rig then rig.Parts.Root else nil, isHovering, dt)
	Cues.Step(show.Cues, dt)

	-- The thruster burns harder the faster the bell climbs or brakes.
	local bell = if rig then rig.Parts.Thruster else nil
	if bell and dt > 0 then
		local y = bell.Position.Y
		local speed = if show.BellY then math.abs(y - show.BellY) / dt else 0
		show.BellY = y
		local want = math.clamp(speed / Tune.FULL_SPEED, 0, 1)
		show.Power += (want - show.Power) * math.min(1, Tune.EASE * dt)
	end
end

-- Whether its fidget may be its dance this time.
function Robot.IsDanceTurn(): boolean
	return random:NextInteger(1, Tune.DANCE_ODDS) == 1
end

-- Seconds into the clip playing at `clock`, and its name.
function Robot.Into(show: TShow, clock: number): (string, number)
	return show.Clip, clock - show.ClipAt
end

return Robot
