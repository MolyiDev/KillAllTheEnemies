-- What a blow sounds and looks like on an enemy body: one shared palette for every type, tiered by how hard the blow
-- was (a hit, a kill, an overkill, and a wipe layer over the top), since a round is one kind of creature dying hundreds
-- of times and the eye and ear have to be told how hard, not what. A type that names its own clips (TEnemy.Sounds)
-- speaks on top. A burst is glowing pixels of the body's skin and stud pieces in its own colours knocked off it
-- (TEnemy.Colors; the pieces are GlobalClient/Utils/thrownPieces). Its look is authored on templates at
-- ReplicatedStorage.Effects.EnemyFx, a place instance, not Rojo, made by Assets/effects/enemy (its README.md).
--
-- Every entry point is an event already capped upstream (EnemiesController's per-body hit debounce, one cry per
-- volley, the bursts' own cap a frame), so the cross-module call is paid a handful of times a frame, never per body.
-- Up to 255 bodies are hit at once: nothing here makes a light or a Highlight, and the piece pool is the budget.
-- No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)
local TData = require(ReplicatedStorage.Types.TData)
local fxBudget = require(script.Parent.fxBudget)

local Effects = ReplicatedStorage:WaitForChild("Effects")

local HIT_VOICES_EACH = 3
local KILL_VOICES_EACH = 3
local MASS_VOICES_EACH = 2
local HIT_GROUP = "Enemies"
local KILL_GROUP = "Enemies.Kills"
local DEATH_SOUND_VOLUME_SCALE = 0.6
-- Kills on one frame past which the gore stops saying how big the moment was and a wipe layer plays over it, once.
local MASS_KILL_BIG = 8
local MASS_KILL_HUGE = 18

local KIT = "EnemyFx"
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
	-- A blow's pieces start within this of its burst, and are the skin's colour this often, else the top's.
	PIECE_JITTER = 0.4,
	BLOW_SKIN_CHANCE = 0.5,
	-- A body coming apart throws its pieces from within this share of its half width round its middle.
	WHOLE_SPREAD = 0.5,
	-- An R6 body by height: legs to here, head from here; between them a piece is the top's, or an arm's skin this
	-- often. A body coming apart throws each slice in what it wears.
	LEGS_SHARE = 0.4,
	HEAD_SHARE = 0.8,
	ARM_CHANCE = 0.3,
	-- A piece is thrown at least this share of its tier's Side, so none drops straight down through the body.
	SIDE_LEAST = 0.3,
	-- Pixels are paint in the body's own skin (VFX.md 68): born white-hot, this far toward white for a blink
	-- (HOT_SHARE), the full skin by SKIN_SHARE, and its deep tone by DEEP_SHARE, ending in its dark while still solid.
	-- A puff is paler, since it is dust and not a piece of the body.
	HOT = Color3.fromRGB(255, 248, 215),
	HOT_SHARE = 0.1,
	PIXEL_LIGHTEN = 0.25,
	SKIN_SHARE = 0.32,
	DEEP_SHARE = 0.74,
	PUFF_LIGHTEN = 0.5,
	-- The skin's deep tone (Assets/effects/pistol's deep_of): its own hue, this saturated at least and at most, at
	-- this share of its brightness; DARK_VALUE for what a ramp ends in. A warm hue cools toward red as it darkens.
	-- Near black, a pixel reads as dirt (a black box over the floor): a dark skin's deep tone is held at
	-- DEEP_LEAST and DARK_LEAST brightness, or the skin's own times DEEP_KEEP and DARK_KEEP when it is darker still.
	DEEP_SATURATION_LEAST = 0.72,
	DEEP_SATURATION_MOST = 0.88,
	DEEP_VALUE = 0.6,
	DARK_VALUE = 0.37,
	DEEP_LEAST = 0.45,
	DARK_LEAST = 0.3,
	DEEP_KEEP = 0.9,
	DARK_KEEP = 0.68,
	-- Sparks cool from white-hot through the skin's light to the full skin by SPARK_SKIN_SHARE, then its deep tone.
	SPARK_LIT_SHARE = 0.25,
	SPARK_SKIN_SHARE = 0.55,
	-- An overkill's flash is its own picture: the body's pieces and its head fly out this long after it.
	WHOLE_PIECES_SECONDS = 0.045,
	NO_COLORS = Color3.fromRGB(150, 150, 150),
	-- An overkill's head: one brick in the skin's colour off the top of the body, thrown highest of everything (studs a
	-- second up, away from the blow and across), so the eye has one piece of the body to follow. It bounces BOUNCES
	-- times keeping BOUNCE of its speed, lies REST seconds, then sinks, and trails the skin's pixels one every
	-- TRAIL_EVERY studs through its first TRAIL_BOUNCES bounces. Its own copies of the pixel layer, taken in turn.
	HEAD_UP = NumberRange.new(34, 40),
	HEAD_OUT = NumberRange.new(6, 10),
	HEAD_ACROSS = 4,
	HEAD_BOUNCE = 0.62,
	HEAD_BOUNCES = 3,
	HEAD_REBOUND_MAX = 30,
	HEAD_REST = 1.2,
	HEAD_TRAIL_EVERY = 0.7,
	HEAD_TRAIL_BOUNCES = 2,
	HEAD_TRAIL_SIZE = 0.9,
	HEAD_TRAILS = 4,
})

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
	-- The pieces (and an overkill's head) wait Tune.WHOLE_PIECES_SECONDS after the light, or fly with it.
	PiecesLater: boolean?,
}

-- A third of a blow's pixels are the skin's deep tone (Shade): swapped out of its bright ones, never added.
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
		Layers = table.freeze({ Core = ONE, Pixels = NumberRange.new(6, 8), Shade = NumberRange.new(3, 4) }),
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

-- One copy of a template under Workspace.Terrain (where an attachment's CFrame is its world CFrame, so there is no
-- host part to move): its emitters in the pool's layer order, the ones recoloured per body beside the look's colour
-- each takes (TINTED), and what it was last sized and coloured for.
type TBurst = {
	Attachment: Attachment,
	Emitters: { ParticleEmitter },
	Tinted: { ParticleEmitter },
	Tints: { string },
	Scale: number,
	Look: TBodyLook?,
}

-- Copies of one template, taken in turn, made on their first use. Its layers are parallel arrays (name, fewest and
-- most thrown), so a burst is a plain loop of Emit calls with nothing looked up by name. Sizes holds each layer's
-- Size sequence at each body scale, built the first time a body of that scale is hit: a copy that changes scale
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

-- The kit's templates, found once.
type TKit = { Bricks: { BasePart }, Head: BasePart?, Pools: { [string]: TBurstPool } }

-- A trail an overkill's head leaves (Tune.HEAD_*): one emitter on its own attachment, so two heads in one frame never
-- share one (an emitter moved and fired twice a frame draws one burst), and how far its head went since its last pixel.
type THeadTrail = { Attachment: Attachment, Emitter: ParticleEmitter, Travel: number }

-- A type's body as its bursts draw it: its colours (TEnemy.Colors) and its scale against REFERENCE_HEIGHT.
type TBodyLook = {
	Pixels: ColorSequence,
	Puffs: ColorSequence,
	Shade: ColorSequence,
	Sparks: ColorSequence,
	Skin: Color3,
	Top: Color3,
	Legs: Color3,
	Scale: number,
}

-- The layers recoloured per body, and which of the look's colours each takes (TBodyLook's fields). A template from
-- before a layer was added has no such emitter, and is drawn as it was.
local TINTED = table.freeze({
	Pixels = "Pixels",
	Chunks = "Pixels",
	Puffs = "Puffs",
	Shade = "Shade",
	DarkLines = "Shade",
	Flecks = "Sparks",
})

-- A burst whose pieces wait for its flash (TTier.PiecesLater): what they are thrown for, and when.
type TLaterPieces = {
	At: number,
	Tier: TTier,
	Data: TData.TEnemy,
	Chest: Vector3,
	Aim: vector,
	From: Vector3?,
	Frame: CFrame,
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
-- The heads' trails, taken in turn.
local headTrails: { THeadTrail } = {}
local nextHeadTrail = 1
-- A boss's look at each bullet's scale: its colours, sized by the shot.
local bossLooks: { [number]: { [number]: TBodyLook } } = {}
-- The heads an overkill kept rather than threw (KeepsHead): where each was, its skin and when. And every killed body's
-- skin, where and when (SkinNear).
local keptHeads: { { At: Vector3, Color: Color3, KeptAt: number } } = {}
-- Bursts whose pieces are still to fly, in the order they were thrown.
local laterPieces: { TLaterPieces } = {}
local killedSkins: { { At: Vector3, Color: Color3, KeptAt: number } } = {}
-- Either list keeps what is no older than this (nothing asks after a second).
local REMEMBER_SECONDS = 1

-- Notes `at` and `color` now in `list`, letting go of what is too old to be asked after (in time order).
local function remember(list: { { At: Vector3, Color: Color3, KeptAt: number } }, at: Vector3, color: Color3)
	local now = os.clock()
	while list[1] and now - list[1].KeptAt > REMEMBER_SECONDS do
		table.remove(list, 1)
	end
	table.insert(list, { At = at, Color = color, KeptAt = now })
end

-- Asked as an overkill would throw its head from `at`: true keeps it where it is to be taken (TakeKeptHead) instead,
-- the Queen's Fangs' legs spearing it (EquipmentTricksController's Bite).
EnemyImpacts.KeepsHead = nil :: ((at: Vector3) -> boolean)?

-- The skin of a body killed within `reach` of `at` (across the floor) in the last `seconds`, or nil: what a head
-- taken from it is drawn in when nothing else says.
function EnemyImpacts.SkinNear(at: Vector3, reach: number, seconds: number): Color3?
	local now = os.clock()
	for index = #killedSkins, 1, -1 do
		local killed = killedSkins[index]
		if now - killed.KeptAt > seconds then
			table.remove(killedSkins, index)
			continue
		end
		local offset = killed.At - at
		if offset.X * offset.X + offset.Z * offset.Z <= reach * reach then return killed.Color end
	end

	return nil
end

-- An overkill's head kept within `reach` of `at` (across the floor) in the last `seconds`, taken: where it was and its
-- skin. nil when none was.
function EnemyImpacts.TakeKeptHead(at: Vector3, reach: number, seconds: number): (Vector3?, Color3?)
	local now = os.clock()
	for index = #keptHeads, 1, -1 do
		local kept = keptHeads[index]
		if now - kept.KeptAt > seconds then
			table.remove(keptHeads, index)
			continue
		end
		local offset = kept.At - at
		if offset.X * offset.X + offset.Z * offset.Z > reach * reach then continue end
		table.remove(keptHeads, index)
		return kept.At, kept.Color
	end

	return nil, nil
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

-- The gore plays under a type's own death cry, not instead of it: the cry says what died, the gore what the blow did.
-- An overkill has its own, bigger take in place of the kill's.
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

	local bricks = {}
	-- An overkill's head is the kit's Brick.
	local head = nil
	local debris = templates:FindFirstChild("Debris")
	if debris then
		for _, child in debris:GetChildren() do
			if not child:IsA("BasePart") then continue end
			bricks[#bricks + 1] = child
			if child.Name == "Brick" then head = child end
		end
	end

	-- Two tiers may throw one template (a kill's light is a hit's): it is one pool.
	local pools = {}
	for _, tier in TIERS do
		local template = templates:FindFirstChild(tier.Template or tier.Burst)
		if pools[tier.Burst] or not template or not template:IsA("Attachment") then continue end
		pools[tier.Burst] = newPool(template, tier.Layers, tier.SizeShare or 1)
	end

	local found = { Bricks = bricks, Head = head, Pools = pools }
	kit = found
	return found
end

-- `color`'s deep tone at `value` of its brightness (no darker than `least`, or `keep` of its own): its own hue, more
-- saturated (a grey stays grey), a warm one turned toward red. The effect generators' deep_of, so a template's own
-- deep tones match it.
local function deepOf(color: Color3, value: number, least: number, keep: number): Color3
	local hue, saturation, brightness = color:ToHSV()
	if saturation > 0.15 then
		saturation = math.clamp(saturation, Tune.DEEP_SATURATION_LEAST, Tune.DEEP_SATURATION_MOST)
	end
	if hue < 75 / 360 then
		hue *= 0.65
	end
	return Color3.fromHSV(hue, saturation, math.max(brightness * value, math.min(least, brightness * keep)))
end

local function newLook(enemyData: TData.TEnemy, scale: number): TBodyLook
	local colors = enemyData.Colors
	local skin = if colors then colors.Skin else Tune.NO_COLORS
	local lit = skin:Lerp(WHITE, Tune.PIXEL_LIGHTEN)
	local deep = deepOf(skin, Tune.DEEP_VALUE, Tune.DEEP_LEAST, Tune.DEEP_KEEP)
	local dark = deepOf(skin, Tune.DARK_VALUE, Tune.DARK_LEAST, Tune.DARK_KEEP)
	return {
		Pixels = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Tune.HOT),
			ColorSequenceKeypoint.new(Tune.HOT_SHARE, lit),
			ColorSequenceKeypoint.new(Tune.SKIN_SHARE, skin),
			ColorSequenceKeypoint.new(Tune.DEEP_SHARE, deep),
			ColorSequenceKeypoint.new(1, dark),
		}),
		Puffs = ColorSequence.new(skin:Lerp(WHITE, Tune.PUFF_LIGHTEN)),
		Shade = ColorSequence.new(deep, dark),
		Sparks = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Tune.HOT),
			ColorSequenceKeypoint.new(Tune.SPARK_LIT_SHARE, lit),
			ColorSequenceKeypoint.new(Tune.SPARK_SKIN_SHARE, skin),
			ColorSequenceKeypoint.new(1, deep),
		}),
		Skin = skin,
		Top = if colors then colors.Top else Tune.NO_COLORS,
		Legs = if colors then colors.Legs else Tune.NO_COLORS,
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
	end

	local tinted, tints = {}, {}
	for name, tint in TINTED do
		local emitter = emitterNamed(attachment, name)
		if not emitter then continue end
		tinted[#tinted + 1] = emitter
		tints[#tints + 1] = tint
	end

	local burst = {
		Attachment = attachment,
		Emitters = emitters,
		Tinted = tinted,
		Tints = tints,
		Scale = 1,
		Look = nil,
	}
	attachment.Parent = Workspace.Terrain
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
-- writes its sizes and colours only when the body differs from its last one's.
local function fire(pool: TBurstPool, look: TBodyLook, frame: CFrame)
	local slot = pool.Next
	pool.Next = slot % Tune.SLOTS + 1
	local burst = pool.Slots[slot]
	if not burst then
		burst = newBurst(pool)
		pool.Slots[slot] = burst
	end

	local emitters = burst.Emitters
	if burst.Scale ~= look.Scale then
		burst.Scale = look.Scale
		local sizes = sizesAt(pool, look.Scale)
		for i, emitter in emitters do
			emitter.Size = sizes[i]
		end
	end
	if burst.Look ~= look then
		burst.Look = look
		local tints = burst.Tints
		for i, emitter in burst.Tinted do
			emitter.Color = (look :: any)[tints[i]]
		end
	end

	burst.Attachment.CFrame = frame
	local least, most = pool.Least, pool.Most
	local at = burst.Attachment.WorldPosition
	for i, emitter in emitters do
		local low, high = least[i], most[i]
		fxBudget.Emit(emitter, if low == high then low else random:NextInteger(low, high), at)
	end
end

-- A frame at `position` with +Y on `up`.
local function facing(position: Vector3, up: Vector3): CFrame
	local side = if math.abs(up.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis
	return CFrame.fromMatrix(position, side:Cross(up).Unit, up)
end

-- What the body wears at `share` of its height.
local function colorAt(look: TBodyLook, share: number): Color3
	if share < Tune.LEGS_SHARE then return look.Legs end
	if share > Tune.HEAD_SHARE or random:NextNumber() < Tune.ARM_CHANCE then return look.Skin end
	return look.Top
end

-- `tier`'s stud pieces off a body whose burst was thrown at `frame`, in what it wears: `chest` and `aim` are the
-- body's aim point and shape (EnemiesCore.AimShape: chest height, height, half width), `from` where the blow came
-- from when somebody dealt it.
local function throwPieces(
	tier: TTier,
	found: TKit,
	enemyData: TData.TEnemy,
	frame: CFrame,
	chest: Vector3,
	aim: vector,
	from: Vector3?
)
	local distance = (cameraPosition - chest).Magnitude
	local look = lookOf(enemyData, aim.y)
	local flat = if from then Vector3.new(chest.X - from.X, 0, chest.Z - from.Z) else Vector3.zero
	local away = if flat.Magnitude > 0.1 then flat.Unit else nil
	local bricks = found.Bricks
	local wanted = math.round(random:NextInteger(tier.Pieces.Min, tier.Pieces.Max) * look.Scale)
	local count = thrownPieces.Allowed(pieces, wanted, distance)
	if count == 0 or #bricks == 0 then return end

	-- The body stands on its floor, so no piece looks for one until it comes down.
	local feet = chest.Y - aim.x
	local origin = frame.Position
	local spread = aim.z * Tune.WHOLE_SPREAD
	local side, out, lift = tier.Side, tier.Out, tier.Lift
	for i = 1, count do
		local position, color
		if tier.IsWhole then
			-- A piece from each slice of the body, bottom to top.
			local share = (i - random:NextNumber()) / count
			position = Vector3.new(
				chest.X + random:NextNumber(-spread, spread),
				feet + share * aim.y,
				chest.Z + random:NextNumber(-spread, spread)
			)
			color = colorAt(look, share)
		else
			position = origin + random:NextUnitVector() * Tune.PIECE_JITTER
			color = if random:NextNumber() < Tune.BLOW_SKIN_CHANCE then look.Skin else look.Top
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

-- One burst of `tier` on a body, and its pieces (now, or once its flash has gone: TTier.PiecesLater).
local function burstOn(tier: TTier, enemyData: TData.TEnemy, chest: Vector3, aim: vector, from: Vector3?)
	local found = kitOf()
	if not found then return end
	local distance = (cameraPosition - chest).Magnitude
	if distance > Tune.BURST_RANGE * fxBudget.Scale() then return end

	local look = lookOf(enemyData, aim.y)
	local flat = if from then Vector3.new(chest.X - from.X, 0, chest.Z - from.Z) else Vector3.zero
	local away = if flat.Magnitude > 0.1 then flat.Unit else nil
	-- A body going whole bursts from its middle, its ring flat like the floor's studs. A blow bursts on the side it
	-- came from and fountains up and back that way, where whoever dealt it sees it instead of the body's back.
	local frame = CFrame.new(chest)
	if away and not tier.IsWhole then
		local up = (Vector3.yAxis - away * Tune.SPRAY_LEAN).Unit
		frame = facing(chest - away * (aim.z * Tune.SURFACE_SHARE), up)
	end
	local pool = found.Pools[tier.Burst]
	if pool then fire(pool, look, frame) end

	if tier.PiecesLater then
		table.insert(laterPieces, {
			At = os.clock() + Tune.WHOLE_PIECES_SECONDS,
			Tier = tier,
			Data = enemyData,
			Chest = chest,
			Aim = aim,
			From = from,
			Frame = frame,
		})
		return
	end
	throwPieces(tier, found, enemyData, frame, chest, aim, from)
end

local function headTrailOf(found: TKit): THeadTrail?
	local trail = headTrails[nextHeadTrail]
	if not trail then
		local pool = found.Pools.Hit
		local pixels = if pool then emitterNamed(pool.Template, "Pixels") else nil
		if not pixels then return nil end
		local attachment = Instance.new("Attachment")
		attachment.Name = "HeadTrail"
		local emitter = pixels:Clone()
		emitter.Speed = NumberRange.new(0)
		emitter.Acceleration = Vector3.zero
		emitter.Drag = 0
		emitter.Lifetime = NumberRange.new(0.25, 0.35)
		emitter.Parent = attachment
		attachment.Parent = Workspace.Terrain
		trail = { Attachment = attachment, Emitter = emitter, Travel = 0 }
		headTrails[nextHeadTrail] = trail
	end
	nextHeadTrail = nextHeadTrail % Tune.HEAD_TRAILS + 1
	return trail
end

-- The piece an overkill's head is drawn as (the kit's Brick), to copy; nil until the kit is in the place.
function EnemyImpacts.HeadTemplate(): BasePart?
	local found = kitOf()
	return if found then found.Head else nil
end

local function throwHead(enemyData: TData.TEnemy, chest: Vector3, aim: vector, from: Vector3?)
	local found = kitOf()
	if not found then return end
	local look = lookOf(enemyData, aim.y)
	local feet = chest.Y - aim.x
	local head = Vector3.new(chest.X, feet + aim.y * (Tune.HEAD_SHARE + 1) / 2, chest.Z)
	local keeps = EnemyImpacts.KeepsHead
	if keeps and keeps(head) then
		remember(keptHeads, head, look.Skin)
		return
	end
	local distance = (cameraPosition - chest).Magnitude
	if thrownPieces.Allowed(pieces, 1, distance) == 0 then return end
	local brick = found.Head
	if not brick then return end
	local flat = if from then Vector3.new(chest.X - from.X, 0, chest.Z - from.Z) else Vector3.zero
	local away = if flat.Magnitude > 0.1 then flat.Unit else Vector3.xAxis
	local across = Vector3.yAxis:Cross(away)
	local velocity = away * random:NextNumber(Tune.HEAD_OUT.Min, Tune.HEAD_OUT.Max)
		+ across * random:NextNumber(-Tune.HEAD_ACROSS, Tune.HEAD_ACROSS)
		+ Vector3.new(0, random:NextNumber(Tune.HEAD_UP.Min, Tune.HEAD_UP.Max), 0)

	local trail = headTrailOf(found)
	local moved = nil
	if trail then
		local emitter = trail.Emitter
		emitter.Color = look.Pixels
		local size = Tune.HEAD_TRAIL_SIZE * look.Scale * voxels.Grown(emitter)
		emitter.Size = NumberSequence.new(size, 0)
		trail.Travel = 0
		moved = function(position: Vector3, travelled: number)
			trail.Travel += travelled
			local count = trail.Travel // Tune.HEAD_TRAIL_EVERY
			if count < 1 then return end
			trail.Travel -= count * Tune.HEAD_TRAIL_EVERY
			trail.Attachment.WorldPosition = position
			fxBudget.Emit(emitter, count, position)
		end
	end
	thrownPieces.ThrowHero(pieces, brick, look.Skin, head, velocity, feet, {
		Bounce = Tune.HEAD_BOUNCE,
		Bounces = Tune.HEAD_BOUNCES,
		ReboundMax = Tune.HEAD_REBOUND_MAX,
		Rest = Tune.HEAD_REST,
		Moved = moved,
		MovedBounces = Tune.HEAD_TRAIL_BOUNCES,
	})
end

-- A blow that landed: a white-hot pixel, pixels of the body's skin and a few of its stud pieces knocked off.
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
function EnemyImpacts.EmitKill(enemyData: TData.TEnemy, chest: Vector3, aim: vector, from: Vector3?)
	remember(killedSkins, chest, lookOf(enemyData, aim.y).Skin)
	if killBursts >= Tune.MAX_KILL_BURSTS_PER_FRAME then return end
	killBursts += 1
	burstOn(TIERS.Kill, enemyData, chest, aim, from)
end

-- A blow worth several times the body's health: the whole body comes apart in pieces under a flash and a square
-- shockwave. It stands in for the killing blow's burst and for the vanish.
function EnemyImpacts.EmitOverkill(enemyData: TData.TEnemy, chest: Vector3, aim: vector, from: Vector3?)
	remember(killedSkins, chest, lookOf(enemyData, aim.y).Skin)
	if endBursts >= Tune.MAX_END_BURSTS_PER_FRAME then return end
	endBursts += 1
	burstOn(TIERS.Overkill, enemyData, chest, aim, from)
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

	local bricks = found.Bricks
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
		thrownPieces.Throw(pieces, bricks[random:NextInteger(1, #bricks)], look.Skin, position, velocity, floorY)
	end
end

-- The pieces (and an overkill's head) of every burst whose flash has gone, in the order they were thrown.
local function throwLaterPieces(now: number)
	local found = kitOf()
	while laterPieces[1] and laterPieces[1].At <= now do
		local later = table.remove(laterPieces, 1) :: TLaterPieces
		if not found then continue end
		throwPieces(later.Tier, found, later.Data, later.Frame, later.Chest, later.Aim, later.From)
		if later.Tier == TIERS.Overkill then throwHead(later.Data, later.Chest, later.Aim, later.From) end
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
	if laterPieces[1] then throwLaterPieces(os.clock()) end
	thrownPieces.Step(pieces)
end

return EnemyImpacts
