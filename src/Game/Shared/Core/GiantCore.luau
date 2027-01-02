-- The giants that come up out of the great pool at waves 40, 60, 80 and 100 (PlanDeep.md section 2): what both sides agree on
-- about them, so the server times and hits (Server/Utils/coreGiant) what the client draws. Every time is seconds into his own
-- clips and every reach is studs from Root (Assets/models/Bosses/<Giant>/moves/FIGHT.md and clips.json).
--
-- HIS FRAME: Root stands in the middle of his pool at the height his hands rest on (DeepCore.PoolOf) and never leaves it. He
-- looks along +Z, up +Y, his left is +X. A turn is degrees off where he looks, + to his left; a facing is the map's: 0 = +Z,
-- 90 = +X, as Components.Yaw is in radians.
--
-- WHAT THE SERVER TELLS (Bosses.Move: boss, move, attack, from, to, value, tempo). Seconds run from when it is told, on the
-- enemies' clock. `from` is Root unless a line says otherwise. Every blow but the Sweep's is a ground warning of its own as well
-- (Enemies.Telegraph, which is the hitbox): these moves never say again what a warning shows.
--   Attack      he begins the clip TEnemy.Attacks[attack].AnimationName, facing the yaw in value, `tempo` times as long as
--               authored. `to`: the far end of a Slam's line; where a Spear's crystal is aimed as it begins (GiantThrow has the
--               last word). The Sweep's band is drawn from this move alone: GiantCore.Crystal.Sweep, struck by SweepTurn.
--   Turn        he steps round on the spot: value how far (radians, + to his left), `to` a point ahead of him once turned, `tempo`
--               as Attack's (0.8). Clip TurnL or TurnR and its degrees by value (45 and 90; the Molten Giant's 30, 60 and 120 too); his Root by GiantCore.TurnShare.
--   BreakOff    he breaks off the clip he is in: what it had still to do is gone, and what comes next is told at once.
--   GiantUnder  he is under the lava (Under's Gone): his light goes round and stops, value seconds from now, on the side he will
--               face, `to` a point ahead of it, `tempo` 1 round by his left and -1 by his right. Then Up begins (an Attack).
--   GiantThrow  the crystal in his hand will land on `to` value seconds from now (it leaves the hand at Spear.Throw), its circle
--               `tempo` wide. The Molten Giant's blades (Prisms) and his hammer's drips (Hammer) too, one move each, `attack` 1 up:
--               a blade leaves at Prisms.Offs[attack], a drip at Hammer.Hit. He throws up to three by the clip Prisms, four
--               and five by Prisms4 and Prisms5.
--   GiantWell   lava bursts up out of the floor at `to`, value seconds from now, over a circle `tempo` wide, and is gone. The last two
--               giants beside a fist, the first two beside a Slam, a Sweep or a Ray, against a squad on platforms.
--   LavaLies    lava lies from now for value seconds, patch number `attack` (1 to 255, his own count): a disc round `to`, `tempo`
--               its radius, when `from` is `to`; else a strip from `from` to `to`, `tempo` its width.
--   LavaCools   patch number `attack` cools now, before its time, over value seconds.
--   PoolRises   his pool runs over its edge: a ring of lava whose outer edge is `tempo` studs from Root now and goes out at value
--               studs a second, to GiantCore.Crystal.Drink.To; value 0: it lies there. `attack` more than 0: he is fought on
--               platforms, it goes only that far, and over their tops.
--   PoolFalls   that ring runs back into the pool over value seconds, burning nobody from now.
--   HandOff     a hand is broken off what it holds: `attack` 1 his left, 2 his right.
--   HeartBare   his Heart is bare, and all that hits him does twice as much, from now for value seconds.
--   LightLeg    one leg of the Molten Giant's light, `from` to `to` (both on the floor's height; the light is 6 wide, 6 to 20 high),
--               `attack` 1 up from him outwards: on the floor from now, light in it value seconds from now (0 or less for one who
--               comes late: already lit), for `tempo` seconds. Nothing within Light.Inner of Root is struck. It has NO warning of
--               its own: draw the mark from this. BreakOff takes every leg away.
--   LightTurns  the Lighthouse: its first line lies along yaw value from now, light in it `tempo` seconds from now (less than 0:
--               that long lit already). It goes round by GiantCore.LightTurn, `attack` 1 to his left, 2 to his right, and his Root
--               with it. From Light.Inner out to Light.Outer, safe behind a prism that stands (GiantCore.IsShaded): no warning of
--               its own either, line, arrow and shadows are drawn from this. What it has crossed burns for Light.Burns seconds.
--   LavaRing    a ring of the Meltdown, `attack` 1 to 3: its two gaps are on the floor from now, value the yaw of one's middle, `to` a
--               point in the other's (90 degrees or more apart, no longer opposite: the middle of each is dry floor). It leaves
--               the pool's edge `tempo` seconds from now (less than 0: on its way) at Rings.Speed. About 8 high: it is not jumped.
--               No warning of its own. A ring with no two such gaps is not told and does not come.
--   HammerLine  told at Hammer.Shown, one for each crack: `attack` 1 to 3 (1 and 2 cross under a player, the third is for three or
--               more), from `from` at the pool's edge to `to`, breaking out value seconds from now, `tempo` wide, running at
--               Hammer.Speed. `attack` 0: where the hammer's head comes down, `to`, value seconds from now, `tempo` its radius. The warnings
--               are normal ones besides.
--   HandClip    a hand of the Shattered Giant's or The Core's begins a clip: `attack` its number in GiantCore.HandClips, + 64 for
--               the right hand (the left's clips are the authored ones, the right's their mirror). `to` is the clip's own root and
--               value its yaw; `from` where the hand's root was till now: it gets there under the floor when that is over 30 off,
--               else through the air, while the clip begins. `tempo`: seconds into the clip already (0 but for who comes late,
--               and for a fist on the islands, whose own clip is told again further on: blend to there over 0.15 s). Less than 0: a Rip
--               whose strip is far: it starts in that long, the hand on its way there.
--               HandIdle's root is GiantCore.HandHome and goes round with him; RipHold's, RipDrop's and LockHands' is his Root.
--               A Wake's head is where the hand's body is (GiantHand below), looking along its yaw. A clip that ends where the
--               hand hangs (HandUp, LockHands) goes on in HandIdle; any other without another told stays on its last frame.
--   HandCarry   the hand (`attack` 1 left, 2 right) goes on with its Clap at another place: from `from` to `to` over `tempo`
--               seconds, turned to yaw value on the way.
--   GapRing     the Lock's ring: from now two gaps are on the floor, value the yaw of one's middle, the other's opposite; everywhere
--               else out to GiantCore.Shattered.Lock.Reach is struck `tempo` seconds from now. No warning of its own.
--   PullIn      everything within `attack` studs of Root is pulled to it at `tempo` studs a second for value seconds, to Nearest
--               (GiantCore.Shattered.Pull): each client moves its own player, the server the crowd.
--   SlabsOver   the strip his hand tears out now (the Rip told next) gives `attack` slabs, numbered 1 up.
--   SlabGone    slab `attack` (1 up, as it came out of the strip) over him is broken or falls apart. One that drops is a GiantThrow
--               with its number in `attack` (`from` Root), + 8 when it stands where it lands (GiantSlab), Core.Slab.Seconds long.
--   LightRound  The Core's turning light: from him to the prism at `from` and out of it along yaw value, on the floor from now, light
--               in it `tempo` seconds from now (less than 0: that long lit already). It goes round the prism by
--               GiantCore.CoreLightTurn, `attack` 1 to the left, 2 to the right, 3 and 4 the same but half round (Core.Ray.Half), reaching Core.Ray.Outer from the prism; he himself (BODY_RADIUS
--               round Root), a slab and what stands on the map shade from it (GiantCore.IsBehind). No warning of its own. BreakOff ends it, and so does
--               the prism's death.
-- A player who comes late is told, right after his body: LavaLies and PoolRises with what is left of them, GiantUnder when he is
-- under, HeartBare when it is, LightLeg, LightTurns, LavaRing, GapRing, PullIn and LightRound while they last, a HandClip for each
-- hand, SlabsOver with a SlabGone for each that is not over him any more; and his state.
--
-- WHO TELLS WHAT, of the Shattered Giant and The Core: Attack is his body's clip alone (SendL, SendR, Collapse, Lock, HurtL, HurtR,
-- Bare; The Core's CoreCollapse, CoreRay, CoreBare: he is told SendL, SendR, HurtL, HurtR and his turns too, and has no clip of
-- those), HandClip a hand's. Their fists, Claps, Cages, strips, slabs and the Collapse's
-- ring are normal warnings; a strip of floor torn out is the field's (EDeepActs.Tear).
--
-- HIS STATE (EnemiesService.SetState, a byte; GiantCore.PhaseOf reads its low three bits):
--   0 Up       at the pool's edge, idle or in a move           1 Under    under the lava: nothing hits him
--   2 Drink    both hands on the edge, drinking (DrinkIn, then Drink looped); the Molten Giant's Overload
--   3 Open     fallen back, his Heart bare (Stagger)
--   + 8        his left hand is off or down, + 16 his right
--
-- WHAT ELSE STANDS (bodies of their own, TEnemy.IsProp: shot like any, drawn by his controller, not as rigs):
--   GiantGrip   one of his hands while it holds the edge in a Drink. It stands where the hand is; nothing more is drawn for it.
--   GiantPrism  a blade of the Molten Giant's standing in the floor (its body appears as it lands), 13 tall, 6 wide, solid. Its state:
--               low two bits 0 clear, 1 blazing (the light goes through it first), 2 violet (an Overload's weak one), both hurt
--               twice as much; + 4 cracked, + 8 breaking. Broken, it dies like any body. The Core's stands before his hand while
--               its light goes round.
--   GiantHand   a hand of the Shattered Giant's or The Core's, only what a shot hits: drawn by HandClip. State: + 1 the right one,
--               + 4 cracked, + 8 breaking. It goes when the hand breaks (HandBreak) and stands again once it is mended.
--   GiantFinger one of a Cage's five, only what a shot hits; the hand lets go when one breaks (CageBreak).
--   GiantSlab   a slab of The Core's that stands where it dropped, 8 wide and 8 tall, solid, shade from his light.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)

local GiantCore = {}

-- His body as players and the crowd run into it, round Root; and where whoever stood in his pool as he comes is put.
GiantCore.BODY_RADIUS = 13
GiantCore.BODY_HEIGHT = 30
GiantCore.CLEAR_RADIUS = 19
-- The pool's edge: his ring blows start here, and lingering lava never lies nearer.
GiantCore.POOL_RADIUS = 15
-- A blow of his takes this share of a player's whole health, before their armour: two in a row put one down.
GiantCore.BLOW = 0.55
-- With his Heart bare all that hits him does this many times as much.
GiantCore.HEART_SCALE = 2
-- His clips' turns are played this many times as long as authored.
GiantCore.TURN_TEMPO = 0.8

GiantCore.Phase = table.freeze({ Up = 0, Under = 1, Drink = 2, Open = 3 })
GiantCore.HAND_LEFT = 8
GiantCore.HAND_RIGHT = 16

-- The Crystal Giant's beats (CoreGiant/moves/clips.json).
GiantCore.Crystal = table.freeze({
	Rise = table.freeze({ Length = 16.8 }),
	Death = table.freeze({ Length = 12.6, Gone = 10.2 }),
	-- Turn: where each clip lays its line. Lands to AtOnce at Hit, then the crack runs on to Far at Speed.
	Slam = table.freeze({
		Length = 4.4,
		Shown = 0.26,
		Hit = 1.85,
		Free = 2.95,
		Width = 9,
		AtOnce = 33,
		Far = 62,
		Speed = 29 / 0.45,
		LavaWidth = 5,
		LavaSeconds = 5,
		Turn = table.freeze({ Slam = -5.1, SlamL = 10.9, SlamR = -19.6 }),
	}),
	-- The band, from `FromTurn` round to `ToTurn` between From and To; its hand passes 0 degrees near Mid.
	Sweep = table.freeze({
		Length = 3.9,
		From = 1.217,
		Mid = 1.5,
		To = 1.733,
		FromTurn = 76,
		MidTurn = 6.8,
		ToTurn = -40,
		Out = table.freeze({ Inner = 19, Outer = 33 }),
		In = table.freeze({ Inner = 17, Outer = 29 }),
	}),
	-- Turn: the bearing each clip throws at, good for Arc degrees either side. Leaves: the hand as it lets go, in his frame.
	Spear = table.freeze({
		Length = 4,
		Shown = 0.7,
		Throw = 1.867,
		Speed = 130,
		Nearest = 33,
		Arc = 24,
		Turn = table.freeze({ Spear = 3, SpearL = 36, SpearR = -36 }),
		Leaves = table.freeze({
			Spear = Vector3.new(13.1, 30.9, 22.6),
			SpearL = Vector3.new(20.5, 31.6, 14.1),
			SpearR = Vector3.new(1.7, 30.7, 26.6),
		}),
		Radius = 7,
		WideRadius = 11,
		LavaAfter = 0.6,
		LavaRadius = 9,
		LavaSeconds = 6,
		WideLavaRadius = 11,
		WideLavaSeconds = 8,
	}),
	Dive = table.freeze({
		UnderLength = 2.3,
		Gone = 1.9,
		Under = 1.2,
		-- On platforms he goes round as long as this for somebody who would have no way out of his ring.
		UnderMost = 2.2,
		UpLength = 2.6,
		Out = 0.417,
		BareFrom = 0.6,
		Set = 1.167,
		Radius = 30,
		-- The wells of an Up are on the floor this long before it begins.
		WellsEarly = 0.3,
	}),
	Drink = table.freeze({
		InLength = 1.2,
		Grip = 0.3,
		From = 15,
		To = 40,
		Seconds = 12,
		Stays = 8,
		Falls = 1.5,
		-- Each hand's share of his health: about five seconds of the whole squad's fire.
		HandHealth = 0.019,
		-- The palms at rest on the edge, in his frame.
		HandLeft = Vector3.new(15.2, 0, 14.6),
		HandRight = Vector3.new(-16.6, 0, 18),
		-- What a gun hits of him with his mouth in the lava (standing, his data's AimPieces), off moves/v3's Drink: his back, his head and
		-- his arms, no higher than they are, so his hands are hit over him and between. (His hands are the GiantGrips.)
		Pieces = {
			{ Ahead = -5.5, Bottom = 0, Height = 16, Radius = 9 },
			{ Ahead = 5.5, Bottom = 0, Height = 11.5, Radius = 5 },
			{ Left = 14, Ahead = 0, Bottom = 5, Height = 13.5, Radius = 5 },
			{ Left = -14, Ahead = 0, Bottom = 5, Height = 13.5, Radius = 5 },
		},
	}),
	Stagger = table.freeze({ Length = 5.6, Open = 0.95, Shut = 4.1 }),
})

-- The Molten Giant's (MoltenGiant/moves/clips.json).
GiantCore.Molten = table.freeze({
	Rise = table.freeze({ Length = 20.8 }),
	Death = table.freeze({ Length = 16 }),
	Prisms = table.freeze({
		Length = 3.4,
		Snap = 0.95,
		-- When each blade leaves, the three in his claws first.
		Offs = table.freeze({ 1.55, 1.667, 1.8, 1.617, 1.733 }),
		Flight = 0.95,
		Radius = 5,
		Share = 0.4,
		-- The claws as they let go, in his frame.
		Leaves = Vector3.new(6, 30, 20),
	}),
	-- A prism that stands.
	Prism = table.freeze({ Radius = 3, Height = 13, Most = 6, Blazing = 1, Violet = 2, Cracked = 4, Breaking = 8 }),
	-- What all his light goes by.
	Light = table.freeze({ Width = 6, Inner = 20, Outer = 90, Burns = 0.5 }),
	Ray = table.freeze({
		Length = 5.2,
		Shown = 0.35,
		Fire = 2.95,
		End = 4.35,
		LavaSeconds = 4,
		Turn = table.freeze({ Ray = 0, RayL = 36, RayR = -36 }),
	}),
	-- ShownLate: below half his health, with cover standing.
	Lighthouse = table.freeze({
		Length = 12,
		Shown = 0.4,
		ShownLate = 1.6,
		Light = 2.8,
		Go = 4,
		Round = 11,
		Shut = 11.4,
		-- It finds the whole squad at once.
		Share = 0.3,
	}),
	Rings = table.freeze({
		Length = 7.2,
		-- The first ring's gaps are on the floor this long before the clip begins.
		Early = 0.3,
		Hits = table.freeze({ 2.1, 3.9, 5.7 }),
		Speed = 24,
		Deep = 5,
		High = 8,
		Far = 70,
		-- Half a gap, and how far round each ring's gaps are from the last's, in degrees.
		Gap = 30,
		Turn = 70,
		Share = 0.16,
	}),
	Hammer = table.freeze({
		Length = 3.6,
		Shown = 0.4,
		Hit = 1.75,
		Width = 9,
		Speed = 170,
		-- The lines leave the pool's edge this far either side of whom they cross under, and run Past beyond them.
		Off = 30,
		Past = 25,
		Far = 105,
		LavaSeconds = 5,
		DripAfter = 0.85,
		DripRadius = 6,
		DripShare = 0.35,
		Turn = table.freeze({ Hammer = 0, HammerL = 36, HammerR = -36 }),
		-- Where each clip brings the middle of the hammer's head down, in his frame, and a circle as wide as it is (6.8 by 7.2 either
		-- way of its middle; Assets/models/Bosses/MoltenGiant/moves/v6/hammer_at.py): it strikes and leaves its lava there.
		Heads = table.freeze({
			Hammer = Vector3.new(-5.1, 0, 26.8),
			HammerL = Vector3.new(14.8, 0, 22.3),
			HammerR = Vector3.new(-20, 0, 18.7),
		}),
		HeadRadius = 8,
		-- His drips leave this high over it.
		DripsFrom = 4,
	}),
	Overload = table.freeze({ InLength = 1.4, Seconds = 7, Fire = 0.5, End = 1.9, Length = 2.8 }),
	Stagger = table.freeze({ Length = 5.6, Open = 1, Shut = 4.1 }),
})

-- The Shattered Giant's (ShatteredGiant/moves/clips.json), and what The Core shares with him.
GiantCore.Shattered = table.freeze({
	Rise = table.freeze({ Length = 18.5 }),
	Death = table.freeze({ Length = 15 }),
	Send = table.freeze({ Length = 1.6 }),
	Hurt = table.freeze({ Length = 1.5 }),
	Hand = table.freeze({
		-- Where each hangs beside him, in his frame (the right's mirrored): where his Rise and his Lock leave them.
		Home = Vector3.new(25, 0, 14),
		UpLength = 1.3,
		BreakLength = 2.2,
		MendLength = 2,
		MendWhole = 1.2,
		Broken = 12,
		MendsTo = 0.6,
	}),
	Hunt = table.freeze({
		InLength = 0.9,
		-- The wake starts this far ahead of where the hand dived.
		Ahead = 9,
		Slow = 19,
		Surge = 34,
		Least = 1.2,
		Most = 3.2,
		SurgeMost = 0.8,
		RunsOn = 2.5,
		Radius = 9,
		SmallRadius = 5.5,
		Fist = 1.25,
		Gone = 4.3,
		-- The Core's on the islands: it stays under the floor between two, swims faster (its answer there is the circle, not
		-- running), and its fist stands shorter: at CutAt HuntFist goes on from CutTo.
		Late = table.freeze({ Under = 0.35, Slow = 26, Least = 0.4, Most = 1.8, CutAt = 2.35, CutTo = 3.45 }),
	}),
	Clap = table.freeze({
		Meet1 = 1.35,
		Show2 = 1.5,
		Part = 1.6,
		There = 2.4,
		Meet2 = 2.9,
		Stays = 1,
		Gone = 4.6,
		Long = 26,
		Wide = 12,
	}),
	Cage = table.freeze({
		Radius = 7,
		Through = 0.45,
		Shut = 3.2,
		Gone = 5.2,
		BreakLength = 1.6,
		-- The left hand's fingers: degrees off the clip's yaw, and studs out.
		Fingers = table.freeze({
			table.freeze({ Turn = 62, Out = 6.1 }),
			table.freeze({ Turn = 24, Out = 5.4 }),
			table.freeze({ Turn = -24, Out = 5.3 }),
			table.freeze({ Turn = -67, Out = 6.3 }),
			table.freeze({ Turn = 140, Out = 7.4 }),
		}),
		-- The way its widest gap faces, off the clip's yaw, for the left hand.
		Open = 221,
	}),
	Rip = table.freeze({
		Length = 3.4,
		In = 1.2,
		Slabs = table.freeze({ 1.3, 1.45, 1.6, 1.75 }),
		-- To a strip and home from it, over him, studs a second and seconds at least; Flies of the way there fits before In.
		Speed = 70,
		Least = 0.55,
		Flies = 0.9,
		-- The first slab leaves him as the hand is home and lands Lead later, each next one Every after it.
		Lead = 1.25,
		Every = 1.3,
		Radius = 6.5,
		Share = 0.3,
		Out = 1,
		Flick = 0.3,
		-- Where a gun finds the hand (the left one's, his frame): held out to his side, and flung with a slab from Flings to Holds after it left (clips RipHold, RipDrop).
		Held = Vector3.new(31, 17, 18),
		Flung = Vector3.new(21, 13, 38),
		Flings = 0.4,
		Holds = 1.1,
	}),
	Collapse = table.freeze({
		Length = 6.2,
		PullFrom = 1.4,
		PullTo = 4.4,
		Slam = 4.7,
		Radius = 34,
		Speed = 11,
		Breaks = 20,
		-- Where a gun finds a hand he holds out while he opens (the left one's, his frame, from so many seconds in), and when it is home again (clip CollapseHands).
		Out = table.freeze({
			table.freeze({ At = 0.6, Spot = Vector3.new(45, 12, 11) }),
			table.freeze({ At = 2.2, Spot = Vector3.new(50, 14, 8.5) }),
			table.freeze({ At = 3.5, Spot = Vector3.new(54.5, 15.5, 6) }),
		}),
		Home = 4.6,
	}),
	Lock = table.freeze({
		Length = 10.8,
		Grip = 1.2,
		PullTo = 8.9,
		Show = 5.2,
		Slam = 9.2,
		Speed = 8,
		Reach = 60,
		-- Half a gap, in degrees: what is left of the ring is two of the warnings' cones of 120.
		Gap = 30,
	}),
	Pull = table.freeze({ Nearest = 16, Reach = 67 }),
	Bare = table.freeze({ Length = 6.6, Open = 0.75, Shut = 4.75 }),
})
GiantCore.Core = table.freeze({
	Rise = table.freeze({ Length = 16.5 }),
	End = table.freeze({ Length = 18, Quiet = 16 }),
	-- A level of the flood is under every so many seconds.
	FloodEvery = 45,
	Ray = table.freeze({
		Length = 10,
		Stand = 1.2,
		Shown = 1,
		Fire = 3,
		Over = 9,
		-- How far round it goes, whole or half, in the same time.
		Sweep = 270,
		Half = 180,
		Width = 6,
		Out = 26,
		-- On the islands the hand stands in the lava between two of them.
		IslandOut = 20,
		-- How far out of the prism it reaches: at 90 not everybody had a way out of it.
		Outer = 70,
	}),
	Slab = table.freeze({ Radius = 4, Height = 8, Seconds = 12 }),
})

-- A hand's clips, by the number HandClip tells them by.
GiantCore.HandClips = table.freeze({
	"HandIdle",
	"HuntIn",
	"Wake",
	"HuntFist",
	"Clap",
	"Cage",
	"CageBreak",
	"Rip",
	"RipHold",
	"RipDrop",
	"HandUp",
	"HandHurt",
	"HandBreak",
	"HandMend",
	"LockHands",
	"RayHold",
	-- The clip HuntFist with the islands' smaller mark (Hunt.SmallRadius).
	"SmallFist",
})
GiantCore.HAND_RIGHT_CLIP = 64
-- On a dropped slab's number: it stands where it lands.
GiantCore.SLAB_STANDS = 8

-- How far round he is, 0 to 1, every TURN_SAMPLE seconds of a turn clip (CoreGiant/moves/yaw.json).
local TURN_SAMPLE = 0.05
local TURNS: { [number]: { Length: number, Shares: { number } } } = table.freeze({
	[45] = table.freeze({
		Length = 1.6,
		-- stylua: ignore
		Shares = table.freeze({
			0, 0, 0, 0, 0.0001, 0.0007, 0.0035, 0.0114, 0.0284, 0.0591, 0.1074, 0.1754, 0.2624, 0.3651, 0.4771, 0.5908, 0.6981,
			0.792, 0.8678, 0.9238, 0.9612, 0.9832, 0.9941, 0.9985, 0.9998, 1,
		}),
	}),
	[90] = table.freeze({
		Length = 2.6,
		-- stylua: ignore
		Shares = table.freeze({
			0, 0, 0, 0, 0, 0, 0.0002, 0.0006, 0.0015, 0.0034, 0.0067, 0.0121, 0.0201, 0.0317, 0.0475, 0.0681, 0.0941, 0.1259,
			0.1635, 0.2068, 0.2555, 0.3088, 0.3661, 0.4261, 0.4876, 0.5494, 0.6102, 0.6687, 0.7237, 0.7744, 0.8199, 0.8598,
			0.8939, 0.9221, 0.9449, 0.9625, 0.9757, 0.9851, 0.9914, 0.9955, 0.9978, 0.9991, 0.9997, 0.9999, 1,
		}),
	}),
	-- The Molten Giant's besides (MoltenGiant/moves/yaw.json; his 45 and 90 are the first giant's).
	[30] = table.freeze({
		Length = 1.4,
		-- stylua: ignore
		Shares = table.freeze({
			0, 0, 0, 0, 0.0002, 0.0018, 0.0086, 0.027, 0.0649, 0.1287, 0.2211, 0.3388, 0.4725, 0.609,
			0.7344, 0.8377, 0.913, 0.9606, 0.9859, 0.9964, 0.9995, 1, 1, 1, 1, 1, 1, 1,
			1,
		}),
	}),
	[60] = table.freeze({
		Length = 2.2,
		-- stylua: ignore
		Shares = table.freeze({
			0, 0, 0, 0, 0, 0.0001, 0.0005, 0.0016, 0.0041, 0.009, 0.0175, 0.0308, 0.0504, 0.0774,
			0.1127, 0.1567, 0.2094, 0.27, 0.3374, 0.4097, 0.4848, 0.5605, 0.6342, 0.7038, 0.7673, 0.8232, 0.8707, 0.9095,
			0.9397, 0.9622, 0.9779, 0.9881, 0.9943, 0.9976, 0.9992, 0.9998, 1, 1, 1, 1, 1, 1,
			1, 1, 1,
		}),
	}),
	[120] = table.freeze({
		Length = 3.6,
		-- stylua: ignore
		Shares = table.freeze({
			0, 0, 0, 0, 0, 0, 0, 0.0001, 0.0003, 0.0006, 0.0011, 0.002, 0.0034, 0.0054,
			0.0083, 0.0123, 0.0176, 0.0244, 0.033, 0.0436, 0.0565, 0.0717, 0.0895, 0.11, 0.1332, 0.1592, 0.1879, 0.2191,
			0.2529, 0.2889, 0.3268, 0.3664, 0.4073, 0.4492, 0.4915, 0.5339, 0.576, 0.6173, 0.6575, 0.6962, 0.733, 0.7676,
			0.7999, 0.8297, 0.8568, 0.8811, 0.9026, 0.9215, 0.9377, 0.9515, 0.963, 0.9724, 0.9799, 0.9858, 0.9902, 0.9935,
			0.9959, 0.9975, 0.9986, 0.9993, 0.9997, 0.9999, 1, 1, 1, 1, 1, 1, 1, 1,
			1, 1, 1,
		}),
	}),
})

-- The Shattered Giant's and The Core's own (ShatteredGiant/moves/yaw.json): nothing of theirs is planted.
local LOOSE_TURNS: { [number]: { Length: number, Shares: { number } } } = table.freeze({
	[45] = table.freeze({
		Length = 1.6,
		-- stylua: ignore
		Shares = table.freeze({
			0, 0.0017, 0.0061, 0.0125, 0.02, 0.0357, 0.0659, 0.1088, 0.1625, 0.2252, 0.2948, 0.3697, 0.4479, 0.5275,
			0.6067, 0.6836, 0.7563, 0.823, 0.8817, 0.9306, 0.9679, 0.9917, 1, 1, 1, 1, 1, 1,
			1, 1, 1, 1, 1,
		}),
	}),
	[90] = table.freeze({
		Length = 2.2,
		-- stylua: ignore
		Shares = table.freeze({
			0, 0.0017, 0.0063, 0.0127, 0.02, 0.0305, 0.047, 0.069, 0.0959, 0.1274, 0.163, 0.2021, 0.2444, 0.2892,
			0.3362, 0.3848, 0.4346, 0.4851, 0.5358, 0.5862, 0.6359, 0.6844, 0.7312, 0.7758, 0.8177, 0.8565, 0.8917, 0.9228,
			0.9493, 0.9708, 0.9867, 0.9966, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
			1, 1, 1,
		}),
	}),
})

-- `kind`: whose (TEnemyBoss.Giant); nil for the first two giants'.
local function turnOf(degrees: number, kind: string?): { Length: number, Shares: { number } }
	local turns = if kind == "Shattered" or kind == "Core" then LOOSE_TURNS else TURNS
	return turns[math.abs(degrees)]
end

local GIANTS: { [number]: boolean } = table.freeze({
	[EEnemiesIds.CrystalGiant] = true,
	[EEnemiesIds.MoltenGiant] = true,
	[EEnemiesIds.ShatteredGiant] = true,
	[EEnemiesIds.TheCore] = true,
})

function GiantCore.IsGiant(dataId: number): boolean
	return GIANTS[dataId] == true
end

local PARTS: { [number]: boolean } = table.freeze({
	[EEnemiesIds.GiantGrip] = true,
	[EEnemiesIds.GiantPrism] = true,
	[EEnemiesIds.GiantHand] = true,
	[EEnemiesIds.GiantFinger] = true,
	[EEnemiesIds.GiantSlab] = true,
})

-- Something of a giant's that is a body of its own: its state is read as the header says.
function GiantCore.IsPart(dataId: number): boolean
	return PARTS[dataId] == true
end

function GiantCore.PhaseOf(state: number): number
	return bit32.band(state, 7)
end

-- A turn of 30, 45, 60, 90 or 120 degrees either way: how long its clip is, as authored.
function GiantCore.TurnLength(degrees: number, kind: string?): number
	return turnOf(degrees, kind).Length
end

-- The share of a turn of `degrees` (as TurnLength takes them) he is round `seconds` into its clip, as authored.
function GiantCore.TurnShare(degrees: number, seconds: number, kind: string?): number
	local shares = turnOf(degrees, kind).Shares
	local at = math.max(seconds, 0) / TURN_SAMPLE
	local index = math.floor(at) + 1
	if index >= #shares then return 1 end
	return math.lerp(shares[index], shares[index + 1], at - math.floor(at))
end

-- Degrees off where he looks his hand is over `seconds` into a Sweep: the band is struck there, and everywhere it has passed.
function GiantCore.SweepTurn(seconds: number): number
	local sweep = GiantCore.Crystal.Sweep
	if seconds <= sweep.Mid then
		local u = math.clamp((seconds - sweep.From) / (sweep.Mid - sweep.From), 0, 1)
		return math.lerp(sweep.FromTurn, sweep.MidTurn, u)
	end
	return math.lerp(sweep.MidTurn, sweep.ToTurn, math.clamp((seconds - sweep.Mid) / (sweep.To - sweep.Mid), 0, 1))
end

-- Degrees his light has gone round `seconds` into a Lighthouse, whichever way it goes: a whole round at one speed.
function GiantCore.LightTurn(seconds: number): number
	local light = GiantCore.Molten.Lighthouse
	return 360 * math.clamp((seconds - light.Go) / (light.Round - light.Go), 0, 1)
end

-- Whether a prism `prismOut` studs from Root shades a spot `out` studs from it and `off` degrees round from the prism.
function GiantCore.IsShaded(prismOut: number, out: number, off: number): boolean
	if out <= prismOut + 1 then return false end
	return math.abs(off) < math.deg(math.asin(math.min(GiantCore.Molten.Prism.Radius / prismOut, 1)))
end

-- Degrees The Core's light has gone round its prism `seconds` into CoreRay, whichever way it goes; `isHalf`: only half round.
function GiantCore.CoreLightTurn(seconds: number, isHalf: boolean?): number
	local ray = GiantCore.Core.Ray
	return (if isHalf then ray.Half else ray.Sweep) * math.clamp((seconds - ray.Fire) / (ray.Over - ray.Fire), 0, 1)
end

-- Whether something `radius` wide round `blocker` shades `point` from a light at `from` (flat).
function GiantCore.IsBehind(from: vector, blocker: vector, radius: number, point: vector): boolean
	local flat = vector.create(1, 0, 1)
	local way, to = (blocker - from) * flat, (point - from) * flat
	local far, out = vector.magnitude(way), vector.magnitude(to)
	if out <= far + 1 or far < 0.1 then return false end
	local along = vector.dot(way, to) / out
	return along > 0 and math.sqrt(math.max(far * far - along * along, 0)) < radius
end

-- A spot of his frame (+X his left, +Z ahead) in the world, for him at `root` facing `yaw` radians.
function GiantCore.Spot(root: vector, yaw: number, spot: Vector3): vector
	local c, s = math.cos(yaw), math.sin(yaw)
	return vector.create(root.x + spot.X * c + spot.Z * s, root.y + spot.Y, root.z - spot.X * s + spot.Z * c)
end

-- `spot` of the left hand's side, in the world, for the hand of `side` (1 the left, 2 the right).
function GiantCore.HandSpot(root: vector, yaw: number, side: number, spot: Vector3): vector
	return GiantCore.Spot(root, yaw, Vector3.new(if side == 1 then spot.X else -spot.X, spot.Y, spot.Z))
end

-- Where a hand hangs beside him: its clips' root while it is at home, `side` 1 the left, 2 the right.
function GiantCore.HandHome(root: vector, yaw: number, side: number): vector
	return GiantCore.HandSpot(root, yaw, side, GiantCore.Shattered.Hand.Home)
end

return table.freeze(GiantCore)
