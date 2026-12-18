-- Words standing alone in the world, on no plate (a billboard's or a sign's): the weapon pad's lettering, drawn letter
-- by letter so each one moves on its own. A white face whose lower half turns to its accent's pale, an ink outline and a
-- solid block of the accent's deep tone under it, the word leaning. The letters slam in one after another, white
-- cooling to the face, bob in a wave along the word while shown (the radio line's lit words), slam again where they
-- change, hop on a beat, shake at a refusal and drop out as the words go.
--
-- Each kind of piece is a layer of its own (blocks' ink, blocks, faces' ink, faces), so no letter's outline or block
-- paints over its neighbour's face, in a host of either ZIndexBehavior. A letter's pieces are scaled by UIScales of
-- their own, which TextSizeController follows. Steps on UiClock while shown or moving, writing only what changed.
local StarterPlayer = game:GetService("StarterPlayer")
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local TypedLine = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TypedLine)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)

local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(14, 12, 18)
local FONT = Theme.Font.Display

local Tune = table.freeze({
	-- The weapon pad's sign (weaponPadShow, 84 px letters): the block 7 px under the face, the word leaning -4 degrees,
	-- the face's lower half the accent LOW_PALE to LOW_PALER of the way to white, the block DEEP of the way to ink.
	DEEP_SHARE = 7 / 84,
	LEAN = -4,
	LOW_PALE = 0.62,
	LOW_PALER = 0.45,
	DEEP = 0.45,
	-- A picture beside the words is this share of the letters' size, GAP of it from them.
	PICTURE = 1,
	GAP = 0.14,
	-- Slamming in: STAGGER apart, each from POP times its size down onto it over POP_SECONDS, easing to a stop, falling
	-- the last DROP of its size with its face LIFT of it off its block, in over ALPHA_SECONDS, white cooling over
	-- COOL_SECONDS.
	STAGGER = 0.045,
	CHANGE_STAGGER = 0.03,
	POP = 1.5,
	POP_SECONDS = 0.2,
	DROP = 0.35,
	LIFT = 0.12,
	ALPHA_SECONDS = 0.06,
	COOL_SECONDS = 0.35,
	-- Shown: a bob WAVE of its size travelling along the word (radians a second, and between letters), each letter
	-- rocking ROCK degrees with it.
	WAVE = 0.07,
	WAVE_RATE = 5,
	WAVE_PHASE = 0.55,
	ROCK = 3,
	-- A hop: each letter jumps HOP of its size over HOP_SECONDS, HOP_STAGGER after the one before, its face HOP_LIFT
	-- of it off its block at the top, growing HOP_GROW, flashing white.
	HOP = 0.32,
	HOP_LIFT = 0.06,
	HOP_GROW = 0.1,
	HOP_SECONDS = 0.3,
	HOP_STAGGER = 0.04,
	-- A refusal: the word shakes SHAKE of its size side to side SHAKE_RATE radians a second, dying over SHAKE_SECONDS.
	SHAKE = 0.14,
	SHAKE_RATE = 60,
	SHAKE_SECONDS = 0.4,
	-- Going: the letters start FALL_SPREAD apart in all, each dropping FALL of its size over FALL_SECONDS, faster as it
	-- goes, tipping FALL_TIP degrees, and fading.
	FALL_SPREAD = 0.12,
	FALL = 0.45,
	FALL_SECONDS = 0.22,
	FALL_TIP = 14,
	-- A letter moved by a change slides to its place at this rate (a share of the way a second).
	SLIDE = 22,
	-- Written in steps: degrees, scale, see-through, white.
	ROTATION_STEP = 0.5,
	SCALE_STEP = 0.02,
	ALPHA_STEP = 0.1,
	HOT_STEP = 0.1,
	-- A layout made before its letters were measured is made again once they are, looked for this long at most.
	ROUGH_SECONDS = 5,
})

type TState = "Hidden" | "Appearing" | "Shown" | "Falling"

type TGlyph = {
	-- Its pieces: the block's ink, the block, the face's ink and the face (a picture is a face alone), each with its
	-- UIScale; the face's gradient.
	Pieces: { GuiObject },
	Scales: { UIScale },
	Strokes: { UIStroke },
	Gradient: UIGradient?,
	IsPicture: boolean,
	-- What it shows (a picture's name), its own turn (a picture's), and the width its labels' boxes were last given.
	Letter: string,
	BaseRotation: number,
	BoxWidth: number,
	State: TState,
	Age: number,
	-- Seconds into its hop (nil: none), which waits out a negative age first.
	HopAge: number?,
	-- Its centre's place in the word, and where it is drawn on its way there.
	X: number,
	SlideX: number,
	Index: number,
	-- What was last written.
	DrawnX: number,
	DrawnY: number,
	DrawnLift: number,
	DrawnRotation: number,
	DrawnScale: number,
	DrawnAlpha: number,
	DrawnHot: number,
}

export type TOptions = {
	-- The letters' size in px, and the ZIndex of the lowest of its four layers.
	Size: number,
	ZIndex: number?,
	Name: string?,
	-- The word's lean in degrees (the pad's when nil), and the widest its words may run (px): longer ones are cut short
	-- with dots.
	Lean: number?,
	MaxWidth: number?,
	-- Pictures (EIcons) before and after the words, each turned so many degrees.
	Lead: string?,
	LeadRotation: number?,
	Trail: string?,
	TrailRotation: number?,
}

export type TWords = {
	-- Sized to the words: its owner places it (AnchorPoint, Position or a list's LayoutOrder) and parents it.
	Root: Frame,
	Set: (text: string) -> (),
	Accent: (color: Color3) -> (),
	Show: () -> (),
	Hide: () -> (),
	Hop: () -> (),
	Shake: () -> (),
	-- Whether anything is drawn: shown, or still dropping out.
	IsDrawn: () -> boolean,
	Destroy: () -> (),
}

local WorldWords = {}

local function easeOut(u: number): number
	local v = 1 - math.clamp(u, 0, 1)
	return 1 - v * v * v
end

local function stepped(value: number, step: number): number
	return math.round(value / step) * step
end

local function layer(name: string, zIndex: number, parent: Frame): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.ZIndex = zIndex
	frame.Parent = parent
	return frame
end

-- The face's gradient: white over its middle, the accent's pale under it. Its Offset pushes the white down over the
-- whole letter (hot) and lets it back up.
local function faceColors(accent: Color3): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, WHITE),
		ColorSequenceKeypoint.new(0.5, WHITE),
		ColorSequenceKeypoint.new(0.51, accent:Lerp(WHITE, Tune.LOW_PALE)),
		ColorSequenceKeypoint.new(1, accent:Lerp(WHITE, Tune.LOW_PALER)),
	})
end

-- Words of `options.Size` px letters in Theme's display face, hidden until shown.
function WorldWords.new(options: TOptions): TWords
	local size = options.Size
	local baseZ = options.ZIndex or 1
	local deep = math.max(1, math.round(size * Tune.DEEP_SHARE))
	local inkThickness = math.max(1, math.round(size * Theme.INK_SHARE))
	TypedLine.Warm(FONT)

	local root = Instance.new("Frame")
	root.Name = options.Name or "Words"
	root.BackgroundTransparency = 1
	root.Rotation = options.Lean or Tune.LEAN
	root.Size = UDim2.fromOffset(0, size)
	local layers = {
		layer("BlocksInk", baseZ, root),
		layer("Blocks", baseZ + 1, root),
		layer("FacesInk", baseZ + 2, root),
		layer("Faces", baseZ + 3, root),
	}

	local accent = WHITE
	local accentColors = faceColors(accent)
	local deepColor = accent:Lerp(INK, Tune.DEEP)
	local glyphs: { TGlyph } = {}
	local lead: TGlyph? = nil
	local trail: TGlyph? = nil
	-- The letters of the words now (the pictures round them apart), and every glyph drawn in order.
	local letters: { TGlyph } = {}
	local order: { TGlyph } = {}
	local isShown = false
	local isDestroyed = false
	local isAwake = false
	local isRough = false
	local roughSince = 0
	local text = ""
	local hasText = false
	local waveClock = 0
	local shakeAge = math.huge
	local lastAt = UiClock.Now()

	local function newLabel(slot: number, color: Color3, hasStroke: boolean): (TextLabel, UIScale, UIStroke?)
		local label = Instance.new("TextLabel")
		label.Name = if slot <= 2 then "Block" else "Face"
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.AutoLocalize = false
		label.BackgroundTransparency = 1
		label.FontFace = FONT
		label.TextSize = size
		label.TextColor3 = color
		label.ZIndex = baseZ + slot - 1
		label.Visible = false
		local scale = Instance.new("UIScale")
		scale.Parent = label
		local stroke: UIStroke? = nil
		if hasStroke then
			local made = Instance.new("UIStroke")
			made.Color = INK
			made.Thickness = inkThickness
			made.Parent = label
			stroke = made
		end
		label.Parent = layers[slot]
		return label, scale, stroke
	end

	local function glyphOf(
		pieces: { GuiObject },
		scales: { UIScale },
		strokes: { UIStroke },
		letter: string,
		rotation: number
	): TGlyph
		return {
			Pieces = pieces,
			Scales = scales,
			Strokes = strokes,
			Gradient = nil,
			IsPicture = false,
			Letter = letter,
			BaseRotation = rotation,
			BoxWidth = -1,
			State = "Hidden",
			Age = 0,
			HopAge = nil,
			X = 0,
			SlideX = 0,
			Index = 0,
			DrawnX = 0 / 0,
			DrawnY = 0 / 0,
			DrawnLift = 0 / 0,
			DrawnRotation = rotation,
			DrawnScale = -1,
			DrawnAlpha = -1,
			DrawnHot = -1,
		}
	end

	local function newGlyph(): TGlyph
		local blockInk, blockInkScale, blockStroke = newLabel(1, INK, true)
		local block, blockScale = newLabel(2, deepColor, false)
		local faceInk, faceInkScale, faceStroke = newLabel(3, INK, true)
		local face, faceScale = newLabel(4, WHITE, false)
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = 90
		gradient.Color = accentColors
		gradient.Parent = face
		local glyph = glyphOf(
			{ blockInk, block, faceInk, face },
			{ blockInkScale, blockScale, faceInkScale, faceScale },
			{ blockStroke :: UIStroke, faceStroke :: UIStroke },
			"",
			0
		)
		glyph.Gradient = gradient
		return glyph
	end

	local function newPicture(name: string, rotation: number): TGlyph
		local picture = Components.Picture(name, {
			Name = "Picture",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = Components.PictureBox(size * Tune.PICTURE),
			Rotation = rotation,
			ZIndex = baseZ + 3,
			Visible = false,
		})
		local scale = Instance.new("UIScale")
		scale.Parent = picture
		picture.Parent = layers[4]
		local glyph = glyphOf({ picture }, { scale }, {}, name, rotation)
		glyph.IsPicture = true
		return glyph
	end

	local function setVisible(glyph: TGlyph, isVisible: boolean)
		for _, piece in glyph.Pieces do
			piece.Visible = isVisible
		end
	end

	-- Draws `glyph` `dy` px off its rest with its face `lift` px over its block, turned `rotation`, at `scale`, `alpha`
	-- see-through and `hot` of the way to white, writing only what changed.
	local function draw(
		glyph: TGlyph,
		dx: number,
		dy: number,
		lift: number,
		rotation: number,
		scale: number,
		alpha: number,
		hot: number
	)
		local x = math.round(glyph.SlideX + dx)
		local y = math.round(size / 2 + dy)
		lift = math.round(lift)
		rotation = stepped(rotation, Tune.ROTATION_STEP)
		scale = stepped(scale, Tune.SCALE_STEP)
		alpha = math.clamp(stepped(alpha, Tune.ALPHA_STEP), 0, 1)
		hot = math.clamp(stepped(hot, Tune.HOT_STEP), 0, 1)
		local pieces = glyph.Pieces
		if x ~= glyph.DrawnX or y ~= glyph.DrawnY or lift ~= glyph.DrawnLift then
			glyph.DrawnX, glyph.DrawnY, glyph.DrawnLift = x, y, lift
			if glyph.IsPicture then
				pieces[1].Position = UDim2.fromOffset(x, y - lift)
			else
				local block = UDim2.fromOffset(x, y + deep)
				local face = UDim2.fromOffset(x, y - lift)
				pieces[1].Position = block
				pieces[2].Position = block
				pieces[3].Position = face
				pieces[4].Position = face
			end
		end
		if rotation ~= glyph.DrawnRotation then
			glyph.DrawnRotation = rotation
			for _, piece in pieces do
				piece.Rotation = rotation
			end
		end
		if scale ~= glyph.DrawnScale then
			glyph.DrawnScale = scale
			for _, uiScale in glyph.Scales do
				uiScale.Scale = scale
			end
		end
		if alpha ~= glyph.DrawnAlpha then
			glyph.DrawnAlpha = alpha
			if glyph.IsPicture then
				(pieces[1] :: ImageLabel).ImageTransparency = alpha
			else
				for _, piece in pieces do
					(piece :: TextLabel).TextTransparency = alpha
				end
				for _, stroke in glyph.Strokes do
					stroke.Transparency = alpha
				end
			end
		end
		local gradient = glyph.Gradient
		if gradient and hot ~= glyph.DrawnHot then
			glyph.DrawnHot = hot
			gradient.Offset = Vector2.new(0, 0.5 * hot)
		end
	end

	local function setLetter(glyph: TGlyph, letter: string)
		if glyph.Letter == letter then return end
		glyph.Letter = letter
		for _, piece in glyph.Pieces do
			(piece :: TextLabel).Text = letter
		end
	end

	local function advanceOf(glyph: TGlyph): number
		if glyph.IsPicture then return size * Tune.PICTURE end
		return TypedLine.Advance(glyph.Letter, FONT, size)
	end

	-- Every glyph's place along the word, and the word's width. One that is drawn slides there; the rest are put there.
	local function lay()
		isRough = not TypedLine.Measure(text, FONT)
		local x = 0
		local count = #order
		for index, glyph in order do
			local width = advanceOf(glyph)
			local boxWidth = math.ceil(width) + 2 * inkThickness
			if not glyph.IsPicture and boxWidth ~= glyph.BoxWidth then
				glyph.BoxWidth = boxWidth
				local box = UDim2.fromOffset(boxWidth, size)
				for _, piece in glyph.Pieces do
					piece.Size = box
				end
			end
			glyph.X = x + width / 2
			if glyph.State == "Hidden" then glyph.SlideX = glyph.X end
			glyph.Index = index
			x += width
			-- A picture stands GAP off the words beside it.
			local nextGlyph = order[index + 1]
			if index < count and (glyph.IsPicture or (nextGlyph and nextGlyph.IsPicture)) then
				x += size * Tune.GAP
			end
		end
		root.Size = UDim2.fromOffset(math.ceil(x), size)
	end

	local function rebuildOrder()
		table.clear(order)
		if lead then table.insert(order, lead) end
		for _, glyph in letters do
			table.insert(order, glyph)
		end
		if trail then table.insert(order, trail) end
	end

	local function slam(glyph: TGlyph, wait: number)
		glyph.State = "Appearing"
		glyph.Age = -wait
		glyph.HopAge = nil
		-- Shown by its first step, drawn at the slam's start.
		glyph.DrawnAlpha = -1
	end

	-- One step of every glyph; returns whether anything still moves.
	local function step(now: number): boolean
		if isDestroyed then
			isAwake = false
			return false
		end
		local dt = math.min(now - lastAt, UiClock.MAX_STEP)
		lastAt = now
		if isRough then
			if TypedLine.Measure(text, FONT) or now - roughSince > Tune.ROUGH_SECONDS then lay() end
		end
		waveClock += dt
		shakeAge += dt
		local shake = 0
		if shakeAge < Tune.SHAKE_SECONDS then
			local fade = 1 - shakeAge / Tune.SHAKE_SECONDS
			shake = math.sin(shakeAge * Tune.SHAKE_RATE) * Tune.SHAKE * size * fade * fade
		end

		local isMoving = isShown or shakeAge < Tune.SHAKE_SECONDS
		local slide = 1 - math.exp(-Tune.SLIDE * dt)
		for _, glyph in order do
			local state = glyph.State
			if state == "Hidden" then continue end
			glyph.Age += dt
			if glyph.SlideX ~= glyph.X then
				glyph.SlideX += (glyph.X - glyph.SlideX) * slide
				if math.abs(glyph.X - glyph.SlideX) < 0.5 then glyph.SlideX = glyph.X end
				isMoving = true
			end
			-- The wave along the word.
			local phase = waveClock * Tune.WAVE_RATE - glyph.Index * Tune.WAVE_PHASE
			local dy = -math.sin(phase) * Tune.WAVE * size
			local rotation = glyph.BaseRotation + math.cos(phase) * Tune.ROCK
			local lift, scale, alpha, hot = 0, 1, 0, 0

			local hopAge = glyph.HopAge
			if hopAge then
				hopAge += dt
				if hopAge >= Tune.HOP_SECONDS then
					glyph.HopAge = nil
				else
					glyph.HopAge = hopAge
					if hopAge > 0 then
						local u = hopAge / Tune.HOP_SECONDS
						local arc = math.sin(math.pi * u)
						dy -= arc * Tune.HOP * size
						lift += arc * Tune.HOP_LIFT * size
						scale += Tune.HOP_GROW * arc
						hot = math.max(hot, 1 - u)
					end
					isMoving = true
				end
			end

			if state == "Appearing" then
				isMoving = true
				local age = glyph.Age
				if age < 0 then continue end
				if glyph.DrawnAlpha < 0 then setVisible(glyph, true) end
				if age >= math.max(Tune.POP_SECONDS, Tune.COOL_SECONDS) then
					glyph.State = "Shown"
				else
					local pop = easeOut(age / Tune.POP_SECONDS)
					scale *= Tune.POP + (1 - Tune.POP) * pop
					dy -= Tune.DROP * size * (1 - pop)
					lift += Tune.LIFT * size * (1 - pop)
					alpha = 1 - math.clamp(age / Tune.ALPHA_SECONDS, 0, 1)
					hot = math.max(hot, 1 - easeOut(age / Tune.COOL_SECONDS))
				end
			elseif state == "Falling" then
				isMoving = true
				local age = glyph.Age
				if age >= Tune.FALL_SECONDS then
					glyph.State = "Hidden"
					setVisible(glyph, false)
					continue
				end
				-- Waiting its turn it bobs where it was.
				if age >= 0 then
					local u = age / Tune.FALL_SECONDS
					dy += u * u * Tune.FALL * size
					rotation += u * Tune.FALL_TIP * (if glyph.Index % 2 == 0 then 1 else -1)
					alpha = u
				end
			end
			draw(glyph, shake, dy, lift, rotation, scale, alpha, hot)
		end

		if not isMoving then isAwake = false end
		return isMoving
	end

	local function wake()
		if isAwake or isDestroyed then return end
		isAwake = true
		lastAt = UiClock.Now()
		UiClock.Wake(step)
	end

	-- `wanted` cut short with dots where it runs past MaxWidth.
	local function fitted(wanted: string): string
		local maxWidth = options.MaxWidth
		if not maxWidth or TypedLine.Width(wanted, FONT, size) <= maxWidth then return wanted end
		local room = maxWidth - TypedLine.Width("...", FONT, size)
		local width = 0
		local cutAt = 0
		for at, code in utf8.codes(wanted) do
			width += TypedLine.Advance(utf8.char(code), FONT, size)
			if width > room then break end
			cutAt = at + #utf8.char(code) - 1
		end
		return string.sub(wanted, 1, cutAt) .. "..."
	end

	-- The words as `wanted`: a letter that changed (or is new) slams in where it stands, one that stays slides to
	-- its new place, and one past the end goes at once.
	local function set(wanted: string)
		local nextText = fitted(wanted)
		if nextText == text and hasText then return end
		text = nextText
		hasText = true
		local count = 0
		local changed = 0
		for _, code in utf8.codes(nextText) do
			count += 1
			local letter = utf8.char(code)
			local glyph = letters[count]
			if not glyph then
				local fresh = glyphs[count] or newGlyph()
				glyphs[count] = fresh
				letters[count] = fresh
				-- Back from the pool: whatever it last held, it comes in again.
				fresh.State = "Hidden"
				fresh.Letter = ""
				glyph = fresh
			end
			if glyph.Letter ~= letter then
				setLetter(glyph, letter)
				if isShown and letter ~= " " then
					slam(glyph, changed * Tune.CHANGE_STAGGER)
					changed += 1
				elseif not isShown and glyph.State ~= "Hidden" then
					glyph.State = "Hidden"
					setVisible(glyph, false)
				end
			end
			-- A space is drawn as nothing.
			if letter == " " and glyph.State ~= "Hidden" then
				glyph.State = "Hidden"
				setVisible(glyph, false)
			end
		end
		for index = #letters, count + 1, -1 do
			local glyph = letters[index]
			glyph.State = "Hidden"
			setVisible(glyph, false)
			letters[index] = nil
		end
		rebuildOrder()
		lay()
		if isRough then roughSince = UiClock.Now() end
		if changed > 0 then wake() end
	end

	if options.Lead then lead = newPicture(options.Lead, options.LeadRotation or 0) end
	if options.Trail then trail = newPicture(options.Trail, options.TrailRotation or 0) end
	rebuildOrder()
	lay()

	return {
		Root = root,
		Set = set,
		Accent = function(color: Color3)
			if color == accent then return end
			accent = color
			accentColors = faceColors(color)
			deepColor = color:Lerp(INK, Tune.DEEP)
			for _, glyph in glyphs do
				(glyph.Pieces[2] :: TextLabel).TextColor3 = deepColor
				local gradient = glyph.Gradient
				if gradient then gradient.Color = accentColors end
			end
		end,
		Show = function()
			if isShown then return end
			isShown = true
			local wait = 0
			for _, glyph in order do
				if glyph.State == "Shown" or glyph.State == "Appearing" then continue end
				if not glyph.IsPicture and glyph.Letter == " " then continue end
				-- One still dropping out goes, to slam in fresh on its turn.
				if glyph.State == "Falling" then setVisible(glyph, false) end
				slam(glyph, wait)
				wait += Tune.STAGGER
			end
			wake()
		end,
		Hide = function()
			if not isShown then return end
			isShown = false
			local last = math.max(1, #order - 1)
			for index, glyph in order do
				if glyph.State == "Hidden" then continue end
				glyph.State = "Falling"
				glyph.Age = -Tune.FALL_SPREAD * (index - 1) / last
			end
			wake()
		end,
		Hop = function()
			if not isShown then return end
			for index, glyph in order do
				if glyph.State ~= "Shown" then continue end
				glyph.HopAge = -Tune.HOP_STAGGER * (index - 1)
			end
			wake()
		end,
		Shake = function()
			if not isShown then return end
			shakeAge = 0
			wake()
		end,
		IsDrawn = function(): boolean
			if isShown then return true end
			for _, glyph in order do
				if glyph.State ~= "Hidden" then return true end
			end
			return false
		end,
		Destroy = function()
			isDestroyed = true
			root:Destroy()
		end,
	}
end

return WorldWords
