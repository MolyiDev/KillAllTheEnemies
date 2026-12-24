-- GOOBER at its stall (StallController; PlanMonetization.md section 8, Animations.md 65): which of its clips plays. An
-- act is a clip and what its events do. A busy act (arriving, conducting the stands up, stocking the stall, dealing a
-- new counter) is never cut: a second one waits its turn. A reaction (a bow at a buy, a shrug at a refusal, a sad
-- shake at a sale, a snap that sets a good down again) cuts the idle or another reaction, and is let go (its OnCancel)
-- while a busy act plays. Leaving cuts everything. Between acts it idles, and now and then welcomes whoever stands at
-- its counter or does its little dance. Its face follows each clip's moods. The clips run on the stall's clock (Rig),
-- and without a rig its events still come on time. Its Arrive and Leave carry their own SKY studs of sky; past its
-- Leave it climbs on and goes as the pods do (skyExit). On a map with a rock roof it comes and goes through the rock (Cave),
-- its Arrive and Leave its cave clips. Plain functions over the show they make.
local Cave = require(script.Parent.Cave)
local Clips = require(script.Parent.Clips)
local Cues = require(script.Parent.Cues)
local Rig = require(script.Parent.Rig)
local skyExit = require(script.Parent.Parent.Parent.Utils.skyExit)

local Robot = {}

local CLIPS = Clips.Robot
local UP = Vector3.yAxis

local Tune = table.freeze({
	-- An idle fidget every FIDGET seconds, give or take; its dance one time in DANCE_ODDS.
	FIDGET = NumberRange.new(14, 24),
	DANCE_ODDS = 4,
	-- Its thruster's power: its bell's speed up or down (studs a second) for full power, eased toward it at this rate.
	FULL_SPEED = 24,
	EASE = 10,
	-- One clip into the next over this long: an arm cut while it is out has studs to come back.
	BLEND = 0.34,
	-- How far over its place its Arrive begins and its Leave ends (echo_clips.py's HIGH).
	SKY = 70,
	-- Its Leave's last pose (Rig.Step holds it a frame short of the clip's end) is carried on up for CLIMB seconds at the
	-- speed and the pull the clip leaves it with, then it goes off into the sky.
	LEAVE_HELD = 1 / 60,
	CLIMB = 0.6,
	CLIMB_SPEED = 132,
	CLIMB_ACCEL = 132,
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
	-- Where it hovers at its stall, whether its first clip has posed it, its leaving once its climb is over, and whether
	-- it has left.
	Frame: CFrame,
	IsPosed: boolean,
	Exit: skyExit.TExit?,
	IsGone: boolean,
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
	-- Its drill and the rock it comes through (nil under a sky).
	Cave: Cave.TCave?,
	-- Its sounds (its clips' cues, its arm servo, its hum).
	Cues: Cues.TState,
}

local random = Random.new()

-- Clip `name`'s data, and the family its cues are told in (CueTimes).
local function clipOf(name: string): (Clips.TClip?, string)
	local cave = (Clips.RobotCave :: { [string]: Clips.TClip })[name]
	if cave then return cave, "RobotCave" end
	return (CLIPS :: { [string]: Clips.TClip })[name], "Robot"
end

local function play(show: TShow, name: string, clock: number, blend: number?)
	Cues.Cut(show.Cues)
	show.Clip, show.ClipAt, show.ClipLast = name, clock, -1e-6
	local rig = show.Rig
	if rig then Rig.Play(rig, name, clock, blend) end
end

local function idle(show: TShow, clock: number)
	show.Act = nil
	play(show, "Idle", clock, Tune.BLEND)
	show.NextFidgetAt = clock + random:NextNumber(Tune.FIDGET.Min, Tune.FIDGET.Max)
end

-- The robot's show on `rig` (nil: a stand-in, still timed) hovering at `frame`, its face's moods handed to `onFace`.
function Robot.New(rig: Rig.TRig?, frame: CFrame, onFace: (mood: string) -> (), clock: number): TShow
	if rig then Rig.Warm(rig) end
	return {
		Rig = rig,
		Frame = frame,
		IsPosed = false,
		Exit = nil,
		IsGone = false,
		Act = nil,
		Queue = {},
		Clip = "Idle",
		ClipAt = clock,
		ClipLast = 0,
		NextFidgetAt = math.huge,
		OnFace = onFace,
		BellY = nil,
		Power = 0,
		Cave = Cave.New(rig, frame),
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
	play(show, if show.Cave then Cave.CLIPS[act.Clip] or act.Clip else act.Clip, clock, Tune.BLEND)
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

-- Its Heart `past` seconds past the end of its Leave: on up at the clip's own speed, then off into the sky.
local function climb(show: TShow, rig: Rig.TRig, past: number, clock: number)
	local frame = show.Frame + UP * (Tune.CLIMB_SPEED * past + 0.5 * Tune.CLIMB_ACCEL * past * past)
	if past < Tune.CLIMB then
		Rig.Place(rig, frame)
		return
	end

	local exit = show.Exit
	if not exit then
		local middle, radius = Rig.BallOf(rig)
		exit = skyExit.NewAround(middle, radius, clock)
		show.Exit = exit
	end
	local placed = skyExit.Step(exit :: skyExit.TExit, frame, clock)
	if placed then
		Rig.Place(rig, placed)
	else
		show.IsGone = true
		rig.Model.Parent = nil
	end
end

-- Its Heart stood for `clock`: at its place, but up in the sky until its Arrive has posed it (its rest pose is at its
-- stall), and climbing once its Leave has run out.
local function place(show: TShow, clock: number, dt: number)
	if show.IsGone then return end
	local rig = show.Rig
	local cave = show.Cave
	if cave and rig then
		if not show.IsPosed then show.IsPosed = Rig.IsPosed(rig) end
		local into = clock - show.ClipAt
		local height, isGone = Cave.HeightAt(cave, show.Clip, into, show.IsPosed)
		Cave.Step(cave, show.Clip, into, height, clock, dt)
		if isGone then
			show.IsGone = true
			rig.Model.Parent = nil
		else
			Rig.Place(rig, show.Frame + UP * height)
		end
		return
	end
	local past = if show.Clip == "Leave" then clock - show.ClipAt - (CLIPS.Leave.Seconds - Tune.LEAVE_HELD) else 0
	if not rig then
		show.IsGone = past > 0
		return
	end
	if past > 0 then
		climb(show, rig, past, clock)
		return
	end

	if not show.IsPosed then show.IsPosed = Rig.IsPosed(rig) end
	local isWaiting = show.Clip == "Arrive" and not show.IsPosed
	Rig.Place(rig, if isWaiting then show.Frame + UP * Tune.SKY else show.Frame)
end

-- Whether it is up off its stall for good: from its launch on.
function Robot.IsAway(show: TShow, clock: number): boolean
	if show.Clip == Cave.CLIPS.Leave then return clock - show.ClipAt >= Clips.RobotCave.CaveLeave.Events.Launch end
	return show.Clip == "Leave" and clock - show.ClipAt >= CLIPS.Leave.Events.Launch
end

-- One frame at `clock` (`dt` on): its clip's time, events and moods, the next act once one runs out, a fidget when
-- it has idled long enough (`fidget` picks it: nil for none now).
function Robot.Step(show: TShow, clock: number, dt: number, fidget: (() -> TAct?)?)
	local clip, family = clipOf(show.Clip)
	local act = show.Act
	if clip then
		local into = clock - show.ClipAt
		local cave = show.Cave
		Rig.Passed(clip, show.ClipLast, into, function(event: string)
			if cave then Cave.OnEvent(cave, event) end
			if act and act.OnEvent then act.OnEvent(event) end
		end, show.OnFace)
		local body = if show.Rig then show.Rig.Parts.Root else nil
		if body then Cues.Passed(show.Cues, family, show.Clip, show.ClipLast, into, body) end
		show.ClipLast = into
		-- Leaving is its last act: it never idles back at its stall while the rest of it packs up.
		if not clip.IsLooped and into >= clip.Seconds and not (act and act.IsLeave) then
			show.Act = nil
			if act and act.OnEnd then act.OnEnd() end
			-- An OnEnd may have started the next act itself.
			if show.Act == nil then
				local waiting = table.remove(show.Queue, 1)
				if waiting then
					begin(show, waiting, clock)
				else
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
	place(show, clock, dt)

	-- Its hum while it hovers: from the stop at the end of its fall to its launch.
	local into = clock - show.ClipAt
	local isComing = (show.Clip == "Arrive" and into < CLIPS.Arrive.Events.Stop)
		or (show.Clip == Cave.CLIPS.Arrive and into < Clips.RobotCave.CaveArrive.Events.Stop)
	local isHovering = not isComing and not Robot.IsAway(show, clock)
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
