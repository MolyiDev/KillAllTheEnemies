-- The Skeleton T-Rex as it is seen, in the house look (VFX.md 30 and 40): the weight of every foot, its bite, its tail,
-- its charge, its spines, its dive, its roar, its shield and guards, and its fall. Its light is a toxic green born
-- white-hot; what comes off the floor is the floor (dust, stud bricks thrown and slabs of it pushed up, in what lies
-- there); what comes off its body is bone. BossController and BossIntroController say when and where (bones, floors,
-- directions) and step it once a frame; the camera's shake stays theirs.
-- The look is on templates at ReplicatedStorage.Effects.TRexFx, a place instance, not Rojo, made by
-- Assets/effects/trex (its README.md). No --!native: this is engine calls end to end.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local brokenFloor = require(script.Parent.brokenFloor)
local motorParts = require(script.Parent.motorParts)
local thrownPieces = require(script.Parent.thrownPieces)
local burstLayers = require(script.Parent.burstLayers)
local kitLayers = require(script.Parent.kitLayers)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local fxBudget = require(script.Parent.fxBudget)
local fxLater = require(script.Parent.fxLater)
local fxPaint = require(script.Parent.fxPaint)

local trexFx = {}

type TLayers = burstLayers.TLayers

-- What a blow draws round itself on the floor, left out while the kit is bare (SetBare).
local RINGS = table.freeze({ Ring = true, Shock = true, Echo = true, Under = true, Wash = true })
local isBare = false

local function emit(found: TLayers, layer: string, count: number)
	if isBare and RINGS[layer] then return end
	burstLayers.Emit(found, layer, count)
end
local roll = burstLayers.Roll
local between = burstLayers.Between

local KIT = "TRexFx"
-- Its light's own colour, the crystal's glow: what a painted crystal's colour takes the place of (Painted).
local KEY = Color3.fromHex("46f55f")
local UP = Vector3.yAxis
local WHITE = Color3.new(1, 1, 1)
-- The templates a kit is complete with; one missing is the kit not in the place.
local LAYERS = {
	"Step",
	"Stomp",
	"Front",
	"Scrape",
	"Bite",
	"BiteFloor",
	"Tail",
	"TailFloor",
	"Snort",
	"Launch",
	"SpineTrail",
	"SpineLand",
	"Sink",
	"Crack",
	"Rise",
	"Rattle",
	"Roar",
	"RoarFloor",
	"ShieldUp",
	"ShieldHit",
	"ShieldRim",
	"ShieldBreak",
	"Beam",
	"Snap",
	"Fall",
	"Soul",
}
-- The intro's hunt, drawn when the place has them: templates pasted before them still draw the fight.
local HUNT_LAYERS = { "Glare", "Glint", "Click", "Shake", "Inhale", "InhaleFloor" }
-- Its executions (BossController/Execution), drawn when the place has all of them: pasted after the fight's too.
local MEAL_LAYERS = {
	"Strand",
	"Drool",
	"DroolSplat",
	"Thud",
	"Heave",
	"Chomp",
	"Crumbs",
	"Gulp",
	"Fed",
	"Mend",
	"Hack",
	"Brace",
	"Strain",
	"Fuse",
	"Blast",
	"BlastFloor",
	"Jet",
	"Smoulder",
	"Flame",
	"Cough",
	"Singe",
}
-- Layers recoloured per throw to the floor under them: the colour each is pulled toward, and how far. Dust goes to an
-- earth midtone, so it reads darker on sand and paler on grass (pulled toward white it vanished on sand); pixels are
-- light, a little paler than the floor.
local EARTH = Color3.fromRGB(150, 135, 115)
local FLOOR_LAYERS = {
	Dust = { To = EARTH, Share = 0.35 },
	FloorPixels = { To = WHITE, Share = 0.2 },
	Pixels = { To = WHITE, Share = 0.2 },
	-- The floor's pixels in its deep tone (VFX.md 68): the floor darkened, so they read on sand.
	FloorShade = { To = Color3.fromRGB(34, 28, 22), Share = 0.55 },
}
-- Of those, the ones a template has whose `Pixels` is its own green, not the floor's.
local OWN_PIXELS = { Stomp = true, Launch = true, Bite = true, Rise = true, Rattle = true, Fall = true, Snap = true }

-- The layers lying on the floor (rings and light), grown by a copy's size itself; the rest are thrown that much faster.
-- A ring round a body (Ring) or thrown ahead (the roar's Wave) is a ring too: sized whole, it keeps its speed, so a
-- worn piece's roar still carries as far.
local FLOOR_SIZED = {
	Wash = true,
	Bloom = true,
	Core = true,
	Shock = true,
	Echo = true,
	Ring = true,
	Wave = true,
	Under = true,
	Scorch = true,
}
local ONE = NumberRange.new(1, 1)

local Tune = table.freeze({
	-- Past this from the camera nothing is thrown; the body itself is still drawn.
	RANGE = 300,
	-- Stepped within this long, something else steps it (StepUnlessDriven).
	DRIVEN_SECONDS = 0.5,
	-- The floor under a point is looked for from this far over it to this far under.
	FLOOR_LOOK_UP = 6,
	FLOOR_SEARCH = 40,
	LIFT = 0.1,
	-- A footfall: walking, and at a run (strength 1.5). Everything scales with strength.
	STEP_DUST = NumberRange.new(7, 9),
	STEP_PIXELS = NumberRange.new(2, 4),
	STEP_FLOOR_SHADE = NumberRange.new(1, 2),
	STEP_BRICKS = NumberRange.new(0, 2),
	-- A stamp at size 1 (the Stomp); bigger or smaller (a Quake's beats) throws that many times as much.
	STOMP_PILLAR = NumberRange.new(14, 18),
	STOMP_PIXELS = NumberRange.new(22, 28),
	STOMP_FLECKS = NumberRange.new(10, 14),
	STOMP_DUST = NumberRange.new(12, 15),
	STOMP_FLOOR_PIXELS = NumberRange.new(12, 16),
	STOMP_BRICKS = NumberRange.new(8, 11),
	-- What the sweep added to each burst (VFX.md 68 and 69): its first frame's long bars light and dark (Slit,
	-- DarkSlit), a deep ring under the shock (Under), a deep third of its pixels (Shade), a body (Molten), glints, the
	-- floor's pixels in its deep tone (FloorShade) and the floor charred for seconds (Scorch). A layer of one is thrown
	-- once at any size. A kit pasted before them has none of these layers and draws as it did.
	STOMP_ADDED = table.freeze({
		Slit = NumberRange.new(5, 6),
		DarkSlit = NumberRange.new(3, 4),
		Under = ONE,
		Scorch = ONE,
		Shade = NumberRange.new(12, 15),
		Molten = NumberRange.new(7, 9),
		Glints = NumberRange.new(6, 8),
		FloorShade = NumberRange.new(5, 7),
	}),
	-- Beats of a blow on the floor: the stud bricks it throws this long after the flash (not born under it), its dust
	-- thrown flat round it this long after, so many puffs at size 1.
	BRICKS_AT = 0.06,
	DUST_AT = 0.07,
	STOMP_DUST_RING = 10,
	-- The reach its template is baked to (the Stomp's circle), its crater out to this share of it, standing this long;
	-- a stamp this big or more blinks the screen.
	STOMP_RADIUS = 13.75,
	STOMP_CRATER = 0.7,
	STOMP_CRATER_HOLD = 2.2,
	STOMP_BLINK = 1.3,
	-- The Stomp's Echo ring ends this many times as far out as its Shock, measured from above in ror (the template's
	-- late_ring says 1.4; drawn, it is 1.69).
	ECHO_GROWTH = 1.69,
	-- A wave rolling out: points a second on its front (a ray each, at most FRONT_RAYS a frame).
	FRONT_RATE = 90,
	FRONT_RAYS = 14,
	FRONT_BRICK_CHANCE = 0.3,
	FRONT_DUST_CHANCE = 0.6,
	FRONT_SHADE_CHANCE = 0.5,
	-- The longest any of its layers lives.
	FRONT_LIFE = 0.9,
	-- A slab of floor lifted where it passes, at this chance a point (times its strength), facing its middle.
	FRONT_SLAB_CHANCE = 0.3,
	FRONT_SLAB_HOLD = 0.3,
	-- The bite and what it throws.
	BITE_SPRAY = NumberRange.new(14, 18),
	BITE_FLECKS = NumberRange.new(10, 14),
	BITE_DUST = NumberRange.new(9, 12),
	BITE_BRICKS = NumberRange.new(4, 6),
	BITE_ADDED = table.freeze({
		Slit = NumberRange.new(3, 4),
		DarkSlit = NumberRange.new(2, 2),
		Shade = NumberRange.new(6, 8),
	}),
	BITE_FLOOR_SHADE = NumberRange.new(3, 4),
	BITE_CRATER = 5,
	-- The maw: its jaws hinged this far behind where it bites (half the template's MAW_LENGTH, so the bite is the
	-- middle of the U), this far apart at the hinge. It fades in over IN, opens to ANGLE (the lower jaw LOWER of
	-- it), the last SNAP share of its MAW_OPEN seconds the snap shut, drawn back LUNGE studs and thrown forward with
	-- it; then bitten PAST degrees through, chewed back, and after LET_GO it lets go RELEASE degrees a second as it
	-- fades over FADE. White-hot for FLASH seconds as it shuts.
	MAW_HINGE_BACK = 4.5,
	MAW_HINGE_GAP = 0.25,
	MAW_IN = 0.06,
	MAW_OPEN = 0.32,
	MAW_ANGLE = 44,
	MAW_LOWER = 0.6,
	MAW_SNAP = 0.3,
	MAW_LUNGE = 2.5,
	MAW_PAST = 5,
	MAW_LET_GO = 0.12,
	MAW_RELEASE = 40,
	MAW_FADE = 0.3,
	MAW_FLASH = 0.07,
	MAW_GREEN = Color3.fromRGB(60, 230, 100),
	MAW_HOT = Color3.fromRGB(240, 255, 232),
	-- The tail: thrown a second while it sweeps, and dust under the tip when it is this near the floor.
	TAIL_TRAIL_RATE = 100,
	TAIL_SHADE_RATE = 40,
	TAIL_FLECKS_RATE = 40,
	TAIL_DUST_RATE = 34,
	TAIL_FLOOR = 7,
	-- A scrape, and a snort.
	SCRAPE_DUST = NumberRange.new(4, 6),
	SCRAPE_PIXELS = NumberRange.new(3, 5),
	SCRAPE_FLOOR_SHADE = NumberRange.new(1, 2),
	SCRAPE_SPARKS = NumberRange.new(3, 5),
	SCRAPE_BRICKS = NumberRange.new(0, 2),
	SNORT_BREATH = NumberRange.new(5, 7),
	SNORT_PIXELS = NumberRange.new(5, 8),
	-- A volley's launch off its back, and a spine.
	LAUNCH_PIXELS = NumberRange.new(11, 14),
	LAUNCH_ADDED = table.freeze({
		Slit = NumberRange.new(3, 3),
		DarkSlit = NumberRange.new(2, 2),
		Shade = NumberRange.new(4, 5),
	}),
	LAUNCH_BONE = NumberRange.new(6, 9),
	SPINES = 24,
	SPINE_ARC = 14,
	-- It rolls about its length as it flies, then quivers where it sticks.
	SPINE_ROLL = 14,
	SPINE_QUIVER = 0.3,
	SPINE_QUIVER_RATE = 55,
	SPINE_QUIVER_DECAY = 11,
	SPINE_STUCK = 0.7,
	SPINE_SINK = 6.5,
	-- Its boss killed while it flies: it fades out on its way over this long, never landing.
	SPINE_LET_GO = 0.3,
	SPINE_CRATER = 3.4,
	SPINE_CRATER_HOLD = 1.2,
	SPINE_PIXELS = NumberRange.new(10, 13),
	SPINE_ADDED = table.freeze({
		Slit = NumberRange.new(3, 3),
		DarkSlit = NumberRange.new(2, 2),
		Under = ONE,
		Scorch = ONE,
		Shade = NumberRange.new(4, 6),
		Flecks = NumberRange.new(5, 7),
		FloorShade = NumberRange.new(2, 3),
	}),
	SPINE_DUST_RING = 6,
	SPINE_DUST_SIZE = 0.45,
	SPINE_DUST = NumberRange.new(6, 8),
	SPINE_FLOOR_PIXELS = NumberRange.new(6, 9),
	SPINE_BRICKS = NumberRange.new(2, 3),
	-- The dive.
	SINK_WELL = NumberRange.new(16, 22),
	SINK_DUST = NumberRange.new(10, 13),
	SINK_FLOOR_PIXELS = NumberRange.new(10, 14),
	SINK_BRICKS = NumberRange.new(6, 9),
	SINK_FLOOR_SHADE = NumberRange.new(3, 5),
	CRACK_RISE = NumberRange.new(2, 4),
	CRACK_BRICK_CHANCE = 0.35,
	-- Each step of the crack pushes a slab up either side of it (at this chance), this far out, facing it.
	CRACK_SLAB_CHANCE = 0.75,
	CRACK_SLAB_OUT = 1.3,
	CRACK_SLAB_HOLD = 1.2,
	-- The crack's head shouldering through the floor: green welling and dust, stud bricks thrown up and aside like a
	-- bow wave (out this share along its way), a slab shoved up just ahead of it, and its light riding along.
	BURROW_WELL = NumberRange.new(3, 5),
	BURROW_DUST = NumberRange.new(2, 3),
	BURROW_BRICKS = NumberRange.new(1, 3),
	BURROW_FORWARD = NumberRange.new(0.2, 0.9),
	BURROW_OUT = NumberRange.new(6, 14),
	BURROW_LIFT = NumberRange.new(14, 26),
	BURROW_AHEAD = 1.6,
	BURROW_SLAB_HOLD = 0.5,
	BURROW_LIGHT = 0.42,
	BURROW_LIGHT_RANGE = 24,
	BURROW_LIGHT_SECONDS = 0.3,
	-- Craters: as it sinks (times each heave's size), where it bursts out.
	SINK_CRATER = 10,
	SINK_CRATER_HOLD = 1.2,
	RISE_CRATER = 15,
	-- Inside the circle it comes up in, the smallest of them 13 (SetBare).
	RISE_CRATER_BARE = 11.5,
	BARE_FLASH = 0.4,
	BARE_FLASH_RANGE = 28,
	RISE_CRATER_HOLD = 3,
	-- A foot landing this hard (running, catching itself) breaks a little of the floor round it.
	CATCH_STRENGTH = 1.3,
	CATCH_CRATER = 4.5,
	CATCH_CRATER_HOLD = 1.2,
	RISE_PILLAR = NumberRange.new(40, 48),
	RISE_PIXELS = NumberRange.new(34, 42),
	RISE_FLECKS = NumberRange.new(16, 22),
	RISE_BONE = NumberRange.new(14, 18),
	RISE_DUST = NumberRange.new(16, 20),
	RISE_FLOOR_PIXELS = NumberRange.new(18, 24),
	RISE_BRICKS = NumberRange.new(16, 20),
	RISE_BONES = NumberRange.new(6, 8),
	RISE_ADDED = table.freeze({
		Slit = NumberRange.new(6, 7),
		DarkSlit = NumberRange.new(4, 4),
		Under = ONE,
		Scorch = ONE,
		Shade = NumberRange.new(12, 15),
		Molten = NumberRange.new(8, 10),
		Glints = NumberRange.new(8, 10),
		FloorShade = NumberRange.new(7, 9),
	}),
	RISE_DUST_RING = 12,
	RISE_DUST_SIZE = 1.1,
	RATTLE_BONE = NumberRange.new(10, 14),
	RATTLE_PIXELS = NumberRange.new(8, 12),
	RATTLE_SHADE = NumberRange.new(3, 4),
	-- The roar: a ring of its sound every this often, breath and steam a second.
	ROAR_WAVE_SECONDS = 0.13,
	ROAR_BREATH_RATE = 120,
	ROAR_FLECKS_RATE = 40,
	ROAR_STEAM_RATE = 20,
	ROAR_DUST = NumberRange.new(16, 20),
	-- The shield: motes a second round its foot, a glint this often, a burst as it rises and as it breaks.
	RIM_RATE = 26,
	RIM_GLINT_SECONDS = 0.35,
	SHIELD_UP_PIXELS = NumberRange.new(30, 36),
	SHIELD_HIT_PIXELS = NumberRange.new(5, 8),
	BREAK_PIXELS = NumberRange.new(44, 52),
	BREAK_FLECKS = NumberRange.new(20, 26),
	BREAK_SHARDS = NumberRange.new(22, 28),
	BREAK_ADDED = table.freeze({
		Slit = NumberRange.new(6, 7),
		DarkSlit = NumberRange.new(4, 4),
		Shade = NumberRange.new(15, 18),
	}),
	-- A shield in another colour (a spider's red) turns each of the kit's greens to its hue, this much more saturated:
	-- the kit's deepest green (0.71) comes out the spider's red (0.84), its whites stay white.
	SHIELD_SATURATION = 1.18,
	-- A beam's motes a second, flowing from the guard to the boss at this many lengths a second.
	BEAM_RATE = 34,
	BEAM_FLOW = 1.6,
	SNAP_PIXELS = NumberRange.new(14, 18),
	SNAP_BONE = NumberRange.new(8, 10),
	SNAP_BONES = NumberRange.new(3, 4),
	SNAP_ADDED = table.freeze({
		Slit = NumberRange.new(3, 3),
		DarkSlit = NumberRange.new(2, 2),
		Shade = NumberRange.new(5, 6),
	}),
	-- The fall.
	FALL_PILLAR = NumberRange.new(36, 44),
	FALL_PIXELS = NumberRange.new(36, 44),
	FALL_FLECKS = NumberRange.new(18, 24),
	FALL_BONE = NumberRange.new(20, 26),
	FALL_DUST = NumberRange.new(20, 24),
	FALL_FLOOR_PIXELS = NumberRange.new(20, 26),
	FALL_BRICKS = NumberRange.new(16, 20),
	FALL_BONES = NumberRange.new(18, 22),
	FALL_ADDED = table.freeze({
		Slit = NumberRange.new(7, 8),
		DarkSlit = NumberRange.new(5, 5),
		Under = ONE,
		Scorch = ONE,
		Shade = NumberRange.new(12, 15),
		Molten = NumberRange.new(9, 11),
		Glints = NumberRange.new(10, 12),
		FloorShade = NumberRange.new(8, 10),
	}),
	FALL_DUST_RING = 14,
	FALL_DUST_SIZE = 1.5,
	SOUL_RATE = 22,
	SOUL_GLINT_SECONDS = 0.5,
	-- The hunt. A socket's light and pupil at a glare of 1 (their Brightness), easing out over GLARE_OUT once let go;
	-- its streak a pixel every TRAIL_SPACING studs the socket moves at 1 (sparser as it dims), at most TRAIL_MAX a
	-- frame; embers a second.
	GLARE_GLOW = 1.6,
	GLARE_PUPIL = 1.8,
	GLARE_OUT = 0.25,
	TRAIL_SPACING = 0.3,
	TRAIL_MAX = 16,
	EMBER_RATE = 16,
	GLINT_PIXELS = NumberRange.new(6, 9),
	CLICK_BONE = NumberRange.new(3, 5),
	-- A shake at size 1 (the whip), at each point along the neck, thrown from this far out of it toward the swing and
	-- up (from the bone's middle it is hidden in the bone): dust, flecks and stud bricks the colour of its bones (the
	-- kit's BONE) flung on along the swing, falling.
	SHAKE_OUT_OF = 1.2,
	SHAKE_DUST = NumberRange.new(5, 7),
	SHAKE_BONE = NumberRange.new(6, 9),
	SHAKE_BRICKS = NumberRange.new(1, 3),
	SHAKE_OUT = NumberRange.new(8, 18),
	SHAKE_LIFT = NumberRange.new(4, 12),
	BONE = Color3.fromRGB(232, 212, 172),
	-- The breath in: each layer a second, drawn from this far round the jaws (ahead of them, or the dust and pixels
	-- off the floor at FLOOR_SHARE), never from nearer the camera than CLEAR of the jaws' own distance, so nothing
	-- flies through the lens; aimed where the jaws will be, led by this share of their movement over a flight, and none
	-- set off later than this share of a flight before the breath ends, so nothing is left hanging when the jaws move
	-- on. The floor's rings at these shares of its seconds.
	INHALE_RATES = table.freeze({ Dust = 45, Pixels = 70, Air = 30, Mote = 45 }),
	INHALE_REACH = NumberRange.new(6, 12),
	INHALE_AHEAD = 0.6,
	INHALE_FLOOR_SHARE = 0.4,
	INHALE_CLEAR = 0.85,
	-- What it pulls passes no nearer the lens than this share of that.
	INHALE_PASSES = 0.7,
	INHALE_LEAD = 0.7,
	INHALE_LAST = 0.6,
	INHALE_RINGS = table.freeze({ 0, 0.4 }),
	-- Pieces in the air at once, and how they fly: floor bricks low and out, bones higher. Slabs of floor standing at
	-- once.
	PIECES = 96,
	SLABS = 320,
	-- Built before he comes, this many a frame: all of them, or his first blows build what they lack (brokenFloor).
	WARM_SLABS = 320,
	WARM_A_FRAME = 2,
	SLAB_RANGE = 160,
	BRICK_OUT = NumberRange.new(8, 20),
	BRICK_LIFT = NumberRange.new(16, 32),
	BONE_OUT = NumberRange.new(10, 26),
	BONE_LIFT = NumberRange.new(24, 46),
	-- The light it throws on the world, flashed at a big moment and gone in its seconds, eased out.
	LIGHT_COLOR = Color3.fromRGB(140, 255, 120),
	LIGHT_REACH = 200,
	-- It spreads as it dies (VFX.md 68): its range this much wider by the time it is out.
	LIGHT_SPREAD = 0.45,
	-- The view washed green-white for a blink at its biggest moments, in full this near, nothing past FAR.
	SCREEN_TINT = Color3.fromRGB(225, 255, 215),
	SCREEN_NEAR = 30,
	SCREEN_FAR = 120,
	-- Under the blink the world dims and drains while the effect keeps its colour (VFX.md 68), in over DIM_IN and out
	-- DIM_OUT past the blink, at a strength of 1: Brightness, Saturation, Contrast. The axe's at the T-Rex's 0.4.
	SCREEN_DIM_IN = 0.04,
	SCREEN_DIM_OUT = 0.4,
	SCREEN_DIM = table.freeze({ -0.35, -0.75, 0.3 }),
	-- Its drool (the hungry wait). Strings hang off its lower jaw at HANG (the Jaw bone's frame, the played size: the
	-- top rim of its sides and its chin, beside the teeth, and the lower edge under each, read off the jaw mesh's own side faces (the long slab under the teeth, not the upright at its back): the spit spills over the rim, runs down the jaw's face and hangs off its edge) and span its teeth at SPANS (an upper fang in the Head bone's frame,
	-- a lower one in the Jaw's).
	DROOL_HANG = table.freeze({
		{ Vector3.new(-1.95, -1.37, 2.02), Vector3.new(-1.97, -1.99, 1.65) },
		{ Vector3.new(-1.72, -2.27, 3.53), Vector3.new(-1.78, -3.00, 3.02) },
		{ Vector3.new(-1.49, -3.18, 5.04), Vector3.new(-1.59, -4.01, 4.39) },
		{ Vector3.new(1.08, -1.37, 2.02), Vector3.new(1.09, -1.99, 1.65) },
		{ Vector3.new(0.85, -2.27, 3.53), Vector3.new(0.90, -3.00, 3.02) },
		{ Vector3.new(0.62, -3.18, 5.04), Vector3.new(0.71, -4.01, 4.39) },
		{ Vector3.new(-0.44, -3.79, 6.05), Vector3.new(-0.44, -4.69, 5.30) },
	}),
	DROOL_SPANS = table.freeze({
		{ Vector3.new(-1.21, -3.93, 4.82), Vector3.new(-1.48, -1.31, 3.79) },
		{ Vector3.new(0.35, -3.93, 4.82), Vector3.new(0.61, -1.31, 3.79) },
		{ Vector3.new(-1.19, -4.23, 5.96), Vector3.new(-1.31, -1.98, 4.86) },
		{ Vector3.new(0.31, -4.23, 5.96), Vector3.new(0.45, -1.98, 4.86) },
	}),
	-- A hanging string grows to REACH studs over GROW seconds, slowly at first, its end trailing the jaw's sideways
	-- moves at SWAY a second; then it lets its drop go, whips back up over SNAP seconds and waits REST before the
	-- next. The spit runs down it: ROOT (where it wells out of the jaw), THREAD (its thinnest) and BEAD (the drop at its end; a falling one is BEAD_LONG times as tall) are each's width new and at full stretch.
	DROOL_REACH = NumberRange.new(2.4, 5.2),
	DROOL_GROW = NumberRange.new(0.9, 1.8),
	DROOL_REST = NumberRange.new(0.15, 0.9),
	DROOL_SWAY = 5,
	DROOL_SNAP = 0.22,
	DROOL_ROOT = { 0.26, 0.2 },
	DROOL_THREAD = { 0.15, 0.06 },
	DROOL_BEAD = { 0.2, 0.36 },
	-- It takes RUN seconds down the jaw's face before it hangs, and thickens from nothing over APPEAR.
	DROOL_RUN = 0.7,
	DROOL_APPEAR = 0.45,
	-- How it is drawn: LINKS long drops end to end (SPAN_LINKS between teeth), each OVERLAP of its stretch long. Its width falls from the root at WELL a length, the drop at its end is TEAR
	-- of its length long, and a lump LUMP wider and LUMP_LONG of it long runs down it at LUMP_SPEED lengths a
	-- second.
	DROOL_LINKS = 9,
	DROOL_SPAN_LINKS = 5,
	DROOL_OVERLAP = 1.7,
	DROOL_LONG = 2.6,
	DROOL_WELL = 5,
	DROOL_TEAR = 0.16,
	DROOL_LUMP = 0.05,
	DROOL_LUMP_LONG = 0.1,
	DROOL_LUMP_SPEED = 0.55,
	-- A string between its teeth hangs slack by SAG while they are near, and is WAIST thinner in its middle.
	DROOL_SAG = 0.35,
	DROOL_WAIST = 0.55,
	DROOL_BEAD_LONG = 1.35,
	-- A drop falls at FALL studs a second squared, drawn DRAWN longer a second it has fallen; one straight off its
	-- teeth is DRIP across.
	DROOL_FALL = 70,
	DROOL_DRAWN = 2.4,
	DROOL_DRIP = 0.26,
	-- A string between its teeth forms when they are within FORM of each other, thins as the jaw opens, and parts
	-- past its own draw of PART.
	DROOL_FORM = 0.7,
	DROOL_PART = NumberRange.new(1.2, 2.6),
	DROOL_SPAN_WIDTH = 0.15,
	-- A drop falls as its template says (the emitter's own speed and Acceleration, read once); what it throws where
	-- it lands. Between the strings, drops a second straight off its teeth, and breath a second in its open jaws.
	DROOL_HOP = NumberRange.new(3, 5),
	DROOL_DRIP_RATE = 4,
	DROOL_BREATH_RATE = 3,
	-- What is knocked off a body (BodyPixels) is its own colour pulled this far to white, born this much whiter.
	BODY_PALE = 0.15,
	BODY_HOT = 0.6,
	-- A player's body hitting the floor at size 1, and the floor kicked up under one its stamp throws.
	THUD_DUST = NumberRange.new(6, 8),
	THUD_FLOOR_PIXELS = NumberRange.new(4, 6),
	THUD_BODY_PIXELS = NumberRange.new(5, 8),
	HEAVE_DUST = NumberRange.new(12, 15),
	HEAVE_FLOOR_PIXELS = NumberRange.new(10, 14),
	HEAVE_BODY_PIXELS = NumberRange.new(8, 11),
	HEAVE_BRICKS = NumberRange.new(4, 6),
	HEAVE_OUT = NumberRange.new(2, 8),
	HEAVE_LIFT = NumberRange.new(34, 52),
	-- Its jaws shut on a body at size 1; a bite this big or more lights the world.
	CHOMP_BONE = NumberRange.new(6, 9),
	CHOMP_BODY_PIXELS = NumberRange.new(12, 16),
	CHOMP_SPIT = NumberRange.new(8, 12),
	CHOMP_PIXELS = NumberRange.new(6, 9),
	CHOMP_BRICKS = NumberRange.new(2, 3),
	CHOMP_OUT = NumberRange.new(6, 16),
	CHOMP_LIFT = NumberRange.new(6, 18),
	CHOMP_LIGHT = 1.3,
	-- What trails off a body: one of each a SPACING of studs it moves, at most TRAIL_CRUMBS a frame; shaken in its
	-- jaws, a brick of it every WORRY_BRICK seconds it is moving faster than WORRY_FAST.
	CRUMB_SPACING = 0.8,
	TRAIL_CRUMBS = 6,
	WORRY_BRICK = 0.2,
	WORRY_FAST = 22,
	-- The swallow: its lump a second on the way down, a knot at each of KNOTS shares of the way, the ribs taking it,
	-- then each spike of its back in turn, MEND_STEP apart.
	GULP_BEAD_RATE = 34,
	GULP_BLOOM_RATE = 12,
	GULP_KNOTS = table.freeze({ 0.3, 0.55, 0.8 }),
	GULP_KNOT = NumberRange.new(5, 7),
	FED_BURST = NumberRange.new(12, 16),
	MEND_STEP = 0.07,
	MEND_PIXELS = NumberRange.new(4, 6),
	HACK_BREATH = NumberRange.new(6, 8),
	HACK_SPIT = NumberRange.new(10, 14),
	HACK_BONE = NumberRange.new(3, 5),
	-- The escape.
	BRACE_FLECKS = NumberRange.new(8, 11),
	BRACE_BONE = NumberRange.new(5, 7),
	BRACE_SPIT = NumberRange.new(8, 11),
	STRAIN_RATES = table.freeze({ Bone = 9, Dust = 5 }),
	FUSE_RATES = table.freeze({ Sparks = 46, Glow = 22, Smoke = 7 }),
	FUSE_LIT = NumberRange.new(10, 14),
	BLAST_BALL = NumberRange.new(9, 11),
	BLAST_SPARKS = NumberRange.new(24, 30),
	BLAST_FIRE = NumberRange.new(46, 54),
	BLAST_EMBERS = NumberRange.new(30, 36),
	BLAST_GREEN = NumberRange.new(16, 20),
	BLAST_BONE = NumberRange.new(20, 26),
	BLAST_SMOKE = NumberRange.new(16, 20),
	BLAST_BONES = NumberRange.new(12, 15),
	BLAST_ADDED = table.freeze({
		Slit = NumberRange.new(5, 5),
		DarkSlit = NumberRange.new(3, 3),
		FireShade = NumberRange.new(14, 18),
	}),
	BLAST_FLOOR_SHADE = NumberRange.new(4, 5),
	FLAME_RATES = table.freeze({ Fire = 110, Lick = 34, Smoke = 12 }),
	COUGH_FIRE = NumberRange.new(5, 8),
	BLAST_DUST = NumberRange.new(12, 15),
	BLAST_FLOOR_PIXELS = NumberRange.new(10, 14),
	BLAST_FLOOR = 14,
	JET_FIRE = NumberRange.new(12, 16),
	JET_SMOKE = NumberRange.new(4, 6),
	SMOULDER_RATES = table.freeze({ Puff = 9, Ember = 6 }),
	COUGH_PUFF = NumberRange.new(5, 7),
	COUGH_EMBER = NumberRange.new(6, 9),
	COUGH_BONE = NumberRange.new(2, 3),
	FIRE_LIGHT = Color3.fromRGB(255, 190, 90),
})

-- How long before a bite its maw has to be said (Maw), so it snaps shut on the bite.
trexFx.MawOpenSeconds = Tune.MAW_OPEN

-- A wave rolling out along the floor.
-- HasPassed once its front has gone under the body Update is told of.
type TWave = {
	Center: Vector3,
	Radius: number,
	Max: number,
	Speed: number,
	Owed: number,
	Strength: number,
	HasPassed: boolean,
	-- The kit's paint as it was set rolling (Painted).
	Paint: fxPaint.TPaint?,
}
-- An emitter riding something for a while: `Where` says where (and which way) every frame, nil when it is gone.
type TRide = {
	Name: string,
	Where: () -> (Vector3?, Vector3?),
	Rates: { [string]: number },
	Owed: { [string]: number },
	EndsAt: number,
	FloorName: string?,
	FloorRate: number,
	-- The templates grown to this (kitLayers.PlaceSized), their rates with them: 1 the boss's own.
	Size: number,
	-- The kit's paint as it was set riding (Painted).
	Paint: fxPaint.TPaint?,
}
type TSpine = {
	-- One mover a piece of the Spine template, in its order.
	Movers: { motorParts.TMover },
	From: Vector3,
	To: Vector3,
	LaunchedAt: number,
	Flight: number,
	-- 0 in the air; the clock it landed at once stuck in the floor.
	LandedAt: number,
	-- The clock its boss died at while it flew (trexFx.LetGo).
	LetGoAt: number?,
	Stuck: CFrame,
	Roll: number,
}
-- The maw: where it bites and the way it bites, when it opened, and the colour and see-through its parts were last
-- given (written only when they change), and the clock its boss died at, if it did before it faded (trexFx.LetGo).
type TMaw = {
	At: Vector3,
	Forward: Vector3,
	OpenedAt: number,
	Color: Color3?,
	Transparency: number,
	LetGoAt: number?,
}
-- Its eye sockets burning: `Eyes` says where both are and how bright every frame until it lets go; each socket's last
-- place and what is owed of its streak.
type TGlare = {
	Eyes: () -> (Vector3?, Vector3?, number),
	IsLetGo: boolean,
	Strength: number,
	Was: { Vector3 },
	TrailOwed: { number },
	EmberOwed: number,
}
-- A string of its spit, hanging off its jaw (`Anchor` an index into DROOL_HANG) or spanning its teeth (`Anchor` into
-- DROOL_SPANS). Drawn while it is out as a chain of long drops overlapping end to end (motorParts), each as wide as
-- the string is there: one unbroken, tapering, bending thing with no piece to pick out.
type TStrand = {
	Links: { motorParts.TMover },
	IsSpan: boolean,
	Anchor: number,
	-- "Rest" (unseen, until NextAt), "Out" (growing, or spanning), "Snap" (whipping back since ChangedAt).
	State: "Rest" | "Out" | "Snap",
	ChangedAt: number,
	NextAt: number,
	Seconds: number,
	Reach: number,
	End: Vector3,
}
-- Its drool while it waits: `Jaws` says its Head and Jaw bones' frames every frame, nil once it is over.
type TDrool = {
	Jaws: () -> (CFrame?, CFrame?),
	Strands: { TStrand },
	BreathOwed: number,
	DripOwed: number,
	IsOver: boolean,
	-- Told where each drop lands (its sound is the caller's).
	Landed: ((at: Vector3) -> ())?,
}
-- A drop on its way to the floor: where and when it lands.
type TDrop = {
	Mover: motorParts.TMover?,
	From: Vector3,
	Size: number,
	Floor: Vector3,
	Normal: Vector3,
	LetGoAt: number,
	LandsAt: number,
}
-- What trails off something moving (a body shaken in its jaws, thrown, blown clear): template `Name`'s `Layers`, one
-- of each every SPACING it moves, thrown along its way or (`IsBehind`) back down it; `Body` tints its BodyPixels.
type TTrail = {
	Name: string,
	Where: () -> Vector3?,
	Layers: { string },
	Body: Color3,
	EndsAt: number,
	IsBehind: boolean,
	HasBricks: boolean,
	Was: Vector3?,
	Owed: number,
	BrickAt: number,
}
-- Its swallow: `Along` says where it is by how far down (0 its jaws, 1 its ribs), `Back` the spikes of its back
-- from the neck to the tail, lit in turn once it is down.
type TSwallow = {
	Along: (share: number) -> Vector3?,
	Back: () -> { Vector3 }?,
	Seconds: number,
	Age: number,
	Knots: number,
	Owed: { [string]: number },
	IsDown: boolean,
	Mended: number,
}
-- A way out of its skull for the blast in its chest: where, the way out, and how much of its jaws' share.
export type TVent = { At: Vector3, Out: Vector3, Share: number }
-- A breath in: `Mouth` says where the jaws are and which way they face; the floor under them and its colour.
type TInhale = {
	Mouth: () -> (Vector3?, Vector3?),
	Color: Color3,
	StartedAt: number,
	Seconds: number,
	Floor: Vector3?,
	Was: Vector3?,
	Owed: { [string]: number },
	Rings: number,
	Paint: fxPaint.TPaint?,
}

local random = Random.new()
-- Where its effects land: the arena in a match (nil: sightCast's own), the lobby where there is none (its shooting
-- range, where the Tyrant set's tricks play: EquipmentTricksController). Found with the templates (ready): the lobby
-- streams in after the scripts start.
local floorParams: RaycastParams? = nil
-- os.clock of the last Update.
local updatedAt = -math.huge
local pieces = thrownPieces.NewPool("TRexPieces", Tune.PIECES)
pieces.Landed = thrownPieces.BrickLanded
-- A spine is five parts (the Spine template's pyramid of four and its root).
local spineParts = motorParts.NewPool("TRexSpines", Tune.SPINES * 5)
local slabs = brokenFloor.NewPool("TRexSlabs", Tune.SLABS)
local templates: Instance? = nil
-- Its templates as they are thrown: a fresh copy a burst a frame, on the clock Update is given (Utils/kitLayers).
local kit = kitLayers.New(FLOOR_SIZED)
-- The intro's hunt templates the place has (HUNT_LAYERS).
local hasHunt: { [string]: boolean } = {}
-- The executions' templates are all there (MEAL_LAYERS); the Strand's Beam; a drop's fall as its emitter has it.
local hasMeal = false
local beadTemplate: BasePart? = nil
local droolParts = motorParts.NewPool("TRexDrool", 120)
-- A string's points this frame (one more than its links) and each link's width, refilled for each string in turn:
-- no table and no closure a string a frame.
local strandPoints: { Vector3 } = {}
local strandWidths: { number } = {}
local drool: TDrool? = nil
local drops: { TDrop } = {}
local trails: { TTrail } = {}
local swallows: { TSwallow } = {}
local bricks: { BasePart } = {}
local boneBricks: { BasePart } = {}
local shardBricks: { BasePart } = {}
-- The Spine's pieces and where each sits in the spine's frame; the Rubble's slabs, narrowest first.
-- Each piece's authored see-through too, given back after a spine faded in the air (trexFx.LetGo).
local spinePieces: { { Template: BasePart, Offset: CFrame, Transparency: number } } = {}
local rubble: { BasePart } = {}
local maw: TMaw? = nil
-- The Maw's pieces (which jaw, where each sits in its jaw's frame) and their movers, taken the first time it opens and
-- kept: one maw at a time.
local mawPieces: { { Template: BasePart, Offset: CFrame, IsUpper: boolean } } = {}
local mawMovers: { motorParts.TMover } = {}
local mawParts = motorParts.NewPool("TRexMaw", 64)
local isMawShown = false
-- The Glare template twice, a socket each: its own, never taken in turn (their light is held on them).
local glareLayers: { TLayers } = {}
local glare: TGlare? = nil
local inhale: TInhale? = nil
local floorColor: Color3? = nil
-- Each Inhale layer's lifetime and Drag as a decay rate (Drag halves the speed every 1 / Drag seconds), read once.
local pulls: { [string]: { Life: number, Rate: number } } = {}
local hasWarned = false
local waves: { TWave } = {}
-- When what each copy of the front threw has had its time.
local fronts: { [TLayers]: number } = {}
local rides: { TRide } = {}
local spines: { TSpine } = {}
-- Each floor layer's emitter, and the colour key it was last tinted to.
local tinted: { [ParticleEmitter]: number } = {}
local sequences: { [number]: ColorSequence } = {}
-- Each shield burst's emitter, its authored colours and the hue it was last turned to (-1: as authored).
local authoredColors: { [ParticleEmitter]: ColorSequence } = {}
local turnedHue: { [ParticleEmitter]: number } = {}
local light: PointLight? = nil
local lightHolder: Attachment? = nil
local lightPeak, lightFrom, lightSeconds, lightRange = 0, 0, 1, 0
local screen: ColorCorrectionEffect? = nil
local screenPeak, screenFrom, screenSeconds = 0, 0, 1
local screenWash = WHITE
-- Throws held back a beat (the bricks are not born under the flash), run once the kit's clock reaches At.
local laters: fxLater.TCalls = {}
-- The kit has DustFlat (pasted after the sweep, VFX.md 68).
local hasDustFlat = false
local rimOwed, nextRimGlint = 0, 0
local clock = 0
local cameraPosition = Vector3.zero

local function children(folder: Instance?, into: { BasePart })
	if not folder then return end
	for _, child in folder:GetChildren() do
		if child:IsA("BasePart") then into[#into + 1] = child end
	end
end

-- The kit's layers; false (said once) while they are not in the place, when the T-Rex draws nothing of its own. A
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
			warn(`[trexFx] no ReplicatedStorage.Effects.{KIT}; the T-Rex draws no effects`)
		end
		return false
	end

	for _, name in HUNT_LAYERS do
		hasHunt[name] = found:FindFirstChild(name) ~= nil
	end
	hasDustFlat = found:FindFirstChild("DustFlat") ~= nil
	hasMeal = true
	for _, name in MEAL_LAYERS do
		if not found:FindFirstChild(name) then hasMeal = false end
	end
	local strandFolder = found:FindFirstChild("Strand")
	local bead = if strandFolder then strandFolder:FindFirstChild("Bead") else nil
	beadTemplate = if bead and bead:IsA("BasePart") then bead else nil
	local glareTemplate = found:FindFirstChild("Glare")
	if glareTemplate then
		glareLayers = { kitLayers.CopyOf(kit, glareTemplate), kitLayers.CopyOf(kit, glareTemplate) }
	end
	local breath = found:FindFirstChild("Inhale")
	if breath then
		for _, emitter in breath:GetChildren() do
			if not emitter:IsA("ParticleEmitter") then continue end
			pulls[emitter.Name] = { Life = emitter.Lifetime.Min, Rate = emitter.Drag * math.log(2) }
		end
	end
	children(found:FindFirstChild("Debris"), bricks)
	children(found:FindFirstChild("Bones"), boneBricks)
	children(found:FindFirstChild("Shards"), shardBricks)
	children(found:FindFirstChild("Rubble"), rubble)
	table.sort(rubble, function(a, b)
		return a.Size.X < b.Size.X
	end)
	local mawFolder = found:FindFirstChild("Maw")
	if mawFolder then
		for _, piece in mawFolder:GetChildren() do
			if not piece:IsA("BasePart") then continue end
			mawPieces[#mawPieces + 1] =
				{ Template = piece, Offset = piece.CFrame, IsUpper = string.sub(piece.Name, 1, 5) == "Upper" }
		end
	end
	local spineFolder = found:FindFirstChild("Spine")
	if spineFolder then
		for _, piece in spineFolder:GetChildren() do
			if piece:IsA("BasePart") then
				spinePieces[#spinePieces + 1] =
					{ Template = piece, Offset = piece.CFrame, Transparency = piece.Transparency }
			end
		end
	end

	local holder = Instance.new("Attachment")
	holder.Name = "TRexFxLight"
	holder.Parent = Workspace.Terrain
	lightHolder = holder
	local made = Instance.new("PointLight")
	made.Name = "TRexFxLight"
	made.Color = Tune.LIGHT_COLOR
	made.Shadows = false
	made.Enabled = false
	made.Parent = holder
	light = made
	local lobby = Workspace:FindFirstChild("Lobby")
	if lobby and not Workspace:FindFirstChild("Arena") then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { lobby }
		floorParams = params
		slabs.Params = params
	end
	templates = found
	kit.Templates = found
	return true
end

local function place(name: string, at: Vector3, up: Vector3?): TLayers
	return kitLayers.Place(kit, name, at, up)
end

local function placeSized(name: string, size: number, at: Vector3, up: Vector3?): TLayers
	return kitLayers.PlaceSized(kit, name, size, at, up)
end

-- The size whose Echo ends where a Shock at `size` stands (ECHO_GROWTH), to the hundredth: every size is a copy of the
-- template kept for good (kitLayers), so it is never an endless fraction.
local function echoSize(size: number): number
	return math.round(size / Tune.ECHO_GROWTH * 100) / 100
end

local function colorKey(color: Color3): number
	return math.floor(color.R * 255 + 0.5) * 65536
		+ math.floor(color.G * 255 + 0.5) * 256
		+ math.floor(color.B * 255 + 0.5)
end

-- Recolours a template's floor layers to `color`, each lightened its own share toward white; skipped when unchanged.
local function tint(name: string, found: TLayers, color: Color3)
	for layer, pull in FLOOR_LAYERS do
		if layer == "Pixels" and OWN_PIXELS[name] then continue end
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

-- Each of `counts`' layers, that many times `more`; a layer of one is thrown once at any size.
local function emitAll(found: TLayers, counts: { [string]: NumberRange }, more: number)
	for layer, range in counts do
		emit(found, layer, if range.Max <= 1 then 1 else math.round(roll(range) * more))
	end
end

-- `run` once `delay` seconds of the kit's clock have passed, under the paint the kit has now (Painted).
local function later(delay: number, run: () -> ())
	fxLater.Add(laters, clock + delay, kitLayers.Carried(kit, run))
end

-- The floor's dust thrown flat round a blow at `floor`, `count` puffs each along the floor its own way (an emitter's
-- spread is a cone, never a disc), so they stand as a hollow ring and hang; `size` grows how far they go.
local function dustRing(floor: Vector3, normal: Vector3, color: Color3, size: number, count: number)
	if not hasDustFlat or not near(floor, Tune.SLAB_RANGE) then return end
	local at = floor + normal * 0.6
	local start = random:NextNumber(0, math.pi * 2)
	for i = 1, count do
		local turn = start + (i + random:NextNumber(-0.3, 0.3)) / count * math.pi * 2
		local found = placeSized("DustFlat", size, at, Vector3.new(math.cos(turn), 0.06, math.sin(turn)))
		tint("DustFlat", found, color)
		emit(found, "Dust", 1)
	end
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

-- The crater a scene asks for in place of a blow's own (WithCrater), nil for its own.
export type TCrater = { Radius: number?, Hold: number?, Size: number? }
local craterAsked: TCrater? = nil

-- The floor round `center` broken into a crater out to `radius`, in `color`.
local function crater(center: Vector3, color: Color3, radius: number, hold: number)
	if not near(center, Tune.SLAB_RANGE) then return end
	local asked = craterAsked
	if not asked then
		brokenFloor.Crater(slabs, rubble, center, color, radius, hold)
		return
	end
	local shape = if asked.Size then { Size = asked.Size } else nil
	brokenFloor.Crater(slabs, rubble, center, color, asked.Radius or radius, asked.Hold or hold, shape)
end

-- `color`: a light that is not its own green (the escape's fire).
local function flashLight(at: Vector3, brightness: number, range: number, seconds: number, color: Color3?)
	local made, holder = light, lightHolder
	if not made or not holder or not near(at, Tune.LIGHT_REACH) then return end
	holder.WorldPosition = at + UP * 3
	made.Color = color or fxPaint.Color(Tune.LIGHT_COLOR, kit.Paint)
	-- A flash: never over 0.8, however big a caller scales it (VFX.md 86).
	brightness = math.min(brightness, 0.8)
	-- Its pool on the floor is a shape too, and as wide as a warning.
	if isBare then
		brightness, range = math.min(brightness, Tune.BARE_FLASH), math.min(range, Tune.BARE_FLASH_RANGE)
	end
	made.Range = range
	made.Brightness = brightness
	made.Enabled = true
	lightPeak, lightFrom, lightSeconds, lightRange = brightness, clock, seconds, range
end

local function flashScreen(at: Vector3, strength: number, seconds: number, wash: Color3?)
	local distance = (at - cameraPosition).Magnitude
	local share = if distance <= Tune.SCREEN_NEAR
		then 1
		else math.max(1 - (distance - Tune.SCREEN_NEAR) / (Tune.SCREEN_FAR - Tune.SCREEN_NEAR), 0)
	if share <= 0 then return end
	local effect = screen
	if not effect then
		local made = Instance.new("ColorCorrectionEffect")
		made.Name = "TRexFxScreen"
		made.Parent = Lighting
		screen = made
		effect = made
	end
	screenWash = wash or fxPaint.Color(Tune.SCREEN_TINT, kit.Paint)
	screenPeak, screenFrom, screenSeconds = strength * share, clock, seconds
end

-- While `isOn`, what is asked of the kit draws no ring, pool or wave on the floor, nor a front or a bar past the blow: a boss whose floor is full of warnings
-- (the Crystal T-Rex) has them the only shapes on it. Set round a boss's calls and put back after them.
function trexFx.SetBare(isOn: boolean)
	isBare = isOn
end

-- ============================== Floor ==============================

-- While `color` stands every floor is told as that colour (a story scene's stone, whatever lies on it: moss made its
-- dust green); nil: its own.
function trexFx.SetFloorColor(color: Color3?)
	floorColor = color
end

-- The floor under `at`: (where, its normal, its colour), or nil over nothing.
function trexFx.FloorUnder(at: Vector3): (Vector3?, Vector3, Color3)
	-- Finds the lobby's floor first, where there is no arena.
	ready()
	local result = sightCast(at + UP * Tune.FLOOR_LOOK_UP, -UP * (Tune.FLOOR_LOOK_UP + Tune.FLOOR_SEARCH), floorParams)
	if not result then return nil, UP, floorColor or Color3.new(0.6, 0.6, 0.6) end
	if floorColor then return result.Position, result.Normal, floorColor end
	local part = result.Instance
	local color = if part:IsA("BasePart") and not part:IsA("Terrain") then part.Color else Color3.new(0.55, 0.5, 0.42)
	return result.Position, result.Normal, color
end

-- ============================== Its weight ==============================

-- A foot coming down on `floor`: walking at strength 1, running at 1.5.
function trexFx.Footfall(floor: Vector3, normal: Vector3, color: Color3, strength: number)
	if not ready() or not near(floor, Tune.RANGE) then return end
	local found = place("Step", floor + normal * Tune.LIFT, normal)
	tint("Step", found, color)
	emit(found, "Ring", 1)
	emit(found, "Dust", math.round(roll(Tune.STEP_DUST) * strength))
	emit(found, "Pixels", math.round(roll(Tune.STEP_PIXELS) * strength))
	emit(found, "FloorShade", math.round(roll(Tune.STEP_FLOOR_SHADE) * strength))
	throw(
		bricks,
		color,
		floor,
		floor.Y,
		math.round(roll(Tune.STEP_BRICKS) * strength),
		Tune.BRICK_OUT,
		Tune.BRICK_LIFT,
		2
	)
	if strength >= Tune.CATCH_STRENGTH then crater(floor, color, Tune.CATCH_CRATER, Tune.CATCH_CRATER_HOLD) end
end

-- A stamp on `floor`: `size` 1 is the Stomp, its shock out to the Stomp's reach; a Quake's beats grow to its last.
function trexFx.Stomp(floor: Vector3, normal: Vector3, color: Color3, size: number)
	if not ready() or not near(floor, Tune.RANGE) then return end
	local more = size
	local found = placeSized("Stomp", size, floor + normal * Tune.LIFT, normal)
	tint("Stomp", found, color)
	emit(found, "Wash", 1)
	emit(found, "Bloom", 1)
	emit(found, "Core", 1)
	emit(found, "Shock", 1)
	emit(found, "Echo", 1)
	emit(found, "Pillar", math.round(roll(Tune.STOMP_PILLAR) * more))
	emit(found, "Pixels", math.round(roll(Tune.STOMP_PIXELS) * more))
	emit(found, "Flecks", math.round(roll(Tune.STOMP_FLECKS) * more))
	emit(found, "Dust", math.round(roll(Tune.STOMP_DUST) * more))
	emit(found, "FloorPixels", math.round(roll(Tune.STOMP_FLOOR_PIXELS) * more))
	emitAll(found, Tune.STOMP_ADDED, more)
	local brickCount = math.round(roll(Tune.STOMP_BRICKS) * more)
	later(Tune.BRICKS_AT, function()
		throw(bricks, color, floor, floor.Y, brickCount, Tune.BRICK_OUT, Tune.BRICK_LIFT, 5)
	end)
	later(Tune.DUST_AT, function()
		dustRing(floor, normal, color, size, Tune.STOMP_DUST_RING)
	end)
	crater(floor, color, Tune.STOMP_RADIUS * Tune.STOMP_CRATER * size, Tune.STOMP_CRATER_HOLD)
	flashLight(floor, 0.69 * size, 40 * size, 0.3)
	if size >= Tune.STOMP_BLINK then flashScreen(floor, 0.25, 0.3) end
end

-- The Rex Legs' stamp (the Tyrant set, EquipmentTricksController): the Stomp at `size` with no pool of light under it
-- (on a player's own floor, every few seconds, the pool washed the view out) and a crater of `craterRadius` studs. Its
-- Echo opens out to where the Shock stands, not past it: the boss's runs on 1.69 times as far, which on a player's
-- stomp drew rings far past what it deals.
function trexFx.WornStomp(floor: Vector3, normal: Vector3, color: Color3, size: number, craterRadius: number)
	if not ready() or not near(floor, Tune.RANGE) then return end
	local at = floor + normal * Tune.LIFT
	local found = placeSized("Stomp", size, at, normal)
	tint("Stomp", found, color)
	emit(found, "Bloom", 1)
	emit(found, "Core", 1)
	emit(found, "Shock", 1)
	emit(placeSized("Stomp", echoSize(size), at, normal), "Echo", 1)
	emit(found, "Pillar", math.round(roll(Tune.STOMP_PILLAR) * size))
	emit(found, "Pixels", math.round(roll(Tune.STOMP_PIXELS) * size))
	emit(found, "Flecks", math.round(roll(Tune.STOMP_FLECKS) * size))
	emit(found, "Dust", math.round(roll(Tune.STOMP_DUST) * size))
	emit(found, "FloorPixels", math.round(roll(Tune.STOMP_FLOOR_PIXELS) * size))
	throw(bricks, color, floor, floor.Y, math.round(roll(Tune.STOMP_BRICKS) * size), Tune.BRICK_OUT, Tune.BRICK_LIFT, 4)
	crater(floor, color, craterRadius, Tune.STOMP_CRATER_HOLD)
	flashLight(floor, 0.56 * size, 30 * size, 0.25)
end

-- A wave rolling out along the floor from `center` to `radius` at `speed`, tearing it up as it goes; `strength`
-- thins or thickens it.
function trexFx.Wave(center: Vector3, radius: number, speed: number, strength: number?)
	if isBare or not ready() or not near(center, Tune.RANGE + radius) then return end
	waves[#waves + 1] = {
		Center = center,
		Radius = 2,
		Max = radius,
		Speed = speed,
		Owed = 0,
		Strength = strength or 1,
		HasPassed = false,
		Paint = kit.Paint,
	}
end

-- A foot dragged along the floor, sliding `along`.
function trexFx.Scrape(floor: Vector3, normal: Vector3, color: Color3, along: Vector3)
	if not ready() or not near(floor, Tune.RANGE) then return end
	local ahead = Vector3.new(along.X, 0, along.Z)
	local found = place("Scrape", floor + normal * 0.4, ahead + UP * 0.35)
	tint("Scrape", found, color)
	emit(found, "Dust", roll(Tune.SCRAPE_DUST))
	emit(found, "Pixels", roll(Tune.SCRAPE_PIXELS))
	emit(found, "FloorShade", roll(Tune.SCRAPE_FLOOR_SHADE))
	emit(found, "Sparks", roll(Tune.SCRAPE_SPARKS))
	throw(bricks, color, floor, floor.Y, roll(Tune.SCRAPE_BRICKS), Tune.BRICK_OUT, Tune.BRICK_LIFT, 1.5)
end

-- ============================== Its moves ==============================

-- The bite snapping shut at `jaw`, facing `forward`, over the floor in front.
function trexFx.Bite(jaw: Vector3, forward: Vector3)
	if not ready() or not near(jaw, Tune.RANGE) then return end
	-- The spray goes ahead of the jaws; the rings lie level at them, closing like the jaws do (standing across the bite
	-- they read as a pane of glass in front of its face).
	local found = place("Bite", jaw, forward)
	emit(found, "Spray", roll(Tune.BITE_SPRAY))
	emit(found, "Flecks", roll(Tune.BITE_FLECKS))
	emitAll(found, Tune.BITE_ADDED, 1)
	local level = place("Bite", jaw)
	emit(level, "Bloom", 1)
	emit(level, "Core", 1)
	emit(level, "Snap", 1)
	-- Twice as wide as the bite's own warning.
	if not isBare then emit(place("Bite", if maw then maw.At else jaw), "Bar", 1) end
	flashLight(jaw, 0.63, 30, 0.2)

	local floor, normal, color = trexFx.FloorUnder(jaw)
	if not floor or jaw.Y - floor.Y > 8 then return end
	local under = place("BiteFloor", floor + normal * Tune.LIFT, normal)
	tint("BiteFloor", under, color)
	emit(under, "Ring", 1)
	emit(under, "Dust", roll(Tune.BITE_DUST))
	emit(under, "FloorPixels", roll(Tune.BITE_DUST))
	emit(under, "FloorShade", roll(Tune.BITE_FLOOR_SHADE))
	local brickCount = roll(Tune.BITE_BRICKS)
	later(Tune.BRICKS_AT, function()
		throw(bricks, color, floor, floor.Y, brickCount, Tune.BRICK_OUT, Tune.BRICK_LIFT, 3)
	end)
	crater(floor, color, Tune.BITE_CRATER, Tune.CATCH_CRATER_HOLD)
end

-- Its maw, two jaws of fangs biting along `forward`, opening on `at` (where the bite lands, held still while the head
-- swings down onto it) and snapping shut MAW_OPEN seconds later, on the bite: said that long before the bite lands.
function trexFx.Maw(at: Vector3, forward: Vector3)
	if not ready() or #mawPieces == 0 or not near(at, Tune.RANGE) then return end
	if #mawMovers == 0 then
		for i, piece in mawPieces do
			local mover = motorParts.Take(mawParts, piece.Template)
			if not mover then
				for _, taken in mawMovers do
					motorParts.Release(mawParts, taken)
				end
				table.clear(mawMovers)
				return
			end
			mawMovers[i] = mover
		end
	end
	local flat = Vector3.new(forward.X, 0, forward.Z)
	maw = {
		At = at,
		Forward = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis,
		OpenedAt = clock,
		Color = nil,
		Transparency = -1,
		LetGoAt = nil,
	}
end

local function ride(
	name: string,
	where: () -> (Vector3?, Vector3?),
	seconds: number,
	rates: { [string]: number },
	floorName: string?,
	floorRate: number?,
	size: number?
)
	rides[#rides + 1] = {
		Name = name,
		Where = where,
		Rates = rates,
		Owed = {},
		EndsAt = clock + seconds,
		FloorName = floorName,
		FloorRate = floorRate or 0,
		Size = size or 1,
		Paint = kit.Paint,
	}
end

-- The tail tip sweeping for `seconds`: its arc drawn in hanging pixels, the floor torn up under it where it is low.
function trexFx.Sweep(tip: () -> Vector3?, seconds: number)
	if not ready() then return end
	ride(
		"Tail",
		function()
			return tip(), nil
		end,
		seconds,
		{
			Trail = Tune.TAIL_TRAIL_RATE,
			Shade = Tune.TAIL_SHADE_RATE,
			Flecks = Tune.TAIL_FLECKS_RATE,
		},
		"TailFloor",
		Tune.TAIL_DUST_RATE
	)
end

-- Breath snorted out of `nose`, `forward` the way it blows.
function trexFx.Snort(nose: Vector3, forward: Vector3)
	if not ready() or not near(nose, Tune.RANGE) then return end
	local found = place("Snort", nose, forward - UP * 0.4)
	emit(found, "Breath", roll(Tune.SNORT_BREATH))
	emit(found, "Pixels", roll(Tune.SNORT_PIXELS))
end

-- A volley shaken off its back at `back`; `size` grows it (1, the boss's).
function trexFx.Launch(back: Vector3, size: number?)
	if not ready() or not near(back, Tune.RANGE) then return end
	local more = size or 1
	-- What is thrown is that much smaller and slower: counted by the square root, it still reads as a burst.
	local many = math.sqrt(more)
	local found = placeSized("Launch", more, back)
	emit(found, "Bloom", 1)
	emit(found, "Core", 1)
	emit(found, "Ring", 1)
	emit(found, "Pixels", math.round(roll(Tune.LAUNCH_PIXELS) * many))
	emit(found, "Bone", math.round(roll(Tune.LAUNCH_BONE) * many))
	emitAll(found, Tune.LAUNCH_ADDED, many)
	flashLight(back, 0.56 * more, 30 * more, 0.18)
end

-- A spine thrown from `from` now, landing on `to` `flight` seconds later.
function trexFx.Spine(from: Vector3, to: Vector3, flight: number)
	if not ready() or #spinePieces == 0 then return end
	local movers = table.create(#spinePieces)
	for i, piece in spinePieces do
		local mover = motorParts.Take(spineParts, piece.Template)
		if not mover then
			for _, taken in movers do
				motorParts.Release(spineParts, taken)
			end
			return
		end
		movers[i] = mover
	end
	spines[#spines + 1] = {
		Movers = movers,
		From = from,
		To = to,
		LaunchedAt = clock,
		Flight = math.max(flight, 0.05),
		LandedAt = 0,
		LetGoAt = nil,
		Stuck = CFrame.identity,
		Roll = random:NextNumber(0, math.pi * 2),
	}
end

-- The floor at `floor` taking its weight as it sinks, each heave `size` of the last.
function trexFx.Sink(floor: Vector3, normal: Vector3, color: Color3, size: number)
	if not ready() or not near(floor, Tune.RANGE) then return end
	local found = place("Sink", floor + normal * Tune.LIFT, normal)
	tint("Sink", found, color)
	emit(found, "Wash", 1)
	emit(found, "Ring", 1)
	emit(found, "Well", roll(Tune.SINK_WELL))
	emit(found, "Dust", roll(Tune.SINK_DUST))
	emit(found, "FloorPixels", roll(Tune.SINK_FLOOR_PIXELS))
	emit(found, "FloorShade", roll(Tune.SINK_FLOOR_SHADE))
	throw(bricks, color, floor, floor.Y, roll(Tune.SINK_BRICKS), Tune.BRICK_OUT, Tune.BRICK_LIFT, 6)
	crater(floor, color, Tune.SINK_CRATER * size, Tune.SINK_CRATER_HOLD)
end

-- One step of the crack it runs under the floor, running `along`: the floor glowing through, and pushed up either
-- side of it.
function trexFx.Crack(floor: Vector3, normal: Vector3, color: Color3, along: Vector3)
	if not ready() or not near(floor, Tune.RANGE) then return end
	local found = place("Crack", floor + normal * 0.06, normal)
	tint("Crack", found, color)
	emit(found, "Glow", 1)
	emit(found, "Rise", roll(Tune.CRACK_RISE))
	emit(found, "Dust", 1)
	if random:NextNumber() < Tune.CRACK_BRICK_CHANCE then
		throw(bricks, color, floor, floor.Y, 1, Tune.BRICK_OUT, Tune.BRICK_LIFT, 0.5)
	end
	if #rubble == 0 or not near(floor, Tune.SLAB_RANGE) then return end
	local side = along:Cross(normal)
	side = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis
	for _, sign in { -1, 1 } do
		if random:NextNumber() > Tune.CRACK_SLAB_CHANCE then continue end
		local out = side * sign
		brokenFloor.Push(
			slabs,
			rubble[random:NextInteger(1, math.min(2, #rubble))],
			color,
			floor + out * Tune.CRACK_SLAB_OUT * random:NextNumber(0.8, 1.3),
			floor + normal,
			0,
			Tune.CRACK_SLAB_HOLD
		)
	end
end

-- The head of the crack shouldering through the floor at `floor`, running `along`: called every few steps of it.
function trexFx.Burrow(floor: Vector3, normal: Vector3, color: Color3, along: Vector3)
	if not ready() or not near(floor, Tune.RANGE) then return end
	local found = place("Sink", floor + normal * Tune.LIFT, normal)
	tint("Sink", found, color)
	emit(found, "Well", roll(Tune.BURROW_WELL))
	emit(found, "Dust", roll(Tune.BURROW_DUST))
	flashLight(floor, Tune.BURROW_LIGHT, Tune.BURROW_LIGHT_RANGE, Tune.BURROW_LIGHT_SECONDS)

	if #bricks > 0 then
		local side = along:Cross(normal)
		side = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis
		local count = thrownPieces.Allowed(pieces, roll(Tune.BURROW_BRICKS), (floor - cameraPosition).Magnitude)
		for _ = 1, count do
			local out = (side * (if random:NextNumber() < 0.5 then -1 else 1) + along * between(Tune.BURROW_FORWARD)).Unit
			thrownPieces.Throw(
				pieces,
				bricks[random:NextInteger(1, #bricks)],
				color,
				floor + UP * 0.6,
				out * between(Tune.BURROW_OUT) + UP * between(Tune.BURROW_LIFT),
				floor.Y
			)
		end
	end

	-- Leaning back over the head, the floor it is pushing.
	if #rubble == 0 or not near(floor, Tune.SLAB_RANGE) then return end
	brokenFloor.Push(
		slabs,
		rubble[random:NextInteger(1, #rubble)],
		color,
		floor + along * Tune.BURROW_AHEAD,
		floor + normal * 2,
		0,
		Tune.BURROW_SLAB_HOLD
	)
end

-- Runs `run` (a Stomp, a Rise) with the floor it breaks up as `asked` has it: a scene's lens would lose his feet behind
-- the fight's own slabs.
function trexFx.WithCrater(asked: TCrater?, run: () -> ())
	craterAsked = asked
	run()
	craterAsked = nil
end

-- Bursting up through `floor`.
function trexFx.Rise(floor: Vector3, normal: Vector3, color: Color3)
	if not ready() or not near(floor, Tune.RANGE) then return end
	local found = place("Rise", floor + normal * Tune.LIFT, normal)
	tint("Rise", found, color)
	emit(found, "Wash", 1)
	emit(found, "Bloom", 1)
	emit(found, "Core", 1)
	emit(found, "Shock", 1)
	emit(found, "Echo", 1)
	emit(found, "Pillar", roll(Tune.RISE_PILLAR))
	emit(found, "Pixels", roll(Tune.RISE_PIXELS))
	emit(found, "Flecks", roll(Tune.RISE_FLECKS))
	emit(found, "Bone", roll(Tune.RISE_BONE))
	emit(found, "Dust", roll(Tune.RISE_DUST))
	emit(found, "FloorPixels", roll(Tune.RISE_FLOOR_PIXELS))
	emitAll(found, Tune.RISE_ADDED, 1)
	local brickCount, boneCount = roll(Tune.RISE_BRICKS), roll(Tune.RISE_BONES)
	later(Tune.BRICKS_AT, function()
		throw(bricks, color, floor, floor.Y, brickCount, Tune.BRICK_OUT, Tune.BONE_LIFT, 7)
		throw(boneBricks, nil, floor, floor.Y, boneCount, Tune.BONE_OUT, Tune.BONE_LIFT, 4)
	end)
	later(Tune.DUST_AT, function()
		dustRing(floor, normal, color, Tune.RISE_DUST_SIZE, Tune.RISE_DUST_RING)
	end)
	crater(floor, color, if isBare then Tune.RISE_CRATER_BARE else Tune.RISE_CRATER, Tune.RISE_CRATER_HOLD)
	flashLight(floor, 0.74, 50, 0.4)
	flashScreen(floor, 0.3, 0.35)
	trexFx.Wave(floor, 26, 45, 0.8)
end

-- Its bones knocking back together at `chest`; `size` grows it (1, the boss's: a worn piece's is smaller).
function trexFx.Rattle(chest: Vector3, size: number?)
	if not ready() or not near(chest, Tune.RANGE) then return end
	local more = size or 1
	-- What is thrown is that much smaller and slower: counted by the square root, it still reads as a burst.
	local many = math.sqrt(more)
	local found = placeSized("Rattle", more, chest)
	emit(found, "Ring", 1)
	emit(found, "Bone", math.round(roll(Tune.RATTLE_BONE) * many))
	emit(found, "Pixels", math.round(roll(Tune.RATTLE_PIXELS) * many))
	emit(found, "Shade", math.round(roll(Tune.RATTLE_SHADE) * many))
end

-- The roar for `seconds`: rings of its sound and breath out of the jaws (`mouth` says where they are and which way
-- they face), the ground under it struck once at `floor` and a wave rolled out to `reach`. `size` grows it (1, the
-- boss's: a worn skull's is smaller, its floor ring still drawn out to `reach`), `floorSize` what it strikes on the
-- floor (`size` without one).
function trexFx.Roar(
	mouth: () -> (Vector3?, Vector3?),
	seconds: number,
	floor: Vector3?,
	color: Color3?,
	reach: number,
	size: number?,
	floorSize: number?
)
	if not ready() then return end
	local more = size or 1
	-- Its waves are square frames as tall as he is that cut the floor as they go: none while the kit is bare.
	local nextWave = if isBare then math.huge else 0
	ride(
		"Roar",
		function()
			local at, forward = mouth()
			if at and forward and clock >= nextWave then
				nextWave = clock + Tune.ROAR_WAVE_SECONDS
				emit(placeSized("Roar", more, at, forward), "Wave", 1)
			end
			return at, forward
		end,
		seconds,
		{ Breath = Tune.ROAR_BREATH_RATE, Flecks = Tune.ROAR_FLECKS_RATE, Steam = Tune.ROAR_STEAM_RATE },
		nil,
		nil,
		more
	)
	if floor then trexFx.RoarFloor(floor, color, reach, size, floorSize) end
end

-- What a roar strikes on the `floor` under it, nothing out of the jaws (Roar says what each of these is).
function trexFx.RoarFloor(floor: Vector3, color: Color3?, reach: number, size: number?, floorSize: number?)
	if not ready() then return end
	local more = size or 1
	local ground = floorSize or more
	local found = placeSized("RoarFloor", ground, floor + UP * Tune.LIFT)
	tint("RoarFloor", found, color or WHITE)
	emit(found, "Wash", 1)
	emit(found, "Under", 1)
	emit(found, "Shock", 1)
	-- Worn (a `size`), its echo ends where its shock stands, as the worn stomp's: the boss's runs on past its reach.
	local echo = if size then placeSized("RoarFloor", echoSize(ground), floor + UP * Tune.LIFT) else found
	emit(echo, "Echo", 1)
	emit(found, "Dust", math.round(roll(Tune.ROAR_DUST) * more))
	flashLight(floor, 0.79 * more, 60 * more, 0.6)
	flashScreen(floor, 0.2 * more, 0.45)
	trexFx.Wave(floor, reach, 55, more)
end

-- ============================== Its hunt ==============================

-- Its eye sockets burning while it stares, for as long as `eyes` answers where both are and how bright (0 out, 1 the
-- stare, more as it flares); answering nil lets go, and the light eases out where it was. A socket on the move leaves
-- a streak of its light, and embers rise off it.
function trexFx.Glare(eyes: () -> (Vector3?, Vector3?, number))
	if not ready() or #glareLayers < 2 then return end
	local held = glare
	if held then held.IsLetGo = true end
	glare = { Eyes = eyes, IsLetGo = false, Strength = 0, Was = {}, TrailOwed = { 0, 0 }, EmberOwed = 0 }
end

-- The stare locking on at both sockets: a white-hot heart and a bar of light across each eye, and a light on the
-- skull round them.
function trexFx.Glint(left: Vector3, right: Vector3)
	if not ready() or not hasHunt.Glint or not near(left, Tune.RANGE) then return end
	for _, at in { left, right } do
		local found = place("Glint", at)
		emit(found, "Core", 1)
		emit(found, "Bar", 1)
		emit(found, "Pixels", roll(Tune.GLINT_PIXELS))
	end
	flashLight((left + right) / 2 - UP * 3, 0.56, 21, 0.35)
end

-- The Rex Legs' stomp coming back (EquipmentTricksController): the stare's glint at each of `points` (the claws) at
-- `size`, its pixels counted by the size's square root.
function trexFx.WornGlint(points: { Vector3 }, size: number)
	local first = points[1]
	if not first or not ready() or not hasHunt.Glint or not near(first, Tune.RANGE) then return end
	local count = math.max(math.round(roll(Tune.GLINT_PIXELS) * math.sqrt(size)), 1)
	for _, at in points do
		local found = placeSized("Glint", size, at)
		emit(found, "Core", 1)
		emit(found, "Bar", 1)
		emit(found, "Pixels", count)
	end
end

-- A fresh copy of the kit's `layer` emitter in `name` (unparented), for a piece of equipment to keep lit on itself; nil
-- while the kit is not in the place.
function trexFx.Emitter(name: string, layer: string): ParticleEmitter?
	if not ready() then return nil end
	local found = templates
	local template = if found then found:FindFirstChild(name) else nil
	local emitter = if template then template:FindFirstChild(layer) else nil
	if not emitter or not emitter:IsA("ParticleEmitter") then return nil end
	local made = emitter:Clone()
	fxPaint.Apply(made, kit.Paint)
	return made
end

-- `color` (one of a worn piece's own, a shield bubble's) in `glow`'s family instead of the crystal's green.
function trexFx.PaintedColor(color: Color3, glow: Color3?): Color3
	return fxPaint.Color(color, fxPaint.Of(KEY, glow))
end

-- Recolours `emitters` kept lit on a worn piece (Emitter's copies) to `glow`'s family (nil: as authored); written only
-- when it changes.
function trexFx.PaintEmitters(emitters: { ParticleEmitter }, glow: Color3?)
	local paint = fxPaint.Of(KEY, glow)
	for _, emitter in emitters do
		fxPaint.Apply(emitter, paint)
	end
end

-- Runs `run` (calls of this kit's, for a worn piece's trick) with its effects in `color`'s family instead of the
-- crystal's green (nil: as authored), what runs on after it (a breath, a wave, a beat) too. The boss's never are.
function trexFx.Painted(color: Color3?, run: () -> ())
	kitLayers.Painted(kit, fxPaint.Of(KEY, color), run)
end

-- Its teeth shutting at `at`, `forward` out of the jaws.
function trexFx.Click(at: Vector3, forward: Vector3)
	if not ready() or not hasHunt.Click or not near(at, Tune.RANGE) then return end
	local found = place("Click", at, forward)
	emit(found, "Core", 1)
	emit(found, "Bar", 1)
	emit(found, "Bone", roll(Tune.CLICK_BONE))
end

-- Dust and bone shaken off its neck at `points` as it swings `along`, `size` 1 the hardest.
function trexFx.Shake(points: { Vector3 }, along: Vector3, size: number)
	if not ready() or not hasHunt.Shake or #points == 0 or #bricks == 0 or not near(points[1], Tune.RANGE) then
		return
	end
	local way = if along.Magnitude > 1e-3 then along.Unit else UP
	local floorY = thrownPieces.FloorUnder(points[1], floorParams)
	for _, bonePoint in points do
		local at = bonePoint + (way + UP) * Tune.SHAKE_OUT_OF
		local found = place("Shake", at, way + UP * 0.3)
		emit(found, "Powder", math.round(roll(Tune.SHAKE_DUST) * size))
		emit(found, "Bone", math.round(roll(Tune.SHAKE_BONE) * size))
		local count = math.round(roll(Tune.SHAKE_BRICKS) * size)
		for _ = 1, thrownPieces.Allowed(pieces, count, (at - cameraPosition).Magnitude) do
			thrownPieces.Throw(
				pieces,
				bricks[random:NextInteger(1, #bricks)],
				Tune.BONE,
				at + random:NextUnitVector() * 0.6,
				way * between(Tune.SHAKE_OUT) + UP * between(Tune.SHAKE_LIFT) + random:NextUnitVector() * 3,
				floorY
			)
		end
	end
end

-- A breath in for `seconds`: the floor's dust and pixels, air and motes of its green pulled into the jaws (`mouth` says
-- where they are and which way they face), a ring closing in on the `floor` under them, in its `color`.
function trexFx.Inhale(mouth: () -> (Vector3?, Vector3?), seconds: number, floor: Vector3?, color: Color3)
	if not ready() or not hasHunt.Inhale then return end
	inhale = {
		Mouth = mouth,
		Color = color,
		StartedAt = clock,
		Seconds = seconds,
		Floor = floor,
		Was = nil,
		Owed = {},
		-- Drawn over its whole time, after the call it was asked in: bare is settled now.
		Rings = if isBare then #Tune.INHALE_RINGS else 0,
		Paint = kit.Paint,
	}
end

-- ============================== Its shield and guards ==============================

-- A shield burst's layers turned to `color`'s hue (nil: as authored), each keeping its own lightness. Written only when
-- it changes: the T-Rex's and a spider's shields never stand at once.
local function tintShield(found: TLayers, color: Color3?)
	local hue = if color then (color:ToHSV()) else -1
	for _, emitter in found.Emitters do
		if (turnedHue[emitter] or -1) == hue then continue end
		local authored = authoredColors[emitter] or emitter.Color
		authoredColors[emitter] = authored
		turnedHue[emitter] = hue
		if not color then
			emitter.Color = authored
			continue
		end
		local keys = table.create(#authored.Keypoints)
		for i, key in authored.Keypoints do
			local _, saturation, value = key.Value:ToHSV()
			local shade = Color3.fromHSV(hue, math.min(saturation * Tune.SHIELD_SATURATION, 1), value)
			keys[i] = ColorSequenceKeypoint.new(key.Time, shade)
		end
		emitter.Color = ColorSequence.new(keys)
	end
end

-- The shield's rise round `center`, in `color` (nil: the kit's green); `size` grows it (1, the boss's bubble).
function trexFx.ShieldUp(center: Vector3, color: Color3?, size: number?)
	if not ready() or not near(center, Tune.RANGE) then return end
	local more = size or 1
	-- What is thrown is that much smaller and slower: counted by the square root, it still reads as a burst.
	local many = math.sqrt(more)
	local found = placeSized("ShieldUp", more, center)
	tintShield(found, color)
	emit(found, "Bloom", 1)
	emit(found, "Core", 1)
	emit(found, "Ring", 1)
	emit(found, "Pixels", math.round(roll(Tune.SHIELD_UP_PIXELS) * many))
	flashLight(center, 0.74 * more, 50 * more, 0.4, color)
end

-- A blow on the bubble round `center` (`radius` across half), on the side facing `from`, in `color` (nil: green);
-- `size` grows it (1, the boss's).
function trexFx.ShieldHit(center: Vector3, radius: number, from: Vector3, color: Color3?, size: number?)
	if not ready() or not near(center, Tune.RANGE) then return end
	local more = size or 1
	-- What is thrown is that much smaller and slower: counted by the square root, it still reads as a burst.
	local many = math.sqrt(more)
	local out = from - center
	out = if out.Magnitude > 1e-3 then out.Unit else UP
	out = (out + random:NextUnitVector() * 0.25).Unit
	local found = placeSized("ShieldHit", more, center + out * radius, out)
	tintShield(found, color)
	emit(found, "Core", 1)
	emit(found, "Ring", 1)
	emit(found, "Pixels", math.round(roll(Tune.SHIELD_HIT_PIXELS) * many))
end

-- The bubble shattering round `center`, in `color` (nil: the kit's green); `size` grows it (1, the boss's bubble: a
-- worn plate's is smaller, its shards thrown slower).
function trexFx.ShieldBreak(center: Vector3, radius: number, color: Color3?, size: number?)
	if not ready() or not near(center, Tune.RANGE) then return end
	local more = size or 1
	-- What is thrown is that much smaller and slower: counted by the square root, it still reads as a burst.
	local many = math.sqrt(more)
	local found = placeSized("ShieldBreak", more, center)
	tintShield(found, color)
	emit(found, "Bloom", 1)
	emit(found, "Core", 1)
	emit(found, "Ring", 1)
	emit(found, "Pixels", math.round(roll(Tune.BREAK_PIXELS) * many))
	emit(found, "Flecks", math.round(roll(Tune.BREAK_FLECKS) * many))
	emitAll(found, Tune.BREAK_ADDED, many)
	local floorY = thrownPieces.FloorUnder(center, floorParams)
	local shards = math.round(roll(Tune.BREAK_SHARDS) * many)
	for _ = 1, thrownPieces.Allowed(pieces, shards, (center - cameraPosition).Magnitude) do
		if #shardBricks == 0 then break end
		local out = random:NextUnitVector()
		local shard = shardBricks[random:NextInteger(1, #shardBricks)]
		-- Always a colour: a pooled shard keeps the last one it was thrown in.
		thrownPieces.Throw(
			pieces,
			shard,
			color or fxPaint.Color(shard.Color, kit.Paint),
			center + out * radius * 0.85,
			(out * random:NextNumber(14, 30) + UP * random:NextNumber(10, 26)) * many,
			floorY
		)
	end
	flashLight(center, 0.8 * more, 60 * more, 0.45, color)
	flashScreen(center, 0.3 * more, 0.35, if color then color:Lerp(WHITE, 0.85) else nil)
end

-- One frame of the bubble standing round `center` on `floor`: motes welling up round its foot, a glint now and then.
function trexFx.ShieldRim(floor: Vector3, radius: number, dt: number)
	if not ready() or not near(floor, Tune.RANGE) then return end
	rimOwed += Tune.RIM_RATE * dt
	local count = math.floor(rimOwed)
	rimOwed -= count
	for _ = 1, count do
		local turn = random:NextNumber(0, math.pi * 2)
		local at = floor + Vector3.new(math.cos(turn), 0, math.sin(turn)) * radius * 0.92
		emit(place("ShieldRim", at), "Mote", 1)
	end
	if clock < nextRimGlint then return end
	nextRimGlint = clock + Tune.RIM_GLINT_SECONDS
	local turn = random:NextNumber(0, math.pi * 2)
	local glintAt = floor + Vector3.new(math.cos(turn), 0.1, math.sin(turn)) * radius * 0.9
	emit(place("ShieldRim", glintAt), "Glint", 1)
end

-- One frame of a guard's beam from `from` to `to`: motes flowing along it into the boss. `phase` is the beam's own
-- (0 to 1), carried by the caller so beams do not pulse together.
function trexFx.BeamFlow(from: Vector3, to: Vector3, phase: number, dt: number, owed: number): number
	if not ready() or not near(to, Tune.RANGE) then return owed end
	owed += Tune.BEAM_RATE * dt
	local count = math.floor(owed)
	for i = 1, count do
		local u = (phase * Tune.BEAM_FLOW + i / math.max(count, 1) * 0.12 + random:NextNumber() * 0.9) % 1
		emit(place("Beam", from:Lerp(to, u)), "Mote", 1)
	end
	return owed - count
end

-- Its boss is dead: what is left of its moves lets go where it is. What rides its body stops pouring out (what is out
-- lives out its life), the maw fades holding its bite, and a spine in the air fades on its way, as its warning is
-- taken back (EnemyAttacksService). Landed things (a spine stuck in the floor, a wave rolling) run on. Kit-wide: one
-- boss at a time, as with the maw.
function trexFx.LetGo()
	for _, entry in rides do
		entry.EndsAt = math.min(entry.EndsAt, clock)
	end
	for _, entry in trails do
		entry.EndsAt = math.min(entry.EndsAt, clock)
	end
	table.clear(swallows)
	if drool then drool.IsOver = true end
	local open = maw
	if open and not open.LetGoAt then open.LetGoAt = clock end
	for _, spine in spines do
		if spine.LandedAt == 0 and not spine.LetGoAt then spine.LetGoAt = clock end
	end
end

-- Spines still in the air (the debug readout's): a stuck one is no longer a projectile.
function trexFx.SpinesInAir(): number
	local count = 0
	for _, spine in spines do
		if spine.LandedAt == 0 then
			count += 1
		end
	end
	return count
end

-- A guard falling breaks its beam at `at`.
function trexFx.Snap(at: Vector3)
	if not ready() or not near(at, Tune.RANGE) then return end
	local found = place("Snap", at)
	emit(found, "Bloom", 1)
	emit(found, "Core", 1)
	emit(found, "Ring", 1)
	emit(found, "Pixels", roll(Tune.SNAP_PIXELS))
	emit(found, "Bone", roll(Tune.SNAP_BONE))
	emitAll(found, Tune.SNAP_ADDED, 1)
	throw(
		boneBricks,
		nil,
		at,
		thrownPieces.FloorUnder(at, floorParams),
		roll(Tune.SNAP_BONES),
		Tune.BRICK_OUT,
		Tune.BRICK_LIFT,
		1
	)
end

-- ============================== Its meal ==============================
-- A player killed while it is up, finished in a scene (BossController's Execution). What comes off the player is
-- the player's own colour, as pixels and stud bricks; the escape's fire is the player's, not its green.

local function newStrand(isSpan: boolean, anchor: number): TStrand
	return {
		Links = {},
		IsSpan = isSpan,
		Anchor = anchor,
		State = "Rest",
		ChangedAt = clock,
		-- Staggered, so they do not all let go together.
		NextAt = clock + random:NextNumber(0, Tune.DROOL_REST.Max),
		Seconds = 1,
		Reach = 1,
		End = Vector3.zero,
	}
end

-- It drools while it waits to eat: strings of spit hanging off its jaw that stretch, let a drop go and whip back,
-- strings between its teeth that thin and part as the jaw opens, a wet spot where each drop lands, and its breath
-- hanging in its open jaws. Until `jaws` (its Head and Jaw bones' frames) answers nil; what hangs then lets go.
-- `landed` hears of each drop reaching the floor.
function trexFx.Drool(jaws: () -> (CFrame?, CFrame?), landed: ((at: Vector3) -> ())?)
	if not ready() or not hasMeal then return end
	local running = drool
	if running then
		running.Jaws = jaws
		running.Landed = landed
		running.IsOver = false
		return
	end

	local strands = {}
	for index in Tune.DROOL_HANG do
		strands[#strands + 1] = newStrand(false, index)
	end
	for index in Tune.DROOL_SPANS do
		strands[#strands + 1] = newStrand(true, index)
	end
	drool = { Jaws = jaws, Strands = strands, BreathOwed = 0, DripOwed = 0, IsOver = false, Landed = landed }
end

-- Its wait is over: every string lets its drop go and whips back, and nothing new is drawn.
function trexFx.DroolOver()
	if drool then drool.IsOver = true end
end

-- A player's body hitting `floor`: `size` 1 is one landing on their feet. With `body` (its colour) it landed hard
-- enough to shed some of itself.
function trexFx.Dropped(floor: Vector3, normal: Vector3, color: Color3, size: number, body: Color3?)
	if not ready() or not hasMeal or not near(floor, Tune.RANGE) then return end
	local found = placeSized("Thud", size, floor + normal * Tune.LIFT, normal)
	tint("Thud", found, color)
	emit(found, "Ring", 1)
	emit(found, "Dust", math.round(roll(Tune.THUD_DUST) * size))
	emit(found, "FloorPixels", math.round(roll(Tune.THUD_FLOOR_PIXELS) * size))
	if not body then return end
	tintBody(found, body)
	emit(found, "BodyPixels", math.round(roll(Tune.THUD_BODY_PIXELS) * size))
end

-- The floor kicking under the body (`body` coloured) its stamp throws into the air, going up after it.
function trexFx.Tossed(floor: Vector3, normal: Vector3, color: Color3, body: Color3)
	if not ready() or not hasMeal or not near(floor, Tune.RANGE) then return end
	local found = place("Heave", floor + normal * Tune.LIFT, normal)
	tint("Heave", found, color)
	tintBody(found, body)
	emit(found, "Dust", roll(Tune.HEAVE_DUST))
	emit(found, "FloorPixels", roll(Tune.HEAVE_FLOOR_PIXELS))
	emit(found, "BodyPixels", roll(Tune.HEAVE_BODY_PIXELS))
	throw(bricks, color, floor, floor.Y, roll(Tune.HEAVE_BRICKS), Tune.HEAVE_OUT, Tune.HEAVE_LIFT, 1.5)
end

local function trail(
	name: string,
	layers: { string },
	where: () -> Vector3?,
	seconds: number,
	body: Color3,
	isBehind: boolean,
	hasBricks: boolean
)
	trails[#trails + 1] = {
		Name = name,
		Where = where,
		Layers = layers,
		Body = body,
		EndsAt = clock + seconds,
		IsBehind = isBehind,
		HasBricks = hasBricks,
		Was = nil,
		Owed = 0,
		BrickAt = 0,
	}
end

local CRUMB_LAYERS = { "BodyPixels", "Spit" }
local SINGE_LAYERS = { "Puff", "Ember", "BodyPixels" }

-- A body (`body` coloured) shaken in its jaws for `seconds`, or until `mouth` answers nil: bits of it and spit flung
-- off along every swing, the faster the more, and a brick of it now and then.
function trexFx.Worry(mouth: () -> Vector3?, seconds: number, body: Color3)
	if not ready() or not hasMeal then return end
	trail("Crumbs", CRUMB_LAYERS, mouth, seconds, body, false, true)
end

-- A body (`color`) thrown through the air for `seconds`, or until `body` answers nil: what it leaves behind it.
function trexFx.Flung(body: () -> Vector3?, seconds: number, color: Color3)
	if not ready() or not hasMeal then return end
	trail("Crumbs", CRUMB_LAYERS, body, seconds, color, true, false)
end

-- Its jaws shut on a body (`body` coloured) at `at`, facing `forward`: `size` 1 is a bite of the meal.
function trexFx.Chomp(at: Vector3, forward: Vector3, body: Color3, size: number)
	if not ready() or not hasMeal or not near(at, Tune.RANGE) then return end
	local found = placeSized("Chomp", size, at, forward)
	tintBody(found, body)
	emit(found, "Bloom", 1)
	emit(found, "Core", 1)
	emit(found, "Bone", math.round(roll(Tune.CHOMP_BONE) * size))
	emit(found, "BodyPixels", math.round(roll(Tune.CHOMP_BODY_PIXELS) * size))
	emit(found, "Spit", math.round(roll(Tune.CHOMP_SPIT) * size))
	emit(found, "Pixels", math.round(roll(Tune.CHOMP_PIXELS) * size))
	throw(
		bricks,
		body,
		at,
		thrownPieces.FloorUnder(at, floorParams),
		math.round(roll(Tune.CHOMP_BRICKS) * size),
		Tune.CHOMP_OUT,
		Tune.CHOMP_LIFT,
		0.8
	)
	if size >= Tune.CHOMP_LIGHT then flashLight(at, 0.56, 26, 0.25) end
end

-- Its meal going down and mending it: a lump of its light run down its neck over `seconds` (`along` answers where,
-- 0 its jaws and 1 its ribs), knocking a knot of light out of each vertebra, its ribs swelling with it, then every
-- spike of its back (`back`, from the neck to the tail) lighting in turn.
function trexFx.Swallow(along: (share: number) -> Vector3?, seconds: number, back: () -> { Vector3 }?)
	if not ready() or not hasMeal then return end
	swallows[#swallows + 1] = {
		Along = along,
		Back = back,
		Seconds = math.max(seconds, 0.01),
		Age = 0,
		Knots = 0,
		Owed = {},
		IsDown = false,
		Mended = 0,
	}
end

-- The bricks of its meal coughed back out of `mouth`, facing `forward`, on a wet breath.
function trexFx.Hack(mouth: Vector3, forward: Vector3)
	if not ready() or not hasMeal or not near(mouth, Tune.RANGE) then return end
	local found = place("Hack", mouth, forward - UP * 0.3)
	emit(found, "Breath", roll(Tune.HACK_BREATH))
	emit(found, "Spit", roll(Tune.HACK_SPIT))
	emit(found, "Bone", roll(Tune.HACK_BONE))
end

-- The player landing braced in its jaws at `mouth`: teeth and spit jarred loose.
function trexFx.Brace(mouth: Vector3, forward: Vector3)
	if not ready() or not hasMeal or not near(mouth, Tune.RANGE) then return end
	local found = place("Brace", mouth, forward)
	emit(found, "Core", 1)
	emit(found, "Flecks", roll(Tune.BRACE_FLECKS))
	emit(found, "Bone", roll(Tune.BRACE_BONE))
	emit(found, "Spit", roll(Tune.BRACE_SPIT))
end

-- Its jaw hinge grinding while the player holds the jaws open, for `seconds` or until `hinge` answers nil.
function trexFx.Strain(hinge: () -> (Vector3?, Vector3?), seconds: number)
	if not ready() or not hasMeal then return end
	ride("Strain", hinge, seconds, Tune.STRAIN_RATES)
end

-- The explosives' fuse catching at `at`, then burning for `seconds`, or until `tip` (the fuse's end) answers nil.
function trexFx.Fuse(tip: () -> (Vector3?, Vector3?), seconds: number)
	if not ready() or not hasMeal then return end
	local at = tip()
	if at and near(at, Tune.RANGE) then
		local found = place("Fuse", at)
		emit(found, "Lit", 1)
		emit(found, "Sparks", roll(Tune.FUSE_LIT))
	end
	ride("Fuse", tip, seconds, Tune.FUSE_RATES)
end

-- The explosives about to go off in its `chest`: a light swelling in its ribs for the blink before they do.
function trexFx.Primed(chest: Vector3)
	if not ready() or not hasMeal or not near(chest, Tune.RANGE) then return end
	emit(place("Blast", chest), "Swell", 1)
end

-- The explosives going off in its `chest`: fire, smoke and chips of its ribs thrown all round, its own light knocked
-- out of it, the floor under it shaken, and the blast finding its way out of its skull through `vents` (its jaws
-- and each eye socket: where, the way out, and how much of the jaws' share).
function trexFx.Blast(chest: Vector3, vents: { TVent })
	if not ready() or not hasMeal or not near(chest, Tune.RANGE) then return end
	local found = place("Blast", chest)
	emit(found, "Bloom", 1)
	emit(found, "Flash", 1)
	emit(found, "Core", 1)
	emit(found, "Sparks", roll(Tune.BLAST_SPARKS))
	emit(found, "Ball", roll(Tune.BLAST_BALL))
	emit(found, "Fire", roll(Tune.BLAST_FIRE))
	emit(found, "Embers", roll(Tune.BLAST_EMBERS))
	emit(found, "Green", roll(Tune.BLAST_GREEN))
	emit(found, "Bone", roll(Tune.BLAST_BONE))
	emit(found, "Smoke", roll(Tune.BLAST_SMOKE))
	emitAll(found, Tune.BLAST_ADDED, 1)
	-- A small light and no screen blink: with its fire and its bloom, a bigger one whited the whole view out, twice.
	flashLight(chest, 0.45, 34, 0.45, Tune.FIRE_LIGHT)

	local floor, normal, color = trexFx.FloorUnder(chest)
	throw(
		boneBricks,
		nil,
		chest,
		if floor then floor.Y else chest.Y,
		roll(Tune.BLAST_BONES),
		Tune.BONE_OUT,
		Tune.BONE_LIFT,
		2
	)
	if floor and chest.Y - floor.Y <= Tune.BLAST_FLOOR then
		local under = place("BlastFloor", floor + normal * Tune.LIFT, normal)
		tint("BlastFloor", under, color)
		emit(under, "Ring", 1)
		emit(under, "Scorch", 1)
		emit(under, "Dust", roll(Tune.BLAST_DUST))
		emit(under, "FloorPixels", roll(Tune.BLAST_FLOOR_PIXELS))
		emit(under, "FloorShade", roll(Tune.BLAST_FLOOR_SHADE))
	end

	for _, vent in vents do
		local jet = place("Jet", vent.At, vent.Out)
		emit(jet, "Fire", math.round(roll(Tune.JET_FIRE) * vent.Share))
		emit(jet, "Smoke", math.round(roll(Tune.JET_SMOKE) * vent.Share))
	end
end

-- Smoke out of it after the blast, for `seconds` or until `where` answers nil: `strength` 1 is its jaws'.
function trexFx.Smoulder(where: () -> (Vector3?, Vector3?), seconds: number, strength: number)
	if not ready() or not hasMeal then return end
	local rates = {}
	for layer, rate in Tune.SMOULDER_RATES do
		rates[layer] = rate * strength
	end
	ride("Smoulder", where, seconds, rates)
end

-- Fire roaring out of it for `seconds`, or until `where` (where, and the way out) answers nil: `strength` 1 is its
-- jaws'.
function trexFx.Flame(where: () -> (Vector3?, Vector3?), seconds: number, strength: number)
	if not ready() or not hasMeal then return end
	local rates = {}
	for layer, rate in Tune.FLAME_RATES do
		rates[layer] = rate * strength
	end
	ride("Flame", where, seconds, rates)
end

-- A ball of smoke coughed out of `mouth`, facing `forward`, a last lick of fire in it.
function trexFx.Cough(mouth: Vector3, forward: Vector3)
	if not ready() or not hasMeal or not near(mouth, Tune.RANGE) then return end
	local found = place("Cough", mouth, forward - UP * 0.2)
	emit(found, "Fire", roll(Tune.COUGH_FIRE))
	emit(found, "Puff", roll(Tune.COUGH_PUFF))
	emit(found, "Ember", roll(Tune.COUGH_EMBER))
	emit(found, "Bone", roll(Tune.COUGH_BONE))
end

-- The player (`color`) blown clear of it for `seconds`, or until `body` answers nil: smoke, embers and bits of them
-- left down their way.
function trexFx.Blown(body: () -> Vector3?, seconds: number, color: Color3)
	if not ready() or not hasMeal then return end
	trail("Singe", SINGE_LAYERS, body, seconds, color, true, false)
end

-- ============================== Its end ==============================

-- Its bones bursting off it as the killing blow lands at `chest`.
function trexFx.Shatter(chest: Vector3)
	if not ready() or not near(chest, Tune.RANGE) then return end
	trexFx.Rattle(chest)
	throw(
		boneBricks,
		nil,
		chest,
		thrownPieces.FloorUnder(chest, floorParams),
		roll(Tune.RISE_BONES),
		Tune.BONE_OUT,
		Tune.BONE_LIFT,
		3
	)
	flashScreen(chest, 0.2, 0.25)
end

-- The pile coming down on `floor` (its body's frame `body`), then its soul leaving it for `soulSeconds`.
function trexFx.Fall(floor: Vector3, normal: Vector3, color: Color3, body: CFrame, soulSeconds: number)
	if not ready() or not near(floor, Tune.RANGE) then return end
	local found = place("Fall", floor + normal * Tune.LIFT, normal)
	tint("Fall", found, color)
	emit(found, "Wash", 1)
	emit(found, "Bloom", 1)
	emit(found, "Core", 1)
	emit(found, "Shock", 1)
	emit(found, "Echo", 1)
	emit(found, "Pillar", roll(Tune.FALL_PILLAR))
	emit(found, "Pixels", roll(Tune.FALL_PIXELS))
	emit(found, "Flecks", roll(Tune.FALL_FLECKS))
	emit(found, "Bone", roll(Tune.FALL_BONE))
	emit(found, "Dust", roll(Tune.FALL_DUST))
	emit(found, "FloorPixels", roll(Tune.FALL_FLOOR_PIXELS))
	emitAll(found, Tune.FALL_ADDED, 1)
	local brickCount, boneCount = roll(Tune.FALL_BRICKS), roll(Tune.FALL_BONES)
	later(Tune.BRICKS_AT, function()
		throw(bricks, color, floor, floor.Y, brickCount, Tune.BRICK_OUT, Tune.BONE_LIFT, 10)
		throw(boneBricks, nil, floor + UP * 2, floor.Y, boneCount, Tune.BONE_OUT, Tune.BONE_LIFT, 10)
	end)
	later(Tune.DUST_AT, function()
		dustRing(floor, normal, color, Tune.FALL_DUST_SIZE, Tune.FALL_DUST_RING)
	end)
	flashLight(floor, 0.8, 70, 0.7)
	flashScreen(floor, 0.4, 0.5)
	trexFx.Wave(floor, 44, 50, 1.3)

	-- Its soul, off the length of the pile: from the hips to the tail and the skull.
	local nextGlint = 0
	ride("Soul", function()
		local along = random:NextNumber(-14, 22)
		local at = body:PointToWorldSpace(Vector3.new(random:NextNumber(-3, 3), 0, along))
		at = Vector3.new(at.X, floor.Y + random:NextNumber(0.5, 3), at.Z)
		if clock >= nextGlint then
			nextGlint = clock + Tune.SOUL_GLINT_SECONDS
			emit(place("Soul", Vector3.new(at.X, floor.Y + 0.15, at.Z)), "Glint", 1)
		end
		return at, nil
	end, soulSeconds, { Mote = Tune.SOUL_RATE })
end

-- ============================== Each frame ==============================

-- Rolls each wave on; answers where and how strong one went under `body` this frame, if one did.
local function stepWaves(dt: number, body: Vector3?): (Vector3?, number)
	-- An emitter out of the view stops ageing its particles, so what it threw in view hangs in the air (VFX.md 136): no
	-- copy is moved where it is not seen, and one the camera has left behind is cleared once its time is up.
	for copy, over in fronts do
		if clock < over then continue end
		fronts[copy] = nil
		for _, emitter in copy.Emitters do
			emitter:Clear()
		end
	end
	local camera = Workspace.CurrentCamera
	local rays = Tune.FRONT_RAYS
	local passedAt, passedStrength = nil, 0
	local was = kit.Paint
	for i = #waves, 1, -1 do
		local wave = waves[i]
		kit.Paint = wave.Paint
		wave.Radius = math.min(wave.Radius + wave.Speed * dt, wave.Max)
		if body and not wave.HasPassed then
			local flat = Vector3.new(body.X - wave.Center.X, 0, body.Z - wave.Center.Z)
			if flat.Magnitude <= wave.Radius then
				wave.HasPassed = true
				if wave.Radius < wave.Max and wave.Strength > passedStrength then
					passedAt, passedStrength = body, wave.Strength
				end
			end
		end
		wave.Owed += Tune.FRONT_RATE * wave.Strength * (wave.Radius / wave.Max + 0.3) * dt
		local count = math.min(math.floor(wave.Owed), rays)
		wave.Owed -= count
		rays -= count
		for _ = 1, count do
			local turn = random:NextNumber(0, math.pi * 2)
			local point = wave.Center + Vector3.new(math.cos(turn), 0, math.sin(turn)) * wave.Radius
			local floor, normal, color = trexFx.FloorUnder(point)
			if not floor then continue end
			local _, isSeen = camera:WorldToViewportPoint(floor)
			if isSeen then
				local found = place("Front", floor + normal * Tune.LIFT, normal)
				fronts[found] = clock + Tune.FRONT_LIFE
				tint("Front", found, color)
				emit(found, "Lick", 1)
				emit(found, "Stand", random:NextInteger(1, 2))
				emit(found, "FloorPixels", 1)
				if random:NextNumber() < Tune.FRONT_DUST_CHANCE then emit(found, "Dust", 1) end
				if random:NextNumber() < Tune.FRONT_SHADE_CHANCE then emit(found, "FloorShade", 1) end
			end
			if random:NextNumber() < Tune.FRONT_BRICK_CHANCE * wave.Strength then
				throw(bricks, color, floor, floor.Y, 1, Tune.BRICK_OUT, Tune.BRICK_LIFT, 0.5)
			end
			if #rubble > 0 and random:NextNumber() < Tune.FRONT_SLAB_CHANCE * wave.Strength then
				brokenFloor.Push(
					slabs,
					rubble[random:NextInteger(1, math.min(2, #rubble))],
					color,
					floor,
					wave.Center + UP * (wave.Radius / 3),
					0,
					Tune.FRONT_SLAB_HOLD
				)
			end
		end
		if wave.Radius < wave.Max then continue end
		waves[i] = waves[#waves]
		waves[#waves] = nil
	end
	kit.Paint = was

	return passedAt, passedStrength
end

local function stepRides(dt: number)
	local was = kit.Paint
	for i = #rides, 1, -1 do
		local entry = rides[i]
		kit.Paint = entry.Paint
		local at, forward = entry.Where()
		if at and clock < entry.EndsAt then
			local size = entry.Size
			local found = if size == 1
				then place(entry.Name, at, forward)
				else placeSized(entry.Name, size, at, forward)
			for layer, rate in entry.Rates do
				local total = (entry.Owed[layer] or 0) + rate * size * dt
				local count = math.floor(total)
				entry.Owed[layer] = total - count
				emit(found, layer, count)
			end

			local floorName = entry.FloorName
			if floorName then
				local total = (entry.Owed.Floor or 0) + entry.FloorRate * dt
				local count = math.floor(total)
				entry.Owed.Floor = total - count
				local floor, normal, color = nil, UP, WHITE
				if count > 0 then
					floor, normal, color = trexFx.FloorUnder(at)
				end
				if floor and at.Y - floor.Y <= Tune.TAIL_FLOOR then
					local floorLayers = place(floorName, floor + normal * 0.3, normal)
					tint(floorName, floorLayers, color)
					emit(floorLayers, "Dust", count)
					emit(floorLayers, "FloorPixels", count)
					emit(floorLayers, "FloorShade", math.floor(count / 2))
				end
			end
			continue
		end
		rides[i] = rides[#rides]
		rides[#rides] = nil
	end
	kit.Paint = was
end

-- Every piece of a spine to where it sits in `cframe`.
local function pose(spine: TSpine, cframe: CFrame)
	for i, mover in spine.Movers do
		mover.Joint.Transform = cframe * spinePieces[i].Offset
	end
end

local function stepSpines(now: number)
	for i = #spines, 1, -1 do
		local spine = spines[i]
		if spine.LandedAt == 0 then
			local u = math.clamp((now - spine.LaunchedAt) / spine.Flight, 0, 1)
			local arc = Tune.SPINE_ARC
			local point = spine.From:Lerp(spine.To, u) + UP * (4 * arc * u * (1 - u))
			local ahead = spine.From:Lerp(spine.To, math.min(u + 0.04, 1)) + UP * (4 * arc * (u + 0.04) * (0.96 - u))
			if (ahead - point).Magnitude > 1e-3 then
				local spin = spine.Roll + Tune.SPINE_ROLL * (now - spine.LaunchedAt)
				pose(spine, CFrame.lookAt(point, ahead) * CFrame.Angles(0, 0, spin))
			end
			local letGoAt = spine.LetGoAt
			if letGoAt then
				local faded = (now - letGoAt) / Tune.SPINE_LET_GO
				if faded < 1 then
					for k, mover in spine.Movers do
						local authored = spinePieces[k].Transparency
						mover.Part.Transparency = authored + (1 - authored) * faded
					end
					continue
				end
				for k, mover in spine.Movers do
					mover.Part.Transparency = spinePieces[k].Transparency
					motorParts.Release(spineParts, mover)
				end
				spines[i] = spines[#spines]
				spines[#spines] = nil
				continue
			end
			if u > 0 then emit(place("SpineTrail", point), "Trail", 1) end
			if u < 1 then continue end

			-- Stuck in the floor nose first, leaning the way it flew, and its circle bursts.
			spine.LandedAt = now
			local flat = Vector3.new(spine.To.X - spine.From.X, 0, spine.To.Z - spine.From.Z)
			local lean = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis
			spine.Stuck = CFrame.lookAt(spine.To + UP * 1.2, spine.To - UP * 2 + lean)
			pose(spine, spine.Stuck)
			local floor, normal, color = trexFx.FloorUnder(spine.To)
			if floor then
				local found = place("SpineLand", floor + normal * Tune.LIFT, normal)
				tint("SpineLand", found, color)
				emit(found, "Wash", 1)
				emit(found, "Core", 1)
				emit(found, "Shock", 1)
				emit(found, "Pixels", roll(Tune.SPINE_PIXELS))
				emit(found, "Dust", roll(Tune.SPINE_DUST))
				emit(found, "FloorPixels", roll(Tune.SPINE_FLOOR_PIXELS))
				emitAll(found, Tune.SPINE_ADDED, 1)
				local landed, landedNormal, landedColor = floor, normal, color
				local brickCount = roll(Tune.SPINE_BRICKS)
				later(Tune.BRICKS_AT, function()
					throw(bricks, landedColor, landed, landed.Y, brickCount, Tune.BRICK_OUT, Tune.BRICK_LIFT, 1.5)
				end)
				later(Tune.DUST_AT, function()
					dustRing(landed, landedNormal, landedColor, Tune.SPINE_DUST_SIZE, Tune.SPINE_DUST_RING)
				end)
				crater(floor, color, Tune.SPINE_CRATER, Tune.SPINE_CRATER_HOLD)
			end
			continue
		end

		-- Then it quivers where it stuck, sinks into the floor, slowly and then all at once, and goes.
		local held = now - spine.LandedAt
		if held < Tune.SPINE_STUCK then
			local u = held / Tune.SPINE_STUCK
			local quiver = Tune.SPINE_QUIVER
				* math.exp(-held * Tune.SPINE_QUIVER_DECAY)
				* math.sin(held * Tune.SPINE_QUIVER_RATE)
			pose(spine, (spine.Stuck - UP * (Tune.SPINE_SINK * u * u * u)) * CFrame.Angles(quiver, 0, 0))
			continue
		end
		for _, mover in spine.Movers do
			motorParts.Release(spineParts, mover)
		end
		spines[i] = spines[#spines]
		spines[#spines] = nil
	end
end

-- The maw's angle (degrees, the upper jaw's), how far drawn back it is, and how see-through, `age` seconds in: opening
-- wider, a cubic snap shut at MAW_OPEN thrown forward, bitten past, chewed back, then letting go as it fades.
local function mawPose(age: number): (number, number, number)
	local snapFrom = Tune.MAW_OPEN * (1 - Tune.MAW_SNAP)
	local shown = math.min(age / Tune.MAW_IN, 1)
	if age < snapFrom then
		local u = age / snapFrom
		return Tune.MAW_ANGLE * (0.45 + 0.55 * math.sin(u * math.pi / 2)), u, 1 - shown
	elseif age < Tune.MAW_OPEN then
		local u = (age - snapFrom) / (Tune.MAW_OPEN - snapFrom)
		return Tune.MAW_ANGLE * (1 - u * u * u), 1 - u * u, 0
	end
	local after = age - Tune.MAW_OPEN
	if after < Tune.MAW_LET_GO then return -Tune.MAW_PAST * math.exp(-after * 30) * math.cos(after * 45), 0, 0 end
	local letGo = after - Tune.MAW_LET_GO
	return letGo * Tune.MAW_RELEASE, 0, math.min(letGo / Tune.MAW_FADE, 1)
end

-- The maw's two jaws swung about their hinges and laid in the T-Rex's frame; put away once it has faded.
local function stepMaw()
	local open = maw
	if not open then
		if not isMawShown then return end
		isMawShown = false
		for _, mover in mawMovers do
			motorParts.Hide(mover)
		end
		return
	end
	-- Let go, it holds the pose it had and fades over MAW_FADE.
	local letGoAt = open.LetGoAt
	local age = (if letGoAt then letGoAt else clock) - open.OpenedAt
	local angle, back, fade = mawPose(age)
	if letGoAt then fade = math.max(fade, math.min((clock - letGoAt) / Tune.MAW_FADE, 1)) end
	if fade >= 1 then
		maw = nil
		return
	end
	isMawShown = true

	local forward = open.Forward
	local hinge = open.At - forward * (Tune.MAW_HINGE_BACK + Tune.MAW_LUNGE * back)
	local base = CFrame.lookAt(hinge, hinge + forward)
	local upper = base * CFrame.new(0, Tune.MAW_HINGE_GAP, 0) * CFrame.Angles(math.rad(angle), 0, 0)
	local lower = base * CFrame.new(0, -Tune.MAW_HINGE_GAP, 0) * CFrame.Angles(-math.rad(angle * Tune.MAW_LOWER), 0, 0)
	for i, piece in mawPieces do
		mawMovers[i].Joint.Transform = (if piece.IsUpper then upper else lower) * piece.Offset
	end

	local after = age - Tune.MAW_OPEN
	local color = if after >= 0 and after < Tune.MAW_FLASH then Tune.MAW_HOT else Tune.MAW_GREEN
	if color ~= open.Color or fade ~= open.Transparency then
		open.Color = color
		open.Transparency = fade
		for _, mover in mawMovers do
			mover.Part.Color = color
			mover.Part.Transparency = fade
		end
	end
end

-- One socket of the glare this frame: its light and pupil laid on it (held there from its first frame), the streak
-- along the way it moved, its embers.
local function glareSocket(entry: TGlare, i: number, at: Vector3?, shown: number, embers: number)
	local found = glareLayers[i]
	local was = entry.Was[i]
	local here = at or was
	if not here then return end
	if not was then
		found.Attachment.CFrame = CFrame.new(here)
		emit(found, "Glow", 1)
		emit(found, "Pupil", 1)
		was = here
	end

	local owed = entry.TrailOwed[i] + (here - was).Magnitude * shown / Tune.TRAIL_SPACING
	local count = math.floor(owed)
	entry.TrailOwed[i] = owed - count
	count = math.min(count, Tune.TRAIL_MAX)
	-- The streak from copies taken in turn: the socket's own is moved once a frame, onto the socket.
	for k = 1, count do
		emit(place("Glare", was:Lerp(here, k / count)), "Trail", 1)
	end

	found.Attachment.CFrame = CFrame.new(here)
	emit(found, "Ember", embers)
	found.Emitters.Glow.Brightness = shown * Tune.GLARE_GLOW
	found.Emitters.Pupil.Brightness = shown * Tune.GLARE_PUPIL
	entry.Was[i] = here
end

local function stepGlare(dt: number)
	local entry = glare
	if not entry then return end
	local left, right, strength = nil, nil, 0
	if not entry.IsLetGo then
		left, right, strength = entry.Eyes()
	end
	if left and right then
		entry.Strength = math.max(strength, 0)
	else
		-- Let go: it eases out where it was, never snapping off.
		entry.IsLetGo = true
		entry.Strength = math.max(entry.Strength - dt / Tune.GLARE_OUT, 0)
	end
	local shown = entry.Strength
	if entry.IsLetGo and shown <= 0 then
		for _, found in glareLayers do
			found.Emitters.Glow:Clear()
			found.Emitters.Pupil:Clear()
		end
		if glare == entry then glare = nil end
		return
	end

	entry.EmberOwed += Tune.EMBER_RATE * shown * dt
	local embers = math.floor(entry.EmberOwed)
	entry.EmberOwed -= embers
	glareSocket(entry, 1, left, shown, embers)
	glareSocket(entry, 2, right, shown, embers)
end

-- Where one thing breathed in starts: round the jaws at `at` (more ahead of them, along `facing`), or off the floor
-- under them; nil when every try came from nearer the camera than the jaws are.
local function inhaleSource(at: Vector3, facing: Vector3, floor: Vector3?, isOffFloor: boolean): Vector3?
	local clear = (at - cameraPosition).Magnitude * Tune.INHALE_CLEAR
	for _ = 1, 3 do
		local from: Vector3
		if isOffFloor and floor and random:NextNumber() < Tune.INHALE_FLOOR_SHARE then
			local turn = random:NextNumber(0, math.pi * 2)
			from = Vector3.new(at.X, floor.Y + 0.4, at.Z)
				+ Vector3.new(math.cos(turn), 0, math.sin(turn)) * between(Tune.INHALE_REACH)
		else
			from = at + (random:NextUnitVector() + facing * Tune.INHALE_AHEAD).Unit * between(Tune.INHALE_REACH)
			if floor and from.Y < floor.Y + 0.5 then from = Vector3.new(from.X, floor.Y + 0.5, from.Z) end
		end
		-- Neither born by the lens nor pulled past it: one square of it covered him.
		local way, toLens = at - from, cameraPosition - from
		local share = math.clamp(toLens:Dot(way) / math.max(way:Dot(way), 1e-3), 0, 1)
		local passes = (toLens - way * share).Magnitude
		if toLens.Magnitude >= clear and passes >= clear * Tune.INHALE_PASSES then return from end
	end

	return nil
end

local function stepInhale(dt: number)
	local entry = inhale
	if not entry then return end
	local at, facing = entry.Mouth()
	if not at or not facing or clock >= entry.StartedAt + entry.Seconds then
		inhale = nil
		return
	end
	local plain = kitLayers.SetPaint(kit, entry.Paint)
	local was = entry.Was or at
	entry.Was = at
	local velocity = if dt > 0 then (at - was) / dt else Vector3.zero

	local floor = entry.Floor
	if floor and hasHunt.InhaleFloor then
		local share = (clock - entry.StartedAt) / entry.Seconds
		while entry.Rings < #Tune.INHALE_RINGS and share >= Tune.INHALE_RINGS[entry.Rings + 1] do
			entry.Rings += 1
			emit(place("InhaleFloor", Vector3.new(at.X, floor.Y + Tune.LIFT, at.Z)), "Ring", 1)
		end
	end

	-- Each aimed at where the jaws will be as it dies, its speed set so it gets there then (gaining on a negative Drag).
	-- A copy each: its place, its aim and its speed are its own.
	for layer, rate in Tune.INHALE_RATES do
		local total = (entry.Owed[layer] or 0) + rate * dt
		local count = math.floor(total)
		entry.Owed[layer] = total - count
		local pull = pulls[layer]
		if not pull then continue end
		if clock + pull.Life * Tune.INHALE_LAST > entry.StartedAt + entry.Seconds then continue end
		local to = at + velocity * pull.Life * Tune.INHALE_LEAD
		local isOffFloor = layer == "Dust" or layer == "Pixels"
		for _ = 1, count do
			local from = inhaleSource(at, facing, floor, isOffFloor)
			if not from then continue end
			local way = to - from
			local distance = way.Magnitude
			local k = pull.Rate
			local found = place("Inhale", from, way)
			tint("Inhale", found, entry.Color)
			local emitter = found.Emitters[layer]
			emitter.Speed = NumberRange.new(
				if math.abs(k) < 1e-4 then distance / pull.Life else distance * k / (1 - math.exp(-k * pull.Life))
			)
			fxBudget.Emit(emitter, 1, from)
		end
	end
	kitLayers.SetPaint(kit, plain)
end

-- A string's drop let go at `from`: it falls as its template says, and lands.
local function freePiece(mover: motorParts.TMover?)
	if mover then motorParts.Release(droolParts, mover) end
end

-- A blob of spit at `at`, `size` across and `long` times that tall.
local function drawBlob(mover: motorParts.TMover?, at: Vector3, size: number, long: number)
	local mesh = if mover then mover.Mesh else nil
	if not mover or not mesh then return end
	mover.Joint.Transform = CFrame.new(at)
	mesh.Scale = Vector3.new(size, size * long, size)
end

-- A drop let go at `from`, `size` across: it falls, and lands when the fall says so.
local function letDrop(from: Vector3, size: number)
	local floor, normal = trexFx.FloorUnder(from)
	local template = beadTemplate
	if not floor or not template or not near(from, Tune.RANGE) then return end
	drops[#drops + 1] = {
		Mover = motorParts.Take(droolParts, template),
		From = from,
		Size = size,
		Floor = floor,
		Normal = normal,
		LetGoAt = clock,
		LandsAt = clock + math.sqrt(2 * math.max(from.Y - floor.Y, 0) / Tune.DROOL_FALL),
	}
end

local function restStrand(strand: TStrand)
	strand.State = "Rest"
	strand.NextAt = clock + between(Tune.DROOL_REST)
	for _, link in strand.Links do
		motorParts.Release(droolParts, link)
	end
	table.clear(strand.Links)
end

-- A string's links taken as it comes out; false with the pool empty, when it is not drawn this time.
local function takeStrand(strand: TStrand, count: number): boolean
	local template = beadTemplate
	if not template then return false end
	for index = 1, count do
		local link = motorParts.Take(droolParts, template)
		if not link then return false end
		strand.Links[index] = link
	end
	return true
end

-- The string drawn through strandPoints: each link a long drop from its point to the next, DROOL_OVERLAP longer
-- so it runs into its neighbours, strandWidths across.
local function drawStrand(strand: TStrand)
	for index, link in strand.Links do
		local from, to = strandPoints[index], strandPoints[index + 1]
		local along = to - from
		local length = along.Magnitude
		local mesh = link.Mesh
		if not mesh then continue end
		if length < 0.01 then
			motorParts.Hide(link)
			continue
		end
		local across = strandWidths[index]
		-- Never rounder than LONG: a short string of round links is a string of beads.
		local long = math.max(length * Tune.DROOL_OVERLAP, across * Tune.DROOL_LONG)
		-- Its first link starts where the string does (overlapping back past it, it stood up over the jaw's rim),
		-- less its own width: a long drop comes to a point, and from its very end it seemed to start lower.
		local middle = if index == 1 then from + along * ((long * 0.5 - across) / length) else from + along * 0.5
		link.Joint.Transform = kitLayers.Aimed(middle, along)
		mesh.Scale = Vector3.new(across, long, across)
	end
end

-- How wide a hanging string is at `share` of the way down it, `u` of the way through its stretch: wide where it
-- wells out of the jaw, drawn thin between, swelling into the drop gathering at its end, with a lump of spit
-- running down it. `pulled` (0 to 1) is how far it has whipped back up after letting go, fattening as it gathers.
local function hangWidth(share: number, u: number, pulled: number, lump: number): number
	local root, thread, bead = Tune.DROOL_ROOT, Tune.DROOL_THREAD, Tune.DROOL_BEAD
	local thin = thread[1] + (thread[2] - thread[1]) * u
	local wells = (root[1] + (root[2] - root[1]) * u - thin) * math.exp(-share * Tune.DROOL_WELL)
	local toEnd = (1 - share) / Tune.DROOL_TEAR
	local gathers = (bead[1] + (bead[2] - bead[1]) * u - thin) * math.exp(-toEnd * toEnd) * (1 - pulled)
	local toLump = (share - lump) / Tune.DROOL_LUMP_LONG
	local runs = Tune.DROOL_LUMP * math.exp(-toLump * toLump)
	return thin + wells + gathers + runs
end

-- One string spilling over the jaw's rim at `rim`, running down its face to its lower edge at `edge`, and hanging
-- off that.
local function stepHang(strand: TStrand, rim: Vector3, edge: Vector3, dt: number, isOver: boolean)
	if strand.State == "Rest" then
		if isOver or clock < strand.NextAt then return end
		if not takeStrand(strand, Tune.DROOL_LINKS) then
			restStrand(strand)
			return
		end
		strand.State = "Out"
		strand.ChangedAt = clock
		strand.Seconds = between(Tune.DROOL_GROW)
		strand.Reach = between(Tune.DROOL_REACH)
		strand.End = edge
	end

	-- Its head: down the jaw's face first, then off its edge, slow at first and faster as its weight gathers, its
	-- end trailing the jaw's sideways moves. It thickens from nothing, and thins away to nothing once its drop has
	-- gone: nothing of it comes or goes in a frame.
	local age = clock - strand.ChangedAt
	local u, pulled, shown = 0, 0, 1
	local tip
	local hasLeft = true
	if strand.State == "Snap" then
		u = 1
		pulled = math.min(age / Tune.DROOL_SNAP, 1)
		tip = strand.End:Lerp(edge, pulled)
		shown = 1 - pulled
	elseif age < Tune.DROOL_RUN then
		hasLeft = false
		tip = rim:Lerp(edge, age / Tune.DROOL_RUN)
		shown = math.min(age / Tune.DROOL_APPEAR, 1)
		strand.End = edge
	else
		u = math.min((age - Tune.DROOL_RUN) / strand.Seconds, 1)
		local hangs = edge - UP * (strand.Reach * u * u)
		local sway = 1 - math.exp(-dt * Tune.DROOL_SWAY)
		local last = strand.End
		tip = Vector3.new(last.X + (hangs.X - last.X) * sway, hangs.Y, last.Z + (hangs.Z - last.Z) * sway)
		strand.End = tip
	end

	-- Its points, evenly along its way: the rim, the edge once it is past it, its head.
	local count = #strand.Links
	local onFace = if hasLeft then (edge - rim).Magnitude else (tip - rim).Magnitude
	local total = onFace + (if hasLeft then (tip - edge).Magnitude else 0)
	for index = 0, count do
		local along = total * index / count
		if along <= onFace or not hasLeft then
			strandPoints[index + 1] = rim:Lerp(if hasLeft then edge else tip, along / math.max(onFace, 1e-3))
		else
			-- Off the edge it hangs straight down, bending over to wherever its end has been left behind.
			local share = (along - onFace) / math.max(total - onFace, 1e-3)
			local bend = share * share
			strandPoints[index + 1] = Vector3.new(
				edge.X + (tip.X - edge.X) * bend,
				edge.Y + (tip.Y - edge.Y) * share,
				edge.Z + (tip.Z - edge.Z) * bend
			)
		end
	end
	local lump = (clock * Tune.DROOL_LUMP_SPEED + strand.Anchor * 0.37) % 1.4 - 0.2
	for index = 1, count do
		strandWidths[index] = hangWidth((index - 0.5) / count, u, pulled, lump) * shown
	end
	drawStrand(strand)
	if strand.State == "Snap" then
		if pulled >= 1 then restStrand(strand) end
		return
	end
	if hasLeft and (u >= 1 or isOver) then
		letDrop(tip, Tune.DROOL_BEAD[1] + (Tune.DROOL_BEAD[2] - Tune.DROOL_BEAD[1]) * u)
	elseif not isOver then
		return
	end
	strand.State = "Snap"
	strand.ChangedAt = clock
end

-- One string between an upper fang at `upper` and a lower one at `lower`.
local function stepSpan(strand: TStrand, upper: Vector3, lower: Vector3, isOver: boolean)
	local gap = (upper - lower).Magnitude
	if strand.State == "Rest" then
		if isOver or clock < strand.NextAt or gap > Tune.DROOL_FORM then return end
		if not takeStrand(strand, Tune.DROOL_SPAN_LINKS) then
			restStrand(strand)
			return
		end
		strand.State = "Out"
		strand.Reach = between(Tune.DROOL_PART)
	end

	local pulled = 0
	local to = lower
	if strand.State == "Snap" then
		pulled = math.min((clock - strand.ChangedAt) / Tune.DROOL_SNAP, 1)
		to = strand.End:Lerp(upper, pulled * pulled)
	end
	-- Slack while the teeth are near, drawn straight as they part; the same spit drawn longer is drawn thinner,
	-- thinnest in its middle, where it will break.
	local count = #strand.Links
	local sag = Tune.DROOL_SAG * math.max(1 - gap / strand.Reach, 0) * (1 - pulled)
	for index = 0, count do
		local share = index / count
		strandPoints[index + 1] = upper:Lerp(to, share) - UP * (sag * 4 * share * (1 - share))
	end
	local thick = Tune.DROOL_SPAN_WIDTH * math.min(math.sqrt(Tune.DROOL_FORM / math.max(gap, 0.05)), 1)
	for index = 1, count do
		strandWidths[index] = thick * (1 - Tune.DROOL_WAIST * math.sin(math.pi * (index - 0.5) / count)) * (1 - pulled)
	end
	drawStrand(strand)
	if strand.State == "Snap" then
		if pulled >= 1 then restStrand(strand) end
		return
	end
	if gap <= strand.Reach and not isOver then return end

	strand.End = lower
	letDrop(upper:Lerp(lower, 0.5), Tune.DROOL_DRIP)
	strand.State = "Snap"
	strand.ChangedAt = clock
end

local function endDrool(running: TDrool)
	for _, strand in running.Strands do
		restStrand(strand)
	end
	if drool == running then drool = nil end
end

local function stepDrool(dt: number)
	for i = #drops, 1, -1 do
		local drop = drops[i]
		if clock < drop.LandsAt then
			-- Falling, drawn out longer the faster it goes.
			local fallen = clock - drop.LetGoAt
			local at = drop.From - UP * (0.5 * Tune.DROOL_FALL * fallen * fallen)
			drawBlob(drop.Mover, at, drop.Size, Tune.DROOL_BEAD_LONG + fallen * Tune.DROOL_DRAWN)
			continue
		end
		freePiece(drop.Mover)
		local found = place("DroolSplat", drop.Floor + drop.Normal * Tune.LIFT, drop.Normal)
		emit(found, "Pool", 1)
		emit(found, "Ring", 1)
		emit(found, "Hop", roll(Tune.DROOL_HOP))
		if drool and drool.Landed then drool.Landed(drop.Floor) end
		drops[i] = drops[#drops]
		drops[#drops] = nil
	end

	local running = drool
	if not running then return end
	local head, jaw = running.Jaws()
	if not head or not jaw then
		-- Over with nothing to hang from: what was out is gone with it.
		endDrool(running)
		return
	end

	local isOver = running.IsOver
	local isOut = false
	for _, strand in running.Strands do
		if strand.IsSpan then
			local span = Tune.DROOL_SPANS[strand.Anchor]
			stepSpan(strand, head:PointToWorldSpace(span[1]), jaw:PointToWorldSpace(span[2]), isOver)
		else
			local hang = Tune.DROOL_HANG[strand.Anchor]
			stepHang(strand, jaw:PointToWorldSpace(hang[1]), jaw:PointToWorldSpace(hang[2]), dt, isOver)
		end
		isOut = isOut or strand.State ~= "Rest"
	end
	if isOver then
		-- Let go: done once every string has dropped and whipped back.
		if not isOut then endDrool(running) end
		return
	end

	local drips = running.DripOwed + Tune.DROOL_DRIP_RATE * dt
	if drips >= 1 then
		drips -= 1
		local hang = Tune.DROOL_HANG
		letDrop(jaw:PointToWorldSpace(hang[random:NextInteger(1, #hang)][2]), Tune.DROOL_DRIP)
	end
	running.DripOwed = drips

	local total = running.BreathOwed + Tune.DROOL_BREATH_RATE * dt
	local count = math.floor(total)
	running.BreathOwed = total - count
	if count <= 0 then return end
	local mouth = head:PointToWorldSpace(Tune.DROOL_SPANS[1][1])
		:Lerp(jaw:PointToWorldSpace(Tune.DROOL_SPANS[2][2]), 0.5)
	emit(place("Drool", mouth, head.ZVector), "Breath", count)
end

local function stepTrails(dt: number)
	for i = #trails, 1, -1 do
		local entry = trails[i]
		local at = entry.Where()
		if not at or clock >= entry.EndsAt then
			trails[i] = trails[#trails]
			trails[#trails] = nil
			continue
		end

		local was = entry.Was
		entry.Was = at
		if not was then continue end
		local moved = at - was
		local distance = moved.Magnitude
		local total = entry.Owed + distance / Tune.CRUMB_SPACING
		local count = math.min(math.floor(total), Tune.TRAIL_CRUMBS)
		entry.Owed = total - math.floor(total)
		if count <= 0 or distance < 1e-4 then continue end
		local way = moved / distance
		local found = place(entry.Name, at, if entry.IsBehind then -way else way)
		tintBody(found, entry.Body)
		for _, layer in entry.Layers do
			emit(found, layer, count)
		end
		if not entry.HasBricks or clock < entry.BrickAt or distance < Tune.WORRY_FAST * dt then continue end
		entry.BrickAt = clock + Tune.WORRY_BRICK
		throw(bricks, entry.Body, at, thrownPieces.FloorUnder(at, floorParams), 1, Tune.CHOMP_OUT, Tune.CHOMP_LIFT, 0.5)
	end
end

-- Each swallow on its way down, then the spikes of its back in turn.
local function stepSwallows(dt: number)
	for i = #swallows, 1, -1 do
		local entry = swallows[i]
		entry.Age += dt
		if not entry.IsDown then
			local share = math.min(entry.Age / entry.Seconds, 1)
			local at = entry.Along(share)
			if not at then
				swallows[i] = swallows[#swallows]
				swallows[#swallows] = nil
				continue
			end
			local found = place("Gulp", at)
			local owed = entry.Owed
			local beads = (owed.Bead or 0) + Tune.GULP_BEAD_RATE * dt
			local blooms = (owed.Bloom or 0) + Tune.GULP_BLOOM_RATE * dt
			emit(found, "Bead", math.floor(beads))
			emit(found, "Bloom", math.floor(blooms))
			owed.Bead, owed.Bloom = beads % 1, blooms % 1
			local knot = Tune.GULP_KNOTS[entry.Knots + 1]
			if knot and share >= knot then
				entry.Knots += 1
				emit(found, "Knot", roll(Tune.GULP_KNOT))
			end
			if share < 1 then continue end

			entry.IsDown = true
			entry.Age = 0
			local ribs = place("Fed", at)
			emit(ribs, "Bloom", 1)
			emit(ribs, "Core", 1)
			emit(ribs, "Burst", roll(Tune.FED_BURST))
			flashLight(at, 0.44, 24, 0.4)
			continue
		end

		local back = entry.Back()
		local due = math.floor(entry.Age / Tune.MEND_STEP) + 1
		while back and entry.Mended < due and entry.Mended < #back do
			entry.Mended += 1
			local spike = place("Mend", back[entry.Mended], UP)
			emit(spike, "Core", 1)
			emit(spike, "Pixels", roll(Tune.MEND_PIXELS))
		end
		if back and entry.Mended < #back then continue end
		swallows[i] = swallows[#swallows]
		swallows[#swallows] = nil
	end
end

local function stepFlashes()
	local made = light
	if made and made.Enabled then
		local u = (clock - lightFrom) / lightSeconds
		if u >= 1 then
			made.Enabled = false
		else
			made.Brightness = lightPeak * (1 - u) * (1 - u)
			made.Range = lightRange * (1 + Tune.LIGHT_SPREAD * u)
		end
	end

	local effect = screen
	if not effect then return end
	local age = clock - screenFrom
	local u = math.min(age / screenSeconds, 1)
	local strength = screenPeak * (1 - u) * (1 - u)
	local dim = screenPeak
		* math.min(age / Tune.SCREEN_DIM_IN, 1)
		* math.max(1 - age / (screenSeconds + Tune.SCREEN_DIM_OUT), 0)
	local tune = Tune.SCREEN_DIM
	effect.TintColor = WHITE:Lerp(screenWash, if screenPeak > 0 then strength / screenPeak else 0)
	effect.Brightness = strength * 0.2 + dim * tune[1]
	effect.Saturation = dim * tune[2]
	effect.Contrast = strength * 0.25 + dim * tune[3]
	effect.Enabled = strength + dim > 0.005
end

-- One frame of every layer, on the clock the caller keeps.
local function update(dt: number, now: number, scale: number, body: Vector3?): (Vector3?, number)
	thrownPieces.Step(pieces, scale)
	brokenFloor.Step(slabs, scale)
	clock = now
	kitLayers.SetTimeScale(kit, scale)
	cameraPosition = Workspace.CurrentCamera.CFrame.Position
	if not templates then return nil, 0 end
	local passedAt, passedStrength = stepWaves(dt, body)
	stepRides(dt)
	stepGlare(dt)
	stepInhale(dt)
	stepSpines(now)
	stepMaw()
	stepDrool(dt)
	stepTrails(dt)
	stepSwallows(dt)
	stepFlashes()
	if #laters > 0 then fxLater.Step(laters, clock) end
	kitLayers.EndFrame(kit)

	return passedAt, passedStrength
end

-- Once a frame, on the clock the caller keeps (the fight's, or real time through the intro): `dt` since the last,
-- `now`, and `scale` that clock's speed, which particles and pieces already in the air run at (0 holds them). `body`
-- is the local player's: answers where and how strong a wave rolling along the floor went under it this frame.
function trexFx.Update(dt: number, now: number, scale: number, body: Vector3?): (Vector3?, number)
	updatedAt = os.clock()
	return update(dt, now, scale, body)
end

-- The floor he breaks built ahead of him, a few slabs a call: true once it is (or has nothing to be built of).
function trexFx.WarmFloor(): boolean
	return not ready() or brokenFloor.Warm(slabs, rubble, Tune.WARM_SLABS, Tune.WARM_A_FRAME)
end

-- One frame in real time, unless something else steps the kit (Update: BossController in a match). The Tyrant set's
-- tricks step it so in the lobby, where nothing else does. It never counts as stepping the kit itself: if it did, it
-- would see its own last frame as somebody else's and step only every DRIVEN_SECONDS, which played every piece
-- thrown (a shield's shards) in slow motion.
local lastAutoStepAt = -1
function trexFx.StepUnlessDriven(dt: number, now: number, body: Vector3?)
	local clockNow = os.clock()
	if clockNow - updatedAt < Tune.DRIVEN_SECONDS then return end
	if clockNow - lastAutoStepAt < 1e-4 then return end
	lastAutoStepAt = clockNow
	update(dt, now, 1, body)
end

return trexFx
