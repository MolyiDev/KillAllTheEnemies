-- A name presented over a scene: a boss's in its intro, the commander's in the tutorial's station. The name and the
-- line under it are lettered rows (UI/LetterRows), every letter a piece of its own so a look can land them one by one.
-- Its look is picked at creation (LOOKS). The owner steps it from its scene's clock (`Step(age, out)`), so it keeps to
-- the scene's beats and writes only while something moves. Sizes are px of a 1080-tall screen.
local StarterPlayer = game:GetService("StarterPlayer")
local LetterRows = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LetterRows)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local TypedLine = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TypedLine)

type TPose = LetterRows.TPose
type TRow = LetterRows.TRow
type TRowOptions = LetterRows.TRowOptions
type TSpark = LetterRows.TSpark

local WHITE = LetterRows.WHITE
local FONT = LetterRows.FONT
local ALPHA_STEP = LetterRows.Tune.ALPHA_STEP
local clamp01 = LetterRows.Clamp01
local decelerate = LetterRows.Decelerate
local accelerate = LetterRows.Accelerate
local bump = LetterRows.Bump
local stepped = LetterRows.Stepped
local shake = LetterRows.Shake
local frame = LetterRows.Frame
local buildRow = LetterRows.Build
local layRow = LetterRows.Lay
local place = LetterRows.Place
local echo = LetterRows.Echo
local shineAt = LetterRows.ShineAt
local placeRow = LetterRows.PlaceRow
local halves = LetterRows.Halves
local newPose = LetterRows.NewPose
local resetPose = LetterRows.ResetPose

local NameCard = {}

-- The looks, in the order the bench offers them.
NameCard.LOOKS = table.freeze({ "Impact", "Split" })

local Tune = table.freeze({
	NAME_SIZE = 120,
	ROLE_SIZE = 34,
	-- The line's letters stand this share of its size apart (spaced out, as the shipped card spaced them).
	ROLE_TRACK = 0.32,
	-- Between the name's block and the line under it.
	ROLE_GAP = 20,
	-- The widest the name runs before it is drawn smaller.
	MAX_WIDTH = 1500,
})

-- The two bars either side of the line under the name, every look's: they grow out from its ends once it starts
-- coming in, and draw back into it as it goes.
local BARS = table.freeze({
	AFTER = 0.12,
	SECONDS = 0.35,
	LENGTH = 150,
	HEIGHT = 7,
	GAP = 22,
})

-- Each look's timing, in seconds from its start (age) or from its exit's (out), and its sizes in px.
local IMPACT = table.freeze({
	FALL = 0.16,
	FROM = 1.8,
	-- The block drops out under the name this fast as it hits (none while it falls: at that size the ink runs
	-- together).
	BLOCK_SECONDS = 0.08,
	PRESS = 0.15,
	PRESS_DIP = 0.035,
	COOL = 0.45,
	SHAKE = 14,
	SHAKE_RATE = 9,
	ECHO_SECONDS = 0.42,
	ECHO_GROW = 40,
	ECHO2_AFTER = 0.07,
	ECHO2_GROW = 70,
	SPARKS = 16,
	SPARK_SPEED = 700,
	SPARK_SPREAD = 350,
	SPARK_DRAG = 4.5,
	SPARK_GRAVITY = 700,
	SPARK_LIFE = 0.55,
	SPARK_LIFE_SPREAD = 0.35,
	SPARK_SIZE = 18,
	SHINE_AT = 0.5,
	SHINE_SECONDS = 0.55,
	ROLE_AT = 0.28,
	ROLE_STAGGER = 0.012,
	ROLE_RISE = 26,
	ROLE_IN = 0.25,
	OUT_SECONDS = 0.2,
	OUT_GROW = 0.25,
})

local SPLIT = table.freeze({
	MEET = 0.26,
	FROM = 700,
	IN = 0.1,
	COOL = 0.4,
	SHAKE = 10,
	SHAKE_RATE = 10,
	BLOCK_SECONDS = 0.1,
	ECHO_SECONDS = 0.4,
	ECHO_GROW = 30,
	SEAM_SECONDS = 0.32,
	SEAM_REACH = 1.5,
	SEAM_PX = 4,
	ROLE_AT = 0.4,
	ROLE_STAGGER = 0.015,
	ROLE_RISE = 16,
	ROLE_IN = 0.2,
	OUT_SECONDS = 0.25,
	OUT_SLIDE = 600,
	BLOCK_OUT = 0.08,
})

export type TCard = {
	-- Fills its parent: the owner parents it (a ScreenGui with ScreenInsets None) and steps it.
	Root: Frame,
	-- `isNameVerbatim` for a player's name (drawn as it is); anything else is translated.
	Set: (name: string, role: string, color: Color3, isNameVerbatim: boolean?) -> (),
	-- `age`: seconds since it came in (negative: not yet, hidden). `out`: seconds since it began to go (nil: staying).
	Step: (age: number, out: number?) -> (),
	-- How long its exit takes: drawn nothing once `out` passes it.
	OutSeconds: number,
	Destroy: () -> (),
}

-- A card's pieces, and what a look adds round its rows as they are set.
type TState = {
	Card: Frame,
	Name: TRow,
	Role: TRow,
	Color: Color3,
	ZIndex: number,
	Pose: TPose,
	-- The bars beside the line under the name (left, right), and their length as last written.
	Bars: { Frame },
	DrawnBar: number,
	Sparks: { TSpark },
	Seam: Frame?,
	IsSeamShown: boolean,
}

local LOOK_ROWS: { [string]: { Name: TRowOptions, Role: TRowOptions } } = table.freeze({
	Impact = {
		Name = { Echoes = 2, HasShine = true, HasHalves = false },
		Role = { Echoes = 0, HasShine = false, HasHalves = false },
	},
	Split = {
		Name = { Echoes = 1, HasShine = false, HasHalves = true },
		Role = { Echoes = 0, HasShine = false, HasHalves = false },
	},
})

-- The line under the name, each letter rising `rise` px into place as it types in, white cooling to its colours.
local function roleIn(state: TState, age: number, at: number, stagger: number, seconds: number, rise: number)
	local pose = state.Pose
	for _, glyph in state.Role.Glyphs do
		local t = (age - at - glyph.Order * stagger) / seconds
		resetPose(pose)
		pose.Alpha = clamp01(t * 2)
		local eased = decelerate(t)
		pose.Y = rise * (1 - eased)
		pose.Hot = 1 - clamp01((age - at - glyph.Order * stagger - seconds * 0.5) / 0.3)
		place(state.Role, glyph, pose)
	end
end

local function roleOut(state: TState, out: number, seconds: number)
	local pose = state.Pose
	local t = clamp01(out / seconds)
	for _, glyph in state.Role.Glyphs do
		resetPose(pose)
		pose.Alpha = 1 - t
		pose.Y = 10 * accelerate(t)
		place(state.Role, glyph, pose)
	end
end

local function buildBars(state: TState)
	local left = LetterRows.Bar("BarLeft", state.Color, BARS.HEIGHT, state.ZIndex, state.Card)
	left.AnchorPoint = Vector2.new(1, 0.5)
	local right = LetterRows.Bar("BarRight", state.Color, BARS.HEIGHT, state.ZIndex, state.Card)
	right.AnchorPoint = Vector2.new(0, 0.5)
	state.Bars = { left, right }
end

-- The bars beside the line under the name, which starts coming in at `roleAt`; `outSeconds` is the look's exit.
local function stepBars(state: TState, age: number, roleAt: number, out: number?, outSeconds: number)
	local grow = if age < roleAt + BARS.AFTER then 0 else decelerate((age - roleAt - BARS.AFTER) / BARS.SECONDS)
	if out then
		grow *= 1 - accelerate(out / outSeconds)
	end
	local length = stepped(BARS.LENGTH * grow, 1)
	if length == state.DrawnBar then return end

	state.DrawnBar = length
	local role = state.Role
	local y = role.BaseY + role.Size / 2
	local reach = role.Width * role.DrawnScale / 2 + BARS.GAP
	for index, holder in state.Bars do
		holder.Visible = length > 0
		holder.Size = UDim2.fromOffset(length, BARS.HEIGHT)
		holder.Position = UDim2.fromOffset(if index == 1 then -reach else reach, y)
	end
end

local LOOKS = {}

-- Impact: the whole name falls at the screen from far over its size and hits at once, white hot, the card shaking,
-- two echoes thrown off it and pixels scattering from its edges; a light crosses it and the line rises from under it.
LOOKS.Impact = {
	Build = function(state: TState)
		local sparks: { TSpark } = {}
		local random = Random.new(11)
		local name = state.Name
		for index = 1, IMPACT.SPARKS do
			-- Born a little outside the name's ink and its first echo, thrown away from it, mostly sideways.
			local side = if index % 2 == 0 then 1 else -1
			local isEnd = index <= 6
			local from, velocity
			if isEnd then
				from = Vector2.new(side * (name.Width / 2 + 40), (random:NextNumber() - 0.3) * name.Size * 0.6)
				velocity =
					Vector2.new(side * IMPACT.SPARK_SPEED * random:NextNumber(0.6, 1.1), -random:NextNumber(50, 320))
			else
				from = Vector2.new((random:NextNumber() - 0.5) * name.Width, name.Size * 0.5 + name.Deep + 30)
				velocity = Vector2.new(side * random:NextNumber(150, IMPACT.SPARK_SPREAD), random:NextNumber(-260, -80))
			end
			sparks[index] = LetterRows.Spark(
				state.Card,
				state.Color:Lerp(WHITE, 0.45),
				state.ZIndex - 1,
				from,
				velocity,
				IMPACT.SPARK_LIFE + random:NextNumber() * IMPACT.SPARK_LIFE_SPREAD,
				IMPACT.SPARK_SIZE * random:NextNumber(0.7, 1.25)
			)
		end
		state.Sparks = sparks
		buildBars(state)
	end,
	OutSeconds = IMPACT.OUT_SECONDS,
	Step = function(state: TState, age: number, out: number?)
		local name, pose = state.Name, state.Pose
		local t = age / IMPACT.FALL
		local since = age - IMPACT.FALL
		local scale, alpha, hot = 1, 1, 0
		local block = if since < 0 then 0 else decelerate(since / IMPACT.BLOCK_SECONDS)
		if t < 1 then
			local fall = clamp01(t) ^ 2
			scale = IMPACT.FROM + (1 - IMPACT.FROM) * fall
			alpha = clamp01(t * 2.5)
			hot = 1
		else
			scale = 1 - IMPACT.PRESS_DIP * bump(since / IMPACT.PRESS)
			hot = 1 - clamp01(since / IMPACT.COOL)
		end
		if out then
			local u = clamp01(out / IMPACT.OUT_SECONDS)
			scale *= 1 + IMPACT.OUT_GROW * accelerate(u)
			alpha *= 1 - u
		end
		for _, glyph in name.Glyphs do
			resetPose(pose)
			pose.Alpha = alpha
			pose.Hot = hot
			pose.Block = block
			pose.BlockAlpha = if block > 0 then 1 else 0
			-- Scaled about the name's middle, not each letter's.
			pose.X = (glyph.X - name.Width / 2) * (scale - 1)
			pose.Scale = scale
			place(name, glyph, pose)
		end
		local shook = shake(age, IMPACT.FALL, IMPACT.SHAKE, IMPACT.SHAKE_RATE)
		placeRow(name, shook, name.DrawnScale)
		placeRow(state.Role, shook * 0.6, state.Role.DrawnScale)

		local e1 = clamp01(since / IMPACT.ECHO_SECONDS)
		echo(name, 1, IMPACT.ECHO_GROW * decelerate(e1), if since < 0 or e1 >= 1 then 0 else 0.9 * (1 - e1) ^ 2)
		local second = since - IMPACT.ECHO2_AFTER
		local e2 = clamp01(second / IMPACT.ECHO_SECONDS)
		echo(name, 2, IMPACT.ECHO2_GROW * decelerate(e2), if second < 0 or e2 >= 1 then 0 else 0.45 * (1 - e2) ^ 2)

		local s = (age - IMPACT.SHINE_AT) / IMPACT.SHINE_SECONDS
		shineAt(name, if s > 0 and s < 1 and not out then -60 + (name.Width + 120) * s else nil)

		LetterRows.StepSparks(state.Sparks, since, IMPACT.SPARK_DRAG, IMPACT.SPARK_GRAVITY)

		if out then
			roleOut(state, out, IMPACT.OUT_SECONDS * 0.8)
		else
			roleIn(state, age, IMPACT.ROLE_AT, IMPACT.ROLE_STAGGER, IMPACT.ROLE_IN, -IMPACT.ROLE_RISE)
		end
		stepBars(state, age, IMPACT.ROLE_AT, out, IMPACT.OUT_SECONDS)
	end,
}

-- Split: the faces' white tops slide in from one side and their coloured lower halves from the other, meet and lock;
-- the block drops out under them, the card jolts, a seam of light runs off the join and an echo is thrown; the line
-- rises in after. It goes by sliding apart again.
LOOKS.Split = {
	Build = function(state: TState)
		local seam = LetterRows.Solid("Seam", WHITE, state.ZIndex + 28, state.Card)
		seam.AnchorPoint = Vector2.new(0.5, 0.5)
		state.Seam = seam
		buildBars(state)
	end,
	OutSeconds = SPLIT.OUT_SECONDS,
	Step = function(state: TState, age: number, out: number?)
		local name, pose = state.Name, state.Pose
		local meet = decelerate(age / SPLIT.MEET)
		local apart = SPLIT.FROM * (1 - meet)
		local since = age - SPLIT.MEET
		local alpha = clamp01(age / SPLIT.IN)
		local block = if since < 0 then 0 else decelerate(since / SPLIT.BLOCK_SECONDS)
		if out then
			local u = accelerate(out / SPLIT.OUT_SECONDS)
			apart = -SPLIT.OUT_SLIDE * u
			alpha *= 1 - clamp01(out / SPLIT.OUT_SECONDS)
			block *= 1 - clamp01(out / SPLIT.BLOCK_OUT)
		end
		halves(name, -apart, apart)
		for _, glyph in name.Glyphs do
			resetPose(pose)
			pose.Alpha = alpha
			-- In its own colours as it slides, so the two halves read; white hot from the lock.
			pose.Hot = if since < 0 then 0 else 1 - clamp01(since / SPLIT.COOL)
			pose.Block = block
			pose.BlockAlpha = if block > 0 then 1 else 0
			place(name, glyph, pose)
		end
		local shook = shake(age, SPLIT.MEET, SPLIT.SHAKE, SPLIT.SHAKE_RATE)
		placeRow(name, shook, name.DrawnScale)
		placeRow(state.Role, shook * 0.5, state.Role.DrawnScale)

		local e = clamp01(since / SPLIT.ECHO_SECONDS)
		echo(name, 1, SPLIT.ECHO_GROW * decelerate(e), if since < 0 or e >= 1 then 0 else 0.8 * (1 - e) ^ 2)

		-- The seam's light runs out both ways from the join, thinning as it goes.
		local seam = state.Seam :: Frame
		local u = since / SPLIT.SEAM_SECONDS
		local isSeamShown = u > 0 and u < 1
		if isSeamShown ~= state.IsSeamShown then
			state.IsSeamShown = isSeamShown
			seam.Visible = isSeamShown
		end
		if isSeamShown then
			local reach = name.Width * (0.6 + SPLIT.SEAM_REACH * decelerate(u))
			seam.Position = UDim2.fromOffset(shook.X, name.BaseY + name.Size / 2 + shook.Y)
			seam.Size = UDim2.fromOffset(stepped(reach, 1), math.max(1, stepped(SPLIT.SEAM_PX * (1 - u), 1)))
			seam.BackgroundTransparency = stepped(u * u, ALPHA_STEP)
		end

		if out then
			roleOut(state, out, SPLIT.OUT_SECONDS)
		else
			roleIn(state, age, SPLIT.ROLE_AT, SPLIT.ROLE_STAGGER, SPLIT.ROLE_IN, SPLIT.ROLE_RISE)
		end
		stepBars(state, age, SPLIT.ROLE_AT, out, SPLIT.OUT_SECONDS)
	end,
}

function NameCard.new(look: string, zIndex: number?, centreY: number?): TCard
	local base = zIndex or 1
	-- Measured long before the card shows, so its letters never move as it lands.
	TypedLine.Warm(FONT)
	local lookKind = LOOKS[look] or LOOKS.Impact
	local rowsOf = LOOK_ROWS[look] or LOOK_ROWS.Impact
	local verbatimName = table.clone(rowsOf.Name)
	verbatimName.IsVerbatim = true

	local root = frame("NameCard", base, nil)
	root.Visible = false
	local card = frame("Card", base, root)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, centreY or 0.68)
	card.Size = UDim2.fromOffset(0, 0)
	local fit = Instance.new("UIScale")
	fit.Parent = card

	local state: TState? = nil
	local drawnHeight = -1
	local isShown = false

	-- The rows' resting places under the card's middle (the name's face), the name fitted to MAX_WIDTH.
	local function lay()
		local current = state
		if not current then return end
		local nameRow, roleRow = current.Name, current.Role
		local fitScale = math.min(1, Tune.MAX_WIDTH / math.max(nameRow.Width, 1))
		nameRow.BaseY = -nameRow.Size / 2
		roleRow.BaseY = nameRow.Size / 2 * fitScale + nameRow.Deep + Tune.ROLE_GAP
		nameRow.DrawnOffset = Vector2.new(math.huge, 0)
		roleRow.DrawnOffset = Vector2.new(math.huge, 0)
		placeRow(nameRow, Vector2.zero, fitScale)
		placeRow(roleRow, Vector2.zero, 1)
	end

	local made: TCard
	made = {
		Root = root,
		OutSeconds = lookKind.OutSeconds,
		Set = function(nameText: string, roleText: string, color: Color3, isNameVerbatim: boolean?)
			for _, child in card:GetChildren() do
				if not child:IsA("UIScale") then child:Destroy() end
			end
			-- The name in front of the line: a look may slide the line out from under it.
			local nameOptions = if isNameVerbatim then verbatimName else rowsOf.Name
			local nameRow = buildRow(card, string.upper(nameText), Tune.NAME_SIZE, 0, color, base + 16, nameOptions)
			local roleRow = buildRow(
				card,
				string.upper(roleText),
				Tune.ROLE_SIZE,
				Tune.ROLE_SIZE * Tune.ROLE_TRACK,
				color,
				base + 6,
				rowsOf.Role
			)
			layRow(nameRow)
			layRow(roleRow)
			state = {
				Card = card,
				Name = nameRow,
				Role = roleRow,
				Color = color,
				ZIndex = base + 2,
				Pose = newPose(),
				Bars = {},
				DrawnBar = -1,
				Sparks = {},
				Seam = nil,
				IsSeamShown = false,
			}
			lay()
			lookKind.Build(state :: TState)
		end,
		Step = function(age: number, out: number?)
			local current = state
			local shown = current ~= nil and age >= 0 and not (out and out > lookKind.OutSeconds)
			if shown ~= isShown then
				isShown = shown
				root.Visible = shown
			end
			if not shown or not current then return end

			local size = root.AbsoluteSize
			if size.Y ~= drawnHeight and size.Y > 0 then
				drawnHeight = size.Y
				fit.Scale = size.Y / Theme.DESIGN_HEIGHT
			end
			-- Laid out again once the letters are measured.
			if not (current.Name.IsMeasured and current.Role.IsMeasured) then
				layRow(current.Name)
				layRow(current.Role)
				lay()
			end
			lookKind.Step(current, age, out)
		end,
		Destroy = function()
			root:Destroy()
		end,
	}

	return made
end

return NameCard
