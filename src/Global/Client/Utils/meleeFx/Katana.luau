-- The Katana as it is seen. A cut is one thin blade of light, the Knight Sword's stroke in white and violet with a soft light round
-- it: it is laid as the blade crosses, leaves the blade and flies out to its reach, each of the five at an angle of its own, and breaks up into voxels there.
-- What it went through keeps its mark: a thin line of light lying across the body at that cut's angle, riding it. The finish:
-- as the blade goes to the hip every mark draws in to a hair, and in the frame the draw lands all of them open at once,
-- white, twice as long, and burst.
-- Templates: Effects.KatanaFx (make_kit.py); one the place lacks is skipped. What is drawn reaches where MeleeRules/Katana deals.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local burstLayers = require(script.Parent.Parent.burstLayers)
local fxBudget = require(script.Parent.Parent.fxBudget)
local fxLater = require(script.Parent.Parent.fxLater)
local kitLayers = require(script.Parent.Parent.kitLayers)
local meleeStroke = require(script.Parent.Parent.meleeStroke)
local Rule = require(ReplicatedStorage.GlobalShared.Core.MeleeRules.Katana)

local katanaFx = {}

local KIT = "KatanaFx"
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local RuleTune = Rule.Tune

local Tune = table.freeze({
	-- The slash: the places it is laid through, how long before the blow the blade begins to lay it and how long it takes across, where it is laid
	-- (studs from the feet), how far its ends hang back, how long it holds its breadth after the blow and how long it goes on.
	POINTS = 9,
	LEAD = 0.03,
	CROSS = 0.045,
	LAID_AT = 5.8,
	HANG = 1.4,
	HOLD = 0.085,
	LIFE = 0.2,
	-- Past its reach it only drifts.
	DRIFT = 6,
	WIDTH = 0.5,
	-- The soft light round a slash and round a mark: this many times as wide, and no narrower (studs). Not on Low.
	GLOW = 4.2,
	MARK_GLOW = 6.5,
	-- The finish's lines are many and white: less round each, or they are one white cloud.
	LINE_GLOW = 3.6,
	-- How far a mark stands off its body's middle toward the eye.
	MARK_OUT = 1.8,
	GLOW_TIER = 0.5,
	GLOW_BEHIND = 0.35,
	FLASH_WIDER = 1.4,
	-- First person: this near the eye it is this much thinner, whole again at its reach.
	CLOSE_WIDTH = 0.4,
	-- It is drawn on the eye's side of the crowd it goes through, no further than this past its holder: the same line on the
	-- screen, or a cut through three rows would be seen only over their heads.
	BEFORE = 2.4,
	CLOSE_BEFORE = 1.1,
	-- Where it breaks up, how many places along it, and when after the blow.
	SHEDS = 6,
	SHED_AT = 0.09,
	-- Marks: the most bodies shown marked, a mark's length and width, and how it opens as it is cut: this much longer and wider,
	-- settling over MARK_SETTLE.
	BODIES = 26,
	GIVES_WAY = 0.5,
	-- On a big body they are as much bigger, up to this.
	BIGGEST = 3.5,
	MARK_LONG = 3.3,
	MARK_WIDE = 0.1,
	MARK_OPEN = 1.5,
	MARK_WIDER = 2.2,
	-- Nearer the eye than this a mark is thinner by as much, down to MARK_CLOSE of itself.
	MARK_NEAR = 12,
	MARK_CLOSE = 0.36,
	MARK_SETTLE = 0.16,
	MARK_FADE = 0.4,
	-- A killed body's mark hangs this long where it fell.
	MARK_DEAD = 0.12,
	-- The finish: when after its press the marks draw in and how thin; then each a line this long (of a mark) and wide,
	-- how long it stands, and when it is gone.
	DRAW_IN = 0.06,
	DRAW_SECONDS = 0.1,
	HAIR = 0.4,
	LINE_LONG = 1.8,
	LINE_WIDE = 0.12,
	FLASH_HOLD = 0.05,
	FLASH_GONE = 0.19,
	-- Voxels a blow of the finish throws off all the bodies together, the fewest and most off one.
	BURST_ALL = 150,
	BURST_ONE = NumberRange.new(2, 9),
	LIGHT = 0.35,
	LIGHT_RANGE = 26,
	LIGHT_SECONDS = 0.16,
	-- Bodies a cut meets past which each throws less, and nothing.
	FEWER = 8,
	NONE = 22,
	-- First person's bursts: their size, and how many of the finish's voxels.
	CLOSE_BURST = 0.5,
	CLOSE_SHARE = 0.6,
})

-- Each cut in its own plane: how high its left and right ends are over the feet, which way it goes (1 to the left), how far
-- either side of the way it is laid (degrees), and the angle of the mark it leaves (degrees, up to the right).
type TLook = { Left: number, Right: number, Side: number, Half: number, End: number, Angle: number }
local LOOKS: { [string]: TLook } = table.freeze({
	Fall = { Left = 1.3, Right = 6.4, Side = 1, Half = 64, End = 40, Angle = 36 },
	Rise = { Left = 1, Right = 8.6, Side = -1, Half = 60, End = 39, Angle = 68 },
	Left = { Left = 3.2, Right = 2.9, Side = 1, Half = 66, End = 41, Angle = 3 },
	Right = { Left = 6.4, Right = 1.3, Side = -1, Half = 64, End = 40, Angle = -36 },
	Lift = { Left = 8.6, Right = 1, Side = 1, Half = 60, End = 39, Angle = -68 },
	Flash = { Left = 2.5, Right = 3.5, Side = -1, Half = 84, End = 61, Angle = 8 },
})

-- What a slash cools through, by seconds since the blow, as the Knight Sword's stroke does; and the light round it.
local COOLS_AT = table.freeze({ -1, 0.03, 0.065, 0.105, 0.15 })
local function flat(r: number, g: number, b: number): ColorSequence
	return ColorSequence.new(Color3.fromRGB(r, g, b))
end
local COLORS = table.freeze({
	flat(255, 255, 255),
	flat(226, 212, 255),
	flat(176, 140, 255),
	flat(112, 66, 226),
	flat(60, 28, 136),
})
local GLOWS =
	table.freeze({ flat(170, 120, 255), flat(150, 96, 255), flat(118, 60, 240), flat(80, 34, 184), flat(46, 22, 110) })
-- A mark as it is cut, and as it stays; the finish's lines as they stand and as they close.
local OPEN_COLOR, MARK_COLOR = flat(255, 255, 255), flat(238, 228, 255)
local MARK_GLOW = flat(132, 74, 255)
-- White in their hearts alone: fifteen white lines over three bodies are one white cloud.
local function hearted(heart: Color3, line: Color3): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, line),
		ColorSequenceKeypoint.new(0.4, line),
		ColorSequenceKeypoint.new(0.5, heart),
		ColorSequenceKeypoint.new(0.6, line),
		ColorSequenceKeypoint.new(1, line),
	})
end
local LINE_COLORS = table.freeze({
	hearted(Color3.fromRGB(255, 255, 255), Color3.fromRGB(126, 70, 250)),
	hearted(Color3.fromRGB(226, 212, 255), Color3.fromRGB(100, 50, 226)),
	flat(80, 36, 190),
})

local MIDDLE = (Tune.POINTS + 1) / 2

local kit = kitLayers.New({})
local random = Random.new()

type TSlash = {
	Blade: meleeStroke.TStrip,
	-- The soft light round it (none on Low), laid a little further from the eye: at one depth with the blade, it lay now over it
	-- and now under.
	Glow: meleeStroke.TStrip?,
	-- The step of COLORS it is on.
	Step: number,
	Look: TLook,
	IsFlash: boolean,
	-- The blow's time on this instance's clock; where it was dealt from, once it has been.
	HitAt: number,
	Feet: Vector3?,
	Way: Vector3,
}
-- A marked body: one unseen part facing the eye carries its lines, so it costs one write a frame.
type TMarked = {
	Id: any,
	Part: BasePart,
	Beams: { Beam },
	Glows: { Beam },
	Starts: { Attachment },
	Stops: { Attachment },
	Angles: { number },
	Offs: { Vector2 },
	BornAt: { number },
	Count: number,
	At: Vector3,
	-- Its body's breadth (1 a common one), and how far over the place it is told by its marks lie.
	Big: number,
	Over: number,
	Until: number,
	Step: number,
	IsSettled: { boolean },
	-- Set when it is cut again (the finish), or died: it only plays out from there.
	OpenedAt: number?,
	DiedAt: number?,
}
export type TFx = {
	On: any,
	Clock: number,
	Slashes: { TSlash },
	SpareSlashes: { TSlash },
	Marks: { [any]: TMarked },
	-- Cut again: no longer a body's.
	Leaving: { TMarked },
	SpareMarks: { TMarked },
	MarkedCount: number,
	-- When the finish was pressed: the marks draw in from there.
	DrawnAt: number,
	Laters: fxLater.TCalls,
	Light: PointLight?,
	LightAt: Attachment?,
	LitAt: number,
}

local function template(name: string): Instance?
	local folder = kit.Templates
	if not folder or not folder.Parent then
		local effects = ReplicatedStorage:FindFirstChild("Effects")
		folder = if effects then effects:FindFirstChild(KIT) else nil
		kit.Templates = folder
	end
	return if folder then folder:FindFirstChild(name) else nil
end

local function burst(name: string, counts: { [string]: number }, at: Vector3, up: Vector3, size: number)
	if not template(name) then return end
	local layers = kitLayers.PlaceSized(kit, name, size, at, up)
	for layer, count in counts do
		burstLayers.Emit(layers, layer, count)
	end
end

local function sizeOf(self: TFx): number
	return if self.On.IsClose then Tune.CLOSE_BURST else 1
end

-- ================================================================ The slash

local function glowOf(name: string): Beam?
	local source = if fxBudget.Share() > Tune.GLOW_TIER then template(name) else nil
	return if source and source:IsA("Beam") then source else nil
end

local function newSlash(): TSlash?
	local source = template("Slash")
	if not source or not source:IsA("Beam") then return nil end
	local soft = glowOf("SlashGlow")
	return {
		Blade = meleeStroke.New(source, meleeStroke.PICTURES.Slash, "KatanaSlash"),
		Glow = if soft then meleeStroke.New(soft, meleeStroke.PICTURES.SlashGlow, "KatanaSlash") else nil,
		Step = 0,
		Look = LOOKS.Fall,
		IsFlash = false,
		HitAt = 0,
		Feet = nil,
		Way = -Vector3.zAxis,
	}
end

local function hideSlash(slash: TSlash)
	meleeStroke.Show(slash.Blade, false)
	if slash.Glow then meleeStroke.Show(slash.Glow, false) end
end

-- A place on the slash: `u` -1 its left end to 1 its right, `out` studs from the feet.
local function onSlash(look: TLook, feet: Vector3, way: Vector3, u: number, out: number): Vector3
	local right = Vector3.new(-way.Z, 0, way.X)
	local along = math.clamp((out - Tune.LAID_AT) / (RuleTune.SLASH_REACH - Tune.LAID_AT), 0, 1)
	local bearing = math.rad(look.Half + (look.End - look.Half) * along) * u
	local high = (look.Left + look.Right) / 2 + (look.Right - look.Left) / 2 * u
	return feet + (way * math.cos(bearing) + right * math.sin(bearing)) * out + UP * high
end

-- From the slash's tail to its front.
local places = table.create(Tune.POINTS, Vector3.zero)

local function behind(at: Vector3, eye: Vector3): Vector3
	return at + (at - eye).Unit * Tune.GLOW_BEHIND
end

local function lay(slash: TSlash, eye: Vector3, wideTail: number, wideFront: number)
	local a, b, c, d = meleeStroke.Fit(places, Tune.POINTS)
	meleeStroke.Put(slash.Blade, a, b, c, d, wideTail, wideFront)
	local glow = slash.Glow
	if not glow then return end
	meleeStroke.Put(
		glow,
		behind(a, eye),
		behind(b, eye),
		behind(c, eye),
		behind(d, eye),
		wideTail * Tune.GLOW,
		wideFront * Tune.GLOW
	)
end

-- True once it is over.
local function stepSlash(self: TFx, slash: TSlash, feet: Vector3, way: Vector3): boolean
	local since = self.Clock - slash.HitAt
	if since < -Tune.LEAD then return false end
	if since >= Tune.LIFE then
		hideSlash(slash)
		return true
	end
	local look = slash.Look
	feet, way = slash.Feet or feet, if slash.Feet then slash.Way else way
	-- How far across it is laid.
	local laid = math.min((since + Tune.LEAD) / Tune.CROSS, 1)
	if laid <= 0 then return false end
	local area = self.On.Gun and self.On.Gun.AreaScale or 1
	local reach = RuleTune.SLASH_REACH * area
	local out = Tune.LAID_AT + math.max(since, 0) * RuleTune.SLASH_SPEED
	if out > reach then out = reach + (out - reach) / RuleTune.SLASH_SPEED * Tune.DRIFT end
	local thin = 1 - math.clamp((since - Tune.HOLD) / (Tune.LIFE - Tune.HOLD), 0, 1)
	local step = #COOLS_AT
	while since < COOLS_AT[step] do
		step -= 1
	end
	local wide = if slash.IsFlash then Tune.FLASH_WIDER else 1
	local eye = Workspace.CurrentCamera.CFrame.Position
	local furthest = (feet + UP * 2.5 - eye).Magnitude + (if self.On.IsClose then Tune.CLOSE_BEFORE else Tune.BEFORE)
	if self.On.IsClose then
		wide *= Tune.CLOSE_WIDTH + (1 - Tune.CLOSE_WIDTH) * math.clamp(
			(out - Tune.LAID_AT) / (reach - Tune.LAID_AT),
			0,
			1
		)
	end

	local nearTail, nearMiddle, nearFront = 1, 1, 1
	for index = 1, Tune.POINTS do
		-- -1 at the side the cut comes from, 1 at the other: a cut to the left starts at the right end.
		local at = -((index - 1) / (Tune.POINTS - 1) * laid * 2 - 1) * look.Side
		local hang = Tune.HANG * at * at * math.clamp(since / 0.05, 0, 1)
		local place = onSlash(look, feet, way, at, math.max(out - hang, 3))
		local near = math.min(furthest / (place - eye).Magnitude, 1)
		places[index] = eye:Lerp(place, near)
		if index == 1 then nearTail = near end
		if index == MIDDLE then nearMiddle = near end
		nearFront = near
	end
	-- Its tail, its thickest and its point are its picture's; the shorter it is still, the thinner.
	wide *= Tune.WIDTH * math.sqrt(thin) * laid ^ 0.6
	local tail, front = meleeStroke.Ends(nearTail, nearMiddle, nearFront)
	lay(slash, eye, tail * wide, front * wide)
	if slash.Step ~= step then
		slash.Step = step
		meleeStroke.Paint(slash.Blade, COLORS[step])
		if slash.Glow then meleeStroke.Paint(slash.Glow, GLOWS[step]) end
	end
	return false
end

-- The slash ends as voxels along itself.
local function shed(look: TLook, feet: Vector3, way: Vector3, isFlash: boolean)
	local count = if isFlash then Tune.SHEDS + 4 else Tune.SHEDS
	for index = 1, count do
		local u = ((index - 0.5 + random:NextNumber(-0.3, 0.3)) / count * 2 - 1) * 0.86
		local at = onSlash(look, feet, way, u, RuleTune.SLASH_REACH - Tune.HANG * u * u)
		local right = Vector3.new(-way.Z, 0, way.X)
		local on = way - right * look.Side * 0.6
		burst("Shed", { Pixels = if index % 2 == 0 then 2 else 1, Shade = index % 2 }, at, on, 1)
	end
end

-- ================================================================ Marks

local function newMarked(): TMarked?
	local source = template("Mark")
	if not source or not source:IsA("Beam") then return nil end
	local part = Instance.new("Part")
	part.Name = "KatanaMark"
	part.Size = Vector3.one * 0.05
	part.Transparency = 1
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	local beams, glows, starts, stops = {}, {}, {}, {}
	local soft = glowOf("MarkGlow")
	for index = 1, RuleTune.MARKS do
		local start, stop = Instance.new("Attachment"), Instance.new("Attachment")
		start.Parent, stop.Parent = part, part
		local beam = source:Clone()
		beam.Attachment0, beam.Attachment1 = start, stop
		beam.Parent = part
		beams[index], starts[index], stops[index] = beam, start, stop
		if soft then
			local glow = soft:Clone()
			glow.Attachment0, glow.Attachment1 = start, stop
			glow.Color = MARK_GLOW
			glow.Parent = part
			glows[index] = glow
		end
	end
	part.Parent = Workspace
	local marked: TMarked = {
		Id = nil,
		Part = part,
		Beams = beams,
		Glows = glows,
		Starts = starts,
		Stops = stops,
		Angles = table.create(RuleTune.MARKS, 0),
		Offs = table.create(RuleTune.MARKS, Vector2.zero),
		BornAt = table.create(RuleTune.MARKS, 0),
		Count = 0,
		At = Vector3.zero,
		Big = 1,
		Over = 0,
		Until = 0,
		Step = 0,
		IsSettled = table.create(RuleTune.MARKS, false),
		OpenedAt = nil,
		DiedAt = nil,
	}
	return marked
end

local function showMark(marked: TMarked, index: number, isShown: boolean)
	marked.Beams[index].Enabled = isShown
	local glow = marked.Glows[index]
	if glow then glow.Enabled = isShown end
end

local function putAway(self: TFx, marked: TMarked)
	for index = 1, marked.Count do
		showMark(marked, index, false)
	end
	marked.Count, marked.OpenedAt, marked.DiedAt, marked.Id = 0, nil, nil, nil
	self.SpareMarks[#self.SpareMarks + 1] = marked
	self.MarkedCount -= 1
end

local function takeMarked(self: TFx, id: any, at: Vector3): TMarked?
	if self.MarkedCount >= math.max(math.floor(Tune.BODIES * math.min(fxBudget.Share(), 1)), 6) then
		-- The one cut longest ago gives way (a body walked past): never one cut in this same swing.
		local oldest: TMarked? = nil
		for _, marked in self.Marks do
			if not oldest or marked.Until < oldest.Until then oldest = marked end
		end
		if not oldest or oldest.Until > self.Clock + RuleTune.MARK_SECONDS - Tune.GIVES_WAY then return nil end
		self.Marks[oldest.Id] = nil
		putAway(self, oldest)
	end
	local marked = table.remove(self.SpareMarks) or newMarked()
	if not marked then return nil end
	marked.Id, marked.At = id, at
	self.MarkedCount += 1
	return marked
end

local function addMark(self: TFx, id: any, at: Vector3, angle: number, radius: number)
	local marked = self.Marks[id]
	if not marked then
		marked = takeMarked(self, id, at)
		if not marked then return end
		self.Marks[id] = marked
		marked.Big = math.clamp(radius, 1, Tune.BIGGEST)
		local where = self.On.Where(id)
		marked.Over = if where then at.Y - where.Y else 0
	end
	marked.Until = self.Clock + RuleTune.MARK_SECONDS
	-- A sixth takes the oldest's place.
	local index = marked.Count + 1
	if index > RuleTune.MARKS then
		index = 1
		for other = 2, RuleTune.MARKS do
			if marked.BornAt[other] < marked.BornAt[index] then index = other end
		end
	else
		marked.Count = index
	end
	marked.Angles[index] = math.rad(angle + random:NextNumber(-5, 5))
	marked.Offs[index] = Vector2.new(random:NextNumber(-0.25, 0.25), random:NextNumber(-0.7, 0.6))
	marked.BornAt[index] = self.Clock
	marked.IsSettled[index] = false
	local beam = marked.Beams[index]
	beam.Color = OPEN_COLOR
	showMark(marked, index, true)
end

local function layMark(marked: TMarked, index: number, long: number, wide: number)
	local angle, off = marked.Angles[index], marked.Offs[index]
	wide *= math.clamp(
		(marked.At - Workspace.CurrentCamera.CFrame.Position).Magnitude / Tune.MARK_NEAR,
		Tune.MARK_CLOSE,
		1
	)
	local big = marked.Big
	local along = Vector3.new(math.cos(angle), math.sin(angle), 0) * (long * big / 2)
	local middle = Vector3.new(off.X, off.Y, 0) * big
	wide *= math.sqrt(big)
	marked.Starts[index].Position, marked.Stops[index].Position = middle - along, middle + along
	marked.Beams[index].Width0, marked.Beams[index].Width1 = wide, wide
	local glow = marked.Glows[index]
	if glow then
		local round = wide * (if marked.OpenedAt then Tune.LINE_GLOW else Tune.MARK_GLOW)
		glow.Width0, glow.Width1 = round, round
	end
end

-- True once nothing of it is left.
local function stepMarked(self: TFx, marked: TMarked, facing: CFrame): boolean
	local now = self.Clock
	if not marked.OpenedAt and not marked.DiedAt then
		local at = self.On.Where(marked.Id)
		if at then
			marked.At = at + UP * marked.Over
			if marked.Big > 1 then
				-- Out of its chest, toward the eye.
				local toward = (Workspace.CurrentCamera.CFrame.Position - at) * FLAT
				if toward.Magnitude > 0.1 then
					marked.At += toward.Unit * (marked.Big - 1) * 0.8
				end
			end
		else
			marked.DiedAt = now
		end
	end
	-- Out of the body, on the straight way to the eye: a Beam's own ZOffset moved a line off its light.
	local toEye = Workspace.CurrentCamera.CFrame.Position - marked.At
	marked.Part.CFrame = facing + marked.At + toEye.Unit * math.min(Tune.MARK_OUT, toEye.Magnitude * 0.5)
	local opened, died = marked.OpenedAt, marked.DiedAt
	if opened then
		local age = now - opened
		if age >= Tune.FLASH_GONE then return true end
		local left = 1 - math.clamp((age - Tune.FLASH_HOLD) / (Tune.FLASH_GONE - Tune.FLASH_HOLD), 0, 1)
		-- A violet line each, white in its heart, for the frames they stand; then it closes on its middle, cooling.
		local long = Tune.MARK_LONG
			* Tune.LINE_LONG
			* marked.Big ^ -0.4
			* (if left > 0 then 0.15 + 0.85 * left * left else 0)
		for index = 1, marked.Count do
			layMark(marked, index, long, Tune.LINE_WIDE * (0.4 + 0.6 * left))
		end
		local step = if age < Tune.FLASH_HOLD then 1 elseif left > 0.55 then 2 else 3
		if marked.Step ~= step then
			marked.Step = step
			for index = 1, marked.Count do
				marked.Beams[index].Color = LINE_COLORS[step]
			end
		end
		return false
	end
	if (died and now - died >= Tune.MARK_DEAD) or now >= marked.Until then return true end
	local share = if died then 1 - (now - died) / Tune.MARK_DEAD else math.min((marked.Until - now) / Tune.MARK_FADE, 1)
	-- Held in: the finish is coming.
	local drawn = math.clamp((now - self.DrawnAt - Tune.DRAW_IN) / Tune.DRAW_SECONDS, 0, 1)
	share *= 1 - (1 - Tune.HAIR) * drawn
	for index = 1, marked.Count do
		local age = now - marked.BornAt[index]
		-- Settled and nothing changing: it lies as it was laid.
		if marked.IsSettled[index] and share >= 1 then continue end
		local open = 1 - math.clamp(age / Tune.MARK_SETTLE, 0, 1)
		open *= open
		if open <= 0 and not marked.IsSettled[index] then
			marked.IsSettled[index] = true
			marked.Beams[index].Color = MARK_COLOR
		end
		layMark(
			marked,
			index,
			Tune.MARK_LONG * (1 + (Tune.MARK_OPEN - 1) * open),
			Tune.MARK_WIDE * (1 + (Tune.MARK_WIDER - 1) * open) * share
		)
	end
	return false
end

-- Every mark there is, all in this frame: a line each, and FLASH_HOLD later, all in one frame again, what they throw.
local function openAll(self: TFx, feet: Vector3): boolean
	local opened: { TMarked } = {}
	for id, marked in self.Marks do
		if ((marked.At - feet) * FLAT).Magnitude > RuleTune.MARK_REACH then continue end
		opened[#opened + 1] = marked
		self.Leaving[#self.Leaving + 1] = marked
		self.Marks[id] = nil
		marked.OpenedAt, marked.Step = self.Clock, 0
	end
	local bodies = #opened
	if bodies == 0 then return false end
	local all = Tune.BURST_ALL * (if self.On.IsClose then Tune.CLOSE_SHARE else 1)
	local each = math.clamp(math.floor(all / bodies), Tune.BURST_ONE.Min, Tune.BURST_ONE.Max)
	fxLater.Add(self.Laters, self.Clock + Tune.FLASH_HOLD, function()
		local camera = Workspace.CurrentCamera.CFrame
		local size = sizeOf(self)
		for _, marked in opened do
			local angle = marked.Angles[math.max(marked.Count, 1)]
			local along = camera.RightVector * math.cos(angle) + camera.UpVector * math.sin(angle)
			-- More for more marks.
			local thrown = math.max(math.round(each * (0.5 + 0.1 * marked.Count)), 1)
			burst("Burst", {
				Rays = if bodies <= 12 then 4 else 2,
				Glints = if bodies <= 12 then 3 else 1,
				Sparks = if bodies <= 12 then 3 else 1,
				Pixels = math.ceil(thrown * 0.6),
				Shade = math.ceil(thrown * 0.4),
			}, marked.At, along, size * math.sqrt(marked.Big))
		end
	end)
	return true
end

-- ================================================================ What the weapon tells it

function katanaFx.New(on: any): TFx
	return {
		On = on,
		Clock = 0,
		Slashes = {},
		SpareSlashes = {},
		Marks = {},
		Leaving = {},
		SpareMarks = {},
		MarkedCount = 0,
		DrawnAt = math.huge,
		Laters = {},
		Light = nil,
		LightAt = nil,
		LitAt = -math.huge,
	}
end

local function lit(self: TFx, at: Vector3)
	local holder = self.LightAt or Instance.new("Attachment")
	local light = self.Light or Instance.new("PointLight")
	if not self.Light then
		holder.Name = "KatanaLight"
		holder.Parent = Workspace.Terrain
		light.Shadows, light.Range, light.Color = false, Tune.LIGHT_RANGE, Color3.fromRGB(150, 122, 255)
		light.Parent = holder
		self.Light, self.LightAt = light, holder
	end
	holder.WorldPosition = at
	light.Enabled = true
	self.LitAt = self.Clock
end

function katanaFx.Swing(self: TFx, swing: { Kind: string, Count: number, Feet: Vector3, Way: Vector3 })
	local look = LOOKS[swing.Kind]
	if not look then return end
	local slash = table.remove(self.SpareSlashes) or newSlash()
	if slash then
		slash.Look, slash.IsFlash = look, swing.Kind == "Flash"
		slash.HitAt, slash.Feet = self.Clock + Rule.HitAfter(swing.Kind), nil
		self.Slashes[#self.Slashes + 1] = slash
	end
	if swing.Kind ~= "Flash" then return end
	self.DrawnAt = self.Clock
	fxLater.Add(self.Laters, self.Clock + 0.085, function()
		-- The guard meets the hip.
		if not self.On.IsClose then burst("Glint", { Core = 1, Rays = 5 }, self.On.Host.Position, UP, 1) end
	end)
end

function katanaFx.Blow(self: TFx, blow: { Kind: string, Feet: Vector3, Way: Vector3, HasBody: boolean })
	local look = LOOKS[blow.Kind]
	if not look then return end
	local isFlash = blow.Kind == "Flash"
	local feet, way = blow.Feet, blow.Way
	for _, slash in self.Slashes do
		-- The oldest still on the blade.
		if slash.Feet then continue end
		slash.Feet, slash.Way, slash.HitAt = feet, way, self.Clock
		break
	end
	fxLater.Add(self.Laters, self.Clock + Tune.SHED_AT, function()
		shed(look, feet, way, isFlash)
	end)
	if not isFlash then return end

	self.DrawnAt = math.huge
	if openAll(self, feet) then self.On.Sound("Marks") end
	local right = Vector3.new(-way.Z, 0, way.X)
	for index = -3, 3 do
		local bearing = math.rad(index * 22)
		local out = way * math.cos(bearing) + right * math.sin(bearing)
		burst("Dust", { Puffs = 1 }, feet + out * 3.5 + UP * 0.2, out, 1)
	end
	lit(self, feet + way * 9 + UP * 4)
end

-- A body the blade or the slash went through.
function katanaFx.Bite(self: TFx, bite: any)
	local look = LOOKS[bite.Kind]
	if not look then return end
	if bite.Kind ~= "Flash" then addMark(self, bite.Id, bite.At, look.Angle, bite.Radius or 1) end
	-- The finish's own were thrown with their marks.
	if bite.Kind == "Flash" or bite.Index > Tune.NONE then return end
	local toward = Vector3.new(bite.From.X - bite.At.X, 0, bite.From.Z - bite.At.Z)
	toward = if toward.Magnitude > 0.05 then toward.Unit else Vector3.zAxis
	local right = Vector3.new(toward.Z, 0, -toward.X)
	local angle = math.rad(look.Angle)
	local along = (right * math.cos(angle) + UP * math.sin(angle)) * (if look.Side == 1 then -1 else 1)
	local isFew = bite.Index > Tune.FEWER
	burst(
		"Cut",
		{ Pixels = if isFew then 1 else 2, Shade = if isFew then bite.Index % 2 else 1 },
		bite.At + toward * 0.9,
		along - toward * 0.25,
		sizeOf(self) * (if bite.IsKill then 1.25 else 1)
	)
end

function katanaFx.Told(_self: TFx, _code: number, _value: number, _spot: Vector3?) end

function katanaFx.Step(self: TFx, frame: any)
	self.Clock += frame.Dt
	fxLater.Step(self.Laters, self.Clock)
	for index = #self.Slashes, 1, -1 do
		local slash = self.Slashes[index]
		if not stepSlash(self, slash, frame.Feet, frame.Way) then continue end
		table.remove(self.Slashes, index)
		self.SpareSlashes[#self.SpareSlashes + 1] = slash
	end
	if self.MarkedCount > 0 then
		local facing = Workspace.CurrentCamera.CFrame.Rotation
		for id, marked in self.Marks do
			if not stepMarked(self, marked, facing) then continue end
			self.Marks[id] = nil
			putAway(self, marked)
		end
		for index = #self.Leaving, 1, -1 do
			local marked = self.Leaving[index]
			if not stepMarked(self, marked, facing) then continue end
			table.remove(self.Leaving, index)
			putAway(self, marked)
		end
	end
	local light = self.Light
	if light and light.Enabled then
		local left = 1 - (self.Clock - self.LitAt) / Tune.LIGHT_SECONDS
		if left <= 0 then
			light.Enabled = false
		else
			light.Brightness = Tune.LIGHT * left
		end
	end
end

function katanaFx.Destroy(self: TFx)
	for _, list in { self.Slashes, self.SpareSlashes } do
		for _, slash in list do
			meleeStroke.Drop(slash.Blade)
			if slash.Glow then meleeStroke.Drop(slash.Glow) end
		end
	end
	for _, marked in self.Marks do
		marked.Part:Destroy()
	end
	for _, list in { self.Leaving, self.SpareMarks } do
		for _, marked in list do
			marked.Part:Destroy()
		end
	end
	if self.LightAt then self.LightAt:Destroy() end
end

-- The frame's last burst is behind it, whoever's: once a frame after every holder's Step.
function katanaFx.EndFrame(timeScale: number)
	kitLayers.SetTimeScale(kit, timeScale)
	kitLayers.EndFrame(kit)
end

return table.freeze(katanaFx)
