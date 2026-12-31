--!nonstrict
-- GOOBER through a lesson on a screen of the lobby: his head, moved between a few places (big over the screen, a seat under it,
-- the ?), and the bubble he talks in, up only while he has something to say.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local GooberFace = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GooberFace)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Speaker = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Radio.Goober)
local speak = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Radio.speak)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local TypedLine = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TypedLine)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Progress = Motion.Progress
local CENTRE = Vector2.new(0.5, 0.5)
local CYAN = Speaker.COLOR

local Tune = table.freeze({
	-- Letters a second.
	PACE = 42,
	-- Wider than any line: each stays on one row, and is drawn smaller where a long language outgrows the bubble.
	WRAP = 1e4,
	PAD = 40,
	ROW_SHARE = 1.14,
	SIZE = 42,
	LEAST = 22,
	-- The bubble coming and going, and how long before its first letter.
	BUBBLE_IN = 0.28,
	BUBBLE_OUT = 0.18,
	FIRST_LETTER = 0.2,
	-- A line fallen out is let go after this.
	FALLEN = 1,
	FALL = 0.22,
	FALL_FROM = 760,
	-- The bow of a move.
	LIFT = 90,
})

-- His head's middle and size, and his bubble's.
-- `IsUnder`: the bubble stands under him, not at his side.
export type TPlace = { At: Vector2, Size: Vector2, Bubble: Vector2, Room: Vector2, IsUnder: boolean? }

export type TSaying = {
	-- Marked by its owner (Translate.Mark); a `<font color>` word is lit.
	Text: string,
	Mood: GooberFace.TMood,
	Sign: string?,
	Size: number?,
	-- How far off the bubble's middle its row is, and whether it joins the line already up instead of taking its place.
	Y: number?,
	IsAdded: boolean?,
}

export type TGoober = {
	Root: Frame,
	Head: Frame,
	Say: (saying: TSaying) -> (),
	Hush: () -> (),
	Feel: (mood: GooberFace.TMood, sign: string?) -> (),
	MoveTo: (place: TPlace, seconds: number) -> (),
	-- Out of sight: he is where he was going.
	Leave: () -> (),
	Step: (t: number) -> (),
}

type TLineUp = { Line: TypedLine.TLine, At: number, Size: number, Room: number, Shown: number, FellAt: number? }

local Goober = {}

-- On the clock `Since`, falling into `Place` at `FallAt`, his screen on at `PowerAt`. `Swell` is how much bigger than
-- himself he is, `Turn` how far he is turned (degrees): nil for never.
function Goober.New(spec: {
	Since: () -> number,
	Place: TPlace,
	FallAt: number,
	PowerAt: number,
	Swell: (() -> number)?,
	Turn: (() -> number)?,
}): TGoober
	local since = spec.Since
	local move = source({ From = spec.Place, To = spec.Place, At = -math.huge, Seconds = 1 })
	local bubbleAt, hushedAt = source(math.huge), source(math.huge)
	local isGone = source(false)

	local moved = derive(function(): number
		local now = move()
		return Motion.Decelerate(Progress(since(), now.At, now.Seconds))
	end)
	local function between(field: "At" | "Size" | "Bubble" | "Room"): Vector2
		local now = move()
		return now.From[field]:Lerp(now.To[field], moved())
	end
	local bubble = derive(function(): number
		local t = since()
		local out = Motion.Accelerate(Progress(t, hushedAt(), Tune.BUBBLE_OUT))
		return Motion.OutBack(Progress(t, bubbleAt(), Tune.BUBBLE_IN)) * (1 - out)
	end)

	local head = create("Frame")({ Name = "Face", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local face = GooberFace.New(head, { IsPortrait = true, Clock = since })
	face.SetSignBeside(false)

	local rows =
		create("Frame")({ Name = "Rows", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5 })
	local lines: { TLineUp } = {}

	-- As big as its size, or as fits its room. Letters new to the font are measured a moment after they are set, so it is
	-- asked again until the first is up.
	local function fit(said: TLineUp)
		local function lay(size: number)
			said.Line.Layout({ Width = Tune.WRAP, TextSize = size, LineHeight = math.round(size * Tune.ROW_SHARE) })
		end
		lay(said.Size)
		local width = said.Line.Width()
		if width <= said.Room then return end
		lay(math.max(math.floor(said.Size * said.Room / width), Tune.LEAST))
	end

	local function dropLines(t: number)
		for _, said in lines do
			if said.FellAt then continue end
			said.FellAt = t
			said.Line.FallOut()
		end
	end

	local goober = {}

	function goober.Feel(mood: GooberFace.TMood, sign: string?)
		face.SetMood(mood)
		if sign then face.Sign(sign, 1.1) end
	end

	function goober.Say(saying: TSaying)
		local t = since()
		if not saying.IsAdded then dropLines(t) end
		local isUp = bubbleAt() < math.huge and hushedAt() == math.huge
		if not isUp then
			bubbleAt(t)
			hushedAt(math.huge)
		end

		local line = TypedLine.new(Theme.Font.Display, 5)
		line.Set(Translate.T(saying.Text), CYAN)
		line.Root.AnchorPoint = CENTRE
		line.Root.Position = UDim2.new(0.5, 0, 0.5, saying.Y or 0)
		line.Root.Parent = rows
		local said: TLineUp = {
			Line = line,
			At = t + Tune.FIRST_LETTER,
			Size = saying.Size or Tune.SIZE,
			Room = move().To.Room.X - 2 * Tune.PAD,
			Shown = 0,
		}
		fit(said)
		table.insert(lines, said)
		goober.Feel(saying.Mood, saying.Sign)
		face.Say(Translate.T(saying.Text))
		speak.Say("Goober", saying.Text)
	end

	function goober.Hush()
		if hushedAt() < math.huge or bubbleAt() == math.huge then return end
		local t = since()
		dropLines(t)
		hushedAt(t + Tune.BUBBLE_OUT)
	end

	function goober.MoveTo(to: TPlace, seconds: number)
		move({ From = move().To, To = to, At = since(), Seconds = seconds })
	end

	function goober.Leave()
		isGone(true)
	end

	local isOn = false
	local last = since()
	function goober.Step(t: number)
		local dt = math.max(t - last, 0)
		last = t
		if not isOn and t >= spec.PowerAt then
			isOn = true
			face.PowerOn()
		end
		for index = #lines, 1, -1 do
			local said = lines[index]
			local line = said.Line
			if said.FellAt then
				if t >= said.FellAt + Tune.FALLEN then
					table.remove(lines, index)
					line.Root:Destroy()
					continue
				end
			elseif t < said.At then
				fit(said)
			else
				local count = math.min(math.floor((t - said.At) * Tune.PACE), line.Count())
				if count > said.Shown then
					line.Reveal(count)
					said.Shown = count
				end
			end
			line.Step(dt)
		end
		if isOn and not isGone() then face.Step(t) end
	end

	goober.Head = head
	goober.Root = create("Frame")({
		Name = "Goober",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 60,
		create("Frame")({
			Name = "Says",
			AnchorPoint = CENTRE,
			Position = function()
				local at = between("Bubble")
				return UDim2.fromOffset(math.round(at.X), math.round(at.Y))
			end,
			Size = function()
				local size = between("Room")
				return UDim2.fromOffset(math.round(size.X), math.round(size.Y))
			end,
			BackgroundTransparency = 1,
			Visible = function()
				return bubble() > 0
			end,
			create("UIScale")({
				Scale = function()
					return math.max(0.01, bubble())
				end,
			}),
			Components.Pointer({ Accent = CYAN, Degrees = 180, Light = 0.2, Size = 30 }, {
				AnchorPoint = CENTRE,
				Position = UDim2.new(0, 7, 0.5, 0),
				Visible = function()
					return not move().To.IsUnder
				end,
				ZIndex = 1,
			}),
			Components.Pointer({ Accent = CYAN, Degrees = -90, Light = 0.2, Size = 30 }, {
				AnchorPoint = CENTRE,
				Position = UDim2.new(0.5, 0, 0, 7),
				Visible = function()
					return move().To.IsUnder == true
				end,
				ZIndex = 1,
			}),
			Components.Panel({ Stroke = CYAN, Glow = CYAN, GlowTransparency = 0.72, HasInsetLine = false }, {
				Name = "Bubble",
				Size = UDim2.fromScale(1, 1),
				ZIndex = 2,
				rows,
			}),
		}),
		create("Frame")({
			Name = "Head",
			AnchorPoint = CENTRE,
			Position = function()
				local at = between("At")
				local fall = 1 - Motion.Accelerate(Progress(since(), spec.FallAt, Tune.FALL))
				local lift = Tune.LIFT * math.sin(math.pi * moved())
				return UDim2.fromOffset(math.round(at.X), math.round(at.Y - lift - Tune.FALL_FROM * fall))
			end,
			-- In twos, so his middle stays on one pixel whatever his size.
			Size = function()
				local size = between("Size")
				return UDim2.fromOffset(2 * math.round(size.X / 2), 2 * math.round(size.Y / 2))
			end,
			Rotation = spec.Turn,
			BackgroundTransparency = 1,
			Visible = function()
				return not isGone() and since() >= spec.FallAt
			end,
			ZIndex = 3,
			create("UIScale")({
				Scale = function()
					local dip = Motion.Bump(Progress(since(), spec.FallAt + Tune.FALL, 0.2))
					return 1 - 0.09 * dip + (if spec.Swell then spec.Swell() else 0)
				end,
			}),
			head,
		}),
	})
	return goober :: any
end

return Goober
