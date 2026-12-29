-- The violet light that holds the shattered giant's pieces: lightning between each two of them, off their near sides, that never lies still: it
-- strikes again and again along another way, thick at the core and thin at its far end. Pulled it draws thin, straight and pale and strikes faster, goes
-- out and catches again; past what it can bear it snaps, and both halves whip back to what they hang from. A strand that joins runs out from
-- one side, feels for the other and catches. Two Beams a strand (the light, and its haze), their ends written each frame and their way only as it
-- strikes. Its owner's bones are read once a frame; on Low only every other strand is drawn, the ones to the core first.
local Workspace = game:GetService("Workspace")
local coreGiantLayers = require(script.Parent.coreGiantLayers)
local dinoFx = require(script.Parent.dinoFx)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)

local shatteredBinds = {}

local UP = Vector3.yAxis

-- Assets/effects/core/shatteredfx/textures: three takes of one bolt, 3 studs across, repeating along 8, and the soft light round each.
shatteredBinds.IMAGES = {
	Bolt1 = "rbxassetid://124847938815930",
	Bolt2 = "rbxassetid://104389520735735",
	Bolt3 = "rbxassetid://70906573285208",
	Haze1 = "rbxassetid://108391458744414",
	Haze2 = "rbxassetid://102827315055739",
	Haze3 = "rbxassetid://104977970153540",
}

local Tune = table.freeze({
	-- Widths slack and at the breaking point; at the end that is on the core, times ROOT, at the other, times TIP; its haze's, times HAZE.
	WIDE = 2.7,
	THIN = 1.3,
	ROOT = 1.7,
	TIP = 0.8,
	HAZE = 2.3,
	-- It strikes anew after so long, slack and pulled; each time as wide as this share, and off its line by up to SAG of its length.
	STRIKES = NumberRange.new(0.07, 0.16),
	STRIKES_TAUT = NumberRange.new(0.035, 0.08),
	OWN = NumberRange.new(0.6, 1.25),
	SAG = 0.2,
	-- An end that moved less than this is not laid again.
	STILL = 0.12,
	-- Pulled to the end, one strike in this many finds nothing: dark for that long, and it catches again.
	MISSES = 0.24,
	-- It is taut at this many times its length at rest, and may stretch this much further.
	TAUT = 1.35,
	SNAPS = 2.6,
	-- Joining: out in this long, its end feeling about; a snapped half back in this long.
	JOINS = 0.16,
	WHIPS = 0.24,
	-- Sparks off so many of its ends a frame (Spark).
	SPARKS = 4,
	STEP = 0.05,
	MOST = 26,
	-- And so many beams in all.
	BEAMS = 54,
})

export type TSpot = { Bone: string, Offset: Vector3 }
export type TPair = { A: TSpot, B: TSpot, Rest: number }
type TEnd = { Host: Attachment, Bone: string, Offset: Vector3 }
type TState = "Off" | "Joins" | "Holds" | "Snapped"
type TLink = {
	A: TEnd,
	B: TEnd,
	Deep: Beam,
	Thread: Beam,
	Rest: number,
	State: TState,
	From: number,
	Phase: number,
	-- When it strikes next, and the way of this strike off its line where it leaves and where it comes in (studs a stud of its length).
	StrikesAt: number,
	Take: number,
	Own: number,
	Bow: Vector3,
	Bow2: Vector3,
	IsMissed: boolean,
	-- Last written.
	Wide: number,
	Shade: number,
	-- Where it broke, and which way each half was flung.
	Broke: Vector3,
	-- How many of its beams are lit.
	Lit: number,
	-- Where its ends were, and its bow, when it was last laid.
	LaidA: Vector3,
	LaidB: Vector3,
	LaidBow: Vector3,
	Kick: Vector3,
	-- Which is flying back where (Snapped): the two halves use its two beams.
	IsFirst: boolean,
	Pulled: number,
}

-- One body's strands ("Body", or what else is held so: the bars of a cage): whose bones, how hard all of it is worked besides its own stretch (0 to 1),
-- how lit, and how many times its length at rest a strand bears.
type TGroup = {
	Links: { TLink },
	BoneOf: (name: string) -> CFrame?,
	Strained: number,
	Bright: number,
	Snaps: number,
	SparksOwed: { { At: Vector3, Way: Vector3, IsBroken: boolean } },
}

local groups: { [string]: TGroup } = {}
local carrier: Part? = nil
local clock = 0
local random = Random.new()

local LIGHT, STRAINED = Color3.fromRGB(226, 190, 255), Color3.fromRGB(255, 240, 255)
local SHADES: { ColorSequence } = {}
for step = 0, 6 do
	SHADES[step] = ColorSequence.new(LIGHT:Lerp(STRAINED, step / 6))
end

local function newBeam(name: string, a: Attachment, b: Attachment, host: Instance): Beam
	local beam = Instance.new("Beam")
	beam.Name = name
	beam.Attachment0, beam.Attachment1 = a, b
	beam.FaceCamera = true
	beam.LightInfluence = 0
	beam.Segments = 6
	beam.TextureMode = Enum.TextureMode.Wrap
	beam.TextureSpeed = 0
	beam.Enabled = false
	beam.Parent = host
	return beam
end

local function carrierOf(): Part
	local found = carrier
	if found and found.Parent then return found end
	local made = dinoFx.HiddenPart("ShatteredBinds", Vector3.one * 0.2)
	made.CFrame = CFrame.new()
	made.Parent = Workspace.Terrain
	carrier = made
	return made
end

local function newLink(a: TSpot, b: TSpot, rest: number): TLink
	local host = carrierOf()
	local from, to = Instance.new("Attachment"), Instance.new("Attachment")
	from.Parent, to.Parent = host, host
	local deep = newBeam("Haze", from, to, host)
	deep.LightEmission = 0.6
	deep.TextureLength = 8 * Tune.HAZE
	deep.ZOffset = -0.4
	local thread = newBeam("Bolt", from, to, host)
	thread.TextureLength = 8
	thread.LightEmission = 0.75
	thread.Brightness = 2
	thread.ZOffset = 0.6
	return {
		A = { Host = from, Bone = a.Bone, Offset = a.Offset },
		B = { Host = to, Bone = b.Bone, Offset = b.Offset },
		Deep = deep,
		Thread = thread,
		Rest = rest,
		State = "Off",
		From = 0,
		Phase = random:NextNumber(0, 6.28),
		StrikesAt = 0,
		Take = random:NextInteger(1, 3),
		Own = 1,
		Bow = Vector3.zero,
		Bow2 = Vector3.zero,
		IsMissed = false,
		Wide = -1,
		Shade = -1,
		Broke = Vector3.zero,
		Lit = 0,
		LaidA = Vector3.zero,
		LaidB = Vector3.zero,
		LaidBow = Vector3.zero,
		Kick = Vector3.zero,
		IsFirst = true,
		Pulled = 0,
	}
end

local function placeOf(group: TGroup, at: TEnd): Vector3?
	local bone = group.BoneOf(at.Bone)
	return if bone then bone * at.Offset else nil
end

-- Beams of all of them lit now; and how many are left to something else until when.
local lit = 0
local spared, sparedUntil = 0, 0

local function dropGroup(group: TGroup)
	for _, link in group.Links do
		lit -= link.Lit
		link.Deep:Destroy()
		link.Thread:Destroy()
		link.A.Host:Destroy()
		link.B.Host:Destroy()
	end
end

-- `name`'s strands made, none of them there yet: each from a place on one bone to a place on another (in their own frames), with its length at rest.
-- `snaps`: how many times that it bears (nil: his own).
function shatteredBinds.Set(name: string, bones: (name: string) -> CFrame?, list: { TPair }, snaps: number?)
	shatteredBinds.Remove(name)
	local links = {}
	for index, row in list do
		if index > Tune.MOST then break end
		table.insert(links, newLink(row.A, row.B, row.Rest))
	end
	groups[name] =
		{ Links = links, BoneOf = bones, Strained = 0, Bright = 1, Snaps = snaps or Tune.SNAPS, SparksOwed = {} }
end

function shatteredBinds.Remove(name: string)
	local group = groups[name]
	if not group then return end
	groups[name] = nil
	dropGroup(group)
end

local function show(link: TLink, isOn: boolean)
	-- With as many lit as may be, one more goes without its haze.
	lit -= link.Lit
	-- A weak device has none of the haze.
	local isDeep = isOn
		and fxBudget.Share() > 0.4
		and lit <= Tune.BEAMS - 2 - (if clock < sparedUntil then spared else 0)
	link.Lit = (if isOn then 1 else 0) + (if isDeep then 1 else 0)
	lit += link.Lit
	link.Deep.Enabled = isDeep
	link.Thread.Enabled = isOn
end

local function isDrawn(index: number): boolean
	return fxBudget.Share() > 0.4 or index % 2 == 1
end

-- Those of `name` on `bone` (nil: all of them), which `run` is called with.
local function each(name: string, bone: string?, run: (group: TGroup, link: TLink, index: number) -> ())
	local group = groups[name]
	if not group then return end
	for index, link in group.Links do
		if not bone or link.A.Bone == bone or link.B.Bone == bone then run(group, link, index) end
	end
end

-- Those of `bone` (nil: all) run out and catch, one a little after the other.
function shatteredBinds.Join(name: string, bone: string?, spread: number?)
	each(name, bone, function(_, link, index)
		if link.State == "Holds" or link.State == "Joins" or not isDrawn(index) then return end
		link.State = "Joins"
		link.From = clock + random:NextNumber(0, spread or 0.12)
		link.Wide, link.Shade = -1, -1
	end)
end

local function snap(group: TGroup, link: TLink)
	local a, b = placeOf(group, link.A), placeOf(group, link.B)
	link.State = "Snapped"
	link.From = clock
	link.Wide = -1
	if not a or not b then
		show(link, false)
		return
	end
	local middle = a:Lerp(b, random:NextNumber(0.35, 0.65))
	link.Broke = middle
	link.Kick = random:NextUnitVector() * 4
	-- A few a frame: a layer's copies are taken in turn.
	table.insert(group.SparksOwed, { At = middle, Way = b - a, IsBroken = true })
end

-- Those of `bone` (nil: all) snap now.
function shatteredBinds.Snap(name: string, bone: string?)
	each(name, bone, function(group, link)
		if link.State == "Holds" or link.State == "Joins" then snap(group, link) end
	end)
end

-- He works all of them, `share` 0 to 1, whatever their length: thin, pale, shivering.
function shatteredBinds.Strain(name: string, share: number)
	local group = groups[name]
	if group then group.Strained = share end
end

-- How lit all of it is: 0 dark (it holds, and gives no light), 1 his own.
function shatteredBinds.Light(name: string, share: number)
	local group = groups[name]
	if group then group.Bright = share end
end

-- Those of `bone` (nil: all) gone without a sound.
function shatteredBinds.Hide(name: string, bone: string?)
	each(name, bone, function(_, link)
		link.State = "Off"
		show(link, false)
	end)
end

-- For `seconds` as many as `count` beams fewer: something else of his needs them.
function shatteredBinds.Spare(count: number, seconds: number)
	spared, sparedUntil = count, clock + seconds
end

function shatteredBinds.Clear()
	for _, group in groups do
		dropGroup(group)
	end
	table.clear(groups)
end

-- Violet sparks off every one that holds, at the piece it holds, a few a frame.
function shatteredBinds.Spark(name: string)
	each(name, nil, function(group, link)
		local a, b = placeOf(group, link.A), placeOf(group, link.B)
		if link.State ~= "Off" and a and b then
			table.insert(group.SparksOwed, { At = b, Way = b - a, IsBroken = false })
		end
	end)
end

local function widths(link: TLink, wide: number, shade: number)
	wide = math.round(wide / Tune.STEP) * Tune.STEP
	if wide ~= link.Wide then
		link.Wide = wide
		local root = if link.A.Bone == "Heart" then wide * Tune.ROOT else wide
		link.Thread.Width0, link.Thread.Width1 = root, wide * Tune.TIP
		link.Deep.Width0, link.Deep.Width1 = root * Tune.HAZE, wide * Tune.TIP * Tune.HAZE
	end
	if shade ~= link.Shade then
		link.Shade = shade
		link.Thread.Color = SHADES[shade]
	end
end

-- It strikes along another way: which take of it, how wide, how far off its line.
local function strike(link: TLink, pulled: number)
	local range = if pulled > 0.5 then Tune.STRIKES_TAUT else Tune.STRIKES
	link.StrikesAt = clock + random:NextNumber(range.Min, range.Max)
	link.Take = (link.Take + random:NextInteger(0, 1)) % 3 + 1
	link.Own = random:NextNumber(Tune.OWN.Min, Tune.OWN.Max)
	local off = Tune.SAG * (1 - 0.8 * pulled)
	link.Bow, link.Bow2 = random:NextUnitVector() * off, random:NextUnitVector() * off
	link.IsMissed = pulled > 0.85 and random:NextNumber() < Tune.MISSES
	link.Thread.Texture = shatteredBinds.IMAGES[`Bolt{link.Take}`]
	link.Deep.Texture = shatteredBinds.IMAGES[`Haze{link.Take}`]
end

-- Laid from `a` to `b`, bowed out by `bow` where it leaves and `bow2` where it comes in, each times `far`.
local function lay(link: TLink, a: Vector3, b: Vector3, bow: Vector3, bow2: Vector3, far: number)
	-- One whose ends hardly moved since it was last laid stays as it is.
	if bow == link.LaidBow and (a - link.LaidA).Magnitude < Tune.STILL and (b - link.LaidB).Magnitude < Tune.STILL then
		return
	end
	local along = b - a
	local long = along.Magnitude
	if long < 0.05 then return end
	link.LaidA, link.LaidB, link.LaidBow = a, b, bow
	local out = (along / 3 + bow * far)
	local into = (along / 3 - bow2 * far)
	link.A.Host.CFrame = CFrame.lookAlong(a, out) * CFrame.Angles(0, math.pi / 2, 0)
	link.B.Host.CFrame = CFrame.lookAlong(b, into) * CFrame.Angles(0, math.pi / 2, 0)
	local first, last = out.Magnitude, into.Magnitude
	link.Deep.CurveSize0, link.Deep.CurveSize1 = first, last
	link.Thread.CurveSize0, link.Thread.CurveSize1 = first, last
end

local function stepLink(group: TGroup, link: TLink)
	local a, b = placeOf(group, link.A), placeOf(group, link.B)
	local age = clock - link.From
	if not a or not b or age < 0 then
		if link.Thread.Enabled then show(link, false) end
		return
	end
	if link.State == "Snapped" then
		-- One half a beam: each end flies home, curling.
		local u = age / Tune.WHIPS
		if u >= 1 then
			link.State = "Off"
			show(link, false)
			return
		end
		link.IsFirst = not link.IsFirst
		local isFirst = link.IsFirst
		local home = if isFirst then a else b
		local tip = link.Broke:Lerp(home, u * u) + link.Kick * math.sin(math.pi * u) * (if isFirst then 1 else -1)
		widths(link, Tune.WIDE * 0.6 * (1 - u), 6)
		lay(link, home, tip, link.Kick * u, -link.Kick * u, 1)
		return
	end
	local long = (b - a).Magnitude
	local side = (b - a):Cross(UP)
	side = if side.Magnitude > 0.1 then side.Unit else Vector3.xAxis
	local up = side:Cross(b - a).Unit
	local pulled = math.clamp((long / link.Rest - 1) / (Tune.TAUT - 1), 0, 1)
	pulled = math.max(pulled, group.Strained)
	link.Pulled = pulled
	if link.State == "Holds" and long > link.Rest * group.Snaps then
		snap(group, link)
		return
	end
	if link.State == "Joins" then
		local u = math.min(age / Tune.JOINS, 1)
		-- It feels about for the other side, and is there.
		local lost = (1 - u) * 3
		b = a:Lerp(b, 1 - (1 - u) ^ 2) + (side * math.sin(clock * 60 + link.Phase) + up * math.cos(clock * 47)) * lost
		if u >= 1 then
			link.State = "Holds"
			coreGiantLayers.Throw(b, a - b, { { "VioletHit", 1 }, { "VioletChips", 3 }, { "Glints", 1 } })
		end
		pulled = 1 - u
	end
	if clock >= link.StrikesAt then strike(link, pulled) end
	local isLit = not link.IsMissed and group.Bright > 0.05
	if link.Thread.Enabled ~= isLit then show(link, isLit) end
	if not isLit then return end
	widths(link, (Tune.WIDE + (Tune.THIN - Tune.WIDE) * pulled) * link.Own * group.Bright, math.round(pulled * 6))
	lay(link, a, b, link.Bow, link.Bow2, long)
end

local function stepSparks(group: TGroup)
	for _ = 1, Tune.SPARKS do
		local spark = table.remove(group.SparksOwed)
		if not spark then return end
		coreGiantLayers.Throw(spark.At, spark.Way, {
			{ "VioletHit", 1 },
			{ "VioletBars", 3 },
			{ "VioletChips", if spark.IsBroken then 5 else 2 },
		})
	end
end

-- Once a frame after his bones are posed, `dt` of the enemies' time.
function shatteredBinds.Step(dt: number)
	clock += dt
	if dt <= 0 then return end
	for _, group in groups do
		if #group.SparksOwed > 0 then stepSparks(group) end
		for _, link in group.Links do
			if link.State ~= "Off" then stepLink(group, link) end
		end
	end
end

return shatteredBinds
