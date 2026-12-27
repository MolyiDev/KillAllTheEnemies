-- A boss finishing a player killed while it is up, as every client plays it (BossService's executions; BossController
-- routes Bosses.Execution here). The body is not burst: it is copied, and it is awake. It goes down on its front
-- (thrown clear first by a blow at arm's length) and crawls away on the `Crawl` clip, every boss's
-- (ReplicatedStorage.Animations.Executions.Crawl), where BossesCore.CrawlDistance says it is, which the server reads
-- too. A boss with a snare (TEnemySnare) then nets it, puts a line on it and hauls it in. From the scene's start the
-- body stands on the rig's `Victim` bone, which the boss's clip carries, with its limbs from the player's own R6 clip
-- (Executions.<set>); both are read at the boss clip's time, so they never drift. The two endings are a clip each,
-- the same up to the trigger, so the escape is swapped in at the kill's time with no seam. The player being finished
-- watches from before their body, looking back at the boss, then through the scene's own shots
-- (BossesCore.EXECUTION_SHOTS); everybody else just sees it happen. Nothing is decided here: the server says the
-- stage, and this draws it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local EnemiesController = require(script.Parent.Parent.EnemiesController)
-- Through PlayerScripts, the copy that runs (see HudController).
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)
local copyCharacter = require(script.Parent.Parent.Parent.Parent.GlobalClient.Utils.copyCharacter)
local wornLooks = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wornLooks)
local cameraPath = require(script.Parent.Parent.Parent.Parent.GlobalClient.Utils.cameraPath)
local clawFx = require(script.Parent.Parent.Parent.Utils.clawFx)
local clearView = require(script.Parent.Parent.Parent.Utils.clearView)
local reviveFx = require(script.Parent.Parent.Parent.Utils.reviveFx)
local spiderFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.spiderFx)
local spiderSounds = require(script.Parent.Parent.Parent.Utils.spiderSounds)
local trexFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.trexFx)
local trexSounds = require(script.Parent.Parent.Parent.Utils.trexSounds)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local EExecutionStages = require(ReplicatedStorage.Types.Enums.EExecutionStages)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Types)

local LocalPlayer = Players.LocalPlayer
local UP = Vector3.yAxis
local WHITE = Color3.new(1, 1, 1)
-- Her silk's (the kit's), for what comes off a body wound in it.
local SILK = Color3.fromRGB(246, 246, 252)
-- Her blades', for a slash drawn after them in these scenes.
local STEEL = Color3.fromRGB(138, 154, 184)
-- What she drinks out of it is light, never her own red: red run out of a body reads as its blood.
local DRUNK = Color3.fromRGB(255, 206, 110)
local floorUnder = trexFx.FloorUnder
-- How an R6 hand holds a tool: the engine's own RightGrip.
local RIGHT_GRIP = CFrame.new(0, -1, 0, 1, 0, 0, 0, 0, 1, 0, -1, 0)
-- An R6 body's own parts, which the swap to the player's new body blends one to one.
local BODY_PARTS = table.freeze({ "Torso", "Head", "Left Arm", "Right Arm", "Left Leg", "Right Leg" })
-- The player's clips of a boss's own: the two endings, named for them, and what it does to the body before them.
local LIMB_CLIPS = table.freeze({ "Kill", "Escape", "Webbed", "Hauled" })
local CRAWL = BossesCore.CRAWL
-- The body's own sounds while it is awake (Sounds.Executions): a missing one is silence.
local BODY_SOUNDS = "Executions"
-- The Spider Queen's front blades, by side, and the bone at each one's tip.
local BLADE_SIDES = table.freeze({ "L", "R" })
local BLADE_TIPS = table.freeze({ L = "Tip1_L", R = "Tip1_R" })
-- The T-Rex's feet, by side.
local TREX_TOES = table.freeze({ L = "ToeL", R = "ToeR" })

local Tune = table.freeze({
	-- Down on its front (BossesCore.CRAWL), the body bounces once, HOP high. Its crawl's clip comes in over AWAKE_FADE
	-- and one clip of its limbs takes over from another over LIMB_FADE. Thrown clear, it turns over THROW_TURNS
	-- times on an arc no lower than THROW_ARC_MIN.
	HOP = 0.25,
	HOP_SECONDS = 0.2,
	AWAKE_FADE = 0.3,
	LIMB_FADE = 0.25,
	-- Lying, it follows the floor under it: FLOOR_FOLLOW of the way to it a frame.
	FLOOR_FOLLOW = 0.2,
	THROW_TURNS = 1,
	THROW_ARC_MIN = 4,
	-- Its look of one about to eat (the ExecuteStalk loop) comes over its walk and goes with the scene over this long.
	STALK_FADE = 0.4,
	-- The body goes from where it lies onto the bone between these clip seconds: the boss is still blending into its
	-- clip then and may be gliding its last stud, and the bone does not move it before the blades close anyway.
	TAKE = { 0.35, 0.75 },
	-- An escaped player's scene body is blended onto their new one over this long, then swapped for it.
	SWAP = 0.3,
	-- The watcher's camera: it glides onto the scene's first shot at this rate while the boss comes, wanders this
	-- many degrees, and a beat's jolt (0 to 1) fades at JOLT_DECAY a second, pulling the field of view in by JOLT_FOV
	-- at its height. Enemies and avatars within BODY_REACH of the body (flat) are standing on it: out of its view.
	GLIDE_RATE = 3.5,
	-- While the body is awake the watcher's eye is WAIT_AHEAD before it the way it crawls, WAIT_UP over its floor
	-- and WAIT_SIDE to a side, eased after it at WAIT_RATE (so a pull on the body is a pull away from the camera),
	-- looking WAIT_HEAD of the way from the body to the boss's head.
	WAIT_AHEAD = 12.5,
	WAIT_UP = 2.1,
	WAIT_SIDE = 2.8,
	WAIT_RATE = 3,
	WAIT_HEAD = 0.55,
	WAIT_FOV = 58,
	DRIFT_DEGREES = 0.35,
	JOLT_DECAY = 3.5,
	JOLT_FOV = 5,
	BODY_REACH = 4,
	-- Shakes (magnitude, seconds[, kick]), as BossController's.
	GRIP = { 0.9, 0.22, 0.1 },
	STRIKE = { 1.8, 0.3, 0.3 },
	CINCH = { 1.1, 0.22, 0.2 },
	HUNG = { 0.8, 0.22, 0.14 },
	SLAM = { 3.2, 0.5, 0.5 },
	BITE = { 2.4, 0.4, 0.4 },
	SHOT = { 1, 0.2, 0.16 },
	FREE = { 2.8, 0.5, 0.4 },
	LANDING = { 0.8, 0.22, 0.1 },
	DOWN = { 3.2, 0.5, 0.45 },
	-- The body awake: down on its front, landing where it was thrown, the net on it, the line yanked tight, a blade
	-- taking the line, its web burst off its legs.
	FELL = { 0.5, 0.2 },
	THROWN = { 1.6, 0.3, 0.22 },
	NETTED = { 1.3, 0.3, 0.2 },
	YANKED = { 1, 0.22, 0.18 },
	HAULED = { 0.35, 0.15 },
	BURST = { 1.4, 0.3, 0.25 },
	-- Its front blades coming down after an escape: how much of DOWN's shake.
	DOWN_SIZE = 0.6,
	-- Sizes of what is drawn (spiderFx): both blades closing on the body, where one prodding it is 1; the body
	-- dropped on its back, thrown and landed, and the escaped player down on their feet, which is 1.
	GRIP_NIP = 2,
	FELL_THUD = 1,
	THROWN_THUD = 1.6,
	FEET_THUD = 1.3,
	-- Each shot into its jaws, the last the one that breaks it off them.
	SHOT_SIZES = { 1, 1.3, 2.2 },
	-- Her blades' slashes are see-through: solid, they hid the body they wind and the cocoon they swing.
	SLASH = 0.2,
	-- The whoosh of the throw is loudest this long before it lands: as the cocoon goes fastest past her.
	THROW_WHOOSH = 0.1,
	-- The cocoon coming down, where 1 is her pounce's landing.
	COCOON_SLAM = 0.6,
	-- Bricks of the body cut a frame while it hangs, for the burst to throw.
	CUT_BRICKS = 4,
	-- The T-Rex's: the stamp that throws the body up, the jaws shut on it in the air, each swing of the shake, each
	-- bite of the meal, the swallow, the bricks hacked out, a foot put down; the player landing in its jaws and the
	-- blast in its chest.
	STAMP = { 2.8, 0.5, 0.4 },
	CATCH = { 1.8, 0.3, 0.3 },
	WORRY = { 0.7, 0.16, 0.08 },
	CHEW = { 1.6, 0.28, 0.25 },
	SWALLOW = { 0.8, 0.3, 0.1 },
	SPIT = { 1.3, 0.3, 0.2 },
	STEP = { 0.55, 0.3 },
	JAWS = { 1.4, 0.25, 0.2 },
	BOOM = { 3.4, 0.6, 0.5 },
	-- Sizes of what the T-Rex's scene draws (trexFx): the stamp, where 1 is its Stomp; its jaws shut on the body as
	-- it catches it, shuts on it for good and bites it in, where 1 is a bite of the meal; the body dropped on its
	-- back, its bricks landing in their pile, and the escaped player down on their feet, which is 1; a foot put
	-- down, and one it is thrown back onto.
	STAMP_SIZE = 1,
	CATCH_BITE = 1,
	GULP_BITE = 1.5,
	CRUNCH_BITE = 1.1,
	PILE_THUD = 1.4,
	STEP_WEIGHT = 1,
	STAGGER_WEIGHT = 1.3,
})

-- The Spider Queen's scene, on its clips' seconds (Assets/models/Bosses/Spider/anim/spider_clips.py: EXE_*, ESC_*;
-- what the server also needs is in the kit's Execution). The kill: a blade prods the body, both close on it, it is
-- lifted to the jaws, which open on it and spit silk: it is wound shut, drunk from, swung over her back and burst on
-- the floor. The escape: it rears screeching from the last shot, comes down on its front feet and staggers.
local SPIDER = table.freeze({
	POKE = 0.5,
	-- The body flicked onto its back by the prod lands.
	FLOP = 0.95,
	GRIP = 1.3,
	-- The body carried up to its jaws, from just after its blades close on it.
	LIFT = 1.42,
	-- She charges the web in her mouth, her head back and well clear of the body: her fangs part at GAPE, a ball of
	-- silk grows between them at each of PUMPS (seconds from GAPE), a held breath, and it is let go at SHOT.
	GAPE = 1.7,
	PUMPS = table.freeze({ 0.14, 0.5, 0.86 }),
	SHOT = 2.86,
	-- The player flailing in its blades, from here.
	FLAIL = 1.5,
	-- The kill (Assets/models/Bosses/Spider/anim: kill_A.py's seconds). Her web hits the body's chest at STRIKE, it
	-- is wound shut by CINCH and unseen under the silk from WRAPPED; her blades let go of it at LET_GO, have its line
	-- from HOOK, and it drops to the line's end at HUNG. She drinks at each of SIPS, a gulp SIP long to her core, the
	-- first UP_THREAD of it up the thread. HEAVE is the coil let go: round her right side and over her back, from FALL
	-- down across her front, onto the kit's LandAt. Both blades have the line all that way and are flung open off it at
	-- OPEN, which tears it. Then they are wiped across each other at WIPE.
	STRIKE = 2.93,
	WRAPPED = 3.79,
	CINCH = 3.82,
	LET_GO = 3.93,
	HOOK = table.freeze({ R = 4.06, L = 4.1 }),
	HUNG = 4.04,
	SIPS = table.freeze({ 4.03, 4.36, 4.69 }),
	SIP = 0.42,
	UP_THREAD = 0.4,
	-- She bites the thread off once she has drunk: from there only her blades have it, and none of it is by her head.
	BITTEN = 5.02,
	-- Bigger than one seen from close: it is to be read from across the arena.
	SIP_SIZE = 1.18,
	-- How thick that thread is: it carries a body, and is seen from as far as the swing is.
	THREAD = 0.24,
	HEAVE = 5.22,
	FALL = 6.05,
	OPEN = 6.62,
	WIPE = 7.62,
	-- And each blade is put down home.
	HOME = table.freeze({ ["1_L"] = 8.48, ["1_R"] = 8.76 }),
	-- On the body, in its root's frame: where her silk hits it, and the top of its cocoon, where the thread leaves it.
	CHEST = Vector3.new(0, 0.6, -0.6),
	COCOON_TOP = Vector3.new(0, 2.7, 0),
	-- The escape: the player tears its web off their legs at BURST, before the shots.
	BURST = 3.12,
	SCREECH = table.freeze({ 4.54, 5.4 }),
	-- Its front blades fall from CHOP and come down one after the other, either side of the player; they step home
	-- last (STAGGER's 1_L and 1_R).
	CHOP = 5.55,
	DOWN = table.freeze({ L = 5.9, R = 6.04 }),
	STAGGER = table.freeze({
		["2_L"] = 6.4,
		["3_R"] = 6.6,
		["2_R"] = 6.82,
		["3_L"] = 7.04,
		["1_L"] = 7.56,
		["1_R"] = 7.96,
	}),
	DAZE = 1.3,
	-- What she drinks runs this far over her spine (inside her ribs it would not show); and the breath she lets out at
	-- the end (when, for how long).
	BACK_UP = 2,
	SATED = table.freeze({ 7.72, 0.6 }),
	-- Where its jaws hold its line, off the point between its fangs (its head's frame): out before them, or the line
	-- went through its own face on its way to its blades.
	JAW_HOLD = Vector3.new(0, 0, 0.8),
	-- Its snare (TEnemySnare), on its three clips' seconds (spider_clips.py: SNARE_*, LINE_*, REEL_*), staged as
	-- snare_preview.py stages it. ExecuteWeb: the ball swells on its spinnerets over SWELL to BALL studs of radius,
	-- each front blade is driven into the floor and pulled out again (BRACE), and it is thrown at the kit's Spit as
	-- a net NET studs across, which shoves the body SKID studs along the floor over SKID_SECONDS.
	SWELL = table.freeze({ 0.45, 1.5 }),
	BALL = NumberRange.new(0.3, 1.9),
	BRACE = table.freeze({ L = table.freeze({ 1.3, 2.04 }), R = table.freeze({ 1.4, 2.16 }) }),
	NET = 3.2,
	SKID = 1.3,
	SKID_SECONDS = 0.32,
	-- ExecuteLine, LINE_WAIT after the net lands and LINE long: the line leaves its jaws at LINE_SPIT, has the
	-- body's ankles at LINE_TAUT, which yanks it YANK studs back over YANK_SECONDS and turns it to lie along the
	-- line over TURN, and its left blade is on the line at LINE_TAKE.
	LINE_WAIT = 0.15,
	LINE = 1.3,
	LINE_SPIT = 0.5,
	LINE_TAUT = 0.72,
	LINE_TAKE = 1,
	YANK = 0.7,
	YANK_SECONDS = 0.16,
	TURN = 0.5,
	-- ExecuteReel, a loop REEL long: a pull of each front blade, its left's from 0 and its right's half a loop on.
	-- A blade has the line for REEL_HELD of the loop. REEL_PULLS pulls bring the body in, the line coming at
	-- REEL_PACE studs a second, REEL_EASE of that slower as a blade takes it. A blade takes it REEL_FAR ahead of
	-- Root, so the last one has the body itself from there.
	REEL = 1.6,
	REEL_HELD = 0.64,
	REEL_PULLS = 4,
	REEL_PACE = 5,
	REEL_EASE = 0.22,
	REEL_FAR = 14.6,
	-- The line has the body by its bound ankles, ANKLE behind its root. The
	-- Hauled clip is cut from HAULED_FROM after the reel starts.
	ANKLE = 2.85,
	HAULED_FROM = 0.4,
	-- One of its clips into the next.
	SEAM = 0.3,
})
-- A name for each beat of a run of them, for `due`: made once, not a string a frame.
local SPIDER_BEATS = table.freeze({
	Sip = table.freeze({ "Sip1", "Sip2", "Sip3" }),
	Pull = table.freeze({ "Pull1", "Pull2", "Pull3", "Pull4" }),
	Brace = table.freeze({ L = "BraceL", R = "BraceR" }),
	Wrench = table.freeze({ L = "WrenchL", R = "WrenchR" }),
})
-- The body's bound ankles, where the line has them: in its Left Leg's frame, between the two legs. And the frame
-- its legs' web is wound in, off the same part: an R6 root's, as if the legs hung straight under it.
local ANKLES = Vector3.new(0.5, -0.85, 0)
local LEGS_ROOT = CFrame.new(0.5, 2, 0)
-- A hand, in its arm's frame.
local HAND = Vector3.new(0, -1, 0)
-- What claws at the floor (clawFx): its hands, its feet while it crawls, its trunk as it skids.
local CLAW_HANDS = table.freeze({ "Right Arm", "Left Arm" })
local CLAW_FEET = table.freeze({ "Right Leg", "Left Leg" })
local CLAW_SKID = table.freeze({ "Torso" })
-- A snare's own clips on the rig.
local SNARE_CLIPS = table.freeze({ "ExecuteWeb", "ExecuteLine", "ExecuteReel" })

-- The Skeleton T-Rex's scene, on its clips' seconds (Assets/models/Bosses/TRex/anim/trex_clips.py: X_*, E_*; what the
-- server also needs is in the kit's Execution). The kill: it stamps, which throws the body up, snatches it out of the
-- air, worries it from side to side, tosses it, shuts its jaws on it as it comes down, bites it in twice more,
-- swallows, and hacks the bricks back out. The escape: the player lands standing in its jaws, the explosives go off
-- in its chest, and it staggers back coughing and steps home.
local TREX = table.freeze({
	STAMP = 0.9,
	CATCH = 1.5,
	-- The shake starts at SHAKE and the head swings across seven times to the toss: SWINGS is each swing's fastest
	-- moment, read off the clip (the Worry cue is marked on the same seconds).
	SHAKE = 1.84,
	SWINGS = table.freeze({ 1.95, 2.1, 2.3, 2.5, 2.7, 2.9, 3.07 }),
	-- What is heard of the wait, on its clip's seconds (a 4 s loop): its wet breath out, and the gulp whose peak is
	-- its jaw shutting on 2.9. A drop on the floor at most every DRIP_GAP; HUSH fades what still rings as the scene
	-- starts.
	SLAVER = 0.15,
	SLURP = 2.7,
	DRIP_GAP = 0.3,
	HUSH = 0.4,
	-- The body's clothes as it flies (kicked up, tossed; in the escape turning upright, WOKEN), its jaws yawning
	-- open under it (GAPE), the reach back for the bundle and the throw, and its head shaken clear of the smoke.
	AIR = table.freeze({ 0.95, 3.5 }),
	WOKEN = 3.9,
	GAPE = 3.85,
	REACH = 5.2,
	HURL = 5.7,
	SHAKE_OFF = 7.95,
	TOSS = 3.45,
	GULP = 4.42,
	CRUNCH = table.freeze({ 4.76, 5.03 }),
	SWALLOW = 5.32,
	LAND = 4.42,
	BOOM = 6.3,
	COUGHS = table.freeze({ 7.28, 7.66 }),
	-- Its feet put down (side, second): the left set wide for the shake, both home after the kill, and after the
	-- escape's blast both thrown back and then home.
	BRACE_STEPS = table.freeze({ { "L", 1.85 } }),
	KILL_STEPS = table.freeze({ { "R", 7.3 }, { "L", 7.58 } }),
	ESCAPE_STEPS = table.freeze({ { "R", 6.6 }, { "L", 6.87 }, { "R", 8.53 }, { "L", 8.85 } }),
	-- The first this many of the escape's steps are the ones the blast throws it back onto.
	STAGGER_STEPS = 2,
	-- Its left eye socket in its Head bone's frame (the right is its mirror in X): BossIntroController's.
	EYE = Vector3.new(1.7, -0.5, 1.8),
	-- The swallow runs from its jaws down these bones to the last over GULLET seconds; once down, the spikes of its
	-- back light in turn, each this far over its bone.
	GULLET = 0.45,
	NECK = table.freeze({ "Neck3", "Neck2", "Neck1", "Chest" }),
	BACK = table.freeze({
		{ "Neck1", 2 },
		{ "Chest", 3.2 },
		{ "Belly", 3.4 },
		{ "Hips", 3.2 },
		{ "Tail1", 2.4 },
		{ "Tail2", 1.8 },
		{ "Tail3", 1.2 },
	}),
	-- Its bricks are in the air this long once hacked out (reviveFx's Spill).
	SPILL = 0.5,
	-- The fuse's end in the explosives' own frame (the sticks stand along +Y).
	FUSE_TIP = Vector3.new(0, 0.85, 0),
	-- Smoke out of it after the blast, by where: its jaws are 1.
	SMOKE = table.freeze({ Jaws = 1, Chest = 0.8, Socket = 0.35 }),
	SOCKET_JET = 0.4,
	-- Fire out of its jaws for this long after the blast; the wave the blast rolls out along the floor (how far,
	-- studs a second).
	FLAME = 1.1,
	-- A light swells in its ribs this long before the blast.
	PRIME = 0.14,
	BLAST_WAVE = table.freeze({ 30, 70 }),
})
-- A name for each beat of a run of them, for `due`: made once, not a string a frame.
local TREX_BEATS = table.freeze({
	Swing = table.freeze({ "Swing1", "Swing2", "Swing3", "Swing4", "Swing5", "Swing6", "Swing7" }),
	Crunch = table.freeze({ "Crunch1", "Crunch2" }),
	Cough = table.freeze({ "Cough1", "Cough2" }),
	Puff = table.freeze({ "Puff1", "Puff2" }),
	BraceStep = table.freeze({ "BraceStep" }),
	KillStep = table.freeze({ "KillStep1", "KillStep2" }),
	EscapeStep = table.freeze({ "EscapeStep1", "EscapeStep2", "EscapeStep3", "EscapeStep4" }),
})

-- The T-Rex's escape's explosives (ReplicatedStorage.Models.Dynamite, Rojo's: its Root is the bundle's middle, the
-- sticks along +Y). The numbers are `python3 victim.py bomb`'s (Assets/models/Bosses/TRex/anim): change them there.
local DYNAMITE = table.freeze({
	-- On the player's back (in the Torso's frame) from the trigger, grown from SMALL of its size over GROW seconds:
	-- nothing comes into a scene in one frame.
	BACK = CFrame.new(-0.7, 0.15, 1.12, -0.9781, -0.2079, 0, -0.2079, 0.9781, 0, 0, 0, -1),
	GROW = 0.2,
	SMALL = 0.3,
	-- Their left hand closes on it at GRAB, and it settles into the hand (in the Left Arm's frame) over SETTLE.
	GRAB = 5.42,
	SETTLE = 0.16,
	GRIP = CFrame.new(0, -1.25, 0, 1, 0, 0, 0, 0, 1, 0, -1, 0),
	-- Let go at THROW: tumbling SPIN radians a second about SPIN_AXIS (in the boss's frame), along a line through
	-- PATH (a spot in a bone's own frame each) that ends in its chest at TREX.BOOM. Under the neck, not along it: a
	-- skeleton has no gullet to hide it in, and the bundle is as thick as the vertebrae. It leaves at the hand's
	-- speed, 1 + FAST of the line's even speed, and slows to 1 - FAST as it lodges in the ribs: at an even speed it
	-- braked in the air the frame after the throw.
	THROW = 5.76,
	-- It is in the mouth IN seconds after it is let go, shrinking away over that long, and unseen from there on: a
	-- skeleton has nothing to hide it behind, and it was seen flying on under the neck. Its fuse's light is what
	-- runs on down to the chest (trexEscape).
	IN = 0.16,
	FAST = 0.7,
	SPIN = 16,
	SPIN_AXIS = Vector3.new(-0.9407, 0.1881, 0.2822),
	PATH = table.freeze({
		table.freeze({ Bone = "Head", At = Vector3.new(-0.4375, -3.583, 0.7738) }),
		table.freeze({ Bone = "Neck2", At = Vector3.new(-0.4375, -2.5, 0.75) }),
		table.freeze({ Bone = "Chest", At = Vector3.new(-0.4375, -0.25, 2) }),
	}),
})

-- The T-Rex's escape's explosives: on the player's back, then in their left hand, then thrown.
type TDynamite = {
	Model: Model,
	Root: BasePart,
	Stage: "Back" | "Hand" | "Thrown",
	-- The scene's second it was made on (it grows in from there) and the size last written.
	MadeAt: number,
	Size: number,
	-- What holds it to the body until it is thrown, and the arm that takes it.
	Hold: Weld,
	Arm: BasePart,
	-- In the hand: where the hand closed on it (the Arm's frame), and how far it has settled into the grip (0 to 1).
	Taken: CFrame,
	Settled: number,
	-- Thrown and gone into the mouth: unseen from here.
	IsIn: boolean,
	-- Thrown: as it left the hand, and the axis it tumbles about.
	LetGo: CFrame,
	Spin: Vector3,
}

-- A snare under way (the Snare stage): its frame as it stands for it, and the enemy clock of each of its moments: its
-- web's clip started, its net lands, its line's clip starts, its reel's, and the scene. From the net on the body is
-- its: how far ahead of it the body lies as the net finds it, along Way, and what share of the line's travel the
-- body comes in by before the last blade takes it, and under it.
type TSnared = {
	Frame: CFrame,
	At: number,
	HitAt: number,
	LineAt: number,
	ReelAt: number,
	SceneAt: number,
	Way: Vector3,
	Along: number,
	Share: number,
	LastShare: number,
	-- The way the body lay as the net found it: it is turned onto the line as the line snaps tight.
	From: Vector3,
	-- The line's points this frame, from its jaws out (refilled, not remade).
	Points: { Vector3 },
}

type TScene = {
	Player: Player,
	Boss: Types.TBoss,
	Kit: TData.TEnemyExecution,
	-- The boss's own frame as it stands for the scene (+X its left, +Z ahead).
	Frame: CFrame,
	-- Lying: awake before the scene, on its front.
	Stage: "Lying" | "Scene",
	-- The body awake: lying at Prone (its root's frame) as its crawl starts, the way it heads, how far it has room to
	-- crawl and the enemy clock its crawl's own clock starts at. Flight: how long it is in the air first when the
	-- blow threw it clear, 0 when it goes down where it stood.
	Prone: CFrame,
	Heading: Vector3,
	-- The floor under it as it lies, followed as it moves: the height it crawls and is hauled at.
	FloorY: number,
	CrawlRoom: number,
	CrawlAt: number,
	Flight: number,
	-- Where the Spider Queen's thread met the cocoon, last seen: it outlives it.
	ThreadEnd: Vector3?,
	-- Its burst made ahead (drinkDry): how many calls in, and done.
	WarmStep: number,
	IsCut: boolean,
	Snared: TSnared?,
	-- Where the scene's bone took the body from.
	TakenFrom: CFrame?,
	-- The boss has its look of one about to eat on (the Approach stage), and what that draws has been started.
	IsStalking: boolean,
	-- Where its ExecuteStalk loop was when last read (the Spider Queen's pulls at its line are on its seconds).
	StalkAt: number,
	DripAt: number,
	-- The boss clip playing, and whether the ending is the escape.
	Clip: string,
	IsEscape: boolean,
	-- The enemy clock it was claimed at.
	ClaimedAt: number,
	StartedAt: number,
	Clock: number,
	-- Where the body was as it was killed.
	FellFrom: CFrame,
	Puppet: Model?,
	Root: BasePart?,
	-- Its limbs by name and its torso's colour, read once: its hands, its bound ankles and what it sheds are asked
	-- for most frames while it is awake.
	Limbs: { [string]: BasePart },
	Skin: Color3,
	Tracks: { [string]: AnimationTrack },
	Playing: AnimationTrack?,
	Gun: TData.TGun?,
	GunParts: { BasePart },
	Muzzle: Attachment?,
	-- The T-Rex's escape's explosives, while they are drawn.
	Dynamite: TDynamite?,
	-- An escape's new body, kept unseen until the swap; and the swap under way.
	NewBody: Model?,
	Hidden: { [Instance]: number },
	HiddenConnection: RBXScriptConnection?,
	-- The same for its pieces drawn outside it (wornLooks).
	WornConnection: RBXScriptConnection?,
	SwapAt: number?,
	SwapFrom: { [BasePart]: CFrame },
	Done: { [string]: boolean },
	Jolt: number,
	-- The boss's head as last seen: the watcher's view is kept clear to it.
	BossHead: Vector3?,
}

local Execution = {}

local scenes: { [Player]: TScene } = {}
-- This client's own scene while its camera has the view, and that view as it waits for the boss.
local watching: TScene? = nil
local view = { Eye = Vector3.zero, Look = Vector3.zero, Fov = 70, EyeSpeed = Vector3.zero, LookSpeed = Vector3.zero }
-- Each ending's shots as a path (Utils/cameraPath), by the boss's set, built on first use; and where the watcher's
-- camera is on the one it follows, nil until the scene starts.
local paths: { [string]: { Kill: cameraPath.TPath, Escape: cameraPath.TPath } } = {}
local follow: cameraPath.TFollow? = nil
-- What is in that view's way and faded out of it (Utils/clearView): the scene being watched, or the last one's still
-- coming back; the frame it is stepped on; and os.clock of the last frame it came back over.
local sight: clearView.TView? = nil
local sightShot: clearView.TShot = { Eye = Vector3.zero, Subjects = {}, Reaches = {}, FloorY = 0 }
local settledAt = 0
-- What hiding the killed body writes its old looks into: nothing reads them, since that body is replaced.
local discarded: { [Instance]: number } = {}
-- The points a thrown bundle's line goes through this frame (refilled by each scene in turn).
local flight: { Vector3 } = {}
-- How far a snare's line has come in by each sixtieth of a second from its blade taking it to the scene, in two
-- shares (haulOf): before its last blade takes it, and under that one. Built on first use.
local haul: { Rest: { number }, Own: { number } }? = nil

-- ============================== Public ==============================

-- `player`'s body is a scene's: not to be burst, and a new body of theirs is the scene's to show. Over once the
-- scene's body is gone (burst on a kill, whose view may run on a moment; swapped on an escape): a revive from then on
-- is an ordinary one.
function Execution.Has(player: Player): boolean
	local scene = scenes[player]
	return scene ~= nil and scene.Puppet ~= nil
end

-- This client's own execution has the camera.
function Execution.IsWatching(): boolean
	return watching ~= nil
end

-- ============================== Helpers ==============================

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- 0 to 1, slow at both ends and through the middle fast (spider_death.py's "inout", which the snare is staged on).
local function smoother(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * u * (u * (u * 6 - 15) + 10)
end

-- 0 to 1, fast at first.
local function easeOut(u: number): number
	u = 1 - math.clamp(u, 0, 1)
	return 1 - u * u * u
end

-- True once, the first frame the scene's clock is at or past `at`.
local function due(scene: TScene, name: string, at: number): boolean
	if scene.Done[name] or scene.Clock < at then return false end
	scene.Done[name] = true
	return true
end

-- True once, the first frame `now` (the enemy clock) is at or past `at`: a beat of the body awake, before the scene
-- has a clock.
local function once(scene: TScene, name: string, now: number, at: number): boolean
	if scene.Done[name] or now < at then return false end
	scene.Done[name] = true
	return true
end

-- A body's root lying on its front at `at`, its head toward `heading` (level).
local function prone(at: Vector3, heading: Vector3): CFrame
	return CFrame.fromMatrix(at, heading:Cross(UP), heading, UP)
end

-- A smooth line through `points` at even speed (a Catmull-Rom, each stretch as long as its chord): `u`, 0 to 1, is the
-- share of its length gone. victim.py's `through`, which the previews are filmed with.
local function through(points: { Vector3 }, u: number): Vector3
	local count = #points
	local total = 0
	for index = 1, count - 1 do
		total += (points[index + 1] - points[index]).Magnitude
	end

	local left = math.clamp(u, 0, 1) * total
	local at = 1
	while at < count - 1 do
		local length = (points[at + 1] - points[at]).Magnitude
		if left <= length then break end
		left -= length
		at += 1
	end

	local p1, p2 = points[at], points[at + 1]
	-- Past either end the line carries straight on: an end point counted twice halves the speed there.
	local p0 = if at > 1 then points[at - 1] else p1 * 2 - p2
	local p3 = if at + 2 <= count then points[at + 2] else p2 * 2 - p1
	local t = left / math.max((p2 - p1).Magnitude, 1e-6)
	return 0.5
		* (
			p1 * 2
			+ (p2 - p0) * t
			+ (p0 * 2 - p1 * 5 + p2 * 4 - p3) * (t * t)
			+ (p1 * 3 - p0 - p2 * 3 + p3) * (t * t * t)
		)
end

local function hide(instance: Instance, hidden: { [Instance]: number })
	if not instance:IsA("BasePart") and not instance:IsA("Decal") then return end
	local piece = instance :: any
	if hidden[instance] == nil then hidden[instance] = piece.Transparency end
	piece.Transparency = 1
end

-- Whose scene it is: the Crystal T-Rex finishes a player with the T-Rex's own clips, body clips and shots.
local function setOf(scene: TScene): string
	local set = scene.Boss.Data.AnimationSet
	return if set == "CrystalTRex" then "TRex" else set
end

-- Between its fangs, and the way its head faces.
local function mouthOf(api: Types.TApi, scene: TScene): (Vector3?, Vector3?)
	local head = api.BoneFrame(scene.Boss, "Head")
	if not head then return nil, nil end
	return head:PointToWorldSpace(scene.Kit.Mouth), head.ZVector
end

local function bladeEdge(api: Types.TApi, scene: TScene, side: string): (Vector3?, Vector3?)
	return api.BonePosition(scene.Boss, `Tarsus1_{side}`), api.BonePosition(scene.Boss, `Tip1_{side}`)
end

-- The tips of its two front blades: left, right.
local function bladeTips(api: Types.TApi, scene: TScene): (Vector3?, Vector3?)
	return api.BonePosition(scene.Boss, "Tip1_L"), api.BonePosition(scene.Boss, "Tip1_R")
end

-- Between those tips; nil while either is not there.
local function betweenBlades(api: Types.TApi, scene: TScene): Vector3?
	local left, right = bladeTips(api, scene)
	return if left and right then left:Lerp(right, 0.5) else nil
end

-- A slash drawn after each front blade for `seconds`, `strength` strong, in `color`: never her red round a body she
-- holds, where it reads as its blood.
local function slashBlades(api: Types.TApi, scene: TScene, color: Color3, seconds: number, strength: number)
	spiderFx.Painted(color, function()
		for _, side in BLADE_SIDES do
			spiderFx.Swing(function()
				return bladeEdge(api, scene, side)
			end, seconds, strength)
		end
	end)
end

-- Its jaws for as long as the scene is on (and its clock before `untilClock`): what rides them stops with it.
local function jawsOf(api: Types.TApi, scene: TScene, untilClock: number?): () -> (Vector3?, Vector3?)
	return function()
		if scenes[scene.Player] ~= scene or (untilClock and scene.Clock >= untilClock) then return nil, nil end
		return mouthOf(api, scene)
	end
end

-- The colour of the scene's body's `part`: what a blade or a fang knocks off it is drawn in it.
local function colorOf(scene: TScene, part: string): Color3
	local puppet = scene.Puppet
	local found = if puppet then puppet:FindFirstChild(part) else nil
	return if found and found:IsA("BasePart") then found.Color else WHITE
end

-- A body coming down on the floor under `at`; with `body` (its colour) hard enough to shed some of itself.
local function thud(at: Vector3, size: number, body: Color3?)
	local floor, normal, color = floorUnder(at)
	if floor then spiderFx.Thud(floor, normal, color, size, body) end
end

-- The scene's clip time: the boss's own track while it plays (so a pause, slow motion and a late rig all hold), the
-- enemy clock since the start otherwise.
local function clockOf(scene: TScene): number
	local track = EnemiesController.GetTrack(scene.Boss.InstanceId, scene.Clip)
	if track and track.IsPlaying then return track.TimePosition end
	return TimeCore.EnemyClock - scene.StartedAt
end

-- A beat's shake and kick at `at`. The player being finished feels every one in full, wherever the shot has put the
-- camera: it is their body it happens to (a shake is felt by how far it is from the player's body, which lies where
-- it was killed).
local function impact(api: Types.TApi, scene: TScene, at: Vector3, preset: { number }, scale: number?)
	api.Shake(if watching == scene then scene.FellFrom.Position else at, preset, scale)
end

-- ============================== The body ==============================

-- The gun `source` held, in the copy's right hand as the engine holds a tool, unseen until it is drawn.
local function armGun(scene: TScene, source: Model, puppet: Model)
	local tool = source:FindFirstChildOfClass("Tool")
	local arm = puppet:FindFirstChild("Right Arm")
	local gun = if tool then GunsCore.FromToolName(tool.Name) else nil
	if not tool or not gun or not arm or not arm:IsA("BasePart") then return end
	local copy = wornLooks.CloneTool(tool)
	local handle = copy:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then
		copy:Destroy()
		return
	end

	local model = Instance.new("Model")
	model.Name = "Gun"
	for _, child in copy:GetChildren() do
		child.Parent = model
	end
	copy:Destroy()
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		part.Anchored = false
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.LocalTransparencyModifier = 1
		table.insert(scene.GunParts, part)
	end

	local grip = Instance.new("Weld")
	grip.Name = "RightGrip"
	grip.Part0 = arm
	grip.Part1 = handle
	grip.C0 = RIGHT_GRIP
	grip.C1 = tool.Grip
	grip.Parent = arm
	model.Parent = puppet
	local muzzle = handle:FindFirstChild("Muzzle")
	scene.Gun = gun
	scene.Muzzle = if muzzle and muzzle:IsA("Attachment") then muzzle else nil
end

-- A copy of the killed body for the scene: only its root anchored, so its joints carry the limbs and a clip moves
-- them, and nothing collides with it. The body itself is hidden under it.
local function buildPuppet(scene: TScene, source: Model)
	local puppet = copyCharacter(source)
	local root = if puppet then puppet:FindFirstChild("HumanoidRootPart") else nil
	local humanoid = if puppet then puppet:FindFirstChildOfClass("Humanoid") else nil
	if not puppet or not root or not root:IsA("BasePart") or not humanoid then
		if puppet then puppet:Destroy() end
		return
	end

	for _, part in puppet:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		part.Anchored = part == root
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
	end
	-- Copied as it died: alive again, and never run, or its Humanoid lays it out as a dead body.
	humanoid.EvaluateStateMachine = false
	humanoid.Health = math.max(humanoid.MaxHealth, 1)
	puppet.Name = "Executed"
	root.CFrame = scene.FellFrom
	armGun(scene, source, puppet)
	puppet.Parent = Workspace
	-- Only once parented: the Humanoid turns its Torso's collision on as it enters the Workspace, and one that runs
	-- nothing never turns it back (read back in a playtest, 2026-11-28). Anchored over the escaped player's new body
	-- through the swap, that Torso shoved the body 2-3 studs clear the moment the server let it go.
	for _, part in puppet:GetDescendants() do
		if part:IsA("BasePart") then part.CanCollide = false end
	end

	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local folder = ReplicatedStorage.Animations:FindFirstChild("Executions")
	local set = if folder then folder:FindFirstChild(setOf(scene)) else nil
	for _, name in LIMB_CLIPS do
		local animation = if set then set:FindFirstChild(name) else nil
		if animation and animation:IsA("Animation") then
			scene.Tracks[name] = (animator :: Animator):LoadAnimation(animation)
		end
	end
	local crawl = if folder then folder:FindFirstChild("Crawl") else nil
	if crawl and crawl:IsA("Animation") then scene.Tracks.Crawl = (animator :: Animator):LoadAnimation(crawl) end

	-- Its limbs go to the crawl's first frame as it goes down (its arms out before it); every clip of its limbs is
	-- held at speed 0 and its time written each frame.
	local awake = scene.Tracks.Crawl
	if awake then
		awake:Play(Tune.AWAKE_FADE, 1, 0)
		scene.Playing = awake
	end
	scene.Puppet = puppet
	scene.Root = root
	for _, name in BODY_PARTS do
		local limb = puppet:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then scene.Limbs[name] = limb end
	end
	scene.Skin = colorOf(scene, "Torso")
	for _, instance in source:GetDescendants() do
		hide(instance, discarded)
	end
	for _, instance in wornLooks.Parts(source) do
		hide(instance, discarded)
	end
	table.clear(discarded)
end

-- The clip of its limbs named `name` takes over from the one playing, over `fade`; nothing changes with no such
-- clip. Returns it.
local function playLimbs(scene: TScene, name: string, fade: number): AnimationTrack?
	local track = scene.Tracks[name]
	local playing = scene.Playing
	if not track or playing == track then return track end
	track:Play(fade, 1, 0)
	if playing then playing:Stop(fade) end
	scene.Playing = track
	return track
end

-- A snare's haul as two running sums, a sixtieth of a second a step from its blade taking the line (LINE_TAKE) to the
-- scene: how far the line has come in before its last blade takes it (Rest) and under that blade (Own). The line is
-- started from rest by the first blade, then comes at the reel's pace, easing off as the scene takes over.
local function haulOf(): { Rest: { number }, Own: { number } }
	local built = haul
	if built then return built end
	local lastTake = SPIDER.LINE + (SPIDER.REEL_PULLS - 1) * SPIDER.REEL / 2
	local sceneAt = SPIDER.LINE + SPIDER.REEL_PULLS * SPIDER.REEL / 2
	local first = SPIDER.REEL_PACE * (1 - SPIDER.REEL_EASE)
	local steps = math.round((sceneAt - SPIDER.LINE_TAKE) * 60)
	local rest, own = table.create(steps + 1, 0), table.create(steps + 1, 0)
	local restGone, ownGone = 0, 0
	for step = 1, steps do
		local t = SPIDER.LINE_TAKE + (step - 0.5) / 60
		local pace = first * (t - SPIDER.LINE_TAKE) / (SPIDER.LINE - SPIDER.LINE_TAKE)
		if t >= SPIDER.LINE then
			pace = SPIDER.REEL_PACE * (1 - SPIDER.REEL_EASE * math.cos(4 * math.pi * (t - SPIDER.LINE) / SPIDER.REEL))
			pace *= 1 - 0.85 * smoother((t - sceneAt + 0.25) / 0.25)
		end
		local lone = smoother((t - lastTake + 0.02) / 0.04)
		restGone += pace * (1 - lone) / 60
		ownGone += pace * lone / 60
		rest[step + 1], own[step + 1] = restGone, ownGone
	end

	built = { Rest = rest, Own = own }
	haul = built
	return built
end

-- How far a snare has hauled the body in `since` seconds after its line's clip started.
local function hauled(snared: TSnared, since: number): number
	local sums = haulOf()
	local rest, own = sums.Rest, sums.Own
	local at = math.clamp((since - SPIDER.LINE_TAKE) * 60, 0, #rest - 1)
	local index = math.min(math.floor(at), #rest - 2)
	local share = at - index
	local restGone = rest[index + 1] + (rest[index + 2] - rest[index + 1]) * share
	local ownGone = own[index + 1] + (own[index + 2] - own[index + 1]) * share
	return restGone * snared.Share + ownGone * snared.LastShare
end

-- Where the body crawls to by `now` (the enemy clock) with nothing holding it: its root's place.
local function crawledTo(scene: TScene, now: number): Vector3
	local gone = math.min(BossesCore.CrawlDistance(now - scene.CrawlAt), scene.CrawlRoom)
	return scene.Prone.Position + scene.Heading * gone
end

-- The body's root at `now` (the enemy clock) while it is awake: thrown clear and skidding, or going down over its
-- feet where it stood, with one bounce; then crawling.
local function awakeAt(scene: TScene, now: number): CFrame
	local lain = scene.Prone
	local fell = scene.FellFrom
	local age = now - scene.ClaimedAt
	local flown = scene.Flight
	if flown > 0 and age < flown + CRAWL.SKID_SECONDS then
		local way = (lain.Position - fell.Position) * Vector3.new(1, 0, 1)
		local far = way.Magnitude
		local along = if far > 1e-3 then way / far else scene.Heading
		local landing = lain.Position - along * math.min(CRAWL.SKID, far)
		if age >= flown then
			-- Down, and skidding out the last of it.
			local skid = (age - flown) / CRAWL.SKID_SECONDS
			local hop = math.sin(math.pi * math.clamp(skid * 2, 0, 1)) * Tune.HOP
			return lain.Rotation + landing:Lerp(lain.Position, easeOut(skid)) + UP * hop
		end
		local u = age / flown
		local arc = math.max(far * CRAWL.THROW_ARC, Tune.THROW_ARC_MIN)
		local at = fell.Position:Lerp(landing, u) + UP * (arc * 4 * u * (1 - u))
		local turned = CFrame.fromAxisAngle(along:Cross(UP), -2 * math.pi * Tune.THROW_TURNS * u)
		return turned * fell.Rotation:Lerp(lain.Rotation, u) + at
	end

	local t = now - scene.CrawlAt
	if flown <= 0 and t < CRAWL.FALL then
		-- Tipped over its feet: they stay where they stood.
		local u = math.max(t / CRAWL.FALL, 0)
		u *= u
		local turned = fell.Rotation:Lerp(lain.Rotation, u)
		local feet = (fell.Position - fell.YVector * CRAWL.REACH):Lerp(lain.Position - lain.YVector * CRAWL.REACH, u)
		return turned + feet + turned.YVector * CRAWL.REACH
	end

	local hop = if flown > 0
		then 0
		else math.sin(math.pi * math.clamp((t - CRAWL.FALL) / Tune.HOP_SECONDS, 0, 1)) * Tune.HOP
	local at = crawledTo(scene, now)
	return prone(Vector3.new(at.X, scene.FloorY + 0.5 + hop, at.Z), scene.Heading)
end

-- The body's root at `now` once a snare's net has it: shoved along by the net, then held by its ankles on the line,
-- yanked back as that snaps tight and hauled in to where the scene picks it up, turned to lie along the line, on a
-- floor `floorY` high.
local function snaredAt(snared: TSnared, now: number, floorY: number): CFrame
	local along = snared.Along + SPIDER.SKID * easeOut((now - snared.HitAt) / SPIDER.SKID_SECONDS)
	local onLine = now - snared.LineAt
	local taut = onLine - SPIDER.LINE_TAUT
	if taut > 0 then
		along -= SPIDER.YANK * easeOut(taut / SPIDER.YANK_SECONDS) + hauled(snared, onLine)
	end
	local way = snared.Way
	local heading = snared.From:Lerp(way, smoother(taut / SPIDER.TURN))
	heading = if heading.Magnitude > 1e-3 then heading.Unit else way
	local stand = snared.Frame.Position
	return prone(Vector3.new(stand.X, floorY + 0.5, stand.Z) + way * along, heading)
end

-- The body's root at `now` (the enemy clock) before the scene's bone has it.
local function bodyAt(scene: TScene, now: number): CFrame
	local snared = scene.Snared
	if snared and now >= snared.HitAt then return snaredAt(snared, now, scene.FloorY) end
	return awakeAt(scene, now)
end

-- The body bursts into its pile where it is, and is gone.
local function burstBody(scene: TScene)
	local puppet = scene.Puppet
	if not puppet then return end
	-- A body loaded from a description pivots on its Head: the pile, its burst and the revive's camera are put where
	-- the body is.
	puppet.PrimaryPart = scene.Root
	-- Out of the Spider Queen's silk it bursts white: the revive's own pink and wine read as blood there.
	reviveFx.Crumble(scene.Player, puppet, if setOf(scene) == "Spider" then colorOf(scene, "Torso") else nil)
	puppet:Destroy()
	scene.Puppet = nil
	scene.Root = nil
end

-- Unseen on this client from here, its looks kept as they are: a body going down a throat is still cut into its own
-- bricks afterwards (reviveFx reads Transparency, which is left alone).
local function unsee(instance: Instance)
	if instance:IsA("BasePart") then instance.LocalTransparencyModifier = 1 end
end

-- The head goes into the mouth first, with what it wears: it is not seen through the skull's gaps from here.
local function swallowHead(scene: TScene)
	local puppet = scene.Puppet
	if not puppet then return end
	for _, child in puppet:GetChildren() do
		if child.Name ~= "Head" and not child:IsA("Accessory") then continue end
		unsee(child)
		for _, instance in child:GetDescendants() do
			unsee(instance)
		end
	end
end

-- The whole body gone down the throat.
local function swallowBody(scene: TScene)
	local puppet = scene.Puppet
	if not puppet then return end
	for _, instance in puppet:GetDescendants() do
		unsee(instance)
	end
end

-- The eaten body hacked back out of the mouth as its bricks, which fall into its pile where the kit lands it.
local function spitBody(api: Types.TApi, scene: TScene)
	local puppet = scene.Puppet
	local root = scene.Root
	if not puppet or not root then return end
	local mouth = mouthOf(api, scene) or root.Position
	-- The T-Rex's spit has a sound of its own (trexKill).
	local isQuiet = setOf(scene) == "TRex"
	reviveFx.Spill(scene.Player, puppet, mouth, scene.Frame:PointToWorldSpace(scene.Kit.Land.Position), isQuiet)
	impact(api, scene, mouth, Tune.SPIT)
	puppet:Destroy()
	scene.Puppet = nil
	scene.Root = nil
end

-- ============================== The camera ==============================

-- The watcher's eye for a shot from `eye` at `look`: before any wall between them, with what else stands in the way
-- of what the shot is of (where it looks, the body, the boss's head and under it) faded out of this client's view.
-- `isCut`: the shot is a new one.
local function clearOf(scene: TScene, look: Vector3, eye: Vector3, dt: number, isCut: boolean): Vector3
	local sightView = sight
	local floorY = scene.Frame.Position.Y
	local clear = clearView.Eye(look, eye, floorY)
	if not sightView then return clear end

	local subjects, reaches = sightShot.Subjects, sightShot.Reaches
	table.clear(subjects)
	table.clear(reaches)
	subjects[1], reaches[1] = look, 0
	local root = scene.Root
	if root then
		table.insert(subjects, root.Position)
		table.insert(reaches, Tune.BODY_REACH)
	end
	local head = scene.BossHead
	if head then
		table.insert(subjects, head)
		table.insert(reaches, scene.Boss.Kit.UnderRadius)
	end
	sightShot.Eye = clear
	sightShot.FloorY = floorY
	clearView.Step(sightView, sightShot, dt, isCut)

	return clear
end

-- The watcher's view, a frame at a time (CameraController.Script): gliding onto the first shot while the boss comes,
-- then the scene's shots on the clip's time, pulled in by each beat's jolt.
local function cameraStep(dt: number): (CFrame, number)
	local scene = watching
	local camera = Workspace.CurrentCamera
	local set = if scene then setOf(scene) else nil
	local shots = if set then BossesCore.EXECUTION_SHOTS[set] else nil
	if not scene or not set or not shots then return camera.CFrame, camera.FieldOfView end

	local frame = scene.Frame
	local built = paths[set]
	if not built then
		built = { Kill = cameraPath.new(shots.Kill), Escape = cameraPath.new(shots.Escape) }
		paths[set] = built
	end

	local eye, look, fov, roll
	local isCut = false
	local following = follow
	if scene.Stage == "Lying" or not following then
		-- Before the body, low, looking back past it at the boss: what it is crawling away from, and what it is
		-- hauled back to.
		local root = scene.Root
		local body = if root then root.Position else scene.Prone.Position
		local heading = scene.Heading
		local floorY = scene.Prone.Y - 0.5
		local before = heading * Tune.WAIT_AHEAD + heading:Cross(UP) * Tune.WAIT_SIDE
		local glide = 1 - math.exp(-dt * Tune.GLIDE_RATE)
		local lastEye, lastLook = view.Eye, view.Look
		view.Eye = view.Eye:Lerp(
			Vector3.new(body.X, floorY + Tune.WAIT_UP, body.Z) + before,
			1 - math.exp(-dt * Tune.WAIT_RATE)
		)
		view.Look = view.Look:Lerp((body + UP * 0.8):Lerp(scene.BossHead or body, Tune.WAIT_HEAD), glide)
		view.Fov += (Tune.WAIT_FOV - view.Fov) * glide
		if dt > 0 then
			view.EyeSpeed = (view.Eye - lastEye) / dt
			view.LookSpeed = (view.Look - lastLook) / dt
		end
		eye, look, fov, roll = view.Eye, view.Look, view.Fov, 0
		-- The scene started: the path is followed from wherever the wait left the view, in the boss's frame.
		if scene.Stage == "Scene" then
			-- Going as it goes: drawn on from rest, it would jump off after the path.
			local from =
				cameraPath.From(frame:PointToObjectSpace(eye), frame:PointToObjectSpace(look), fov, scene.Clock)
			from.EyeSpeed = frame:VectorToObjectSpace(view.EyeSpeed)
			from.LookSpeed = frame:VectorToObjectSpace(view.LookSpeed)
			follow = from
		end
	else
		-- Both endings open on the same keys, so the one followed until the server settles it is the kill's; the
		-- spring carries the view across when it turns out to be the escape.
		local shot = following.Shot
		cameraPath.Step(if scene.IsEscape then built.Escape else built.Kill, following, scene.Clock)
		isCut = following.Shot ~= shot
		eye, look = frame:PointToWorldSpace(following.Eye), frame:PointToWorldSpace(following.Look)
		fov, roll = following.Fov, following.Roll
	end

	scene.Jolt = math.max(scene.Jolt - dt * Tune.JOLT_DECAY, 0)
	local n = os.clock()
	local drift = CFrame.Angles(
		math.rad(math.noise(n * 0.7, 1.3) * Tune.DRIFT_DEGREES),
		math.rad(math.noise(n * 0.6, 7.1) * Tune.DRIFT_DEGREES),
		0
	)
	return CFrame.lookAt(clearOf(scene, look, eye, dt, isCut), look) * CFrame.Angles(0, 0, math.rad(roll)) * drift,
		fov - scene.Jolt * scene.Jolt * Tune.JOLT_FOV
end

-- The view given up: DownedController, which is waiting for it, glides on from where it is, and what was faded out
-- of it comes back as it goes (Execution.Step).
local function stopWatching(scene: TScene)
	if watching ~= scene then return end
	watching = nil
	follow = nil
	if sight then clearView.Release(sight, false) end
	settledAt = os.clock()
end

-- ============================== Its beats ==============================

-- One of the Spider Queen's feet put down.
local function footDown(api: Types.TApi, scene: TScene, leg: string)
	local tip = api.BonePosition(scene.Boss, `Tip{leg}`)
	if not tip then return end
	local floor, normal, color = floorUnder(tip)
	if not floor then return end
	spiderFx.Tick(floor, normal, color)
	spiderSounds.Play("Step", floor, scene.Boss.InstanceId)
end

-- One of the Spider Queen's cues of the body in its blades, once (its beat named as the cue), from the body.
local function spiderBodyCue(scene: TScene, name: string, at: number)
	if not due(scene, name, at) then return end
	local root = scene.Root
	if root then spiderSounds.Play(name, root.Position, scene.Boss.InstanceId) end
end

-- What both of the Spider Queen's endings share, up to its open jaws.
local function spiderOpening(api: Types.TApi, scene: TScene)
	local id = scene.Boss.InstanceId
	local body = scene.Frame:PointToWorldSpace(scene.Kit.Lie.Position)
	if due(scene, "Poke", SPIDER.POKE) then
		local left, right = bladeTips(api, scene)
		local tip = if left and right and (right - body).Magnitude < (left - body).Magnitude then right else left
		if tip then spiderFx.Nip(tip, UP, colorOf(scene, "Torso"), 1) end
		spiderSounds.Play("Prod", body, id)
	end
	-- Its blades' reach comes before they close (spiderSounds.Lead).
	if due(scene, "GripLead", SPIDER.GRIP - spiderSounds.Lead("Grip")) then spiderSounds.Play("Grip", body, id) end
	spiderBodyCue(scene, "Flop", SPIDER.FLOP)
	spiderBodyCue(scene, "Flail", SPIDER.FLAIL)
	spiderBodyCue(scene, "Lift", SPIDER.LIFT)
	if due(scene, "Grip", SPIDER.GRIP) then
		local between = betweenBlades(api, scene)
		if between then spiderFx.Nip(between, UP, colorOf(scene, "Torso"), Tune.GRIP_NIP) end
		slashBlades(api, scene, SILK, SPIDER.GAPE - SPIDER.GRIP, 0.3)
		impact(api, scene, body, Tune.GRIP)
	end
	if due(scene, "Gape", SPIDER.GAPE) then
		local mouth = mouthOf(api, scene)
		if mouth then spiderSounds.Play("Swell", mouth, id) end
		-- Held until it is let go of, or shot in her mouth: the ending is not known yet.
		spiderFx.Painted(SILK, function()
			spiderFx.WebBall(scene, function()
				local head = if scenes[scene.Player] == scene then api.BoneFrame(scene.Boss, "Head") else nil
				return if head then head * CFrame.new(scene.Kit.Mouth) else nil
			end, function()
				return bladeTips(api, scene)
			end, SPIDER.PUMPS)
		end)
	end
end

-- Where its meal is on the way down, by how far (0 its jaws, 1 its core): over its back, from its bones each frame.
local function swallow(api: Types.TApi, scene: TScene): (share: number) -> Vector3?
	local back = UP * SPIDER.BACK_UP
	return function(share: number): Vector3?
		local from = mouthOf(api, scene)
		local thorax = api.BonePosition(scene.Boss, "Thorax")
		local core = api.BonePosition(scene.Boss, "Abdomen")
		if not from or not thorax or not core then return nil end
		if share < 0.5 then return from:Lerp(thorax + back, share * 2) end
		return (thorax + back):Lerp(core + back, share * 2 - 1)
	end
end

-- Everything of the body gone from sight under the silk, what it wears and what those give off too: kept, for its
-- bricks to be cut from.
local function wrapBody(scene: TScene)
	local puppet = scene.Puppet
	if not puppet then return end
	swallowBody(scene)
	for _, instance in puppet:GetDescendants() do
		-- A face is seen on a head that is not.
		if instance:IsA("Decal") then instance.LocalTransparencyModifier = 1 end
		if
			instance:IsA("ParticleEmitter")
			or instance:IsA("Beam")
			or instance:IsA("Trail")
			or instance:IsA("Light")
			or instance:IsA("Highlight")
		then
			(instance :: any).Enabled = false
		end
	end
end

-- The thread it is wound on, from her jaws: to the body's chest while it turns, then to the cocoon's top. Each blade
-- has it from the moment it reaches it, and both hold it to the floor and there, until they are flung open: nil then,
-- and it falls. The cocoon has burst by then: the thread ends where its top was.
local function threadPoints(api: Types.TApi, scene: TScene, points: { Vector3 }): { Vector3 }?
	local root = scene.Root
	local head = api.BoneFrame(scene.Boss, "Head")
	if scenes[scene.Player] ~= scene or not head then return nil end
	table.clear(points)
	local clock = scene.Clock
	if clock < SPIDER.BITTEN then points[1] = head:PointToWorldSpace(scene.Kit.Mouth + SPIDER.JAW_HOLD) end
	if clock < SPIDER.LET_GO then
		if not root then return nil end
		points[2] = root.CFrame:PointToWorldSpace(SPIDER.CHEST)
		return points
	end
	if clock >= SPIDER.OPEN then return nil end
	local top = if root then root.CFrame:PointToWorldSpace(SPIDER.COCOON_TOP) else scene.ThreadEnd
	if not top then return nil end
	scene.ThreadEnd = top
	-- Its right blade has it nearest her jaws, and is on it first.
	for index = #BLADE_SIDES, 1, -1 do
		local side = BLADE_SIDES[index]
		if clock < SPIDER.HOOK[side] then continue end
		local tip = api.BonePosition(scene.Boss, BLADE_TIPS[side])
		if tip then points[#points + 1] = tip end
	end
	points[#points + 1] = top
	return points
end

-- The way what she drinks goes, by how far (0 the cocoon, 1 her core): up the thread to her jaws, then swallow's.
local function drink(api: Types.TApi, scene: TScene): (share: number) -> Vector3?
	local down = swallow(api, scene)
	return function(share: number): Vector3?
		if share >= SPIDER.UP_THREAD then return down((share - SPIDER.UP_THREAD) / (1 - SPIDER.UP_THREAD)) end
		local root = scene.Root
		local jaws = down(0)
		if not root or not jaws then return jaws end
		local held = api.BonePosition(scene.Boss, BLADE_TIPS.L) or jaws
		local top = root.CFrame:PointToWorldSpace(SPIDER.COCOON_TOP)
		local up = share / SPIDER.UP_THREAD
		return if up < 0.5 then top:Lerp(held, up * 2) else held:Lerp(jaws, up * 2 - 1)
	end
end

-- Her web let go into the body's chest, and the body wound shut in it on her blades: a cocoon hung on its thread.
local function windShut(api: Types.TApi, scene: TScene)
	local id = scene.Boss.InstanceId
	local root = scene.Root
	if due(scene, "Shot", SPIDER.SHOT) then
		local mouth = mouthOf(api, scene)
		if mouth and root then
			spiderFx.ShootBall(scene, root.CFrame:PointToWorldSpace(SPIDER.CHEST), SPIDER.STRIKE - SPIDER.SHOT)
			spiderSounds.Play("Spit", mouth, id)
		end
	end
	if due(scene, "Strike", SPIDER.STRIKE) then
		if root then
			local chest = root.CFrame:PointToWorldSpace(SPIDER.CHEST)
			spiderSounds.Play("WebLand", chest, id)
			impact(api, scene, chest, Tune.STRIKE)
			local points = {}
			spiderFx.Line(scene, function()
				return threadPoints(api, scene, points)
			end, SPIDER.THREAD)
			spiderFx.LineRing(scene)
			local winds = SPIDER.CINCH - SPIDER.STRIKE
			spiderFx.Cocoon(scene, function()
				local body = scene.Root
				return if body then body.CFrame else nil
			end, winds)
			spiderSounds.Play("Wind", chest, id)
			slashBlades(api, scene, SILK, winds, Tune.SLASH)
		end
		scene.Jolt = 1
	end
	if due(scene, "Wrapped", SPIDER.WRAPPED) then
		wrapBody(scene)
		spiderFx.Unlace(scene.Player, true)
	end
	if due(scene, "CinchLead", SPIDER.CINCH - spiderSounds.Lead("Grip")) and root then
		spiderSounds.Play("Grip", root.Position, id)
	end
	if due(scene, "Cinch", SPIDER.CINCH) and root then
		spiderFx.CocoonPull(scene, false)
		impact(api, scene, root.Position, Tune.CINCH)
		scene.Jolt = math.max(scene.Jolt, 0.5)
	end
	if due(scene, "Hung", SPIDER.HUNG) and root then
		spiderFx.LineRing(scene)
		spiderSounds.Play("Taut", root.Position, id)
		impact(api, scene, root.Position, Tune.HUNG)
	end
end

-- She drinks out of it through its thread, and bites the thread off.
local function drinkDry(api: Types.TApi, scene: TScene)
	local id = scene.Boss.InstanceId
	for n, at in SPIDER.SIPS do
		if not due(scene, SPIDER_BEATS.Sip[n], at) then continue end
		local mouth = mouthOf(api, scene)
		spiderFx.CocoonPull(scene, true)
		spiderFx.Painted(DRUNK, function()
			spiderFx.Sip(drink(api, scene), SPIDER.SIP, SPIDER.SIP_SIZE, n == #SPIDER.SIPS)
		end)
		if n == 1 and mouth then spiderSounds.Play("Gather", mouth, id) end
	end
	if due(scene, "Bitten", SPIDER.BITTEN) then
		local mouth = mouthOf(api, scene)
		if mouth then spiderSounds.Play("ThreadSnap", mouth, id) end
	end
	-- Hidden under the silk, it is made ready to burst once she has drunk: the slam's frame only throws it.
	if scene.Clock > SPIDER.BITTEN and scene.Puppet and not scene.IsCut then
		scene.WarmStep += 1
		local isBurstReady = spiderFx.WarmBurst(scene.WarmStep, Tune.COCOON_SLAM, SILK)
		scene.IsCut = isBurstReady
			and reviveFx.Cut(scene.Player, scene.Puppet, colorOf(scene, "Torso"), Tune.CUT_BRICKS)
	end
end

-- It is swung round her and over her back on its thread, down (burstCocoon), and let go; then she wipes her blades,
-- puts them down and breathes out.
local function swingDown(api: Types.TApi, scene: TScene)
	local id = scene.Boss.InstanceId
	local root = scene.Root
	local landAt = scene.Kit.LandAt
	if due(scene, "Heave", SPIDER.HEAVE) and root then
		spiderSounds.Play("Haul", root.Position, id)
		spiderFx.Flung(function()
			local body = scene.Root
			return if body then body.Position else nil
		end, landAt - SPIDER.HEAVE, SILK)
	end
	if due(scene, "Fall", SPIDER.FALL) then slashBlades(api, scene, SILK, landAt - SPIDER.FALL, Tune.SLASH) end
	if due(scene, "DownLead", landAt - Tune.THROW_WHOOSH - spiderSounds.Lead("Whoosh")) and root then
		spiderSounds.Play("Whoosh", root.Position, id)
	end
	-- Let go as an act: the thread torn between the blades as they are flung apart.
	if due(scene, "Open", SPIDER.OPEN) then
		local between = betweenBlades(api, scene)
		if between then
			-- The cocoon's burst is right under it: a flash and a ring of its own would not be seen.
			spiderFx.Snap(between, true)
			spiderSounds.Play("Taut", between, id)
		end
	end
	if due(scene, "Wipe", SPIDER.WIPE) then
		local between = betweenBlades(api, scene)
		if between then
			spiderFx.Glint(between)
			spiderSounds.Play("Sharpen", between, id)
		end
	end
	for leg, at in SPIDER.HOME do
		if due(scene, leg, at) then footDown(api, scene, leg) end
	end
	if due(scene, "Sated", SPIDER.SATED[1]) then
		-- Gold as what she drank: red off her jaws after a meal reads as blood.
		spiderFx.Painted(DRUNK, function()
			spiderFx.Maw(jawsOf(api, scene), SPIDER.SATED[2])
		end)
		local mouth = mouthOf(api, scene)
		if mouth then spiderSounds.Play("Sated", mouth, id) end
	end
end

-- The cocoon brought down on the floor: it bursts, and the floor under it.
local function burstCocoon(api: Types.TApi, scene: TScene)
	local root = scene.Root
	if not root then return end
	local at = root.Position
	local floor, normal, color = floorUnder(at)
	-- All of it in her silk's white: her landings' red would lie under the body's bricks.
	spiderFx.Painted(SILK, function()
		spiderFx.CocoonBurst(scene)
		if floor then spiderFx.Slam(floor, normal, color, Tune.COCOON_SLAM, nil, nil, true) end
	end)
	spiderSounds.Play("Land", at, scene.Boss.InstanceId)
	spiderSounds.Play("WebBurst", at, scene.Boss.InstanceId)
	impact(api, scene, at, Tune.SLAM)
	scene.Jolt = 1
end

-- Its escape: knocked back by each shot, reared screeching by the last, down on its front feet and staggering.
local function spiderEscape(api: Types.TApi, scene: TScene)
	local id = scene.Boss.InstanceId
	local kit = scene.Kit
	if due(scene, "Burst", SPIDER.BURST) then
		-- Its web torn off their legs: what its jaws came down for is free.
		spiderFx.Unlace(scene.Player)
		local root = scene.Root
		if root then
			spiderSounds.Play("WebBurst", root.Position, id)
			impact(api, scene, root.Position, Tune.BURST)
		end
		scene.Jolt = math.max(scene.Jolt, 0.7)
	end
	if due(scene, "Screech", SPIDER.SCREECH[1]) then
		local mouth = mouthOf(api, scene)
		-- White: with shots just gone in, red spat out of its mouth reads as blood.
		spiderFx.Painted(SILK, function()
			spiderFx.Screech(function()
				return mouthOf(api, scene)
			end, SPIDER.SCREECH[2] - SPIDER.SCREECH[1])
		end)
		if mouth then
			spiderSounds.Play("Shriek", mouth, id)
			impact(api, scene, mouth, Tune.FREE)
		end
		slashBlades(api, scene, STEEL, 0.3, 0.85)
		scene.Jolt = 1
	end
	if due(scene, "Landing", kit.Landing) then
		local floor, normal, color = floorUnder(scene.Frame:PointToWorldSpace(kit.Stand.Position))
		if floor then
			spiderFx.Thud(floor, normal, color, Tune.FEET_THUD)
			spiderSounds.Play("FeetLand", floor, id)
			impact(api, scene, floor, Tune.LANDING)
		end
	end
	-- The whoosh builds into the first blade down (spiderSounds.Lead).
	if due(scene, "ChopLead", SPIDER.DOWN[BLADE_SIDES[1]] - spiderSounds.Lead("Whoosh")) then
		local head = api.BonePosition(scene.Boss, "Head")
		if head then spiderSounds.Play("Whoosh", head, id) end
	end
	if due(scene, "Chop", SPIDER.CHOP) then
		spiderFx.Painted(STEEL, function()
			for _, side in BLADE_SIDES do
				spiderFx.Swing(function()
					return bladeEdge(api, scene, side)
				end, SPIDER.DOWN[side] - SPIDER.CHOP, 1)
			end
		end)
	end
	-- Each blade bites the floor where it comes down, either side of the player: one landing between them was on
	-- top of the player it had just let go, crater and all.
	for _, side in BLADE_SIDES do
		if not due(scene, `Down{side}`, SPIDER.DOWN[side]) then continue end
		local tip = api.BonePosition(scene.Boss, `Tip1_{side}`)
		local floor, normal, color = floorUnder(tip or scene.Frame.Position)
		if tip and floor then spiderFx.Stab(floor, normal, color) end
		if floor then spiderSounds.Play("Stab", floor, id) end
		-- The first one down is the landing that is felt, and what dazes it.
		if side ~= BLADE_SIDES[1] then continue end
		local head = api.BonePosition(scene.Boss, "Head")
		if head then spiderSounds.Play("Daze", head, id) end
		if floor then impact(api, scene, floor, Tune.DOWN, Tune.DOWN_SIZE) end
		spiderFx.Daze(function()
			return api.BonePosition(scene.Boss, "Head")
		end, SPIDER.DAZE)
		scene.Jolt = math.max(scene.Jolt, 0.8)
	end
	for leg, at in SPIDER.STAGGER do
		if due(scene, leg, at) then footDown(api, scene, leg) end
	end
end

-- The scene's body, for as long as there is one and the scene's clock is before `untilClock`: what trails off it
-- stops with it.
local function bodyOf(scene: TScene, untilClock: number): () -> Vector3?
	return function()
		local root = scene.Root
		if not root or scenes[scene.Player] ~= scene or scene.Clock >= untilClock then return nil end
		return root.Position
	end
end

-- One of the T-Rex's bones (`rise` over it) for as long as the scene is on: what rides it stops with the scene.
local function trexBone(api: Types.TApi, scene: TScene, name: string, rise: number): () -> (Vector3?, Vector3?)
	return function()
		if scenes[scene.Player] ~= scene then return nil, nil end
		local at = api.BonePosition(scene.Boss, name)
		return if at then at + UP * rise else nil, nil
	end
end

-- One of the T-Rex's eye sockets (`side` 1 its left, -1 its right), and the way out of that side of its skull.
local function trexSocket(api: Types.TApi, scene: TScene, side: number): (Vector3?, Vector3?)
	local head = api.BoneFrame(scene.Boss, "Head")
	if not head or scenes[scene.Player] ~= scene then return nil, nil end
	return head:PointToWorldSpace(TREX.EYE * Vector3.new(side, 1, 1)), head.XVector * side + UP * 0.3
end

-- The T-Rex waiting to eat, from the server's word that it is: it drools, until its scene starts (start's DroolOver;
-- the strings then let go on their own, so its jaws are still answered for).
local function trexHunger(api: Types.TApi, scene: TScene)
	local boss = scene.Boss
	local id = boss.InstanceId
	if not scene.Done.Hunger then
		scene.Done.Hunger = true
		trexFx.Drool(function()
			if scenes[scene.Player] ~= scene then return nil, nil end
			return api.BoneFrame(boss, "Head"), api.BoneFrame(boss, "Jaw")
		end, function(at: Vector3)
			if os.clock() - scene.DripAt < TREX.DRIP_GAP then return end
			scene.DripAt = os.clock()
			trexSounds.Play("Drip", at, id)
		end)
	end

	-- Heard on its clip's own seconds, each loop of it.
	local track = EnemiesController.GetTrack(id, "ExecuteStalk")
	if not track then return end
	local last, at = scene.StalkAt, track.TimePosition
	scene.StalkAt = at
	local name = if last < TREX.SLAVER and at >= TREX.SLAVER
		then "Slaver"
		elseif last < TREX.SLURP and at >= TREX.SLURP then "Slurp"
		else nil
	if not name then return end

	local mouth = mouthOf(api, scene)
	if mouth then trexSounds.Play(name, mouth, id) end
end

-- ============================== The body awake ==============================

-- A sound of the body's own (Sounds.Executions) where it happens.
local function bodySound(name: string, at: Vector3)
	SoundsCore.PlayWorldNamed(BODY_SOUNDS, name, at)
end

-- The beats of the body going down at `now` (the enemy clock): on its front where it stood, or flung clear and
-- landing. What its limbs do to the floor after is clawBeats'.
local function crawlBeats(api: Types.TApi, scene: TScene, now: number)
	local root = scene.Root
	if not root then return end
	local isSpider = scene.Boss.Data.AnimationSet == "Spider"
	local skin = scene.Skin
	local flown = scene.Flight
	local landsAt = scene.ClaimedAt + flown
	if flown > 0 then
		if once(scene, "Flung", now, scene.ClaimedAt) then
			local body = bodyOf(scene, math.huge)
			local flying = function(): Vector3?
				return if TimeCore.EnemyClock < landsAt then body() else nil
			end
			if isSpider then
				spiderFx.Flung(flying, flown, skin)
			else
				trexFx.Flung(flying, flown, skin)
			end
			bodySound("Flung", root.Position)
		end
		if once(scene, "Landed", now, landsAt) then
			thud(root.Position, Tune.THROWN_THUD, skin)
			bodySound("Land", root.Position)
			impact(api, scene, root.Position, Tune.THROWN)
			scene.Jolt = math.max(scene.Jolt, 0.6)
		end
	elseif once(scene, "Fell", now, scene.CrawlAt + CRAWL.FALL) then
		if isSpider then
			thud(root.Position, Tune.FELL_THUD, skin)
		else
			local floor, normal, color = floorUnder(root.Position)
			if floor then trexFx.Dropped(floor, normal, color, Tune.FELL_THUD, skin) end
		end
		bodySound("Fall", root.Position)
		impact(api, scene, root.Position, Tune.FELL)
	end
end

-- The line of a snare this frame, from its jaws out, or nil once there is none: shot out to the body's bound ankles,
-- then straight through each front blade that has it (a blade is on the line as it takes it, by how its clips are
-- made, so the line never jumps to one), until the scene's prod.
local function linePoints(api: Types.TApi, scene: TScene, snared: TSnared): { Vector3 }?
	local leg = scene.Limbs["Left Leg"]
	if scenes[scene.Player] ~= scene or not scene.Puppet or not leg then return nil end
	if scene.Stage == "Scene" and scene.Clock >= SPIDER.POKE then return nil end
	local head = api.BoneFrame(scene.Boss, "Head")
	if not head then return nil end

	local points = snared.Points
	table.clear(points)
	local now = TimeCore.EnemyClock
	local mouth = head:PointToWorldSpace(scene.Kit.Mouth + SPIDER.JAW_HOLD)
	local ankles = leg.CFrame:PointToWorldSpace(ANKLES)
	local since = now - snared.LineAt
	points[1] = mouth
	if since < SPIDER.LINE_TAUT then
		points[2] =
			mouth:Lerp(ankles, math.clamp((since - SPIDER.LINE_SPIT) / (SPIDER.LINE_TAUT - SPIDER.LINE_SPIT), 0, 1))
		return points
	end

	-- The blades let go of it as the scene's clip takes them.
	local held = if scene.Stage == "Scene" then 1 - smoother(scene.Clock / SPIDER.SEAM) else 1
	local span = ankles - mouth
	local loop = math.min(now, snared.SceneAt) - snared.ReelAt
	local nearest = math.huge
	for _, side in BLADE_SIDES do
		local hasIt
		if loop < 0 then
			hasIt = side == "L" and since >= SPIDER.LINE_TAKE
		else
			local turn = (loop / SPIDER.REEL + (if side == "R" then 0.5 else 0)) % 1
			-- Its right blade's first half loop is the reel's own motion with nothing in it yet.
			hasIt = turn < SPIDER.REEL_HELD and not (side == "R" and loop < (SPIDER.REEL_HELD - 0.5) * SPIDER.REEL)
		end
		local tip = if hasIt then api.BonePosition(scene.Boss, BLADE_TIPS[side]) else nil
		if not tip then continue end
		local along = (tip - mouth):Dot(span) / span:Dot(span)
		if along <= 0.02 or along >= 0.98 then continue end
		local on = (mouth + span * along):Lerp(tip, held)
		-- Nearest its jaws first.
		if along < nearest then
			table.insert(points, 2, on)
			nearest = along
		else
			table.insert(points, on)
		end
	end
	table.insert(points, ankles)

	return points
end

-- The body's bound legs' frame for as long as the scene has a body: its web is wound round them there.
local function legsOf(scene: TScene): () -> CFrame?
	return function(): CFrame?
		local leg = scene.Limbs["Left Leg"]
		return if leg and scene.Puppet and scenes[scene.Player] == scene then leg.CFrame * LEGS_ROOT else nil
	end
end

-- Its web at `now` (the enemy clock), on its ExecuteWeb clip's seconds: the ball swelling on its spinnerets, each
-- front blade driven into the floor to brace and pulled out again, the net thrown, and the net landing on the body.
local function webBeats(api: Types.TApi, scene: TScene, snared: TSnared, snare: TData.TEnemySnare, now: number)
	local boss = scene.Boss
	local id = boss.InstanceId
	local player = scene.Player
	local at, hitAt = snared.At, snared.HitAt
	local spitAt = at + snare.Spit
	local spinnerets = boss.Kit.Spinnerets or Vector3.zero
	if once(scene, "Web", now, at) then
		EnemiesController.StopClip(id, "ExecuteStalk", Tune.STALK_FADE)
		EnemiesController.PlayClip(id, "ExecuteWeb", { Fade = SPIDER.SEAM })
		local tail = api.BonePosition(boss, "Tail")
		if tail then spiderSounds.Play("Swell", tail, id) end
	end
	if once(scene, "Swell", now, at + SPIDER.SWELL[1]) then
		-- Wound where it can be seen, on the point it hangs from in its Brood, until the tail whips it away.
		spiderFx.Wind(function()
			local tail = api.BoneFrame(boss, "Tail")
			if not tail or scenes[player] ~= scene or TimeCore.EnemyClock > spitAt + 0.2 then return nil, nil end
			return tail:PointToWorldSpace(spinnerets), -tail.ZVector
		end, SPIDER.SWELL[2] - SPIDER.SWELL[1], SPIDER.BALL, true)
	end
	for _, side in BLADE_SIDES do
		local brace = SPIDER.BRACE[side]
		local isDown = once(scene, SPIDER_BEATS.Brace[side], now, at + brace[1])
		local isOut = once(scene, SPIDER_BEATS.Wrench[side], now, at + brace[2])
		if not isDown and not isOut then continue end
		local tip = api.BonePosition(boss, BLADE_TIPS[side])
		local floor, normal, color = floorUnder(tip or scene.Frame.Position)
		if not tip or not floor then continue end
		if isDown then
			spiderFx.Stab(floor, normal, color)
			spiderSounds.Play("Stab", floor, id)
		else
			spiderFx.Wrench(floor, normal, color)
			spiderSounds.Play("BladeFree", floor, id)
		end
	end
	if once(scene, "Cast", now, spitAt) then
		local tail = api.BoneFrame(boss, "Tail")
		local caught = crawledTo(scene, hitAt)
		if tail then
			local from = tail:PointToWorldSpace(spinnerets) - tail.ZVector * (SPIDER.BALL.Max * 0.75)
			spiderSounds.Play("Cast", from, id)
			-- What its landing draws and plays is the Netted beat's, on the scene's own clock.
			spiderFx.Cast(from, floorUnder(caught) or caught, math.max(hitAt - now, 0.05), SPIDER.NET, function() end)
		end
	end
	if once(scene, "Netted", now, hitAt) then
		local root = scene.Root
		spiderFx.Lace(player, legsOf(scene))
		playLimbs(scene, "Webbed", 0.1)
		if root then
			thud(root.Position, Tune.FELL_THUD, scene.Skin)
			spiderSounds.Play("WebLand", root.Position, id)
			bodySound("Netted", root.Position)
			impact(api, scene, root.Position, Tune.NETTED)
		end
		scene.Jolt = math.max(scene.Jolt, 0.6)
	end
end

-- Its line at `now`, on its ExecuteLine clip's seconds and then its reel's: spat onto the body, snapped tight, and
-- each blade as it takes it.
local function lineBeats(api: Types.TApi, scene: TScene, snared: TSnared, now: number)
	local boss = scene.Boss
	local id = boss.InstanceId
	local player = scene.Player
	local lineAt, reelAt = snared.LineAt, snared.ReelAt
	if once(scene, "LineClip", now, lineAt) then
		EnemiesController.PlayClip(id, "ExecuteLine", { Fade = SPIDER.SEAM })
		EnemiesController.StopClip(id, "ExecuteWeb", SPIDER.SEAM)
	end
	if once(scene, "LineSpit", now, lineAt + SPIDER.LINE_SPIT) then
		local mouth = mouthOf(api, scene)
		local root = scene.Root
		if mouth and root then
			spiderFx.Spit(mouth, root.Position)
			spiderSounds.Play("Shoot", mouth, id)
		end
		spiderFx.Line(player, function()
			return linePoints(api, scene, snared)
		end)
	end
	if once(scene, "Taut", now, lineAt + SPIDER.LINE_TAUT) then
		spiderFx.LineRing(player)
		playLimbs(scene, "Hauled", Tune.LIMB_FADE)
		local root = scene.Root
		if root then
			spiderSounds.Play("Taut", root.Position, id)
			bodySound("Yanked", root.Position)
			impact(api, scene, root.Position, Tune.YANKED)
		end
		scene.Jolt = math.max(scene.Jolt, 0.5)
	end
	if once(scene, "ReelClip", now, reelAt) then
		EnemiesController.PlayClip(id, "ExecuteReel", { IsLooped = true, Fade = 0.1 })
		EnemiesController.StopClip(id, "ExecuteLine", 0.1)
	end

	-- Its first take is the line's clip's own (LINE_TAKE), the rest the loop's, its left blade's first.
	for pull, beat in SPIDER_BEATS.Pull do
		local takes = if pull == 1 then lineAt + SPIDER.LINE_TAKE else reelAt + (pull - 1) * SPIDER.REEL / 2
		if not once(scene, beat, now, takes) then continue end
		local tip = api.BonePosition(boss, if pull % 2 == 1 then BLADE_TIPS.L else BLADE_TIPS.R)
		if not tip then continue end
		spiderFx.Glint(tip)
		spiderSounds.Play("Reel", tip, id)
		impact(api, scene, tip, Tune.HAULED)
	end
end

-- Each of `names`' limbs clawing at the floor this frame (clawFx, of `kind`), and what is heard of it: a hand's
-- slap as it digs in, with the body's drag then ("Crawl": it pulls itself on) or as it tears loose ("Haul": it is
-- pulled off it).
local function clawLimbs(scene: TScene, names: { string }, kind: clawFx.TStyle, heard: ("Crawl" | "Haul")?)
	local root = scene.Root
	for _, name in names do
		local limb = scene.Limbs[name]
		if not limb then continue end
		local change = clawFx.Claw(limb, scene.FloorY, scene.Skin, kind)
		if not heard or not change or not root then continue end
		if change == "Down" then
			bodySound("Slap", limb.CFrame:PointToWorldSpace(HAND))
			if heard == "Crawl" then bodySound("Drag", root.Position) end
		elseif heard == "Haul" then
			bodySound("Drag", root.Position)
		end
	end
end

-- Every limb of the body on the floor at `now` claws at it, whenever its clip puts it there (the hauled hands are
-- down and dragged about 0.9 to 0.3 round the Hauled loop, never on a beat): skidding where a boss's blow threw it,
-- crawling for as long as it gets anywhere (its hands, its feet dragged behind), and hauled in by a snare's line by
-- its hands. A limb not clawed at a frame has come up.
local function clawBeats(scene: TScene, now: number, caughtAt: number)
	local landsAt = scene.ClaimedAt + scene.Flight
	if scene.Flight > 0 and now < landsAt + CRAWL.SKID_SECONDS then
		if now >= landsAt then clawLimbs(scene, CLAW_SKID, "Skid", nil) end
		return
	end
	local snared = scene.Snared
	if snared and now >= snared.LineAt + SPIDER.LINE_TAKE and now < snared.SceneAt then
		clawLimbs(scene, CLAW_HANDS, "Hand", "Haul")
		return
	end
	if now >= caughtAt or now < scene.CrawlAt + CRAWL.FROM then return end
	if BossesCore.CrawlDistance(now - scene.CrawlAt) >= scene.CrawlRoom then return end

	clawLimbs(scene, CLAW_HANDS, "Hand", "Crawl")
	clawLimbs(scene, CLAW_FEET, "Toe", nil)
end

-- A frame of the body before the scene's bone has it: where it is, its limbs on their clip's own time, its beats.
local function stepAwake(api: Types.TApi, scene: TScene, now: number)
	local snared = scene.Snared
	local snare = scene.Kit.Snare
	local caughtAt = if snared then snared.HitAt else math.huge
	local root = scene.Root
	if root then
		local floor = floorUnder(root.Position)
		if floor then
			scene.FloorY += (floor.Y - scene.FloorY) * Tune.FLOOR_FOLLOW
		end
		root.CFrame = bodyAt(scene, now)
	end
	crawlBeats(api, scene, now)
	clawBeats(scene, now, caughtAt)
	if snared and snare then
		webBeats(api, scene, snared, snare, now)
		lineBeats(api, scene, snared, now)
	end

	local playing = scene.Playing
	local tracks = scene.Tracks
	local length = if playing then playing.Length else 0
	if not playing or length <= 0 then return end
	if playing == tracks.Crawl then
		playing.TimePosition = math.max(math.min(now, caughtAt) - scene.CrawlAt - CRAWL.FROM, 0) % length
	elseif playing == tracks.Webbed then
		playing.TimePosition = math.clamp(now - caughtAt, 0, length - 0.01)
	elseif playing == tracks.Hauled and snared then
		playing.TimePosition = (now - snared.ReelAt - SPIDER.HAULED_FROM) % length
	end
end

-- The T-Rex's feet put down as the clock passes each of `steps` (side, second), `beats` their names; the first
-- `heavy` of them are ones it is thrown back onto.
local function trexSteps(api: Types.TApi, scene: TScene, steps: { { any } }, beats: { string }, heavy: number)
	for index, step in steps do
		if not due(scene, beats[index], step[2]) then continue end
		local toe = api.BonePosition(scene.Boss, TREX_TOES[step[1]])
		local floor, normal, color = floorUnder(toe or scene.Frame.Position)
		if not toe or not floor then continue end
		trexFx.Footfall(floor, normal, color, if index <= heavy then Tune.STAGGER_WEIGHT else Tune.STEP_WEIGHT)
		trexSounds.Play("Step", floor, scene.Boss.InstanceId)
		impact(api, scene, floor, Tune.STEP)
	end
end

-- A cue of the T-Rex's own at its mouth, once (`beat` its name): it builds into its moment, `at`, so it is started
-- its lead before (trexSounds.Lead).
local function trexVoice(api: Types.TApi, scene: TScene, beat: string, name: string, at: number)
	if not due(scene, beat, at - trexSounds.Lead(name)) then return end
	local mouth = mouthOf(api, scene)
	if mouth then trexSounds.Play(name, mouth, scene.Boss.InstanceId) end
end

-- A cue of the scene's body (its clothes), once, where the body is.
local function bodyCue(scene: TScene, beat: string, name: string, at: number)
	if not due(scene, beat, at) then return end
	local root = scene.Root
	if root then trexSounds.Play(name, root.Position, scene.Boss.InstanceId) end
end

-- What both of the T-Rex's endings share, up to the body in the air over its open mouth.
local function trexOpening(api: Types.TApi, scene: TScene)
	local id = scene.Boss.InstanceId
	-- Its leg hauled up before the stamp: the fight's own cue for it.
	trexVoice(api, scene, "Lift", "StompLift", 0)
	bodyCue(scene, "KickedUp", "ClothAir", TREX.AIR[1])
	bodyCue(scene, "TossedUp", "ClothAir", TREX.AIR[2])
	if due(scene, "Stamp", TREX.STAMP) then
		local toe = api.BonePosition(scene.Boss, TREX_TOES.R)
		local floor, normal, color = floorUnder(toe or scene.Frame.Position)
		local at = floor or scene.Frame.Position
		if floor then trexFx.Stomp(floor, normal, color, Tune.STAMP_SIZE) end
		-- The floor kicks under the body, which leaves it trailing bits of itself.
		local skin = colorOf(scene, "Torso")
		local under, underNormal, underColor = floorUnder(scene.Frame:PointToWorldSpace(scene.Kit.Lie.Position))
		if under then trexFx.Tossed(under, underNormal, underColor, skin) end
		trexFx.Flung(bodyOf(scene, TREX.CATCH), TREX.CATCH - TREX.STAMP, skin)
		trexSounds.Play("Stomp", at, id)
		impact(api, scene, at, Tune.STAMP)
		scene.Jolt = 1
	end
	trexVoice(api, scene, "CatchBite", "Bite", TREX.CATCH)
	if due(scene, "Catch", TREX.CATCH) then
		local mouth, forward = mouthOf(api, scene)
		if mouth and forward then
			local skin = colorOf(scene, "Torso")
			trexFx.Chomp(mouth, forward, skin, Tune.CATCH_BITE)
			-- Worried until the toss: what comes off the body is flung along every swing.
			local jaws = jawsOf(api, scene, TREX.TOSS)
			trexFx.Worry(function()
				return (jaws())
			end, TREX.TOSS - TREX.CATCH, skin)
			impact(api, scene, mouth, Tune.CATCH)
		end
		scene.Jolt = 1
	end
	trexSteps(api, scene, TREX.BRACE_STEPS, TREX_BEATS.BraceStep, 0)
	-- Worried like a dog's toy: a snarl into it, and every swing felt as its head comes round.
	trexVoice(api, scene, "Snarl", "Worry", TREX.SHAKE)
	for index, at in TREX.SWINGS do
		if not due(scene, TREX_BEATS.Swing[index], at) then continue end
		local mouth = mouthOf(api, scene)
		if mouth then impact(api, scene, mouth, Tune.WORRY) end
		scene.Jolt = math.max(scene.Jolt, 0.3)
	end
	trexVoice(api, scene, "TossSwing", "Toss", TREX.TOSS)
	if due(scene, "Tossed", TREX.TOSS) then
		trexFx.Flung(bodyOf(scene, TREX.GULP), TREX.GULP - TREX.TOSS, colorOf(scene, "Torso"))
	end
end

-- Where the T-Rex's swallow is by how far down (0 its jaws, 1 its ribs): along its neck, from its bones each frame.
local function trexGullet(api: Types.TApi, scene: TScene): (share: number) -> Vector3?
	local stretches = #TREX.NECK
	return function(share: number): Vector3?
		local along = math.clamp(share, 0, 1) * stretches
		local index = math.min(math.floor(along), stretches - 1)
		local from = if index == 0 then mouthOf(api, scene) else api.BonePosition(scene.Boss, TREX.NECK[index])
		local to = api.BonePosition(scene.Boss, TREX.NECK[index + 1])
		if not from or not to or scenes[scene.Player] ~= scene then return nil end
		return from:Lerp(to, along - index)
	end
end

-- The spikes of the T-Rex's back, from its neck to its tail.
local function trexBack(api: Types.TApi, scene: TScene): () -> { Vector3 }?
	return function(): { Vector3 }?
		if scenes[scene.Player] ~= scene then return nil end
		local spikes = table.create(#TREX.BACK)
		for _, spike in TREX.BACK do
			local at = api.BonePosition(scene.Boss, spike[1])
			if at then table.insert(spikes, at + UP * spike[2]) end
		end
		return spikes
	end
end

-- Its kill: the jaws shut on the body as it comes down, two more bites, the swallow, the bricks hacked back out.
local function trexKill(api: Types.TApi, scene: TScene)
	trexVoice(api, scene, "GulpBite", "Bite", TREX.GULP)
	if due(scene, "Gulp", TREX.GULP) then
		local mouth, forward = mouthOf(api, scene)
		if mouth and forward then
			trexFx.Chomp(mouth, forward, colorOf(scene, "Torso"), Tune.GULP_BITE)
			impact(api, scene, mouth, Tune.BITE)
		end
		scene.Jolt = 1
	end
	for index, at in TREX.CRUNCH do
		if not due(scene, TREX_BEATS.Crunch[index], at) then continue end
		local mouth, forward = mouthOf(api, scene)
		if mouth and forward then
			-- The head goes in on the first, the rest on the second: each throws what it bites through.
			trexFx.Chomp(mouth, forward, colorOf(scene, if index == 1 then "Head" else "Left Leg"), Tune.CRUNCH_BITE)
			trexSounds.Play("Crunch", mouth, scene.Boss.InstanceId)
			impact(api, scene, mouth, Tune.CHEW)
		end
		scene.Jolt = math.max(scene.Jolt, 0.6)
	end
	if due(scene, "Swallow", TREX.SWALLOW) then
		trexFx.Swallow(trexGullet(api, scene), TREX.GULLET, trexBack(api, scene))
		local mouth = mouthOf(api, scene)
		if mouth then
			trexSounds.Play("Swallow", mouth, scene.Boss.InstanceId)
			impact(api, scene, mouth, Tune.SWALLOW)
		end
	end
	local spit = scene.Kit.Spit
	if spit then
		trexVoice(api, scene, "Hack", "Hack", spit)
		if due(scene, "Hacked", spit) then
			local mouth, forward = mouthOf(api, scene)
			if mouth and forward then
				trexFx.Hack(mouth, forward)
				-- The bricks leaving its mouth: its own wet burst, in place of the downed kit's (spitBody).
				trexSounds.Play("Spit", mouth, scene.Boss.InstanceId)
			end
		end
		if due(scene, "Piled", spit + TREX.SPILL) then
			local floor, normal, color = floorUnder(scene.Frame:PointToWorldSpace(scene.Kit.Land.Position))
			if floor then trexFx.Dropped(floor, normal, color, Tune.PILE_THUD) end
		end
	end
	trexSteps(api, scene, TREX.KILL_STEPS, TREX_BEATS.KillStep, 0)
end

-- Its escape: the player down in its jaws, the blast in its chest, thrown back onto its heels, coughing, home.
local function trexEscape(api: Types.TApi, scene: TScene)
	local id = scene.Boss.InstanceId
	local kit = scene.Kit
	trexVoice(api, scene, "JawsOpen", "ChompDraw", TREX.GAPE)
	bodyCue(scene, "Woken", "ClothAir", TREX.WOKEN)
	bodyCue(scene, "Reach", "ClothReach", TREX.REACH)
	bodyCue(scene, "Hurl", "ClothThrow", TREX.HURL)
	if due(scene, "Jaws", TREX.LAND) then
		local mouth, forward = mouthOf(api, scene)
		if mouth and forward then
			trexFx.Brace(mouth, forward)
			trexSounds.Play("JawsHeld", mouth, id)
			-- Their feet come down on its teeth.
			trexSounds.Play("FeetLand", mouth, id)
			impact(api, scene, mouth, Tune.JAWS)
		end
		-- Held open against its bite until the blast: its jaw hinge grinds.
		trexFx.Strain(trexBone(api, scene, "Jaw", 0), TREX.BOOM - TREX.LAND)
		scene.Jolt = math.max(scene.Jolt, 0.6)
	end
	-- The fuse catches as their hand closes on the bundle, and burns until it goes off (the bundle is gone then).
	if due(scene, "Fuse", DYNAMITE.GRAB) then
		local held = scene.Dynamite
		if held then
			trexSounds.Play("Grab", held.Root.Position, id)
			trexSounds.Play("Fuse", held.Root.Position, id)
		end
		trexFx.Fuse(function()
			local dynamite = scene.Dynamite
			return if dynamite then dynamite.Root.CFrame:PointToWorldSpace(TREX.FUSE_TIP) else nil, nil
		end, TREX.BOOM - DYNAMITE.GRAB)
	end
	if due(scene, "Primed", TREX.BOOM - TREX.PRIME) then
		local chest = api.BonePosition(scene.Boss, "Chest")
		if chest then
			trexFx.Primed(chest)
			-- The blast is PRIME into its cue.
			trexSounds.Play("Blast", chest, id)
		end
	end
	if due(scene, "Boom", TREX.BOOM) then
		local chest = api.BonePosition(scene.Boss, "Chest") or scene.Frame.Position
		local vents: { trexFx.TVent } = {}
		local mouth, forward = mouthOf(api, scene)
		if mouth and forward then table.insert(vents, { At = mouth, Out = forward, Share = 1 }) end
		for side = -1, 1, 2 do
			local socket, out = trexSocket(api, scene, side)
			if socket and out then table.insert(vents, { At = socket, Out = out, Share = TREX.SOCKET_JET }) end
			trexFx.Smoulder(function()
				return trexSocket(api, scene, side)
			end, kit.EscapeLength - TREX.BOOM, TREX.SMOKE.Socket)
		end
		trexFx.Blast(chest, vents)
		local floor = floorUnder(chest)
		if floor then trexFx.Wave(floor, TREX.BLAST_WAVE[1], TREX.BLAST_WAVE[2], 1) end
		-- Fire roars out of its jaws as it is thrown back, and licks out of its sockets.
		trexFx.Flame(jawsOf(api, scene), TREX.FLAME, 1)
		for side = -1, 1, 2 do
			trexFx.Flame(function()
				return trexSocket(api, scene, side)
			end, TREX.FLAME * TREX.SOCKET_JET, TREX.SOCKET_JET)
		end
		-- It smokes from then on, and the player is blown clear trailing it.
		trexFx.Smoulder(jawsOf(api, scene), kit.EscapeLength - TREX.BOOM, TREX.SMOKE.Jaws)
		trexFx.Smoulder(trexBone(api, scene, "Chest", 0), kit.EscapeLength - TREX.BOOM, TREX.SMOKE.Chest)
		trexFx.Blown(bodyOf(scene, kit.Landing), kit.Landing - TREX.BOOM, colorOf(scene, "Torso"))
		trexSounds.Play("Hurt", chest, id)
		impact(api, scene, chest, Tune.BOOM)
		scene.Jolt = 1
	end
	trexSteps(api, scene, TREX.ESCAPE_STEPS, TREX_BEATS.EscapeStep, TREX.STAGGER_STEPS)
	if due(scene, "Landing", kit.Landing) then
		local stand = scene.Frame:PointToWorldSpace(kit.Stand.Position)
		local floor, normal, color = floorUnder(stand)
		if floor then trexFx.Dropped(floor, normal, color, Tune.FEET_THUD) end
		trexSounds.Play("FeetLand", floor or stand, id)
		impact(api, scene, stand, Tune.LANDING)
	end
	for index, at in TREX.COUGHS do
		trexVoice(api, scene, TREX_BEATS.Cough[index], "Cough", at)
		if not due(scene, TREX_BEATS.Puff[index], at) then continue end
		local mouth, forward = mouthOf(api, scene)
		if mouth and forward then trexFx.Cough(mouth, forward) end
	end
	trexVoice(api, scene, "ShakeOff", "ShakeOff", TREX.SHAKE_OFF)
end

-- ============================== The escape's explosives ==============================

local function dropDynamite(scene: TScene)
	local dynamite = scene.Dynamite
	if not dynamite then return end
	dynamite.Hold:Destroy()
	dynamite.Model:Destroy()
	scene.Dynamite = nil
end

-- The bundle, small, on the back of the scene's body. In the world beside that body, not inside it: a body cut into
-- its bricks would take the sticks too. The Weld lives under the body's part, outside the bundle, so sizing the
-- bundle leaves where it is held alone.
local function buildDynamite(scene: TScene, puppet: Model): TDynamite?
	local torso, arm = puppet:FindFirstChild("Torso"), puppet:FindFirstChild("Left Arm")
	if not torso or not torso:IsA("BasePart") or not arm or not arm:IsA("BasePart") then return nil end
	local models = ReplicatedStorage:FindFirstChild("Models")
	local template = if models then models:FindFirstChild("Dynamite") else nil
	local model = if template and template:IsA("Model") then template:Clone() else nil
	local root = if model then model.PrimaryPart else nil
	if not model or not root then
		warn("[Execution] no ReplicatedStorage.Models.Dynamite; the escape's explosives are not drawn")
		if model then model:Destroy() end
		return nil
	end

	local hold = Instance.new("Weld")
	hold.Name = "Dynamite"
	hold.Part0 = torso
	hold.Part1 = root
	hold.C0 = DYNAMITE.BACK
	hold.Parent = torso
	model:ScaleTo(DYNAMITE.SMALL)
	model.Parent = Workspace

	local dynamite: TDynamite = {
		Model = model,
		Root = root,
		Stage = "Back",
		MadeAt = scene.Clock,
		Size = DYNAMITE.SMALL,
		Hold = hold,
		Arm = arm,
		Taken = DYNAMITE.GRIP,
		Settled = 0,
		IsIn = false,
		LetGo = root.CFrame,
		Spin = scene.Frame:VectorToWorldSpace(DYNAMITE.SPIN_AXIS),
	}
	scene.Dynamite = dynamite
	return dynamite
end

-- In the hand: taken from where it hangs on the back, then settled into the grip. Where it hangs is worked out from
-- the body, not read off the bundle: made this frame, its Weld has not moved it yet.
local function carryDynamite(dynamite: TDynamite, held: number)
	local hold, arm = dynamite.Hold, dynamite.Arm
	if dynamite.Stage == "Back" then
		local back = hold.Part0 :: BasePart
		dynamite.Stage = "Hand"
		dynamite.Taken = arm.CFrame:ToObjectSpace(back.CFrame * DYNAMITE.BACK)
		hold.Part0 = arm
		hold.C0 = dynamite.Taken
		hold.Parent = arm
	end

	local settled = smooth(held / DYNAMITE.SETTLE)
	if settled == dynamite.Settled then return end
	dynamite.Settled = settled
	hold.C0 = dynamite.Taken:Lerp(DYNAMITE.GRIP, settled)
end

-- Thrown: let go where the hand has it, then along the line into the chest, tumbling.
local function flyDynamite(api: Types.TApi, scene: TScene, dynamite: TDynamite, since: number)
	local root = dynamite.Root
	if dynamite.Stage ~= "Thrown" then
		dynamite.Stage = "Thrown"
		dynamite.LetGo = root.CFrame
		dynamite.Hold:Destroy()
		root.Anchored = true
	end

	local letGo = dynamite.LetGo
	local count = 1
	table.clear(flight)
	flight[1] = letGo.Position
	for _, spot in DYNAMITE.PATH do
		local bone = api.BoneFrame(scene.Boss, spot.Bone)
		if not bone then continue end
		count += 1
		flight[count] = bone:PointToWorldSpace(spot.At)
	end
	if count < 2 then return end

	if since >= DYNAMITE.IN and not dynamite.IsIn then
		dynamite.IsIn = true
		for _, part in dynamite.Model:GetDescendants() do
			unsee(part)
		end
	end

	local share = since / (TREX.BOOM - DYNAMITE.THROW)
	root.CFrame = CFrame.new(through(flight, share * (1 + DYNAMITE.FAST * (1 - share))))
		* CFrame.fromAxisAngle(dynamite.Spin, DYNAMITE.SPIN * since)
		* letGo.Rotation
end

-- The T-Rex's escape's explosives this frame: on the player's back as they wake, taken by their left hand, thrown
-- down its throat, gone as they go off. On the back and settled in the hand its Weld carries it and nothing is
-- written.
local function stepDynamite(api: Types.TApi, scene: TScene)
	local clock = scene.Clock
	local puppet = scene.Puppet
	if not puppet or clock >= TREX.BOOM then
		dropDynamite(scene)
		return
	end
	if clock < scene.Kit.Trigger then return end
	local dynamite = scene.Dynamite
	if not dynamite then
		-- Made once, and not from the throw on (an escape told that late): there is nothing in the hand to throw.
		if scene.Done.Dynamite or clock >= DYNAMITE.THROW then return end
		scene.Done.Dynamite = true
		dynamite = buildDynamite(scene, puppet)
		if not dynamite then return end
	end

	local size = DYNAMITE.SMALL + (1 - DYNAMITE.SMALL) * smooth((clock - dynamite.MadeAt) / DYNAMITE.GROW)
	if not dynamite.IsIn then
		size *= 1 - (1 - DYNAMITE.SMALL) * smooth((clock - DYNAMITE.THROW) / DYNAMITE.IN)
	end
	if size ~= dynamite.Size then
		dynamite.Size = size
		dynamite.Model:ScaleTo(size)
	end
	if clock >= DYNAMITE.THROW then
		flyDynamite(api, scene, dynamite, clock - DYNAMITE.THROW)
	elseif clock >= DYNAMITE.GRAB then
		carryDynamite(dynamite, clock - DYNAMITE.GRAB)
	end
end

-- ============================== The escape's player ==============================

-- The player awake in its grip; and for an escape with a gun, the gun out of nowhere into the hand and each shot into
-- the mouth: the gun's own flash, sound and bullet, the boss's light where it goes in, its cry.
local function playerShots(api: Types.TApi, scene: TScene)
	local kit = scene.Kit
	-- Awake in its grip: the revive's own light on the body, so the whole squad sees why this one fights back.
	if due(scene, "Wake", kit.Trigger) then
		local root = scene.Root
		if root then reviveFx.Spark(root.Position, if setOf(scene) == "Spider" then SILK else nil) end
	end
	local draw, shots = kit.Draw, kit.Shots
	if not draw or not shots then return end
	local muzzle = scene.Muzzle
	local id = scene.Boss.InstanceId
	local isSpider = scene.Boss.Data.AnimationSet == "Spider"
	if due(scene, "Draw", draw) then
		for _, part in scene.GunParts do
			part.LocalTransparencyModifier = 0
		end
		if muzzle then spiderFx.Glint(muzzle.WorldPosition) end
		local root = scene.Root
		if root and isSpider then spiderSounds.Play("Draw", root.Position, id) end
	end
	for index, at in shots do
		if not due(scene, `Shot{index}`, at) then continue end
		local mouth = mouthOf(api, scene)
		if not mouth then continue end
		local gun = scene.Gun
		if gun and muzzle then
			local isOwn = scene.Player == LocalPlayer
			WeaponController.ShowShot(
				gun,
				muzzle,
				mouth,
				{ Data = scene.Boss.Data, Damage = gun.Damage, IsOwn = isOwn, At = mouth }
			)
		end
		local back = if muzzle then muzzle.WorldPosition - mouth else UP
		-- The first bursts the web she holds there.
		if isSpider and index == 1 then spiderFx.PopBall(scene) end
		spiderFx.MawHit(mouth, back, Tune.SHOT_SIZES[index] or 1)
		if index == #shots then spiderFx.Smoke(jawsOf(api, scene), kit.EscapeLength - at) end
		if isSpider then
			-- Each shot its own take, in order (the last breaks a fang), and a cry for all but the last (its shriek).
			spiderSounds.PlayTake("MawHit", index, mouth, id)
			if index < #shots then spiderSounds.Play("Hurt", mouth, id) end
		else
			trexSounds.Play("Hurt", mouth, id)
		end
		impact(api, scene, mouth, Tune.SHOT)
		scene.Jolt = math.max(scene.Jolt, 0.55)
	end
end

-- The new body shown and the scene's taken away.
local function showNewBody(scene: TScene)
	if scene.HiddenConnection then scene.HiddenConnection:Disconnect() end
	scene.HiddenConnection = nil
	if scene.WornConnection then scene.WornConnection:Disconnect() end
	scene.WornConnection = nil
	for instance, transparency in scene.Hidden do
		if instance.Parent then (instance :: any).Transparency = transparency end
	end
	table.clear(scene.Hidden)
	scene.NewBody = nil
	local puppet = scene.Puppet
	if puppet then puppet:Destroy() end
	scene.Puppet = nil
	scene.Root = nil
end

-- The scene's body onto the player's new one, part for part, then the new one in its place. The new body is the
-- server's: it stands where the clip stood the scene's, so this is a change of pose, not of place.
local function stepSwap(scene: TScene)
	local puppet, body, startedAt = scene.Puppet, scene.NewBody, scene.SwapAt
	if not puppet or not body or not startedAt then return end
	local u = smooth((os.clock() - startedAt) / Tune.SWAP)
	for part, from in scene.SwapFrom do
		local onto = body:FindFirstChild(part.Name)
		if onto and onto:IsA("BasePart") then part.CFrame = from:Lerp(onto.CFrame, u) end
	end
	if u >= 1 then showNewBody(scene) end
end

local function beginSwap(scene: TScene)
	local puppet = scene.Puppet
	if not puppet or scene.SwapAt then return end
	scene.SwapAt = os.clock()
	for _, name in BODY_PARTS do
		local part = puppet:FindFirstChild(name)
		if not part or not part:IsA("BasePart") then continue end
		-- Anchored, so each is placed by hand; what it wears and holds is welded to it and follows.
		part.Anchored = true
		scene.SwapFrom[part] = part.CFrame
	end
end

-- ============================== The scene ==============================

local function finish(scene: TScene)
	scenes[scene.Player] = nil
	-- A boss can have a body waiting its turn (or already stalked: this client's clock runs a ping behind the
	-- server's) while this one ends: the boss's voice, clips and drool are that one's then.
	local isNext, isNextStalked = false, false
	for _, other in scenes do
		if other.Boss ~= scene.Boss then continue end
		isNext = true
		isNextStalked = isNextStalked or other.IsStalking
	end
	if not isNext then EnemiesController.Hush(scene.Boss.InstanceId, false) end
	if not isNextStalked then EnemiesController.StopClip(scene.Boss.InstanceId, "ExecuteStalk", Tune.STALK_FADE) end
	if scene.Snared and scene.Stage == "Lying" then
		-- Cut short in its snare: whichever of its clips was on lets go.
		for _, clip in SNARE_CLIPS do
			EnemiesController.StopClip(scene.Boss.InstanceId, clip, Tune.STALK_FADE)
		end
	end
	if scene.IsStalking and not isNextStalked then
		trexFx.DroolOver()
		trexSounds.FadeOut(scene.Boss.InstanceId, TREX.HUSH)
	end
	stopWatching(scene)
	if scene.NewBody then showNewBody(scene) end
	if scene.HiddenConnection then scene.HiddenConnection:Disconnect() end
	if scene.WornConnection then scene.WornConnection:Disconnect() end
	if scene.Puppet then scene.Puppet:Destroy() end
	-- The cocoon ends once its body is gone, and a destroyed part still says where it was.
	scene.Root = nil
	dropDynamite(scene)
end

-- The player's body, just killed, is the boss's: copied where it stood, to go down on its front where a boss standing
-- at `spot` and facing `yaw` would have it lie, its head away from that. This client's own: the scene has the view
-- from now.
local function claim(boss: Types.TBoss, kit: TData.TEnemyExecution, player: Player, spot: Vector3, yaw: number)
	local old = scenes[player]
	if old then finish(old) end
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not character or not root or not root:IsA("BasePart") then return end

	local frame = CFrame.new(spot) * CFrame.Angles(0, yaw, 0)
	local heading = frame.ZVector
	local now = TimeCore.EnemyClock
	local scene: TScene = {
		Player = player,
		Boss = boss,
		Kit = kit,
		Frame = frame,
		Stage = "Lying",
		Prone = prone(frame:PointToWorldSpace(kit.Lie.Position), heading),
		Heading = heading,
		FloorY = spot.Y,
		CrawlRoom = 0,
		CrawlAt = now,
		Flight = 0,
		ThreadEnd = nil,
		WarmStep = 0,
		IsCut = false,
		Snared = nil,
		TakenFrom = nil,
		IsStalking = false,
		StalkAt = 0,
		DripAt = 0,
		Clip = "ExecuteKill",
		IsEscape = false,
		ClaimedAt = now,
		StartedAt = 0,
		Clock = 0,
		FellFrom = root.CFrame,
		Puppet = nil,
		Root = nil,
		Limbs = {},
		Skin = WHITE,
		Tracks = {},
		Playing = nil,
		Gun = nil,
		GunParts = {},
		Muzzle = nil,
		Dynamite = nil,
		NewBody = nil,
		Hidden = {},
		HiddenConnection = nil,
		WornConnection = nil,
		SwapAt = nil,
		SwapFrom = {},
		Done = {},
		Jolt = 0,
		BossHead = nil,
	}
	buildPuppet(scene, character)
	-- No copy to play it on: the body bursts as any other (DownedController, which asks Has).
	if not scene.Puppet then return end
	scenes[player] = scene
	-- The scene and the wait before it have the boss's voice: no idle groan of the crowd's over them.
	EnemiesController.Hush(boss.InstanceId, true)
	if player ~= LocalPlayer then return end

	local camera = Workspace.CurrentCamera
	view.Eye = camera.CFrame.Position
	view.Look = root.Position
	view.Fov = camera.FieldOfView
	watching = scene
	follow = nil
	-- The last scene's view may still be letting things back: at once, under this one's.
	if sight then clearView.Release(sight, true) end
	sight = clearView.new(boss.InstanceId, false, true)
	CameraController.Script(cameraStep)
end

-- The body is awake: it crawls from where the claim laid it toward `ends`, its crawl's clock starting `delay` after
-- the claim. With a delay it is thrown there first: in the air for what of it is not its skid and its daze.
local function crawl(scene: TScene, ends: Vector3, delay: number)
	local way = (ends - scene.Prone.Position) * Vector3.new(1, 0, 1)
	scene.CrawlRoom = way.Magnitude
	scene.CrawlAt = scene.ClaimedAt + delay
	scene.Flight = if delay > 0 then math.max(delay - CRAWL.SKID_SECONDS - CRAWL.DAZE + CRAWL.FALL, 0.1) else 0
end

-- The boss stands at `spot` facing `yaw` and throws its web: when its net lands is worked out as the server does
-- (its time in the air is by how far off the body will have crawled), and that is as far as the body crawls. From
-- there the haul brings it onto the scene's own spot before the boss.
local function ensnare(scene: TScene, spot: Vector3, yaw: number)
	local snare = scene.Kit.Snare
	if not snare or scene.Snared then return end
	local frame = CFrame.new(spot) * CFrame.Angles(0, yaw, 0)
	local now = TimeCore.EnemyClock
	local hitAt = now
	local caught = scene.Prone.Position
	for _ = 1, 2 do
		local far = ((caught - spot) * Vector3.new(1, 0, 1)).Magnitude
		hitAt = now + snare.Spit + BossesCore.NetFlight(scene.Boss.Data, far)
		caught = crawledTo(scene, hitAt)
	end
	scene.CrawlRoom = math.min(scene.CrawlRoom, BossesCore.CrawlDistance(hitAt - scene.CrawlAt))

	local off = (caught - spot) * Vector3.new(1, 0, 1)
	local along = off.Magnitude
	local sums = haulOf()
	local restAll, ownAll = sums.Rest[#sums.Rest], sums.Own[#sums.Own]
	local lie = scene.Kit.Lie.Position.Z
	local total = along + SPIDER.SKID - SPIDER.YANK - lie
	local last = SPIDER.REEL_FAR - (lie - SPIDER.ANKLE)
	-- Too near for the last blade to have a share of its own: one even haul.
	local isShort = total - last < restAll * 0.2
	local lineAt = hitAt + SPIDER.LINE_WAIT
	scene.Snared = {
		Frame = frame,
		At = now,
		HitAt = hitAt,
		LineAt = lineAt,
		ReelAt = lineAt + SPIDER.LINE,
		SceneAt = lineAt + SPIDER.LINE + SPIDER.REEL_PULLS * SPIDER.REEL / 2,
		Way = if along > 1e-3 then off / along else frame.ZVector,
		Along = along,
		Share = if isShort then total / (restAll + ownAll) else (total - last) / restAll,
		LastShare = if isShort then total / (restAll + ownAll) else last / ownAll,
		From = scene.Heading,
		Points = {},
	}
end

-- The boss is in place: its clip starts, and the body is its from here.
local function start(scene: TScene, spot: Vector3, yaw: number)
	scene.Frame = CFrame.new(spot) * CFrame.Angles(0, yaw, 0)
	scene.Stage = "Scene"
	scene.StartedAt = TimeCore.EnemyClock
	EnemiesController.StopClip(scene.Boss.InstanceId, "ExecuteStalk", 0.2)
	EnemiesController.StopClip(scene.Boss.InstanceId, "ExecuteReel", 0.2)
	-- Its strings of spit let go as it goes to work.
	if scene.IsStalking then
		trexFx.DroolOver()
		trexSounds.FadeOut(scene.Boss.InstanceId, TREX.HUSH)
	end
	EnemiesController.PlayClip(scene.Boss.InstanceId, "ExecuteKill", { Fade = 0.2 })
end

-- The ending is the escape: both clips are the same up to the trigger, so the escape's take over at the kill's time
-- with nothing to blend; late (past the trigger), over a short blend.
local function escape(scene: TScene)
	if scene.IsEscape then return end
	scene.IsEscape = true
	local id = scene.Boss.InstanceId
	local at = clockOf(scene)
	local track =
		EnemiesController.PlayClip(id, "ExecuteEscape", { Fade = if at <= scene.Kit.Trigger then 0 else 0.15 })
	if track then track.TimePosition = at end
	EnemiesController.StopClip(id, "ExecuteKill", 0)
	scene.Clip = "ExecuteEscape"

	-- Its limbs too, once they are the scene's (a body still crawling into the scene takes the escape's then).
	local limbs = scene.Tracks.Escape
	if not limbs or scene.Playing ~= scene.Tracks.Kill then return end
	limbs:Play(0, 1, 0)
	limbs.TimePosition = at
	if scene.Playing then scene.Playing:Stop(0) end
	scene.Playing = limbs
end

-- A frame of one scene: the body where it lies or on the bone, its limbs on the clip's time, the beats thrown as the
-- clock passes them, and each ending's end.
local function step(api: Types.TApi, scene: TScene)
	local kit = scene.Kit
	local set = setOf(scene)
	local isSpider, isTRex = set == "Spider", set == "TRex"
	if watching == scene then scene.BossHead = api.BonePosition(scene.Boss, "Head") end
	local now = TimeCore.EnemyClock
	if scene.Stage == "Lying" then
		stepAwake(api, scene, now)
		-- The Spider Queen has nothing to drip: its jaws work, and its hunger is the web it throws.
		if isTRex and scene.IsStalking then trexHunger(api, scene) end
		return
	end

	local clock = clockOf(scene)
	scene.Clock = clock
	-- The body crawls on into the scene until the boss's clip takes it (TEnemyExecution.Take), then goes onto the
	-- bone: the boss is still blending into its clip before that, and the bone carries it nowhere yet. A body that
	-- was hauled in has the scene's limbs from the start; one still crawling, as it is taken.
	local take = kit.Take or Tune.TAKE
	local root = scene.Root
	local isTaken = clock >= take[1]
	if not isTaken then stepAwake(api, scene, now) end
	if (isTaken or kit.Snare) and not scene.Done.Limbs then
		scene.Done.Limbs = true
		playLimbs(scene, if scene.IsEscape then "Escape" else "Kill", Tune.LIMB_FADE)
	end
	local playing = scene.Playing
	local isScenes = playing == scene.Tracks.Kill or playing == scene.Tracks.Escape
	if playing and isScenes and playing.Length > 0 then playing.TimePosition = math.min(clock, playing.Length) end
	if root and isTaken and not scene.SwapAt then
		local from = scene.TakenFrom
		if not from then
			from = root.CFrame
			scene.TakenFrom = from
		end
		local carried = api.BoneFrame(scene.Boss, "Victim")
		root.CFrame = if carried then from:Lerp(carried, easeOut((clock - take[1]) / (take[2] - take[1]))) else from
	end

	if isSpider then
		spiderOpening(api, scene)
	elseif isTRex then
		trexOpening(api, scene)
	end
	if scene.IsEscape then
		if isSpider then
			spiderEscape(api, scene)
		elseif isTRex then
			trexEscape(api, scene)
			stepDynamite(api, scene)
		end
		playerShots(api, scene)
		if scene.NewBody and due(scene, "Swap", kit.StandAt) then beginSwap(scene) end
		stepSwap(scene)
		-- The view goes back as the clip stands the player up: their body is theirs a moment later.
		if clock >= kit.StandAt then stopWatching(scene) end
		if clock >= kit.EscapeLength then finish(scene) end
		return
	end

	if isSpider then
		windShut(api, scene)
		drinkDry(api, scene)
		swingDown(api, scene)
	elseif isTRex then
		trexKill(api, scene)
	end
	-- A body eaten: head first, gone, then back out as its bricks.
	local gone, spit = kit.Gone, kit.Spit
	if gone and isTRex and due(scene, "HeadIn", TREX.CRUNCH[1]) then swallowHead(scene) end
	if gone and due(scene, "Gone", gone) then swallowBody(scene) end
	if spit and due(scene, "Spit", spit) then spitBody(api, scene) end
	if due(scene, "Land", kit.LandAt) then
		-- Still a body here only when it was not eaten: it bursts into its pile where it comes down.
		if isSpider then burstCocoon(api, scene) end
		burstBody(scene)
	end
	-- The watcher's view outlasts the clip (the server holds the match's end for it).
	local isWatched = watching == scene
	local endsAt = if isWatched then BossesCore.KillViewEnd(setOf(scene), kit) else kit.KillLength
	if clock >= endsAt then finish(scene) end
end

-- ============================== What BossController hands on ==============================

-- A stage of `player`'s execution by `boss` (EExecutionStages): `spot` and `value` by stage.
function Execution.OnStage(boss: Types.TBoss?, player: Player?, stage: number, spot: Vector3, value: number)
	if not player then return end
	if stage == EExecutionStages.Claim then
		local kit = if boss then boss.Kit.Execution else nil
		if boss and kit then claim(boss, kit, player, spot, value) end
		return
	end

	-- A Kill needs nothing done: it is the clip already playing.
	local scene = scenes[player]
	if not scene then return end
	if stage == EExecutionStages.Crawl then
		crawl(scene, spot, value)
	elseif stage == EExecutionStages.Snare then
		ensnare(scene, spot, value)
	elseif stage == EExecutionStages.Approach then
		-- Coming to the body on its legs, or waiting over it: its jaws at work, the legs left to the walk.
		EnemiesController.PlayClip(
			scene.Boss.InstanceId,
			"ExecuteStalk",
			{ IsLooped = true, Fade = Tune.STALK_FADE, LeavesLegs = true }
		)
		scene.IsStalking = true
	elseif stage == EExecutionStages.Start then
		start(scene, spot, value)
	elseif stage == EExecutionStages.Escape then
		escape(scene)
	elseif stage == EExecutionStages.Abort then
		burstBody(scene)
		finish(scene)
	end
end

-- A new body of a player's. One whose body a scene has is breaking out of it (nothing else brings a claimed player
-- back): it is kept unseen until the scene's body has become it. It can get here before the server's word that the
-- ending is the escape, so that is not waited for.
function Execution.OnBody(character: Model)
	local player = Players:GetPlayerFromCharacter(character)
	local scene = if player then scenes[player] else nil
	if not scene or scene.NewBody or not scene.Puppet then return end
	scene.NewBody = character
	for _, instance in character:GetDescendants() do
		hide(instance, scene.Hidden)
	end
	scene.HiddenConnection = character.DescendantAdded:Connect(function(instance)
		-- What it is still putting on (accessories load after it) stays unseen until the swap too.
		hide(instance, scene.Hidden)
	end)
	for _, instance in wornLooks.Parts(character) do
		hide(instance, scene.Hidden)
	end
	-- Its pieces' folder may not be made yet: whatever comes into it is caught at the root of every folder.
	scene.WornConnection = wornLooks.Root().DescendantAdded:Connect(function(instance)
		local folder = wornLooks.Of(character)
		if folder and instance:IsDescendantOf(folder) then hide(instance, scene.Hidden) end
	end)
end

function Execution.OnPlayerGone(player: Player)
	local scene = scenes[player]
	if scene then finish(scene) end
end

-- A frame of every scene.
function Execution.Step(api: Types.TApi)
	for _, scene in scenes do
		step(api, scene)
	end

	-- A view given up: what was faded out of it comes back, and then there is nothing left to step.
	local released = sight
	if not released or watching then return end
	local now = os.clock()
	clearView.Settle(released, now - settledAt)
	settledAt = now
	if next(released.Faded) == nil then sight = nil end
end

return Execution
