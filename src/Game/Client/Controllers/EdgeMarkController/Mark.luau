-- One mark as drawn (EdgeMarkController writes its view, this reads it): the thing's picture on an accent card, a
-- pointer out of the card's edge toward it, the card's brackets breathing. It grows in
-- from nothing (born white, one ring, the brackets closing in from outside, the pointer sliding out from behind the
-- card, a light across it), and calls every few seconds with the one move that says what it is: a tap toward the
-- thing (with a ring while it is off screen). A hit jolts it, its last seconds tick red, going it shakes and blinks;
-- it ends bursting (taken), greying and sinking (lost) or folding away.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local Fade = Motion.Fade
local Lerp = Motion.Lerp

local Mark = {}

-- In px at 1080 (the view's Scale carries them to the screen).
Mark.Layout = table.freeze({
	CARD = 72,
	PICTURE = 56,
	-- The pointer: a square turned to point, its middle this far inside the card's edge, so it shows as a tip.
	POINTER = 24,
	POINTER_SINK = 3,
	-- On screen the card's middle stands this far over the thing's top, its pointer's tip just over it.
	LIFT = 56,
	-- The farthest anything of it reaches from the card's middle (the pointer's tip, tapping): the room it keeps from
	-- the screen's edges.
	REACH = 64,
	BRACKET_LEG = 16,
})

local Layout = Mark.Layout

Mark.Timing = table.freeze({
	-- Arriving: grows from nothing past its size and back, born white, one ring, the picture punched in, the brackets
	-- from BRACKETS_FROM openings (2 px each) closing in while they light, the pointer sliding out from behind it.
	IN = 0.38,
	FLASH = 0.2,
	RING = 0.5,
	RING_GROWTH = 26,
	PICTURE = 0.4,
	PICTURE_SCALE = 1.3,
	BRACKETS = 0.32,
	BRACKETS_FROM = 6,
	POINTER_DELAY = 0.14,
	POINTER = 0.22,
	POINTER_FROM = 16,
	SHEEN_DELAY = 0.24,
	SHEEN = 0.6,
	-- At rest the brackets breathe (between the two openings over BREATHE seconds), and it calls every CALL_EVERY: a
	-- tap of TAP px toward the thing, the pointer reaching TAP_POINTER more, the glow lifting, a light across it, and
	-- off screen a ring.
	BREATHE = 1.4,
	BREATHE_LOW = 0.5,
	BREATHE_HIGH = 1.3,
	CALL_FIRST = 1.3,
	CALL_EVERY = 2.4,
	CALL = 0.36,
	TAP = 8,
	TAP_POINTER = 3,
	CALL_GLOW = 0.4,
	CALL_RING = 0.45,
	CALL_RING_GROWTH = 18,
	CALL_RING_STRENGTH = 0.55,
	-- A hit: punched up, jolted aside, the picture punched, the face flashed in its colour.
	HIT = 0.24,
	HIT_SCALE = 0.12,
	HIT_PICTURE = 0.22,
	HIT_SHAKE = 4,
	HIT_FLASH = 0.5,
	-- Each of its last seconds: punched, a red ring, the face flashed red. Going: shaking, blinking
	-- white BLINK times a second.
	TICK = 0.32,
	TICK_SCALE = 0.16,
	TICK_FLASH = 0.45,
	GOING_SHAKE = 2.5,
	BLINK = 4,
	BLINK_FLASH = 0.35,
	-- Taken: swells and flashes white with a big ring, then shrinks into nothing.
	DONE_SWELL = 0.12,
	DONE_SCALE = 1.3,
	DONE_OUT = 0.28,
	DONE_RING = 0.5,
	DONE_RING_GROWTH = 44,
	-- Lost: greys over LOST_GREY, holds, then sinks LOST_SINK px and shrinks away.
	LOST_GREY = 0.25,
	LOST_HOLD = 0.55,
	LOST_OUT = 0.3,
	LOST_SINK = 18,
	-- Taken off: folds away.
	GONE_OUT = 0.2,
	BASE_GLOW = 0.55,
})

local Timing = Mark.Timing

local TICK_RED = Color3.fromRGB(255, 72, 72)
-- A lost thing's picture, darkened toward this.
local GREY_PICTURE = Color3.fromRGB(110, 110, 125)
local NEVER = -math.huge

-- A ring under way: its age, length, growth in px, colour and strength (0 to 1).
type TRing = { Age: number, Seconds: number, Growth: number, Color: Color3, Strength: number }
local NO_RING: TRing = table.freeze({ Age = -1, Seconds = 1, Growth = 0, Color = Color3.new(), Strength = 0 })

-- Seconds a mark takes to go once ended.
function Mark.LeaveSeconds(outcome: Types.TOutcome): number
	if outcome == "Done" then return Timing.DONE_SWELL + Timing.DONE_OUT end
	if outcome == "Lost" then return Timing.LOST_HOLD + Timing.LOST_OUT end
	return Timing.GONE_OUT
end

-- How long its entrance runs: the last of its gestures, the light across it.
local ARRIVAL_SECONDS = Timing.SHEEN_DELAY + Timing.SHEEN

-- Seconds into its current call at `now` (-1 between calls, before the first, while its last seconds tick and once
-- ended).
local function callAgeOf(view: Types.TView, now: number): number
	local age = now - view.AddedAt()
	if age < Timing.CALL_FIRST or view.EndedAt() > NEVER or view.Alarm() >= 0 then return -1 end
	local into = (age - Timing.CALL_FIRST) % Timing.CALL_EVERY
	return if into < Timing.SHEEN then into else -1
end

-- A tap: out at once, back gently (0 to 1 to 0 as `t` runs 0 to 1).
local function tapOf(t: number): number
	if t <= 0 or t >= 1 then return 0 end
	if t < 0.28 then return Motion.Out(t / 0.28) end
	local back = (t - 0.28) / 0.72
	return (1 - back) * (1 - back)
end

-- How far the card's edge is from its middle along `angle` (a square: farther toward a corner, whose rounding takes
-- a little back).
local function edgeAlong(angle: number): number
	local half = Layout.CARD / 2
	return half / math.max(math.abs(math.cos(angle)), math.abs(math.sin(angle)), 0.75)
end

function Mark.Build(view: Types.TView): Frame
	local now, accent = view.Now, view.Accent
	-- Every clock it draws by is held once its gesture is over, so a mark at rest reworks only its breath and calls.
	local age = derive(function(): number
		return math.min(now() - view.AddedAt(), ARRIVAL_SECONDS)
	end)
	-- Seconds since it ended (-1 while it runs), held once it has gone.
	local ended = derive(function(): number
		local endedAt = view.EndedAt()
		if endedAt == NEVER then return -1 end
		return math.min(now() - endedAt, Mark.LeaveSeconds(view.Outcome()))
	end)
	local hitAge = derive(function(): number
		return math.min(now() - view.HitAt(), Timing.HIT_FLASH)
	end)
	local tickAge = derive(function(): number
		return math.min(now() - view.TickAt(), Timing.TICK_FLASH)
	end)
	local callAge = derive(function(): number
		return callAgeOf(view, now())
	end)
	local isGoing = derive(function(): boolean
		return view.Alarm() == 0 and ended() < 0
	end)
	local grey = derive(function(): number
		if view.Outcome() ~= "Lost" or ended() < 0 then return 0 end
		return Motion.Out(Progress(ended(), 0, Timing.LOST_GREY))
	end)
	local accentNow = derive(function(): Color3
		return accent:Lerp(Palette.Grey, grey())
	end)
	local direction = derive(function(): Vector2
		local angle = view.Angle()
		return Vector2.new(math.cos(angle), math.sin(angle))
	end)

	local scale = function(): number
		local arriving = Motion.OutBack(Progress(age(), 0, Timing.IN))
		local punch = Timing.HIT_SCALE * Fade(hitAge(), 0, Timing.HIT) ^ 2
			+ Timing.TICK_SCALE * Fade(tickAge(), 0, Timing.TICK) ^ 2
		local leaving = 1
		local endedAge = ended()
		if endedAge >= 0 then
			local outcome = view.Outcome()
			if outcome == "Done" then
				local swell = Motion.Out(Progress(endedAge, 0, Timing.DONE_SWELL))
				local out = Motion.InBack(Progress(endedAge, Timing.DONE_SWELL, Timing.DONE_OUT))
				leaving = Lerp(1, Timing.DONE_SCALE, swell) * (1 - out)
			elseif outcome == "Lost" then
				leaving = 1 - Motion.InBack(Progress(endedAge, Timing.LOST_HOLD, Timing.LOST_OUT))
			else
				leaving = 1 - Motion.InBack(Progress(endedAge, 0, Timing.GONE_OUT))
			end
		end
		return math.max(view.Scale() * arriving * (1 + punch) * leaving * view.Presence(), 0)
	end

	-- Where its middle stands this frame: the view's point, tapped toward the thing, jolted by a hit, shaken while going,
	-- sunk once lost. The view's point is in screen px; the gestures are in px at 1080.
	local position = function(): UDim2
		local at = view.Position()
		local offset = Vector2.zero
		local call = callAge()
		if call >= 0 then
			offset += direction() * (Timing.TAP * tapOf(call / Timing.CALL))
		end
		local hit = hitAge()
		if hit < Timing.HIT then
			offset += Vector2.new(Timing.HIT_SHAKE * Motion.Shake(hit / Timing.HIT, view.HitAt()), 0)
		end
		if isGoing() then
			local t = now()
			offset += Vector2.new(math.sin(t * 57), math.cos(t * 43) * 0.6) * Timing.GOING_SHAKE
		end
		local endedAge = ended()
		if endedAge >= 0 and view.Outcome() == "Lost" then
			local sink = Motion.Accelerate(Progress(endedAge, Timing.LOST_HOLD, Timing.LOST_OUT))
			offset += Vector2.new(0, Timing.LOST_SINK * sink)
		end
		local moved = at + offset * view.Scale()

		return UDim2.fromOffset(math.round(moved.X), math.round(moved.Y))
	end

	-- The one ring: whichever moment threw the latest.
	local ring = derive(function(): TRing
		local endedAge = ended()
		if endedAge >= 0 then
			if view.Outcome() ~= "Done" or endedAge >= Timing.DONE_RING then return NO_RING end
			return {
				Age = endedAge,
				Seconds = Timing.DONE_RING,
				Growth = Timing.DONE_RING_GROWTH,
				Color = accent:Lerp(Palette.White, 0.35),
				Strength = 1,
			}
		end
		local tick = now() - view.TickAt()
		if tick >= 0 and tick < Timing.RING then
			return { Age = tick, Seconds = Timing.RING, Growth = Timing.RING_GROWTH, Color = TICK_RED, Strength = 1 }
		end
		local call = callAge()
		if call >= 0 and call < Timing.CALL_RING and view.IsPinned() then
			return {
				Age = call,
				Seconds = Timing.CALL_RING,
				Growth = Timing.CALL_RING_GROWTH,
				Color = accent,
				Strength = Timing.CALL_RING_STRENGTH,
			}
		end
		local arrival = age()
		if arrival < Timing.RING then
			return { Age = arrival, Seconds = Timing.RING, Growth = Timing.RING_GROWTH, Color = accent, Strength = 1 }
		end

		return NO_RING
	end)
	local ringGrown = function(): number
		local current = ring()
		return current.Growth * Motion.Out(Progress(current.Age, 0, current.Seconds))
	end

	local ringFrame = create("Frame")({
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		Visible = function()
			return ring() ~= NO_RING
		end,
		Size = function()
			local grown = math.round(ringGrown())
			return UDim2.new(1, grown * 2, 1, grown * 2)
		end,
		create("UICorner")({
			CornerRadius = function()
				return UDim.new(0, 8 + math.round(ringGrown() * 0.4))
			end,
		}),
		create("UIStroke")({
			Thickness = 2,
			Color = function()
				return ring().Color
			end,
			Transparency = function()
				local current = ring()
				return 1 - 0.9 * current.Strength * Fade(current.Age, 0, current.Seconds)
			end,
		}),
	})

	-- The pointer: a square turned so a corner points along the angle, its middle just inside the card's edge, slid
	-- out from behind the card as it arrives and reaching further on each call. It is lit toward its tip (the
	-- gradient runs corner to corner in the square's own space, so it turns with it), whitening at each tap.
	local pointerRotation = derive(function(): number
		return math.deg(view.Angle()) - 45
	end)
	local tapLight = derive(function(): number
		local call = callAge()
		return if call >= 0 then tapOf(call / Timing.CALL) else 0
	end)
	local pointer = create("Frame")({
		Name = "Pointer",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(Layout.POINTER, Layout.POINTER),
		BorderSizePixel = 0,
		BackgroundColor3 = Palette.White,
		ZIndex = 1,
		Rotation = pointerRotation,
		Position = function()
			local toward = direction()
			local slid = Motion.OutBack(Progress(age(), Timing.POINTER_DELAY, Timing.POINTER))
			local reach = edgeAlong(view.Angle())
				- Layout.POINTER_SINK
				- Timing.POINTER_FROM * (1 - slid)
				+ Timing.TAP_POINTER * tapLight()
			local half = Layout.CARD / 2
			return UDim2.fromOffset(math.round(half + toward.X * reach), math.round(half + toward.Y * reach))
		end,
		create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		create("UIGradient")({
			Rotation = 45,
			Color = function()
				local color = accentNow()
				local tip = color:Lerp(Palette.White, 0.55 + 0.4 * tapLight())
				return ColorSequence.new({
					ColorSequenceKeypoint.new(0, color:Lerp(Color3.new(), 0.4)),
					ColorSequenceKeypoint.new(0.55, color),
					ColorSequenceKeypoint.new(1, tip),
				})
			end,
		}),
		create("UIStroke")({
			Thickness = 1,
			Transparency = 0.2,
			Color = function()
				return accentNow():Lerp(Color3.new(), 0.6)
			end,
		}),
	})

	local flash = create("Frame")({
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BorderSizePixel = 0,
		ZIndex = 6,
		BackgroundColor3 = function()
			if age() < Timing.FLASH or ended() >= 0 or isGoing() then return Palette.White end
			if tickAge() < Timing.TICK_FLASH then return TICK_RED end
			return accent
		end,
		BackgroundTransparency = function()
			local landing = Fade(age(), 0, Timing.FLASH)
			local hit = 0.55 * Fade(hitAge(), 0, Timing.HIT_FLASH) ^ 2
			local tick = 0.5 * Fade(tickAge(), 0, Timing.TICK_FLASH) ^ 2
			local endedAge = ended()
			local over = if endedAge >= 0 and view.Outcome() == "Done"
				then Fade(endedAge, 0, Timing.DONE_SWELL + 0.1)
				else 0
			local isLit = isGoing() and math.floor(now() * Timing.BLINK * 2) % 2 == 0
			local blink = if isLit then Timing.BLINK_FLASH else 0
			return 1 - math.max(0.95 * landing * landing, hit, tick, over, blink)
		end,
		create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
	})

	local sheen = create("Frame")({
		Name = "SheenWindow",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 5,
		Components.Sheen(function()
			local arrival = age()
			if arrival < Timing.SHEEN_DELAY + Timing.SHEEN then
				return Progress(arrival, Timing.SHEEN_DELAY, Timing.SHEEN)
			end
			local call = callAge()
			return if call >= 0 then Progress(call, 0.04, Timing.SHEEN - 0.04) else 0
		end, 5),
	})

	local picture = Components.Picture(view.Picture, {
		Name = "Picture",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = Components.PictureBox(Layout.PICTURE),
		ZIndex = 4,
		ImageColor3 = function()
			return Palette.White:Lerp(GREY_PICTURE, grey())
		end,
		create("UIScale")({
			Scale = function()
				local landing = Lerp(Timing.PICTURE_SCALE, 1, Motion.OutBack(Progress(age(), 0.06, Timing.PICTURE)))
				return landing * (1 + Timing.HIT_PICTURE * Fade(hitAge(), 0, Timing.HIT) ^ 2)
			end,
		}),
	})

	local card = Components.Card({
		Accent = accentNow,
		Tint = 0.4,
		Brackets = function(): number
			local arriving = Motion.Out(Progress(age(), 0.04, Timing.BRACKETS))
			local breath = 0.5 + 0.5 * math.sin(now() / Timing.BREATHE * 2 * math.pi)
			local rest = Lerp(Timing.BREATHE_LOW, Timing.BREATHE_HIGH, breath)
			return Lerp(Timing.BRACKETS_FROM, rest, arriving)
		end,
		BracketLength = Layout.BRACKET_LEG,
		BracketTransparency = function(): number
			return Lerp(1, 0.35, Motion.Out(Progress(age(), 0.04, Timing.BRACKETS)))
		end,
		GlowTransparency = function(): number
			local call = callAge()
			local lift = if call >= 0 then Timing.CALL_GLOW * Motion.Bump(call / Timing.SHEEN) else 0
			return Timing.BASE_GLOW - lift - 0.3 * Fade(hitAge(), 0, Timing.HIT_FLASH)
		end,
	}, {
		Name = "Card",
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
		picture,
		sheen,
		flash,
	})

	return create("Frame")({
		Name = "Mark",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(Layout.CARD, Layout.CARD),
		BackgroundTransparency = 1,
		Position = position,
		Visible = function()
			return view.Presence() > 0.01
		end,
		create("UIScale")({ Scale = scale }),
		ringFrame,
		pointer,
		card,
	})
end

return Mark
