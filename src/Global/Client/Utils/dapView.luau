-- The whole view as a dap changes it (dapFx): the light held back before a lucky one, its two drawn frames and the white
-- that falls away after them. One effect in Lighting, one writer: what is asked for holds for the frame it is asked in.
-- For whoever flashes hurt: never more than those two frames and that white, and never again within GAP seconds.
local Lighting = game:GetService("Lighting")

local dapView = {}

local WHITE = Color3.new(1, 1, 1)
local Tune = table.freeze({
	GAP = 1.5,
	-- Contrast, Saturation and Brightness of a drawn frame: ink on paper, then paper on ink.
	PAPER = table.freeze({ 4, -1, 0.62 }),
	INK = table.freeze({ -4, -1, 0.1 }),
	-- A white this faint is over.
	LEAST = 0.01,
})

local effect: ColorCorrectionEffect? = nil
local inkedAt = -math.huge
local dim, deep = 0, 0
local drawn: { number }? = nil
local white, fall = 0, 1
local tint = WHITE

-- Whether this view may be shown a pair of drawn frames now; asked once a dap, and held to have been.
function dapView.Take(): boolean
	local now = os.clock()
	if now - inkedAt < Tune.GAP then return false end
	inkedAt = now
	return true
end

-- The light down by `share` (0 to 1) of `depth`, this frame.
function dapView.Dim(share: number, depth: number)
	dim, deep = math.max(dim, share), math.max(deep, depth)
end

-- This frame is drawn: black on white, or `isInverted` white on black.
function dapView.Draw(isInverted: boolean)
	drawn = if isInverted then Tune.INK else Tune.PAPER
end

-- The view white by `amount`, falling away by `rate` a second, tinted toward `color` as it goes.
function dapView.Flash(amount: number, rate: number, color: Color3)
	if amount < white then return end
	white, fall, tint = amount, rate, color
end

local function effectOf(): ColorCorrectionEffect
	local found = effect
	if found and found.Parent then return found end
	local made = Instance.new("ColorCorrectionEffect")
	made.Name, made.Enabled, made.Parent = "DapView", false, Lighting
	effect = made
	return made
end

-- Once a frame, after everything has asked. `isHeld`: the match stands (a pause), and the view is given back meanwhile.
function dapView.Step(dt: number, isHeld: boolean)
	local frame, share, depth = drawn, dim, deep
	drawn, dim, deep = nil, 0, 0
	if isHeld then
		frame, share = nil, 0
	elseif not frame then
		white = if white > Tune.LEAST then white * math.exp(-fall * dt) else 0
	end
	local isOn = frame ~= nil or share > 0 or (white > 0 and not isHeld)
	if not isOn then
		if effect and effect.Enabled then effect.Enabled = false end
		return
	end

	local view = effectOf()
	if frame then
		view.Contrast, view.Saturation, view.Brightness = frame[1], frame[2], frame[3]
		view.TintColor = WHITE
	else
		view.Contrast = 0
		view.Saturation = -0.55 * share * depth
		view.Brightness = white - 0.3 * share * depth
		view.TintColor = WHITE:Lerp(tint, math.min(white * 1.4, 1))
	end
	view.Enabled = true
end

return dapView
