--!nonstrict
-- GOOBER on the WELCOME BACK screen: his head, about whose own middle every move of his is made (he falls in, swells as
-- each prize leaves him, hops, waves, and his screen goes out: to a line, a point, sparks), and the bubble he talks in,
-- its two lines typed as large as the widest of them fits.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local GooberFace = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GooberFace)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Goober = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Radio.Goober)
local speak = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Radio.speak)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local TypedLine = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TypedLine)
local Timing = require(script.Parent.Timing)
local burstPieces = require(script.Parent.Parent.Parent.Utils.burstPieces)

local create = vide.create
local Progress = Motion.Progress
local Open = Timing.Open
local Taken = Timing.Taken
local CENTRE = Vector2.new(0.5, 0.5)
local CYAN = Goober.COLOR

local Layout = table.freeze({
	-- 32 x 24 face pixels, 14 px each.
	HEAD = Vector2.new(448, 336),
	BUBBLE = Vector2.new(1050, 160),
	-- The room each side of the widest line, and the letters' size: as big as fits, within these.
	PAD = 46,
	MOST = 62,
	LEAST = 28,
	ROW_SHARE = 1.14,
	-- Wider than any line: each stays on one row.
	WRAP = 1e4,
})
-- Letters a second.
local PACE = 40

type TBeat = { At: number, Mood: string, Sign: string?, Text: string? }

-- Thanked, he says nothing more: his face does.
local THANKED: { TBeat } = table.freeze({
	{ At = 0.02, Mood = "Wow", Sign = "Star" },
	{ At = 0.66, Mood = "Wink" },
})

export type TGoober = {
	-- Over the page as it fades; the bubble, on it.
	Head: { any },
	Bubble: Frame,
	Step: (now: number) -> (),
}

local ComebackGoober = {}

-- What he says as he comes in (a lit word in the house's gold). With no streak to have kept (their first week), what is
-- next for them.
local function openingOf(hasStreak: boolean): { TBeat }
	return {
		{ At = 0.52, Mood = "Surprised", Sign = "Bang" },
		{ At = 0.95, Mood = "Glad" },
		{
			At = Open.SAY,
			Mood = "Determined",
			Sign = "Check",
			Text = if hasStreak
				then Translate.Mark('Commander! I kept your streak <font color="#FFC13B">safe</font>!')
				else Translate.Mark('Commander! Your next prize is <font color="#FFC13B">waiting</font>!'),
		},
		{
			At = Open.SAY_GIFT,
			Mood = "Wink",
			Text = Translate.Mark('And I <font color="#FFC13B">saved you a gift</font>!'),
		},
		{ At = Open.BUTTON + 0.1, Mood = "Glad" },
	}
end

-- `Prizes`: how many he spits out. `Face`: a story's own sheets.
function ComebackGoober.Build(spec: {
	Open: () -> number,
	Taken: () -> number,
	Now: () -> number,
	HasStreak: boolean,
	Prizes: number,
	At: Vector2,
	BubbleAt: Vector2,
	Face: GooberFace.TOptions?,
}): TGoober
	local open, taken = spec.Open, spec.Taken
	local at = spec.At
	local opening = openingOf(spec.HasStreak)

	-- ---------- What he says ----------

	local lines: { { Line: TypedLine.TLine, Beat: TBeat, Shown: number } } = {}
	local roots: { Frame } = {}
	for _, beat in opening do
		if not beat.Text then continue end
		local line = TypedLine.new(Theme.Font.Display, 5)
		line.Layout({ Width = Layout.WRAP, TextSize = Layout.MOST, LineHeight = Layout.MOST })
		line.Set(Translate.T(beat.Text), CYAN)
		line.Root.AnchorPoint = CENTRE
		table.insert(lines, { Line = line, Beat = beat, Shown = 0 })
		table.insert(roots, line.Root)
	end
	-- The letters' size now: letters new to the font are measured a moment after they are set, so it is worked out again
	-- until the first line starts.
	local size = 0
	local function fit()
		local widest = 0
		for _, said in lines do
			widest = math.max(widest, said.Line.Width() / (if size == 0 then Layout.MOST else size))
		end
		if widest <= 0 then return end
		local wanted = math.clamp(math.floor((Layout.BUBBLE.X - 2 * Layout.PAD) / widest), Layout.LEAST, Layout.MOST)
		if wanted == size then return end
		size = wanted
		local row = math.round(size * Layout.ROW_SHARE)
		for index, said in lines do
			said.Line.Layout({ Width = Layout.WRAP, TextSize = size, LineHeight = row })
			said.Line.Root.Position = UDim2.new(0.5, 0, 0.5, math.round((index - (#lines + 1) / 2) * row))
		end
	end
	fit()

	-- ---------- His face ----------

	local head = create("Frame")({
		Name = "Head",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 2,
	})
	local options: any = if spec.Face then table.clone(spec.Face) else {}
	options.IsPortrait = true
	options.Clock = spec.Now
	local face = GooberFace.New(head, options)

	local isOn = false
	local openingDone, thankedDone = 0, 0
	local function run(list: { TBeat }, done: number, since: number): number
		while done < #list and since >= list[done + 1].At do
			done += 1
			local beat = list[done]
			face.SetMood(beat.Mood :: any)
			-- Long past (a press that hurried it): the mood alone.
			if since - beat.At > 0.5 then continue end
			if beat.Sign then face.Sign(beat.Sign, 1) end
			if beat.Text then
				face.Say(Translate.T(beat.Text))
				speak.Say("Goober", beat.Text)
			end
		end
		return done
	end

	local last = spec.Now()
	local function step(now: number)
		local since = open()
		if not isOn and since >= Open.POWER then
			isOn = true
			face.PowerOn()
		end
		openingDone = run(opening, openingDone, since)
		thankedDone = run(THANKED, thankedDone, taken())
		if since < Open.SAY then fit() end
		local dt = math.max(now - last, 0)
		last = now
		for _, said in lines do
			local line = said.Line
			local count = math.min(math.floor((since - said.Beat.At) * PACE), line.Count())
			if count > said.Shown then
				line.Reveal(count)
				said.Shown = count
			end
			line.Step(dt)
		end
		if isOn then face.Step(now) end
	end

	-- ---------- His moves, each about his middle ----------

	local kicked = function(): number
		local most = 0
		for index = 1, spec.Prizes do
			most = math.max(most, Timing.Struck(open(), Timing.PrizeLands(index) - Open.FLIGHT, 0.2))
		end
		return most
	end
	local flat = function(): number
		return Motion.Accelerate(Progress(taken(), Taken.OFF, Taken.OFF_STEP))
	end
	local thin = function(): number
		return Motion.Accelerate(Progress(taken(), Taken.OFF + Taken.OFF_STEP, Taken.OFF_STEP))
	end

	return {
		Head = {
			create("Frame")({
				Name = "Goober",
				AnchorPoint = CENTRE,
				-- He falls in and hops: his middle moves then alone, never as he swells, turns or goes out. Pushed aside as
				-- he swelled, he read as growing from his far corner.
				Position = function()
					local fall = 1 - Motion.Accelerate(Progress(open(), Open.HEAD, Open.HEAD_FALL))
					local hop = 46 * Motion.Bump(Progress(taken(), Taken.HOP, Taken.HOP_SECONDS))
					return UDim2.fromOffset(at.X, at.Y - math.round(760 * fall + hop))
				end,
				-- In twos, so his middle stays on one pixel whatever his size.
				Size = function()
					local width = Layout.HEAD.X * (1 + 0.12 * flat()) * (1 - thin())
					return UDim2.fromOffset(
						2 * math.round(width / 2),
						math.max(8, 2 * math.round(Layout.HEAD.Y * (1 - flat()) / 2))
					)
				end,
				Rotation = function()
					local t = Progress(taken(), Taken.WAVE, Taken.WAVE_SECONDS)
					return 11 * math.sin(3 * math.pi * t) * math.min(1, 4 * t) * (1 - t * t)
				end,
				BackgroundTransparency = 1,
				Visible = function()
					return thin() < 1
				end,
				ZIndex = 6,
				create("UIScale")({
					Scale = function()
						local dip = Motion.Bump(Progress(open(), Open.HEAD + Open.HEAD_FALL, 0.18))
						local gather = Motion.Bump(Progress(taken(), Taken.OFF - Taken.GATHER, 0.16))
						return 1 - 0.07 * dip + 0.07 * kicked() + 0.05 * gather
					end,
				}),
				head,
				create("Frame")({
					Name = "Out",
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Color3.fromRGB(214, 248, 255),
					BorderSizePixel = 0,
					BackgroundTransparency = function()
						return 1 - math.min(1, 1.3 * flat())
					end,
					Visible = function()
						return flat() > 0
					end,
					ZIndex = 30,
				}),
			}),
			burstPieces.Burst({
				Since = taken,
				At = Taken.OFF + 2 * Taken.OFF_STEP,
				Center = at,
				Size = 260,
				Color = CYAN,
				Chips = 22,
				HasRing = false,
				Glow = 0.7,
				ZIndex = 7,
			}),
		},
		Bubble = create("Frame")({
			Name = "Says",
			AnchorPoint = CENTRE,
			Position = UDim2.fromOffset(spec.BubbleAt.X, spec.BubbleAt.Y),
			Size = UDim2.fromOffset(Layout.BUBBLE.X, Layout.BUBBLE.Y),
			BackgroundTransparency = 1,
			Visible = function()
				return open() > Open.BUBBLE
			end,
			ZIndex = 6,
			create("UIScale")({
				Scale = function()
					return math.max(0.01, Motion.Decelerate(Progress(open(), Open.BUBBLE, 0.2)))
				end,
			}),
			Components.Pointer({ Accent = CYAN, Degrees = 180, Light = 0.2, Size = 34 }, {
				AnchorPoint = CENTRE,
				Position = UDim2.new(0, 8, 0.5, 0),
				ZIndex = 1,
			}),
			Components.Panel({ Stroke = CYAN, Glow = CYAN, GlowTransparency = 0.75, HasInsetLine = false }, {
				Name = "Bubble",
				Size = UDim2.fromScale(1, 1),
				ZIndex = 2,
				roots,
			}),
		}),
		Step = step,
	}
end

return table.freeze(ComebackGoober)
