-- What a thing out in the world is (itemKinds: a relic, an upgrade, a one-use ability), marked over it while it hangs
-- out of a chest (relicShow) or lies on the floor (relicDrops), with the lettered mark the squad screen's cards wear (a
-- gem, chevrons, a bolt). Drawn on a BillboardGui on the thing's own body (so it rides it with no writes), the same size
-- on the screen however far, as the world's prices are. Its looks (kindMark.Variant, films in Assets/effects/kinds):
-- Word, the kind's word lettered in the world's letters led by its mark (WorldWords: the user's pick, 2026-12-19);
-- Badge, the mark on a dark chip ringed in the kind's colour, popping in; BadgeWord, the chip with the word under it;
-- Orbit, three small marks circling the thing. Stepped by its owner on its own clock (seconds since made).
--
-- Raised over its thing along the camera's up (StudsOffset), never the world's: raised in world space, a mark off the
-- middle of a camera looking down drifts sideways off its thing (20 to 50 px at 30 to 45 degrees), and pushed toward
-- the camera along its axis it drifts further (a 2.5 stud push: 35 to 100 px). Drawn on top instead, so the thing's
-- own shaft and sparks never cut its letters.
local StarterPlayer = game:GetService("StarterPlayer")
local itemKinds = require(script.Parent.itemKinds)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local WorldWords = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.WorldWords)

local kindMark = {}

export type TVariant = "Badge" | "Word" | "BadgeWord" | "Orbit"
kindMark.Variant = "Word" :: TVariant

local INK = Theme.Palette.Ink
local WHITE = Color3.new(1, 1, 1)
local TAU = 2 * math.pi

local Tune = table.freeze({
	-- The chip: CHIP px across, its mark MARK of it, its ring RING px; the word's letters WORD px in a line WORD_LINE
	-- times their size; the gui WIDE px across.
	CHIP = 64,
	MARK = 0.78,
	RING = 3,
	WORD = 30,
	WORD_LINE = 1.8,
	WIDE = 260,
	-- Popping in: from nothing over POP seconds, past its size by OVERSHOOT; a white flash fading over FLASH; a ring
	-- thrown out RING_GROW px over RING_SECONDS. Going: shrunk away over SHRINK.
	POP = 0.32,
	OVERSHOOT = 1.7,
	FLASH = 0.25,
	RING_GROW = 34,
	RING_SECONDS = 0.45,
	SHRINK = 0.16,
	-- Hanging: bobbing BOB px at BOB_HZ.
	BOB = 4,
	BOB_HZ = 0.9,
	-- Orbit: three marks of ORBIT px circling RADIUS studs out, TURNS a second, tipped TILT up and down.
	ORBIT = 34,
	RADIUS = 1.7,
	TURNS = 0.45,
	TILT = 0.45,
	-- Written in steps.
	SCALE_STEP = 0.02,
	ALPHA_STEP = 0.05,
	BOB_STEP = 1,
})

export type TMark = {
	Variant: string,
	Look: itemKinds.TLook,
	Gui: BillboardGui,
	-- The chip's pieces (Badge, BadgeWord): its scale, its flash and its ring.
	Scale: UIScale?,
	Flash: Frame?,
	Ring: UIStroke?,
	RingFrame: Frame?,
	Chip: Frame?,
	ChipY: number,
	Words: WorldWords.TWords?,
	-- Orbit's billboards.
	Orbiters: { BillboardGui },
	Up: number,
	-- When it was shown and hidden (its owner's clock; nil: not yet).
	ShownAt: number?,
	HiddenAt: number?,
	Written: { [string]: number },
}

local function stepped(value: number, step: number): number
	return math.round(value / step) * step
end

local function outBack(t: number, overshoot: number): number
	t = math.clamp(t, 0, 1) - 1
	return 1 + t * t * ((overshoot + 1) * t + overshoot)
end

-- Writes `value` to `key` of `mark` with `write` only when it changed.
local function put(mark: TMark, key: string, value: number, write: (number) -> ())
	if mark.Written[key] == value then return end
	mark.Written[key] = value
	write(value)
end

-- The kind's lettered mark (its own colours, ink and block), `share` of `parent` across (its picture that over
-- Icons.PICTURE_SHARE, for the clear air round it in its cell).
local function picture(look: itemKinds.TLook, share: number, parent: Instance): ImageLabel
	local cell = Icons.Pictures[look.Mark]
	local image = Instance.new("ImageLabel")
	image.Name = "Mark"
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position = UDim2.fromScale(0.5, 0.5)
	local cellShare = share / Icons.PICTURE_SHARE
	image.Size = UDim2.fromScale(cellShare, cellShare)
	image.BackgroundTransparency = 1
	if cell then
		image.Image = cell.Image
		image.ImageRectOffset = cell.Offset
		image.ImageRectSize = Icons.PICTURE_CELL_SIZE
	end
	image.ScaleType = Enum.ScaleType.Fit
	image.ZIndex = 3
	image.Parent = parent
	return image
end

-- A billboard on `host` raised `up` studs along the camera's up (see the header), on top of everything when
-- `isOnTop`.
local function billboard(name: string, size: Vector2, up: number, host: BasePart, isOnTop: boolean): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = name
	gui.Size = UDim2.fromOffset(size.X, size.Y)
	gui.StudsOffset = Vector3.new(0, up, 0)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = isOnTop
	gui.ClipsDescendants = false
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.Parent = host
	return gui
end

-- The chip: the mark on a dark rounded square ringed in the kind's colour, grown from its middle.
local function chip(mark: TMark, parent: Instance, at: UDim2)
	local look = mark.Look
	local frame = Instance.new("Frame")
	frame.Name = "Chip"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = at
	frame.Size = UDim2.fromOffset(Tune.CHIP, Tune.CHIP)
	frame.BackgroundColor3 = INK
	frame.BackgroundTransparency = 0
	frame.ZIndex = 2
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = look.Color
	stroke.Thickness = Tune.RING
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = frame
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(INK:Lerp(look.Color, 0.28), INK)
	gradient.Parent = frame
	picture(look, Tune.MARK, frame)
	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = WHITE
	flash.BackgroundTransparency = 1
	flash.ZIndex = 4
	local flashCorner = corner:Clone()
	flashCorner.Parent = flash
	flash.Parent = frame
	-- The ring thrown out as it pops, its own frame round the chip.
	local ringFrame = Instance.new("Frame")
	ringFrame.Name = "Ring"
	ringFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	ringFrame.Position = UDim2.fromScale(0.5, 0.5)
	ringFrame.Size = UDim2.fromScale(1, 1)
	ringFrame.BackgroundTransparency = 1
	ringFrame.ZIndex = 1
	local ringCorner = Instance.new("UICorner")
	ringCorner.CornerRadius = UDim.new(0, 16)
	ringCorner.Parent = ringFrame
	local ring = Instance.new("UIStroke")
	ring.Color = look.Color
	ring.Thickness = 3
	ring.Transparency = 1
	ring.Parent = ringFrame
	ringFrame.Parent = frame
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = frame
	frame.Parent = parent
	mark.Chip, mark.Scale, mark.Flash, mark.Ring, mark.RingFrame = frame, scale, flash, ring, ringFrame
end

-- A mark of `kind` over `host` (the thing's body), its foot `up` studs over the body's middle; hidden until Show.
function kindMark.New(kind: itemKinds.TKind, host: BasePart, up: number, variant: TVariant?): TMark
	local chosen = (variant or kindMark.Variant) :: TVariant
	local look = itemKinds.LOOKS[kind] or itemKinds.LOOKS["Relic" :: itemKinds.TKind]
	local hasChip = chosen == "Badge" or chosen == "BadgeWord"
	local hasWord = chosen == "Word" or chosen == "BadgeWord"
	local height = (if hasChip then Tune.CHIP + 2 * Tune.RING_GROW else 0)
		+ (if hasWord then Tune.WORD * Tune.WORD_LINE else 0)
	local gui = billboard("KindMark", Vector2.new(Tune.WIDE, math.max(height, 1)), up, host, true)
	-- Its foot on the point: grown upward from there.
	gui.SizeOffset = Vector2.new(0, 0.5)
	local mark: TMark = {
		Variant = chosen,
		Look = look,
		Gui = gui,
		Scale = nil,
		Flash = nil,
		Ring = nil,
		RingFrame = nil,
		Chip = nil,
		ChipY = 0,
		Words = nil,
		Orbiters = {},
		Up = up,
		ShownAt = nil,
		HiddenAt = nil,
		Written = {},
	}
	if hasChip then
		local chipY = if hasWord
			then height - Tune.WORD * Tune.WORD_LINE - Tune.CHIP / 2 - Tune.RING_GROW + 8
			else height / 2
		mark.ChipY = math.round(chipY)
		chip(mark, gui, UDim2.new(0.5, 0, 0, mark.ChipY))
	end
	if hasWord then
		local words = WorldWords.new({
			Name = "Kind",
			Size = Tune.WORD,
			Lead = if hasChip then nil else look.Mark,
			LeadLettered = true,
		})
		words.Root.AnchorPoint = Vector2.new(0.5, 1)
		words.Root.Position = UDim2.fromScale(0.5, 1)
		words.Root.Parent = gui
		words.Accent(look.Color)
		words.Set(look.Word)
		mark.Words = words
	end
	if chosen == "Orbit" then
		-- Circling in the world, so passing behind its thing it is hidden by it: not on top.
		for index = 1, 3 do
			local orbiter = billboard(`KindOrbit{index}`, Vector2.one * Tune.ORBIT, 0, host, false)
			picture(look, 1, orbiter)
			table.insert(mark.Orbiters, orbiter)
		end
	end
	return mark
end

-- It comes on at `now` (its owner's clock): the chip pops and rings, the word slams in, the marks start circling.
function kindMark.Show(mark: TMark, now: number)
	if mark.ShownAt then return end
	mark.ShownAt = now
	mark.Gui.Enabled = mark.Variant ~= "Orbit"
	for _, orbiter in mark.Orbiters do
		orbiter.Enabled = true
	end
	local words = mark.Words
	if words then words.Show() end
end

-- It goes at `now`: shrinks and drops away.
function kindMark.Hide(mark: TMark, now: number)
	if not mark.ShownAt or mark.HiddenAt then return end
	mark.HiddenAt = now
	local words = mark.Words
	if words then words.Hide() end
end

-- One frame at `now` (its owner's clock).
function kindMark.Step(mark: TMark, now: number)
	local shownAt = mark.ShownAt
	if not shownAt then return end
	local since = now - shownAt
	local hiddenAt = mark.HiddenAt
	local gone = if hiddenAt then math.clamp((now - hiddenAt) / Tune.SHRINK, 0, 1) else 0

	local scale = mark.Scale
	if scale then
		local grow = outBack(since / Tune.POP, Tune.OVERSHOOT) * (1 - gone * gone)
		put(mark, "Scale", stepped(grow, Tune.SCALE_STEP), function(value)
			scale.Scale = value
		end)
		local chipFrame = mark.Chip :: Frame
		local bob = math.round(Tune.BOB * math.sin(since * TAU * Tune.BOB_HZ) / Tune.BOB_STEP) * Tune.BOB_STEP
		put(mark, "Bob", bob, function(value)
			chipFrame.Position = UDim2.new(0.5, 0, 0, mark.ChipY + value)
		end)
		local flash = mark.Flash :: Frame
		put(mark, "Flash", stepped(math.clamp(since / Tune.FLASH, 0, 1), Tune.ALPHA_STEP), function(value)
			flash.BackgroundTransparency = 0.2 + 0.8 * value
		end)
		local ring = mark.Ring :: UIStroke
		local ringFrame = mark.RingFrame :: Frame
		local out = math.clamp(since / Tune.RING_SECONDS, 0, 1)
		put(mark, "Ring", stepped(out, Tune.ALPHA_STEP), function(value)
			local spread = math.round(Tune.RING_GROW * (1 - (1 - value) ^ 3))
			ringFrame.Size = UDim2.new(1, 2 * spread, 1, 2 * spread)
			ring.Transparency = if value >= 1 then 1 else value
		end)
	end

	if #mark.Orbiters > 0 then
		local grow = outBack(since / Tune.POP, Tune.OVERSHOOT) * (1 - gone)
		for index, orbiter in mark.Orbiters do
			local angle = since * TAU * Tune.TURNS + index * TAU / 3
			local offset = Vector3.new(
				math.cos(angle) * Tune.RADIUS * grow,
				mark.Up * 0.35 + math.sin(angle) * Tune.TILT,
				math.sin(angle) * Tune.RADIUS * grow
			)
			orbiter.StudsOffsetWorldSpace = offset
			orbiter.Size = UDim2.fromOffset(math.round(Tune.ORBIT * grow), math.round(Tune.ORBIT * grow))
		end
	end

	-- Gone: its chip shrunk away and its words dropped out.
	local words = mark.Words
	if hiddenAt and gone >= 1 and not (words and words.IsDrawn()) then
		mark.Gui.Enabled = false
		for _, orbiter in mark.Orbiters do
			orbiter.Enabled = false
		end
	end
end

function kindMark.Destroy(mark: TMark)
	local words = mark.Words
	if words then words.Destroy() end
	mark.Gui:Destroy()
	for _, orbiter in mark.Orbiters do
		orbiter:Destroy()
	end
end

return kindMark
