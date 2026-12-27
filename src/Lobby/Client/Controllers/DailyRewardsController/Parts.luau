--!nonstrict
-- What the daily rewards screen's pieces share: the clock every entrance reads, his colours, and his small tags.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

local Parts = {}

-- The screen's open and shut is every screen's (ScreenMotion); pieces inside it arrive staged by what the screen is
-- for.
Parts.Timing = table.freeze({
	SLIDE = ScreenMotion.Timing.IN,
	PIECE_FADE = ScreenMotion.Timing.FADE,
	-- Every gesture of an open is over by now; past it the clock's ticks redraw none of them.
	SETTLED = 1.8,
})

-- His colours that are not in the Palette: the gem's blue (and its word's).
Parts.GEM_BLUE = Color3.fromRGB(89, 191, 255)
-- His card edges are their accent a little darker; the glow is the accent itself.
Parts.EDGE_SHARE = 0.85

-- The GEMS word under a day's value, and CLAIM NOW's slab where it stands on today's card.
Parts.GEMS_TEXT = 20
Parts.CLAIM_SLAB = Vector2.new(164, 38)
Parts.CLAIM_TEXT = 20

function Parts.EdgeOf(accent: Color3): Color3
	local share = Parts.EDGE_SHARE
	return Color3.new(accent.R * share, accent.G * share, accent.B * share)
end

function Parts.Label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		ZIndex = 4,
		props,
	})
end

-- Seconds since the screen opened or shut, held once every gesture is over, so the clock ticking for a later gesture
-- works none of the open out again.
function Parts.Elapsed(state: Types.TDailyState): () -> number
	return derive(function(): number
		return math.min(state.Now() - state.ToggledAt(), Parts.Timing.SETTLED)
	end)
end

-- 0 to 1 as a piece's own gesture runs, `delay` after the open; 1 while the screen shuts.
function Parts.Since(state: Types.TDailyState, elapsed: () -> number, delay: number, seconds: number): () -> number
	return derive(function(): number
		if not state.IsOpen() then return 1 end
		return Progress(elapsed(), delay, seconds)
	end)
end

-- How far a piece still has to come, 1 to 0, decelerating in after `delay`; 0 while the screen shuts (it rides out
-- with the panel).
function Parts.Away(state: Types.TDailyState, elapsed: () -> number, delay: number): () -> number
	return derive(function(): number
		if not state.IsOpen() then return 0 end
		return 1 - Motion.Decelerate(Progress(elapsed(), delay, Parts.Timing.SLIDE))
	end)
end

-- How transparent a piece under the chrome's fade is: its fade in after `delay` (away at once, gentle onto the mark);
-- 0 while the screen shuts, since the chrome fades it out.
function Parts.Faded(state: Types.TDailyState, elapsed: () -> number, delay: number): () -> number
	return derive(function(): number
		if not state.IsOpen() then return 0 end
		return 1 - Motion.Out(Progress(elapsed(), delay, Parts.Timing.PIECE_FADE))
	end)
end

-- The same fade in for a piece outside the chrome, which fades out on its own with the screen's `shown` as it shuts.
function Parts.FadedOut(
	state: Types.TDailyState,
	elapsed: () -> number,
	shown: () -> number,
	delay: number
): () -> number
	return derive(function(): number
		if not state.IsOpen() then return 1 - shown() end
		return 1 - Motion.Out(Progress(elapsed(), delay, Parts.Timing.PIECE_FADE))
	end)
end

-- How much of the whole screen is there, 0 to 1: its fade, on the clock both ways.
function Parts.Shown(state: Types.TDailyState, elapsed: () -> number): () -> number
	return derive(function(): number
		return ScreenMotion.Shown(state.IsOpen(), elapsed())
	end)
end

-- The GEMS word in the gem's blue, `size` big (his small tag's unless given), centred on where `props` puts it.
function Parts.GemsWord(props: { [any]: any }, size: number?): Frame
	local words = table.clone(props)
	words.Name = "GemsWord"
	words.AnchorPoint = Vector2.new(0.5, 0.5)
	words.Size = size or Parts.GEMS_TEXT
	words.Color = words.Color or Parts.GEM_BLUE
	words.Text = words.Text or "GEMS"
	words.ZIndex = 5
	return Lettered.Words(words)
end

return Parts
