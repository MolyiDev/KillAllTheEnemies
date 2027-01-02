-- What a blow sounds and looks like on an enemy body: one shared palette for every type, tiered by how hard the blow
-- was (a hit, a kill, an overkill, and a wipe layer over the top), since a round is one kind of creature dying hundreds
-- of times and the eye and ear have to be told how hard. A type that names its own clips (TEnemy.Sounds) speaks on top.
-- A monster breaks as a toy made of a dry material (TEnemy.Pieces, MATERIALS), into voxels and stud bricks: nothing
-- flies red and no part of a body comes off, which the game's age rating rests on. Bricks are Parts, never a mesh each.
-- The look is authored on templates at ReplicatedStorage.Effects.EnemyFx, a place instance, not Rojo, made by
-- Assets/effects/enemy.
--
-- Every entry point is an event already capped upstream (EnemiesController's per-body hit debounce, one cry per
-- volley, the bursts' own cap a frame), so the cross-module call is paid a handful of times a frame, never per body.
-- Up to 255 bodies are hit at once: nothing here makes a light or a Highlight, and the piece pool is the budget.
-- No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local burstHost = require(script.Parent.burstHost)
local heldFx = require(script.Parent.heldFx)
local TData = require(ReplicatedStorage.Types.TData)
local fxBudget = require(script.Parent.fxBudget)

local Effects = ReplicatedStorage:WaitForChild("Effects")

local HIT_VOICES_EACH = 3
local KILL_VOICES_EACH = 3
local MASS_VOICES_EACH = 2
local HIT_GROUP = "Enemies"
local KILL_GROUP = "Enemies.Kills"
local DEATH_SOUND_VOLUME_SCALE = 0.6
-- Kills on one frame past which the bursts stop saying how big the moment was and a wipe layer plays over it, once.
local MASS_KILL_BIG = 8
local MASS_KILL_HUGE = 18

local KIT = "EnemyFx"
-- The one of its bricks that is a big brick (Tune.HERO_*).
local BIG_BRICK = "Big"
local ONE = NumberRange.new(1)
local WHITE = Color3.new(1, 1, 1)

local Tune = table.freeze({
	-- Copies of each burst template, taken in turn. A copy is recoloured and resized to the body it is thrown on,
	-- which does the same to what still flies from its last throw: in a mixed crowd under heavy fire, a few pixels
	-- changing colour mid-flight.
	SLOTS = 12,
	-- Bursts a frame. Hits are the flood and capped apart, so a volley's hits never starve the kills it caused: past a
	-- handful they stack inside one blast where nobody can tell which were skipped.
	MAX_HIT_BURSTS_PER_FRAME = 4,
	MAX_KILL_BURSTS_PER_FRAME = 4,
	MAX_END_BURSTS_PER_FRAME = 6,
	-- What an overkill's burst throws, less than half of which reads as nothing.
	END_BURST_PARTICLES = 24,
	-- No burst further than this from the camera, at a graphics scale of 1 (fxBudget.Scale moves it).
	BURST_RANGE = 250,
	-- A boss's blows a frame: a shotgun's pellets each land their own light on a body that big.
	MAX_BOSS_BURSTS_PER_FRAME = 8,
	-- A boss's blow is heard at most this often: one a bullet up to about 15 a second, so a fast gun's stream reads
	-- in the ear where the body no longer moves.
	BOSS_HIT_SOUND_GAP = 1 / 15,
	-- A boss's blow's light is sized by the bullet, never the body (a hole is as big as what made it): 24 is
	-- scale 1, a bullet twice as hard 2 ^ EXPONENT as big (the rifle's 43 and the minigun's 44 are 1.25, the sniper's
	-- 168 2.25), in SCALE_STEPs between LEAST and MOST.
	BOSS_REFERENCE_DAMAGE = 24,
	BOSS_DAMAGE_EXPONENT = 0.4,
	BOSS_LEAST_SCALE = 0.75,
	BOSS_MOST_SCALE = 2.25,
	-- Stud pieces in the air at once, over the whole crowd, at a graphics scale of 1. A burst throws fewer as this
	-- fills (thrownPieces.Allowed, which scales it), so a wave dying together keeps the pieces it has.
	PIECE_PARTS = 96,
	-- The height the templates and piece counts are sized for (the R6 zombie), and the step a burst's scale is
	-- rounded to, so a crowd of one size never rewrites a Size sequence.
	REFERENCE_HEIGHT = 5,
	SCALE_STEP = 0.25,
	-- A blow's burst sits this share of the body's half width toward where the blow came from (the side the shooter
	-- sees), and leans this much back that way off straight up.
	SURFACE_SHARE = 0.7,
	SPRAY_LEAN = 0.45,
	-- A blow's pieces start within this of its burst.
	PIECE_JITTER = 0.4,
	-- A body coming apart throws its pieces from within this share of its half width round its middle.
	WHOLE_SPREAD = 0.5,
	-- A piece is thrown at least this share of its tier's Side, so none drops straight down through the body.
	SIDE_LEAST = 0.3,
	-- Its voxels are paint in what it is made of (VFX.md 68): born white-hot, lit for a blink (HOT_SHARE), the full hue
	-- by HUE_SHARE and its deep tone by DEEP_SHARE, ending in its dark while still solid. A puff is paler: it is dust.
	HOT = Color3.fromRGB(255, 248, 215),
	HOT_SHARE = 0.1,
	HUE_SHARE = 0.32,
	DEEP_SHARE = 0.74,
	PUFF_LIGHTEN = 0.3,
	-- Sparks cool from white-hot through the hue's light to the full hue by SPARK_HUE_SHARE, then its deep tone.
	SPARK_LIT_SHARE = 0.25,
	SPARK_HUE_SHARE = 0.55,
	-- A hue of a type's own (TEnemyPieces.Hue): its light this far to white, its deep and dark tones this much of it.
	OWN_LIGHT = 0.35,
	OWN_DEEP = 0.62,
	OWN_DARK = 0.4,
	-- A body about to be eaten (KeepsBricks) keeps this many of the bricks its killing blow would throw, for its bite
	-- to throw: never more bricks out than for a body nobody eats. One nobody bites in KEPT_WAIT seconds throws them
	-- then.
	KEPT_PIECES = NumberRange.new(5, 6),
	KEPT_WAIT = 0.2,
	-- The bite (Crunch): the bricks it throws beside the kept ones, or in all when it was not eaten whole; how fast
	-- they go across the jaws, out of them and up (studs a second); and the big one, up, out and to the side it came in
	-- on, where whoever bit sees it land.
	CRUNCH_PIECES = 1,
	CRUNCH_ALONE = NumberRange.new(3, 4),
	CRUNCH_SIDE = 12,
	CRUNCH_OUT = NumberRange.new(-3, 11),
	CRUNCH_LIFT = NumberRange.new(14, 27),
	SPIT_UP = NumberRange.new(19, 21),
	SPIT_OUT = NumberRange.new(3, 5),
	SPIT_SIDE = NumberRange.new(4, 5.5),
	-- An overkill's flash is its own picture: the body's bricks and its big one fly out this long after it.
	WHOLE_PIECES_SECONDS = 0.045,
	-- A burnt body's bricks (Charred) are this much of the way to the char.
	CHARRED = 0.82,
	-- An overkill's big brick (TEnemyPieces.Hero its colour), off the body at FROM of its height, so the eye has one
	-- piece to follow. UP studs a second, UP_FAR more by FAR studs from the eye (over the crowd's heads; NEAR it stays
	-- under the top of the view), in HERO_GRAVITY of the bricks' fall, a little AWAY from the blow and ACROSS the
	-- player's view, turning end over end SPIN radians a second. BOUNCES times, keeping BOUNCE of its speed and
	-- knocking KNOCK voxels off its floor each time (from KNOCKS copies, taken in turn), then it stands the right way
	-- up for REST seconds.
	HERO_FROM = 0.9,
	HERO_UP = NumberRange.new(14, 16.5),
	HERO_UP_FAR = 9,
	HERO_NEAR = 12,
	HERO_FAR = 30,
	HERO_AWAY = NumberRange.new(-1, 3),
	HERO_ACROSS = NumberRange.new(4, 6.5),
	HERO_GRAVITY = 0.62,
	HERO_SPIN = 9,
	HERO_BOUNCE = 0.6,
	HERO_BOUNCES = 3,
	HERO_REBOUND_MAX = 20,
	HERO_REST = 0.75,
	HERO_KNOCK = 2,
	HERO_KNOCKS = 4,
})

-- What a monster's voxels, dust and sparks are coloured by: what it is made of. Every dark is a brown, a bronze or a
-- slate and never a red.
type TMaterial = { Light: Color3, Hue: Color3, Deep: Color3, Dark: Color3 }
local rgb = Color3.fromRGB
local function material(light: Color3, hue: Color3, deep: Color3, dark: Color3): TMaterial
	return table.freeze({ Light = light, Hue = hue, Deep = deep, Dark = dark })
end
local MATERIALS: { [string]: TMaterial } = table.freeze({
	Bone = material(rgb(255, 242, 208), rgb(240, 216, 166), rgb(180, 146, 96), rgb(122, 98, 68)),
	-- Bone that cools like a coal: the Red Queen's.
	Ember = material(rgb(238, 224, 191), rgb(233, 213, 170), rgb(140, 84, 39), rgb(86, 52, 24)),
	Stone = material(rgb(212, 210, 224), rgb(152, 148, 170), rgb(100, 98, 120), rgb(68, 66, 86)),
	Linen = material(rgb(255, 246, 220), rgb(244, 226, 190), rgb(168, 136, 92), rgb(112, 88, 62)),
	-- The miners' orange.
	Cloth = material(rgb(255, 214, 130), rgb(248, 166, 58), rgb(180, 118, 48), rgb(118, 80, 46)),
	-- Struck steel: brass sparks off slate.
	Metal = material(rgb(255, 236, 178), rgb(236, 190, 104), rgb(112, 118, 140), rgb(68, 72, 92)),
	Crystal = material(rgb(246, 252, 255), rgb(200, 226, 250), rgb(122, 152, 198), rgb(78, 98, 140)),
	Silk = material(rgb(255, 252, 244), rgb(244, 236, 220), rgb(188, 178, 170), rgb(132, 124, 126)),
	Clay = material(rgb(255, 214, 158), rgb(234, 164, 98), rgb(172, 116, 70), rgb(114, 80, 56)),
	Earth = material(rgb(196, 166, 130), rgb(146, 116, 86), rgb(100, 80, 62), rgb(68, 56, 46)),
})

-- What has no Pieces is grey stone.
local PLAIN: TData.TEnemyPieces = table.freeze({
	Of = "Stone",
	Bricks = { rgb(150, 150, 150) },
	Hero = rgb(150, 150, 150),
} :: TData.TEnemyPieces)

-- One rung of the ladder: which template it throws and how many of each layer (a range, so no two bursts match; an
-- emitter has no burst count of its own), and its stud pieces: how many off a REFERENCE_HEIGHT body and how fast,
-- studs a second (Side any way across the floor, Out away from where the blow came from, Lift up). IsWhole takes a
-- piece from every slice of the body instead of from where the blow landed. Everything else is on the templates. A
-- tier may draw another's template (Template) at a share of its size (SizeShare): it is then a pool of its own.
type TTier = {
	Burst: string,
	Template: string?,
	SizeShare: number?,
	Layers: { [string]: NumberRange },
	Pieces: NumberRange,
	Side: number,
	Out: NumberRange,
	Lift: NumberRange,
	IsWhole: boolean,
	-- The bricks (and an overkill's big one) wait Tune.WHOLE_PIECES_SECONDS after the light, or fly with it.
	PiecesLater: boolean?,
}

local HIT_LAYERS = table.freeze({ Core = ONE, Pixels = NumberRange.new(4, 6), Shade = NumberRange.new(2, 3) })
local TIERS: { [string]: TTier } = table.freeze({
	Hit = table.freeze({
		Burst = "Hit",
		Layers = HIT_LAYERS,
		Pieces = NumberRange.new(2, 3),
		Side = 9,
		Out = NumberRange.new(-2, 6),
		Lift = NumberRange.new(11, 17),
		IsWhole = false,
	}),
	-- The killing blow's light is a hit's (a kill that outshines a hit reads as the effect scaling with the health
	-- left); what says it killed is the body falling and more of it coming off: more pieces, a few more of its pixels.
	Kill = table.freeze({
		Burst = "Kill",
		Template = "Hit",
		Layers = table.freeze({
			Core = ONE,
			Pixels = NumberRange.new(6, 8),
			Shade = NumberRange.new(3, 4),
		}),
		Pieces = NumberRange.new(5, 6),
		Side = 11,
		Out = NumberRange.new(0, 9),
		Lift = NumberRange.new(12, 20),
		IsWhole = false,
	}),
	-- A crit (the server doubled the shot): the overkill's white-hot heart, ring and flecks at most of its size on the
	-- blow's side, the body still standing, so it reads as a harder hit and not as the body coming apart.
	Crit = table.freeze({
		Burst = "Crit",
		Template = "Overkill",
		SizeShare = 0.8,
		Layers = table.freeze({
			Bloom = ONE,
			Core = ONE,
			Lines = NumberRange.new(3, 4),
			DarkLines = ONE,
			Frame = ONE,
			Flecks = NumberRange.new(6, 8),
			Pixels = NumberRange.new(7, 9),
			Shade = NumberRange.new(4, 5),
		}),
		Pieces = NumberRange.new(3, 4),
		Side = 10,
		Out = NumberRange.new(0, 8),
		Lift = NumberRange.new(12, 18),
		IsWhole = false,
	}),
	Overkill = table.freeze({
		Burst = "Overkill",
		Layers = table.freeze({
			Bloom = ONE,
			Core = ONE,
			Lines = NumberRange.new(4, 5),
			DarkLines = NumberRange.new(2, 2),
			Frame = ONE,
			Pixels = NumberRange.new(12, 15),
			Shade = NumberRange.new(6, 8),
			Chunks = NumberRange.new(5, 6),
			Flecks = NumberRange.new(9, 12),
			Puffs = NumberRange.new(4, 6),
		}),
		Pieces = NumberRange.new(13, 16),
		Side = 16,
		Out = NumberRange.new(2, 10),
		Lift = NumberRange.new(10, 26),
		IsWhole = true,
		PiecesLater = true,
	}),
	Vanish = table.freeze({
		Burst = "Vanish",
		Layers = table.freeze({
			Puffs = NumberRange.new(7, 9),
			Pixels = NumberRange.new(4, 5),
			Shade = NumberRange.new(2, 3),
		}),
		Pieces = NumberRange.new(4, 5),
		Side = 5,
		Out = NumberRange.new(0, 0),
		Lift = NumberRange.new(2, 9),
		IsWhole = true,
	}),
	-- A bullet on a boss, where it went in: a bright bloom and sparks, and a chip or two of it. The body itself takes
	-- no flinch and almost no flash (EnemiesController), so a giant shrugs a stream of fire off while the light says
	-- every shot landed. Pieces are not scaled by the body's size.
	BossHit = table.freeze({
		Burst = "BossHit",
		Layers = table.freeze({
			Halo = ONE,
			Bloom = ONE,
			Core = ONE,
			Frame = ONE,
			Sparks = NumberRange.new(4, 6),
			Pixels = NumberRange.new(3, 4),
			Shade = NumberRange.new(2, 2),
		}),
		Pieces = NumberRange.new(0, 2),
		Side = 6,
		Out = NumberRange.new(4, 10),
		Lift = NumberRange.new(8, 14),
		IsWhole = false,
	}),
})

-- One copy of a template on a speck of its own, moved by burstHost.Place alone: its emitters in the pool's layer order, and what each was last sized and coloured for.
type TBurst = {
	Attachment: Attachment,
	Emitters: { ParticleEmitter },
	-- The layers in the body's colours and the tone each takes (TTones' fields), and the tones and scale last written.
	Tinted: { ParticleEmitter },
	Tints: { string },
	Tones: TTones?,
	Scale: number,
}

-- Copies of one template, taken in turn, made on their first use. Its layers are parallel arrays (name, fewest and
-- most thrown), so a burst is a plain loop of Emit calls with nothing looked up by name. Sizes holds each
-- layer's Size sequence at each body scale, built the first time a body of that scale is hit: a copy that changes scale
-- writes a sequence it already has.
type TBurstPool = {
	Template: Attachment,
	Names: { string },
	Least: { number },
	Most: { number },
	Sizes: { [number]: { NumberSequence } },
	Slots: { TBurst },
	Next: number,
}

-- The kit's templates, found once: the stud bricks, the big one, and the bursts.
type TKit = { Bricks: { BasePart }, Big: BasePart?, Pools: { [string]: TBurstPool } }

-- A hue's tones as its layers take them (TINTED), over a particle's life.
type TTones = { Pixels: ColorSequence, Puffs: ColorSequence, Shade: ColorSequence, Sparks: ColorSequence }

-- A type's body as its bursts draw it: its voxels' tones, its bricks' colours (from the feet up), its big one's (by
-- look where one differs), and its scale against REFERENCE_HEIGHT.
type TBodyLook = {
	Tones: TTones,
	Bricks: { Color3 },
	Hero: Color3,
	LookHeroes: { [string]: Color3 }?,
	Scale: number,
}

-- The layers recoloured per body, and which of its material's tones each takes (TTones' fields). A template from
-- before a layer was added has no such emitter, and is drawn as it was.
local TINTED = table.freeze({
	Pixels = "Pixels",
	Chunks = "Pixels",
	Puffs = "Puffs",
	Shade = "Shade",
	DarkLines = "Shade",
	Flecks = "Sparks",
})

-- Bricks still to fly: of a burst whose flash goes first (TTier.PiecesLater), or kept in a body (Tune.KEPT_PIECES).
type TLaterPieces = {
	At: number,
	Tier: TTier,
	Data: TData.TEnemy,
	Chest: Vector3,
	Aim: vector,
	From: Vector3?,
	Frame: CFrame,
	-- How many bricks, off a REFERENCE_HEIGHT body.
	Count: number,
	-- Whether the big brick flies with them, and the body's rig, whose look may have one of its own.
	HasBig: boolean,
	ModelName: string?,
	-- What its bricks are burnt to (EnemyImpacts.Charred as it broke).
	Charred: Color3?,
}

-- A body killed a moment ago, for whatever eats it (EquipmentTricksController's Bite). At is its middle.
export type TKilled = {
	At: Vector3,
	Data: TData.TEnemy,
	Aim: vector,
	ModelName: string?,
	KilledAt: number,
	-- The bricks its killing blow left in it, until they are thrown.
	Kept: TLaterPieces?,
}

local EnemyImpacts = {}

-- A bullet on its way to a boss (WeaponController): what it hits, how hard, whether the player shot it, and where it
-- goes in (a piercing bullet flies on past that point).
export type TBossHit = { Data: TData.TEnemy, Damage: number, IsOwn: boolean, At: Vector3 }

-- Levels are baked onto each Sound at the gain its take was mixed at, so the balance inside a tier lives in the tree.
local hitPools = SoundsCore.CreateVariantPools(HIT_GROUP, "Hit", HIT_VOICES_EACH)
local killPools = SoundsCore.CreateVariantPools(KILL_GROUP, "Kill", KILL_VOICES_EACH)
local overkillPools = SoundsCore.CreateVariantPools(KILL_GROUP, "Overkill", MASS_VOICES_EACH)
local killBigPools = SoundsCore.CreateVariantPools(KILL_GROUP, "KillBig", MASS_VOICES_EACH)
local killHugePools = SoundsCore.CreateVariantPools(KILL_GROUP, "KillHuge", MASS_VOICES_EACH)
local bossHitPools = SoundsCore.CreateVariantPools(HIT_GROUP, "BossHit", HIT_VOICES_EACH)
-- A bullet on the Crystal T-Rex's crystal; empty until his bank has it, when he sounds as any boss.
local crystalHitPools = SoundsCore.CreateVariantPools("Bosses.CrystalTRex", "CrystalHit", HIT_VOICES_EACH)
local critPools = SoundsCore.CreateVariantPools(HIT_GROUP, "Crit", HIT_VOICES_EACH)

local killsThisFrame = 0
local massKillTier = 0
local hitBursts = 0
local killBursts = 0
local endBursts = 0
local bossBursts = 0
local bossHitHeardAt = -math.huge

local random = Random.new()
local pieces = thrownPieces.NewPool("EnemyPieces", Tune.PIECE_PARTS)
pieces.Landed = thrownPieces.BrickLanded
-- Read once a frame (BeginFrame): every burst asks how far it is.
local cameraPosition = Vector3.zero
local kit: TKit? = nil
local hasWarned = false
local looks: { [number]: TBodyLook } = {}
-- The same, burnt.
local charredLooks: { [number]: TBodyLook } = {}
-- Each material's tones, made the first time a body of it is struck.
local tonesByMaterial: { [string]: TTones } = {}
-- What a big brick knocks off its floor (Tune.HERO_KNOCK): copies of the hit's voxel, taken in turn, so two in one
-- frame never share one (an emitter moved and fired twice a frame draws one burst).
local knocks: { { At: Attachment, Voxel: ParticleEmitter } } = {}
local nextKnock = 1
-- A boss's look at each bullet's scale: its colours, sized by the shot.
local bossLooks: { [number]: { [number]: TBodyLook } } = {}
-- Every body killed in the last REMEMBER_SECONDS, in the order they were (nothing asks for one after that).
local killed: { TKilled } = {}
local REMEMBER_SECONDS = 1
-- Bursts whose pieces are still to fly, in the order they were thrown.
local laterPieces: { TLaterPieces } = {}
-- Bodies whose bricks wait to be bitten out of them (Tune.KEPT_WAIT), in that order: each has its Kept.
local uneaten: { TKilled } = {}

local function remember(enemyData: TData.TEnemy, at: Vector3, aim: vector, modelName: string?): TKilled
	local now = os.clock()
	while killed[1] and now - killed[1].KilledAt > REMEMBER_SECONDS do
		table.remove(killed, 1)
	end
	local body: TKilled = { At = at, Data = enemyData, Aim = aim, ModelName = modelName, KilledAt = now, Kept = nil }
	table.insert(killed, body)
	return body
end

-- Asked as a killing blow would throw the bricks of the body at `at` (Tune.KEPT_PIECES of them, and an overkill's big
-- one): true leaves them for whoever asks for the body (TakeKilled) and throws them later (Crunch).
EnemyImpacts.KeepsBricks = nil :: ((at: Vector3) -> boolean)?
-- What the bricks of a body breaking now are burnt to, set round its fall by whoever draws it (a dragon's fire: blasts.
-- BrickOf); nil for their own colours.
EnemyImpacts.Charred = nil :: Color3?

-- The last body killed within `reach` of `at` (across the floor) in the last `seconds`, forgotten as it is taken; nil
-- when there is none.
function EnemyImpacts.TakeKilled(at: Vector3, reach: number, seconds: number): TKilled?
	local now = os.clock()
	for index = #killed, 1, -1 do
		local body = killed[index]
		if now - body.KilledAt > seconds then break end
		local offset = body.At - at
		if offset.X * offset.X + offset.Z * offset.Z > reach * reach then continue end
		table.remove(killed, index)
		local waiting = table.find(uneaten, body)
		if waiting then table.remove(uneaten, waiting) end
		return body
	end

	return nil
end

-- What the stud pieces bounce on; nil is Workspace.Arena. The lobby's range names its own hall.
function EnemyImpacts.SetFloorParams(params: RaycastParams?)
	pieces.FloorParams = params
end

-- A type's own Hit plays positionally instead of the palette; nil back means its clip is not in the tree yet, so the
-- palette still answers rather than silence. `heardFrom` is where the palette fades from: the body, or the camera for
-- the player's own blow, which is the answer to their shot and must not thin out with range. `volumeScale` lowers a
-- teammate's blow under the player's own.
function EnemyImpacts.PlayHit(enemyData: TData.TEnemy?, position: Vector3, heardFrom: Vector3, volumeScale: number?)
	local sounds = if enemyData then enemyData.Sounds else nil
	if sounds and sounds.Hit and SoundsCore.PlayWorldNamed(sounds.Group, sounds.Hit, position, volumeScale) then
		return
	end

	SoundsCore.PlayPooledRandom(hitPools, heardFrom, nil, volumeScale)
end

-- A gun's crit, over the hit or the kill it lands with. Kept out of the body's hit debounce: a crit on a body hit a
-- moment before would go silent.
function EnemyImpacts.PlayCrit(heardFrom: Vector3, volumeScale: number?)
	SoundsCore.PlayPooledRandom(critPools, heardFrom, nil, volumeScale)
end

-- The palette plays under a type's own death cry, not instead of it: the cry says what died, the palette what the blow
-- did. An overkill has its own, bigger take in place of the kill's.
function EnemyImpacts.PlayDeath(
	enemyData: TData.TEnemy?,
	position: Vector3,
	heardFrom: Vector3,
	isOverkill: boolean,
	volumeScale: number?
)
	local scale = volumeScale or 1
	local sounds = if enemyData then enemyData.Sounds else nil
	if sounds and sounds.Death then
		SoundsCore.PlayWorldNamed(sounds.Group, sounds.Death, position, DEATH_SOUND_VOLUME_SCALE * scale)
	end
	if sounds and sounds.IsBloodless then return end

	local pools = if isOverkill and #overkillPools > 0 then overkillPools else killPools
	SoundsCore.PlayPooledRandom(pools, heardFrom, nil, scale)
end

-- `count` is how many the server said died, not how many cries played (a volley gets one). Each threshold plays its
-- layer once a frame: there is no voice limiter to swallow a layer fired per kill past it.
function EnemyImpacts.AddKills(count: number, position: Vector3)
	killsThisFrame += count
	if massKillTier < 2 and killsThisFrame >= MASS_KILL_HUGE then
		massKillTier = 2
		SoundsCore.PlayPooledRandom(killHugePools, position)
	elseif massKillTier < 1 and killsThisFrame > MASS_KILL_BIG then
		massKillTier = 1
		SoundsCore.PlayPooledRandom(killBigPools, position)
	end
end

local function emitterNamed(parent: Instance, name: string): ParticleEmitter?
	local child = parent:FindFirstChild(name)
	return if child and child:IsA("ParticleEmitter") then child else nil
end

local function scaledSequence(sequence: NumberSequence, scale: number): NumberSequence
	local keypoints = sequence.Keypoints
	local scaled = table.create(#keypoints)
	for i, key in keypoints do
		scaled[i] = NumberSequenceKeypoint.new(key.Time, key.Value * scale, key.Envelope * scale)
	end
	return NumberSequence.new(scaled)
end

local function newPool(template: Attachment, layers: { [string]: NumberRange }, sizeShare: number): TBurstPool
	local names, least, most, sizes = {}, {}, {}, {}
	for name, count in layers do
		local emitter = emitterNamed(template, name)
		if not emitter then continue end
		local index = #names + 1
		names[index] = name
		least[index] = count.Min
		most[index] = count.Max
		sizes[index] = if sizeShare == 1 then emitter.Size else scaledSequence(emitter.Size, sizeShare)
	end
	return {
		Template = template,
		Names = names,
		Least = least,
		Most = most,
		Sizes = { [1] = sizes },
		Slots = {},
		Next = 1,
	}
end

-- The kit's templates; nil (said once) while they are not in the place: the bursts are then not drawn, and the game
-- runs without them rather than broken before the art lands. A miss is asked again, so templates that reach the
-- client late are still found.
local function kitOf(): TKit?
	if kit then return kit end

	local templates = Effects:FindFirstChild(KIT)
	if not templates then
		if not hasWarned then
			hasWarned = true
			warn(`[EnemyImpacts] no ReplicatedStorage.Effects.{KIT}; enemy bursts are not drawn`)
		end
		return nil
	end

	local bricks, big = {}, nil
	local debris = templates:FindFirstChild("Debris")
	for _, child in if debris then debris:GetChildren() else {} do
		if not child:IsA("BasePart") then continue end
		if child.Name == BIG_BRICK then
			big = child
		else
			table.insert(bricks, child)
		end
	end

	-- Two tiers may throw one template (a kill's light is a hit's): it is one pool.
	local pools = {}
	for _, tier in TIERS do
		local template = templates:FindFirstChild(tier.Template or tier.Burst)
		if pools[tier.Burst] or not template or not template:IsA("Attachment") then continue end
		pools[tier.Burst] = newPool(template, tier.Layers, tier.SizeShare or 1)
	end

	local found = { Bricks = bricks, Big = big or bricks[#bricks], Pools = pools }
	kit = found
	return found
end

-- The tones of what `made` is made of, or of its own hue.
local function tonesOf(made: TData.TEnemyPieces): TTones
	local own = made.Hue
	local known = if own then nil else tonesByMaterial[made.Of]
	if known then return known end

	local paint = if own
		then material(
			own:Lerp(WHITE, Tune.OWN_LIGHT),
			own,
			own:Lerp(Color3.new(), 1 - Tune.OWN_DEEP),
			own:Lerp(Color3.new(), 1 - Tune.OWN_DARK)
		)
		else MATERIALS[made.Of]
	local tones = {
		Pixels = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Tune.HOT),
			ColorSequenceKeypoint.new(Tune.HOT_SHARE, paint.Light),
			ColorSequenceKeypoint.new(Tune.HUE_SHARE, paint.Hue),
			ColorSequenceKeypoint.new(Tune.DEEP_SHARE, paint.Deep),
			ColorSequenceKeypoint.new(1, paint.Dark),
		}),
		Puffs = ColorSequence.new(paint.Hue:Lerp(WHITE, Tune.PUFF_LIGHTEN)),
		Shade = ColorSequence.new(paint.Deep, paint.Dark),
		Sparks = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Tune.HOT),
			ColorSequenceKeypoint.new(Tune.SPARK_LIT_SHARE, paint.Light),
			ColorSequenceKeypoint.new(Tune.SPARK_HUE_SHARE, paint.Hue),
			ColorSequenceKeypoint.new(1, paint.Deep),
		}),
	}
	if not own then tonesByMaterial[made.Of] = tones end
	return tones
end

local function newLook(enemyData: TData.TEnemy, scale: number): TBodyLook
	local made = enemyData.Pieces or PLAIN
	return {
		Tones = tonesOf(made),
		Bricks = made.Bricks,
		Hero = made.Hero,
		LookHeroes = made.LookHeroes,
		Scale = scale,
	}
end

-- `height` is the body's (its aim shape's): a type's is the same every time, so its scale is worked out once.
local function lookOf(enemyData: TData.TEnemy, height: number): TBodyLook
	local known = looks[enemyData.Id]
	if known then return known end

	local look =
		newLook(enemyData, math.max(math.round(height / Tune.REFERENCE_HEIGHT / Tune.SCALE_STEP), 1) * Tune.SCALE_STEP)
	looks[enemyData.Id] = look
	return look
end

-- `look`, enemy type `id`'s, with its bricks burnt nearly to `charred`: a breath of its own colours left in each.
local function burntLook(id: number, look: TBodyLook, charred: Color3): TBodyLook
	local known = charredLooks[id]
	if known then return known end
	local bricks = table.create(#look.Bricks)
	for index, color in look.Bricks do
		bricks[index] = color:Lerp(charred, Tune.CHARRED - (index % 3) * 0.07)
	end
	local burnt = table.clone(look)
	burnt.Bricks, burnt.Hero, burnt.LookHeroes = bricks, look.Hero:Lerp(charred, Tune.CHARRED), nil
	charredLooks[id] = burnt
	return burnt
end

-- A boss's look for a bullet of `damage`: its light grows with the shot, never with the body.
local function bossLookOf(enemyData: TData.TEnemy, damage: number): TBodyLook
	local share = (damage / Tune.BOSS_REFERENCE_DAMAGE) ^ Tune.BOSS_DAMAGE_EXPONENT
	local step = Tune.SCALE_STEP
	local scale = math.clamp(math.round(share / step) * step, Tune.BOSS_LEAST_SCALE, Tune.BOSS_MOST_SCALE)
	local byScale = bossLooks[enemyData.Id]
	if not byScale then
		byScale = {}
		bossLooks[enemyData.Id] = byScale
	end
	local known = byScale[scale]
	if known then return known end

	local look = newLook(enemyData, scale)
	byScale[scale] = look
	return look
end

local function newBurst(pool: TBurstPool): TBurst
	local attachment = pool.Template:Clone()
	local emitters = table.create(#pool.Names)
	for index, name in pool.Names do
		emitters[index] = emitterNamed(attachment, name) :: ParticleEmitter
		heldFx.Add(emitters[index])
	end

	local tinted, tints = {}, {}
	for index, name in pool.Names do
		local tint = TINTED[name]
		if not tint then continue end
		tinted[#tinted + 1] = emitters[index]
		tints[#tints + 1] = tint
	end

	local burst = {
		Attachment = attachment,
		Emitters = emitters,
		Tinted = tinted,
		Tints = tints,
		Tones = nil,
		Scale = 1,
	}
	burstHost.Adopt(attachment)
	return burst
end

-- Every layer's Size at `scale`, kept on the pool.
local function sizesAt(pool: TBurstPool, scale: number): { NumberSequence }
	local known = pool.Sizes[scale]
	if known then return known end

	local base = pool.Sizes[1]
	local sizes = table.create(#base)
	for index, sequence in base do
		sizes[index] = scaledSequence(sequence, scale)
	end

	pool.Sizes[scale] = sizes
	return sizes
end

-- Throws the pool's next copy at `frame` (+Y is the way its layers fly), sized and coloured for the body. A copy
-- writes its sizes and colours only when the body differs from its last one's: a material's types share their tones.
local function fire(pool: TBurstPool, look: TBodyLook, frame: CFrame)
	local slot = pool.Next
	pool.Next = slot % Tune.SLOTS + 1
	local burst = pool.Slots[slot]
	if not burst then
		burst = newBurst(pool)
		pool.Slots[slot] = burst
	end

	burstHost.Place(burst.Attachment, frame)
	local emitters = burst.Emitters
	if burst.Scale ~= look.Scale then
		burst.Scale = look.Scale
		local sizes = sizesAt(pool, look.Scale)
		for i, emitter in emitters do
			emitter.Size = sizes[i]
		end
	end
	local tones = look.Tones
	if burst.Tones ~= tones then
		burst.Tones = tones
		local tints = burst.Tints
		for i, emitter in burst.Tinted do
			emitter.Color = (tones :: any)[tints[i]]
		end
	end
	local least, most = pool.Least, pool.Most
	for i, emitter in emitters do
		local low, high = least[i], most[i]
		fxBudget.Emit(emitter, if low == high then low else random:NextInteger(low, high), frame.Position)
	end
end

-- A frame at `position` with +Y on `up`.
local function facing(position: Vector3, up: Vector3): CFrame
	local side = if math.abs(up.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis
	return CFrame.fromMatrix(position, side:Cross(up).Unit, up)
end

-- Straight across the floor from `from`, where a blow came from, to the body at `chest`; nil from right over it, or
-- with nobody dealing it.
local function awayFrom(from: Vector3?, chest: Vector3): Vector3?
	if not from then return nil end
	local flat = Vector3.new(chest.X - from.X, 0, chest.Z - from.Z)
	return if flat.Magnitude > 0.1 then flat.Unit else nil
end

local function roll(range: NumberRange): number
	return random:NextNumber(range.Min, range.Max)
end

-- `tier`'s stud bricks off a body whose burst was thrown at `frame`, in what it is made of, `bodyCount` off one of
-- REFERENCE_HEIGHT: `chest` and `aim` are the
-- body's aim point and shape (EnemiesCore.AimShape: chest height, height, half width), `from` where the blow came
-- from when somebody dealt it.
local function throwPieces(
	tier: TTier,
	found: TKit,
	look: TBodyLook,
	frame: CFrame,
	chest: Vector3,
	aim: vector,
	from: Vector3?,
	bodyCount: number
)
	local distance = (cameraPosition - chest).Magnitude
	local wanted = math.round(bodyCount * look.Scale)
	local count = thrownPieces.Allowed(pieces, wanted, distance)
	local bricks, colors = found.Bricks, look.Bricks
	if count == 0 or #bricks == 0 then return end
	local away = awayFrom(from, chest)

	-- The body stands on its floor, so no piece looks for one until it comes down.
	local feet = chest.Y - aim.x
	local origin = frame.Position
	local spread = aim.z * Tune.WHOLE_SPREAD
	local side, out, lift = tier.Side, tier.Out, tier.Lift
	for i = 1, count do
		local position, color
		if tier.IsWhole then
			-- A piece from each slice of the body, bottom to top, of what it is there.
			local share = (i - random:NextNumber()) / count
			position = Vector3.new(
				chest.X + random:NextNumber(-spread, spread),
				feet + share * aim.y,
				chest.Z + random:NextNumber(-spread, spread)
			)
			color = colors[math.clamp(math.ceil(share * #colors), 1, #colors)]
		else
			position = origin + random:NextUnitVector() * Tune.PIECE_JITTER
			color = colors[random:NextInteger(1, #colors)]
		end

		local turn = random:NextNumber(0, math.pi * 2)
		local velocity = Vector3.new(math.cos(turn), 0, math.sin(turn))
				* random:NextNumber(side * Tune.SIDE_LEAST, side)
			+ Vector3.new(0, random:NextNumber(lift.Min, lift.Max), 0)
		if away then
			velocity += away * random:NextNumber(out.Min, out.Max)
		end
		thrownPieces.Throw(pieces, bricks[random:NextInteger(1, #bricks)], color, position, velocity, feet)
	end
end

-- One burst of `tier` on a body, and its pieces (now, or once its flash has gone: TTier.PiecesLater). `killedBody`: the
-- body it killed, which keeps some of them where `isKept`.
local function burstOn(
	tier: TTier,
	enemyData: TData.TEnemy,
	chest: Vector3,
	aim: vector,
	from: Vector3?,
	killedBody: TKilled?,
	isKept: boolean?
)
	local found = kitOf()
	if not found then return end
	local distance = (cameraPosition - chest).Magnitude
	if distance > Tune.BURST_RANGE * fxBudget.Scale() then return end

	local look = lookOf(enemyData, aim.y)
	local charred = EnemyImpacts.Charred
	if charred then look = burntLook(enemyData.Id, look, charred) end
	local away = awayFrom(from, chest)
	-- A body going whole bursts from its middle, its ring flat like the floor's studs. A blow bursts on the side it
	-- came from and fountains up and back that way, where whoever dealt it sees it instead of the body's back.
	local frame = CFrame.new(chest)
	if away and not tier.IsWhole then
		local up = (Vector3.yAxis - away * Tune.SPRAY_LEAN).Unit
		frame = facing(chest - away * (aim.z * Tune.SURFACE_SHARE), up)
	end
	local pool = found.Pools[tier.Burst]
	if pool then fire(pool, look, frame) end

	local count = random:NextInteger(tier.Pieces.Min, tier.Pieces.Max)
	local isLater = tier.PiecesLater
	if not isLater and not isKept then
		throwPieces(tier, found, look, frame, chest, aim, from, count)
		return
	end

	local later: TLaterPieces = {
		At = heldFx.Now() + Tune.WHOLE_PIECES_SECONDS,
		Tier = tier,
		Data = enemyData,
		Chest = chest,
		Aim = aim,
		From = from,
		Frame = frame,
		Count = count,
		HasBig = tier.IsWhole and killedBody ~= nil,
		ModelName = if killedBody then killedBody.ModelName else nil,
		Charred = charred,
	}
	if killedBody and isKept then
		local kept = table.clone(later)
		kept.At = heldFx.Now() + Tune.KEPT_WAIT
		kept.Count = math.min(random:NextInteger(Tune.KEPT_PIECES.Min, Tune.KEPT_PIECES.Max), count)
		killedBody.Kept = kept
		table.insert(uneaten, killedBody)
		later.Count -= kept.Count
		later.HasBig = false
	end
	if isLater then
		table.insert(laterPieces, later)
	else
		throwPieces(tier, found, look, frame, chest, aim, from, later.Count)
	end
end

-- What knocks a few voxels off the floor where a big brick of `look` strikes it; nil without the kit's.
local function knockOf(found: TKit, look: TBodyLook): ((at: Vector3) -> ())?
	local knock = knocks[nextKnock]
	if not knock then
		local pool = found.Pools.Hit
		local pattern = if pool then emitterNamed(pool.Template, "Pixels") else nil
		if not pattern then return nil end
		local at = burstHost.New("BrickKnock")
		local voxel = pattern:Clone()
		heldFx.Add(voxel)
		voxel.Parent = at
		knock = { At = at, Voxel = voxel }
		knocks[nextKnock] = knock
	end
	nextKnock = nextKnock % Tune.HERO_KNOCKS + 1

	knock.Voxel.Color = look.Tones.Sparks
	return function(at: Vector3)
		burstHost.PlaceAt(knock.At, at)
		fxBudget.Emit(knock.Voxel, Tune.HERO_KNOCK, at)
	end
end

-- The big brick of a body of `look` (its rig's name `modelName`), turned over and over and set down the right way up.
-- `struck` is told each time it strikes its floor.
local function launchHero(
	found: TKit,
	look: TBodyLook,
	modelName: string?,
	position: Vector3,
	velocity: Vector3,
	floor: number,
	struck: ((at: Vector3) -> ())?
)
	local template = found.Big
	if not template then return end
	local own = if look.LookHeroes and modelName then look.LookHeroes[modelName] else nil
	local right = Workspace.CurrentCamera.CFrame.RightVector
	thrownPieces.ThrowHero(pieces, template, own or look.Hero, position, velocity, floor, {
		Bounce = Tune.HERO_BOUNCE,
		Bounces = Tune.HERO_BOUNCES,
		ReboundMax = Tune.HERO_REBOUND_MAX,
		Rest = Tune.HERO_REST,
		Gravity = Tune.HERO_GRAVITY,
		Struck = struck,
		-- Across the view, so it is seen going over.
		Axis = if math.abs(right.X) > math.abs(right.Z) then Vector3.xAxis else Vector3.zAxis,
		Spin = Tune.HERO_SPIN,
	})
end

-- The big brick off a body come apart.
local function throwHero(found: TKit, look: TBodyLook, later: TLaterPieces)
	local chest, aim = later.Chest, later.Aim
	if thrownPieces.Allowed(pieces, 1, (cameraPosition - chest).Magnitude) == 0 then return end

	local feet = chest.Y - aim.x
	local at = Vector3.new(chest.X, feet + aim.y * Tune.HERO_FROM, chest.Z)
	local toChest = chest - cameraPosition
	local far = math.clamp((toChest.Magnitude - Tune.HERO_NEAR) / (Tune.HERO_FAR - Tune.HERO_NEAR), 0, 1)
	local up = roll(Tune.HERO_UP) + Tune.HERO_UP_FAR * far
	-- To the side of the view it is nearer the middle on, so it lands in it.
	local right = Workspace.CurrentCamera.CFrame.RightVector
	local side = if toChest:Dot(right) > 0 then -1 else 1
	local velocity = (awayFrom(later.From, chest) or Vector3.xAxis) * roll(Tune.HERO_AWAY)
		+ Vector3.new(right.X, 0, right.Z).Unit * (side * roll(Tune.HERO_ACROSS))
		+ Vector3.new(0, up, 0)
	launchHero(found, look, later.ModelName, at, velocity, feet, knockOf(found, look))
end

-- `body` (TakeKilled's) crunched at `at` with the jaws facing `out`: what it was made of flies out of them, and with
-- `isWhole` (all of it went in) its big brick is spat out after, to the `side` (1 the jaws' right, -1 left).
function EnemyImpacts.Crunch(body: TKilled, at: Vector3, out: Vector3, isWhole: boolean, side: number)
	local found = kitOf()
	if not found or #found.Bricks == 0 then return end
	local distance = (cameraPosition - at).Magnitude
	local look = lookOf(body.Data, body.Aim.y)
	local kept = body.Kept
	local wanted = if isWhole
		then Tune.CRUNCH_PIECES + (if kept then math.round(kept.Count * look.Scale) else 0)
		else random:NextInteger(Tune.CRUNCH_ALONE.Min, Tune.CRUNCH_ALONE.Max)

	local floor = thrownPieces.FloorUnder(at, pieces.FloorParams)
	local flat = Vector3.new(out.X, 0, out.Z)
	local ahead = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
	local right = ahead:Cross(Vector3.yAxis)
	local bricks, colors = found.Bricks, look.Bricks
	for _ = 1, thrownPieces.Allowed(pieces, wanted, distance) do
		local velocity = right * random:NextNumber(-Tune.CRUNCH_SIDE, Tune.CRUNCH_SIDE)
			+ ahead * roll(Tune.CRUNCH_OUT)
			+ Vector3.new(0, roll(Tune.CRUNCH_LIFT), 0)
		local color = colors[random:NextInteger(1, #colors)]
		thrownPieces.Throw(pieces, bricks[random:NextInteger(1, #bricks)], color, at, velocity, floor)
	end

	if not isWhole or thrownPieces.Allowed(pieces, 1, distance) == 0 then return end
	local spat = ahead * roll(Tune.SPIT_OUT)
		+ right * (side * roll(Tune.SPIT_SIDE))
		+ Vector3.new(0, roll(Tune.SPIT_UP), 0)
	-- (it knocks nothing off its floor: the bite throws its own particles)
	launchHero(found, look, body.ModelName, at, spat, floor, nil)
end

-- A blow that landed: a white-hot pixel in its warm light, voxels of what it is made of, and a few pieces knocked off.
function EnemyImpacts.EmitHit(enemyData: TData.TEnemy, chest: Vector3, aim: vector, from: Vector3?)
	if hitBursts >= Tune.MAX_HIT_BURSTS_PER_FRAME then return end
	hitBursts += 1
	burstOn(TIERS.Hit, enemyData, chest, aim, from)
end

-- A crit that did not kill: a harder hit's light and a few more pieces, on the blow's side.
function EnemyImpacts.EmitCrit(enemyData: TData.TEnemy, chest: Vector3, aim: vector, from: Vector3?)
	if hitBursts >= Tune.MAX_HIT_BURSTS_PER_FRAME then return end
	hitBursts += 1
	burstOn(TIERS.Crit, enemyData, chest, aim, from)
end

-- The killing blow: a hit's light, and more of the body coming off as it falls.
-- `modelName`: its rig's (TEnemy.Looks), for what that look wears.
function EnemyImpacts.EmitKill(enemyData: TData.TEnemy, chest: Vector3, aim: vector, from: Vector3?, modelName: string?)
	local body = remember(enemyData, chest, aim, modelName)
	if killBursts >= Tune.MAX_KILL_BURSTS_PER_FRAME then return end
	killBursts += 1
	local keeps = EnemyImpacts.KeepsBricks
	burstOn(TIERS.Kill, enemyData, chest, aim, from, body, keeps ~= nil and keeps(chest))
end

-- Whether an overkill's burst would be drawn now: one more this frame, with room for its particles.
function EnemyImpacts.CanBurst(): boolean
	return endBursts < Tune.MAX_END_BURSTS_PER_FRAME and fxBudget.HasRoom(Tune.END_BURST_PARTICLES)
end

-- A blow worth several times the body's health: the whole body comes apart in pieces under a flash and a square
-- shockwave. It stands in for the killing blow's burst and for the vanish.
function EnemyImpacts.EmitOverkill(
	enemyData: TData.TEnemy,
	chest: Vector3,
	aim: vector,
	from: Vector3?,
	modelName: string?
)
	local body = remember(enemyData, chest, aim, modelName)
	if endBursts >= Tune.MAX_END_BURSTS_PER_FRAME then return end
	endBursts += 1
	local keeps = EnemyImpacts.KeepsBricks
	burstOn(TIERS.Overkill, enemyData, chest, aim, from, body, keeps ~= nil and keeps(chest))
end

-- A body that goes on the spot (blown up, or past the corpse cap): puffs hide that it popped out of the world, and a
-- few of its pieces drop where it stood.
function EnemyImpacts.EmitVanish(enemyData: TData.TEnemy, chest: Vector3, aim: vector)
	if endBursts >= Tune.MAX_END_BURSTS_PER_FRAME then return end
	endBursts += 1
	burstOn(TIERS.Vanish, enemyData, chest, aim, nil)
end

-- A bullet going into a boss (`hit`) at hit.At, `out` the way back to the gun: its light, a chip or two, and its
-- sound (heard from the camera for the player's own, from the body for anybody else's). Called as the bullet passes
-- that point (gunFx, tracers), not on the server's word, so the light is on the bullet.
function EnemyImpacts.EmitBossHit(hit: TBossHit, out: Vector3)
	local at = hit.At
	-- Not held to the bursts' cap: a frame past it still hears its blow.
	local now = os.clock()
	if now - bossHitHeardAt >= Tune.BOSS_HIT_SOUND_GAP then
		bossHitHeardAt = now
		local isCrystal = hit.Data.AnimationSet == "CrystalTRex" and #crystalHitPools > 0
		local pools = if isCrystal then crystalHitPools else bossHitPools
		SoundsCore.PlayPooledRandom(pools, if hit.IsOwn then cameraPosition else at)
	end

	if bossBursts >= Tune.MAX_BOSS_BURSTS_PER_FRAME then return end
	local found = kitOf()
	if not found then return end
	local distance = (cameraPosition - at).Magnitude
	if distance > Tune.BURST_RANGE * fxBudget.Scale() then return end
	bossBursts += 1

	local tier = TIERS.BossHit
	local look = bossLookOf(hit.Data, hit.Damage)
	local pool = found.Pools[tier.Burst]
	if pool then fire(pool, look, facing(at, out)) end

	local bricks, colors = found.Bricks, look.Bricks
	local count = thrownPieces.Allowed(pieces, random:NextInteger(tier.Pieces.Min, tier.Pieces.Max), distance)
	if count == 0 or #bricks == 0 then return end

	local floorY = thrownPieces.FloorUnder(at)
	local flat = Vector3.new(out.X, 0, out.Z)
	local away = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zero
	for _ = 1, count do
		local turn = random:NextNumber(0, math.pi * 2)
		local velocity = Vector3.new(math.cos(turn), 0, math.sin(turn)) * random:NextNumber(0, tier.Side)
			+ away * random:NextNumber(tier.Out.Min, tier.Out.Max)
			+ Vector3.new(0, random:NextNumber(tier.Lift.Min, tier.Lift.Max), 0)
		local position = at + random:NextUnitVector() * Tune.PIECE_JITTER
		local color = colors[random:NextInteger(1, #colors)]
		thrownPieces.Throw(pieces, bricks[random:NextInteger(1, #bricks)], color, position, velocity, floorY)
	end
end

local function throwLater(later: TLaterPieces)
	local found = kitOf()
	if not found then return end
	local look = lookOf(later.Data, later.Aim.y)
	if later.Charred then look = burntLook(later.Data.Id, look, later.Charred) end
	throwPieces(later.Tier, found, look, later.Frame, later.Chest, later.Aim, later.From, later.Count)
	if later.HasBig then throwHero(found, look, later) end
end

-- The bricks of every burst whose flash has gone, in the order they were thrown.
local function throwLaterPieces(now: number)
	while laterPieces[1] and laterPieces[1].At <= now do
		throwLater(table.remove(laterPieces, 1) :: TLaterPieces)
	end
end

-- The bricks of every body nobody came to eat.
local function throwUneaten(now: number)
	while uneaten[1] do
		local body = uneaten[1]
		local kept = body.Kept :: TLaterPieces
		if kept.At > now then return end
		table.remove(uneaten, 1)
		body.Kept = nil
		throwLater(kept)
	end
end

-- At the top of the frame, so a kill arriving between steps counts toward the frame it is drawn in. Moves the
-- pieces in the air too.
function EnemyImpacts.BeginFrame()
	killsThisFrame = 0
	massKillTier = 0
	hitBursts = 0
	killBursts = 0
	endBursts = 0
	bossBursts = 0
	cameraPosition = Workspace.CurrentCamera.CFrame.Position
	if laterPieces[1] then throwLaterPieces(heldFx.Now()) end
	if uneaten[1] then throwUneaten(heldFx.Now()) end
	thrownPieces.Step(pieces, heldFx.Scale())
end

return EnemyImpacts
