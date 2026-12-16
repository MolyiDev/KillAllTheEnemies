--!nonstrict
-- A thing on a stage taken in the hand, or the pad's right stick: the weapons screen's gun, the classes screen's
-- avatar. A drag turns it round its up and tips it toward or away (held in by a rubber band), a quick one throws it
-- spinning, and a press that barely moved flicks it a whole turn away from the side it poked. Let go, it comes home: a
-- throw coasts on and lands on the whole turn nearest where it would have stopped, a still release holds a beat and
-- eases back. A stage that keeps the turn (the locker's avatar, turned to see its back) leaves it where the hand let
-- go, a throw coasting to a stop, until it is sent home (Home). Angles are the thing's own, in degrees: a positive
-- turn takes its near side to the right, a positive tip brings its top toward the viewer.
--
-- Stepped by the stage's clock, which runs only while the screen is drawn; its drag listens to the whole screen only
-- while it holds.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local vide = require(ReplicatedStorage.Packages.vide)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)

local create = vide.create
local source = vide.source
local spring = vide.spring

-- Degrees a design px of drag turns and tips it; the tip's soft limit; the fastest throw (deg a second); how much of
-- the pointer's speed each move keeps, and how long it may rest before letting go and still throw; how far a press
-- may move (design px) before it is a drag.
local Drag = table.freeze({
	TURN_PER_PX = 0.45,
	TIP_PER_PX = 0.3,
	TIP_LIMIT = 35,
	MAX_THROW = 1500,
	SMOOTHING = 0.6,
	STILL_SECONDS = 0.1,
	CLICK_PX = 6,
})

-- The pad's right stick holds it as a drag does: at full tilt it turns and tips it this fast (deg a second), and let go
-- it is thrown home as a drag let go is.
local Stick = table.freeze({
	TURN = 270,
	TIP = 120,
})

-- The way home. A throw lands on the whole turn nearest where it would coast to in CARRY seconds, in a time that
-- leaves at the throw's own speed and lands still (a cubic ease out), held between the two limits. One too slow to
-- reach the next turn swings on a little and comes back, and a still release waits WAIT first: both take BACK seconds
-- and a share more for each degree it is off, at most BACK_MAX. A flick is one turn in FLICK seconds.
local Glide = table.freeze({
	CARRY = 0.45,
	MIN_SECONDS = 0.45,
	MAX_SECONDS = 1.6,
	WAIT = 0.45,
	BACK = 0.55,
	BACK_PER_DEG = 1 / 500,
	BACK_MAX = 1,
	FLICK = 0.9,
})

-- The feel under the hand: the most it leans (deg) with its spin and the spin that gets three quarters of that, how
-- quickly the lean follows; how much it grows under the hand and in it, and on a flick; how quickly the idle sway stops
-- as the hand takes it, so it does not drift under the hand, and starts again once it is home.
local Feel = table.freeze({
	LEAN = 5,
	LEAN_SPEED = 600,
	LEAN_SECONDS = 0.08,
	HOVER = 0.025,
	HELD = 0.05,
	LIFT_PERIOD = 0.17,
	LIFT_DAMPING = 0.82,
	FLICK_POP = 0.06,
	POP_PERIOD = 0.26,
	POP_DAMPING = 0.58,
	SWAY_STOP = 0.08,
	SWAY_START = 0.4,
})

-- One angle's way home: a cubic from `From`, leaving at `Slope` (degrees over the whole glide), to `To`, arriving still.
type TCurve = { From: number, Slope: number, To: number }

-- The glide home: when it starts (UiClock time), how long it takes, and its two curves.
type TGlide = { At: number, Seconds: number, Turn: TCurve, Tip: TCurve }

export type TTurntable = {
	-- Its turn and tip from the hand, in degrees, and its lean in the picture's plane.
	Turn: () -> number,
	Tip: () -> number,
	Lean: () -> number,
	-- How much bigger the hand makes it: under it, in it, and a flick's pop.
	Grown: () -> number,
	-- Seconds of the stage's clock that ran while it was left alone, eased in and out: what the idle sway reads, so
	-- the sway stops under the hand and starts again from where it stood.
	IdleClock: () -> number,
	-- The button that takes the hand over it.
	Grab: TextButton,
	-- A flick from outside: a whole turn and home.
	Flick: () -> (),
	-- Glides it home from wherever it stands: the shortest way round to face the way it always does.
	Home: () -> (),
}

-- `Clock` is the stage's (UiClock time, ticking while it is drawn), `Scale` the screen's UIScale (pointer px to design
-- px), `IsActive` whether the screen is open and `Reset` changes when another thing comes on: each lets go and puts it
-- home at once. `CanTip` false keeps it upright (a body); `OnClick` runs on a click as well as its flick. While
-- `KeepsTurn` says so, let go it stays turned and a click does not flick it; once it says otherwise it glides home.
export type TSpec = {
	Clock: () -> number,
	Scale: () -> number,
	IsActive: () -> boolean,
	Reset: () -> any,
	CanTip: boolean?,
	OnClick: (() -> ())?,
	KeepsTurn: (() -> boolean)?,
}

local Turntable = {}

-- Where `curve` stands at s (0 to 1 through the glide), and its slope there.
local function along(curve: TCurve, s: number): (number, number)
	local s2, s3 = s * s, s * s * s
	local at = (2 * s3 - 3 * s2 + 1) * curve.From + (s3 - 2 * s2 + s) * curve.Slope + (-2 * s3 + 3 * s2) * curve.To
	local slope = (6 * s2 - 6 * s) * curve.From + (3 * s2 - 4 * s + 1) * curve.Slope + (-6 * s2 + 6 * s) * curve.To
	return at, slope
end

-- `props` place the grab button over the thing.
function Turntable.Build(spec: TSpec, props: { [any]: any }): TTurntable
	local clock, scale, isActive, reset = spec.Clock, spec.Scale, spec.IsActive, spec.Reset
	local tipPerPx = if spec.CanTip == false then 0 else Drag.TIP_PER_PX
	local stickTip = if spec.CanTip == false then 0 else Stick.TIP
	local onClick = spec.OnClick
	local keepsTurn = spec.KeepsTurn
	local turn = source(0)
	local tip = source(0)
	local lean = source(0)
	local idleClock = source(0)
	local isHovered = source(false)
	local isHeld = source(false)
	local lift = spring(function(): number
		return (if isHovered() then Feel.HOVER else 0) + (if isHeld() then Feel.HELD else 0)
	end, Feel.LIFT_PERIOD, Feel.LIFT_DAMPING)
	local pop, strikePop = Hand.Kick(Feel.POP_PERIOD, Feel.POP_DAMPING)

	-- Where it stands and how fast it turns (deg a second); the tip before its rubber band.
	local turnDeg, tipDeg, rawTip = 0, 0, 0
	local turnSpeed, tipSpeed = 0, 0
	local leanDeg = 0
	local glide: TGlide? = nil
	-- The idle clock's rate (0 under the hand, 1 left alone) and the stage clock's last tick.
	local idleRate, idleAt, lastAt = 1, 0, clock()
	-- The drag: the pointer's last place (design px) and when it moved, how far it moved in all, where it was taken
	-- (px right of its middle), and its listeners.
	local dragFrom: Vector2? = nil
	local dragAt = 0
	local dragMoved = 0
	local grabX = 0
	local connections: { RBXScriptConnection } = {}
	-- The right stick holding it.
	local isSticking = false

	-- One batch, so the picture's camera, which reads them all, moves once.
	local function publish()
		vide.batch(function()
			idleClock(idleAt)
			turn(turnDeg)
			tip(tipDeg)
			lean(leanDeg)
		end)
	end

	-- At rest on `toDeg`, wound back within half a turn of 0 (a whole turn is the same pose), so the way home is the
	-- shortest. The lean is left to settle on its own.
	local function land(toDeg: number)
		turnDeg = toDeg - 360 * math.round(toDeg / 360)
		tipDeg, rawTip, turnSpeed, tipSpeed = 0, 0, 0, 0
		glide = nil
	end

	local function home()
		land(0)
		leanDeg = 0
		publish()
	end

	local function isKept(): boolean
		return keepsTurn ~= nil and keepsTurn()
	end

	-- Glides it from where it stands to `target` at its own speed, after `waitSeconds`, the tip home. Home, the target is
	-- a whole turn, so the thing faces the way it always does (land winds it back to 0 there).
	local function sendHome(target: number, seconds: number, waitSeconds: number)
		local tipSlope = math.clamp(tipSpeed * seconds, -Drag.TIP_LIMIT, Drag.TIP_LIMIT)
		glide = {
			At = UiClock.Now() + waitSeconds,
			Seconds = seconds,
			Turn = { From = turnDeg, Slope = turnSpeed * seconds, To = target },
			Tip = { From = tipDeg, Slope = tipSlope, To = 0 },
		}
	end

	-- How long the way back takes from `offDeg` away, at no speed of its own to speak of.
	local function back(offDeg: number): number
		return math.min(Glide.BACK + offDeg * Glide.BACK_PER_DEG, Glide.BACK_MAX)
	end

	-- Kept, a throw coasts to a stop where it would have stopped, leaving at its own speed; anything else stops it where
	-- it stands (its speed zeroed, or the lean, which follows it, would hold).
	local function coast(isThrow: boolean)
		if not isThrow or turnSpeed == 0 then
			turnSpeed, tipSpeed = 0, 0
			if tipDeg ~= 0 then sendHome(turnDeg, back(math.abs(tipDeg)), 0) end
			return
		end
		sendHome(turnDeg + turnSpeed * Glide.CARRY, 3 * Glide.CARRY, 0)
	end

	local function throw()
		local isStill = UiClock.Now() - dragAt > Drag.STILL_SECONDS
		if isKept() then
			coast(not isStill)
			return
		end
		if isStill then
			turnSpeed, tipSpeed = 0, 0
			local target = 360 * math.round(turnDeg / 360)
			local off = math.max(math.abs(target - turnDeg), math.abs(tipDeg))
			sendHome(target, back(off), Glide.WAIT)
			return
		end

		local target = 360 * math.round((turnDeg + turnSpeed * Glide.CARRY) / 360)
		local ahead = target - turnDeg
		-- A cubic ease out leaves at three times its average speed: the time that makes it leave at the throw's.
		local seconds = if ahead * turnSpeed > 0
			then math.clamp(3 * ahead / turnSpeed, Glide.MIN_SECONDS, Glide.MAX_SECONDS)
			else back(math.max(math.abs(ahead), math.abs(tipDeg)))
		sendHome(target, seconds, 0)
	end

	local function goHome()
		if dragFrom or isSticking then return end
		local target = 360 * math.round(turnDeg / 360)
		local off = math.max(math.abs(target - turnDeg), math.abs(tipDeg))
		if off == 0 then return end
		sendHome(target, back(off), 0)
	end

	local function flick()
		local side = if grabX >= 0 then 1 else -1
		local target = 360 * math.round(turnDeg / 360) + 360 * side
		turnSpeed = 3 * (target - turnDeg) / Glide.FLICK
		tipSpeed = 0
		sendHome(target, Glide.FLICK, 0)
		strikePop(Feel.FLICK_POP)
	end

	local function release()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		dragFrom = nil
		isHeld(false)
	end

	local function letGo()
		local wasClick = dragMoved < Drag.CLICK_PX
		release()
		if wasClick then
			-- Kept, the turn is the player's: a click cheers where it stands.
			if isKept() then
				coast(false)
			else
				flick()
			end
			if onClick then onClick() end
		else
			throw()
		end
	end

	-- Moves only the locals: a mouse can report several moves a frame, and the step publishes once.
	local function drag(moved: InputObject, input: InputObject)
		local isMove = moved.UserInputType == Enum.UserInputType.MouseMovement
			or (moved.UserInputType == Enum.UserInputType.Touch and moved == input)
		if not isMove or not dragFrom then return end

		local at = Vector2.new(moved.Position.X, moved.Position.Y) / scale()
		local delta = at - dragFrom
		local now = UiClock.Now()
		local dt = math.max(now - dragAt, 1 / 240)
		dragFrom = at
		dragAt = now
		dragMoved += delta.Magnitude

		local turnBy = delta.X * Drag.TURN_PER_PX
		turnDeg += turnBy
		rawTip += delta.Y * tipPerPx
		local tipWas = tipDeg
		tipDeg = Drag.TIP_LIMIT * math.tanh(rawTip / Drag.TIP_LIMIT)
		-- Smoothed, so a throw is the pointer's last few moves and not its last frame.
		local keep = Drag.SMOOTHING
		turnSpeed = keep * turnSpeed + (1 - keep) * math.clamp(turnBy / dt, -Drag.MAX_THROW, Drag.MAX_THROW)
		tipSpeed = keep * tipSpeed + (1 - keep) * (tipDeg - tipWas) / dt
	end

	local function grab(input: InputObject, fromMiddleX: number)
		local isPointer = input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		if not isPointer or dragFrom or not isActive() then return end
		-- Not a finger sliding in from another control, which fires InputBegan too.
		if input.UserInputState ~= Enum.UserInputState.Begin then return end

		-- Caught where it is, mid-glide or not: the hand takes it from there.
		glide = nil
		turnSpeed, tipSpeed = 0, 0
		-- The rubber band undone (atanh, which Luau's math lacks), so the drag carries on from where the tip stands.
		local share = math.clamp(tipDeg / Drag.TIP_LIMIT, -0.999, 0.999)
		rawTip = Drag.TIP_LIMIT * 0.5 * math.log((1 + share) / (1 - share))
		dragFrom = Vector2.new(input.Position.X, input.Position.Y) / scale()
		dragAt = UiClock.Now()
		dragMoved = 0
		grabX = fromMiddleX
		isHeld(true)

		-- The whole screen, not the button: a drag may leave it.
		connections[1] = UserInputService.InputChanged:Connect(function(moved: InputObject)
			drag(moved, input)
		end)
		connections[2] = UserInputService.InputEnded:Connect(function(ended: InputObject)
			if ended.UserInputType == input.UserInputType then letGo() end
		end)
	end

	-- The right stick, read each step: held, it turns and tips it from where it stands; let go, it is thrown home.
	local function stepStick(now: number, dt: number)
		local tilt = if dragFrom or not isActive() then Vector2.zero else Pad.RightStick()
		if tilt == Vector2.zero then
			if not isSticking then return end
			isSticking = false
			-- Kept, it stops where the stick let go: the stick springs back through small tilts, no throw meant.
			if isKept() then
				coast(false)
			else
				throw()
			end
			return
		end
		if not isSticking then
			isSticking = true
			glide = nil
			local share = math.clamp(tipDeg / Drag.TIP_LIMIT, -0.999, 0.999)
			rawTip = Drag.TIP_LIMIT * 0.5 * math.log((1 + share) / (1 - share))
		end
		dragAt = now
		turnSpeed = tilt.X * Stick.TURN
		turnDeg += turnSpeed * dt
		local tipWas = tipDeg
		rawTip += tilt.Y * stickTip * dt
		tipDeg = Drag.TIP_LIMIT * math.tanh(rawTip / Drag.TIP_LIMIT)
		tipSpeed = if dt > 0 then (tipDeg - tipWas) / dt else 0
	end

	local function step(now: number)
		local dt = math.clamp(now - lastAt, 0, 0.1)
		lastAt = now
		stepStick(now, dt)
		local isEngaged = dragFrom ~= nil or glide ~= nil or isSticking
		local swaySeconds = if isEngaged then Feel.SWAY_STOP else Feel.SWAY_START
		idleRate += ((if isEngaged then 0 else 1) - idleRate) * (1 - math.exp(-dt / swaySeconds))
		idleAt += dt * idleRate

		local current = glide
		if dragFrom then
			-- A pointer that stopped is not spinning it.
			if now - dragAt > Drag.STILL_SECONDS then turnSpeed = 0 end
		elseif current then
			local s = (now - current.At) / current.Seconds
			if s >= 1 then
				land(current.Turn.To)
			elseif s > 0 then
				local slope
				turnDeg, slope = along(current.Turn, s)
				turnSpeed = slope / current.Seconds
				tipDeg = along(current.Tip, s)
			end
		elseif leanDeg == 0 and not isSticking then
			idleClock(idleAt)
			return
		end

		local leanTo = -Feel.LEAN * math.tanh(turnSpeed / Feel.LEAN_SPEED)
		leanDeg += (leanTo - leanDeg) * (1 - math.exp(-dt / Feel.LEAN_SECONDS))
		if not isEngaged and math.abs(leanDeg) < 0.01 then leanDeg = 0 end
		publish()
	end

	vide.effect(function()
		local now = clock()
		vide.untrack(function()
			step(now)
		end)
	end)

	vide.effect(function()
		reset()
		local active = isActive()
		vide.untrack(function()
			release()
			if not active then isHovered(false) end
			home()
		end)
	end)

	-- No longer kept (the locker's tab left for another), it goes home.
	if keepsTurn then
		vide.effect(function()
			local isKeeping = keepsTurn()
			vide.untrack(function()
				if not isKeeping then goHome() end
			end)
		end)
	end

	vide.cleanup(release)

	local button: TextButton
	button = create("TextButton")({
		Name = "Grab",
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		MouseEnter = function()
			isHovered(true)
		end,
		MouseLeave = function()
			isHovered(false)
		end,
		-- An InputObject is in AbsolutePosition's space already (UI.md, "A GUI mouse event is in RAW screen space").
		InputBegan = function(input: InputObject)
			grab(input, input.Position.X - (button.AbsolutePosition.X + button.AbsoluteSize.X / 2))
		end,
		props,
	}) :: TextButton

	return {
		Turn = turn,
		Tip = tip,
		Lean = lean,
		Grown = function(): number
			return lift() + pop()
		end,
		IdleClock = idleClock,
		Grab = button,
		Flick = flick,
		Home = goHome,
	}
end

return Turntable
