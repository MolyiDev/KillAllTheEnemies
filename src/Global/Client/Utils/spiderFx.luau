-- The Spider Queen as it is seen, in the house look (VFX.md 30 and 43): its blades' swings and the cracks they cut in
-- the floor, its stabs, its landings, its web (the glob, the splat, the sticky patch, the line it hangs from), its
-- sacs and their webs, its hurt and its fall; its Brood's cast (the web wound between its blades, the net it opens
-- into, the body it holds) and the silk it ties a body it is about to eat down with. Two lights, never mixed: red,
-- born white-hot, for its blades and its weight; white silk, all of it one fine glowing thread, for its spinnerets.
-- What comes off the floor is the floor (dust, stud bricks, chunks pushed up). BossController's Spider and
-- BossIntroController say when and where (bones, floors, directions) and step it once a frame; the camera's shake
-- stays theirs.
-- The look is on templates at ReplicatedStorage.Effects.SpiderFx, a place instance, not Rojo, made by
-- Assets/effects/spider (its README.md). Without them nothing is drawn, but a patch still slows (IsInWeb) and a glob
-- still lands. No --!native: this is engine calls end to end.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local brokenFloor = require(script.Parent.brokenFloor)
local motorParts = require(script.Parent.motorParts)
local thrownPieces = require(script.Parent.thrownPieces)
local burstLayers = require(script.Parent.burstLayers)
local kitLayers = require(script.Parent.kitLayers)
local fxPaint = require(script.Parent.fxPaint)
local keptPictures = require(script.Parent.keptPictures)
local fxLater = require(script.Parent.fxLater)
local fxBudget = require(script.Parent.fxBudget)
local trexFx = require(script.Parent.trexFx)
local voxels = require(script.Parent.voxels)

local spiderFx = {}

type TLayers = burstLayers.TLayers

local emit = burstLayers.Emit
local roll = burstLayers.Roll
local between = burstLayers.Between
local floorUnder = trexFx.FloorUnder

local KIT = "SpiderFx"
-- Its neon's own colour: what a painted neon's (or fangs') colour takes the place of (Painted).
local KEY = Color3.fromHex("ff3a2a")
local UP = Vector3.yAxis
local WHITE = Color3.new(1, 1, 1)
-- Either side of a line.
local SIDES = table.freeze({ -1, 1 })
-- The templates a kit is complete with; one missing is the kit not in the place.
local LAYERS = {
	"Tick",
	"Slam",
	"Kick",
	"Gather",
	"Glint",
	"Arc",
	"Cut",
	"Rake",
	"Crack",
	"Front",
	"SacHit",
	"PopFloor",
	"Anchor",
	"Stab",
	"Charge",
	"Spit",
	"GlobTrail",
	"Splat",
	"Web",
	"Line",
	"Snap",
	"Pop",
	"Hatch",
	"Daze",
	"Shatter",
	"Bleed",
	"Fall",
	"Soul",
	"Grind",
	"Flare",
	"Click",
	"Screech",
	"Gust",
	"Wrench",
	"Storm",
	"StormHit",
	"Nip",
	"Thud",
	"Maw",
	"Bite",
	"Feed",
	"MawHit",
	"Smoke",
}
-- The Brood's cast and its catch: a later paste than the rest, so a place holding the kit from before them still draws
-- the fight (hasCast).
local CAST_LAYERS = { "Wind", "Cast", "Bind" }
-- Layers recoloured per throw to the floor under them: the colour each is pulled toward, and how far (dust to an earth
-- midtone, so it reads on sand and on grass; pixels a little paler than the floor).
local FLOOR_LAYERS = {
	Dust = { To = Color3.fromRGB(150, 135, 115), Share = 0.35 },
	DustFlat = { To = Color3.fromRGB(150, 135, 115), Share = 0.35 },
	FloorPixels = { To = WHITE, Share = 0.2 },
	-- The stone a blow broke, darker than the floor it lay in.
	Shade = { To = Color3.fromRGB(60, 52, 52), Share = 0.55 },
}
-- The layers lying on the floor, grown by a copy's size itself; the rest are thrown that much faster.
local FLOOR_SIZED = {
	Wash = true,
	Bloom = true,
	Core = true,
	Shock = true,
	Echo = true,
	Web = true,
	Sheen = true,
	Scorch = true,
	Under = true,
}

local Tune = table.freeze({
	-- Past this from the camera nothing is thrown; chunks of floor and its light nearer still.
	RANGE = 300,
	SLAB_RANGE = 160,
	LIGHT_REACH = 120,
	LIFT = 0.1,
	PIECES = 72,
	SLABS = 200,
	-- Built ahead of a scene it breaks the floor in (WarmFloor), this many a call.
	WARM_SLABS = 200,
	WARM_A_FRAME = 2,
	RED = Color3.fromRGB(255, 58, 42),
	EMBER = Color3.fromRGB(255, 140, 36),
	-- A crack: a glowing square lying on the floor every STEP studs of the cut, each thrown SWAY aside so it is no
	-- ruler line, the first the biggest, laid along the line over the cut's own seconds. Pixels rise off it this many
	-- a second for this long; a chunk of floor is pushed up either side of every square at this chance, this far out.
	CRACK_STEP = 1.3,
	CRACK_SQUARES = 10,
	CRACK_SWAY = 0.3,
	CRACK_LIFT = 0.06,
	EMBER_RATE = 11,
	EMBER_SECONDS = 0.9,
	-- What glows in a floor it cut open, and its light: the kit's FLAME.
	FLAME = Color3.fromRGB(255, 122, 34),
	CRACK_SLAB_CHANCE = 0.45,
	CRACK_SLAB_OUT = 2.1,
	CRACK_SLAB_HOLD = 1.4,
	-- A blade dragged through the floor (Furrow), a stretch: its cut laid over this long, a slab ploughed up either side
	-- at this chance (never under LEAST of it, whatever the tier), this far out, and what it throws the way it goes.
	FURROW_SECONDS = 0.04,
	FURROW_SIZE = 0.8,
	FURROW_EMBERS = 0.4,
	FURROW_SLAB = 0.8,
	FURROW_LEAST = 0.5,
	FURROW_OUT = 1.6,
	FURROW_HOLD = 1.5,
	FURROW_SPARKS = NumberRange.new(3, 5),
	FURROW_FLOOR_PIXELS = NumberRange.new(2, 4),
	FURROW_BRICK = 0.55,
	FURROW_THROW = NumberRange.new(20, 42),
	-- A web her passing shakes (Shiver): this far up and down at its rim (radians), so often, over this long.
	SHIVER = 0.05,
	SHIVER_HZ = 11,
	SHIVER_SECONDS = 0.7,
	-- A blade's slash: a neon strip laid between where its edge was last frame and where it is now, over the outer
	-- SHARE of the blade, THICK deep and THIN see-through (solid, it hid the head behind it); white-hot for HOT, gone
	-- by FADE.
	SLASHES = 64,
	SLASH_SHARE = 0.6,
	SLASH_THIN = 0.2,
	SLASH_THICK = 0.14,
	SLASH_MIN = 0.3,
	SLASH_HOT = 0.05,
	SLASH_FADE = 0.24,
	SLASH_HOT_COLOR = Color3.fromRGB(255, 240, 222),
	-- A wave rolling out from a landing: points a second on its front (a ray each, at most RAYS a frame).
	FRONT_RATE = 70,
	FRONT_RAYS = 10,
	FRONT_BRICK_CHANCE = 0.25,
	FRONT_DUST_CHANCE = 0.6,
	FRONT_SLAB_CHANCE = 0.3,
	FRONT_SLAB_HOLD = 0.3,
	-- A blade's cut: raked over CUT seconds.
	CUT_SECONDS = 0.1,
	-- A blow in beats (VFX.md 68): the first frame's long bars light and dark (`SLIT`), a third of the red swapped into
	-- its deep tone (`SHADE`), a body of big slow pixels; the layers that wait are timed on their templates, and the
	-- floor's bricks and chunks, which are code's, wait FLOOR_AT so they are not born under the flash.
	CUT_SPARKS = NumberRange.new(16, 22),
	CUT_PIXELS = NumberRange.new(7, 10),
	CUT_SHADE = NumberRange.new(3, 5),
	CUT_SLIT = NumberRange.new(3, 4),
	CUT_DARK_SLIT = NumberRange.new(2, 3),
	CUT_FLOOR_AT = 0.05,
	CUT_DUST = NumberRange.new(7, 9),
	CUT_FLOOR_PIXELS = NumberRange.new(7, 10),
	CUT_BRICKS = NumberRange.new(5, 8),
	RAKE_SPARKS = NumberRange.new(10, 14),
	RAKE_PIXELS = NumberRange.new(6, 9),
	RAKE_DUST = NumberRange.new(4, 6),
	RAKE_FLOOR_PIXELS = NumberRange.new(5, 8),
	-- A stab: a star of short cuts out of the hole, a crown of chunks round it.
	STAB_CUTS = 3,
	STAB_CUT = NumberRange.new(2.4, 3.8),
	STAB_PILLAR = NumberRange.new(7, 10),
	STAB_PIXELS = NumberRange.new(6, 8),
	STAB_SHADE = NumberRange.new(3, 4),
	STAB_SLIT = NumberRange.new(2, 3),
	STAB_DARK_SLIT = NumberRange.new(1, 2),
	STAB_FLECKS = NumberRange.new(6, 9),
	STAB_DUST = NumberRange.new(5, 7),
	STAB_FLOOR_PIXELS = NumberRange.new(5, 8),
	STAB_BRICKS = NumberRange.new(2, 4),
	STAB_CROWN = 1.7,
	STAB_CROWN_HOLD = 1.1,
	-- A blade's swing, thrown a second along its edge; a foot coming down as it walks.
	ARC_TRAIL_RATE = 220,
	ARC_FLECKS_RATE = 50,
	GLINT_FLECKS = NumberRange.new(4, 6),
	TICK_SPARKS = NumberRange.new(1, 3),
	TICK_PIXELS = NumberRange.new(1, 3),
	TICK_DUST = NumberRange.new(1, 2),
	TICK_BRICK_CHANCE = 0.2,
	-- A landing at size 1 is drawn for a circle SLAM_RADIUS wide; bigger or smaller throws that many times as much.
	-- Its crater out to CRATER of its circle; a cut thrown out of each foot; one this big or more blinks the screen.
	SLAM_RADIUS = 13,
	SLAM_PILLAR = NumberRange.new(12, 16),
	SLAM_PIXELS = NumberRange.new(14, 18),
	SLAM_SHADE = NumberRange.new(7, 9),
	SLAM_SLIT = NumberRange.new(5, 6),
	SLAM_DARK_SLIT = NumberRange.new(3, 4),
	SLAM_MOLTEN = NumberRange.new(7, 9),
	SLAM_FLECKS = NumberRange.new(12, 16),
	SLAM_DUST = NumberRange.new(12, 15),
	SLAM_FLOOR_PIXELS = NumberRange.new(12, 16),
	SLAM_BRICKS = NumberRange.new(7, 10),
	-- Of a thin slam's: the caller's own burst is over them.
	SLAM_THIN = table.freeze({ Molten = 0.4, Dust = 0.6 }),
	SLAM_CRATER = 0.7,
	SLAM_CRATER_HOLD = 2.2,
	SLAM_FOOT_CUT = NumberRange.new(2.5, 4.5),
	SLAM_BLINK = 1.2,
	-- Its bricks and crater a beat after the flash, then the floor's dust thrown flat along it in a ring of this many
	-- (each its own throw of `Front`'s DustFlat: an emitter's spread is a cone, never a disc).
	SLAM_FLOOR_AT = 0.07,
	SLAM_DUST_AT = 0.08,
	SLAM_DUST_FLAT = 8,
	-- A light dies spreading: its range grows by this share as it goes out.
	LIGHT_SPREAD = 0.45,
	-- Its wave rolls out to this many times its circle, this fast.
	SLAM_WAVE = 1.7,
	SLAM_WAVE_SPEED = 46,
	FALL_WAVE = 40,
	KICK_DUST = NumberRange.new(9, 12),
	KICK_FLOOR_PIXELS = NumberRange.new(7, 10),
	KICK_PIXELS = NumberRange.new(4, 6),
	KICK_SHADE = NumberRange.new(2, 3),
	KICK_BRICKS = NumberRange.new(2, 4),
	GATHER_WELL = NumberRange.new(8, 11),
	GATHER_DUST = NumberRange.new(5, 7),
	-- Its silk gathering (a second), a spit, a glob: its ball this wide, stretched along its flight by up to
	-- STRETCH and wobbling at WOBBLE; its arc this high a stud of flight; a pixel dropped every TRAIL studs.
	CHARGE_SWELL_RATE = 14,
	CHARGE_MOTES_RATE = 50,
	SPIT_PIXELS = NumberRange.new(14, 18),
	SPIT_SHREDS = NumberRange.new(3, 5),
	SPIT_PUFF = NumberRange.new(3, 4),
	GLOBS = 12,
	GLOB_WIDTH = 2.4,
	GLOB_STRETCH = 0.55,
	GLOB_WOBBLE = 26,
	GLOB_ARC = 0.35,
	GLOB_TRAIL = 1.3,
	GLOB_SHRED_CHANCE = 0.25,
	-- In the fine thread a glob is a ball of silk GLOB_CORE of its width under GLOB_RINGS rings of thread that whirl
	-- (GLOB_RING_THICK thick) that whirl GLOB_WHIRL turns a second about its flight, trailing GLOB_TAILS threads
	-- GLOB_TAIL_THICK thick back along its way, each as long as it flies in GLOB_TAIL seconds.
	GLOB_CORE = 0.84,
	GLOB_RINGS = 3,
	GLOB_WHIRL = 2.2,
	GLOB_TAILS = 3,
	GLOB_TAIL = 0.1,
	GLOB_TAIL_THICK = 0.1,
	GLOB_RING_THICK = 0.09,
	SPLAT_STRINGS = NumberRange.new(14, 18),
	SPLAT_PIXELS = NumberRange.new(9, 12),
	SPLAT_SHREDS = NumberRange.new(7, 10),
	SPLAT_PUFF = NumberRange.new(5, 7),
	-- A patch: how far out its template's outer thread is drawn (a particle's Size is half its width: its spokes' ends are 13
	-- studs out, WORN.WEB_DRAWN), a glisten off it this often, wisps as it goes.
	PATCH_DRAWN = 11.5,
	PATCH_GLISTEN_RATE = 1.6,
	PATCH_END = 0.5,
	PATCH_END_SHREDS = 6,
	-- The line: its sky end this far over where it hangs; beads along its lowest BEAD_REACH studs; snapped, it falls
	-- as pixels every FALL_EVERY studs of its lowest FALL_REACH.
	THREAD_SKY = 220,
	THREAD_BEAD_RATE = 7,
	THREAD_BEAD_REACH = 40,
	THREAD_FALL_EVERY = 4,
	THREAD_FALL_REACH = 72,
	-- The line in the fine thread (once the Strand part is in the place; a Beam before): one thread out of its
	-- spinnerets, as a spider's is. THREAD_LENGTHS lengths THREAD_THICK thick from where it leaves the body up to the
	-- sky, shorter the nearer the body, where it is looked at; taking its weight it swells by THREAD_SWELL.
	THREAD_LENGTHS = 8,
	THREAD_THICK = 0.16,
	THREAD_SWELL = 0.7,
	-- The line from its body to each sac: a cord of TETHER_LENGTHS lengths TETHER_THICK thick hanging TETHER_SAG of
	-- its length low, ending on the sac in three threads TETHER_FAN apart from TETHER_SPLIT of its way. Every
	-- TETHER_BEAT a pulse runs down it from the body to the sac over TETHER_RUN (a hump TETHER_HUMP high, a bead of
	-- light at the sac as it gets there); its sac shot, it rings TETHER_RING aside.
	TETHER_LENGTHS = 8,
	TETHER_THICK = 0.09,
	TETHER_SAG = 0.03,
	TETHER_SPLIT = 0.94,
	TETHER_FAN = 0.5,
	TETHER_BEAT = 1.4,
	TETHER_RUN = 0.45,
	TETHER_HUMP = 0.8,
	TETHER_RING = 0.9,
	-- Its sac gone, the line springs back up into the body over TETHER_SNAP, thinning as it goes, whipping
	-- TETHER_WHIP aside through three half swings and going TETHER_SLACK times as slack.
	TETHER_SNAP = 0.4,
	TETHER_WHIP = 1.44,
	TETHER_SLACK = 3,
	SNAP_PIXELS = NumberRange.new(10, 14),
	SNAP_SHREDS = NumberRange.new(5, 7),
	-- The line taking its weight: it bows this far (its control points, studs) and rings like a plucked string, dying
	-- out over TAUT_SECONDS, and sheds silk every TAUT_EVERY studs of its lowest BEAD_REACH and TAUT_SHAKEN tufts off the body.
	TAUT_BOW = 14,
	TAUT_HZ = 4.5,
	TAUT_SECONDS = 1.1,
	TAUT_SEGMENTS = 24,
	TAUT_EVERY = 3,
	TAUT_SHAKEN = 16,
	TAUT_PIXELS = NumberRange.new(8, 11),
	TAUT_SHREDS = NumberRange.new(4, 6),
	-- Its Brood's cast. The ball it winds between its front blade tips: a ball of silk WIND_CORE of its size across
	-- under rings of fine thread. The bead swells from nothing over APPEAR, and gives by GIVE a stud that the blades
	-- stand nearer or farther than REST off its skin (squashed between them, bulging round its middle), squirting
	-- when they close in to SQUIRT_AT. Each tip holds a thread FEED thick to the ball, and every WRAP_MIN studs it
	-- goes round leaves a loop THICK thick behind, drawn in to WRAP_IN of its distance from the ball and thinning to
	-- nothing over WRAP_SECONDS. Flecks and wisps come off it a second.
	WIND_APPEAR = 0.1,
	WIND_CORE = 0.9,
	WIND_REST = 1,
	WIND_GIVE = 0.4,
	WIND_GIVE_MOST = 0.14,
	WIND_SQUIRT_AT = 0.72,
	WIND_SQUIRT = NumberRange.new(4, 6),
	WIND_FLECK_RATE = 16,
	WIND_WISP_RATE = 3,
	WIND_FEED = 0.07,
	WRAP_THICK = 0.06,
	WRAP_IN = 0.82,
	WRAP_MIN = 0.5,
	WRAP_SECONDS = 0.6,
	-- Rings of thread wound onto the ball, one as each share of the winding passes, each at its own tilt (RING_TILTS)
	-- and RING_LENGTHS lengths round: it runs round the ball over RING_WIND from RING_LOOSE times as wide, RING_THICK
	-- thick, and the ball swells by RING_PULSE for a blink as it closes.
	WIND_RINGS = 8,
	RING_LENGTHS = 10,
	RING_WIND = 0.16,
	RING_LOOSE = 1.5,
	RING_THICK = 0.06,
	RING_PULSE = 0.1,
	-- The most lengths of thread and balls of silk drawn at once; past it a piece is not drawn. A Brood at its
	-- fullest asks for about 430 for its four sacs' webs, 44 for their lines, 8 for its own, 100 while a web is
	-- wound or 48 while it flies, and 108 for each body a web holds.
	SILK_THREADS = 900,
	SILK_BALLS = 56,
	-- The plain boxes a cocoon is wound in, and what they are shaded toward for the ridges they have not.
	PLAIN_THREADS = 120,
	PLAIN_SHADE = Color3.fromRGB(168, 174, 190),
	-- What a cocoon's burst and its Slam throw from, and how many copies of each one frame asks for (WarmBurst). Its dust
	-- ring (Front) takes as many as its size makes.
	BURST_COPIES = table.freeze({
		table.freeze({ Name = "Bind", Count = 4 :: number?, IsSized = false }),
		table.freeze({ Name = "Slam", Count = 1 :: number?, IsSized = true }),
		table.freeze({ Name = "Front", Count = nil :: number?, IsSized = true }),
		table.freeze({ Name = "Snap", Count = 1 :: number?, IsSized = false }),
	}),
	-- All SILK_THREADS are built ahead while it is up, SILK_WARM_FRAME a frame (about a second of its intro): a
	-- Brood's sacs took 640 in a playtest, and a body a web holds 108 more.
	SILK_WARM_FRAME = 15,
	SILK_AHEAD_FRAME = 1,
	SILK_HERE_FRAME = 2,
	-- Of them, the rings of a coloured silk's shots: seven in the air at once, GLOB_RINGS of RING_LENGTHS each.
	SILK_RINGS = 210,
	-- And the lengths that glow on every device: a line she hangs from, one coming apart and its stub (redQueenFx).
	SILK_LIT = 45,
	-- Where the web leaves its blades.
	CAST_JET = NumberRange.new(12, 16),
	CAST_PIXELS = NumberRange.new(12, 16),
	CAST_SHREDS = NumberRange.new(5, 8),
	CAST_PUFF = NumberRange.new(4, 6),
	-- The web in flight, a net as a net gun throws one: SPOKES weights burst out of the ball and fly apart (to its
	-- circle by OPEN of the flight, a little past it and back, each UNEVEN off the round until it lands), dragging a
	-- web of thread out of the ball between them: RINGS rings of knots, a spoke of thread through each ring to each
	-- weight and a ring of chords round each. Only the weights are steered; every other knot is a point on a string
	-- (stepped at STEP: its own speed kept but for DRAG a second, falling at GRAVITY, each thread pulled back to its
	-- length TIGHTEN times a step, SLACK longer than the net lying flat), so it trails, billows and drapes on its
	-- own. The weights' ring faces along its flight and turns down to the floor between TURN's two shares. It has
	-- gone 1 - (1 - t) ^ HARD of its way at t of its flight (thrown hard), on an arc ARC high a stud of floor it
	-- crosses (ARC_MIN at least), ending LIFT over the floor. Landed, it lies SETTLE, its threads thinning to
	-- nothing over the last half, and where it caught somebody its weights are dragged in round them to GATHER of
	-- its width. The ball is paid out to a knot HUB wide; a weight is WEIGHT wide; it bursts into PIECES of silk.
	NET_SPOKES = 8,
	NET_RINGS = 3,
	NET_SPOKE_THICK = 0.09,
	NET_RING_THICK = 0.066,
	NET_OPEN = 0.42,
	NET_UNEVEN = 0.1,
	NET_STEP = 1 / 60,
	NET_DRAG = 2.2,
	NET_GRAVITY = 70,
	NET_TIGHTEN = 4,
	NET_SLACK = 1.1,
	NET_TURN = { 0.5, 0.97 },
	NET_HARD = 1.4,
	NET_SPIN = 0.35,
	NET_SETTLE = 0.4,
	NET_ARC = 0.3,
	NET_ARC_MIN = 5,
	NET_LIFT = 0.25,
	NET_HUB = 1.1,
	NET_WEIGHT = 0.55,
	NET_GATHER = 0.3,
	NET_PIECES = NumberRange.new(5, 8),
	-- A ball wound on its spinnerets (Wind's `isSpun`) sits SPUN_OUT of its radius out of the tail's tip.
	SPUN_OUT = 0.75,
	-- A body's bound legs (Lace): two windings going opposite ways from LACE_Y's first height up its root to its
	-- second, LACE_TURNS round in LACE_LENGTHS lengths each, wisps off them at LACE_WISP_RATE.
	LACE_Y = { -2.9, -1.15 },
	LACE_TURNS = 2.5,
	LACE_LENGTHS = 18,
	LACE_WISP_RATE = 2,
	-- A whole body wound shut (Cocoon), in its root's frame. SHELL is its silk, a ball each: how high, half its height,
	-- how wide and how deep: the trunk, the shoulders, the head, the knees. The balls swell out of it from GROW of the
	-- winding on; the first and the third hold still, the others are pushed out from inside BUMP studs, one push every
	-- KICK seconds. Two threads wind on from its two ends, TURNS round in LENGTHS lengths each, WOUND times as wide as
	-- the silk under them and LOOSE times that as they start. A pull at it (CocoonPull) draws it in by PULL and out
	-- longer by PULL_LONG for PULL_SECONDS, and a gulp leaves it DRAINED thinner. Flying, it is stretched up to STRETCH
	-- by STRETCH_AT studs a second. Burst, its thread is flung BIND_BURST_WIDE as wide; what flies counts per spot of
	-- SPOTS (heights up it).
	COCOON = table.freeze({
		SHELL = table.freeze({
			table.freeze({ Y = -0.25, Tall = 2.95, Wide = 1.6, Deep = 1.38 }),
			table.freeze({ Y = 0.6, Tall = 1.65, Wide = 2.05, Deep = 1.5 }),
			table.freeze({ Y = 1.75, Tall = 1.15, Wide = 1.12, Deep = 1.05 }),
			table.freeze({ Y = -1.4, Tall = 1.7, Wide = 1.5, Deep = 1.35 }),
		}),
		GROW = 0.32,
		TURNS = 4.5,
		LENGTHS = 36,
		-- Burst, FLUNG lengths of each thread fly off it, two frames behind the flash.
		FLUNG = 16,
		WOUND = 1.09,
		LOOSE = 1.5,
		THICK = 0.13,
		-- The thread goes on up to here on its body, past the crown of the silk.
		HIGH = 2.75,
		BUMP = 0.2,
		KICK = 0.15,
		PULL = 0.24,
		PULL_SECONDS = 0.26,
		PULL_LONG = 0.12,
		DRAINED = 0.07,
		STRETCH = 0.16,
		STRETCH_AT = 220,
		SPOTS = table.freeze({ -1.6, 0.4, 2 }),
		PIXELS = NumberRange.new(6, 8),
		SHREDS = NumberRange.new(3, 4),
		PUFF = NumberRange.new(1, 2),
		PIECES = NumberRange.new(4, 6),
		PIECES_AT = 0.02,
	}),
	-- The web she charges in her mouth (WebBall): a ball RADIUS studs when full, in pumps (each GROWS it over itself and
	-- LIGHTs it), hung AHEAD of her mouth and DROP under it, between her fang tips: her eyes glare over it. Its heart is
	-- HEART of it and gives its own light, under a studded crust of silk always being laid on it (CRUST a second), with a
	-- soft GLOW a second and a lamp that never goes under EMBER while it is held. Each pump pulls THREADS threads in,
	-- BLADES of them off her own blade tips and the rest from FROM studs all round, turned SWIRL round on their way: each a
	-- curve as wide as WIDE at the ball and nothing at its far end, IN seconds from air to ball, its front there by CATCH
	-- of that, all of them away within APART. Full, it trembles by TREMBLE. A pop of it throws PIECES, OUT and LIFT studs
	-- a second.
	WEB_BALL = table.freeze({
		RADIUS = 1.3,
		GROWS = 0.26,
		AHEAD = 0.35,
		DROP = 0.05,
		HEART = 0.52,
		CRUST = 74,
		GLOW = 10,
		EMBER = 0.16,
		THREADS = 8,
		BLADES = 2,
		FROM = NumberRange.new(4.5, 6.5),
		IN = 0.25,
		APART = 0.06,
		CATCH = 0.5,
		WIDE = 0.2,
		SWIRL = 1.25,
		TREMBLE = 0.05,
		LIGHT = 0.35,
		PIXELS = NumberRange.new(3, 4),
		PIECES = NumberRange.new(5, 7),
		OUT = NumberRange.new(4, 8),
		LIFT = NumberRange.new(6, 12),
	}),
	-- A line it hauls on (Line): LINE_NEAR lengths for its stretches between its jaws and its blades, then a cord of
	-- LINE_LENGTHS to what it holds, which ends in three hairs from LINE_SPLIT of that stretch. Yanked tight it rings
	-- LINE_BOW aside at LINE_HZ, dying out over LINE_RING. A bead of light slides off it LINE_BEAD_RATE times a second.
	LINE_NEAR = 3,
	LINE_LENGTHS = 8,
	-- A thread thick enough to hang a body on (Line's `thick`) hardly bows: fewer lengths.
	LINE_PLAIN_LENGTHS = 4,
	LINE_THICK = 0.1,
	LINE_SPLIT = 0.9,
	LINE_FAN = 0.45,
	LINE_BOW = 0.55,
	LINE_HZ = 8,
	LINE_RING = 0.5,
	LINE_BEAD_RATE = 4,
	-- A body its web holds (SILK has its lace and its threads). The lace winds on over WIND and closes from LOOSE
	-- times as wide with a little too much and back. Every TUG the body pulls: its threads go taut and ring, the lace
	-- shakes by JIGGLE. From BREAK before it lets go its threads snap off it, each whipping back to its pin over
	-- RECOIL; then the lace bursts off it over BURST, flung BURST_WIDE times as wide as it thins. BIND_ counts are
	-- thrown as it is caught, FREE_ as it tears free; MIDDLE is how far up its root both are thrown from.
	BIND_MIDDLE = -1.7,
	BIND_WIND = 0.3,
	BIND_LOOSE = 1.7,
	BIND_TUG = 0.5,
	BIND_JIGGLE = 0.08,
	BIND_BREAK = 0.34,
	BIND_RECOIL = 0.12,
	BIND_BURST = 0.16,
	BIND_BURST_WIDE = 2.2,
	BIND_WISP_RATE = 5,
	BIND_PIXELS = NumberRange.new(10, 14),
	BIND_SHREDS = NumberRange.new(4, 6),
	FREE_PIXELS = NumberRange.new(20, 26),
	FREE_SHREDS = NumberRange.new(9, 12),
	FREE_PUFF = NumberRange.new(4, 6),
	FREE_PIECES = NumberRange.new(5, 8),
	-- A hump on a cord (a sac's line's) is CORD_HUMP of the cord wide either side. A hauled line yanked tight shakes
	-- LINE_RING_PIXELS of silk off where it holds.
	CORD_HUMP = 0.16,
	LINE_RING_PIXELS = NumberRange.new(5, 8),
	-- Its sacs.
	POP_GOO = NumberRange.new(11, 15),
	POP_SHADE = NumberRange.new(5, 7),
	POP_SILK = NumberRange.new(10, 14),
	POP_SHREDS = NumberRange.new(7, 10),
	POP_PUFF = NumberRange.new(4, 6),
	POP_PIECES = NumberRange.new(6, 9),
	POP_SHELL = NumberRange.new(5, 8),
	POP_PILLAR = NumberRange.new(8, 12),
	POP_DUST = NumberRange.new(5, 7),
	-- A sac shot: what squirts back at the shooter.
	SAC_HIT_GOO = NumberRange.new(4, 6),
	SAC_HIT_SILK = NumberRange.new(2, 4),
	-- A sac's strings to the floor: this many, from this far out and high on its shell to this far out on the floor,
	-- this wide; shot out over SHOOT seconds, one every STAGGER; shot, they twang (their width swelling by TWANG,
	-- ringing at RATE and dying at DECAY); the sac gone, they whip back over GONE.
	ANCHORS = 5,
	ANCHOR_SHELL = 1.5,
	ANCHOR_HIGH = NumberRange.new(2, 3.6),
	ANCHOR_OUT = NumberRange.new(3.8, 5.4),
	ANCHOR_WIDTH = 0.24,
	ANCHOR_SHOOT = 0.16,
	ANCHOR_STAGGER = 0.04,
	ANCHOR_TWANG = 1.6,
	ANCHOR_TWANG_RATE = 44,
	ANCHOR_TWANG_DECAY = 9,
	ANCHOR_GONE = 0.14,
	-- A sac in the fine thread (once the Strand part is in the place). Its shell is SAC_WIDE out at SAC_MID up from
	-- the floor and SAC_TALL from there to its top, which is SAC_POINT narrower than a ball's. SAC_THREADS threads from SAC_HIGH up it to the floor SAC_OUT
	-- off its middle; it is laced by two windings going opposite ways, SAC_LACE_TURNS round from SAC_LACE_Y's first
	-- height to its second in SAC_LACE_LENGTHS lengths each, wound on over SAC_LACE_WIND; and between
	-- each two threads a chord hangs at each of SAC_CHORDS' shares of the way out, SAC_CHORD_SAG of its length low.
	SAC_WIDE = 2.15,
	SAC_MID = 2.5,
	SAC_TALL = 3,
	SAC_POINT = 0.35,
	SAC_THREADS = 9,
	SAC_HIGH = NumberRange.new(1.6, 3.8),
	SAC_OUT = NumberRange.new(4.2, 7),
	SAC_LACE_Y = { 0.9, 4.9 },
	SAC_LACE_TURNS = 2.5,
	SAC_LACE_LENGTHS = 18,
	SAC_LACE_WIND = 0.35,
	SAC_CHORDS = { 0.38, 0.72 },
	SAC_CHORD_SAG = 0.14,
	-- A sac gone, its web has nothing left to hold: string after string (every SAC_GONE_STAGGER) lets go, its top
	-- falling to the floor as a weight falls and slumping SAC_GONE_SLUMP of the way out to its pin while it thins to
	-- nothing over SAC_GONE, shedding silk as it goes. The lace is flung SAC_GONE_FLING wider and sinks SAC_GONE_SINK
	-- of its height with them.
	SAC_GONE = 0.85,
	SAC_GONE_STAGGER = 0.035,
	SAC_GONE_SLUMP = 0.35,
	SAC_GONE_FLING = 0.6,
	SAC_GONE_SINK = 0.8,
	HATCH_GOO = NumberRange.new(15, 19),
	HATCH_SHADE = NumberRange.new(7, 9),
	HATCH_SLIT = NumberRange.new(4, 5),
	HATCH_DARK_SLIT = NumberRange.new(2, 3),
	HATCH_SILK = NumberRange.new(12, 16),
	HATCH_SHREDS = NumberRange.new(9, 12),
	HATCH_DUST = NumberRange.new(8, 10),
	HATCH_PIECES = NumberRange.new(8, 11),
	HATCH_BRICKS = NumberRange.new(3, 5),
	HATCH_CRATER = 4,
	HATCH_CRATER_HOLD = 1.2,
	-- The daze: cubes circling its head this far out and this high over it, this fast (turns a second), bobbing,
	-- each leaving a pixel every TRAIL seconds. They come out from the head over IN and go back in over OUT.
	DAZE_MOTES = 5,
	DAZE_RADIUS = 4.2,
	DAZE_HEIGHT = 3,
	DAZE_TURNS = 0.9,
	DAZE_TRAIL = 0.07,
	DAZE_IN = 0.25,
	DAZE_OUT = 0.4,
	-- Its hurt and its fall.
	SHATTER_PIXELS = NumberRange.new(12, 16),
	SHATTER_SHADE = NumberRange.new(6, 8),
	SHATTER_SLIT = NumberRange.new(4, 5),
	SHATTER_DARK_SLIT = NumberRange.new(2, 3),
	SHATTER_BONE = NumberRange.new(10, 14),
	SHATTER_SPARKS = NumberRange.new(8, 12),
	SHATTER_BONES = NumberRange.new(8, 12),
	SHATTER_STEEL = NumberRange.new(3, 5),
	BLEED_MOTE_RATE = 30,
	BLEED_SPARKS_RATE = 12,
	FALL_PILLAR = NumberRange.new(36, 44),
	FALL_PIXELS = NumberRange.new(24, 30),
	FALL_SHADE = NumberRange.new(12, 15),
	FALL_SLIT = NumberRange.new(6, 7),
	FALL_DARK_SLIT = NumberRange.new(4, 5),
	FALL_MOLTEN = NumberRange.new(9, 11),
	FALL_FLECKS = NumberRange.new(20, 26),
	FALL_DUST_FLAT = 10,
	FALL_BONE = NumberRange.new(18, 24),
	FALL_DUST = NumberRange.new(18, 22),
	FALL_FLOOR_PIXELS = NumberRange.new(18, 24),
	FALL_BRICKS = NumberRange.new(12, 16),
	FALL_BONES = NumberRange.new(14, 18),
	FALL_STEEL = NumberRange.new(6, 8),
	-- Cuts thrown out from under the pile, their near ends this far from its middle.
	FALL_CUTS = 8,
	FALL_CUT_FROM = NumberRange.new(5, 8),
	FALL_CUT = NumberRange.new(4, 7),
	SOUL_RATE = 16,
	SOUL_GLINT_SECONDS = 0.35,
	-- Its intro: the sharpening (a frame of it), the salute, its fangs.
	GRIND_SPARKS = NumberRange.new(3, 5),
	GRIND_FLECKS = NumberRange.new(1, 2),
	GRIND_SLIVER_CHANCE = 0.12,
	FLARE_PIXELS = NumberRange.new(14, 18),
	CLICK_FLECKS = NumberRange.new(5, 8),
	-- Its kill (an execution). Steel on the body it holds, at size 1; a body hitting the floor, at size 1.
	NIP_SPARKS = NumberRange.new(4, 6),
	NIP_PIXELS = NumberRange.new(5, 8),
	THUD_DUST = NumberRange.new(3, 5),
	THUD_FLOOR_PIXELS = NumberRange.new(4, 7),
	THUD_BODY_PIXELS = NumberRange.new(5, 8),
	-- Its open jaws, a second.
	MAW_DROOL_RATE = 14,
	MAW_BREATH_RATE = 8,
	-- A gulp going down: its pixels a second, and what its core throws as it takes it in.
	SIP_TRAIL_RATE = 150,
	SIP_BURST = NumberRange.new(16, 22),
	-- Chips off its fangs: out to the sides, barely lifted, since they start head high.
	CRUNCH_OUT = NumberRange.new(10, 26),
	CRUNCH_LIFT = NumberRange.new(2, 14),
	-- The thrown body's wake, a second.
	FLUNG_PIXELS_RATE = 32,
	-- A shot into its jaws, at size 1; from BREAK up chips of its fangs are thrown and the screen blinks.
	MAW_HIT_PIXELS = NumberRange.new(4, 6),
	MAW_HIT_SPARKS = NumberRange.new(8, 11),
	MAW_HIT_BONE = NumberRange.new(10, 14),
	MAW_HIT_BREAK = 2,
	MAW_HIT_BONES = NumberRange.new(3, 5),
	-- Its jaws smouldering after, a second.
	SMOKE_PUFF_RATE = 12,
	SMOKE_EMBER_RATE = 10,
	SMOKE_SPARKS_RATE = 5,
	-- A body's colour on what is knocked off it: pulled this far to white (a black shirt's pixels would not show), born
	-- BODY_HOT of the way there.
	BODY_PALE = 0.15,
	BODY_HOT = 0.6,
	-- Its screech, a second: splinters of its voice, its breath, spit and wisps of silk; and this often the floor
	-- somewhere ahead of its jaws blown along.
	SCREECH_STREAK_RATE = 110,
	SCREECH_GUST_SECONDS = 0.07,
	SCREECH_GUST_AHEAD = NumberRange.new(2, 12),
	SCREECH_GUST_ASIDE = 5,
	SCREECH_BREATH_RATE = 70,
	SCREECH_SPIT_RATE = 44,
	SCREECH_SHREDS_RATE = 12,
	-- Its storm. The spray flies at SPEED (its template's) as far as the floor, REACH at most, a second of it: JET
	-- splinters, PIXELS, SHREDS, a CORE this often, MIST. LANDS moments of it a second meet the floor, each up to
	-- SCATTER radians off the aim, and one in BRICK_CHANCE throws a brick.
	STORM_SPEED = 110,
	STORM_REACH = 72,
	-- Its shortest-lived particles end this share of the way: the stream's end is ragged, not a wall.
	STORM_SHORT = 0.85,
	STORM_NEAR = 5,
	STORM_FLAT = 0.1,
	STORM_JET_RATE = 220,
	STORM_PIXELS_RATE = 110,
	STORM_SHREDS_RATE = 22,
	STORM_CORE_RATE = 24,
	STORM_MIST_RATE = 12,
	STORM_LANDS = 30,
	STORM_SCATTER = 0.11,
	STORM_BRICK_CHANCE = 0.12,
	STORM_HIT_PIXELS = NumberRange.new(2, 3),
	STORM_HIT_STRINGS = NumberRange.new(3, 4),
	-- A stuck blade pulled out.
	WRENCH_SPARKS = NumberRange.new(3, 5),
	WRENCH_PIXELS = NumberRange.new(7, 10),
	WRENCH_DUST = NumberRange.new(3, 4),
	WRENCH_BRICKS = NumberRange.new(2, 3),
	-- How pieces are thrown: floor bricks, and what comes off its body.
	BRICK_OUT = NumberRange.new(8, 22),
	BRICK_LIFT = NumberRange.new(16, 34),
	BODY_OUT = NumberRange.new(10, 28),
	BODY_LIFT = NumberRange.new(18, 40),
	-- Its boss killed: a glob in the air and its line fade out over this long.
	LET_GO = 0.3,
	-- The screen's blink, in full within NEAR of the camera and none past FAR.
	SCREEN_TINT = Color3.fromRGB(255, 226, 218),
	SCREEN_NEAR = 60,
	SCREEN_FAR = 120,
})
-- The storm's flying layers and how many of each a second.
local STORM_RATES = table.freeze({
	Jet = Tune.STORM_JET_RATE,
	Pixels = Tune.STORM_PIXELS_RATE,
	Shreds = Tune.STORM_SHREDS_RATE,
	Core = Tune.STORM_CORE_RATE,
	Mist = Tune.STORM_MIST_RATE,
})

-- The tilt of each ring of thread round a ball of silk (a ball it winds, a glob), so no two lie the same way.
local RING_TILTS: { CFrame } = table.create(8)
for n = 1, 8 do
	RING_TILTS[n] = CFrame.Angles(n * 1.1, n * 2.3, 0)
end
-- Its silk is fine glowing thread (the user's pick from a bench of looks; the Strand part), THICK thick. A body its
-- web holds (an R6 one, by its root's frame) is laced from ankles to chest by two windings going opposite ways (LACE_TURNS round from
-- LACE_Y's first height up its root to its second, LACE_LENGTHS lengths each), and strung to the floor all round by a
-- thread from each of OVER's spots on it ({ how far up its root, where round it }) to a pin OUT off, flung out over
-- SHOOT one every STAGGER through a knot at its middle that hangs SAG slack and rings RING aside on a tug; they snap
-- off the body one every SNAP_STAGGER. A thread ends on a floor in three hairs FAN apart: a tie's (straight) from
-- SPLIT of its way, a strung one's from FOOT of its far half.
-- What a player wearing her body draws (the Brood set: EquipmentTricksController), smaller than hers and thrown far more
-- often, so lighter: no pool of light, no light at all under a stab (every few tenths of a second it strobed), fewer
-- crowns of floor.
local WORN = table.freeze({
	-- Her Stab at this size where the impale stabs the floor up.
	STAB_SIZE = 0.38,
	-- A blade going into a body: her jaws' hit at this size.
	HIT_SIZE = 0.35,
	HIT_PIXELS = NumberRange.new(10, 14),
	-- The impale's rear: a glint on every blade as it is raised (her wind-up, read on the body), at this size.
	GLINT_SIZE = 0.6,
	-- The impale: her landing at the size that puts its shock's corners on the reach (Slam's square shock stands
	-- SHOCK_SIDE times the size a side out, its echo ECHO times as far: measured from above, VFX.md 63), a cut out of
	-- every blade to CUT_SHARE of the reach, SPIKES of the floor pushed up all over the reach, a wave rolled to it. Her
	-- web is drawn WEB_DRAWN studs out (its spokes' ends) a unit of its size.
	SHOCK_SIDE = 17.5,
	ECHO = 1.69,
	WEB_DRAWN = 13,
	CUT_SHARE = 0.85,
	SPIKES = 12,
	SPIKE_HOLD = 1.2,
	-- Slabs of each of its two sizes built ahead (WarmImpale).
	WARM_SLABS = 24,
	WAVE_SPEED = 55,
	-- A body eaten: her crunch at this size; a meal's bead at FEED_SIZE, its trail this many a frame.
	CRUNCH_SIZE = 0.3,
	-- A bundle's own silk (WornSilk): its size to a player's bonds', and its shreds as it is torn.
	SILK_SIZE = 1.1,
	SHREDS = NumberRange.new(9, 11),
	FEED_SIZE = 0.3,
	FEED_TRAIL = 1,
	-- How long the kit may go unstepped before the tricks step it themselves (the lobby).
	DRIVEN_SECONDS = 0.2,
})

local SILK = table.freeze({
	THICK = 0.05,
	OVER = {
		{ -0.3, 0.3 },
		{ -1.4, 1.1 },
		{ -0.6, 1.9 },
		{ -2.2, 2.7 },
		{ -0.4, 3.5 },
		{ -1.6, 4.3 },
		{ -0.8, 5.1 },
		{ -2.3, 5.9 },
	},
	OUT = NumberRange.new(4.6, 7),
	SHOOT = 0.14,
	STAGGER = 0.03,
	SAG = 0.35,
	RING = 0.4,
	SNAP_STAGGER = 0.03,
	LACE_Y = { -2.9, 0.75 },
	LACE_TURNS = 3.5,
	LACE_LENGTHS = 34,
	FAN = 0.6,
	SPLIT = 0.72,
	FOOT = 0.45,
})

-- The black market's silk (tools/lobby/web_models.py, look B) on the same threads, to set beside the fine glowing
-- thread: the kit's StrandCut and BeadCut (solid silk ridged down each face, a bead of light cut as a gem) take the
-- place of Strand and Bead when LOOK is "Cut" and the kit holds them. Its threads are WIDE times as thick, and a hung
-- one ENDS times that where it is tied, thinning to its middle by JOIN's power of the way (the market's own). Each
-- length runs on OVERLAP of its width past both its ends: solid, a bend between two lengths showed a notch.
local CUT = table.freeze({
	LOOK = "Cut",
	WIDE = 2,
	ENDS = 2,
	JOIN = 2.6,
	OVERLAP = 0.3,
})

-- A boss's silk in a colour of its own (SetSilk): each length of thread keeps an almost white core (CORE of the way to the
-- colour at full strength) in a soft glow of the colour, a Beam GLOW_WIDE studs and GLOW_THICK times the thread wide, clearer
-- the weaker it is (X at no strength, Y at full). A glob is a pale ball under rings of thread in the colour. Its particles
-- are born as white as anybody's and die in the colour (TAIL of the way, by TURNS of their life, DARK darker at the end). A client whose share of effects is under GLOW_TIER
-- draws the core alone, tinted CORE_LOW instead.
-- Its web on the floor is a Part of its own under two pictures: the pale web, and its knots and rim in the colour.
local RED_SILK = table.freeze({
	-- Its core carries its own light (the fine neon Strand, not the market's cut one): lit by the cave, whose light is
	-- lanterns and dark, a pale thread was an orange one. So does a glob's ball.
	-- Well short of white: at white its bloom ate the red round it. CORE_WIDE of the width the same thread has in white.
	PURE = Color3.fromRGB(146, 120, 108),
	CORE_WIDE = 0.7,
	CORE = 0.12,
	CORE_LOW = 0.4,
	GLOW = "rbxassetid://73630841936567",
	GLOW_WIDE = 0.35,
	GLOW_THICK = 3.6,
	GLOW_TIER = 0.5,
	CLEAR = Vector2.new(0.75, 0),
	TAIL = Vector2.new(0.5, 1),
	TURNS = 0.16,
	DARK = 0.35,
	-- (Never quite white even as they are born: silk that lies piled on the floor adds up to a white sheet.)
	BIRTH = 0.12,
	RING = Vector2.new(0.35, 1),
	-- The share of the silk pieces it throws that are its colour.
	SHARDS = 0.45,
	-- The web's pictures (Assets/effects/spider/web_thread.png, web_red.png; the web's rim is WEB_RIM of the picture's half), how
	-- bright each is drawn (the colour's deep: light over the cave's green studs is orange), the power of the strength it
	-- clears by, and the most webs lying at once.
	WEB = "rbxassetid://139508874479676",
	WEB_RED = "rbxassetid://79285988944958",
	WEB_RIM = 0.8,
	WEB_PALE = Vector3.new(1.7, 1.75, 2.1),
	WEB_GLOW = 0.62,
	WEB_CLEARS = 1.7,
	WEB_PALE_CLEAR = 0.08,
	WEBS = 48,
	-- Thrown open over OPEN_SECONDS ({ share of it, size }), gone over FADE at its end.
	OPEN_SECONDS = 0.3,
	OPEN = table.freeze({ Vector2.new(0, 0.2), Vector2.new(0.3, 1.08), Vector2.new(0.6, 0.97), Vector2.new(1, 1) }),
	FADE = 0.6,
	-- Its storm's rope: ROPES threads ROPE_THICK thick in ROPE_LENGTHS lengths each, twisted ROPE_TURNS round as they run,
	-- ROPE_OUT studs apart where they leave it to where they land, and bent as a hose's water is (each length was thrown
	-- the way it pointed then). The particles that were the rope are thinned to JET of their rate.
	ROPES = 3,
	ROPE_LENGTHS = 8,
	ROPE_THICK = 0.13,
	ROPE_TURNS = 1.4,
	ROPE_OUT = Vector2.new(0.12, 0.9),
	ROPE_SPIN = 9,
	JET = 0.45,
	-- A web is taken by whoever asks within this of its middle (TakeWeb).
	TAKE_NEAR = 2,
})
-- The templates that are silk and nothing else: what a coloured silk paints.
local SILK_LAYERS = table.freeze({
	Charge = true,
	Spit = true,
	GlobTrail = true,
	Splat = true,
	Web = true,
	Line = true,
	Snap = true,
	Storm = true,
	StormHit = true,
	Wind = true,
	Cast = true,
	Bind = true,
})

-- `Strength`, 0 to 1: how much of its colour a boss's silk has.
export type TSilk = { Color: Color3, Strength: number }
type TSilkLook = {
	Silk: TSilk,
	Strand: BasePart,
	-- The same with its glow on every device, for the few threads a move is read by (TakeThreads).
	Lit: BasePart,
	-- The thread round a glob.
	Ring: BasePart,
	-- Ring and Lit: their copies are built once and never turned into Strand (Warm).
	Apart: { BasePart },
	Bead: BasePart,
	Glob: BasePart,
	Paint: fxPaint.TPaint,
	Core: Color3,
	Shard: Color3,
}
-- The glow of a length of thread, and how it was last laid.
type TGlow = { Beam: Beam, From: Attachment, To: Attachment, Length: number, Width: number }
-- A web of hers on the floor. Its Part lies flat: the pictures' right is its -X, their top its +Z.
type TWebPart = { Part: BasePart, Pale: Texture, Red: Texture, Side: number, Clear: number, Shown: number }
-- A web taken off the floor (TakeWeb): its Part is the taker's to move until Free.
export type TTakenWeb = {
	Center: Vector3,
	Normal: Vector3,
	Radius: number,
	Frame: CFrame,
	Part: BasePart,
	Fade: (share: number) -> (),
	Free: () -> (),
}

-- A crack being laid: its squares' places, how many are down, and what it owes of its rising pixels.
-- Size: a player's crack's squares and embers at that size (a worn stab's), nil for hers.
-- `Paint`: the kit's paint as each was set going (Painted), here and on a wave and a worn feed.
type TCrack = {
	Points: { Vector3 },
	Laid: number,
	Age: number,
	Cut: number,
	EmberOwed: number,
	-- The share of the usual pixels rising off it.
	Embers: number,
	Size: number?,
	Paint: fxPaint.TPaint?,
}
-- A blade whose swing is drawn: where its edge was last frame.
-- `Color`: what its slash cools to.
type TSwing = { Edge: () -> (Vector3?, Vector3?), EndsAt: number, Root: Vector3?, Tip: Vector3?, Color: Color3 }
type TSlash = { Mover: motorParts.TMover, Age: number, IsCooled: boolean, Color: Color3 }
type TWave = { Center: Vector3, Radius: number, Max: number, Speed: number, Owed: number, Paint: fxPaint.TPaint? }
-- Strings tying a sac to the floor: each from the sac (`From`) to the floor (`Out`, where it pins), when it is shot
-- out, and since when the whole set twangs or is gone, one string every Stagger. IsStill: pinned and rung out, so
-- nothing of it is written. A string is lengths
-- of fine thread (`Movers`; `Reach` is how far out it is drawn) or, in a place without that part, a Beam between two
-- attachments. `Egg` is a sac's own: the floor under it, the lace wound round its shell since LacedAt and the chords
-- hung between its threads.
type TAnchors = {
	Egg: { Floor: Vector3, Lace: { motorParts.TMover }, Chords: { motorParts.TMover }, LacedAt: number }?,
	Strings: {
		{
			Beam: Beam?,
			Shell: Attachment?,
			Floor: Attachment?,
			Movers: { motorParts.TMover }?,
			Reach: number,
			From: Vector3,
			Out: Vector3,
			StartsAt: number,
			IsPinned: boolean,
			IsLoose: boolean,
			-- Where its end on the thing is drawn: From, or falling from it once a sac's web lets go.
			Top: Vector3?,
		}
	},
	Width: number,
	TwangAt: number,
	GoneAt: number?,
	Stagger: number,
	-- How long each string takes to go once cut.
	Seconds: number,
	IsStill: boolean,
}
-- LetGoAge: its age when its boss died (spiderFx.LetGo), from when it fades instead of landing.
type TGlob = {
	Mover: motorParts.TMover?,
	-- In the fine thread: the rings whirling round it, and the threads it trails (two lengths each).
	Rings: { motorParts.TMover },
	Tails: { motorParts.TMover },
	From: Vector3,
	To: Vector3,
	Flight: number,
	Age: number,
	OnLand: (Vector3) -> (),
	LetGoAge: number?,
	-- How high its arc stands at its middle, where it was last frame, and where it last dropped a pixel.
	Arc: number,
	Last: Vector3,
	TrailAt: Vector3,
}
type TPatch = {
	Center: Vector3,
	Normal: Vector3,
	Radius: number,
	Seconds: number,
	Age: number,
	GlistenOwed: number,
	IsEnding: boolean,
	-- Drawn only (a player's silk, WornWeb): no body wades in it.
	IsDrawn: boolean?,
	-- A coloured silk's web, a Part of its own (SetSilk), how it lies, and since when it shivers (Shiver).
	Web: TWebPart?,
	Lies: CFrame?,
	ShakenAt: number?,
}
-- Faded: how far it has faded since its boss died (spiderFx.LetGo), held where it last was.
type TThread = {
	-- In the fine thread: its line's lengths. Without that part, a Beam between two attachments.
	Movers: { motorParts.TMover }?,
	Beam: Beam?,
	Sky: Attachment?,
	Body: Attachment?,
	Ends: () -> (Vector3?, Vector3?),
	Faded: number?,
	LastSky: Vector3?,
	LastBody: Vector3?,
	BeadOwed: number,
	-- When it last took its weight (Taut): it rings from then, bowing this far.
	TautAt: number?,
	Bow: number,
}
type TDaze = { Movers: { motorParts.TMover }, Head: () -> Vector3?, Seconds: number, Age: number, TrailAt: number }
-- The spray: `Aim` answers its spinnerets and the way they point each frame. `Lands` are moments of it still in the
-- air: where each meets the floor, and when.
type TStormLand = { At: number, Floor: Vector3, Normal: Vector3, Color: Color3 }
type TStorm = {
	Aim: () -> (Vector3?, Vector3?),
	EndsAt: number,
	Owed: { [string]: number },
	LandOwed: number,
	Lands: { TStormLand },
	-- A coloured silk's rope: its threads' lengths, and where it was thrown from and which way over its last moments,
	-- newest last.
	Rope: { motorParts.TMover }?,
	Thrown: { { At: number, From: Vector3, Way: Vector3 } },
	-- Its last moments, thinning to nothing (StormRunsDry): how long they are.
	DryFor: number?,
}
-- The ball it winds between its front blade tips (what `Tips` answers), swelling From to To studs of radius over
-- Seconds. LastLeft and LastRight: where each tip was off the ball's middle when it last laid a loop of thread.
type TWind = {
	Tips: () -> (Vector3?, Vector3?),
	Ball: motorParts.TMover?,
	-- The thread each tip holds to the ball: its left's, its right's.
	Feeds: { motorParts.TMover },
	-- The rings of thread wound onto it so far (RING_LENGTHS lengths each), and the age each went on at.
	Rings: { motorParts.TMover },
	RingAges: { number },
	From: number,
	To: number,
	Seconds: number,
	Age: number,
	Radius: number,
	Center: Vector3?,
	LastLeft: Vector3?,
	LastRight: Vector3?,
	IsSqueezed: boolean,
	-- Wound on its spinnerets: `Tips` answers the tail's tip and the way out of it, and one thread feeds the ball.
	IsSpun: boolean,
	FleckOwed: number,
	WispOwed: number,
	LetGoAge: number?,
}
-- A body's legs bound in its web (Lace): two windings of LACE_LENGTHS lengths. GoneAge: the age it was torn off at.
type TLace = {
	Key: any,
	Body: () -> CFrame?,
	Threads: { motorParts.TMover },
	Age: number,
	GoneAge: number?,
	WispOwed: number,
}
-- A line it hauls on (Line): LINE_NEAR lengths, the cord's LINE_LENGTHS, then its three hairs. Last: its ends as last
-- drawn, for what falls when it is let go. RungAt: when it was last yanked tight.
type TLine = {
	Key: any,
	Points: () -> { Vector3 }?,
	Movers: { motorParts.TMover },
	-- Of the cord, and how thick it is.
	Lengths: number,
	Thick: number,
	-- Its lengths are a cocoon's plain boxes, not her thread's mesh.
	IsPlain: boolean,
	From: Vector3?,
	To: Vector3?,
	RungAt: number,
	BeadOwed: number,
}
-- A loop of thread round a ball being wound: where it lies off the ball's middle.
type TWrap = { Mover: motorParts.TMover, Wind: TWind, Offset: CFrame, Length: number, Age: number }
-- A web in flight: the ball it is paid out of, its weights, its threads (each spoke's lengths, then each ring's
-- chords) and its knots, where they are and were a step ago: the ball's first, then each ring's, the weights' last.
-- HubFrom: how wide the ball left.
type TNet = {
	Hub: motorParts.TMover?,
	Weights: { motorParts.TMover },
	Threads: { motorParts.TMover },
	Knots: { Vector3 },
	Before: { Vector3 },
	From: Vector3,
	To: Vector3,
	Flight: number,
	Radius: number,
	HubFrom: number,
	Arc: number,
	-- Level and across its flight: what its ring of weights is turned about.
	Right: Vector3,
	Turn: number,
	Age: number,
	OnLand: (Vector3) -> (),
	HasLanded: boolean,
	LetGoAge: number?,
	TrailAt: Vector3,
	-- Whoever it caught stands here: lying landed, it is drawn in round them.
	Gather: Vector3?,
	-- The seconds its last step took: a knot's speed is how far it went then, so a longer step scales it up.
	LastStep: number,
}
-- A body its web holds: its thread (five lengths a strung thread, then its lace's two windings), and each strung
-- thread's pin on the floor and the way it rings.
-- An R6 body's limbs, for thread wound on it as it is posed (fitBody).
export type TLimbs = {
	Torso: BasePart?,
	LeftArm: BasePart?,
	RightArm: BasePart?,
	LeftLeg: BasePart?,
	RightLeg: BasePart?,
}
type TBind = {
	Key: any,
	Body: () -> CFrame?,
	Limbs: TLimbs?,
	Seconds: number,
	Age: number,
	Threads: { motorParts.TMover },
	Pins: { Vector3 },
	Sways: { Vector3 },
	-- How many threads have pinned and how many have snapped (both go in order).
	Pinned: number,
	Snapped: number,
	TugAt: number,
	WispOwed: number,
	HasBurst: boolean,
}
-- The line from its jaws to a body it is about to eat: its cord's lengths, then the three threads it ends in (nil
-- once dropped; the body's strings are anchors[Key]).
-- The line from its body to a sac (`Key`, the sac's): its cord's lengths, then the three threads it ends in on the
-- sac. Phase: where in the beat its pulse runs. IsLit: this beat's pulse has reached the sac.
type TTether = {
	Key: number,
	Ends: () -> (Vector3?, Vector3?),
	Movers: { motorParts.TMover },
	Phase: number,
	TwangAt: number,
	IsLit: boolean,
	LastFrom: Vector3?,
	LastTo: Vector3?,
	-- Its sac gone: the clock it was let go at, springing back into the body.
	SnapAt: number?,
}
-- Something thrown a second from where `Where` says, until it answers nil or its time is out. With a second point,
-- each particle is thrown from somewhere between the two (a blade's edge); `IsAimed`, the second is the way it is
-- thrown instead (out of its jaws).
type TRide = {
	Name: string,
	Where: () -> (Vector3?, Vector3?),
	IsAimed: boolean,
	Rates: { [string]: number },
	Owed: { [string]: number },
	EndsAt: number,
	-- The colour its BodyPixels are thrown in, when it rides a body.
	Body: Color3?,
	Paint: fxPaint.TPaint?,
}
-- A body wound shut (Cocoon), nearly as TWind's ball is. Share: how much of its winding this device draws. Pulls: the gulps
-- taken out of it. Last and Speed: its body's frame, last seen, and how fast that goes.
type TCocoon = {
	Key: any,
	Body: () -> CFrame?,
	Seconds: number,
	Balls: { motorParts.TMover },
	Threads: { motorParts.TMover },
	Lengths: number,
	Share: number,
	-- Frames since it burst.
	GoneFrames: number,
	-- Its thread in its body's frame as it was last wound, how long each length is, how wide that was (0: not yet), and
	-- how much of that width its lengths are drawn for now.
	Laid: { CFrame },
	LaidLong: { number },
	LaidWide: number,
	LaidDrawn: number,
	-- How big its silk is drawn (-1: not yet, since it starts at nothing).
	ShellWide: number,
	ShellTall: number,
	Age: number,
	PulledAt: number,
	Pulls: number,
	GoneAge: number?,
	Last: CFrame,
	Speed: number,
	FleckOwed: number,
}

-- A thread pulled through the air into a ball: `Near` its end at it.
type TPull = { Beam: Beam, Near: Attachment, Far: Attachment }

-- A web charged in a mouth (WebBall): `Mouth` answers where it is (Z out of it), `Tips` the blade tips silk is pulled off.
-- A thread on its way in (Drawn) comes from From, a place off the ball, round by Side, since At. LitAt: from when its lamp
-- may be lit again.
type TWebBall = {
	Key: any,
	Mouth: () -> CFrame?,
	Tips: () -> (Vector3?, Vector3?),
	Pumps: { number },
	Age: number,
	Pumped: number,
	Ball: motorParts.TMover?,
	Pulls: { TPull },
	Drawn: { { From: Vector3, Side: Vector3, At: number } },
	At: Attachment,
	Crust: ParticleEmitter,
	Glow: ParticleEmitter,
	LitAt: number,
	Center: Vector3?,
	-- Let go of: where to, how long that takes, and since when.
	To: Vector3?,
	Flight: number,
	ShotAt: number,
	ShotFrom: Vector3?,
	Paint: fxPaint.TPaint?,
}

-- A gulp going down (Sip): where it is by how far along its way (1 the core), how long it takes to get there, how big it
-- is drawn (1: seen from close), and the pixels it owes.
type TSip = {
	Along: (share: number) -> Vector3?,
	Seconds: number,
	Size: number,
	Age: number,
	Owed: number,
	-- The last of a row: its core's pixels are out in half a second.
	IsLast: boolean,
	Paint: fxPaint.TPaint?,
}

local random = Random.new()
local pieces = thrownPieces.NewPool("SpiderPieces", Tune.PIECES)
pieces.Landed = thrownPieces.BrickLanded
local slabs = brokenFloor.NewPool("SpiderSlabs", Tune.SLABS)
local slashParts = motorParts.NewPool("SpiderSlashes", Tune.SLASHES)
local globParts = motorParts.NewPool("SpiderGlobs", Tune.GLOBS)
local moteParts = motorParts.NewPool("SpiderMotes", Tune.DAZE_MOTES * 2)
local silkThreads = motorParts.NewPool("SpiderThreads", Tune.SILK_THREADS)
local silkBalls = motorParts.NewPool("SpiderSilk", Tune.SILK_BALLS)
-- Bodies wound shut (Cocoon), and the plain boxes they are wound in and hang by: thick enough to read as the thread's mesh.
local cocoonSilk = {
	All = {} :: { TCocoon },
	Pool = motorParts.NewPool("SpiderCocoon", Tune.PLAIN_THREADS),
	Box = nil :: BasePart?,
	IsWarm = false,
}
-- Webs charged in her mouth (WebBall), the threads pulled into them (kept here while no web has them), and their glowing
-- heart, made of the thrown ball's part HeartOf.
local webBalls = {
	All = {} :: { TWebBall },
	Pulls = {} :: { TPull },
	Heart = nil :: BasePart?,
	HeartOf = nil :: BasePart?,
}
-- The templates kept apart (TSilkLook.Apart) whose copies are all built (Warm).
local hasApart: { [BasePart]: boolean } = {}
local templates: Instance? = nil
-- Its templates as they are thrown: a fresh copy a burst a frame, on the clock Update is given (Utils/kitLayers).
local kit = kitLayers.New(FLOOR_SIZED)
local bricks: { BasePart } = {}
local boneBricks: { BasePart } = {}
local steelBricks: { BasePart } = {}
local silkBricks: { BasePart } = {}
local rubble: { BasePart } = {}
local slashTemplate: BasePart? = nil
local globTemplate: BasePart? = nil
local moteTemplate: BasePart? = nil
local threadTemplate: Beam? = nil
local beadTemplate: BasePart? = nil
local strandTemplate: BasePart? = nil
-- Each as the kit has it, white, and what a coloured silk's glow is cut from (SetSilk).
local plainStrand: BasePart? = nil
local plainBead: BasePart? = nil
local plainGlob: BasePart? = nil
local plainLit: BasePart? = nil
local isCut = false
local hasCast = false
-- The silk a boss's threads are in now (SetSilk; nil: white), each look made once, the glow round each length of thread,
-- and the webs' Parts not in use.
local look: TSilkLook? = nil
local looks: { TSilkLook } = {}
local glows: { [motorParts.TMover]: TGlow } = {}
local freeWebs: { TWebPart } = {}
local webCount = 0
local webFolder: Folder? = nil
local hasWarned = false
local cracks: { TCrack } = {}
local swings: { TSwing } = {}
local slashes: { TSlash } = {}
local waves: { TWave } = {}
local anchors: { [any]: TAnchors } = {}
local winds: { TWind } = {}
local wraps: { TWrap } = {}
local nets: { TNet } = {}
local binds: { TBind } = {}
local laces: { TLace } = {}
local lines: { TLine } = {}
local tethers: { TTether } = {}
local globs: { TGlob } = {}
local patches: { TPatch } = {}
-- A player's meals running down (WornFeed).
type TWornFeed = { Along: (share: number) -> Vector3?, Seconds: number, Age: number, Paint: fxPaint.TPaint? }
local wornFeeds: { TWornFeed } = {}
-- os.clock when something last stepped the kit (Update): in the lobby nothing does, and the tricks step it.
local updatedAt = -math.huge
local threads: { TThread } = {}
local dazes: { TDaze } = {}
local rides: { TRide } = {}
local storms: { TStorm } = {}
local sips: { TSip } = {}
-- Each floor layer's emitter, and the colour key it was last tinted to.
local tinted: { [ParticleEmitter]: number } = {}
local sequences: { [number]: ColorSequence } = {}
-- The kit's one light and its wash over the screen, each with its last flash: how strong, since when, for how long.
local lamp = {
	Light = nil :: PointLight?,
	Holder = nil :: Attachment?,
	Peak = 0,
	From = 0,
	Seconds = 1,
	Range = 0,
}
local wash = { Effect = nil :: ColorCorrectionEffect?, Peak = 0, From = 0, Seconds = 1 }
-- A blow's later beats, run on the kit's clock as each comes due (never task.delay: a stopped clock holds them).
local laters: fxLater.TCalls = {}
local clock = 0
local cameraPosition = Vector3.zero

-- ============================== Helpers ==============================

-- `range` at `strength`: its X at none, its Y at full.
local function atStrength(range: Vector2, strength: number): number
	return range.X + (range.Y - range.X) * strength
end

local function children(folder: Instance?, into: { BasePart })
	if not folder then return end
	for _, child in folder:GetChildren() do
		if child:IsA("BasePart") then into[#into + 1] = child end
	end
end

local function firstPart(folder: Instance?): BasePart?
	return if folder then folder:FindFirstChildWhichIsA("BasePart") else nil
end

-- A length of `strand` as a plain box: no mesh file, and a little darker.
function cocoonSilk.Of(strand: BasePart): BasePart
	local part = strand:Clone()
	local was = part:FindFirstChildOfClass("SpecialMesh")
	if was then was:Destroy() end
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Brick
	mesh.Parent = part
	part.Color = strand.Color:Lerp(Tune.PLAIN_SHADE, 0.4)
	return part
end

-- The kit's layers; false (said once) while they are not in the place, when the spider draws nothing of its own. A
-- miss is asked again, so templates that reach the client late are still found.
local function ready(): boolean
	if templates then return true end

	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local found = if effects then effects:FindFirstChild(KIT) else nil
	local isComplete = found ~= nil
	if found then
		for _, name in LAYERS do
			if not found:FindFirstChild(name) then isComplete = false end
		end
	end
	if not found or not isComplete then
		if not hasWarned then
			hasWarned = true
			warn(`[spiderFx] no ReplicatedStorage.Effects.{KIT}; the Spider Queen draws no effects`)
		end
		return false
	end

	children(found:FindFirstChild("Debris"), bricks)
	children(found:FindFirstChild("Bones"), boneBricks)
	children(found:FindFirstChild("Steel"), steelBricks)
	children(found:FindFirstChild("Silk"), silkBricks)
	children(found:FindFirstChild("Rubble"), rubble)
	table.sort(rubble, function(a, b)
		return a.Size.X < b.Size.X
	end)
	slashTemplate = firstPart(found:FindFirstChild("Slash"))
	globTemplate = firstPart(found:FindFirstChild("Glob"))
	moteTemplate = firstPart(found:FindFirstChild("Mote"))
	local threadFolder = found:FindFirstChild("Thread")
	threadTemplate = if threadFolder then threadFolder:FindFirstChildOfClass("Beam") else nil
	local cutStrand = if CUT.LOOK == "Cut" then firstPart(found:FindFirstChild("StrandCut")) else nil
	local cutBead = if CUT.LOOK == "Cut" then firstPart(found:FindFirstChild("BeadCut")) else nil
	isCut = cutStrand ~= nil and cutBead ~= nil
	beadTemplate = if isCut then cutBead else firstPart(found:FindFirstChild("Bead"))
	strandTemplate = if isCut then cutStrand else firstPart(found:FindFirstChild("Strand"))
	plainStrand, plainBead, plainGlob = strandTemplate, beadTemplate, globTemplate
	plainLit = firstPart(found:FindFirstChild("Strand"))
	if strandTemplate then cocoonSilk.Box = cocoonSilk.Of(strandTemplate) end
	hasCast = strandTemplate ~= nil and beadTemplate ~= nil and globTemplate ~= nil
	for _, name in CAST_LAYERS do
		if not found:FindFirstChild(name) then hasCast = false end
	end

	local holder = Instance.new("Attachment")
	holder.Name = "SpiderFxLight"
	holder.Parent = Workspace.Terrain
	lamp.Holder = holder
	local made = Instance.new("PointLight")
	made.Name = "SpiderFxLight"
	made.Color = Tune.FLAME
	made.Shadows = false
	made.Enabled = false
	made.Parent = holder
	lamp.Light = made
	templates = found
	kit.Templates = found
	return true
end

local function placeSized(name: string, size: number, at: Vector3, up: Vector3?): TLayers
	local worn = look
	if not worn or kit.Paint or not SILK_LAYERS[name] then return kitLayers.PlaceSized(kit, name, size, at, up) end

	kit.Paint = worn.Paint
	local found = kitLayers.PlaceSized(kit, name, size, at, up)
	kit.Paint = nil
	return found
end

local function place(name: string, at: Vector3, up: Vector3?): TLayers
	return placeSized(name, 1, at, up)
end

local function colorKey(color: Color3): number
	return math.floor(color.R * 255 + 0.5) * 65536
		+ math.floor(color.G * 255 + 0.5) * 256
		+ math.floor(color.B * 255 + 0.5)
end

-- Recolours a template's floor layers to `color`, each pulled its own share toward its tone; skipped when unchanged.
local function tint(found: TLayers, color: Color3)
	for layer, pull in FLOOR_LAYERS do
		local emitter = found.Emitters[layer]
		if not emitter then continue end
		local shade = color:Lerp(pull.To, pull.Share)
		local key = colorKey(shade)
		if tinted[emitter] == key then continue end
		tinted[emitter] = key
		local sequence = sequences[key]
		if not sequence then
			sequence = ColorSequence.new(shade)
			sequences[key] = sequence
		end
		emitter.Color = sequence
	end
end

-- Recolours a template's BodyPixels to `color`, the body they are knocked off; skipped when unchanged.
local function tintBody(found: TLayers, color: Color3)
	local emitter = found.Emitters.BodyPixels
	if not emitter then return end
	local shade = color:Lerp(WHITE, Tune.BODY_PALE)
	local key = -colorKey(shade) - 1
	if tinted[emitter] == key then return end
	tinted[emitter] = key
	local sequence = sequences[key]
	if not sequence then
		sequence = ColorSequence.new({
			ColorSequenceKeypoint.new(0, shade:Lerp(WHITE, Tune.BODY_HOT)),
			ColorSequenceKeypoint.new(0.2, shade),
			ColorSequenceKeypoint.new(1, shade),
		})
		sequences[key] = sequence
	end
	emitter.Color = sequence
end

local function near(at: Vector3, reach: number): boolean
	return (at - cameraPosition).Magnitude <= reach
end

local function smooth(u: number): number
	local t = math.clamp(u, 0, 1)
	return t * t * (3 - 2 * t)
end

-- 0 to 1 running a little past it and back.
local function backOut(u: number): number
	local t = math.clamp(u, 0, 1) - 1
	return 1 + t * t * (2.7 * t + 1.7)
end

-- Where a length of thread from `from` to `to` lies: at its middle, along it.
local function threadFrame(from: Vector3, to: Vector3): CFrame
	local span = to - from
	local up = if math.abs(span.Y) > 0.99 * span.Magnitude then Vector3.xAxis else UP
	return CFrame.lookAt(from:Lerp(to, 0.5), to, up)
end

-- A thread's glow put along a length of it; written only as it changes, for most threads keep their length.
local function layGlow(glow: TGlow, length: number, thick: number)
	if math.abs(glow.Length - length) > 0.03 then
		glow.Length = length
		local half = Vector3.new(0, 0, length / 2)
		glow.From.Position = half
		glow.To.Position = -half
	end
	-- A thread thinned to nothing has no glow left round it.
	local width = if thick > 1e-3 and length > 0
		then (RED_SILK.GLOW_WIDE + thick * RED_SILK.GLOW_THICK) * math.min(thick / 0.05, 1)
		else 0
	if math.abs(glow.Width - width) < 0.02 then return end
	glow.Width = width
	glow.Beam.Width0 = width
	glow.Beam.Width1 = width
end

-- A length of thread laid from `from` to `to`, `thick` across; one of no length is not there. In the market's look
-- its ridges stand toward `face` (what it lies on faces that way), or up.
local function layThread(mover: motorParts.TMover, from: Vector3, to: Vector3, thick: number, face: Vector3?)
	local span = to - from
	local length = span.Magnitude
	local mesh = mover.Mesh
	if length < 1e-3 then
		if mesh then mesh.Scale = Vector3.zero end
		local glow = glows[mover]
		if glow then layGlow(glow, 0, 0) end
		return
	end
	if not isCut then
		mover.Joint.Transform = threadFrame(from, to)
		if mesh then mesh.Scale = Vector3.new(thick, thick, length) end
		return
	end

	thick *= CUT.WIDE
	-- A face along the thread has no way across it: lookAt would turn it to NaN.
	local isFaced = face ~= nil and face:Cross(span).Magnitude > 0.2 * length * face.Magnitude
	mover.Joint.Transform = if isFaced and face
		then CFrame.lookAt(from:Lerp(to, 0.5), to, face)
		else threadFrame(from, to)
	local glow = glows[mover]
	local core = if glow then thick * RED_SILK.CORE_WIDE else thick
	if mesh then mesh.Scale = Vector3.new(core, core, length + core * CUT.OVERLAP * 2) end
	if glow then layGlow(glow, length, thick) end
end

-- How much thicker a thread tied at both ends is `along` of its way (0 to 1): in the market's look ENDS times at its
-- ties and its own width at its middle; 1 in the fine thread.
local function tiedWidth(along: number): number
	if not isCut then return 1 end

	return 1 + (CUT.ENDS - 1) * math.abs(2 * along - 1) ^ CUT.JOIN
end

-- `count` lengths of `template` off the pool onto the end of `into`; past the pool's limit the rest are not drawn.
local function takeThreads(into: { motorParts.TMover }, count: number, template: BasePart)
	for _ = 1, count do
		local mover = motorParts.Take(silkThreads, template)
		if not mover then return end
		into[#into + 1] = mover
		if not look or glows[mover] then continue end
		-- A coloured silk's thread has its glow in it (newLook), kept with it from the first time it is taken.
		local beam = mover.Part:FindFirstChildOfClass("Beam")
		if not beam then continue end
		glows[mover] = {
			Beam = beam,
			From = beam.Attachment0 :: Attachment,
			To = beam.Attachment1 :: Attachment,
			Length = 0,
			Width = 0,
		}
	end
end

local function freeThread(mover: motorParts.TMover)
	motorParts.Release(silkThreads, mover)
end

-- `count` plain parts of `template` onto the end of `into`.
function cocoonSilk.Take(into: { motorParts.TMover }, count: number, template: BasePart?)
	if not template then return end
	for _ = 1, count do
		local mover = motorParts.Take(cocoonSilk.Pool, template)
		if not mover then return end
		into[#into + 1] = mover
	end
end

function cocoonSilk.Free(movers: { motorParts.TMover })
	for _, mover in movers do
		motorParts.Release(cocoonSilk.Pool, mover)
	end
	table.clear(movers)
end

-- An R6 body's outline in its root's frame, `angle` round it at `y` up it and `wide` times as far out: its legs below
-- its hips, its trunk and arms above. A rounded box, so what is wound on lies against its faces.
local function hull(y: number, angle: number, wide: number): Vector3
	local upper = smooth((y + 1.3) / 0.6)
	local c, s = math.cos(angle), math.sin(angle)
	return Vector3.new(
		math.sign(c) * math.abs(c) ^ (2 / 3) * (1.2 + 1.15 * upper) * wide,
		y,
		math.sign(s) * math.abs(s) ^ (2 / 3) * (0.68 + 0.02 * upper) * wide
	)
end

-- A held body as its limbs are posed this frame (fitBody), for bodyHull: its trunk's frame, its legs' (at their
-- middle) and how far each arm hangs at its side (1) rather than raised (0).
local fitted = { Upper = CFrame.identity, Lower = CFrame.identity, Left = 1, Right = 1 }

-- How far `arm` hangs at the side of a trunk facing `up`: a gun held on the aim raises both arms off it. Swung out
-- past about 40 degrees (a dot of 0.75) it no longer counts, and the idle's swing of a few degrees still hangs.
local function hangOf(arm: BasePart?, up: Vector3): number
	if not arm then return 0 end
	return smooth((arm.CFrame.UpVector:Dot(up) - 0.75) / 0.2)
end

-- Fits bodyHull to a body whose root's frame is `frame`, on `limbs` where it has them: a body's trunk leans and its
-- arms come up on its aim, so its root's frame alone winds thread through it and round arms that are not there.
local function fitBody(frame: CFrame, limbs: TLimbs?)
	local torso = if limbs then limbs.Torso else nil
	if not limbs or not torso then
		fitted.Upper, fitted.Lower = frame, frame * CFrame.new(0, -2, 0)
		fitted.Left, fitted.Right = 1, 1
		return
	end

	local upper = torso.CFrame
	local left, right = limbs.LeftLeg, limbs.RightLeg
	local lower = upper * CFrame.new(0, -2, 0)
	if left and right then
		local leftFrame, rightFrame = left.CFrame, right.CFrame
		local up = (leftFrame.UpVector + rightFrame.UpVector).Unit
		local side = upper.RightVector
		side = (side - up * side:Dot(up)).Unit
		lower = CFrame.fromMatrix((leftFrame.Position + rightFrame.Position) * 0.5, side, up)
	end
	local trunkUp = upper.UpVector
	fitted.Upper, fitted.Lower = upper, lower
	fitted.Left, fitted.Right = hangOf(limbs.LeftArm, trunkUp), hangOf(limbs.RightArm, trunkUp)
end

-- `hull` in the world on the body fitBody last fitted (windRound with CFrame.identity): its legs on their own frame,
-- its trunk on its own, and an arm's side as wide as hull's only while that arm hangs (raised, it is wound under).
local function bodyHull(y: number, angle: number, wide: number): Vector3
	local upper = smooth((y + 1.3) / 0.6)
	local c, s = math.cos(angle), math.sin(angle)
	local x = math.sign(c) * math.abs(c) ^ (2 / 3) * wide
	local z = math.sign(s) * math.abs(s) ^ (2 / 3) * wide
	local arm = if c > 0 then fitted.Right else fitted.Left
	local onTrunk = Vector3.new(x * (1.2 + 1.15 * arm), y, z * 0.7)
	if upper >= 1 then return fitted.Upper:PointToWorldSpace(onTrunk) end
	local legs = fitted.Lower:PointToWorldSpace(Vector3.new(x * 1.2, y + 2, z * 0.68))
	if upper <= 0 then return legs end

	return legs:Lerp(fitted.Upper:PointToWorldSpace(onTrunk), upper)
end

-- A sac's shell as `hull` is a body's: `angle` round it, `y` up from the floor under it, `wide` times as far out.
local function sacShell(y: number, angle: number, wide: number): Vector3
	local lean = (y - Tune.SAC_MID) / Tune.SAC_TALL
	local out = Tune.SAC_WIDE
		* math.sqrt(math.max(1 - lean * lean, 0))
		* (1 - Tune.SAC_POINT * math.max(lean, 0))
		* wide
	return Vector3.new(math.cos(angle) * out, y, math.sin(angle) * out)
end

-- Thread wound round something on `strands` from `base` on (`frame` its frame, `outline` its shape there: hull or
-- sacShell): `lengths` lengths from `low` up it to `high`, `turns` round it starting `turn` round, `wound` of the way
-- on and `wide` times its outline.
local function windRound(
	strands: { motorParts.TMover },
	base: number,
	lengths: number,
	frame: CFrame,
	outline: (y: number, angle: number, wide: number) -> Vector3,
	low: number,
	high: number,
	turn: number,
	turns: number,
	wound: number,
	wide: number,
	thick: number
)
	local last = frame:PointToWorldSpace(outline(low, turn, wide))
	for n = 1, lengths do
		local share = math.min(n / lengths, wound)
		local angle = turn + turns * 2 * math.pi * share
		local y = low + (high - low) * share
		local point = frame:PointToWorldSpace(outline(y, angle, wide))
		local mover = strands[base + n]
		if mover and share > (n - 1) / lengths then
			-- Lying on what it is wound round: its face out from the middle of it there.
			local face = if isCut then point - frame:PointToWorldSpace(outline(y, angle, 0)) else nil
			layThread(mover, last, point, thick, face)
		end
		last = point
	end
end

-- Where a string leaving `from` going `out` (level) pins to the floor `far` off; `frame` is the body's root's.
local function pinOut(frame: CFrame, from: Vector3, out: Vector3, far: number): Vector3
	local reached = from + out * far
	return (floorUnder(reached) or Vector3.new(reached.X, frame.Y - 3, reached.Z)) + UP * 0.12
end

-- A ring of thread round a ball of silk on `movers` (RING_LENGTHS of them after `base`): round `ball`'s middle at
-- `radius`, tilted by `tilt`, `drawn` of the way round, the ball squashed `flat` across and `long` along its own Z.
local function layRing(
	movers: { motorParts.TMover },
	base: number,
	ball: CFrame,
	tilt: CFrame,
	radius: number,
	flat: number,
	long: number,
	drawn: number,
	thick: number
)
	local lengths = Tune.RING_LENGTHS
	local last = ball * (tilt * Vector3.new(radius, 0, 0) * Vector3.new(flat, flat, long))
	for n = 1, lengths do
		local share = math.min(n / lengths, drawn)
		local angle = share * 2 * math.pi
		local on = tilt * Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
		local point = ball * (on * Vector3.new(flat, flat, long))
		local mover = movers[base + n]
		if mover and share > (n - 1) / lengths then layThread(mover, last, point, thick, point - ball.Position) end
		last = point
	end
end

-- A cord of fine thread on `movers` (`lengths` of them after `base`) from `from` to `to`: hanging `sag` studs low at
-- its middle and bowed `bow` aside there (it rings), with a hump `hump` high travelling it, now `wave` of the way
-- along (outside 0 to 1: none), where it is drawn thicker.
local function layCord(
	movers: { motorParts.TMover },
	base: number,
	lengths: number,
	from: Vector3,
	to: Vector3,
	sag: number,
	bow: number,
	wave: number,
	hump: number,
	thick: number
)
	local way = to - from
	local side = way:Cross(UP)
	side = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis
	local over = if way.Magnitude > 1e-3 then side:Cross(way.Unit) else UP
	local last, lastSwell = from, 0
	for n = 1, lengths do
		local along = n / lengths
		local arch = math.sin(math.pi * along)
		local swell = smooth(1 - math.abs(along - wave) / Tune.CORD_HUMP)
		local point = from + way * along + over * (hump * swell * arch) - UP * (sag * arch) + side * (bow * arch)
		local mover = movers[base + n]
		if mover then
			layThread(mover, last, point, thick * (1 + math.max(swell, lastSwell)) * tiedWidth((n - 0.5) / lengths))
		end
		last, lastSwell = point, swell
	end
end
-- A fine thread's end on the floor, on `movers` after `base`: three hairs from `split` to `tip`, the outer two `side`
-- to either side of it.
local function layToes(
	movers: { motorParts.TMover },
	base: number,
	split: Vector3,
	tip: Vector3,
	side: Vector3,
	thick: number
)
	for k = 1, 3 do
		local toe = movers[base + k]
		if toe then layThread(toe, split, tip + side * (k - 2), thick) end
	end
end

-- A tie laid on `movers`: a fine thread from `from` on the thing to `pin` on the floor, `reach` of the way out and
-- `swell` times as thick (it rings), splitting in three for the last of its way.
local function layTie(movers: { motorParts.TMover }, from: Vector3, pin: Vector3, reach: number, swell: number)
	local side = (pin - from):Cross(UP)
	side = if side.Magnitude > 1e-3 then side.Unit * SILK.FAN else Vector3.zero
	local thick = SILK.THICK * swell
	local split = from:Lerp(pin, math.min(reach, SILK.SPLIT))
	local trunk = movers[1]
	if trunk then layThread(trunk, from, split, thick) end
	local spread = math.max(reach - SILK.SPLIT, 0) / (1 - SILK.SPLIT)
	layToes(movers, 1, split, from:Lerp(pin, reach), side * spread, thick)
end

-- Throws `count` of `from` out of `at` over a floor at `floorY`, in `color` (or their own).
local function throw(
	from: { BasePart },
	color: Color3?,
	at: Vector3,
	floorY: number,
	count: number,
	out: NumberRange,
	lift: NumberRange,
	spread: number
)
	if #from == 0 then return end
	for _ = 1, thrownPieces.Allowed(pieces, count, (at - cameraPosition).Magnitude) do
		local turn = random:NextNumber(0, math.pi * 2)
		local direction = Vector3.new(math.cos(turn), 0, math.sin(turn))
		thrownPieces.Throw(
			pieces,
			from[random:NextInteger(1, #from)],
			color,
			at + direction * random:NextNumber(0, spread) + UP * 0.6,
			direction * between(out) + UP * between(lift),
			floorY
		)
	end
end

-- Pieces of silk thrown out of `at`, some of them in a coloured silk's colour.
local function throwSilk(
	at: Vector3,
	floorY: number,
	count: number,
	out: NumberRange,
	lift: NumberRange,
	spread: number
)
	local worn = look
	local red = if worn then math.round(count * RED_SILK.SHARDS) else 0
	throw(silkBricks, if worn then worn.Core else nil, at, floorY, count - red, out, lift, spread)
	if worn and red > 0 then throw(silkBricks, worn.Shard, at, floorY, red, out, lift, spread) end
end

-- The world lit warm for a blink: its landings, a blade's cut and its fall only (a light every stab of eight read as
-- a strobe).
local function flashLight(at: Vector3, brightness: number, range: number, seconds: number)
	local made, holder = lamp.Light, lamp.Holder
	if not made or not holder or not near(at, Tune.LIGHT_REACH) then return end
	holder.WorldPosition = at + UP * 3
	made.Color = fxPaint.Color(Tune.FLAME, kit.Paint)
	made.Range = range
	made.Brightness = brightness
	made.Enabled = true
	lamp.Peak, lamp.From, lamp.Seconds, lamp.Range = brightness, clock, seconds, range
end

local function flashScreen(at: Vector3, strength: number, seconds: number)
	local distance = (at - cameraPosition).Magnitude
	local share = if distance <= Tune.SCREEN_NEAR
		then 1
		else math.max(1 - (distance - Tune.SCREEN_NEAR) / (Tune.SCREEN_FAR - Tune.SCREEN_NEAR), 0)
	if share <= 0 then return end
	local effect = wash.Effect
	if not effect then
		effect = Instance.new("ColorCorrectionEffect")
		effect.Name = "SpiderFxScreen"
		effect.TintColor = Tune.SCREEN_TINT
		effect.Parent = Lighting
		wash.Effect = effect
	end
	wash.Peak, wash.From, wash.Seconds = strength * share, clock, seconds
end

-- A crack in the floor from `from` to `to` (both on it), laid along its line over `cut` seconds; with `color` (the
-- floor's) chunks of it are pushed up either side. `size` draws its squares and embers smaller (a player's); `embers`, that
-- share of the pixels off it.
local function crack(from: Vector3, to: Vector3, cut: number, color: Color3?, size: number?, embers: number?)
	local line = to - from
	local length = line.Magnitude
	if length < 0.2 or not near(from, Tune.RANGE) then return end
	local side = line:Cross(UP)
	side = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis
	local count = math.clamp(math.ceil(length / Tune.CRACK_STEP) + 1, 2, Tune.CRACK_SQUARES)
	local lift = UP * Tune.CRACK_LIFT

	local points: { Vector3 } = table.create(count)
	for i = 1, count do
		local share = (i - 1) / (count - 1)
		local sway = if i > 1 then random:NextNumber(-Tune.CRACK_SWAY, Tune.CRACK_SWAY) else 0
		local point = from + line * share + side * sway
		points[i] = point + lift
		if not color or #rubble == 0 or not near(point, Tune.SLAB_RANGE) then continue end
		for _, sign in SIDES do
			if random:NextNumber() > Tune.CRACK_SLAB_CHANCE then continue end
			brokenFloor.Push(
				slabs,
				rubble[random:NextInteger(1, math.min(2, #rubble))],
				color,
				point + side * sign * Tune.CRACK_SLAB_OUT * random:NextNumber(0.8, 1.3),
				point + UP,
				cut * share,
				Tune.CRACK_SLAB_HOLD
			)
		end
	end

	cracks[#cracks + 1] = {
		Points = points,
		Laid = 0,
		Age = 0,
		Cut = math.max(cut, 0.01),
		EmberOwed = 0,
		Embers = embers or 1,
		Size = size,
		Paint = kit.Paint,
	}
end

-- A wave rolling out along the floor from `center` to `radius` at `speed`, tearing it up as it goes.
local function wave(center: Vector3, radius: number, speed: number)
	waves[#waves + 1] = { Center = center, Radius = 2, Max = radius, Speed = speed, Owed = 0, Paint = kit.Paint }
end

-- `run` once `delay` seconds of the kit's clock have passed: a blow's beats that are code's (pieces, chunks), under the
-- paint the kit has now (Painted).
local function later(delay: number, run: () -> ())
	fxLater.Add(laters, clock + delay, kitLayers.Carried(kit, run))
end

-- The floor's dust thrown flat along it from `floor`, `count` puffs round it, each its own throw.
local function dustRing(floor: Vector3, normal: Vector3, color: Color3, count: number, size: number)
	local turn = random:NextNumber(0, math.pi * 2)
	for i = 1, count do
		local angle = turn + (i + random:NextNumber(-0.25, 0.25)) / count * math.pi * 2
		local along = Vector3.new(math.cos(angle), 0.08, math.sin(angle))
		local found = placeSized("Front", size, floor + normal * 0.6, along)
		tint(found, color)
		emit(found, "DustFlat", 1)
	end
end

local function ride(
	name: string,
	where: () -> (Vector3?, Vector3?),
	seconds: number,
	rates: { [string]: number },
	isAimed: boolean?,
	body: Color3?
)
	rides[#rides + 1] = {
		Name = name,
		Where = where,
		IsAimed = isAimed == true,
		Rates = rates,
		Owed = {},
		EndsAt = clock + seconds,
		Body = body,
		Paint = kit.Paint,
	}
end

-- Where the middle of a net's ring of weights is at `t` of its flight (thrown hard: most of the way early, on its
-- arc), and the way it is going there.
local function netCenter(net: TNet, t: number): (Vector3, Vector3)
	local gone = 1 - (1 - t) ^ Tune.NET_HARD
	local span = net.To + UP * Tune.NET_LIFT - net.From
	local rise = net.Arc * 4
	return net.From + span * gone + UP * (rise * gone * (1 - gone)), (span + UP * (rise * (1 - 2 * gone))).Unit
end

-- Strings shot out from `froms` to `pins` on the floor, one every ANCHOR_STAGGER, `width` wide, under `key` (twanged
-- and cut by it).
local function tie(key: any, froms: { Vector3 }, pins: { Vector3 }, width: number)
	local strand = strandTemplate
	local strings = {}
	for i, from in froms do
		local beam, shell, foot, movers = nil, nil, nil, nil
		if strand then
			movers = {}
			takeThreads(movers, 4, strand)
		else
			beam = spiderFx.SilkBeam()
			if not beam then continue end
			shell = Instance.new("Attachment")
			shell.Name = "SpiderAnchorShell"
			shell.WorldPosition = from
			shell.Parent = Workspace.Terrain
			foot = Instance.new("Attachment")
			foot.Name = "SpiderAnchorFloor"
			foot.WorldPosition = from
			foot.Parent = Workspace.Terrain
			beam.Attachment0 = shell
			beam.Attachment1 = foot
			beam.Width0 = width
			beam.Width1 = width
			beam.Parent = shell
		end
		strings[#strings + 1] = {
			Beam = beam,
			Shell = shell,
			Floor = foot,
			Movers = movers,
			Reach = 0,
			From = from,
			Out = pins[i] + UP * 0.1,
			StartsAt = clock + (i - 1) * Tune.ANCHOR_STAGGER,
			IsPinned = false,
			IsLoose = false,
			Top = nil,
		}
	end
	anchors[key] = {
		Egg = nil,
		Strings = strings,
		Width = width,
		TwangAt = -math.huge,
		GoneAt = nil,
		Stagger = 0,
		Seconds = Tune.ANCHOR_GONE,
		IsStill = false,
	}
end

-- The strings under `key` let go and whip back off the floor, one every `stagger` seconds.
local function cut(key: any, stagger: number)
	local found = anchors[key]
	if not found or found.GoneAt then return end
	found.GoneAt = clock
	found.Stagger = stagger
	found.IsStill = false
end

-- The strings under `key` plucked: they ring.
local function twang(key: any)
	local found = anchors[key]
	if not found then return end
	found.TwangAt = clock
	found.IsStill = false
end

-- The line let go: its lowest stretch falls as pixels and wisps.
local function dropThread(sky: Vector3, body: Vector3)
	local way = sky - body
	local reach = math.min(way.Magnitude, Tune.THREAD_FALL_REACH)
	if reach < 1 or not near(body, Tune.RANGE) then return end
	local along = way.Unit
	for at = 0, reach, Tune.THREAD_FALL_EVERY do
		local found = place("Line", body + along * at)
		emit(found, "Fall", 2)
		if random:NextNumber() < 0.5 then emit(found, "Shreds", 1) end
	end
end

-- A ball of silk thrown from `from` onto `to` over `flight` seconds on an arc `arc` high at its middle: rings of
-- thread whirling round it, trailing threads (stepGlobs flies it). `onLand` runs where it lands, drawn or not.
local function throwGlob(from: Vector3, to: Vector3, flight: number, arc: number, onLand: (Vector3) -> ()): TGlob
	local isReady = ready()
	local template, strand = globTemplate, strandTemplate
	local mover = if isReady and template then motorParts.Take(globParts, template) else nil
	if mover then mover.Part.Transparency = 0 end
	local rings, tails = {}, {}
	if mover and strand then
		takeThreads(rings, Tune.GLOB_RINGS * Tune.RING_LENGTHS, if look then look.Ring else strand)
		takeThreads(tails, Tune.GLOB_TAILS * 2, strand)
	end
	local glob: TGlob = {
		Mover = mover,
		Rings = rings,
		Tails = tails,
		From = from,
		To = to,
		Flight = math.max(flight, 0.05),
		Age = 0,
		OnLand = onLand,
		LetGoAge = nil,
		Arc = arc,
		Last = from,
		TrailAt = from,
	}
	globs[#globs + 1] = glob
	return glob
end
-- ============================== Its weight ==============================

-- Once a frame while it is up: its thread built ahead (motorParts.WarmWhole), so a Brood's sacs landing take lengths
-- already there instead of building hundreds in one frame.
function spiderFx.Warm(most: number?): boolean
	if not ready() then return false end
	local strand = strandTemplate
	if not strand then return false end
	local perCall = most or Tune.SILK_WARM_FRAME
	-- A coloured silk's shot is wound in rings of another shade, and the line she hangs from glows on every device: a volley's
	-- and a line's are kept apart, once, or each had its threads destroyed for its own and WarmWhole turned them back.
	local apart = if look then look.Apart else nil
	if apart then
		for index, other in apart do
			if hasApart[other] or other == strand then continue end
			local count = if index == 1 then Tune.SILK_RINGS else Tune.SILK_LIT
			hasApart[other] = motorParts.WarmFree(silkThreads, other, count, perCall, true, apart)
			return false
		end
	end
	if not motorParts.WarmWhole(silkThreads, strand, perCall, apart) then return false end
	-- (The red Queen winds no cocoon.)
	local box = cocoonSilk.Box
	if look or cocoonSilk.IsWarm or not box then return true end
	cocoonSilk.IsWarm = motorParts.WarmFree(cocoonSilk.Pool, box, Tune.PLAIN_THREADS, perCall)
	return cocoonSilk.IsWarm
end

-- As Warm, while the way leads to her: a few a frame through a wave, or her entrance built it all (a phone's 40 ms a frame).
-- `isHere`: a boss is in the arena already, so it is wanted sooner.
function spiderFx.WarmAhead(isHere: boolean): boolean
	return spiderFx.Warm(if isHere then Tune.SILK_HERE_FRAME else Tune.SILK_AHEAD_FRAME)
end

-- `part` in `color`, for a pool of its own.
local function repainted(part: BasePart, color: Color3): BasePart
	local copy = part:Clone()
	copy.Color = color
	return copy
end

-- `part` in `color`, by its own light.
local function selfLit(part: BasePart, color: Color3): BasePart
	local copy = repainted(part, color)
	copy.Material = Enum.Material.Neon
	return copy
end

-- A length of `strand` in the glow of `color`, `clear` of it seen through.
local function litStrand(strand: BasePart, core: Color3, color: Color3, clear: number): BasePart
	local thread = repainted(strand, core)
	local from, to = Instance.new("Attachment"), Instance.new("Attachment")
	from.Name, to.Name = "GlowFrom", "GlowTo"
	from.Parent, to.Parent = thread, thread
	local beam = Instance.new("Beam")
	beam.Attachment0 = from
	beam.Attachment1 = to
	beam.FaceCamera = true
	beam.Texture = RED_SILK.GLOW
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureSpeed = 0
	beam.Segments = 1
	beam.Color = ColorSequence.new(color)
	-- Paint more than light: added to the cave's blue, red is the common warnings' pink.
	beam.LightEmission = 0.25
	beam.LightInfluence = 0
	beam.Brightness = 1.3
	beam.Transparency = NumberSequence.new(clear)
	beam.Width0 = 0
	beam.Width1 = 0
	beam.Parent = thread
	return thread
end

local function newLook(silk: TSilk, strand: BasePart, bead: BasePart, ball: BasePart): TSilkLook
	task.spawn(keptPictures.Keep, { RED_SILK.WEB, RED_SILK.WEB_RED })
	local color, strength = silk.Color, math.clamp(silk.Strength, 0, 1)
	local pure = RED_SILK.PURE
	local isGlowing = fxBudget.Share() > RED_SILK.GLOW_TIER
	local pale = (if isGlowing then RED_SILK.CORE else RED_SILK.CORE_LOW) * strength
	local core = pure:Lerp(color, RED_SILK.CORE * strength)
	local lit = litStrand(strand, core, color, atStrength(RED_SILK.CLEAR, strength))
	local tail = atStrength(RED_SILK.TAIL, strength)
	local ring = repainted(strand, strand.Color:Lerp(color, atStrength(RED_SILK.RING, strength)))
	return {
		Silk = silk,
		Strand = if isGlowing then lit else repainted(strand, pure:Lerp(color, pale)),
		Lit = lit,
		Ring = ring,
		Apart = { ring, lit },
		Bead = repainted(bead, bead.Color:Lerp(color, atStrength(RED_SILK.RING, strength))),
		Glob = selfLit(ball, pure:Lerp(color, pale)),
		Paint = fxPaint.Tinted(`silk{colorKey(color)}:{strength}`, function(from: Color3, time: number)
			-- The floor's own dust and stone keep their colour (they are recoloured where they are thrown).
			local most = math.max(from.R, from.G, from.B)
			if most < 0.8 or math.min(from.R, from.G, from.B) < most * 0.85 then return from end
			-- Quickly from its white to its red, then darker as it dies: the way between the two is the common warnings' pink.
			local red = color:Lerp(Color3.new(), RED_SILK.DARK * time)
			return from:Lerp(red, tail * math.clamp(time / RED_SILK.TURNS, RED_SILK.BIRTH, 1))
		end),
		Core = pure:Lerp(color, pale),
		Shard = WHITE:Lerp(color, tail),
	}
end

-- What her silk is in from now on: a colour and how strongly (nil: white, as authored). Kit-wide, one boss at a time; what
-- a player wears of her keeps its own (Painted, and the Worn calls).
function spiderFx.SetSilk(silk: TSilk?)
	local worn = look
	if silk == (if worn then worn.Silk else nil) or not ready() then return end
	local strand, bead, ball = plainStrand, plainBead, plainGlob
	if not strand or not bead or not ball then return end
	if not silk then
		look = nil
		strandTemplate, beadTemplate, globTemplate = strand, bead, ball
		return
	end

	local found: TSilkLook? = nil
	for _, made in looks do
		if made.Silk == silk then found = made end
	end
	if not found then
		found = newLook(silk, plainLit or strand, bead, ball)
		looks[#looks + 1] = found
	end
	look = found
	strandTemplate, beadTemplate, globTemplate = found.Strand, found.Bead, found.Glob
end

-- Lengths of her thread for another module's lines (the Haul's), in her silk's look: taken, laid from point to point
-- each frame `thick` across, given back. `isLit`: with their glow on every device (the few a move is read by).
function spiderFx.TakeThreads(count: number, isLit: boolean?): { motorParts.TMover }
	local taken = {}
	local strand = if ready() then strandTemplate else nil
	if strand then takeThreads(taken, count, if look and isLit then look.Lit else strand) end
	return taken
end

spiderFx.LayThread = layThread

function spiderFx.FreeThreads(threadsTaken: { motorParts.TMover })
	for _, mover in threadsTaken do
		freeThread(mover)
	end
	table.clear(threadsTaken)
end

-- The floor it breaks built ahead of it, a few slabs a call: true once it is (or has nothing to be built of).
function spiderFx.WarmFloor(): boolean
	return not ready() or #rubble == 0 or brokenFloor.Warm(slabs, rubble, Tune.WARM_SLABS, Tune.WARM_A_FRAME)
end

-- The copies a cocoon's burst and its Slam of `size` throw from (kitLayers makes one the first time a frame asks for
-- it), one more a call: true once all are made. Nothing is seen of them until then.
function spiderFx.WarmBurst(step: number, size: number, color: Color3): boolean
	if not ready() then return true end
	for index, copy in Tune.BURST_COPIES do
		local wide = if copy.IsSized then size else 1
		local count = copy.Count or math.round(Tune.SLAM_DUST_FLAT * math.sqrt(size))
		if step > count then
			step -= count
			continue
		end
		local function build()
			for _ = 1, step do
				placeSized(copy.Name, wide, motorParts.PARK.Position)
			end
		end
		-- In the very paints the burst throws in: a copy made in another is not the one it asks for.
		if index == 1 then
			kitLayers.Painted(kit, fxPaint.Of(KEY, WHITE), build)
		else
			spiderFx.Painted(color, build)
		end
		return false
	end
	return true
end

-- One blade foot coming down on `floor` as it walks.
function spiderFx.Tick(floor: Vector3, normal: Vector3, color: Color3)
	if not ready() or not near(floor, Tune.RANGE) then return end
	local found = place("Tick", floor + normal * Tune.LIFT, normal)
	tint(found, color)
	emit(found, "Ring", 1)
	emit(found, "Sparks", roll(Tune.TICK_SPARKS))
	emit(found, "FloorPixels", roll(Tune.TICK_PIXELS))
	emit(found, "Dust", roll(Tune.TICK_DUST))
	if random:NextNumber() < Tune.TICK_BRICK_CHANCE then
		throw(bricks, color, floor, floor.Y, 1, Tune.BRICK_OUT, Tune.BRICK_LIFT, 0.5)
	end
end

-- Its whole body landing on `floor`: `size` 1 is the pounce, its shock out to the pounce's circle. A cut is thrown
-- outward from each of `feet` (where its blades came down), and a wave rolls out past the circle. `isBare`: no square
-- of light rolls out, its flash is a small one and no crater opens, for a caller that breaks the floor its own way.
-- `isThin`: the crater, but no square of light, wave, sparks nor stain, for a caller whose own burst lies over them (the
-- square in a pale paint is a white pane on the floor).
function spiderFx.Slam(
	floor: Vector3,
	normal: Vector3,
	color: Color3,
	size: number,
	feet: { Vector3 }?,
	isBare: boolean?,
	isThin: boolean?
)
	if not ready() or not near(floor, Tune.RANGE) then return end
	local found = placeSized("Slam", size, floor + normal * Tune.LIFT, normal)
	tint(found, color)
	emit(found, "Wash", 1)
	emit(found, "Bloom", 1)
	emit(found, "Core", 1)
	local isRinged = not isBare and not isThin
	if isRinged then
		emit(found, "Under", 1)
		emit(found, "Shock", 1)
		emit(placeSized("Slam", size / WORN.ECHO, floor + normal * Tune.LIFT, normal), "Echo", 1)
	end
	emit(found, "Slit", roll(Tune.SLAM_SLIT))
	emit(found, "DarkSlit", roll(Tune.SLAM_DARK_SLIT))
	emit(found, "Pillar", math.round(roll(Tune.SLAM_PILLAR) * size))
	if not isThin then emit(found, "Pixels", math.round(roll(Tune.SLAM_PIXELS) * size)) end
	emit(found, "Shade", math.round(roll(Tune.SLAM_SHADE) * size))
	emit(found, "Molten", math.round(roll(Tune.SLAM_MOLTEN) * (if isThin then size * Tune.SLAM_THIN.Molten else 1)))
	if not isThin then emit(found, "Flecks", math.round(roll(Tune.SLAM_FLECKS) * size)) end
	emit(found, "Dust", math.round(roll(Tune.SLAM_DUST) * size * (if isThin then Tune.SLAM_THIN.Dust else 1)))
	emit(found, "FloorPixels", math.round(roll(Tune.SLAM_FLOOR_PIXELS) * size))
	if not isThin then emit(found, "Scorch", 1) end
	later(Tune.SLAM_FLOOR_AT, function()
		throw(
			bricks,
			color,
			floor,
			floor.Y,
			math.round(roll(Tune.SLAM_BRICKS) * size),
			Tune.BRICK_OUT,
			Tune.BRICK_LIFT,
			5
		)
		if isBare or not near(floor, Tune.SLAB_RANGE) then return end
		brokenFloor.Crater(
			slabs,
			rubble,
			floor,
			color,
			Tune.SLAM_RADIUS * Tune.SLAM_CRATER * size,
			Tune.SLAM_CRATER_HOLD
		)
	end)
	later(Tune.SLAM_DUST_AT, function()
		dustRing(floor, normal, color, math.round(Tune.SLAM_DUST_FLAT * math.sqrt(size)), size)
	end)
	if isBare then
		flashLight(floor, 0.4, 34, 0.42)
	else
		flashLight(floor, 0.56 * size, 34 * size, 0.42)
	end
	if size >= Tune.SLAM_BLINK then flashScreen(floor, 0.25, 0.3) end
	if not isThin then wave(floor, Tune.SLAM_RADIUS * size * Tune.SLAM_WAVE, Tune.SLAM_WAVE_SPEED) end
	if not feet then return end

	for _, foot in feet do
		local out = Vector3.new(foot.X - floor.X, 0, foot.Z - floor.Z)
		if out.Magnitude < 1 then continue end
		local from = Vector3.new(foot.X, floor.Y, foot.Z)
		crack(from, from + out.Unit * between(Tune.SLAM_FOOT_CUT), Tune.CUT_SECONDS, nil)
	end
end

-- Leaving `floor`: the pounce's takeoff, the haul up its line.
function spiderFx.Kick(floor: Vector3, normal: Vector3, color: Color3)
	if not ready() or not near(floor, Tune.RANGE) then return end
	local found = place("Kick", floor + normal * Tune.LIFT, normal)
	tint(found, color)
	emit(found, "Ring", 1)
	emit(found, "Dust", roll(Tune.KICK_DUST))
	emit(found, "FloorPixels", roll(Tune.KICK_FLOOR_PIXELS))
	emit(found, "Pixels", roll(Tune.KICK_PIXELS))
	emit(found, "Shade", roll(Tune.KICK_SHADE))
	throw(bricks, color, floor, floor.Y, roll(Tune.KICK_BRICKS), Tune.BRICK_OUT, Tune.BRICK_LIFT, 4)
end

-- Crouched over `floor` before a pounce: a ring closing in under it.
function spiderFx.Gather(floor: Vector3, normal: Vector3, color: Color3)
	if not ready() or not near(floor, Tune.RANGE) then return end
	local found = place("Gather", floor + normal * Tune.LIFT, normal)
	tint(found, color)
	emit(found, "Ring", 1)
	emit(found, "Well", roll(Tune.GATHER_WELL))
	emit(found, "Dust", roll(Tune.GATHER_DUST))
end

-- ============================== Its blades ==============================

-- A blade's tip at `at` catching the light as it is cocked.
function spiderFx.Glint(at: Vector3, size: number?)
	if not ready() or not near(at, Tune.RANGE) then return end
	local found = placeSized("Glint", size or 1, at)
	emit(found, "Core", 1)
	emit(found, "Flecks", roll(Tune.GLINT_FLECKS))
end

-- A blade moving fast for `seconds` (what `edge` answers each frame: the blade's root and its tip): pixels left hanging
-- along its edge, and at `strength` 1 (a chop) the slash itself, a strip of light over all it sweeps. Less thins the
-- pixels and draws no slash (its leap).
function spiderFx.Swing(edge: () -> (Vector3?, Vector3?), seconds: number, strength: number)
	if not ready() then return end
	ride("Arc", edge, seconds, { Trail = Tune.ARC_TRAIL_RATE * strength, Flecks = Tune.ARC_FLECKS_RATE * strength })
	if strength < 1 then return end
	swings[#swings + 1] = {
		Edge = edge,
		EndsAt = clock + seconds,
		Root = nil,
		Tip = nil,
		Color = fxPaint.Color(Tune.RED, kit.Paint),
	}
end

-- A blade come down on the floor at `from` and raked to `to` (both on it, in `color`): the crack, its burst where it
-- bit, sparks and the floor thrown along the rake.
function spiderFx.Cut(from: Vector3, to: Vector3, normal: Vector3, color: Color3)
	if not ready() or not near(from, Tune.RANGE) then return end
	crack(from, to, Tune.CUT_SECONDS, color)
	local found = place("Cut", from + normal * Tune.LIFT, normal)
	tint(found, color)
	emit(found, "Wash", 1)
	emit(found, "Core", 1)
	emit(found, "Ring", 1)
	emit(found, "Slit", roll(Tune.CUT_SLIT))
	emit(found, "DarkSlit", roll(Tune.CUT_DARK_SLIT))
	emit(found, "Sparks", roll(Tune.CUT_SPARKS))
	emit(found, "Pixels", roll(Tune.CUT_PIXELS))
	emit(found, "Shade", roll(Tune.CUT_SHADE))
	emit(found, "Dust", roll(Tune.CUT_DUST))
	emit(found, "FloorPixels", roll(Tune.CUT_FLOOR_PIXELS))
	emit(found, "Scorch", 1)
	later(Tune.CUT_FLOOR_AT, function()
		throw(bricks, color, from, from.Y, roll(Tune.CUT_BRICKS), Tune.BRICK_OUT, Tune.BRICK_LIFT, 1.5)
	end)
	flashLight(from, 0.52, 26, 0.32)

	local along = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	if along.Magnitude < 0.5 then return end
	local raked = place("Rake", from + normal * 0.4, along.Unit + UP * 0.3)
	tint(raked, color)
	emit(raked, "Sparks", roll(Tune.RAKE_SPARKS))
	emit(raked, "Pixels", roll(Tune.RAKE_PIXELS))
	emit(raked, "Dust", roll(Tune.RAKE_DUST))
	emit(raked, "FloorPixels", roll(Tune.RAKE_FLOOR_PIXELS))
end

-- A crack torn open in the floor from `from` to `to` (both on it, in `color`) over `seconds`, the floor heaved up along it.
function spiderFx.Fissure(from: Vector3, to: Vector3, color: Color3, seconds: number)
	if ready() then crack(from, to, seconds, color) end
end

-- One stretch of a blade dragged through the floor in `color`, from `from` to `to` (both on it): the cut glowing behind it,
-- the floor ploughed up either side, and what it tears out thrown the way it goes. A rake is these end to end.
function spiderFx.Furrow(from: Vector3, to: Vector3, normal: Vector3, color: Color3)
	local line = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	if line.Magnitude < 0.3 or not ready() or not near(to, Tune.RANGE) then return end
	local way = line.Unit
	-- From past where the last stretch ended: two squares on one spot burn white.
	crack(from + way * Tune.CRACK_STEP, to, Tune.FURROW_SECONDS, nil, Tune.FURROW_SIZE, Tune.FURROW_EMBERS)
	local side = way:Cross(UP)
	local solid = math.max(fxBudget.Share(), Tune.FURROW_LEAST)
	if #rubble > 0 and near(to, Tune.SLAB_RANGE) then
		for _, sign in SIDES do
			if random:NextNumber() > Tune.FURROW_SLAB * solid then continue end
			brokenFloor.Push(
				slabs,
				rubble[random:NextInteger(1, math.min(2, #rubble))],
				color,
				to + side * sign * Tune.FURROW_OUT * random:NextNumber(0.85, 1.35),
				to + UP - way,
				0,
				Tune.FURROW_HOLD * random:NextNumber(0.8, 1.2)
			)
		end
	end

	local raked = place("Rake", to + normal * 0.4, way + UP * 0.55)
	tint(raked, color)
	emit(raked, "Sparks", roll(Tune.FURROW_SPARKS))
	emit(raked, "Pixels", 1)
	emit(raked, "Dust", 1)
	emit(raked, "FloorPixels", roll(Tune.FURROW_FLOOR_PIXELS))
	if #bricks == 0 or random:NextNumber() > Tune.FURROW_BRICK then return end
	if thrownPieces.Allowed(pieces, 1, (to - cameraPosition).Magnitude) == 0 then return end
	thrownPieces.Throw(
		pieces,
		bricks[random:NextInteger(1, #bricks)],
		color,
		to + UP * 0.6,
		way * between(Tune.FURROW_THROW) + side * random:NextNumber(-9, 9) + UP * between(Tune.BRICK_LIFT) * 1.4,
		to.Y
	)
end

-- One foot stabbed into `floor`: its burst out to the stab's circle, a star of short cuts out of the hole and a crown
-- of the floor pushed up round it.
function spiderFx.Stab(floor: Vector3, normal: Vector3, color: Color3)
	if not ready() or not near(floor, Tune.RANGE) then return end
	local found = place("Stab", floor + normal * Tune.LIFT, normal)
	tint(found, color)
	emit(found, "Wash", 1)
	emit(found, "Core", 1)
	emit(found, "Shock", 1)
	emit(found, "Slit", roll(Tune.STAB_SLIT))
	emit(found, "DarkSlit", roll(Tune.STAB_DARK_SLIT))
	emit(found, "Pillar", roll(Tune.STAB_PILLAR))
	emit(found, "Pixels", roll(Tune.STAB_PIXELS))
	emit(found, "Shade", roll(Tune.STAB_SHADE))
	emit(found, "Flecks", roll(Tune.STAB_FLECKS))
	emit(found, "Dust", roll(Tune.STAB_DUST))
	emit(found, "FloorPixels", roll(Tune.STAB_FLOOR_PIXELS))
	throw(bricks, color, floor, floor.Y, roll(Tune.STAB_BRICKS), Tune.BRICK_OUT, Tune.BRICK_LIFT, 1)

	local turn = random:NextNumber(0, math.pi * 2)
	local step = math.pi * 2 / Tune.STAB_CUTS
	for i = 1, Tune.STAB_CUTS do
		local angle = turn + i * step + random:NextNumber(-0.3, 0.3)
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		crack(floor + out * 0.4, floor + out * between(Tune.STAB_CUT), Tune.CUT_SECONDS, nil)
		if #rubble == 0 or not near(floor, Tune.SLAB_RANGE) then continue end
		-- Between two cuts, leaning away from the hole.
		local gap = angle + step / 2
		local at = floor + Vector3.new(math.cos(gap), 0, math.sin(gap)) * Tune.STAB_CROWN
		brokenFloor.Push(slabs, rubble[1], color, at, floor + UP * 1.5, 0, Tune.STAB_CROWN_HOLD)
	end
end

-- ============================== Its web ==============================

-- Silk gathering at its spinnerets (what `at` answers each frame) for `seconds`, before a spit.
function spiderFx.Charge(at: () -> Vector3?, seconds: number)
	if not ready() then return end
	ride("Charge", function()
		return at(), nil
	end, seconds, { Swell = Tune.CHARGE_SWELL_RATE, Motes = Tune.CHARGE_MOTES_RATE })
end

-- Silk shot out of `from` toward `toward`: a glob leaving, its line going up.
function spiderFx.Spit(from: Vector3, toward: Vector3)
	if not ready() or not near(from, Tune.RANGE) then return end
	local found = place("Spit", from, toward - from)
	emit(found, "Core", 1)
	-- (A coloured one has no ring: a square of it in the air was pink.)
	if not look then emit(found, "Ring", 1) end
	emit(found, "Pixels", roll(Tune.SPIT_PIXELS))
	emit(found, "Shreds", roll(Tune.SPIT_SHREDS))
	emit(found, "Puff", roll(Tune.SPIT_PUFF))
end

-- A glob of web spat from `from` arcing onto `to` over `flight` seconds: a ball of silk with rings of thread whirling
-- round it, trailing threads. `onLand` runs where it lands, drawn or not.
function spiderFx.Glob(from: Vector3, to: Vector3, flight: number, onLand: (Vector3) -> ())
	throwGlob(from, to, flight, (to - from).Magnitude * Tune.GLOB_ARC, onLand)
end
-- A glob's splat on `floor`; `size` times a volley's (its ring out to that many times a glob's circle).
function spiderFx.Splat(floor: Vector3, normal: Vector3, size: number?)
	if not ready() or not near(floor, Tune.RANGE) then return end
	local scale = size or 1
	-- A bigger one throws everything farther and a little more of it: as many times more, it hid what it landed on.
	local more = math.sqrt(scale)
	local found = placeSized("Splat", scale, floor + normal * Tune.LIFT, normal)
	emit(found, "Wash", 1)
	-- A glob's heart and ring only. A web's net comes down on somebody: a square ring that big was a frame laid
	-- over it, and its heart and a glob's pixels at that size were a white wall in front of who it caught.
	if scale <= 1 then
		emit(found, "Core", 1)
		-- On the green a coloured one's square was a yellow warning.
		if not look then emit(found, "Shock", 1) end
	end
	emit(found, "Strings", math.round(roll(Tune.SPLAT_STRINGS) * more))
	emit(found, "Pixels", math.round(roll(Tune.SPLAT_PIXELS) / scale))
	emit(found, "Shreds", roll(Tune.SPLAT_SHREDS))
	emit(found, "Puff", math.round(roll(Tune.SPLAT_PUFF) * more))
end

-- A web Part's size now, `size` of its own, and how much of it is left to see.
local function sizeWeb(web: TWebPart, size: number)
	local side = web.Side * size
	web.Part.Size = Vector3.new(side, 0.05, side)
	for _, picture in { web.Pale, web.Red } do
		picture.StudsPerTileU = side
		picture.StudsPerTileV = side
	end
end

local function showWeb(web: TWebPart, share: number)
	if web.Shown == share then return end
	web.Shown = share
	web.Pale.Transparency = 1 - (1 - RED_SILK.WEB_PALE_CLEAR) * share
	web.Red.Transparency = 1 - (1 - web.Clear) * share
end

local function freeWeb(web: TWebPart)
	web.Part.CFrame = motorParts.PARK
	freeWebs[#freeWebs + 1] = web
end

local function newWebPicture(part: BasePart, image: string, order: number): Texture
	local picture = Instance.new("Texture")
	picture.Face = Enum.NormalId.Top
	picture.Texture = image
	picture.ZIndex = order
	picture.Parent = part
	return picture
end

-- A web of her coloured silk lying on `floor`, turned any way round; nil with WEBS of them down.
local function layWeb(worn: TSilkLook, floor: Vector3, normal: Vector3, radius: number): TWebPart?
	local web = table.remove(freeWebs)
	if not web then
		if webCount >= RED_SILK.WEBS then return nil end
		webCount += 1
		local folder = webFolder
		if not folder then
			folder = Instance.new("Folder")
			folder.Name = "SpiderWebs"
			folder.Parent = Workspace
			webFolder = folder
		end
		local part = Instance.new("Part")
		part.Name = "SpiderWeb"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Transparency = 1
		part.Parent = folder
		web = {
			Part = part,
			Pale = newWebPicture(part, RED_SILK.WEB, 2),
			Red = newWebPicture(part, RED_SILK.WEB_RED, 1),
			Side = 1,
			Clear = 0,
			Shown = -1,
		}
	end

	local color = worn.Silk.Color
	local bright = RED_SILK.WEB_GLOW
	-- (Over 1: a Texture is lit as its floor is.)
	local pale = RED_SILK.WEB_PALE
	web.Pale.Color3 = Color3.new(pale.X, pale.Y, pale.Z):Lerp(color, RED_SILK.CORE * worn.Silk.Strength)
	web.Red.Color3 = Color3.new(color.R * bright, color.G * bright, color.B * bright)
	web.Clear = (1 - worn.Silk.Strength) ^ RED_SILK.WEB_CLEARS
	web.Side = radius * 2 / RED_SILK.WEB_RIM
	web.Part.CFrame = kitLayers.Aimed(floor + normal * Tune.LIFT, normal)
		* CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0)
	showWeb(web, 1)
	sizeWeb(web, RED_SILK.OPEN[1].Y)
	return web
end

-- A sticky web patch `radius` wide on `floor` for `seconds`.
function spiderFx.Patch(floor: Vector3, normal: Vector3, radius: number, seconds: number)
	local web = if look and ready() then layWeb(look, floor, normal, radius) else nil
	patches[#patches + 1] = {
		Center = floor,
		Normal = normal,
		Radius = radius,
		Seconds = seconds,
		Age = 0,
		GlistenOwed = 0,
		IsEnding = false,
		Web = web,
		Lies = if web then web.Part.CFrame else nil,
	}
	if web or not ready() then return end

	-- Drawn as wide as it slows: its outer thread on the radius, its spokes' ends a little past it.
	local found = placeSized("Web", radius / Tune.PATCH_DRAWN, floor + normal * Tune.LIFT, normal)
	local drawn, sheen = found.Emitters.Web, found.Emitters.Sheen
	-- Per copy: each holds the lifetime it was last given.
	if drawn.Lifetime.Min ~= seconds then
		drawn.Lifetime = NumberRange.new(seconds)
		sheen.Lifetime = NumberRange.new(seconds)
	end
	-- Not thinned (Throw, not Emit): the patch slows whoever stands in it, so it is drawn whatever the tier and the view.
	fxBudget.Throw(drawn, 1)
	fxBudget.Throw(sheen, 1)
end

-- The web patch whose middle is nearest `at`, taken off the floor: it slows nobody and grows no older from now, and its Part
-- is the taker's. Nil with none there, or none of a coloured silk's.
function spiderFx.TakeWeb(at: Vector3): TTakenWeb?
	local nearest, best = RED_SILK.TAKE_NEAR, nil
	for index, patch in patches do
		local away = (patch.Center - at).Magnitude
		if patch.Web and away <= nearest then
			nearest, best = away, index
		end
	end
	if not best then return nil end

	local patch = table.remove(patches, best) :: TPatch
	local web = patch.Web :: TWebPart
	sizeWeb(web, 1)
	local isFreed = false
	return {
		Center = patch.Center,
		Normal = patch.Normal,
		Radius = patch.Radius,
		Frame = web.Part.CFrame,
		Part = web.Part,
		Fade = function(share: number)
			showWeb(web, 1 - math.clamp(share, 0, 1))
		end,
		Free = function()
			if isFreed then return end
			isFreed = true
			freeWeb(web)
		end,
	}
end

-- Her coloured webs within `radius` of `at` shake where they lie: something huge has just gone over them.
function spiderFx.Shiver(at: Vector3, radius: number)
	for _, patch in patches do
		if not patch.Web or patch.ShakenAt then continue end
		local off = patch.Center - at
		if off.X * off.X + off.Z * off.Z <= radius * radius then patch.ShakenAt = clock end
	end
end

-- Whether `feet` stand in a web patch (TimeController slows the body there): on its disc, at its floor's height.
function spiderFx.IsInWeb(feet: Vector3): boolean
	for _, patch in patches do
		if patch.IsDrawn then continue end
		local offset = feet - patch.Center
		if math.abs(offset.Y) > 3 then continue end
		if offset.X * offset.X + offset.Z * offset.Z <= patch.Radius * patch.Radius then return true end
	end

	return false
end

-- The silk line, held between what `ends` answers each frame (its sky end, where it holds the body) until it answers
-- nil; then it falls as pixels.
function spiderFx.Thread(ends: () -> (Vector3?, Vector3?))
	if not ready() then return end
	local strand = strandTemplate
	local movers, beam, sky, body = nil, nil, nil, nil
	if strand then
		movers = {}
		takeThreads(movers, Tune.THREAD_LENGTHS, strand)
	else
		beam = spiderFx.SilkBeam()
		if not beam then return end
		sky = Instance.new("Attachment")
		sky.Name = "SpiderThreadSky"
		sky.Parent = Workspace.Terrain
		body = Instance.new("Attachment")
		body.Name = "SpiderThreadBody"
		body.Parent = Workspace.Terrain
		beam.Attachment0 = sky
		beam.Attachment1 = body
		beam.Parent = sky
	end
	threads[#threads + 1] = {
		Movers = movers,
		Beam = beam,
		Sky = sky,
		Body = body,
		Ends = ends,
		Faded = nil,
		LastSky = nil,
		LastBody = nil,
		BeadOwed = 0,
		Bow = Tune.TAUT_BOW,
	}
end
-- Its line taking its whole weight (it runs out and the body sinks into it): the line rings like a plucked string and
-- sheds silk where it holds the body, and the jerk shakes silk off the body down to `below` (its lowest point).
-- `strength` under 1 is a lesser jerk (a web thrown off it): that share of the bow, and of the line shedding.
function spiderFx.Taut(below: Vector3?, strength: number?)
	local share = strength or 1
	for _, thread in threads do
		local sky, body = thread.LastSky, thread.LastBody
		if thread.Faded or not sky or not body then continue end
		thread.TautAt = clock
		thread.Bow = Tune.TAUT_BOW * share
		local beam = thread.Beam
		if beam then beam.Segments = Tune.TAUT_SEGMENTS end
		if not near(body, Tune.RANGE) then continue end
		local found = place("Snap", body)
		emit(found, "Pixels", math.round(roll(Tune.TAUT_PIXELS) * share))
		emit(found, "Shreds", math.round(roll(Tune.TAUT_SHREDS) * share))

		local way = sky - body
		local along = way.Unit
		for at = Tune.TAUT_EVERY, math.min(way.Magnitude, Tune.THREAD_BEAD_REACH * share), Tune.TAUT_EVERY do
			emit(place("Line", body + along * at), "Fall", 1)
		end
		if not below then continue end
		for _ = 1, Tune.TAUT_SHAKEN do
			-- Thrown out off it, not dropped: falling straight down its own length they were hidden against it.
			local shaken = place("Snap", body:Lerp(below, math.sqrt(random:NextNumber())))
			emit(shaken, "Pixels", 2)
			emit(shaken, "Shreds", 1)
		end
	end
end

-- A length of silk as a Beam with no ends yet (its line, the lines to its sacs); nil while the kit is not there.
function spiderFx.SilkBeam(): Beam?
	if not ready() then return nil end
	local template = threadTemplate
	return if template then template:Clone() else nil
end

-- How far over a hanging body its line's sky end is (the silk runs up out of sight).
spiderFx.THREAD_SKY = Tune.THREAD_SKY
-- The circle a Slam of size 1 is drawn for: a landing is sized to its own circle by it.
spiderFx.SLAM_RADIUS = Tune.SLAM_RADIUS

-- Silk breaking at `at`: its line let go, a sac's line cut. `isShreds`: only its torn silk, for a caller whose own light
-- is over it.
function spiderFx.Snap(at: Vector3, isShreds: boolean?)
	if not ready() or not near(at, Tune.RANGE) then return end
	local found = place("Snap", at)
	if isShreds then
		emit(found, "Shreds", 2)
		return
	end
	emit(found, "Core", 1)
	emit(found, "Ring", 1)
	emit(found, "Pixels", roll(Tune.SNAP_PIXELS))
	emit(found, "Shreds", roll(Tune.SNAP_SHREDS))
end

-- ============================== Its brood ==============================

-- A sac laid on `floor`: its strings shot out from its shell and pinned to the floor round it. `key` names the sac
-- (its instance id) for SacHit and SacGone.
function spiderFx.Anchors(key: number, floor: Vector3)
	if anchors[key] or not ready() or not near(floor, Tune.RANGE) then return end
	local strand = strandTemplate
	local count = if strand then Tune.SAC_THREADS else Tune.ANCHORS
	local froms, pins = {}, {}
	local turn = random:NextNumber(0, math.pi * 2)
	for i = 1, count do
		local angle = turn + (i + random:NextNumber(-0.25, 0.25)) / count * math.pi * 2
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local pin = floorUnder(floor + out * between(if strand then Tune.SAC_OUT else Tune.ANCHOR_OUT))
		if not pin then continue end
		froms[#froms + 1] = if strand
			then floor + sacShell(between(Tune.SAC_HIGH), angle, 1)
			else floor + out * Tune.ANCHOR_SHELL + UP * between(Tune.ANCHOR_HIGH)
		pins[#pins + 1] = pin
	end
	tie(key, froms, pins, Tune.ANCHOR_WIDTH)

	-- In the fine thread a sac is laced round as well, and its threads are joined into a web.
	local found = anchors[key]
	if not strand or not found then return end
	local lace, chords = {}, {}
	takeThreads(lace, Tune.SAC_LACE_LENGTHS * 2, strand)
	takeThreads(chords, #found.Strings * #Tune.SAC_CHORDS * 2, strand)
	found.Egg = { Floor = floor, Lace = lace, Chords = chords, LacedAt = clock }
end

-- The line from its body to sac `key`, in the kit's fine thread: what `ends` answers each frame is its end on the body
-- and its end on the sac (shot down to it as the sac is laid); nil lets it go, and it falls as pixels. A pulse runs
-- down it every beat, and it rings when its sac is shot (SacHit). False while that thread is not in the place: the
-- caller then draws its own line.
function spiderFx.Tether(key: number, ends: () -> (Vector3?, Vector3?)): boolean
	if not ready() then return false end
	local strand = strandTemplate
	if not strand then return false end
	local movers = {}
	takeThreads(movers, Tune.TETHER_LENGTHS + 3, strand)
	tethers[#tethers + 1] = {
		Key = key,
		Ends = ends,
		Movers = movers,
		Phase = random:NextNumber(),
		TwangAt = -math.huge,
		IsLit = true,
		LastFrom = nil,
		LastTo = nil,
		SnapAt = nil,
	}
	return true
end
-- A sac shot at `at` from `from`: what is in it squirting back at the shooter, and its strings and its line twanging.
function spiderFx.SacHit(key: number, at: Vector3, from: Vector3)
	twang(key)
	for _, tether in tethers do
		if tether.Key == key then tether.TwangAt = clock end
	end
	if not ready() or not near(at, Tune.RANGE) then return end
	local burst = place("SacHit", at, from - at)
	emit(burst, "Goo", roll(Tune.SAC_HIT_GOO))
	emit(burst, "Silk", roll(Tune.SAC_HIT_SILK))
	emit(burst, "Shreds", 1)
end

-- A sac gone (shot open or hatched): its web, with nothing left to hold, falls in and melts away string by string.
function spiderFx.SacGone(key: number)
	cut(key, Tune.SAC_GONE_STAGGER)
	local found = anchors[key]
	if found and found.Egg then found.Seconds = Tune.SAC_GONE end
end

-- A sac shot open at `at`: what was in it thrown up and splashed on the floor under it, its shell and the silk that
-- held it thrown out.
function spiderFx.Pop(at: Vector3)
	if not ready() or not near(at, Tune.RANGE) then return end
	local found = place("Pop", at, UP)
	emit(found, "Bloom", 1)
	emit(found, "Core", 1)
	emit(found, "Pillar", roll(Tune.POP_PILLAR))
	emit(found, "Goo", roll(Tune.POP_GOO))
	emit(found, "Shade", roll(Tune.POP_SHADE))
	emit(found, "Silk", roll(Tune.POP_SILK))
	emit(found, "Shreds", roll(Tune.POP_SHREDS))
	emit(found, "Puff", roll(Tune.POP_PUFF))
	local floor, normal, color = floorUnder(at)
	local floorY = if floor then floor.Y else thrownPieces.FloorUnder(at)
	throwSilk(at, floorY, roll(Tune.POP_PIECES), Tune.BODY_OUT, Tune.BRICK_LIFT, 1)
	throw(boneBricks, nil, at, floorY, roll(Tune.POP_SHELL), Tune.BODY_OUT, Tune.BODY_LIFT, 1)
	if not floor then return end
	local under = place("PopFloor", floor + normal * Tune.LIFT, normal)
	tint(under, color)
	emit(under, "Splash", 1)
	emit(under, "Ring", 1)
	emit(under, "Dust", roll(Tune.POP_DUST))
end

-- A sac at `at` bursting on its own, its young spilling out. `isPopped`: shot open, its Pop is the burst's light and
-- the floor's splash, and this is what its young throw out of it as they come.
function spiderFx.Hatch(at: Vector3, isPopped: boolean?)
	if not ready() or not near(at, Tune.RANGE) then return end
	local floor, normal, color = floorUnder(at)
	local base = floor or at
	local found = place("Hatch", base + normal * Tune.LIFT, normal)
	tint(found, color)
	if not isPopped then
		emit(found, "Wash", 1)
		emit(found, "Bloom", 1)
		emit(found, "Core", 1)
		emit(found, "Shock", 1)
		emit(found, "Slit", roll(Tune.HATCH_SLIT))
		emit(found, "DarkSlit", roll(Tune.HATCH_DARK_SLIT))
	end
	emit(found, "Goo", roll(Tune.HATCH_GOO))
	emit(found, "Shade", roll(Tune.HATCH_SHADE))
	emit(found, "Silk", roll(Tune.HATCH_SILK))
	emit(found, "Shreds", roll(Tune.HATCH_SHREDS))
	emit(found, "Dust", roll(Tune.HATCH_DUST))
	throwSilk(base + UP * 2, base.Y, roll(Tune.HATCH_PIECES), Tune.BODY_OUT, Tune.BRICK_LIFT, 1.5)
	if not floor then return end
	throw(bricks, color, floor, floor.Y, roll(Tune.HATCH_BRICKS), Tune.BRICK_OUT, Tune.BRICK_LIFT, 2)
	if not isPopped and near(floor, Tune.SLAB_RANGE) then
		brokenFloor.Crater(slabs, rubble, floor, color, Tune.HATCH_CRATER, Tune.HATCH_CRATER_HOLD)
	end
end

-- Cubes circling its head (what `head` answers) for `seconds`: dazed after its drop.
function spiderFx.Daze(head: () -> Vector3?, seconds: number)
	local template = moteTemplate
	if not ready() or not template then return end
	local movers = {}
	for _ = 1, Tune.DAZE_MOTES do
		local mover = motorParts.Take(moteParts, template)
		if mover then movers[#movers + 1] = mover end
	end
	dazes[#dazes + 1] = { Movers = movers, Head = head, Seconds = seconds, Age = 0, TrailAt = 0 }
end

-- ============================== Its health ==============================

-- Bone and steel bursting off it at `at`: a quarter of its health gone, and the killing blow. Off a
-- body with neither, `shell`: pieces in those colours.
function spiderFx.Shatter(at: Vector3, shell: { Color3 }?)
	if not ready() or not near(at, Tune.RANGE) then return end
	local found = place("Shatter", at)
	emit(found, "Bloom", 1)
	emit(found, "Core", 1)
	emit(found, "Ring", 1)
	emit(found, "Slit", roll(Tune.SHATTER_SLIT))
	emit(found, "DarkSlit", roll(Tune.SHATTER_DARK_SLIT))
	emit(found, "Pixels", roll(Tune.SHATTER_PIXELS))
	emit(found, "Shade", roll(Tune.SHATTER_SHADE))
	if not shell then emit(found, "Bone", roll(Tune.SHATTER_BONE)) end
	emit(found, "Sparks", roll(Tune.SHATTER_SPARKS))
	local floorY = thrownPieces.FloorUnder(at)
	if shell then
		local share = math.ceil((roll(Tune.SHATTER_BONES) + roll(Tune.SHATTER_STEEL)) / #shell)
		for _, color in shell do
			throw(bricks, color, at, floorY, share, Tune.BODY_OUT, Tune.BODY_LIFT, 3)
		end
		flashScreen(at, 0.2, 0.25)
		return
	end
	throw(boneBricks, nil, at, floorY, roll(Tune.SHATTER_BONES), Tune.BODY_OUT, Tune.BODY_LIFT, 3)
	throw(steelBricks, nil, at, floorY, roll(Tune.SHATTER_STEEL), Tune.BODY_OUT, Tune.BODY_LIFT, 3)
	flashScreen(at, 0.2, 0.25)
end

-- Its core (what `core` answers each frame) going out for `seconds`, pale motes of light rising off it, as it dies on
-- its feet.
function spiderFx.Bleed(core: () -> Vector3?, seconds: number)
	if not ready() then return end
	ride("Bleed", function()
		return core(), nil
	end, seconds, { Mote = Tune.BLEED_MOTE_RATE, Sparks = Tune.BLEED_SPARKS_RATE })
end

-- It coming apart on `floor` (its body's frame `body`), cracks thrown out from under it and a wave rolled out, then
-- its soul leaving the pile for `soulSeconds`.
function spiderFx.Fall(floor: Vector3, normal: Vector3, color: Color3, body: CFrame, soulSeconds: number)
	if not ready() or not near(floor, Tune.RANGE) then return end
	local found = place("Fall", floor + normal * Tune.LIFT, normal)
	tint(found, color)
	emit(found, "Wash", 1)
	emit(found, "Bloom", 1)
	emit(found, "Core", 1)
	emit(found, "Under", 1)
	emit(found, "Shock", 1)
	emit(found, "Echo", 1)
	emit(found, "Slit", roll(Tune.FALL_SLIT))
	emit(found, "DarkSlit", roll(Tune.FALL_DARK_SLIT))
	emit(found, "Pillar", roll(Tune.FALL_PILLAR))
	emit(found, "Pixels", roll(Tune.FALL_PIXELS))
	emit(found, "Shade", roll(Tune.FALL_SHADE))
	emit(found, "Molten", roll(Tune.FALL_MOLTEN))
	emit(found, "Flecks", roll(Tune.FALL_FLECKS))
	emit(found, "Bone", roll(Tune.FALL_BONE))
	emit(found, "Dust", roll(Tune.FALL_DUST))
	emit(found, "FloorPixels", roll(Tune.FALL_FLOOR_PIXELS))
	emit(found, "Scorch", 1)
	later(Tune.SLAM_FLOOR_AT, function()
		throw(bricks, color, floor, floor.Y, roll(Tune.FALL_BRICKS), Tune.BRICK_OUT, Tune.BODY_LIFT, 8)
		throw(boneBricks, nil, floor + UP * 2, floor.Y, roll(Tune.FALL_BONES), Tune.BODY_OUT, Tune.BODY_LIFT, 8)
		throw(steelBricks, nil, floor + UP * 2, floor.Y, roll(Tune.FALL_STEEL), Tune.BODY_OUT, Tune.BODY_LIFT, 8)
	end)
	later(Tune.SLAM_DUST_AT, function()
		dustRing(floor, normal, color, Tune.FALL_DUST_FLAT, 1.8)
	end)
	flashLight(floor, 0.48, 40, 0.9)
	flashScreen(floor, 0.4, 0.5)
	wave(floor, Tune.FALL_WAVE, Tune.SLAM_WAVE_SPEED)

	local turn = random:NextNumber(0, math.pi * 2)
	for i = 1, Tune.FALL_CUTS do
		local angle = turn + (i + random:NextNumber(-0.3, 0.3)) / Tune.FALL_CUTS * math.pi * 2
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local from = floor + out * between(Tune.FALL_CUT_FROM)
		crack(from, from + out * between(Tune.FALL_CUT), Tune.CUT_SECONDS * 2, color)
	end

	-- Its soul, off the pile: from its head to the end of its abdomen.
	local nextGlint = 0
	ride("Soul", function()
		local at = body:PointToWorldSpace(Vector3.new(random:NextNumber(-7, 7), 0, random:NextNumber(-10, 8)))
		at = Vector3.new(at.X, floor.Y + random:NextNumber(0.5, 3), at.Z)
		if clock >= nextGlint then
			nextGlint = clock + Tune.SOUL_GLINT_SECONDS
			emit(place("Soul", Vector3.new(at.X, floor.Y + 0.15, at.Z), UP), "Glint", 1)
		end
		return at, nil
	end, soulSeconds, { Mote = Tune.SOUL_RATE })
end

-- Its web storm for `seconds`, or until `aim` (its spinnerets, and the way they point) answers nil: a rope of silk
-- sprayed out of them down to the floor, and where it lands the floor whipped with strings and left strewn with
-- wisps of it. Only what is seen: what it hits is the server's.
function spiderFx.Storm(aim: () -> (Vector3?, Vector3?), seconds: number)
	if not ready() then return end
	local rope = nil
	local strand = strandTemplate
	if look and strand then
		rope = {}
		takeThreads(rope, RED_SILK.ROPES * RED_SILK.ROPE_LENGTHS, strand)
	end
	storms[#storms + 1] = {
		Aim = aim,
		EndsAt = clock + seconds,
		Owed = {},
		LandOwed = 0,
		Lands = {},
		Rope = rope,
		Thrown = {},
	}
end

-- Every storm going runs dry over `seconds`: less and less of it, thinner, still thrown where it is aimed.
function spiderFx.StormRunsDry(seconds: number)
	for _, storm in storms do
		storm.EndsAt = clock + seconds
		storm.DryFor = math.max(seconds, 1e-3)
	end
end

-- ============================== Its intro ==============================

-- A frame of one blade drawn down the other, met at `at` and sliding `along`: the sharpening.
function spiderFx.Grind(at: Vector3, along: Vector3)
	if not ready() or not near(at, Tune.RANGE) then return end
	local found = place("Grind", at, along)
	emit(found, "Core", 1)
	emit(found, "Sparks", roll(Tune.GRIND_SPARKS))
	emit(found, "Flecks", roll(Tune.GRIND_FLECKS))
	if random:NextNumber() < Tune.GRIND_SLIVER_CHANCE then
		throw(steelBricks, nil, at, thrownPieces.FloorUnder(at), 1, Tune.BRICK_OUT, Tune.BRICK_LIFT, 0.3)
	end
end

-- Its core flushing red at `at`: the salute.
function spiderFx.Flare(at: Vector3)
	if not ready() or not near(at, Tune.RANGE) then return end
	local found = place("Flare", at)
	emit(found, "Bloom", 1)
	emit(found, "Pixels", roll(Tune.FLARE_PIXELS))
end

-- Its screech for `seconds`, or until `mouth` (its jaws, and the way they face) answers nil: splinters of its voice
-- racing out of them, its breath, spit and wisps of silk, and the floor ahead of it blown along.
function spiderFx.Screech(mouth: () -> (Vector3?, Vector3?), seconds: number)
	if not ready() then return end
	local nextGust = 0
	ride(
		"Screech",
		function()
			local at, forward = mouth()
			if not at or not forward or clock < nextGust or not near(at, Tune.RANGE) then return at, forward end
			nextGust = clock + Tune.SCREECH_GUST_SECONDS
			local along = Vector3.new(forward.X, 0, forward.Z)
			if along.Magnitude < 1e-3 then return at, forward end
			along = along.Unit
			local aside = along:Cross(UP) * random:NextNumber(-Tune.SCREECH_GUST_ASIDE, Tune.SCREECH_GUST_ASIDE)
			local floor, normal, color = floorUnder(at + along * between(Tune.SCREECH_GUST_AHEAD) + aside)
			if not floor then return at, forward end
			local found = place("Gust", floor + normal * Tune.LIFT, along)
			tint(found, color)
			emit(found, "Dust", 1)
			emit(found, "FloorPixels", 2)

			return at, forward
		end,
		seconds,
		{
			Streak = Tune.SCREECH_STREAK_RATE,
			Breath = Tune.SCREECH_BREATH_RATE,
			Spit = Tune.SCREECH_SPIT_RATE,
			Shreds = Tune.SCREECH_SHREDS_RATE,
		},
		true
	)
end

-- A blade stuck in `floor` wrenched out of it: what it loosened comes up with it.
function spiderFx.Wrench(floor: Vector3, normal: Vector3, color: Color3)
	if not ready() or not near(floor, Tune.RANGE) then return end
	local found = place("Wrench", floor + normal * Tune.LIFT, normal)
	tint(found, color)
	emit(found, "Sparks", roll(Tune.WRENCH_SPARKS))
	emit(found, "FloorPixels", roll(Tune.WRENCH_PIXELS))
	emit(found, "Dust", roll(Tune.WRENCH_DUST))
	throw(bricks, color, floor, floor.Y, roll(Tune.WRENCH_BRICKS), Tune.BRICK_OUT, Tune.BRICK_LIFT, 1.5)
end

-- Its fangs shutting at `at`, facing `forward`.
function spiderFx.Click(at: Vector3, forward: Vector3)
	if not ready() or not near(at, Tune.RANGE) then return end
	local found = place("Click", at, forward)
	emit(found, "Core", 1)
	emit(found, "Flecks", roll(Tune.CLICK_FLECKS))
end

-- ============================== Its kill ==============================
-- A player its own blow killed, finished in a scene (BossController's Execution). What comes off the body is the
-- body's own colour, as pixels and stud bricks.

-- Steel on the body it holds, at `at` and thrown `out` of it, the body `body` coloured: `size` 1 is a blade's prod.
function spiderFx.Nip(at: Vector3, out: Vector3, body: Color3, size: number)
	if not ready() or not near(at, Tune.RANGE) then return end
	local found = place("Nip", at, out)
	tintBody(found, body)
	emit(found, "Core", 1)
	emit(found, "Sparks", math.round(roll(Tune.NIP_SPARKS) * size))
	emit(found, "BodyPixels", math.round(roll(Tune.NIP_PIXELS) * size))
end

-- A body that is not its own hitting `floor`: `size` 1 is a player landing on their feet. With `body` (its colour) it
-- landed hard enough to shed some of itself.
function spiderFx.Thud(floor: Vector3, normal: Vector3, color: Color3, size: number, body: Color3?)
	if not ready() or not near(floor, Tune.RANGE) then return end
	local found = placeSized("Thud", size, floor + normal * Tune.LIFT, normal)
	tint(found, color)
	emit(found, "Ring", 1)
	emit(found, "Dust", math.round(roll(Tune.THUD_DUST) * size))
	emit(found, "FloorPixels", math.round(roll(Tune.THUD_FLOOR_PIXELS) * size))
	if body then
		tintBody(found, body)
		emit(found, "BodyPixels", math.round(roll(Tune.THUD_BODY_PIXELS) * size))
	end
	if size > 1 then throw(bricks, color, floor, floor.Y, math.round(size), Tune.BRICK_OUT, Tune.BRICK_LIFT, 1) end
end

-- Its jaws standing open for `seconds`, or until `mouth` (its jaws, and the way they face) answers nil: silk dropping
-- off its fangs, wisps of it on its breath. In its silk's white, or its caller's paint, never its red: red at the mouth
-- over a body it holds reads as that body's blood.
function spiderFx.Maw(mouth: () -> (Vector3?, Vector3?), seconds: number)
	if not ready() then return end
	kitLayers.Painted(kit, kit.Paint or fxPaint.Of(KEY, WHITE), function()
		ride("Maw", mouth, seconds, { Drool = Tune.MAW_DROOL_RATE, Breath = Tune.MAW_BREATH_RATE }, true)
	end)
end

-- One gulp of what it drinks and mends itself with: light run to its core over `seconds` (`along` answers where that is,
-- 1 its core), which takes it in with one beat. A hurt bursts outward; this is drawn in, and none of it lies on the
-- floor. `isLast`: a blow follows, and nothing of it is left hanging then.
function spiderFx.Sip(along: (share: number) -> Vector3?, seconds: number, size: number, isLast: boolean)
	if not ready() then return end
	sips[#sips + 1] = {
		Along = along,
		Seconds = math.max(seconds, 0.01),
		-- Its light at her core is the widest thing of the scene: a tenth less of it on the lower graphics.
		Size = if fxBudget.Share() < 1 then size * 0.9 else size,
		Age = 0,
		Owed = 0,
		IsLast = isLast,
		Paint = kit.Paint,
	}
end

-- A body (`color`) it has thrown, for `seconds` or until `body` answers nil: what trails off it.
function spiderFx.Flung(body: () -> Vector3?, seconds: number, color: Color3)
	if not ready() then return end
	ride("Nip", function()
		return body(), nil
	end, seconds, { BodyPixels = Tune.FLUNG_PIXELS_RATE }, false, color)
end

-- A shot going into its jaws at `at`, thrown `back` at the gun: `size` 1 is the first of a row, and from
-- Tune.MAW_HIT_BREAK up chips of its fangs fly. All of it bone and white: red thrown out of a shot mouth reads as blood.
function spiderFx.MawHit(at: Vector3, back: Vector3, size: number)
	if not ready() or not near(at, Tune.RANGE) then return end
	kitLayers.Painted(kit, fxPaint.Of(KEY, WHITE), function()
		local found = place("MawHit", at, back)
		emit(found, "Bloom", 1)
		emit(found, "Core", 1)
		emit(found, "Pixels", math.round(roll(Tune.MAW_HIT_PIXELS) * size))
		emit(found, "Sparks", math.round(roll(Tune.MAW_HIT_SPARKS) * size))
		emit(found, "Bone", math.round(roll(Tune.MAW_HIT_BONE) * size))
		if size >= Tune.MAW_HIT_BREAK then flashLight(at, 0.48, 24, 0.25) end
	end)
	if size < Tune.MAW_HIT_BREAK then return end

	throw(
		boneBricks,
		nil,
		at,
		thrownPieces.FloorUnder(at),
		roll(Tune.MAW_HIT_BONES),
		Tune.CRUNCH_OUT,
		Tune.CRUNCH_LIFT,
		0.5
	)
	flashScreen(at, 0.18, 0.25)
end

-- Its jaws smouldering for `seconds` after what was shot into them, or until `mouth` answers nil. Embers, not its red: red
-- out of a shot mouth reads as blood.
function spiderFx.Smoke(mouth: () -> (Vector3?, Vector3?), seconds: number)
	if not ready() then return end
	kitLayers.Painted(kit, fxPaint.Of(KEY, Tune.EMBER), function()
		ride(
			"Smoke",
			mouth,
			seconds,
			{ Puff = Tune.SMOKE_PUFF_RATE, Ember = Tune.SMOKE_EMBER_RATE, Sparks = Tune.SMOKE_SPARKS_RATE },
			true
		)
	end)
end

-- ============================== Its cast ==============================
-- The Brood's web, thrown off its line: wound between its front blades in plain view, then thrown as a net gun throws
-- a net (weights that fly apart, dragging it open). What it catches is bound in it.

-- A ball of silk wound between its front blade tips (what `tips` answers each frame: its left, its right) until they
-- answer nil or it is thrown (Cast): a bead swelling from `radius.Min` to `radius.Max` studs over `seconds`,
-- squeezed between the blades, a loop of thread left wherever each tip goes round it and rings of thread wound on.
-- `isSpun`: wound on its spinnerets instead, `tips` answering the tail's tip and the way out of it: the ball sits
-- against the tip on the one thread that feeds it, and nothing squeezes it.
function spiderFx.Wind(tips: () -> (Vector3?, Vector3?), seconds: number, radius: NumberRange, isSpun: boolean?)
	if not ready() or not hasCast then return end
	local template, strand = globTemplate, strandTemplate
	if not template or not strand then return end
	local ball = motorParts.Take(silkBalls, template)
	if ball then ball.Part.Transparency = 0 end
	local held = {}
	takeThreads(held, 2, strand)
	winds[#winds + 1] = {
		Tips = tips,
		Ball = ball,
		Feeds = held,
		Rings = {},
		RingAges = {},
		From = radius.Min,
		To = radius.Max,
		Seconds = math.max(seconds, 0.01),
		Age = 0,
		Radius = 0,
		Center = nil,
		LastLeft = nil,
		LastRight = nil,
		IsSqueezed = false,
		IsSpun = isSpun == true,
		FleckOwed = 0,
		WispOwed = 0,
		LetGoAge = nil,
	}
	local left, right = tips()
	if not left or not right or not near(left, Tune.RANGE) then return end
	emit(place("Wind", if isSpun then left else left:Lerp(right, 0.5)), "Bead", 1)
end

-- A thread that is pulled in, a curve that ends in nothing: one Beam, white by its own light as the wrap's is in the sun.
function webBalls.TakePull(): TPull
	local kept = table.remove(webBalls.Pulls)
	if kept then return kept end
	local beam = Instance.new("Beam")
	local close, far = Instance.new("Attachment"), Instance.new("Attachment")
	close.Name, far.Name, beam.Name = "PullNear", "PullFar", "Pull"
	close.Parent, far.Parent = Workspace.Terrain, Workspace.Terrain
	beam.Attachment0, beam.Attachment1 = close, far
	beam.FaceCamera = true
	beam.Segments = 8
	beam.Color = ColorSequence.new(Color3.fromRGB(255, 252, 246))
	beam.LightInfluence = 0
	beam.LightEmission = 0.2
	beam.Transparency = NumberSequence.new(0)
	beam.Width0 = Tune.WEB_BALL.WIDE
	beam.Width1 = 0
	beam.Enabled = false
	beam.Parent = Workspace.Terrain
	return { Beam = beam, Near = close, Far = far }
end

-- What the ball is seen by between its pumps, on an attachment of its own: a crust of studded silk always being laid on
-- it, and a soft light behind it.
function webBalls.NewSkin(): (Attachment, ParticleEmitter, ParticleEmitter)
	local at = Instance.new("Attachment")
	at.Name = "WebBall"
	at.Parent = Workspace.Terrain
	local own, share = Tune.WEB_BALL, math.max(fxBudget.Share(), 0.5)
	local function made(name: string, texture: string, rate: number): ParticleEmitter
		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = name
		emitter.Texture = texture
		emitter.LockedToPart = true
		emitter.LightInfluence = 0
		emitter.Rotation = NumberRange.new(0)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Rate = rate * share
		return emitter
	end
	local crust = made("Crust", voxels.BLOCK, own.CRUST)
	crust.Lifetime = NumberRange.new(0.26, 0.36)
	crust.Drag = 12
	crust.Color = ColorSequence.new(Color3.fromRGB(196, 193, 190), Color3.fromRGB(164, 162, 162))
	-- (Deep, for solid voxels: their sheet is drawn at 1.75, and any paler they melt into one white disc.)
	crust.LightEmission = 0.3
	crust.Speed = NumberRange.new(0)
	crust.Size = NumberSequence.new(0.5)
	-- Over the heart, not in it.
	crust.ZOffset = 0.6
	voxels.Dress(crust)
	crust.Parent = at
	local glow = made("Glow", "rbxassetid://131076345923453", own.GLOW)
	glow.Lifetime = NumberRange.new(0.2, 0.24)
	glow.Speed = NumberRange.new(0)
	glow.Color = ColorSequence.new(Color3.fromRGB(255, 250, 240))
	glow.LightEmission = 1
	glow.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.4, 0.9),
		NumberSequenceKeypoint.new(1, 1),
	})
	-- Behind the ball and before nothing of hers.
	glow.ZOffset = -1.5
	glow.Parent = at
	return at, crust, glow
end

-- A web charged in her mouth until `mouth` answers nil: silk pulled in from all round, and off the blade tips `tips`
-- answers, at each of `pumps` (seconds from now), winds into a ball that holds, trembling, once full. ShootBall lets it
-- go, PopBall tears it.
function spiderFx.WebBall(key: any, mouth: () -> CFrame?, tips: () -> (Vector3?, Vector3?), pumps: { number })
	local template, at = globTemplate, mouth()
	if not ready() or not hasCast or not template or not at or not near(at.Position, Tune.RANGE) then return end
	local own = Tune.WEB_BALL
	if webBalls.HeartOf ~= template then
		webBalls.HeartOf, webBalls.Heart = template, selfLit(template, Color3.fromRGB(255, 250, 240))
	end
	local ball = motorParts.Take(silkBalls, webBalls.Heart or template)
	if ball then ball.Part.Transparency = 0 end
	local pulls = {}
	for k = 1, math.round(own.THREADS * math.max(fxBudget.Share(), 0.5)) do
		pulls[k] = webBalls.TakePull()
	end
	local host, crust, glow = webBalls.NewSkin()
	host.WorldPosition = at.Position
	crust.Enabled, glow.Enabled = false, false
	webBalls.All[#webBalls.All + 1] = {
		Key = key,
		Mouth = mouth,
		Tips = tips,
		Pumps = pumps,
		Age = 0,
		Pumped = 0,
		Ball = ball,
		Pulls = pulls,
		Drawn = {},
		At = host,
		Crust = crust,
		Glow = glow,
		LitAt = 0,
		Center = nil,
		To = nil,
		Flight = 0,
		ShotAt = 0,
		ShotFrom = nil,
		Paint = kit.Paint,
	}
end

-- The ball charged for `key` let go at `to`, on it in `flight` seconds, and gone there (its caller's silk lands).
function spiderFx.ShootBall(key: any, to: Vector3, flight: number)
	for _, web in webBalls.All do
		if web.Key ~= key or web.To then continue end
		web.To, web.Flight, web.ShotAt, web.ShotFrom = to, math.max(flight, 0.01), web.Age, web.Center
		local at = web.Center
		if not at or not near(at, Tune.RANGE) then continue end
		-- (Spit's own ring and wisps would hang before her face.)
		local found = place("Spit", at, to - at)
		emit(found, "Core", 1)
		emit(found, "Pixels", roll(Tune.SPIT_PIXELS))
	end
end

function webBalls.Free(index: number)
	local web = webBalls.All[index]
	if web.Ball then motorParts.Release(silkBalls, web.Ball) end
	for _, pull in web.Pulls do
		pull.Beam.Enabled = false
		webBalls.Pulls[#webBalls.Pulls + 1] = pull
	end
	web.At:Destroy()
	webBalls.All[index] = webBalls.All[#webBalls.All]
	webBalls.All[#webBalls.All] = nil
end

-- The ball charged for `key` torn open where it is: dry silk, thrown out.
function spiderFx.PopBall(key: any)
	for index = #webBalls.All, 1, -1 do
		local web = webBalls.All[index]
		if web.Key ~= key then continue end
		local at = web.Center
		webBalls.Free(index)
		if not at or not near(at, Tune.RANGE) then continue end
		local found = place("Snap", at)
		emit(found, "Pixels", roll(Tune.LINE_RING_PIXELS))
		emit(found, "Shreds", 5)
		-- Small and near, or one crosses the lens and hides her; two frames on, since the shot that bursts it throws
		-- its own in this one.
		later(0.03, function()
			local own = Tune.WEB_BALL
			throwSilk(at, thrownPieces.FloorUnder(at), roll(own.PIECES), own.OUT, own.LIFT, 0.4)
		end)
	end
end

-- Where the threads of a pump at `from` seconds come from, round the ball at `center`: the first off her blades, the rest
-- out of the air all round her mouth.
function webBalls.Pull(web: TWebBall, mouth: CFrame, center: Vector3, from: number)
	local own = Tune.WEB_BALL
	local way, up, side = mouth.ZVector, mouth.YVector, mouth.XVector
	local left, right = web.Tips()
	local tips = { left, right }
	local count = #web.Pulls
	local round = random:NextNumber(0, 2 * math.pi)
	for k = 1, count do
		local angle = round + (k + random:NextNumber(-0.25, 0.25)) / count * 2 * math.pi
		local out = side * math.cos(angle) + up * math.sin(angle)
		-- Over the ball is her face: what comes from there comes from further before her.
		local lean = random:NextNumber(0.2, 0.6) + 1.3 * math.max(math.sin(angle), 0)
		local start = (out + way * lean).Unit * random:NextNumber(own.FROM.Min, own.FROM.Max)
		-- Its end comes in from under or before the ball, never from over it: her snout is there.
		local around = way:Cross(out)
		if around:Dot(up) > 0 then around = -around end
		local tip = if k <= own.BLADES then tips[k] else nil
		if tip then start = tip - center end
		if tip or math.sin(angle) > 0.2 then
			-- Off a blade or from over her head: round before her face, or it goes through a fang or her snout.
			around = (way - start.Unit * way:Dot(start.Unit)).Unit
		end
		web.Drawn[k] = { From = start, Side = around, At = from + random:NextNumber(0, own.APART) }
	end
end

-- A pump of `web` at `from` seconds, its ball at `center`: silk pulled in, its crust and its light as big as it is now.
function webBalls.Pump(web: TWebBall, mouth: CFrame, center: Vector3, from: number)
	local own = Tune.WEB_BALL
	webBalls.Pull(web, mouth, center, from)
	local size = own.RADIUS * (web.Pumped / #web.Pumps) ^ 0.6
	web.Crust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.85 * size),
		NumberSequenceKeypoint.new(0.75, 0.75 * size),
		NumberSequenceKeypoint.new(1, 0),
	})
	-- As far as its drag lets it go: out to the ball's skin.
	web.Crust.Speed = NumberRange.new(8 * size, 9.5 * size)
	web.Glow.Size = NumberSequence.new(5 * size)
	web.Crust.Enabled, web.Glow.Enabled = true, true
	if not near(center, Tune.RANGE) then return end
	for k = own.BLADES + 1, math.min(own.BLADES + 2, #web.Pulls) do
		local spot = center + web.Drawn[k].From
		emit(place("Spit", spot, center - spot), "Pixels", roll(own.PIXELS))
	end
	flashLight(center + mouth.ZVector * 2, own.LIGHT, 22, 0.3)
	web.LitAt = web.Age + 0.2
end

-- A thread's way in: where it is off the ball and the way it goes there, from `share` 1 out at its start (`far` off
-- along `along`) to 0 at the ball's `skin`, turned round by `side` as it comes.
function webBalls.WayIn(along: Vector3, side: Vector3, far: number, skin: number, share: number): (Vector3, Vector3)
	local swirl = Tune.WEB_BALL.SWIRL
	local turn = swirl * (1 - share)
	local out = along * math.cos(turn) + side * math.sin(turn)
	local round = side * math.cos(turn) - along * math.sin(turn)
	local reach = skin + (far - skin) * share
	return out * reach, out * (far - skin) - round * (swirl * reach)
end

-- The threads on their way in to the ball at `center`, which looks along `way`.
function webBalls.DrawPulls(web: TWebBall, center: Vector3, radius: number, way: Vector3)
	local own = Tune.WEB_BALL
	local skin = radius * 0.7
	for k, drawn in web.Drawn do
		local pull = web.Pulls[k]
		if not pull then continue end
		local beam = pull.Beam
		local u = (web.Age - drawn.At) / own.IN
		local isIn = u > 0 and u < 1 and not web.To
		if beam.Enabled ~= isIn then beam.Enabled = isIn end
		if not isIn then continue end

		-- Slowly off, faster and faster, its front long there as its end leaves the air.
		local caught = math.min(u / own.CATCH, 1)
		local front = 1 - caught ^ 1.6
		local back = 1 - math.clamp((u - 0.12) / 0.88, 0, 1) ^ 2
		local far, along = drawn.From.Magnitude, drawn.From.Unit
		local head, headWay = webBalls.WayIn(along, drawn.Side, far, skin, front)
		local tail, tailWay = webBalls.WayIn(along, drawn.Side, far, skin, back)
		local third = (back - front) / 3
		pull.Near.WorldCFrame = CFrame.fromMatrix(center + head, headWay.Unit, headWay:Cross(way).Unit)
		pull.Far.WorldCFrame = CFrame.fromMatrix(center + tail, tailWay.Unit, tailWay:Cross(way).Unit)
		-- Thin till it catches: broad in the air, its front is the end of a paddle.
		beam.Width0 = own.WIDE * (0.3 + 0.7 * caught)
		beam.CurveSize0 = headWay.Magnitude * third
		beam.CurveSize1 = tailWay.Magnitude * third
	end
end

-- How big its pumps have made it (0 to 1), a little over at each and less of it by nothing in between; and is it full.
function webBalls.GrownBy(web: TWebBall): (number, boolean)
	local grown, isFull = 0, true
	for _, from in web.Pumps do
		local u = math.clamp((web.Age - from) / Tune.WEB_BALL.GROWS, 0, 1)
		grown += backOut(u) / #web.Pumps
		isFull = isFull and u >= 1
	end
	return math.max(grown, 0), isFull
end

function webBalls.Step(dt: number)
	local own = Tune.WEB_BALL
	local was = kit.Paint
	for index = #webBalls.All, 1, -1 do
		local web = webBalls.All[index]
		web.Age += dt
		kit.Paint = web.Paint
		local age = web.Age
		local mouth = web.Mouth()
		local flown = if web.To then (age - web.ShotAt) / web.Flight else 0
		if not mouth or flown >= 1 then
			webBalls.Free(index)
			continue
		end

		local grown, isFull = webBalls.GrownBy(web)
		local way = mouth.ZVector
		local radius = own.RADIUS * grown ^ 0.6
		local center = mouth.Position + way * own.AHEAD - mouth.YVector * (own.DROP + radius)
		for n, from in web.Pumps do
			if age < from or n <= web.Pumped or web.To then continue end
			web.Pumped = n
			webBalls.Pump(web, mouth, center, from)
		end
		if isFull then
			center += Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1)) * own.TREMBLE
		end
		local frame = CFrame.lookAt(center, center + way) * CFrame.Angles(0, 0, age * 5)
		local long = 1
		local to, from = web.To, web.ShotFrom
		if to and from then
			-- Drawn out along its flight.
			center = from:Lerp(to, flown * flown * 0.4 + flown * 0.6)
			frame = CFrame.lookAt(center, to + (to - from))
			long = 1.7
		end
		web.Center = center
		web.At.WorldPosition = center

		-- (Its lamp is the kit's one: kept low between the pumps' flashes, never over them.)
		if web.Pumped > 0 and age > web.LitAt and near(center, Tune.RANGE) then
			web.LitAt = age + 0.12
			flashLight(center + way * 2, own.EMBER, 18, 0.4)
		end
		local ball, thin = web.Ball, 1 / math.sqrt(long)
		if ball and ball.Mesh then
			ball.Joint.Transform = frame
			ball.Mesh.Scale = Vector3.new(thin, thin, long) * (radius * 2 * own.HEART)
		end
		webBalls.DrawPulls(web, center, radius, way)
	end
	kit.Paint = was
end

-- Its web thrown from `from` onto `to` over `flight` seconds, the ball it wound (Wind) going with it: a net of thread
-- thrown open on its way, `radius` studs across the floor as it lands. `onLand` runs where it lands, drawn or not.
function spiderFx.Cast(from: Vector3, to: Vector3, flight: number, radius: number, onLand: (Vector3) -> ())
	local isReady = ready()
	local thread, ball, bead = strandTemplate, globTemplate, beadTemplate
	if not isReady or not hasCast or not thread or not ball or not bead then
		-- A kit from before the cast: the volley's glob flies in its place.
		spiderFx.Glob(from, to, flight, onLand)
		return
	end

	-- What it wound is what flies (kit-wide, one boss at a time); with nothing wound, a glob.
	local hubFrom = Tune.GLOB_WIDTH
	for _, wind in winds do
		if wind.LetGoAge then continue end
		hubFrom = math.max(wind.Radius * 2, 1)
		-- Let go long ago: its next step takes it away.
		wind.LetGoAge = -math.huge
	end
	local spokes, rings = Tune.NET_SPOKES, Tune.NET_RINGS
	local hub = motorParts.Take(silkBalls, ball)
	if hub then hub.Part.Transparency = 0 end
	local weights, strands = {}, {}
	for _ = 1, spokes do
		local mover = motorParts.Take(silkBalls, bead)
		if mover then weights[#weights + 1] = mover end
	end
	takeThreads(strands, spokes * rings * 2, thread)
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local net: TNet = {
		Hub = hub,
		Weights = weights,
		Threads = strands,
		Knots = table.create(1 + spokes * rings, from),
		Before = table.create(1 + spokes * rings, from),
		From = from,
		To = to,
		Flight = math.max(flight, 0.05),
		Radius = radius,
		HubFrom = hubFrom,
		Arc = math.max(flat.Magnitude * Tune.NET_ARC, Tune.NET_ARC_MIN),
		Right = if flat.Magnitude > 1e-3 then flat.Unit:Cross(UP) else Vector3.xAxis,
		Turn = random:NextNumber(0, math.pi * 2),
		Age = 0,
		OnLand = onLand,
		HasLanded = false,
		LetGoAge = nil,
		TrailAt = from,
		Gather = nil,
		LastStep = Tune.NET_STEP,
	}
	-- Bunched in the ball, each knot a little off the next (two on one spot have no thread between them to draw),
	-- and going its way.
	local going = netCenter(net, Tune.NET_STEP / net.Flight) - from
	for n = 1, 1 + spokes * rings do
		local off = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1)) * 0.4
		net.Knots[n] = from + off
		net.Before[n] = from + off * 0.7 - going
	end
	nets[#nets + 1] = net
	if not near(from, Tune.RANGE) then return end

	local found = place("Cast", from, going)
	emit(found, "Core", 1)
	emit(found, "Jet", roll(Tune.CAST_JET))
	emit(found, "Pixels", roll(Tune.CAST_PIXELS))
	emit(found, "Shreds", roll(Tune.CAST_SHREDS))
	emit(found, "Puff", roll(Tune.CAST_PUFF))
end

-- A body its web holds for `seconds` (what `body` answers each frame: its root's frame, an R6 one; nil lets it go):
-- laced in fine thread from its ankles to its chest and strung to the floor all round, pulled at while it struggles,
-- its threads snapping one by one before the lace bursts off as it tears free. `key` names the body; `limbs`, where
-- given, are what it is wound on as they are posed (its root's frame alone takes its arms hanging and its trunk
-- upright).
function spiderFx.Bind(key: any, body: () -> CFrame?, seconds: number, limbs: TLimbs?)
	if not ready() or not hasCast then return end
	local strand = strandTemplate
	local frame = body()
	if not strand or not frame then return end
	if not near(frame.Position, Tune.RANGE) then return end
	for _, bind in binds do
		if bind.Key == key then return end
	end

	local strands, pins, sways = {}, {}, {}
	takeThreads(strands, #SILK.OVER * 5 + SILK.LACE_LENGTHS * 2, strand)
	fitBody(frame, limbs)
	for n, over in SILK.OVER do
		local spot = bodyHull(over[1], over[2], 1)
		local out = Vector3.new(spot.X - frame.X, 0, spot.Z - frame.Z).Unit
		pins[n] = pinOut(frame, spot, out, between(SILK.OUT))
		sways[n] = out:Cross(UP)
	end
	binds[#binds + 1] = {
		Key = key,
		Body = body,
		Limbs = limbs,
		Seconds = seconds,
		Age = 0,
		Threads = strands,
		Pins = pins,
		Sways = sways,
		Pinned = 0,
		Snapped = 0,
		TugAt = Tune.BIND_TUG,
		WispOwed = 0,
		HasBurst = false,
	}
	-- The net that caught it, still lying there, is drawn in round it.
	for _, net in nets do
		local off = net.To - frame.Position
		if net.HasLanded and off.X * off.X + off.Z * off.Z <= net.Radius * net.Radius then
			net.Gather = frame.Position
		end
	end

	local found = place("Bind", frame.Position + UP * Tune.BIND_MIDDLE, UP)
	emit(found, "Core", 1)
	emit(found, "Pixels", roll(Tune.BIND_PIXELS))
	emit(found, "Shreds", roll(Tune.BIND_SHREDS))
end

-- A body's legs bound in its web until `body` (its bound legs' frame: an R6 root's, as if they hung straight under
-- it) answers nil or Unlace: laced from the ankles to the hips, wound on as its net lands and drawn tight. `key`
-- names the body. The net that caught it, lying there, is drawn in round it.
function spiderFx.Lace(key: any, body: () -> CFrame?)
	if not ready() or not hasCast then return end
	local strand = strandTemplate
	local frame = body()
	if not strand or not frame then return end
	for _, lace in laces do
		if lace.Key == key then return end
	end

	local strands = {}
	takeThreads(strands, Tune.LACE_LENGTHS * 2, strand)
	laces[#laces + 1] = { Key = key, Body = body, Threads = strands, Age = 0, GoneAge = nil, WispOwed = 0 }
	for _, net in nets do
		local off = net.To - frame.Position
		if off.X * off.X + off.Z * off.Z <= net.Radius * net.Radius * 4 then net.Gather = frame.Position end
	end
	if not near(frame.Position, Tune.RANGE) then return end

	local found = place("Bind", frame.Position + UP * Tune.BIND_MIDDLE, UP)
	emit(found, "Pixels", roll(Tune.BIND_PIXELS))
	emit(found, "Shreds", roll(Tune.BIND_SHREDS))
end

-- Body `key` tears its legs free: the lace is flung wide off them and thins to nothing, silk thrown. `isCovered`: gone at
-- once and unseen, a cocoon has closed over it.
function spiderFx.Unlace(key: any, isCovered: boolean?)
	for _, lace in laces do
		if lace.Key ~= key or lace.GoneAge then continue end
		if isCovered then
			lace.GoneAge = -math.huge
			continue
		end
		lace.GoneAge = lace.Age
		local frame = lace.Body()
		if not frame or not near(frame.Position, Tune.RANGE) then continue end
		local middle = frame:PointToWorldSpace(Vector3.new(0, Tune.BIND_MIDDLE, 0))
		local found = place("Bind", middle, UP)
		emit(found, "Core", 1)
		emit(found, "Pixels", roll(Tune.FREE_PIXELS))
		emit(found, "Shreds", roll(Tune.FREE_SHREDS))
		emit(found, "Puff", roll(Tune.FREE_PUFF))
		throwSilk(middle, thrownPieces.FloorUnder(middle), roll(Tune.FREE_PIECES), Tune.BRICK_OUT, Tune.BRICK_LIFT, 1)
	end
end

-- A whole body wound shut in silk over `seconds` (`body`: its root's frame each frame, nil once it is gone, which
-- bursts it), until CocoonBurst. The caller unsees the body once it is under.
function spiderFx.Cocoon(key: any, body: () -> CFrame?, seconds: number)
	local ball, frame = globTemplate, body()
	if not ready() or not hasCast or not ball or not frame then return end
	for _, cocoon in cocoonSilk.All do
		if cocoon.Key == key then return end
	end

	local balls, strands = {}, {}
	for _ = 1, #Tune.COCOON.SHELL do
		local mover = motorParts.Take(silkBalls, ball)
		if mover then balls[#balls + 1] = mover end
	end
	-- Fewer turns of it below High, never under half.
	local share = math.max(fxBudget.Share(), 0.5)
	local lengths = math.round(Tune.COCOON.LENGTHS * share)
	cocoonSilk.Take(strands, lengths * 2, cocoonSilk.Box)
	cocoonSilk.All[#cocoonSilk.All + 1] = {
		Key = key,
		Body = body,
		Seconds = math.max(seconds, 0.01),
		Balls = balls,
		Threads = strands,
		Lengths = lengths,
		Share = share,
		GoneFrames = 0,
		Laid = {},
		LaidLong = {},
		LaidWide = 0,
		LaidDrawn = 1,
		ShellWide = -1,
		ShellTall = -1,
		Age = 0,
		PulledAt = -math.huge,
		Pulls = 0,
		GoneAge = nil,
		Last = frame,
		Speed = 0,
		FleckOwed = 0,
	}
end

-- The cocoon drawn in: her blades shut on it, a gulp taken out of it (`isDrunk`, which leaves it thinner).
function spiderFx.CocoonPull(key: any, isDrunk: boolean)
	for _, cocoon in cocoonSilk.All do
		if cocoon.Key ~= key or cocoon.GoneAge then continue end
		cocoon.PulledAt = cocoon.Age
		if isDrunk then
			cocoon.Pulls += 1
		end
		local at = cocoon.Last.Position
		if not near(at, Tune.RANGE) then continue end
		local found = place("Wind", at, cocoon.Last.RightVector)
		emit(found, "Squirt", roll(Tune.WIND_SQUIRT))
		emit(found, "Bead", 1)
	end
end

-- The cocoon burst where it is: its silk off it in shreds all the way round.
function spiderFx.CocoonBurst(key: any)
	for _, cocoon in cocoonSilk.All do
		if cocoon.Key ~= key or cocoon.GoneAge then continue end
		cocoon.GoneAge = cocoon.Age
		local own = Tune.COCOON
		local at = cocoon.Last.Position
		if not near(at, Tune.RANGE) then continue end
		local floorY = thrownPieces.FloorUnder(at)
		-- Its light is the silk's white, whoever bursts it: hers would be red on the body inside.
		local was = kitLayers.SetPaint(kit, fxPaint.Of(KEY, WHITE))
		emit(place("Bind", at, UP), "Core", 1)
		for _, height in own.SPOTS do
			local spot = cocoon.Last:PointToWorldSpace(Vector3.new(0, height, 0))
			local found = place("Bind", spot, UP)
			emit(found, "Pixels", roll(own.PIXELS))
			emit(found, "Shreds", roll(own.SHREDS))
			emit(found, "Puff", roll(own.PUFF))
			-- Behind the flash: the body's own bricks are thrown on the burst's frame, already the longest one.
			later(own.PIECES_AT, function()
				throwSilk(spot, floorY, roll(own.PIECES), Tune.BRICK_OUT, Tune.BRICK_LIFT, 1)
			end)
		end
		flashLight(at, 0.6, 30, 0.35)
		flashScreen(at, 0.3, 0.3)
		kit.Paint = was
	end
end

-- A line it hauls on, drawn through what `points` answers each frame (from its jaws out: each blade that has it,
-- then what it holds; two at least) until that answers nil, when it falls as pixels: fine thread, straight from
-- point to point, ending on what it holds in three hairs. `key` names it. With `thick` it is a cord that thick, of a
-- cocoon's plain boxes.
function spiderFx.Line(key: any, points: () -> { Vector3 }?, thick: number?)
	if not ready() then return end
	local strand = strandTemplate
	if not strand then return end
	for _, line in lines do
		if line.Key == key then return end
	end

	local movers = {}
	local isPlain = thick ~= nil
	local lengths = if isPlain then Tune.LINE_PLAIN_LENGTHS else Tune.LINE_LENGTHS
	if isPlain then
		cocoonSilk.Take(movers, Tune.LINE_NEAR + lengths + 3, cocoonSilk.Box)
	else
		takeThreads(movers, Tune.LINE_NEAR + lengths + 3, strand)
	end
	lines[#lines + 1] = {
		Key = key,
		Points = points,
		Movers = movers,
		Lengths = lengths,
		Thick = thick or Tune.LINE_THICK,
		IsPlain = isPlain,
		From = nil,
		To = nil,
		RungAt = -math.huge,
		BeadOwed = 0,
	}
end

-- Line `key` yanked tight: it rings, and silk is shaken off where it holds.
function spiderFx.LineRing(key: any)
	for _, line in lines do
		if line.Key ~= key then continue end
		line.RungAt = clock
		local to = line.To
		if not to or not near(to, Tune.RANGE) then continue end
		local found = place("Snap", to)
		emit(found, "Pixels", roll(Tune.LINE_RING_PIXELS))
		-- (The cord a cocoon hangs by is under her own head: wisps would hang before her face.)
		if not line.IsPlain then emit(found, "Shreds", 3) end
	end
end

-- Its boss is dead: a glob in the air fades on its way, never landing (its warning is taken back:
-- EnemyAttacksService), and so does a web and the ball of one being wound; its line and its daze fade where they
-- are, its sacs' strings and a tied body's whip back, and what rode its body stops. Kit-wide: one boss at a time.
function spiderFx.LetGo()
	for _, glob in globs do
		if not glob.LetGoAge then glob.LetGoAge = glob.Age end
	end
	for _, thread in threads do
		thread.Faded = thread.Faded or 0
	end
	for _, daze in dazes do
		daze.Seconds = math.min(daze.Seconds, daze.Age + Tune.DAZE_OUT)
	end
	for _, net in nets do
		if not net.LetGoAge then net.LetGoAge = net.Age end
	end
	for _, wind in winds do
		if not wind.LetGoAge then wind.LetGoAge = wind.Age end
	end
	for index = #webBalls.All, 1, -1 do
		webBalls.Free(index)
	end
	for _, lace in laces do
		lace.GoneAge = lace.GoneAge or lace.Age
	end
	for _, cocoon in cocoonSilk.All do
		cocoon.GoneAge = cocoon.GoneAge or cocoon.Age
	end
	for key in anchors do
		cut(key, 0)
	end
	for _, storm in storms do
		if storm.Rope then spiderFx.FreeThreads(storm.Rope) end
	end
	table.clear(rides)
	table.clear(swings)
	table.clear(storms)
	table.clear(sips)
end

-- ============================== Worn by a player (the Brood set) ==============================

-- A blade of the Spider Legs driven into a body at `at`, coming in along `into`: steel's sparks and the hit's white
-- heart thrown back out of the wound, small; nothing on the floor (the body's own hurt is its hit flash).
function spiderFx.WornHit(at: Vector3, into: Vector3)
	if not ready() or not near(at, Tune.RANGE) then return end
	local found = placeSized("MawHit", WORN.HIT_SIZE, at, -into)
	emit(found, "Core", 1)
	emit(found, "Sparks", math.max(math.round(roll(Tune.MAW_HIT_SPARKS) * WORN.HIT_SIZE), 2))
	emit(found, "Pixels", math.max(math.round(roll(WORN.HIT_PIXELS) * WORN.HIT_SIZE), 1))
end

-- How big her Slam is for an impale out to `radius`.
local function impaleSize(radius: number): number
	return radius / math.sqrt(2) / WORN.SHOCK_SIDE
end

-- The Spider Legs' impale round `floor` (the wearer's feet), out to `radius` (the grace in): her landing with no pool of
-- light, sized so its shock's corners stand on the reach; a cut out of every blade (`blades`, where they came down) to
-- near the reach; the floor pushed up all over it, as if stabbed from below; a wave rolled to it.
function spiderFx.WornImpale(floor: Vector3, normal: Vector3, color: Color3, radius: number, blades: { Vector3 })
	if not ready() or not near(floor, Tune.RANGE) then return end
	local size = impaleSize(radius)
	local found = placeSized("Slam", size, floor + normal * Tune.LIFT, normal)
	tint(found, color)
	emit(found, "Bloom", 1)
	emit(found, "Core", 1)
	emit(found, "Shock", 1)
	emit(placeSized("Slam", size / WORN.ECHO, floor + normal * Tune.LIFT, normal), "Echo", 1)
	emit(found, "Pillar", math.round(roll(Tune.SLAM_PILLAR) * size))
	emit(found, "Pixels", math.round(roll(Tune.SLAM_PIXELS) * size))
	emit(found, "Flecks", math.round(roll(Tune.SLAM_FLECKS) * size))
	emit(found, "Dust", math.round(roll(Tune.SLAM_DUST) * size))
	emit(found, "FloorPixels", math.round(roll(Tune.SLAM_FLOOR_PIXELS) * size))
	throw(bricks, color, floor, floor.Y, math.round(roll(Tune.SLAM_BRICKS) * size), Tune.BRICK_OUT, Tune.BRICK_LIFT, 3)
	flashLight(floor, 0.52, 26, 0.3)

	for _, blade in blades do
		local out = Vector3.new(blade.X - floor.X, 0, blade.Z - floor.Z)
		if out.Magnitude < 0.3 then continue end
		local from = Vector3.new(blade.X, floor.Y, blade.Z)
		crack(from, floor + out.Unit * radius * WORN.CUT_SHARE, Tune.CUT_SECONDS * 2, color)
	end
	-- Stabbed up from under the floor all over the reach: bursts and chunks pushed up, the outer ones a beat later.
	local turn = random:NextNumber(0, math.pi * 2)
	for i = 1, WORN.SPIKES do
		local angle = turn + i * 2.39996
		local out = radius * math.sqrt((i - 0.5) / WORN.SPIKES) * 0.95
		local at = floor + Vector3.new(math.cos(angle) * out, 0, math.sin(angle) * out)
		local under, up, ground = floorUnder(at + UP * 2)
		if not under then continue end
		local stab = placeSized("Stab", WORN.STAB_SIZE, under + up * Tune.LIFT, up)
		tint(stab, ground)
		emit(stab, "Core", 1)
		emit(stab, "Pillar", math.max(math.round(roll(Tune.STAB_PILLAR) * 0.4), 1))
		emit(stab, "Pixels", math.max(math.round(roll(Tune.STAB_PIXELS) * 0.3), 1))
		if #rubble > 0 and near(under, Tune.SLAB_RANGE) then
			brokenFloor.Push(
				slabs,
				rubble[random:NextInteger(1, math.min(2, #rubble))],
				ground,
				under,
				under + UP * 2 + (under - floor).Unit * 0.5,
				out / radius * 0.08,
				WORN.SPIKE_HOLD
			)
		end
	end
	wave(floor, radius, WORN.WAVE_SPEED)
end

-- The blades raised for an impale at `points`: each glints as hers do when cocked, small.
function spiderFx.WornGlint(points: { Vector3 })
	if not ready() then return end
	for _, at in points do
		if not near(at, Tune.RANGE) then continue end
		local found = placeSized("Glint", WORN.GLINT_SIZE, at)
		emit(found, "Core", 1)
		emit(found, "Flecks", math.max(math.round(roll(Tune.GLINT_FLECKS) * WORN.GLINT_SIZE), 1))
	end
end

-- Her web lying `radius` wide on `floor` for `seconds`, drawn only: a player's, which no body wades in here (the
-- server slows what it holds).
function spiderFx.WornWeb(floor: Vector3, normal: Vector3, radius: number, seconds: number)
	patches[#patches + 1] = {
		Center = floor,
		Normal = normal,
		Radius = radius,
		Seconds = seconds,
		Age = 0,
		GlistenOwed = 0,
		IsEnding = false,
		IsDrawn = true,
	}
	if not ready() then return end
	local worn = look
	look = nil
	local found = placeSized("Web", radius / WORN.WEB_DRAWN, floor + normal * Tune.LIFT, normal)
	local web, sheen = found.Emitters.Web, found.Emitters.Sheen
	if web.Lifetime.Min ~= seconds then
		web.Lifetime = NumberRange.new(seconds)
		sheen.Lifetime = NumberRange.new(seconds)
	end
	fxBudget.Throw(web, 1)
	fxBudget.Throw(sheen, 1)
	emit(place("Web", floor + normal * 0.3, normal), "Shreds", Tune.PATCH_END_SHREDS)
	look = worn
end

-- Her thrown ball of silk (a stud under its mesh) and her thread's colour, always white, for a worn piece's own bundle
-- (silkBundle); nil until the kit is in the place.
function spiderFx.WornBall(): (BasePart?, Color3?)
	local strand = plainStrand
	if not ready() or not strand then return nil, nil end
	return plainGlob, strand.Color
end

-- What a bundle's silk bursts from, at `at`: always white, whatever look is on.
local function placeWornSilk(at: Vector3): TLayers
	local worn = look
	look = nil
	local found = placeSized("Bind", WORN.SILK_SIZE, at, UP)
	look = worn
	return found
end

-- A burst of a bundle's own silk at `at`: shreds of it as it is torn, else a wink of light.
function spiderFx.WornSilk(at: Vector3, isTorn: boolean)
	if not ready() or not hasCast or not near(at, Tune.RANGE) then return end
	local found = placeWornSilk(at)
	if isTorn then
		emit(found, "Shreds", roll(WORN.SHREDS))
	else
		emit(found, "Core", 1)
	end
end

-- The bursts a worn bite throws built ahead in the paint it is called in (Painted), one a call: `step` counts from 1, and
-- false says there was nothing left to build.
function spiderFx.WarmWorn(step: number): boolean
	if step == 1 then
		if ready() and hasCast then placeWornSilk(motorParts.PARK.Position) end
	elseif step == 2 then
		placeSized("Bite", WORN.CRUNCH_SIZE, motorParts.PARK.Position)
	elseif step == 3 then
		placeSized("Feed", WORN.FEED_SIZE, motorParts.PARK.Position)
	end
	return step <= 3
end

-- What a wearer's first impale out to `radius` throws (WornImpale) built ahead in the paint it is called in, a piece a
-- call: 40 to 60 ms of a phone's in the frame it slammed. `built` is how many pieces are; returns how many are now
-- (math.huge: all).
function spiderFx.WarmImpale(built: number, radius: number): number
	if not ready() then return built end
	local parked = motorParts.PARK.Position
	if built == 0 then
		placeSized("Slam", impaleSize(radius), parked)
	elseif built == 1 then
		placeSized("Slam", impaleSize(radius) / WORN.ECHO, parked)
	elseif built < 2 + WORN.SPIKES then
		-- All of them are thrown in one frame, each from a copy of its own: the next one is made once the others are out.
		for _ = 1, built - 1 do
			placeSized("Stab", WORN.STAB_SIZE, parked)
		end
	else
		-- Its cracks and spikes are of the two smallest slabs alone.
		for index = 1, math.min(2, #rubble) do
			if not motorParts.WarmFree(slabs.Parts, rubble[index], WORN.WARM_SLABS, 1) then return built + 1 end
		end
		return math.huge
	end
	return built + 1
end

-- The Queen's Fangs shut through what they hold at `at`, facing `forward`: a flash of steel (its silk is WornSilk's, and what
-- it was made of enemyImpacts' to throw).
function spiderFx.WornCrunch(at: Vector3, forward: Vector3)
	if not ready() or not near(at, Tune.RANGE) then return end
	emit(placeSized("Bite", WORN.CRUNCH_SIZE, at, forward), "Core", 1)
end

-- A meal run along `along` (0 where it starts, 1 where it goes) over `seconds`, small: her feed's bead and its trail,
-- and one small bloom where it ends; none of her motes rising off a whole body (round a player they were a cloud).
function spiderFx.WornFeed(along: (share: number) -> Vector3?, seconds: number)
	if not ready() then return end
	wornFeeds[#wornFeeds + 1] = { Along = along, Seconds = math.max(seconds, 0.01), Age = 0, Paint = kit.Paint }
end

-- Runs `run` (calls of this kit's, for a worn piece's trick) with its effects in `color`'s family instead of her neon
-- red and her cuts' glow (nil: as authored), what runs on after it (a crack's embers, a wave, a gulp) too.
function spiderFx.Painted(color: Color3?, run: () -> ())
	kitLayers.Painted(kit, fxPaint.OfMany({ { From = KEY, To = color }, { From = Tune.FLAME, To = color } }), run)
end

-- One frame in real time, unless something else steps the kit (Update: BossController in a match). The Brood set's
-- tricks step it so in the lobby, where nothing else does; it never counts as stepping it itself.
function spiderFx.StepUnlessDriven(dt: number, now: number)
	if os.clock() - updatedAt < WORN.DRIVEN_SECONDS then return end
	spiderFx.Step(dt, now, 1)
end

-- ============================== Each frame ==============================

local function stepCracks(dt: number)
	local was = kit.Paint
	for i = #cracks, 1, -1 do
		local found = cracks[i]
		kit.Paint = found.Paint
		found.Age += dt
		local points = found.Points
		local count = #points
		local size = found.Size
		local due = math.min(math.floor(found.Age / found.Cut * count) + 1, count)
		for k = found.Laid + 1, due do
			-- The square where the blade bit, then the dark groove and the glow in it taking turns, each two steps long;
			-- the glow to its very end.
			local layer = if k == 1 then "Bite" elseif k % 2 == 0 and k < count then "Groove" else "Glow"
			local laid = if size then placeSized("Crack", size, points[k], UP) else place("Crack", points[k], UP)
			emit(laid, layer, 1)
		end
		found.Laid = due
		if due < count then continue end

		if found.Age > found.Cut + Tune.EMBER_SECONDS then
			cracks[i] = cracks[#cracks]
			cracks[#cracks] = nil
			continue
		end
		local owed = found.EmberOwed + Tune.EMBER_RATE * (size or 1) * found.Embers * dt
		local rising = math.floor(owed)
		found.EmberOwed = owed - rising
		for _ = 1, rising do
			local at = points[random:NextInteger(1, count)]
			emit(if size then placeSized("Crack", size, at, UP) else place("Crack", at, UP), "Rise", 1)
		end
	end
	kit.Paint = was
end

-- Each chopping blade's slash: a strip laid over what its edge swept since last frame.
local function stepSwings()
	local template = slashTemplate
	for i = #swings, 1, -1 do
		local swing = swings[i]
		local root, tip = swing.Edge()
		if not root or not tip or clock >= swing.EndsAt then
			swings[i] = swings[#swings]
			swings[#swings] = nil
			continue
		end

		local lastRoot, lastTip = swing.Root, swing.Tip
		swing.Root, swing.Tip = root, tip
		if not lastRoot or not lastTip or not template then continue end
		local swept = tip - lastTip
		local length = swept.Magnitude
		local blade = (tip - root) + (lastTip - lastRoot)
		if length < Tune.SLASH_MIN or blade.Magnitude < 1e-3 or not near(tip, Tune.RANGE) then continue end
		local z = swept / length
		local across = blade - z * blade:Dot(z)
		if across.Magnitude < 1e-3 then continue end
		local mover = motorParts.Take(slashParts, template)
		if not mover then continue end

		local x = across.Unit
		local width = blade.Magnitude / 2 * Tune.SLASH_SHARE
		mover.Joint.Transform = CFrame.fromMatrix(lastTip:Lerp(tip, 0.5) - x * (width / 2), x, z:Cross(x), z)
		local mesh = mover.Mesh
		if mesh then mesh.Scale = Vector3.new(width, Tune.SLASH_THICK, length + 0.2) end
		mover.Part.Color = Tune.SLASH_HOT_COLOR
		mover.Part.Transparency = Tune.SLASH_THIN
		slashes[#slashes + 1] = { Mover = mover, Age = 0, IsCooled = false, Color = swing.Color }
	end
end

local function stepSlashes(dt: number)
	for i = #slashes, 1, -1 do
		local slash = slashes[i]
		slash.Age += dt
		local age = slash.Age
		local mover = slash.Mover
		if age >= Tune.SLASH_FADE then
			motorParts.Release(slashParts, mover)
			slashes[i] = slashes[#slashes]
			slashes[#slashes] = nil
			continue
		end
		if age < Tune.SLASH_HOT then continue end
		local faded = (age - Tune.SLASH_HOT) / (Tune.SLASH_FADE - Tune.SLASH_HOT)
		if not slash.IsCooled then
			slash.IsCooled = true
			mover.Part.Color = slash.Color
		end
		mover.Part.Transparency = Tune.SLASH_THIN + (1 - Tune.SLASH_THIN) * faded
	end
end

local function stepWaves(dt: number)
	local rays = Tune.FRONT_RAYS
	local was = kit.Paint
	for i = #waves, 1, -1 do
		local rolling = waves[i]
		kit.Paint = rolling.Paint
		rolling.Radius = math.min(rolling.Radius + rolling.Speed * dt, rolling.Max)
		rolling.Owed += Tune.FRONT_RATE * (rolling.Radius / rolling.Max + 0.3) * dt
		local count = math.min(math.floor(rolling.Owed), rays)
		rolling.Owed -= count
		rays -= count
		for _ = 1, count do
			local turn = random:NextNumber(0, math.pi * 2)
			local point = rolling.Center + Vector3.new(math.cos(turn), 0, math.sin(turn)) * rolling.Radius
			local floor, normal, color = floorUnder(point)
			if not floor or not near(floor, Tune.RANGE) then continue end
			local found = place("Front", floor + normal * Tune.LIFT, normal)
			tint(found, color)
			emit(found, "Lick", 1)
			emit(found, "Stand", random:NextInteger(1, 2))
			emit(found, "FloorPixels", 1)
			if random:NextNumber() < Tune.FRONT_DUST_CHANCE then emit(found, "Dust", 1) end
			if random:NextNumber() < Tune.FRONT_BRICK_CHANCE then
				throw(bricks, color, floor, floor.Y, 1, Tune.BRICK_OUT, Tune.BRICK_LIFT, 0.5)
			end
			if #rubble > 0 and random:NextNumber() < Tune.FRONT_SLAB_CHANCE and near(floor, Tune.SLAB_RANGE) then
				brokenFloor.Push(
					slabs,
					rubble[random:NextInteger(1, math.min(2, #rubble))],
					color,
					floor,
					rolling.Center + UP * (rolling.Radius / 3),
					0,
					Tune.FRONT_SLAB_HOLD
				)
			end
		end
		if rolling.Radius < rolling.Max then continue end
		waves[i] = waves[#waves]
		waves[#waves] = nil
	end
	kit.Paint = was
end

-- A sac's lace and the chords between its threads (`strings`, a ring of them), `swell` its ring and `gone` how far
-- it is through going with the sac (flung wider, sinking, thinning to nothing); true once the lace is wound on.
local function layEgg(strings, egg, swell: number, gone: number): boolean
	local frame = CFrame.new(egg.Floor)
	local wound = math.min((clock - egg.LacedAt) / Tune.SAC_LACE_WIND, 1)
	-- Closed onto the shell from loose, shaken by a hit, flung off it and falling in at the end.
	local flung = 1 - (1 - gone) ^ 3
	local wide = (Tune.BIND_LOOSE + (1 - Tune.BIND_LOOSE) * backOut(wound))
		* (1.03 + 0.05 * (swell - 1))
		* (1 + Tune.SAC_GONE_FLING * flung)
	local thick = SILK.THICK * (1 - smooth(gone))
	local sink = 1 - Tune.SAC_GONE_SINK * gone * gone
	local low, high = Tune.SAC_LACE_Y[1] * sink, Tune.SAC_LACE_Y[2] * sink
	local lengths = Tune.SAC_LACE_LENGTHS
	windRound(egg.Lace, 0, lengths, frame, sacShell, low, high, 0.4, Tune.SAC_LACE_TURNS, wound, wide, thick)
	windRound(egg.Lace, lengths, lengths, frame, sacShell, low, high, 2.8, -Tune.SAC_LACE_TURNS, wound, wide, thick)

	local index = 0
	local chords = egg.Chords
	for i, string in strings do
		local beside = strings[i % #strings + 1]
		local reach = math.min(string.Reach, beside.Reach)
		local top, besideTop = string.Top or string.From, beside.Top or beside.From
		for _, share in Tune.SAC_CHORDS do
			local from, to = top:Lerp(string.Out, share), besideTop:Lerp(beside.Out, share)
			local knot = from:Lerp(to, 0.5) - UP * ((to - from).Magnitude * Tune.SAC_CHORD_SAG)
			-- Hung once both its threads have run out past it.
			local hung = if reach >= share then thick * swell else 0
			local near_, far = chords[index + 1], chords[index + 2]
			index += 2
			if near_ then layThread(near_, from, knot, hung) end
			if far then layThread(far, knot, to, hung) end
		end
	end
	return wound >= 1
end

local function stepAnchors()
	for key, found in anchors do
		local goneAt = found.GoneAt
		local stagger = found.Stagger
		local seconds = found.Seconds
		local since = if goneAt then clock - goneAt else 0
		if goneAt and since - (#found.Strings - 1) * stagger >= seconds then
			for _, string in found.Strings do
				local shell, foot, movers = string.Shell, string.Floor, string.Movers
				if shell then shell:Destroy() end
				if foot then foot:Destroy() end
				if not movers then continue end
				for _, mover in movers do
					freeThread(mover)
				end
			end
			local egg = found.Egg
			if egg then
				for _, mover in egg.Lace do
					freeThread(mover)
				end
				for _, mover in egg.Chords do
					freeThread(mover)
				end
			end
			anchors[key] = nil
			continue
		end

		if found.IsStill then continue end

		-- Rung out: one last write at rest, then left alone until it is shot again or gone.
		local rung = clock - found.TwangAt
		local ring = Tune.ANCHOR_TWANG * math.exp(-Tune.ANCHOR_TWANG_DECAY * rung)
		local isRungOut = ring < 0.02
		local swell = if isRungOut then 1 else 1 + ring * math.abs(math.sin(Tune.ANCHOR_TWANG_RATE * rung))
		local width = found.Width * swell
		local isAllPinned = true
		local egg = found.Egg
		for index, string in found.Strings do
			local beam, foot, movers = string.Beam, string.Floor, string.Movers
			if beam then
				beam.Width0 = width
				beam.Width1 = width
			end
			-- A Beam pinned is left where it is; thread is laid again while it rings or what it holds moves.
			if string.IsPinned and not goneAt and not movers then continue end
			local gone = if goneAt then math.clamp((since - (index - 1) * stagger) / seconds, 0, 1) else 0
			local shot = math.clamp((clock - string.StartsAt) / Tune.ANCHOR_SHOOT, 0, 1)
			local out = string.Out
			local top = string.From
			local reach = 1 - (1 - shot) * (1 - shot)
			local thin = 1
			if egg and goneAt then
				-- A sac's web (always fine thread) melts where it lies instead of whipping back: nothing holds its
				-- top now, so it falls to the floor under it, slumping out toward its pin, thinner as it goes.
				local fall = gone * gone
				top = top:Lerp(Vector3.new(top.X, out.Y, top.Z), fall):Lerp(out, Tune.SAC_GONE_SLUMP * fall)
				string.Top = top
				thin = 1 - smooth(gone)
			else
				reach *= 1 - gone
			end
			string.Reach = reach
			if movers then
				layTie(movers, top, out, reach, swell * thin)
			elseif foot then
				foot.WorldPosition = top:Lerp(out, reach)
			end
			if gone > 0 and not string.IsLoose then
				string.IsLoose = true
				-- Let go one after another, each is seen to go: a puff off its pin, and a sac's sheds its silk.
				if stagger > 0 then emit(place("Anchor", out, UP), "Puff", 3) end
				if egg and near(out, Tune.RANGE) then
					local shed = place("Line", top:Lerp(out, 0.4))
					emit(shed, "Fall", 3)
					emit(shed, "Shreds", 1)
				end
			end
			if shot < 1 then
				isAllPinned = false
			elseif not string.IsPinned then
				string.IsPinned = true
				emit(place("Anchor", string.Out, UP), "Puff", 3)
			end
		end
		if egg then
			local whole = seconds + (#found.Strings - 1) * stagger
			local gone = if goneAt then math.clamp(since / whole, 0, 1) else 0
			isAllPinned = layEgg(found.Strings, egg, swell, gone) and isAllPinned
		end
		found.IsStill = isRungOut and isAllPinned and not goneAt
	end
end

-- Where `glob` is `u` of the way along its flight.
local function globAt(glob: TGlob, u: number): Vector3
	local gone = math.clamp(u, 0, 1)
	return glob.From:Lerp(glob.To, gone) + UP * (glob.Arc * 4 * gone * (1 - gone))
end

local function stepGlobs(dt: number)
	for i = #globs, 1, -1 do
		local glob = globs[i]
		glob.Age += dt
		local u = math.min(glob.Age / glob.Flight, 1)
		local at = globAt(glob, u)
		local mover = glob.Mover
		local letGoAge = glob.LetGoAge
		local faded = if letGoAge then (glob.Age - letGoAge) / Tune.LET_GO else 0
		if mover and dt > 0 then
			local way = at - glob.Last
			local speed = way.Magnitude / dt
			-- Stretched along its flight the faster it goes, and wobbling: a wet ball, not a stone.
			local stretch = math.min(speed / 60, 1)
				* Tune.GLOB_STRETCH
				* (0.7 + 0.3 * math.sin(glob.Age * Tune.GLOB_WOBBLE))
			if way.Magnitude > 1e-3 then mover.Joint.Transform = CFrame.lookAt(at, at + way) end
			local rings, tails = glob.Rings, glob.Tails
			local core = if #rings > 0 then Tune.GLOB_CORE else 1
			local flat, long = 1 / math.sqrt(1 + stretch), 1 + stretch
			local mesh = mover.Mesh
			if mesh then
				local wide = Tune.GLOB_WIDTH * core
				mesh.Scale = Vector3.new(wide * flat, wide * flat, wide * long)
			end
			if letGoAge then mover.Part.Transparency = math.min(faded, 1) end

			-- Its rings whirl about its flight, and its threads stream back along the way it came.
			local left = 1 - math.min(faded, 1)
			local ball = mover.Joint.Transform * CFrame.Angles(0, 0, glob.Age * Tune.GLOB_WHIRL * 2 * math.pi)
			for n = 1, Tune.GLOB_RINGS do
				local base = (n - 1) * Tune.RING_LENGTHS
				layRing(
					rings,
					base,
					ball,
					RING_TILTS[n],
					Tune.GLOB_WIDTH * 0.52,
					flat,
					long,
					1,
					Tune.GLOB_RING_THICK * left
				)
			end
			local back = Tune.GLOB_TAIL / glob.Flight
			local near_, far = globAt(glob, u - back), globAt(glob, u - back * 2)
			for n = 1, Tune.GLOB_TAILS do
				local angle = n / Tune.GLOB_TAILS * 2 * math.pi
				local off = ball:VectorToWorldSpace(Vector3.new(math.cos(angle), math.sin(angle), 0))
					* (Tune.GLOB_WIDTH * 0.3)
				local first, second = tails[n * 2 - 1], tails[n * 2]
				local thick = Tune.GLOB_TAIL_THICK * left
				if first then layThread(first, at + off, near_ + off * 0.5, thick) end
				if second then layThread(second, near_ + off * 0.5, far, thick * 0.6) end
			end

			if not letGoAge and (at - glob.TrailAt).Magnitude >= Tune.GLOB_TRAIL and near(at, Tune.RANGE) then
				glob.TrailAt = at
				local found = place("GlobTrail", at)
				emit(found, "Trail", 1)
				if random:NextNumber() < Tune.GLOB_SHRED_CHANCE then emit(found, "Shreds", 1) end
			end
		end
		glob.Last = at
		if u < 1 and faded < 1 then continue end

		if mover then motorParts.Release(globParts, mover) end
		for _, thread in glob.Rings do
			freeThread(thread)
		end
		for _, thread in glob.Tails do
			freeThread(thread)
		end
		globs[i] = globs[#globs]
		globs[#globs] = nil
		if not letGoAge then glob.OnLand(glob.To) end
	end
end
local function stepPatches(dt: number)
	for i = #patches, 1, -1 do
		local patch = patches[i]
		patch.Age += dt
		local web = patch.Web
		if web then
			if patch.Age < RED_SILK.OPEN_SECONDS + dt then
				local u = math.min(patch.Age / RED_SILK.OPEN_SECONDS, 1)
				local size = 1
				for index = 2, #RED_SILK.OPEN do
					local from, to = RED_SILK.OPEN[index - 1], RED_SILK.OPEN[index]
					if u > to.X then continue end
					size = from.Y + (to.Y - from.Y) * (u - from.X) / (to.X - from.X)
					break
				end
				sizeWeb(web, size)
			end
			local shakenAt, lies = patch.ShakenAt, patch.Lies
			if shakenAt and lies then
				local share = (clock - shakenAt) / Tune.SHIVER_SECONDS
				local turn = Tune.SHIVER * math.max(1 - share, 0) ^ 1.5
				local phase = (clock - shakenAt) * Tune.SHIVER_HZ * 2 * math.pi
				-- Up off the floor as far as it tilts, or half of it is under the floor.
				web.Part.CFrame = lies
					* CFrame.new(0, turn * web.Side / 2, 0)
					* CFrame.Angles(turn * math.sin(phase), 0, turn * math.cos(phase * 0.8))
				if share >= 1 then patch.ShakenAt = nil end
			end
			local left = patch.Seconds - patch.Age
			if left < RED_SILK.FADE then showWeb(web, math.max(left / RED_SILK.FADE, 0)) end
		end
		if patch.Age >= patch.Seconds then
			if web then freeWeb(web) end
			patches[i] = patches[#patches]
			patches[#patches] = nil
			continue
		end
		if not templates or not near(patch.Center, Tune.RANGE) then continue end

		if not patch.IsEnding and patch.Age >= patch.Seconds - Tune.PATCH_END then
			patch.IsEnding = true
			local worn = look
			if patch.IsDrawn then look = nil end
			emit(place("Web", patch.Center + patch.Normal * 0.3, patch.Normal), "Shreds", Tune.PATCH_END_SHREDS)
			look = worn
			continue
		end
		local owed = patch.GlistenOwed + Tune.PATCH_GLISTEN_RATE * dt
		local count = math.floor(owed)
		patch.GlistenOwed = owed - count
		for _ = 1, count do
			local turn = random:NextNumber(0, math.pi * 2)
			local out = patch.Radius * math.sqrt(random:NextNumber())
			local at = patch.Center + Vector3.new(math.cos(turn) * out, 0.2, math.sin(turn) * out)
			local worn = look
			if patch.IsDrawn then look = nil end
			emit(place("Web", at, patch.Normal), "Glisten", 1)
			look = worn
		end
	end
end

local function stepWornFeeds(dt: number)
	local was = kit.Paint
	for i = #wornFeeds, 1, -1 do
		local feed = wornFeeds[i]
		kit.Paint = feed.Paint
		feed.Age += dt
		local share = feed.Age / feed.Seconds
		local at = feed.Along(math.min(share, 1))
		if not at or share >= 1 then
			if at and near(at, Tune.RANGE) then emit(placeSized("Feed", WORN.FEED_SIZE, at), "Bloom", 1) end
			wornFeeds[i] = wornFeeds[#wornFeeds]
			wornFeeds[#wornFeeds] = nil
			continue
		end
		if not near(at, Tune.RANGE) then continue end
		local found = placeSized("Feed", WORN.FEED_SIZE, at)
		emit(found, "Bead", 1)
		emit(found, "Trail", WORN.FEED_TRAIL)
	end
	kit.Paint = was
end

-- Its line in the fine thread, from `body` (where it leaves its spinnerets) up to `sky`: bowed `bow` studs aside at
-- its middle (it rings), `thick` across.
local function layLine(movers: { motorParts.TMover }, sky: Vector3, body: Vector3, bow: number, thick: number)
	local side = (sky - body):Cross(Vector3.zAxis)
	side = if side.Magnitude > 1e-3 then side.Unit * bow else Vector3.zero
	local lengths = Tune.THREAD_LENGTHS
	local last = body
	for n = 1, lengths do
		local along = (n / lengths) ^ 2
		local point = body:Lerp(sky, along) + side * math.sin(math.pi * along)
		local mover = movers[n]
		if mover then layThread(mover, last, point, thick) end
		last = point
	end
end

local function stepThreads(dt: number)
	for i = #threads, 1, -1 do
		local thread = threads[i]
		local movers, beam = thread.Movers, thread.Beam
		local faded = thread.Faded
		local sky, body = nil, nil
		if faded then
			faded += dt / Tune.LET_GO
			thread.Faded = faded
			local lastSky, lastBody = thread.LastSky, thread.LastBody
			if faded < 1 then
				if movers and lastSky and lastBody then
					layLine(movers, lastSky, lastBody, 0, Tune.THREAD_THICK * (1 - faded))
				end
				if beam then beam.Transparency = NumberSequence.new(faded) end
				continue
			end
		else
			sky, body = thread.Ends()
		end
		if not sky or not body then
			local lastSky, lastBody = thread.LastSky, thread.LastBody
			if not faded and lastSky and lastBody then dropThread(lastSky, lastBody) end
			if movers then
				for _, mover in movers do
					freeThread(mover)
				end
			end
			if thread.Sky then thread.Sky:Destroy() end
			if thread.Body then thread.Body:Destroy() end
			threads[i] = threads[#threads]
			threads[#threads] = nil
			continue
		end

		thread.LastSky, thread.LastBody = sky, body
		-- Taking its weight, the whole line swings out and back and swells.
		local bow, ringing = 0, 0
		local tautAt = thread.TautAt
		if tautAt then
			local left = 1 - (clock - tautAt) / Tune.TAUT_SECONDS
			ringing = math.max(left, 0) ^ 2
			bow = math.sin((clock - tautAt) * Tune.TAUT_HZ * 2 * math.pi) * ringing * thread.Bow
			if left <= 0 then
				thread.TautAt = nil
				if beam then beam.Segments = 1 end
			end
		end
		if movers then
			layLine(movers, sky, body, bow, Tune.THREAD_THICK * (1 + Tune.THREAD_SWELL * ringing))
		elseif beam and thread.Sky and thread.Body then
			thread.Sky.WorldPosition = sky
			thread.Body.WorldPosition = body
			-- Both ends bowed the same way.
			beam.CurveSize0 = bow
			beam.CurveSize1 = -bow
		end

		local owed = thread.BeadOwed + Tune.THREAD_BEAD_RATE * dt
		local count = math.floor(owed)
		thread.BeadOwed = owed - count
		local way = sky - body
		local reach = math.min(way.Magnitude, Tune.THREAD_BEAD_REACH)
		if count == 0 or reach < 1 or not near(body, Tune.RANGE) then continue end
		for _ = 1, count do
			emit(place("Line", body + way.Unit * random:NextNumber(0, reach)), "Bead", 1)
		end
	end
end
local function stepDazes(dt: number)
	for i = #dazes, 1, -1 do
		local daze = dazes[i]
		daze.Age += dt
		local age = daze.Age
		local head = daze.Head()
		if age >= daze.Seconds or not head then
			for _, mover in daze.Movers do
				motorParts.Release(moteParts, mover)
			end
			dazes[i] = dazes[#dazes]
			dazes[#dazes] = nil
			continue
		end

		-- Out from the head and back into it: nothing is faded, so nothing is written but where they are.
		local shown = math.min(age / Tune.DAZE_IN, 1) * math.clamp((daze.Seconds - age) / Tune.DAZE_OUT, 0, 1)
		local eased = 1 - (1 - shown) * (1 - shown)
		local isTrailing = age >= daze.TrailAt and shown >= 1
		if isTrailing then daze.TrailAt = age + Tune.DAZE_TRAIL end
		local count = #daze.Movers
		for n, mover in daze.Movers do
			local angle = (age * Tune.DAZE_TURNS + n / count) * 2 * math.pi
			local bob = math.sin(age * 6 + n) * 0.3
			local at = head
				+ Vector3.new(
					math.cos(angle) * Tune.DAZE_RADIUS * eased,
					(Tune.DAZE_HEIGHT + bob) * eased,
					math.sin(angle) * Tune.DAZE_RADIUS * eased
				)
			mover.Joint.Transform = CFrame.new(at) * CFrame.Angles(age * 3, angle, 0)
			if isTrailing then emit(place("Daze", at), "Spark", 1) end
		end
	end
end

local function stepRides(dt: number)
	local was = kit.Paint
	for i = #rides, 1, -1 do
		local entry = rides[i]
		local at, to = entry.Where()
		if not at or clock >= entry.EndsAt then
			rides[i] = rides[#rides]
			rides[#rides] = nil
			continue
		end

		kit.Paint = entry.Paint
		-- One place a frame, or with a second point one place a particle: a copy each.
		local name = entry.Name
		local found = if entry.IsAimed then place(name, at, to) elseif to then nil else place(name, at)
		if found and entry.Body then tintBody(found, entry.Body) end
		for layer, rate in entry.Rates do
			local total = (entry.Owed[layer] or 0) + rate * dt
			local count = math.floor(total)
			entry.Owed[layer] = total - count
			if found then
				emit(found, layer, count)
				continue
			end
			for _ = 1, count do
				emit(place(name, at:Lerp(to :: Vector3, random:NextNumber())), layer, 1)
			end
		end
	end
	kit.Paint = was
end

-- How far along `way` from `at` the floor is (level with the floor under `at`), within the storm's reach.
local function stormReach(at: Vector3, way: Vector3, floorY: number): number
	local fall = math.max(-way.Y, Tune.STORM_FLAT)
	return math.clamp((at.Y - floorY) / fall, Tune.STORM_NEAR, Tune.STORM_REACH)
end

-- Where the storm's rope is `age` seconds out of its spinnerets, and the way it was going.
local function ropeAt(storm: TStorm, age: number): (Vector3, Vector3)
	local thrown = storm.Thrown
	local before = clock - age
	local last = thrown[#thrown]
	for index = #thrown, 1, -1 do
		local moment = thrown[index]
		if moment.At > before then
			last = moment
			continue
		end
		-- Between the two moments round it, so the bend is smooth at any frame rate.
		local span = last.At - moment.At
		local share = if span > 0 then math.clamp((before - moment.At) / span, 0, 1) else 0
		local way = moment.Way:Lerp(last.Way, share)
		return moment.From:Lerp(last.From, share) + way * (Tune.STORM_SPEED * age), way
	end

	return last.From + last.Way * (Tune.STORM_SPEED * age), last.Way
end

-- The rope laid from its spinnerets to the floor `flight` seconds down it.
local function layRope(
	storm: TStorm,
	rope: { motorParts.TMover },
	at: Vector3,
	way: Vector3,
	flight: number,
	wet: number
)
	local thrown = storm.Thrown
	thrown[#thrown + 1] = { At = clock, From = at, Way = way }
	while thrown[2] and thrown[2].At < clock - flight do
		table.remove(thrown, 1)
	end

	local lengths = RED_SILK.ROPE_LENGTHS
	for n = 1, RED_SILK.ROPES do
		local last = at
		for i = 1, lengths do
			local share = i / lengths
			local middle, going = ropeAt(storm, flight * share)
			local side = going:Cross(UP)
			side = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis
			local turn = (n / RED_SILK.ROPES + share * RED_SILK.ROPE_TURNS) * 2 * math.pi - clock * RED_SILK.ROPE_SPIN
			local out = atStrength(RED_SILK.ROPE_OUT, share)
			local point = middle + (side * math.cos(turn) + side:Cross(going) * math.sin(turn)) * out
			local mover = rope[(n - 1) * lengths + i]
			if mover then layThread(mover, last, point, RED_SILK.ROPE_THICK * wet) end
			last = point
		end
	end
end

local function stepStorms(dt: number)
	for i = #storms, 1, -1 do
		local storm = storms[i]
		local at, way = storm.Aim()
		local lands = storm.Lands
		local isSpraying = at ~= nil and way ~= nil and clock < storm.EndsAt
		local rope = storm.Rope
		if rope and not isSpraying then
			spiderFx.FreeThreads(rope)
			storm.Rope = nil
		end
		if at and way and isSpraying and near(at, Tune.RANGE) then
			local floorY = thrownPieces.FloorUnder(at)
			local found = place("Storm", at, way)
			-- What leaves this frame dies as it reaches the floor: a copy is this frame's alone, so its life is too.
			local flight = stormReach(at, way, floorY) / Tune.STORM_SPEED
			local life = NumberRange.new(flight * Tune.STORM_SHORT, flight)
			found.Emitters.Jet.Lifetime = life
			found.Emitters.Pixels.Lifetime = life
			local wet = if storm.DryFor then math.clamp((storm.EndsAt - clock) / storm.DryFor, 0, 1) else 1
			if rope then layRope(storm, rope, at, way, flight, wet) end
			for layer, rate in STORM_RATES do
				local share = if rope and layer == "Jet" then RED_SILK.JET else 1
				local total = (storm.Owed[layer] or 0) + rate * share * wet * dt
				local count = math.floor(total)
				storm.Owed[layer] = total - count
				emit(found, layer, count)
			end

			-- Moments of it, each a little off the aim, on their way to the floor.
			local owed = storm.LandOwed + Tune.STORM_LANDS * wet * dt
			local count = math.floor(owed)
			storm.LandOwed = owed - count
			local side = way:Cross(UP)
			for _ = 1, count do
				local off = (
					way
					+ side * random:NextNumber(-Tune.STORM_SCATTER, Tune.STORM_SCATTER)
					+ UP * random:NextNumber(-Tune.STORM_SCATTER, Tune.STORM_SCATTER)
				).Unit
				local reach = stormReach(at, off, floorY)
				local floor, normal, color = floorUnder(at + off * reach)
				if not floor then continue end
				lands[#lands + 1] =
					{ At = clock + reach / Tune.STORM_SPEED, Floor = floor, Normal = normal, Color = color }
			end
		end

		for j = #lands, 1, -1 do
			local land = lands[j]
			if clock < land.At then continue end
			lands[j] = lands[#lands]
			lands[#lands] = nil
			local found = place("StormHit", land.Floor + land.Normal * Tune.LIFT, land.Normal)
			tint(found, land.Color)
			emit(found, "Ring", 1)
			emit(found, "Strand", 1)
			emit(found, "Strings", roll(Tune.STORM_HIT_STRINGS))
			emit(found, "Pixels", roll(Tune.STORM_HIT_PIXELS))
			emit(found, "Puff", 1)
			emit(found, "Dust", 1)
			emit(found, "FloorPixels", 1)
			if random:NextNumber() < Tune.STORM_BRICK_CHANCE then
				throw(bricks, land.Color, land.Floor, land.Floor.Y, 1, Tune.BRICK_OUT, Tune.BRICK_LIFT, 0.5)
			end
		end

		-- Over, and its last moment landed.
		if isSpraying or #lands > 0 then continue end
		storms[i] = storms[#storms]
		storms[#storms] = nil
	end
end

local function stepSips(dt: number)
	local was = kit.Paint
	for i = #sips, 1, -1 do
		local sip = sips[i]
		kit.Paint = sip.Paint
		sip.Age += dt
		local isTaken = sip.Age >= sip.Seconds
		local at = sip.Along(math.min(sip.Age / sip.Seconds, 1))
		if isTaken or not at then
			sips[i] = sips[#sips]
			sips[#sips] = nil
		end
		if not at or not near(at, Tune.RANGE) then continue end
		if isTaken then
			local found = placeSized("Feed", sip.Size, at)
			emit(found, "Bloom", 1)
			emit(found, if sip.IsLast then "Trail" else "Burst", roll(Tune.SIP_BURST))
			flashLight(at, 0.5, 32, 0.3)
			continue
		end

		-- By its share here: fxBudget draws a burst of one or two whole on every tier.
		local owed = sip.Owed + Tune.SIP_TRAIL_RATE * fxBudget.Share() * dt
		local count = math.floor(owed)
		sip.Owed = owed - count
		if count > 0 then emit(placeSized("Feed", sip.Size, at), "Trail", count) end
	end
	kit.Paint = was
end

-- Where a blade tip `off` the ball's middle lays its thread: drawn in toward the ball, never inside it.
local function wrapPoint(off: Vector3, radius: number): Vector3
	local far = off.Magnitude
	if far < 1e-3 then return off end
	return off * (math.max(radius * 1.04, far * Tune.WRAP_IN) / far)
end

-- A loop of thread left round the ball of `wind`, between two points off its middle.
local function layWrap(wind: TWind, from: Vector3, to: Vector3)
	local strand = strandTemplate
	local mover = if strand then motorParts.Take(silkThreads, strand) else nil
	if not mover then return end
	wraps[#wraps + 1] =
		{ Mover = mover, Wind = wind, Offset = threadFrame(from, to), Length = (to - from).Magnitude, Age = 0 }
end

local function stepWinds(dt: number)
	for i = #winds, 1, -1 do
		local wind = winds[i]
		wind.Age += dt
		local age = wind.Age
		local left, right = wind.Tips()
		local letGoAge = wind.LetGoAge
		local faded = if letGoAge then (age - letGoAge) / Tune.LET_GO else 0
		if not left or not right or faded >= 1 then
			if wind.Ball then motorParts.Release(silkBalls, wind.Ball) end
			for _, mover in wind.Feeds do
				freeThread(mover)
			end
			for _, mover in wind.Rings do
				freeThread(mover)
			end
			wind.Center = nil
			winds[i] = winds[#winds]
			winds[#winds] = nil
			continue
		end

		local wound = math.min(age / wind.Seconds, 1)
		local radius = (wind.From + (wind.To - wind.From) * (wound * 0.65 + smooth(wound) * 0.35))
			* math.min(age / Tune.WIND_APPEAR, 1)
			* (1 - faded)
		-- On its spinnerets the ball hangs out of the tail's tip, at rest: `right` is the way out, not a second tip.
		local isSpun = wind.IsSpun
		local center = if isSpun then left + right * (radius * Tune.SPUN_OUT) else left:Lerp(right, 0.5)
		local across = if isSpun then right * (2 * (radius + Tune.WIND_REST)) else left - right
		wind.Center, wind.Radius = center, radius

		-- A ring of thread is wound onto it as each share of the winding passes.
		local rings, ages, strand = wind.Rings, wind.RingAges, strandTemplate
		if strand and not letGoAge and #ages < Tune.WIND_RINGS and wound >= (#ages + 0.5) / Tune.WIND_RINGS then
			takeThreads(rings, Tune.RING_LENGTHS, strand)
			ages[#ages + 1] = age
			if near(center, Tune.RANGE) then emit(place("Wind", center), "Bead", 1) end
		end
		-- It swells for a blink as its newest ring closes on it.
		local newest = ages[#ages]
		local pulse = if newest then Tune.RING_PULSE * math.max(1 - (age - newest - Tune.RING_WIND) / 0.12, 0) else 0
		if newest and age - newest < Tune.RING_WIND then pulse = 0 end

		-- Squashed between the blades when they close on it, pulled long between them when they draw off.
		local clear = across.Magnitude / 2 - radius
		local give = math.clamp((clear - Tune.WIND_REST) * Tune.WIND_GIVE, -Tune.WIND_GIVE_MOST, Tune.WIND_GIVE_MOST)
		local flat, long = (1 + pulse) / math.sqrt(1 + give), (1 + pulse) * (1 + give)
		local ball = wind.Ball
		local frame = if across.Magnitude > 1e-3 then CFrame.lookAt(center, center + across) else CFrame.new(center)
		if ball then
			ball.Joint.Transform = frame
			local mesh = ball.Mesh
			local wide = radius * 2 * Tune.WIND_CORE
			if mesh then mesh.Scale = Vector3.new(wide * flat, wide * flat, wide * long) end
		end

		-- The ball turns over with the blades (its frame follows them), so its rings are seen going round. Each runs
		-- round it as it is wound on, closing from loose.
		for n, wentOn in ages do
			local on = (age - wentOn) / Tune.RING_WIND
			local out = radius * (1.03 + (Tune.RING_LOOSE - 1) * (1 - backOut(on)))
			local thick = Tune.RING_THICK * (1 - faded)
			layRing(rings, (n - 1) * Tune.RING_LENGTHS, frame, RING_TILTS[n], out, flat, long, math.min(on, 1), thick)
		end
		-- The thread each blade holds to it, from the tip to the ball's skin.
		local feedLeft, feedRight = wind.Feeds[1], wind.Feeds[2]
		local thick = Tune.WIND_FEED * (1 - faded)
		if feedLeft then layThread(feedLeft, left, center + (left - center).Unit * radius, thick) end
		if feedRight and not isSpun then layThread(feedRight, right, center + (right - center).Unit * radius, thick) end
		if letGoAge or wound >= 1 or not near(center, Tune.RANGE) then continue end

		if clear > Tune.WIND_REST then
			wind.IsSqueezed = false
		elseif clear < Tune.WIND_SQUIRT_AT and not wind.IsSqueezed then
			wind.IsSqueezed = true
			local side = across:Cross(UP)
			for _, sign in SIDES do
				emit(place("Wind", center, side * sign), "Squirt", roll(Tune.WIND_SQUIRT))
			end
		end

		-- A loop of thread where each tip has been since it last laid one, kept on the ball as the body sways.
		local lastLeft, lastRight = wind.LastLeft, wind.LastRight
		local offLeft = wrapPoint(left - center, radius)
		local offRight = if isSpun then -offLeft else wrapPoint(right - center, radius)
		-- On its spinnerets one thread feeds it and nothing goes round it: its rings are all that is wound on.
		if not isSpun then
			if not lastLeft or not lastRight then
				wind.LastLeft, wind.LastRight = offLeft, offRight
			else
				if (offLeft - lastLeft).Magnitude >= Tune.WRAP_MIN then
					wind.LastLeft = offLeft
					layWrap(wind, lastLeft, offLeft)
				end
				if (offRight - lastRight).Magnitude >= Tune.WRAP_MIN then
					wind.LastRight = offRight
					layWrap(wind, lastRight, offRight)
				end
			end
		end

		local flecks = wind.FleckOwed + Tune.WIND_FLECK_RATE * dt
		local wisps = wind.WispOwed + Tune.WIND_WISP_RATE * dt
		wind.FleckOwed, wind.WispOwed = flecks % 1, wisps % 1
		if flecks < 1 and wisps < 1 then continue end
		local found = place("Wind", center + offLeft:Lerp(offRight, random:NextNumber()))
		emit(found, "Fleck", math.floor(flecks))
		emit(found, "Wisp", math.floor(wisps))
	end
end
local function stepWraps(dt: number)
	for i = #wraps, 1, -1 do
		local wrap = wraps[i]
		wrap.Age += dt
		local center = wrap.Wind.Center
		local left = 1 - wrap.Age / Tune.WRAP_SECONDS
		if left <= 0 or not center then
			freeThread(wrap.Mover)
			wraps[i] = wraps[#wraps]
			wraps[#wraps] = nil
			continue
		end
		local mover = wrap.Mover
		mover.Joint.Transform = wrap.Offset + center
		local mesh = mover.Mesh
		local thick = Tune.WRAP_THICK * left
		if mesh then mesh.Scale = Vector3.new(thick, thick, wrap.Length + thick) end
	end
end

local function freeNet(net: TNet)
	if net.Hub then motorParts.Release(silkBalls, net.Hub) end
	for _, mover in net.Weights do
		motorParts.Release(silkBalls, mover)
	end
	for _, mover in net.Threads do
		freeThread(mover)
	end
end

-- Its threads burst where the net came down: a wisp off every weight, and silk pieces thrown.
local function burstNet(net: TNet)
	if not near(net.To, Tune.RANGE) then return end
	local knots = net.Knots
	for n = #knots - Tune.NET_SPOKES + 1, #knots do
		emit(place("Line", knots[n] + UP * 0.4), "Shreds", 1)
	end
	throwSilk(net.To + UP, net.To.Y, roll(Tune.NET_PIECES), Tune.BRICK_OUT, Tune.BRICK_LIFT, net.Radius * 0.6)
end

-- The thread between knots `a` and `b` pulled back to `length` if it is stretched past it (a string: it pushes
-- nothing apart). `isHeld`: `b` is a weight, which is steered, so only `a` gives.
local function tighten(knots: { Vector3 }, a: number, b: number, length: number, isHeld: boolean)
	local from, to = knots[a], knots[b]
	local gap = to - from
	local far = gap.Magnitude
	if far <= length then return end
	local back = gap * ((far - length) / far)
	if isHeld then
		knots[a] = from + back
	else
		knots[a] = from + back * 0.5
		knots[b] = to - back * 0.5
	end
end

-- A step of `net`, `h` seconds long, ending `age` into its flight: its weights put where they are steered, every
-- other knot let fly and fall, then every thread pulled back to its length.
local function simulateNet(net: TNet, age: number, h: number)
	local spokes, rings = Tune.NET_SPOKES, Tune.NET_RINGS
	local knots, before = net.Knots, net.Before
	local free = 1 + spokes * (rings - 1)
	local t = math.min(age / net.Flight, 1)

	-- The weights: a ring thrown open round the middle of its flight, facing along it and then down at the floor.
	local at, way = netCenter(net, t)
	local down = smooth((t - Tune.NET_TURN[1]) / (Tune.NET_TURN[2] - Tune.NET_TURN[1]))
	local normal = (way * (1 - down) - UP * down).Unit
	local right = net.Right
	local over = normal:Cross(right)
	local reach = net.Radius * backOut(t / Tune.NET_OPEN)
	local flown = math.min(age, net.Flight)
	local turn = net.Turn + flown * Tune.NET_SPIN * 2 * math.pi
	-- Landed on somebody, its weights are dragged in round them.
	local gather = net.Gather
	local drawn = if gather then smooth((age - net.Flight) / (Tune.NET_SETTLE * 0.6)) * (1 - Tune.NET_GATHER) else 0
	for n = 1, spokes do
		local angle = turn + n / spokes * 2 * math.pi
		local uneven = 1 + Tune.NET_UNEVEN * math.sin(net.Turn * 7 + n * 2.4 + flown * 6) * (1 - t)
		local weight = at + (right * math.cos(angle) + over * math.sin(angle)) * (reach * uneven)
		if gather and drawn > 0 then weight = weight:Lerp(Vector3.new(gather.X, weight.Y, gather.Z), drawn) end
		knots[free + n] = weight
	end

	local keep = math.exp(-Tune.NET_DRAG * h) * h / net.LastStep
	net.LastStep = h
	local fall = UP * (-Tune.NET_GRAVITY * h * h)
	local floorY = net.To.Y + Tune.NET_LIFT
	for n = 1, free do
		local now = knots[n]
		local moved = now + (now - before[n]) * keep + fall
		if moved.Y < floorY then moved = Vector3.new(moved.X, floorY, moved.Z) end
		before[n] = now
		knots[n] = moved
	end

	local spoke = net.Radius / rings * Tune.NET_SLACK
	local chord = 2 * net.Radius / rings * math.sin(math.pi / spokes) * Tune.NET_SLACK
	for _ = 1, Tune.NET_TIGHTEN do
		for n = 1, spokes do
			tighten(knots, 1, 1 + n, spoke, false)
			for ring = 1, rings - 1 do
				local knot = 1 + (ring - 1) * spokes + n
				tighten(knots, knot, knot + spokes, spoke, ring == rings - 1)
				tighten(knots, knot, 1 + (ring - 1) * spokes + n % spokes + 1, chord * ring, false)
			end
		end
	end
end

local function stepNets(dt: number)
	local spokes, rings = Tune.NET_SPOKES, Tune.NET_RINGS
	for i = #nets, 1, -1 do
		local net = nets[i]
		net.Age += dt
		local age = net.Age
		local t = math.min(age / net.Flight, 1)
		local letGoAge = net.LetGoAge
		local faded = if letGoAge then (age - letGoAge) / Tune.LET_GO else 0
		local settled = if t >= 1 then (age - net.Flight) / Tune.NET_SETTLE else 0
		if t >= 1 and not letGoAge and not net.HasLanded then
			net.HasLanded = true
			net.OnLand(net.To)
			if net.Hub then burstNet(net) end
		end
		if faded >= 1 or settled >= 1 then
			freeNet(net)
			nets[i] = nets[#nets]
			nets[#nets] = nil
			continue
		end

		local hub = net.Hub
		if not hub then continue end
		-- A frame is as many steps as fit it, and one at least: rounded down to none, a frame over 120 fps never moved
		-- it, and it hung where it was thrown until it landed. A hitch is not caught up: the net would jump.
		local steps = if dt > 0 then math.clamp(math.round(dt / Tune.NET_STEP), 1, 4) else 0
		for step = 1, steps do
			local h = dt / steps
			simulateNet(net, age - dt + h * step, h)
		end

		local knots = net.Knots
		local thin = (1 - math.min(faded, 1)) * (1 - smooth(settled * 2 - 1))
		local strands = net.Threads
		local spokeThick, ringThick = Tune.NET_SPOKE_THICK * thin, Tune.NET_RING_THICK * thin
		for n = 1, spokes do
			for ring = 1, rings do
				local knot = 1 + (ring - 1) * spokes + n
				local inner = if ring == 1 then 1 else knot - spokes
				local strand = strands[(n - 1) * rings + ring]
				if strand then
					layThread(strand, knots[inner], knots[knot], spokeThick * tiedWidth((ring - 0.5) / rings))
				end
				local chord = strands[spokes * rings + (ring - 1) * spokes + n]
				local beside = 1 + (ring - 1) * spokes + n % spokes + 1
				if chord then layThread(chord, knots[knot], knots[beside], ringThick) end
			end
		end
		-- The ball is paid out into the net as its weights fly apart; they are what is left of it.
		local at = knots[1]
		local paid = smooth(t / Tune.NET_OPEN)
		local width = (net.HubFrom + (Tune.NET_HUB - net.HubFrom) * paid) * thin
		hub.Joint.Transform = CFrame.new(at)
		local mesh = hub.Mesh
		if mesh then mesh.Scale = Vector3.new(width, width, width) end
		local heavy = Tune.NET_WEIGHT * thin
		for n, mover in net.Weights do
			mover.Joint.Transform = CFrame.new(knots[#knots - spokes + n])
			local ball = mover.Mesh
			if ball then ball.Scale = Vector3.new(heavy, heavy, heavy) end
		end
		if letGoAge or t >= 1 or (at - net.TrailAt).Magnitude < Tune.GLOB_TRAIL or not near(at, Tune.RANGE) then
			continue
		end

		net.TrailAt = at
		local found = place("GlobTrail", at)
		emit(found, "Trail", 1)
		if random:NextNumber() < Tune.GLOB_SHRED_CHANCE then emit(found, "Shreds", 1) end
	end
end

-- A held body's thread, `frame` its root's now (wound on its limbs as posed where the bind has them): each strung
-- thread from its spot on the body through a knot to its pin (splitting in three for the last of its way), then its
-- lace.
local function layHold(
	bind: TBind,
	frame: CFrame,
	age: number,
	flung: number,
	tugged: number,
	ringing: number,
	isTug: boolean,
	isSeen: boolean
)
	local strands, pins, sways = bind.Threads, bind.Pins, bind.Sways
	local breaksAt = bind.Seconds - Tune.BIND_BREAK
	local slack = SILK.SAG * math.min(tugged / 0.3, 1)
	fitBody(frame, bind.Limbs)
	for n, over in SILK.OVER do
		local spot = bodyHull(over[1], over[2], 1)
		local pin, side = pins[n], sways[n]
		local shot = math.clamp((age - (n - 1) * SILK.STAGGER) / SILK.SHOOT, 0, 1)
		local reach = 1 - (1 - shot) * (1 - shot)
		local snapped = math.clamp((age - breaksAt - (n - 1) * SILK.SNAP_STAGGER) / Tune.BIND_RECOIL, 0, 1)
		local thick = SILK.THICK * (1 - math.max(snapped, flung))
		if shot >= 1 and bind.Pinned < n then
			bind.Pinned = n
			if isSeen then emit(place("Anchor", pin, UP), "Puff", 3) end
		end
		if snapped > 0 and bind.Snapped < n then
			bind.Snapped = n
			if isSeen then emit(place("Anchor", spot, UP), "Puff", 3) end
		end
		local tip = spot:Lerp(pin, reach)
		local knot = spot:Lerp(tip, 0.5)
			- UP * (slack * shot)
			+ side * (SILK.RING * ringing * math.sin(38 * tugged + n))
		-- A tug shakes a bead of light off its knot.
		if isTug and isSeen and shot >= 1 then emit(place("Line", knot), "Bead", 2) end

		-- Snapped off the body, it whips back to its pin.
		local from, middle = spot:Lerp(pin, snapped), knot:Lerp(pin, snapped)
		local split = middle:Lerp(tip, SILK.FOOT)
		local first = (n - 1) * 5
		local near_, far = strands[first + 1], strands[first + 2]
		if near_ then layThread(near_, from, middle, thick) end
		if far then layThread(far, middle, split, thick) end
		layToes(strands, first + 2, split, tip, side * (SILK.FAN * reach * (1 - snapped)), thick)
	end

	-- The lace: closed on from loose, shaken by a tug, flung off at the end.
	local wound = math.min(age / Tune.BIND_WIND, 1)
	local wide = (Tune.BIND_LOOSE + (1 - Tune.BIND_LOOSE) * backOut(wound))
		* (1 + Tune.BIND_JIGGLE * ringing * math.sin(38 * tugged))
		* (1 + (Tune.BIND_BURST_WIDE - 1) * flung)
	local low, high = SILK.LACE_Y[1], SILK.LACE_Y[2]
	local lengths = SILK.LACE_LENGTHS
	local base = #SILK.OVER * 5
	local thick = SILK.THICK * (1 - flung)
	local world = CFrame.identity
	windRound(strands, base, lengths, world, bodyHull, low, high, 0.4, SILK.LACE_TURNS, wound, wide, thick)
	windRound(strands, base + lengths, lengths, world, bodyHull, low, high, 2.8, -SILK.LACE_TURNS, wound, wide, thick)
end

local function stepBinds(dt: number)
	for i = #binds, 1, -1 do
		local bind = binds[i]
		bind.Age += dt
		local age = bind.Age
		local frame = bind.Body()
		local burst = (age - bind.Seconds) / Tune.BIND_BURST
		if not frame or burst >= 1 then
			for _, mover in bind.Threads do
				freeThread(mover)
			end
			binds[i] = binds[#binds]
			binds[#binds] = nil
			continue
		end
		local isSeen = near(frame.Position, Tune.RANGE)
		local middle = frame.Position + UP * Tune.BIND_MIDDLE
		if burst >= 0 and not bind.HasBurst then
			bind.HasBurst = true
			if isSeen then
				-- Torn free: the lace bursts off it.
				local found = place("Bind", middle, UP)
				emit(found, "Core", 1)
				emit(found, "Pixels", roll(Tune.FREE_PIXELS))
				emit(found, "Shreds", roll(Tune.FREE_SHREDS))
				emit(found, "Puff", roll(Tune.FREE_PUFF))
				local floorY = thrownPieces.FloorUnder(middle)
				throwSilk(middle, floorY, roll(Tune.FREE_PIECES), Tune.BRICK_OUT, Tune.BRICK_LIFT, 1)
			end
		end

		local isTug = age >= bind.TugAt and age < bind.Seconds - Tune.BIND_BREAK
		if isTug then
			bind.TugAt = age + Tune.BIND_TUG
			if isSeen then emit(place("Bind", middle, UP), "Wisp", 4) end
		end
		local tugged = age - (bind.TugAt - Tune.BIND_TUG)
		local ringing = math.exp(-9 * tugged)

		layHold(bind, frame, age, math.max(burst, 0), tugged, ringing, isTug, isSeen)

		local owed = bind.WispOwed + Tune.BIND_WISP_RATE * dt
		local count = math.floor(owed)
		bind.WispOwed = owed - count
		if count > 0 and isSeen and burst < 0 then emit(place("Bind", middle, UP), "Wisp", count) end
	end
end

local function stepLaces(dt: number)
	local lengths = Tune.LACE_LENGTHS
	local low, high = Tune.LACE_Y[1], Tune.LACE_Y[2]
	for i = #laces, 1, -1 do
		local lace = laces[i]
		lace.Age += dt
		local age = lace.Age
		local frame = lace.Body()
		local goneAge = lace.GoneAge
		local flung = if goneAge then (age - goneAge) / Tune.BIND_BURST else 0
		if not frame or flung >= 1 then
			for _, mover in lace.Threads do
				freeThread(mover)
			end
			laces[i] = laces[#laces]
			laces[#laces] = nil
			continue
		end

		local wound = math.min(age / Tune.BIND_WIND, 1)
		local wide = (Tune.BIND_LOOSE + (1 - Tune.BIND_LOOSE) * backOut(wound))
			* (1 + (Tune.BIND_BURST_WIDE - 1) * flung)
		local thick = SILK.THICK * (1 - flung)
		local strands = lace.Threads
		windRound(strands, 0, lengths, frame, hull, low, high, 0.4, Tune.LACE_TURNS, wound, wide, thick)
		windRound(strands, lengths, lengths, frame, hull, low, high, 2.8, -Tune.LACE_TURNS, wound, wide, thick)
		if goneAge or not near(frame.Position, Tune.RANGE) then continue end

		local owed = lace.WispOwed + Tune.LACE_WISP_RATE * dt
		local count = math.floor(owed)
		lace.WispOwed = owed - count
		if count > 0 then
			emit(place("Bind", frame:PointToWorldSpace(Vector3.new(0, Tune.BIND_MIDDLE, 0)), UP), "Wisp", count)
		end
	end
end

-- How far down its body a cocoon's thread starts.
cocoonSilk.LOW = (Tune.COCOON.SHELL[1].Y - Tune.COCOON.SHELL[1].Tall) * 0.96

-- How far out its silk stands at `y` up its body's root, at `angle` round it (windRound's outline).
function cocoonSilk.Hull(y: number, angle: number, wide: number): Vector3
	local across, deep = 0.3, 0.3
	for _, ball in Tune.COCOON.SHELL do
		local up = (y - ball.Y) / ball.Tall
		if math.abs(up) >= 1 then continue end
		local share = math.sqrt(1 - up * up)
		across = math.max(across, ball.Wide * share)
		deep = math.max(deep, ball.Deep * share)
	end
	return Vector3.new(math.cos(angle) * across * wide, y, math.sin(angle) * deep * wide)
end

-- Both threads of a cocoon wound on in its frame `at`, `count` lengths each, from its two ends: `wound` of the way on.
function cocoonSilk.Wind(
	cocoon: TCocoon,
	count: number,
	at: CFrame,
	turns: number,
	wound: number,
	wide: number,
	thick: number
)
	local strands = cocoon.Threads
	local low, high = cocoonSilk.LOW, Tune.COCOON.HIGH
	windRound(strands, 0, count, at, cocoonSilk.Hull, low, high, 0.4, turns, wound, wide, thick)
	windRound(strands, count, count, at, cocoonSilk.Hull, high, low, 2.8, turns, wound, wide, thick)
end

-- Both threads kept as they lie now, wound `wide`, for Carry: `count` lengths each.
function cocoonSilk.Keep(cocoon: TCocoon, count: number, at: CFrame, wide: number)
	cocoon.LaidWide, cocoon.LaidDrawn = wide, 1
	for n = 1, count * 2 do
		local mover = cocoon.Threads[n]
		if not mover then break end
		cocoon.Laid[n] = at:ToObjectSpace(mover.Joint.Transform)
		cocoon.LaidLong[n] = if mover.Mesh then mover.Mesh.Scale.Z else 0
	end
end

-- Both threads as they were kept, drawn in or out to `wide`: a move each, a third of what winding them again costs.
function cocoonSilk.Carry(cocoon: TCocoon, count: number, at: CFrame, wide: number, thick: number)
	local drawn = wide / cocoon.LaidWide
	local isAsLaid = math.abs(drawn - 1) < 1e-3
	-- Its lengths follow in steps: a mesh's Scale is the dearer write, and 3% of one is not seen.
	local isSame = math.abs(drawn - cocoon.LaidDrawn) < 0.03
	if not isSame then cocoon.LaidDrawn = drawn end
	local out = Vector3.new(drawn - 1, 0, drawn - 1)
	-- As layThread draws it: this wide, and past its two ends by as much whatever its length.
	local core = if isCut then thick * CUT.WIDE else thick
	local lap = if isCut then core * CUT.OVERLAP * 2 * (1 - drawn) else 0
	local laid, long, strands = cocoon.Laid, cocoon.LaidLong, cocoon.Threads
	for n = 1, count * 2 do
		local mover, lies = strands[n], laid[n]
		if not mover or not lies then break end
		mover.Joint.Transform = at * (if isAsLaid then lies else lies + lies.Position * out)
		local mesh = mover.Mesh
		if mesh and not isSame then mesh.Scale = Vector3.new(core, core, long[n] * drawn + lap) end
	end
end

-- How big it is of what its body asks for, drawn in by a pull (`squeeze` of the way) and thinner by each gulp, and how
-- far on it is wound.
function cocoonSilk.SizeOf(cocoon: TCocoon): (number, number, number)
	local own = Tune.COCOON
	local pulled = math.clamp(1 - (cocoon.Age - cocoon.PulledAt) / own.PULL_SECONDS, 0, 1)
	local squeeze = math.sin(pulled * math.pi)
	return 1 - own.PULL * squeeze - own.DRAINED * cocoon.Pulls, squeeze, math.min(cocoon.Age / cocoon.Seconds, 1)
end

-- How wide its thread is wound: loose at first, then drawn tight.
function cocoonSilk.WidthOf(size: number, wound: number): number
	local own = Tune.COCOON
	return own.WOUND * size * (own.LOOSE + (1 - own.LOOSE) * smooth(wound))
end

-- Its silk `size` as wide and `long` as tall, `grown` of the way out of the body. What is in it fights to get out: a
-- knee, then a shoulder, each push another way.
function cocoonSilk.PlaceShell(cocoon: TCocoon, at: CFrame, size: number, long: number, grown: number)
	local own = Tune.COCOON
	local kick = cocoon.Age / own.KICK
	local beat = math.floor(kick)
	local turn = beat * 2.4
	local shove = Vector3.new(math.cos(turn), 0, math.sin(turn))
		* (math.sin((kick - beat) * math.pi) * own.BUMP * grown)
	local wide, tall = size * grown / math.sqrt(long), long * math.sqrt(grown)
	local isSame = wide == cocoon.ShellWide and tall == cocoon.ShellTall
	cocoon.ShellWide, cocoon.ShellTall = wide, tall
	for n, mover in cocoon.Balls do
		local ball = own.SHELL[n]
		local isPushed = n % 2 == 0 and beat % 2 == n // 2 % 2
		mover.Joint.Transform = at * CFrame.new((if isPushed then shove else Vector3.zero) + UP * (ball.Y * long))
		local mesh = mover.Mesh
		if mesh and not isSame then
			mesh.Scale = Vector3.new(ball.Wide * wide, ball.Tall * tall, ball.Deep * wide) * 2
		end
	end
end

-- Its thread as it is wound on; wound, it is one shape carried along, drawn in by a pull and thinner by each gulp.
function cocoonSilk.PlaceThread(cocoon: TCocoon, at: CFrame, wound: number, size: number)
	local own = Tune.COCOON
	local wide = cocoonSilk.WidthOf(size, wound)
	if cocoon.LaidWide > 0 then
		cocoonSilk.Carry(cocoon, cocoon.Lengths, at, wide, own.THICK)
		return
	end
	cocoonSilk.Wind(cocoon, cocoon.Lengths, at, own.TURNS * cocoon.Share, wound, wide, own.THICK)
	if wound >= 1 then cocoonSilk.Keep(cocoon, cocoon.Lengths, at, wide) end
end

-- Silk flying off it where its thread goes on.
function cocoonSilk.Shed(cocoon: TCocoon, at: CFrame, wound: number, dt: number)
	local owed = cocoon.FleckOwed + Tune.WIND_FLECK_RATE * 2 * dt
	cocoon.FleckOwed = owed % 1
	if owed < 1 then return end
	local low, high = cocoonSilk.LOW, Tune.COCOON.HIGH
	local up = if random:NextNumber() < 0.5 then wound else 1 - wound
	local found = place("Wind", at:PointToWorldSpace(Vector3.new(0, low + (high - low) * up, 0)))
	emit(found, "Fleck", math.floor(owed))
	if random:NextNumber() < 0.3 then emit(found, "Wisp", 1) end
end

function cocoonSilk.FreeShell(cocoon: TCocoon)
	for _, mover in cocoon.Balls do
		motorParts.Release(silkBalls, mover)
	end
	table.clear(cocoon.Balls)
end

-- Burst, `flung` (0 to 1) of the way gone: its silk back in the pool and its thread flung off it, two frames behind the
-- flash (the burst's own frame is the longest one already).
function cocoonSilk.Fling(cocoon: TCocoon, flung: number)
	local own = Tune.COCOON
	cocoon.GoneFrames += 1
	if cocoon.GoneFrames == 1 then
		cocoonSilk.FreeShell(cocoon)
		for _, mover in cocoon.Threads do
			motorParts.Hide(mover)
		end
	end
	if cocoon.GoneFrames <= 2 then return end

	local size, _, wound = cocoonSilk.SizeOf(cocoon)
	local wide = cocoonSilk.WidthOf(size, wound) * (1 + (Tune.BIND_BURST_WIDE - 1) * flung)
	local thick = own.THICK * (1 - flung)
	local count = math.min(own.FLUNG, cocoon.Lengths)
	if cocoon.GoneFrames > 3 then
		cocoonSilk.Carry(cocoon, count, cocoon.Last, wide, thick)
		return
	end
	cocoonSilk.Wind(cocoon, count, cocoon.Last, 2, 1, wide, thick)
	cocoonSilk.Keep(cocoon, count, cocoon.Last, wide)
end

function cocoonSilk.Step(dt: number)
	local own = Tune.COCOON
	local all = cocoonSilk.All
	for i = #all, 1, -1 do
		local cocoon = all[i]
		local at = if cocoon.GoneAge then nil else cocoon.Body()
		-- Its body gone with nobody having burst it (a scene cut short): it goes where it last was.
		if not at and not cocoon.GoneAge then spiderFx.CocoonBurst(cocoon.Key) end
		cocoon.Age += dt
		local age, goneAge = cocoon.Age, cocoon.GoneAge
		if goneAge or not at then
			local flung = if goneAge then (age - goneAge) / Tune.BIND_BURST else 1
			if flung < 1 then
				cocoonSilk.Fling(cocoon, flung)
				continue
			end
			cocoonSilk.FreeShell(cocoon)
			cocoonSilk.Free(cocoon.Threads)
			all[i] = all[#all]
			all[#all] = nil
			continue
		end

		if dt > 0 then cocoon.Speed = (at.Position - cocoon.Last.Position).Magnitude / dt end
		cocoon.Last = at
		local size, squeeze, wound = cocoonSilk.SizeOf(cocoon)
		local long = 1 + own.PULL_LONG * squeeze + own.STRETCH * math.min(cocoon.Speed / own.STRETCH_AT, 1)
		cocoonSilk.PlaceShell(cocoon, at, size, long, smooth((wound - own.GROW) / (1 - own.GROW)))
		cocoonSilk.PlaceThread(cocoon, at, wound, size)
		if wound < 1 and near(at.Position, Tune.RANGE) then cocoonSilk.Shed(cocoon, at, wound, dt) end
	end
end

local function stepLines(dt: number)
	local nearCount = Tune.LINE_NEAR
	for i = #lines, 1, -1 do
		local line = lines[i]
		local movers, lengths = line.Movers, line.Lengths
		local points = line.Points()
		local count = if points then #points else 0
		if not points or count < 2 then
			-- Let go: its far stretch falls where it last was.
			local from, to = line.From, line.To
			if from and to then dropThread(from, to) end
			if line.IsPlain then
				cocoonSilk.Free(movers)
			else
				for _, mover in movers do
					freeThread(mover)
				end
			end
			lines[i] = lines[#lines]
			lines[#lines] = nil
			continue
		end

		-- Its stretches from its jaws to the last blade that has it: one length each, the rest of them none.
		local thick = line.Thick
		for n = 1, nearCount do
			local mover = movers[n]
			if not mover then continue end
			local from = points[math.min(n, count - 1)]
			layThread(mover, from, if n < count - 1 then points[n + 1] else from, thick)
		end

		-- Then out to what it holds: a cord that rings when it is yanked, ending in three hairs.
		local from, hold = points[count - 1], points[count]
		line.From, line.To = from, hold
		local rung = math.min((clock - line.RungAt) / Tune.LINE_RING, 1)
		local bow = math.sin((clock - line.RungAt) * Tune.LINE_HZ * 2 * math.pi)
			* (1 - rung)
			* (1 - rung)
			* Tune.LINE_BOW
		local split = from:Lerp(hold, Tune.LINE_SPLIT)
		layCord(movers, nearCount, lengths, from, split, 0, if rung < 1 then bow else 0, 2, 0, thick)
		local side = (hold - from):Cross(UP)
		side = if side.Magnitude > 1e-3 then side.Unit * Tune.LINE_FAN else Vector3.zero
		layToes(movers, nearCount + lengths, split, hold, side, thick * 0.6)
		if not near(hold, Tune.RANGE) then continue end

		local owed = line.BeadOwed + Tune.LINE_BEAD_RATE * dt
		local beads = math.floor(owed)
		line.BeadOwed = owed - beads
		for _ = 1, beads do
			emit(place("Line", from:Lerp(hold, random:NextNumber())), "Bead", 1)
		end
	end
end

local function stepTethers()
	for i = #tethers, 1, -1 do
		local tether = tethers[i]
		local movers = tether.Movers
		local from, to = tether.Ends()
		local lastFrom, lastTo = tether.LastFrom, tether.LastTo
		local isLetGo = not from or not to
		if isLetGo and not tether.SnapAt and lastFrom and lastTo then
			tether.SnapAt = clock
			dropThread(lastFrom, lastTo)
		end
		local snapAt = tether.SnapAt
		local snapped = if snapAt then (clock - snapAt) / Tune.TETHER_SNAP else 0
		-- Let go before it was ever drawn, there is nothing to spring back.
		if (isLetGo and not snapAt) or snapped >= 1 then
			for _, mover in movers do
				freeThread(mover)
			end
			tethers[i] = tethers[#tethers]
			tethers[#tethers] = nil
			continue
		end
		local recoil, thin, whip = 0, 1, 0
		if snapAt and lastFrom and lastTo then
			-- Let go of its sac, it springs back up into the body: fast off the floor, slowing as it gets there.
			recoil = 1 - (1 - snapped) ^ 3
			thin = 1 - smooth(snapped)
			whip = Tune.TETHER_WHIP * math.sin(snapped * math.pi * 3) * (1 - snapped)
			from, to = lastFrom, lastTo:Lerp(lastFrom, recoil)
		else
			tether.LastFrom, tether.LastTo = from, to
		end
		local body, sac = from :: Vector3, to :: Vector3

		-- A pulse runs down it from the body every beat, lighting a bead on the sac as it gets there.
		local beat = (clock / Tune.TETHER_BEAT + tether.Phase) % 1
		local humpAt = beat * Tune.TETHER_BEAT / Tune.TETHER_RUN
		if humpAt < 1 then
			tether.IsLit = false
		elseif not tether.IsLit then
			tether.IsLit = true
			if not snapAt and near(sac, Tune.RANGE) then emit(place("Line", sac), "Bead", 3) end
		end
		local rung = clock - tether.TwangAt
		local ring = math.exp(-6 * rung)
		local bow = (if ring > 0.02 then Tune.TETHER_RING * ring * math.sin(30 * rung) else 0) + whip

		local way = sac - body
		local lengths = Tune.TETHER_LENGTHS
		local split = body:Lerp(sac, Tune.TETHER_SPLIT)
		-- Going slack as it springs back.
		local sag = way.Magnitude * Tune.TETHER_SAG * (1 + (Tune.TETHER_SLACK - 1) * recoil)
		layCord(
			movers,
			0,
			lengths,
			body,
			split,
			sag,
			bow,
			if snapAt then -1 else humpAt / Tune.TETHER_SPLIT,
			Tune.TETHER_HUMP,
			Tune.TETHER_THICK * thin
		)
		local side = way:Cross(UP)
		side = if side.Magnitude > 1e-3 then side.Unit * (Tune.TETHER_FAN * (1 - recoil)) else Vector3.zero
		layToes(movers, lengths, split, sac, side, Tune.TETHER_THICK * 0.6 * thin)
	end
end

local function stepFlashes()
	local made = lamp.Light
	if made and made.Enabled then
		local u = (clock - lamp.From) / lamp.Seconds
		if u >= 1 then
			made.Enabled = false
		else
			made.Brightness = lamp.Peak * (1 - u) * (1 - u)
			made.Range = lamp.Range * (1 + Tune.LIGHT_SPREAD * u)
		end
	end

	local effect = wash.Effect
	if not effect then return end
	local u = math.min((clock - wash.From) / wash.Seconds, 1)
	local strength = wash.Peak * (1 - u) * (1 - u)
	effect.Brightness = strength * 0.2
	effect.Contrast = strength * 0.25
	effect.Enabled = strength > 0.005
end

-- Once a frame, on the clock the caller keeps (the fight's, or real time through the intro): `dt` since the last,
-- `now`, and `scale` that clock's speed, which particles and pieces already in the air run at (0 holds them).
function spiderFx.Update(dt: number, now: number, scale: number)
	updatedAt = os.clock()
	spiderFx.Step(dt, now, scale)
end

-- One frame of everything thrown (Update's, and StepUnlessDriven's in the lobby).
function spiderFx.Step(dt: number, now: number, scale: number)
	thrownPieces.Step(pieces, scale)
	brokenFloor.Step(slabs, scale)
	clock = now
	kitLayers.SetTimeScale(kit, scale)
	cameraPosition = Workspace.CurrentCamera.CFrame.Position
	stepGlobs(dt)
	stepNets(dt)
	stepPatches(dt)
	if not templates then return end
	stepWornFeeds(dt)
	stepCracks(dt)
	stepSwings()
	stepSlashes(dt)
	stepWaves(dt)
	stepAnchors()
	stepThreads(dt)
	stepDazes(dt)
	stepRides(dt)
	stepStorms(dt)
	stepSips(dt)
	stepWinds(dt)
	webBalls.Step(dt)
	stepWraps(dt)
	stepBinds(dt)
	stepLaces(dt)
	cocoonSilk.Step(dt)
	stepLines(dt)
	stepTethers()
	if #laters > 0 then fxLater.Step(laters, clock) end
	stepFlashes()
	kitLayers.EndFrame(kit)
end

return spiderFx
