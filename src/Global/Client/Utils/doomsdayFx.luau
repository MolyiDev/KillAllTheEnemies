-- Doomsday as it is seen (lichFx's kit, the giant skeleton of Assets/models/Abilities/GiantSkeleton: one skinned mesh
-- on its own clips): storm clouds rolling over their Lich and the light going violet, a crack of light from them to
-- each spot a guard claws out of, the guards keeping their posts round the Lich and gliding onto each blow the server
-- calls (a rake's claws through the floor, a slam's two fists), flinching from an enemy's blow that lands on them,
-- and at the end each guard dying where it floats, one after another. Timed in the match's seconds from the cast
-- (LichCore.Doomsday), so a blow is drawn landing on the frame it is dealt. Its ray and the charge before it are
-- Utils/doomRayFx.
-- The guards are scenery, never bodies: no Highlight, nothing queries them. A guard is one MeshPart moved by its
-- model's pivot, and its clips are its Animator's. It is hidden under the floor, never by Transparency: every write
-- of it on a skinned mesh rebuilds its cluster (performance/17).
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local lichFx = require(script.Parent.lichFx)
local LichCore = require(ReplicatedStorage.GlobalShared.Core.LichCore)

local doomsdayFx = {}

-- The guard's clips by name (LichCore.GUARD_CLIPS), set by whoever holds them: the uploaded Animations in the game,
-- registered sequences in a preview. A clip it lacks is not played.
doomsdayFx.Clips = {} :: { [string]: Animation }
-- Called as the clouds come over (the Lich), as a guard's fists break the floor (where it rises), as it roars once
-- up (its chest), as a guard starts a blow, as that blow lands (where its middle is, the blow's number, its reach),
-- as a blow lands on a guard (its chest), and through a guard's death: as it starts (its chest), as each hand's claws
-- catch it on the floor, as its ribs land, and as its bones are down.
doomsdayFx.OnCalled = nil :: ((casterId: number, at: Vector3) -> ())?
doomsdayFx.OnRise = nil :: ((casterId: number, at: Vector3) -> ())?
doomsdayFx.OnRoar = nil :: ((casterId: number, at: Vector3) -> ())?
doomsdayFx.OnSwing = nil :: ((casterId: number, at: Vector3, blowId: number) -> ())?
doomsdayFx.OnBlow = nil :: ((casterId: number, at: Vector3, blowId: number, reach: number) -> ())?
doomsdayFx.OnHit = nil :: ((casterId: number, at: Vector3) -> ())?
doomsdayFx.OnDeath = nil :: ((casterId: number, at: Vector3) -> ())?
doomsdayFx.OnCatch = nil :: ((casterId: number, at: Vector3) -> ())?
doomsdayFx.OnThud = nil :: ((casterId: number, at: Vector3) -> ())?
doomsdayFx.OnDown = nil :: ((casterId: number, at: Vector3) -> ())?

local UP = Vector3.yAxis
local DoomTune = LichCore.Doomsday
local BLOWS = LichCore.BLOWS
local END = LichCore.GuardEnd()
-- Whether the end is the Death (its beats below are that clip's own).
local IS_DEATH = END.Left == "DeathLeft"

local Tune = table.freeze({
	RISE = {
		Core = NumberRange.new(1, 1),
		Slit = NumberRange.new(4, 6),
		DarkSlit = NumberRange.new(2, 3),
		Shell = NumberRange.new(14, 18),
		Shade = NumberRange.new(6, 8),
		Puffs = NumberRange.new(10, 14),
		Chips = NumberRange.new(22, 30),
		Geyser = NumberRange.new(12, 18),
		Pixels = NumberRange.new(10, 14),
		Pool = NumberRange.new(1, 1),
	},
	RAKE = {
		Core = NumberRange.new(1, 1),
		Slit = NumberRange.new(1, 2),
		Bars = NumberRange.new(3, 5),
		Sparks = NumberRange.new(5, 8),
		Shade = NumberRange.new(2, 3),
		Chips = NumberRange.new(5, 8),
		Puffs = NumberRange.new(2, 3),
	},
	FALL = {
		Puffs = NumberRange.new(10, 14),
		Bone = NumberRange.new(16, 22),
		Motes = NumberRange.new(12, 16),
		Wisps = NumberRange.new(8, 12),
	},
	FIST = {
		Core = NumberRange.new(1, 1),
		Puffs = NumberRange.new(5, 7),
		Chips = NumberRange.new(12, 18),
		Geyser = NumberRange.new(5, 8),
		Pixels = NumberRange.new(5, 8),
		Pool = NumberRange.new(1, 1),
	},
	BODY = {
		Puffs = NumberRange.new(6, 9),
		Chips = NumberRange.new(8, 12),
		Heat = NumberRange.new(1, 1),
		Motes = NumberRange.new(6, 9),
	},
	ROAR = { Motes = NumberRange.new(14, 20), Wisps = NumberRange.new(10, 14) },
	TORN = { Motes = NumberRange.new(18, 24), Wisps = NumberRange.new(12, 16) },
	CLAW = {
		Core = NumberRange.new(1, 1),
		Puffs = NumberRange.new(3, 4),
		Chips = NumberRange.new(8, 12),
		Pixels = NumberRange.new(4, 6),
	},
	STRUCK = { Motes = NumberRange.new(8, 12) },
	-- The storm: a flat box of clouds CLOUD_SPAN studs across, CLOUD_HEIGHT over the Lich, rolling in at CLOUDS a
	-- second until the ray is fired and thinning after; a light swelling inside them FLASHES times a second, soul
	-- light falling out of them at FALL a second.
	CLOUD_SPAN = 110,
	CLOUD_HEIGHT = 46,
	CLOUDS = 34,
	CLOUDS_AFTER = 5,
	FLASHES = 1.6,
	RAIN = 18,
	-- The light goes violet for every eye within GRADE_NEAR of the Lich (none past GRADE_FAR): this much darker and
	-- harder, tinted GRADE_TINT, eased in over GRADE_IN, held GRADE_HOLD past the ray's firing, eased out over GRADE_OUT.
	GRADE_NEAR = 90,
	GRADE_FAR = 220,
	GRADE_BRIGHTNESS = -0.1,
	GRADE_CONTRAST = 0.1,
	GRADE_TINT = Color3.fromRGB(206, 190, 255),
	GRADE_IN = 0.7,
	GRADE_HOLD = 0.6,
	GRADE_OUT = 1.6,
	-- A guard's rise: a crack of the storm onto its spot as it starts (`Strike`), the floor broken HOLE studs out
	-- (times its size), BRICKS of it thrown; without its Rise clip it is brought up out of the floor by code.
	STRIKE = { Core = NumberRange.new(1, 1), Bolt = NumberRange.new(16, 22), Pixels = NumberRange.new(8, 12) },
	HOLE = 7,
	BRICKS = 16,
	RISE_DEPTH = 26,
	-- The Rise clip's beats (Assets/models/Abilities/GiantSkeleton/anim/clips.json), in seconds and in the guard's own
	-- frame at the size drawn (ahead of it, to its left): its fists punch up through the floor FISTS_SIDE either side
	-- and FISTS_AHEAD ahead as it starts, each breaking the floor FIST_HOLE studs out; its head comes through
	-- HEAD_AHEAD ahead at RISE_HEAD, its shoulders and ribs BODY_AHEAD ahead at RISE_BODY, and it roars at RISE_ROAR.
	-- The body shows no sooner than RISE_SHOWN after its clip starts: the frame before, its Animator has not posed it.
	FISTS_SIDE = 7.1,
	FISTS_AHEAD = 6.1,
	FIST_HOLE = 3.2,
	HEAD_AHEAD = 8,
	BODY_AHEAD = 1.5,
	RISE_HEAD = 0.5167,
	RISE_BODY = 0.8667,
	RISE_ROAR = 1.3667,
	RISE_SHOWN = 0.05,
	-- It follows the server's word, or the spot of the blow in hand, on a spring (FOLLOW a second; its facing at TURN):
	-- between words it is carried on at the speed the last two gave (at most DRIFT_AHEAD seconds of it; none from
	-- words DRIFT_STALE apart or a speed over DRIFT_MOST, a blow's glide).
	FOLLOW = 6,
	DRIFT_AHEAD = 0.2,
	DRIFT_STALE = 0.4,
	DRIFT_MOST = 30,
	TURN = 5,
	-- Its clips switch over BLEND seconds.
	BLEND = 0.3,
	-- A swing's claws rake the floor from one side of the blow to the other over RAKE_SECONDS from its Impact, in
	-- RAKE_POINTS bursts, a chunk of floor stood up behind each and a glowing square FURROW studs across left under
	-- it; RAKE_BRICKS thrown the way it rakes.
	RAKE_SECONDS = 0.16,
	RAKE_POINTS = 5,
	RAKE_BRICKS = 12,
	FURROW = 3,
	-- A slam's fists each break the floor FIST_CRATER of their reach out, FIST_BRICKS thrown.
	FIST_CRATER = 1.2,
	FIST_BRICKS = 10,
	-- The soul streaming off a guard's chest (its box CHEST over its spot, at the size drawn), particles a second.
	CHEST = 14,
	WAKE_MOTES = 9,
	WAKE_WISPS = 5,
	-- Gone with no collapse, a guard sinks away this fast.
	DROP_SECONDS = 0.5,
	-- A dying guard's clip comes in over END_BLEND. It throws BONES chips of bone as its bones land, and its heap is
	-- gone HEAP_HELD seconds before its clip ends.
	END_BLEND = 0.12,
	BONES = 16,
	HEAP_HELD = 0.08,
	-- From its end's Down to HEAP_HELD short of the clip's end, its heap sinks this deep (times its size: its tallest
	-- bones), then drops to RISE_DEPTH.
	HEAP_SINK = 10,
	-- A guard whose death was never heard of is let go this long past the latest it could have died.
	DEATH_LATE = 1,
	-- The Death clip's beats (anim/clips.json), in its own seconds and the guard's frame at the size drawn (ahead of
	-- it, to its left, for the clip that falls on its left: the other's are the other way across). The soul is torn
	-- out of it as it starts; it sinks onto its claws, one hand's into the floor at DEATH_CATCH and the other's at
	-- DEATH_CATCH2, each breaking it CLAW_HOLE studs out; an arm gives and it comes apart as it goes down, BREAK_BONES
	-- chips of bone thrown from its ribs BREAK_HEIGHT up at DEATH_BREAK; the ribs meet the floor at DEATH_THUD (dust);
	-- its skull lies still at the end's Down, from when its bones are a pile.
	DEATH_CATCH = 2.7,
	DEATH_CATCH2 = 2.95,
	DEATH_BREAK = 266 / 60,
	DEATH_THUD = 274 / 60,
	BREAK_BONES = 12,
	BREAK_HEIGHT = 5,
	CLAWS_AHEAD = 7.6,
	CLAWS_LEFT = -7.2,
	CLAWS2_AHEAD = 6.4,
	CLAWS2_LEFT = 6.6,
	CLAW_HOLE = 2,
	RIBS_AHEAD = 5.7,
	RIBS_LEFT = 3.4,
	-- A blow that lands within HIT_BODY studs of a guard's spot (at the size drawn, past the blow's own reach) knocks
	-- it back for HIT_SECONDS (the clip's), its clip in over HIT_BLEND, HIT_BONES chips struck off it; it is not
	-- knocked again for HIT_REST.
	HIT_BODY = 7,
	HIT_SECONDS = 1,
	HIT_BLEND = 0.08,
	HIT_BONES = 8,
	HIT_REST = 1.4,
})

type TGuard = {
	Index: number,
	-- How many times the model it is drawn (DoomTune.SIZE, or its Doomsday's own).
	Size: number,
	Post: Vector3,
	Model: Model?,
	Mesh: BasePart?,
	Animator: Animator?,
	Tracks: { [string]: AnimationTrack },
	Playing: AnimationTrack?,
	Wake: lichFx.TRider?,
	-- Where it floats and faces as drawn, where the server last said it is (it hunts on its own once up) and when
	-- (the Doomsday's age), how fast it was going then, and where the blow in hand wants it (nil: none).
	At: Vector3,
	Way: Vector3,
	WantAt: Vector3,
	WantWay: Vector3,
	ToldAge: number,
	Drift: Vector3,
	BlowAt: Vector3?,
	BlowWay: Vector3,
	-- The match's seconds into the Doomsday it rises, and since its blow in hand started (nil: none).
	RisesAt: number,
	HasRisen: boolean,
	-- How far through its rise's beats it is (the fists, the head, the body, the roar), and whether its body shows.
	RiseStep: number,
	IsShown: boolean,
	-- The age a blow that landed on it has it until, and the age it may be knocked again.
	HitUntil: number,
	HitRestAt: number,
	-- The age it began to die (nil: it has not), and how far through that death's beats it is (a hand's claws, the
	-- other's, its coming apart, the ribs, the bones down).
	DiedAt: number?,
	DeathStep: number,
	Blow: LichCore.TBlow?,
	BlowId: number,
	BlowAge: number,
	HasHit: boolean,
	Raked: number,
}

type TDoom = {
	CasterId: number,
	IsLocal: boolean,
	-- Where the Lich stood last, and the match's seconds since the cast.
	Feet: Vector3,
	Age: number,
	GuardSeconds: number,
	Guards: { TGuard },
	Storm: lichFx.TRider?,
	-- Over: the age it ended, and whether the guards die into bones (each when the server says, the others striking
	-- on meanwhile) or only go.
	EndedAt: number?,
	IsCollapse: boolean,
	-- Leaves the place's light as it is (Call).
	IsGradeless: boolean,
}

local dooms: { [number]: TDoom } = {}
local grade: ColorCorrectionEffect? = nil
local lastScale = 1

-- A guard's model, a copy of the place's own (nil while the place lacks it), unparented until it rises.
local function newGuardModel(size: number): (Model?, BasePart?, Animator?)
	local source = lichFx.Model("GiantSkeleton")
	if not source or not source:IsA("Model") then return nil, nil, nil end
	local model = source:Clone()
	-- Grown once as it is made, never while it is drawn (a Size write rebuilds its cluster).
	if size ~= 1 then model:ScaleTo(size) end
	local mesh = model:FindFirstChildWhichIsA("MeshPart", true)
	local animator = model:FindFirstChildWhichIsA("Animator", true)
	if mesh then
		mesh.Anchored = true
		mesh.CanCollide = false
		mesh.CanQuery = false
		mesh.CanTouch = false
		mesh.CastShadow = false
	end
	return model, mesh, animator
end

-- Clip `name`'s track on `guard`, loaded the first time it is asked for (its Animator must be in the world by then).
local function trackOf(guard: TGuard, name: string): AnimationTrack?
	local found = guard.Tracks[name]
	if found then return found end
	local animator = guard.Animator
	local clip = doomsdayFx.Clips[name]
	if not animator or not clip then return nil end
	local track = animator:LoadAnimation(clip)
	track.Priority = Enum.AnimationPriority.Action
	guard.Tracks[name] = track
	return track
end

-- Plays clip `name` on `guard` over whatever it was playing, at the match's speed.
local function play(guard: TGuard, name: string, isLooped: boolean, fade: number): AnimationTrack?
	local track = trackOf(guard, name)
	if not track then return nil end
	track.Looped = isLooped
	local playing = guard.Playing
	if playing and playing ~= track then playing:Stop(fade) end
	track:Play(fade, 1, lastScale)
	guard.Playing = track
	return track
end

-- The flat frame a guard floats in: its model's front is its +Z.
local function frameAt(at: Vector3, way: Vector3): CFrame
	return CFrame.lookAt(at, at - way)
end

-- A point of a blow in the guard's own frame (ahead of it, to its left; studs at the size drawn), on the floor.
local function blowPoint(at: Vector3, way: Vector3, ahead: number, left: number, size: number): Vector3
	local side = Vector3.new(way.Z, 0, -way.X)
	return lichFx.Floor(at + (way * ahead + side * left) * size + UP * 2)
end

-- Over with no piles (their Lich down, or a new run): its guards sink away and take no more word.
local function isDropped(doom: TDoom): boolean
	return doom.EndedAt ~= nil and not doom.IsCollapse
end

-- A Doomsday begins for Lich `casterId` (`isLocal`: the local player's own), who stands at `at` facing the flat unit
-- `way`: `guards` of them rise at their posts and stand `guardSeconds` once they strike. `size`: how many times the
-- model they are drawn (DoomTune.SIZE when nil; a show under a low ceiling draws them smaller, their posts as much
-- nearer). `isGradeless`: the place's light is left as it is (a shop show's storm, which stays behind its glass).
function doomsdayFx.Call(
	casterId: number,
	isLocal: boolean,
	at: Vector3,
	way: Vector3,
	guards: number,
	guardSeconds: number,
	size: number?,
	isGradeless: boolean?
)
	local drawn = size or DoomTune.SIZE
	-- Its posts stand as far out as its size has them.
	local postOut = DoomTune.POST * drawn / DoomTune.SIZE
	doomsdayFx.Drop(casterId)
	local feet = lichFx.Floor(at)
	local list = table.create(guards)
	for index = 1, guards do
		local post = LichCore.PostWay(index, way)
		local model, mesh, animator = newGuardModel(drawn)
		local guard: TGuard = {
			Index = index,
			Size = drawn,
			Post = post,
			Model = model,
			Mesh = mesh,
			Animator = animator,
			Tracks = {},
			Playing = nil,
			Wake = nil,
			At = lichFx.Floor(feet + post * postOut),
			WantAt = lichFx.Floor(feet + post * postOut),
			WantWay = post,
			ToldAge = 0,
			Drift = Vector3.zero,
			Way = post,
			BlowAt = nil,
			BlowWay = post,
			RisesAt = LichCore.GuardRises(index),
			HasRisen = false,
			RiseStep = 0,
			IsShown = false,
			HitUntil = 0,
			HitRestAt = 0,
			DiedAt = nil,
			DeathStep = 0,
			Blow = nil,
			BlowId = 0,
			BlowAge = 0,
			HasHit = false,
			Raked = 0,
		}
		list[index] = guard
	end

	local doom: TDoom = {
		CasterId = casterId,
		IsLocal = isLocal,
		Feet = feet,
		Age = 0,
		GuardSeconds = guardSeconds,
		Guards = list,
		Storm = lichFx.Stand(
			"Storm",
			Vector3.new(Tune.CLOUD_SPAN, 3, Tune.CLOUD_SPAN),
			CFrame.new(feet + UP * Tune.CLOUD_HEIGHT)
		),
		EndedAt = nil,
		IsCollapse = false,
		IsGradeless = isGradeless == true,
	}
	dooms[casterId] = doom
	local onCalled = doomsdayFx.OnCalled
	if onCalled then onCalled(casterId, feet) end
end

-- Where `casterId`'s guards float on the floor now (`ats`) and the flat way each faces, as the server says.
function doomsdayFx.Move(casterId: number, ats: { Vector3 }, ways: { Vector3 })
	local doom = dooms[casterId]
	if not doom or isDropped(doom) then return end
	for index, guard in doom.Guards do
		local at, way = ats[index], ways[index]
		if not at or not way or guard.DiedAt then continue end
		-- How fast it goes, from the last word: it is carried on between words, never stepped from one to the next.
		local since = doom.Age - guard.ToldAge
		local moved = Vector3.new(at.X - guard.WantAt.X, 0, at.Z - guard.WantAt.Z)
		local drift = if since > 0.02 and since < Tune.DRIFT_STALE then moved / since else Vector3.zero
		guard.Drift = if drift.Magnitude <= Tune.DRIFT_MOST then drift else Vector3.zero
		guard.WantAt = at
		guard.WantWay = way
		guard.ToldAge = doom.Age
	end
end

-- Guard `index` of `casterId`'s Doomsday starts blow `blowId` (LichCore.BLOWS), floating at `at` and facing the flat
-- unit `way` for it.
function doomsdayFx.Strike(casterId: number, index: number, blowId: number, at: Vector3, way: Vector3)
	local doom = dooms[casterId]
	local guard = if doom then doom.Guards[index] else nil
	local blow = BLOWS[blowId]
	if not doom or not guard or not blow or guard.DiedAt or isDropped(doom) then return end
	guard.Blow = blow
	guard.BlowId = blowId
	guard.BlowAge = 0
	guard.HasHit = false
	guard.Raked = 0
	guard.BlowAt = lichFx.Floor(at)
	guard.BlowWay = way
	play(guard, blow.Clip, false, Tune.BLEND)
	local onSwing = doomsdayFx.OnSwing
	if onSwing then onSwing(casterId, guard.BlowAt :: Vector3, blowId) end
end

-- `casterId`'s Doomsday is over: the guards die into bones one after another (`isCollapse`: each on its
-- doomsdayFx.Died, the others striking on until then), or only go (also when told so while they die).
function doomsdayFx.End(casterId: number, isCollapse: boolean)
	local doom = dooms[casterId]
	if not doom or (doom.EndedAt and (isCollapse or not doom.IsCollapse)) then return end
	doom.EndedAt = doom.Age
	doom.IsCollapse = isCollapse
	if isCollapse then return end
	for _, guard in doom.Guards do
		guard.Blow = nil
		guard.BlowAt = nil
	end
end

-- A guard's chest, where it floats.
local function chestOf(guard: TGuard): Vector3
	return guard.At + UP * (Tune.CHEST * guard.Size)
end

-- A blow has landed on `guard` from `to` (flat, from its spot to the blow): it is knocked back from it, out of the
-- clip for a blow from ahead or from that side.
local function knock(doom: TDoom, guard: TGuard, to: Vector3)
	local way = guard.Way
	local ahead = to:Dot(way)
	local left = to:Dot(Vector3.new(way.Z, 0, -way.X))
	local name = if ahead >= math.abs(left) then "Hit" elseif left >= 0 then "HitLeft" else "HitRight"
	if not play(guard, name, false, Tune.HIT_BLEND) then return end
	guard.HitUntil = doom.Age + Tune.HIT_SECONDS - Tune.BLEND
	guard.HitRestAt = doom.Age + Tune.HIT_REST
	-- A blow it had landed and was coming home from is cut short: the server starts its next when it will.
	guard.Blow = nil
	guard.BlowAt = nil

	local chest = chestOf(guard)
	local away = if to.Magnitude > 1e-3 then -to.Unit else -way
	lichFx.Bones(chest, Tune.HIT_BONES, away, 60, 0.7)
	lichFx.Burst("GuardWake", Tune.STRUCK, chest, away, lichFx.Sized(guard.Size))
	lichFx.Flash(chest, 0.9, lichFx.SOUL, 0.25)
	local onHit = doomsdayFx.OnHit
	if onHit then onHit(doom.CasterId, chest) end
end

-- A blow lands on the floor at `at`, `reach` studs round it (an enemy's or a boss's: whoever draws its warning says
-- so): every guard standing in it is knocked back from it. Seen only: a guard cannot be hurt.
function doomsdayFx.Struck(at: Vector3, reach: number)
	for _, doom in dooms do
		if isDropped(doom) then continue end
		local age = doom.Age
		for _, guard in doom.Guards do
			if guard.DiedAt or age < guard.RisesAt + DoomTune.RISE or age < guard.HitRestAt then continue end
			-- Never out of a blow it is gathering: that blow is the server's, and lands on the frame it is dealt.
			local blow = guard.Blow
			if blow and guard.BlowAge < blow.Chain then continue end
			local to = Vector3.new(at.X - guard.At.X, 0, at.Z - guard.At.Z)
			if to.Magnitude > reach + Tune.HIT_BODY * guard.Size then continue end
			knock(doom, guard, to)
		end
	end
end

local function releaseGuard(guard: TGuard)
	if guard.Model then guard.Model:Destroy() end
	if guard.Wake then lichFx.Unride(guard.Wake, 0.8) end
	guard.Model, guard.Mesh, guard.Animator, guard.Wake = nil, nil, nil, nil
end

local function release(doom: TDoom)
	for _, guard in doom.Guards do
		releaseGuard(guard)
	end
	if doom.Storm then lichFx.Unride(doom.Storm, 3.5) end
end

-- Gone at once.
function doomsdayFx.Drop(casterId: number)
	local doom = dooms[casterId]
	if not doom then return end
	dooms[casterId] = nil
	release(doom)
end

-- Until when (the match's seconds since the cast) `casterId`'s Doomsday lasts, and how far in it is; nil with none.
function doomsdayFx.AgeOf(casterId: number): number?
	local doom = dooms[casterId]
	return if doom then doom.Age else nil
end

-- A guard starts to rise: the bolt from the clouds, its fists up through the floor, its model in the world on its
-- Rise (unseen until its Animator has posed it under the floor).
local function rise(doom: TDoom, guard: TGuard)
	guard.HasRisen = true
	local at = guard.At
	local size = guard.Size
	for sign = -1, 1, 2 do
		local fist = blowPoint(at, guard.Way, Tune.FISTS_AHEAD, sign * Tune.FISTS_SIDE, guard.Size)
		lichFx.Burst("HandBurst", Tune.FIST, fist, UP, lichFx.Sized(size * 0.75))
		lichFx.Crater(fist, Tune.FIST_HOLE * size, nil, DoomTune.RISE + 0.6)
	end
	lichFx.Flash(at, 1.1, lichFx.SOUL, 0.4)
	-- A crack of the storm: a column of soul pixels driven down from the clouds onto the spot.
	lichFx.Burst("Strike", Tune.STRIKE, at + UP * Tune.CLOUD_HEIGHT + guard.Post * 6, -UP)

	local model, mesh = guard.Model, guard.Mesh
	if model then
		-- Under the floor until it is shown (stepGuard).
		model:PivotTo(frameAt(at - UP * Tune.RISE_DEPTH * size, guard.Way))
		model.Parent = lichFx.Folder()
		-- Every clip is asked for as the guard comes into the world: one first loaded as it is played is still being
		-- fetched, and the guard holds its rest pose meanwhile (its end was a body stood still, then gone).
		for name in doomsdayFx.Clips do
			trackOf(guard, name)
		end
		-- With no Rise clip yet, stepGuard brings it up out of the floor by code.
		play(guard, "Rise", false, 0)
	end
	if mesh then guard.Wake = lichFx.Ride("GuardWake", mesh, Vector3.new(8, 8, 6) * size, CFrame.identity) end
	local onRise = doomsdayFx.OnRise
	if onRise then onRise(doom.CasterId, at) end
end

-- The beats of a guard's rise since it began: the floor where its head comes through, then its body, then its roar.
local function stepRise(doom: TDoom, guard: TGuard, sinceRise: number)
	local size = guard.Size
	if not guard.IsShown and sinceRise >= Tune.RISE_SHOWN then
		-- Nor before its Rise has been fetched (the first one of a session): it would stand whole over the floor.
		-- By its roar it is shown whatever became of the clip.
		local rising = guard.Tracks.Rise
		if not rising or rising.Length > 0 or sinceRise >= Tune.RISE_ROAR then guard.IsShown = true end
	end

	if guard.RiseStep == 0 and sinceRise >= Tune.RISE_HEAD then
		guard.RiseStep = 1
		local head = blowPoint(guard.At, guard.Way, Tune.HEAD_AHEAD, 0, guard.Size)
		local hole = blowPoint(guard.At, guard.Way, Tune.BODY_AHEAD + 2, 0, guard.Size)
		lichFx.Burst("GuardRise", Tune.RISE, head, UP, lichFx.Sized(size))
		lichFx.Crater(hole, Tune.HOLE * size, nil, DoomTune.RISE + 0.6)
		lichFx.Bricks(head, Tune.BRICKS)
		lichFx.Flash(head, 1.3, lichFx.SOUL, 0.45)
	end
	if guard.RiseStep == 1 and sinceRise >= Tune.RISE_BODY then
		guard.RiseStep = 2
		local body = blowPoint(guard.At, guard.Way, Tune.BODY_AHEAD, 0, guard.Size)
		lichFx.Burst("HandDust", Tune.BODY, body, UP, lichFx.Sized(size * 2))
		lichFx.Bricks(body, Tune.BRICKS)
	end
	if guard.RiseStep == 2 and sinceRise >= Tune.RISE_ROAR then
		guard.RiseStep = 3
		local chest = guard.At + UP * (Tune.CHEST * size)
		lichFx.Burst("GuardWake", Tune.ROAR, chest, UP, lichFx.Sized(size * 2))
		local onRoar = doomsdayFx.OnRoar
		if onRoar then onRoar(doom.CasterId, chest) end
	end
end

-- The claws of a swing through the floor, `share` of the way across the blow: a burst, and a chunk stood up behind.
local function rake(guard: TGuard, blow: LichCore.TBlow, share: number)
	local halfWide = blow.HalfWide or 0
	-- A swing left rakes from the guard's left to its right, a swing right the other way.
	local sign = if blow.Shove < 0 then 1 else -1
	local left = sign * halfWide * (1 - 2 * share)
	local at = blowPoint(guard.BlowAt or guard.At, guard.BlowWay, blow.Ahead - 1.5 * share, left, guard.Size)
	local side = Vector3.new(guard.BlowWay.Z, 0, -guard.BlowWay.X)
	local along = side * -sign
	lichFx.Burst("Rake", Tune.RAKE, at + UP * 0.6, (along + UP * 0.35).Unit, lichFx.Sized(guard.Size))
	lichFx.PushSlab(at - along * 1.5, along, 0.45, 0, 1.1)
	lichFx.Print(at, Tune.FURROW * guard.Size)
	if share == 0 then lichFx.Flash(at, 0.8, lichFx.SOUL) end
end

-- A guard's blow lands.
local function land(doom: TDoom, guard: TGuard, blow: LichCore.TBlow)
	local size = guard.Size
	local at, way = guard.BlowAt or guard.At, guard.BlowWay
	local middle = blowPoint(at, way, blow.Ahead, 0, guard.Size)
	local onBlow = doomsdayFx.OnBlow
	local radius = blow.Radius
	if radius then
		for sign = -1, 1, 2 do
			local fist = blowPoint(at, way, blow.Ahead, sign * (blow.Side or 0), guard.Size)
			lichFx.Blow(fist, radius * size, radius * size * Tune.FIST_CRATER, Tune.FIST_BRICKS)
		end
		if onBlow then onBlow(doom.CasterId, middle, guard.BlowId, ((blow.Side or 0) + radius) * size) end
		return
	end

	local sign = if blow.Shove < 0 then 1 else -1
	local side = Vector3.new(way.Z, 0, -way.X)
	lichFx.Bricks(middle, Tune.RAKE_BRICKS, side * -sign, 50)
	if onBlow then onBlow(doom.CasterId, middle, guard.BlowId, (blow.HalfWide or 0) * size) end
end

-- A guard starts to die: its clip (the one that falls on its own side), and the soul torn out of its chest.
local function die(doom: TDoom, guard: TGuard)
	guard.DiedAt = doom.Age
	play(guard, if LichCore.GuardFallsLeft(guard.Index) then END.Left else END.Right, false, Tune.END_BLEND)
	if not IS_DEATH then return end

	local chest = chestOf(guard)
	lichFx.Burst("GuardWake", Tune.TORN, chest, UP, lichFx.Sized(guard.Size * 2))
	lichFx.Flash(chest, 1.2, lichFx.SOUL, 0.35)
	local onDeath = doomsdayFx.OnDeath
	if onDeath then onDeath(doom.CasterId, chest) end
end

-- Guard `index` of `casterId`'s Doomsday, over, starts to die floating at `at` facing the flat unit `way` (where the
-- server lays its bones from): it eases onto them as it falls.
function doomsdayFx.Died(casterId: number, index: number, at: Vector3, way: Vector3)
	local doom = dooms[casterId]
	local guard = if doom then doom.Guards[index] else nil
	if not doom or not guard or guard.DiedAt then return end
	guard.WantAt = at
	guard.WantWay = way
	guard.Drift = Vector3.zero
	guard.ToldAge = doom.Age
	guard.Blow = nil
	guard.BlowAt = nil
	if guard.HasRisen then
		die(doom, guard)
	else
		guard.DiedAt = doom.Age
	end
end

-- A hand's claws go into the floor `ahead` of a dying guard and `left` of it: the floor is broken under them, and
-- stays broken `hold` seconds.
local function clawIn(doom: TDoom, guard: TGuard, ahead: number, left: number, hold: number)
	local at = blowPoint(guard.At, guard.Way, ahead, left, guard.Size)
	lichFx.Burst("HandBurst", Tune.CLAW, at, UP, lichFx.Sized(guard.Size * 0.6))
	lichFx.Crater(at, Tune.CLAW_HOLE * guard.Size, nil, hold)
	local onCatch = doomsdayFx.OnCatch
	if onCatch then onCatch(doom.CasterId, at) end
end

-- The beats of a guard's death since it began: its claws taking its weight, its coming apart, its ribs meeting the
-- floor, its bones a pile.
local function stepDeath(doom: TDoom, guard: TGuard, since: number)
	local size = guard.Size
	-- The other way across for the clip that falls on its right.
	local mirror = if LichCore.GuardFallsLeft(guard.Index) then 1 else -1
	if IS_DEATH and guard.DeathStep == 0 and since >= Tune.DEATH_CATCH then
		guard.DeathStep = 1
		clawIn(doom, guard, Tune.CLAWS_AHEAD, mirror * Tune.CLAWS_LEFT, END.Length - since)
	end
	if IS_DEATH and guard.DeathStep == 1 and since >= Tune.DEATH_CATCH2 then
		guard.DeathStep = 2
		clawIn(doom, guard, Tune.CLAWS2_AHEAD, mirror * Tune.CLAWS2_LEFT, END.Length - since)
	end
	if IS_DEATH and guard.DeathStep == 2 and since >= Tune.DEATH_BREAK then
		guard.DeathStep = 3
		local ribs = blowPoint(guard.At, guard.Way, Tune.RIBS_AHEAD, mirror * Tune.RIBS_LEFT, guard.Size)
		lichFx.Bones(ribs + UP * (Tune.BREAK_HEIGHT * size), Tune.BREAK_BONES, nil, nil, 0.7)
	end
	if IS_DEATH and guard.DeathStep == 3 and since >= Tune.DEATH_THUD then
		guard.DeathStep = 4
		local ribs = blowPoint(guard.At, guard.Way, Tune.RIBS_AHEAD, mirror * Tune.RIBS_LEFT, guard.Size)
		lichFx.Burst("HandDust", Tune.BODY, ribs, UP, lichFx.Sized(size * 2))
		local onThud = doomsdayFx.OnThud
		if onThud then onThud(doom.CasterId, ribs) end
	end
	if since >= END.Down then
		-- Its bones are down: the guard is a pile of bones from here (Abilities.BonePilesLaid lays it).
		guard.DeathStep = 5
		local heap = lichFx.Floor(LichCore.GuardPile(guard.Index, guard.At, guard.Way) + UP * 2)
		lichFx.Burst("GuardFall", Tune.FALL, heap, UP, lichFx.Sized(size))
		lichFx.Bones(heap + UP * 2, Tune.BONES, nil, nil, 0.8)
		local onDown = doomsdayFx.OnDown
		if onDown then onDown(doom.CasterId, heap) end
	end
end

local function stepGuard(doom: TDoom, guard: TGuard, dt: number)
	local age = doom.Age
	if age < guard.RisesAt then return end
	if not guard.HasRisen then rise(doom, guard) end
	local sinceRise = age - guard.RisesAt
	local size = guard.Size
	if guard.RiseStep < 3 then stepRise(doom, guard, sinceRise) end

	local endedAt = doom.EndedAt
	local diedAt = guard.DiedAt
	if diedAt and guard.DeathStep < 5 then stepDeath(doom, guard, age - diedAt) end

	-- Once up it idles between blows (until it dies); a blow's clip, or a knock's, hands back to the idle at its end.
	local blow = guard.Blow
	if not diedAt and sinceRise >= DoomTune.RISE and not blow and age >= guard.HitUntil then
		local playing = guard.Playing
		if not playing or not playing.Looped then play(guard, "Idle", true, Tune.BLEND) end
	end

	if blow then
		guard.BlowAge += dt
		local since = guard.BlowAge - blow.Impact
		if since >= 0 and not guard.HasHit then
			guard.HasHit = true
			land(doom, guard, blow)
		end
		if since >= 0 and blow.HalfWide then
			local due = math.min(math.floor(since / Tune.RAKE_SECONDS * Tune.RAKE_POINTS) + 1, Tune.RAKE_POINTS)
			while guard.Raked < due do
				rake(guard, blow, guard.Raked / (Tune.RAKE_POINTS - 1))
				guard.Raked += 1
			end
		end
		if guard.BlowAge >= blow.Length - Tune.BLEND then
			guard.Blow = nil
			guard.BlowAt = nil
		end
	end

	-- After the server's word, or the blow's spot while one is in hand, on a spring: never a jump. Dying, onto where
	-- the server lays its bones from.
	if not isDropped(doom) then
		local carried = guard.Drift * math.min(age - guard.ToldAge, Tune.DRIFT_AHEAD)
		local want = guard.BlowAt or guard.WantAt + carried
		local wantWay = if guard.BlowAt then guard.BlowWay else guard.WantWay
		guard.At = guard.At:Lerp(want, 1 - math.exp(-Tune.FOLLOW * dt))
		local turned = guard.Way:Lerp(wantWay, 1 - math.exp(-Tune.TURN * dt))
		if turned.Magnitude > 1e-3 then guard.Way = turned.Unit end
	end

	local model = guard.Model
	if model then
		local sunk = 0
		if not doomsdayFx.Clips.Rise and sinceRise < DoomTune.RISE then
			local up = math.clamp(sinceRise / DoomTune.RISE, 0, 1)
			sunk = Tune.RISE_DEPTH * size * (1 - up) ^ 3
		end
		if endedAt and not doom.IsCollapse then
			sunk = Tune.RISE_DEPTH * size * math.clamp((age - endedAt) / Tune.DROP_SECONDS, 0, 1) ^ 2
		end
		if not guard.IsShown then sunk = Tune.RISE_DEPTH * size end
		-- Dead, its bones are a pile from its end's Down on (bonePileFx's): the fallen ones sink under it, all the way
		-- before the clip runs out (a one-shot that ends lets its pose go, and the heap stands up).
		if diedAt then
			local sinks = END.Length - Tune.HEAP_HELD - END.Down
			local gone = math.clamp((age - diedAt - END.Down) / sinks, 0, 1)
			local under = if gone >= 1 then Tune.RISE_DEPTH else Tune.HEAP_SINK * gone ^ 1.5
			sunk = math.max(sunk, under * size)
		end
		model:PivotTo(frameAt(guard.At - UP * sunk, guard.Way))
	end

	local wake = guard.Wake
	local weld = if wake then wake.Weld else nil
	if wake and weld and not diedAt and not isDropped(doom) then
		weld.C0 = CFrame.new(0, Tune.CHEST * size, 0)
		lichFx.Feed(wake, "Motes", Tune.WAKE_MOTES, dt)
		lichFx.Feed(wake, "Wisps", Tune.WAKE_WISPS, dt)
	end
end

-- How much of the storm's light an eye at `eye` is under: the most any Doomsday but a gradeless one lays on it,
-- by how near and how far along it is.
local function gradeShare(eye: Vector3): number
	local most = 0
	for _, doom in dooms do
		if doom.IsGradeless then continue end
		local age = doom.Age
		local inShare = math.clamp(age / Tune.GRADE_IN, 0, 1)
		local outShare = 1 - math.clamp((age - DoomTune.RAY_AT - Tune.GRADE_HOLD) / Tune.GRADE_OUT, 0, 1)
		local distance = (eye - doom.Feet).Magnitude
		local near = 1 - math.clamp((distance - Tune.GRADE_NEAR) / (Tune.GRADE_FAR - Tune.GRADE_NEAR), 0, 1)
		most = math.max(most, inShare * outShare * near)
	end
	return most
end

-- The storm's light on this client's Lighting: an effect of its own, written only while its share changes.
local function stepGrade(eye: Vector3)
	local share = gradeShare(eye)
	local found = grade
	if share <= 0 then
		if found and found.Enabled then found.Enabled = false end
		return
	end

	local effect = found or Instance.new("ColorCorrectionEffect")
	if not found then
		effect.Name = "LichStorm"
		effect.Parent = Lighting
		grade = effect
	end
	effect.Enabled = true
	effect.Brightness = Tune.GRADE_BRIGHTNESS * share
	effect.Contrast = Tune.GRADE_CONTRAST * share
	effect.TintColor = Color3.new(1, 1, 1):Lerp(Tune.GRADE_TINT, share)
end

-- Whether `doom`, over `since` seconds ago, is gone: its guards sunk away, or the last one's death played out (by
-- the latest any of them can die, should a death never be heard of).
local function isOver(doom: TDoom, since: number): boolean
	if not doom.IsCollapse then return since >= Tune.DROP_SECONDS end
	if since >= LichCore.GuardDiesBy(#doom.Guards) + END.Length + Tune.DEATH_LATE then return true end
	for _, guard in doom.Guards do
		local diedAt = guard.DiedAt
		if not diedAt or doom.Age < diedAt + END.Length then return false end
	end
	return true
end

-- `dt`: the match's seconds since the last frame. `feetOf`: where a Lich stands now, nil when this client does not
-- draw them (their guards keep the posts they had).
function doomsdayFx.Step(dt: number, timeScale: number, feetOf: (casterId: number) -> Vector3?)
	local eye = lichFx.Eye()
	if timeScale ~= lastScale then
		lastScale = timeScale
		for _, doom in dooms do
			for _, guard in doom.Guards do
				local playing = guard.Playing
				if playing then playing:AdjustSpeed(timeScale) end
			end
		end
	end

	for casterId, doom in dooms do
		doom.Age += dt
		local age = doom.Age
		local feet = feetOf(casterId)
		if feet and not doom.EndedAt then doom.Feet = lichFx.Floor(feet) end

		local storm = doom.Storm
		if storm and not doom.EndedAt then
			storm.Box.CFrame = CFrame.new(doom.Feet + UP * Tune.CLOUD_HEIGHT)
			local isGathering = age < DoomTune.RAY_AT
			lichFx.Feed(storm, "Clouds", if isGathering then Tune.CLOUDS else Tune.CLOUDS_AFTER, dt, true)
			if isGathering then
				lichFx.Feed(storm, "Glow", Tune.FLASHES, dt, true)
				lichFx.Feed(storm, "Fall", Tune.RAIN, dt, true)
			end
		end

		for _, guard in doom.Guards do
			stepGuard(doom, guard, dt)
		end

		local endedAt = doom.EndedAt
		if not endedAt or not isOver(doom, age - endedAt) then continue end
		dooms[casterId] = nil
		release(doom)
	end

	-- The sky's tint is this client's Lighting: none for a show drawn in a viewport.
	if lichFx.IsInWorkspace() then stepGrade(eye) end
	lichFx.Step(timeScale)
end

return doomsdayFx
