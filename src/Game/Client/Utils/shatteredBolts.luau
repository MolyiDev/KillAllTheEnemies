-- A bolt of the shattered giants' light, drawn and played as the Lightning Staff's (GlobalClient/Utils/lightningFx, VFX.md 13 and 54), with its own
-- pictures: one whole drawn bolt stretched over a Beam, never one tiled along it; it flashes white, goes dark but for its violet edge for a beat, flashes
-- again lilac, breaks up into runs and goes out as a dust of pixels. Two Beams a bolt, the light and the violet outline that is what reads of it over a pale
-- floor. Whoever has it lays its two attachments; this says what is drawn between them.
local nearView = require(script.Parent.Parent.Parent.GlobalClient.Utils.nearView)

local shatteredBolts = {}

-- Assets/effects/lightning/images.json: four takes of each shape, by how many times longer than wide it was drawn.
type TPictures = { Aspect: number, Core: { string }, Edge: { string }, Broken: { string }, Dust: { string } }
local SHAPES: { TPictures } = {
	{
		Aspect = 3,
		Core = { "87744984816405", "84919060183935", "78405731211182", "136633700753870" },
		Edge = { "112658383779169", "100421903966161", "89819670596072", "84538935694514" },
		Broken = { "105882281335518", "97386478586316", "117542081086288", "126328345567677" },
		Dust = { "106726216796466", "92122557327955", "99852438365303", "104198724816820" },
	},
	{
		Aspect = 7,
		Core = { "129305816759181", "121218324120052", "99159113932564", "140098990481786" },
		Edge = { "115461313659963", "85523003067603", "133417666672941", "71813756519370" },
		Broken = { "127537931002009", "104021353762801", "71814926487713", "93984256598911" },
		Dust = { "132915471861113", "113462949410049", "127523061502460", "137344699600344" },
	},
	{
		Aspect = 15,
		Core = { "76337357857706", "120190035661460", "89230887428742", "97786561127041" },
		Edge = { "99067993773743", "119545097320686", "107691554493843", "71734596686795" },
		Broken = { "116601321110779", "119171569648547", "135534362672089", "108263495278113" },
		Dust = { "133903959356523", "129661890947381", "83244517014240", "117852442367272" },
	},
}
for _, shape in SHAPES do
	for _, list in { shape.Core, shape.Edge, shape.Broken, shape.Dust } do
		for index, id in list do
			list[index] = `rbxassetid://{id}`
		end
	end
end

-- The staff's colours.
local FLASH = ColorSequence.new(Color3.fromRGB(255, 253, 255))
local LILAC = ColorSequence.new(Color3.fromRGB(226, 201, 255))
local PALE = ColorSequence.new(Color3.fromRGB(191, 172, 255))
local EDGE = ColorSequence.new(Color3.fromRGB(112, 24, 222))
-- Its ends fade, or where it starts and stops shows.
local ENDS = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.95),
	NumberSequenceKeypoint.new(0.04, 0),
	NumberSequenceKeypoint.new(0.96, 0),
	NumberSequenceKeypoint.new(1, 1),
})

local Tune = table.freeze({
	-- The beats, as shares of its life: white, dark, lilac, in runs, dust.
	DARK = 0.14,
	AGAIN = 0.26,
	BROKEN = 0.58,
	DUST = 0.8,
	BRIGHT = 2,
	NEAR = 0.06,
})

export type TBolt = {
	Core: Beam,
	Edge: Beam,
	Shape: TPictures,
	Take: number,
	-- Which beat of its life is drawn (0 none).
	Beat: number,
	-- Pale all through: a strand about to tear has no dark beat.
	IsTaut: boolean,
	Wide0: number,
	Wide1: number,
}

local random = Random.new()

-- As wide as `wide` at `at`, and never more than a share of the way to the player's eye: one by the lens was a white bar over the view.
function shatteredBolts.Fit(at: Vector3, wide: number): number
	return math.min(wide, (at - nearView.Eye()).Magnitude * Tune.NEAR)
end

local function newBeam(name: string, a: Attachment, b: Attachment, host: Instance): Beam
	local beam = Instance.new("Beam")
	beam.Name = name
	beam.Attachment0, beam.Attachment1 = a, b
	beam.FaceCamera = true
	beam.LightInfluence = 0
	beam.Segments = 16
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength = 1
	beam.TextureSpeed = 0
	beam.Transparency = ENDS
	beam.Enabled = false
	beam.Parent = host
	return beam
end

-- A bolt from `a` to `b`, dark until it strikes; `z` studs nearer the eye than where it is.
function shatteredBolts.New(a: Attachment, b: Attachment, host: Instance, z: number): TBolt
	local edge = newBeam("Edge", a, b, host)
	edge.Color = EDGE
	edge.LightEmission = 0
	edge.ZOffset = z
	local core = newBeam("Bolt", a, b, host)
	core.LightEmission = 1
	core.Brightness = Tune.BRIGHT
	core.ZOffset = z + 0.15
	return { Core = core, Edge = edge, Shape = SHAPES[1], Take = 1, Beat = 0, IsTaut = false, Wide0 = -1, Wide1 = -1 }
end

-- It strikes anew over `long` studs, `wide` wide: another take of the shape drawn nearest that one. `isTaut`: without its dark beat.
function shatteredBolts.Strike(bolt: TBolt, long: number, wide: number, isTaut: boolean?)
	local aspect = long / math.max(wide, 0.1)
	local best, nearest = SHAPES[1], math.huge
	for _, shape in SHAPES do
		local off = math.abs(math.log(aspect / shape.Aspect))
		if off < nearest then
			best, nearest = shape, off
		end
	end
	bolt.Shape = best
	bolt.Take = (bolt.Take + random:NextInteger(0, 2)) % 4 + 1
	bolt.Beat = 0
	bolt.IsTaut = isTaut == true
end

function shatteredBolts.Wide(bolt: TBolt, wide0: number, wide1: number)
	if wide0 == bolt.Wide0 and wide1 == bolt.Wide1 then return end
	bolt.Wide0, bolt.Wide1 = wide0, wide1
	bolt.Core.Width0, bolt.Core.Width1 = wide0, wide1
	bolt.Edge.Width0, bolt.Edge.Width1 = wide0, wide1
end

function shatteredBolts.Curve(bolt: TBolt, curve0: number, curve1: number)
	bolt.Core.CurveSize0, bolt.Core.CurveSize1 = curve0, curve1
	bolt.Edge.CurveSize0, bolt.Edge.CurveSize1 = curve0, curve1
end

function shatteredBolts.Hide(bolt: TBolt)
	bolt.Beat = 0
	if bolt.Core.Enabled then bolt.Core.Enabled = false end
	if bolt.Edge.Enabled then bolt.Edge.Enabled = false end
end

-- `share` (0 to 1) of its life is gone. Written only as a beat begins.
function shatteredBolts.Step(bolt: TBolt, share: number)
	local beat
	if bolt.IsTaut then
		beat = if share < Tune.BROKEN then 1 else 4
	elseif share < Tune.DARK then
		beat = 1
	elseif share < Tune.AGAIN then
		beat = 2
	elseif share < Tune.BROKEN then
		beat = 3
	elseif share < Tune.DUST then
		beat = 4
	else
		beat = 5
	end
	if beat == bolt.Beat then return end
	-- Each flash is another bolt.
	if beat == 3 then bolt.Take = bolt.Take % 4 + 1 end
	local isFirst = bolt.Beat == 0
	bolt.Beat = beat
	local shape, take, core, edge = bolt.Shape, bolt.Take, bolt.Core, bolt.Edge
	core.Enabled = beat ~= 2
	edge.Enabled = beat <= 3
	if beat == 1 or beat == 3 or isFirst then
		core.Texture, edge.Texture = shape.Core[take], shape.Edge[take]
	end
	if beat == 1 then
		core.Color = FLASH
	elseif beat == 3 then
		core.Color = LILAC
	elseif beat == 4 then
		core.Texture = shape.Broken[take]
		core.Color = LILAC
	elseif beat == 5 then
		core.Texture = shape.Dust[take]
		core.Color = PALE
	end
end

return shatteredBolts
