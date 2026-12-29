-- The Spatula in every hand, in the match and the lobby's range (PlanWeapons.md, the tier 1 Mythic): held up in the
-- right hand and swung, forehand and backhand in turn, every FLIP_EVERY-th swing the flip (Client/Utils/spatulaMotion),
-- its polish lit and sparking, its slots filling with light as the flip charges (the model's Charge cells), and every
-- swing drawn (Client/Utils/spatulaFx): the ribbon behind the blade, the smack and the air out to its reach as the
-- blade crosses the front, the flip's giant ghost. The swings come from WeaponController (SpellCasters.Smack), own and
-- others'; what they hit is the server's (WeaponService's Spells/Smack, RangeService, on SpatulaCore's numbers), and
-- the bodies it kills are thrown on its flights (launches, read by EnemiesController and RangeController). In first
-- person ViewmodelController draws it, posed from here (Posers.Melee), its copy following the held tool's cells. The
-- arm and the grip are written after the Animator, on each client, for every spatula it sees. Its sounds
-- (Sounds.Guns.Spatula, Assets/sounds/Review/Spatula) are all played here, so spatulaFx stays filmable offline: the swing
-- or the flip at the press, the smack as the blade meets a body, the flip coming due, a body batted, a batted body
-- knocking into one standing, a flip's body landing.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local WeaponController = require(script.Parent.WeaponController)
local bodyFit = require(script.Parent.Parent.Utils.bodyFit)
local jointWrites = require(script.Parent.Parent.Utils.jointWrites)
local gunGrips = require(script.Parent.Parent.Utils.gunGrips)
local launches = require(script.Parent.Parent.Utils.launches)
local spatulaFx = require(script.Parent.Parent.Utils.spatulaFx)
local spatulaMotion = require(script.Parent.Parent.Utils.spatulaMotion)
local wholeTool = require(script.Parent.Parent.Utils.wholeTool)
local wornEquipment = require(script.Parent.Parent.Utils.wornEquipment)
local wornLooks = require(script.Parent.Parent.Utils.wornLooks)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local SpatulaCore = require(ReplicatedStorage.GlobalShared.Core.SpatulaCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local TData = require(ReplicatedStorage.Types.TData)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local LocalPlayer = Players.LocalPlayer
local MotionTune = spatulaMotion.Tune
local SpatulaTune = SpatulaCore.Tune
-- Every body drawn here, the match's and the range's dummies alike: a killed one leaves it as it dies.
local DrawnBodiesQuery = EnemyWorld:query(Components.CFrame):with(Tags.Enemy):cached()

local SpatulaController = {}

local SOUND_GROUP = "Guns.Spatula"

-- A frame's seconds on the place's clock: the lobby's as they are, the match's scaled by its time scale
-- (WeaponRunController sets it).
SpatulaController.GetDeltaTime = function(dt: number): number
	return dt
end

local Tune = table.freeze({
	-- The polish's light is written when it moves this much.
	GLOW_STEP = 0.04,
	-- Where on the blade its ribbon starts (studs from the palm; it ends at the tip).
	BLADE_ROOT = 0.9,
	-- Where a spark pops round the blade, as the reference model's do (spatulaFx's box riding it): from AROUND_ROOT
	-- studs from the palm to AROUND_PAST past the tip, as far as AROUND_ACROSS either side of its middle line and
	-- AROUND_OUT off its face.
	AROUND_ROOT = 0.8,
	AROUND_PAST = 0.4,
	AROUND_ACROSS = 0.95,
	AROUND_OUT = 0.45,
	-- The charge meter: a row of cells lit for each third of the way to the flip, faded in through its third; with
	-- the flip due they pulse between FULL_LIT and lit at FULL_PULSE_RATE beats a second. Written when a row moves
	-- this much.
	FULL_LIT = 0.35,
	FULL_PULSE_RATE = 3,
	CELL_STEP = 0.02,
	-- The view's answer to its own swing landing: a small shake, the flip's bigger, a flip's body coming down near
	-- (a shake fading to nothing LAND_SHAKE_REACH studs off).
	SMACK_SHAKE = 0.5,
	FLIP_SHAKE = 1.6,
	SHAKE_ROUGHNESS = 0.08,
	SHAKE_SECONDS = 0.22,
	LAND_SHAKE = 1.2,
	LAND_SHAKE_REACH = 40,
	-- The sounds: voices a take in each pool, and the flip coming due heard this long after the strike of the swing
	-- before it (its cells fill as that swing lands).
	SOUND_VOICES = 3,
	READY_AFTER = 0.2,
	-- A body's own width in the smack's sector test, as SpatulaCore's server side takes a body.
	BODY_RADIUS = 1,
	-- A batted body knocks into a whole row of the crowd as it flies: one knock is heard at its first, then none
	-- anywhere for this long, so a crowd going down is a run of clatters, not a wall of them.
	BOWL_GAP = 0.12,
	-- First person's left hand, hanging out of the view (view space).
	FIRST_PERSON_LEFT = Vector3.new(-1.6, -3.6, -0.8),
	-- The flip's ghost in first person is this share of its size (it is in the face).
	CLOSE_GHOST = 0.6,
})

local HAND_END = CFrame.new(0, -1, 0)
-- The spark box (Tune.AROUND_*), in the Handle's axes, and how far its middle is from the palm toward the tip.
local SPARK_BOX =
	Vector3.new(Tune.AROUND_OUT * 2, Tune.AROUND_ACROSS * 2, MotionTune.TIP + Tune.AROUND_PAST - Tune.AROUND_ROOT)
local SPARK_ALONG = (Tune.AROUND_ROOT + MotionTune.TIP + Tune.AROUND_PAST) / 2
-- The holder's feet under the head a swing leaves from (WeaponService's origin, Smack's FEET_UNDER_EYE), and under
-- the root.
local FEET_UNDER_EYE = 3 + GunsCore.Tune.EYE_HEIGHT
local FEET_UNDER_ROOT = 3
-- The meter's rows (the model's Charge1 to Charge3), first lit first.
local CELL_ROWS = 3

-- A swing to draw when its blade crosses the front: when, whether it is the flip, and its flat way.
-- `HasBody`: a body stood in its sector at the press, so the blade smacks one as it crosses.
type TImpact = { At: number, IsFlip: boolean, Way: Vector3, HasBody: boolean }

type THeld = {
	Character: Model,
	Tool: Tool,
	-- The spatula as its holder has it (their passives on it): its reaches and its flip's count.
	Gun: TData.TGun,
	State: spatulaMotion.TState,
	Torso: BasePart?,
	Root: BasePart?,
	Humanoid: Humanoid?,
	RightShoulder: Motor6D?,
	Grip: Weld?,
	-- The spatula's mesh (the flip's ghost is a copy of it) and its surfaces, whose polish this lights.
	Body: BasePart?,
	Surfaces: { SurfaceAppearance },
	Glow: number,
	-- The charge meter's cells by row, and how lit each row was last written.
	Cells: { { BasePart } },
	CellsLit: { number },
	-- Where the palm closes, in its Handle's space at the tool's unit size, and how many times an avatar's own size
	-- the holder's body is this frame (bodyFit: the motion is keyed for an avatar, and grown as it is written).
	Palm: Vector3,
	Scale: number,
	-- The last swing's count, the next spark, the swing waiting to be drawn, and the flip's strike (os.clock).
	Count: number,
	NextSparkAt: number,
	Impact: TImpact?,
	FlipStruckAt: number,
	IsFlipping: boolean,
	-- When the flip coming due is heard (os.clock; math.huge for not).
	ReadyAt: number,
}

local helds: { [Model]: THeld } = {}
-- Scratch: each third-person holder's torso frame this frame, for the arm written after the Animator.
local torsoFrames: { [Model]: CFrame } = {}
-- Sound pools by bag. The holder's own swings have pools of their own: SoundsCore merges a cue's repeats, and an
-- ally's swing must never swallow one of theirs.
local soundPools: { [string]: { SoundsCore.TSoundPool } } = {}
local ownSoundPools: { [string]: { SoundsCore.TSoundPool } } = {}
-- Bodies batted low that may still knock into one standing (their launch, and the corpse whose `center` is where it
-- is), and when a knock was last heard.
local knockers: { { Launch: launches.TLaunch, Body: any } } = {}
local lastKnockAt = -math.huge

-- ================================================================ Building

local function surfacesOf(tool: Tool): { SurfaceAppearance }
	local surfaces = {}
	for _, descendant in wornLooks.ToolDescendants(tool) do
		if descendant:IsA("SurfaceAppearance") then surfaces[#surfaces + 1] = descendant end
	end
	return surfaces
end

local function bodyOf(tool: Tool): BasePart?
	for _, descendant in wornLooks.ToolDescendants(tool) do
		if descendant:IsA("MeshPart") then return descendant end
	end
	return nil
end

-- The model's Charge<row> cells (BlockyPack's `cells`), by row.
local function cellsOf(tool: Tool): { { BasePart } }
	local rows = table.create(CELL_ROWS)
	for row = 1, CELL_ROWS do
		rows[row] = {}
	end
	for _, descendant in wornLooks.ToolDescendants(tool) do
		local row = tonumber(string.match(descendant.Name, "^Charge(%d)$"))
		if row and rows[row] and descendant:IsA("BasePart") then table.insert(rows[row], descendant) end
	end
	return rows
end

local function newHeld(character: Model, tool: Tool, gun: TData.TGun): THeld?
	local handle = wholeTool(tool)
	if not handle then return nil end
	local torso = character:FindFirstChild("Torso") :: BasePart?
	return {
		Character = character,
		Tool = tool,
		Gun = gun,
		State = spatulaMotion.New(),
		Torso = torso,
		Root = character:FindFirstChild("HumanoidRootPart") :: BasePart?,
		Humanoid = character:FindFirstChildOfClass("Humanoid"),
		RightShoulder = if torso then torso:FindFirstChild("Right Shoulder") :: Motor6D? else nil,
		Grip = nil,
		Body = bodyOf(tool),
		Surfaces = surfacesOf(tool),
		Glow = -1,
		Cells = cellsOf(tool),
		CellsLit = table.create(CELL_ROWS, -1),
		Palm = gunGrips(gun, handle, tool).Right / bodyFit.Unit(tool),
		Scale = 1,
		Count = 0,
		NextSparkAt = 0,
		Impact = nil,
		FlipStruckAt = -math.huge,
		IsFlipping = false,
		ReadyAt = math.huge,
	}
end

local function drop(character: Model)
	if not helds[character] then return end
	helds[character] = nil
	torsoFrames[character] = nil
	spatulaFx.Drop(character)
end

-- ================================================================ Posing

-- The torso's frame the motion is written in: the torso's place, the body's facing (it faces the aim while armed).
local function torsoFrameOf(held: THeld): CFrame?
	local torso, root = held.Torso, held.Root
	if not torso or not root then return nil end
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-3 then flat = -Vector3.zAxis end
	return CFrame.lookAt(torso.Position, torso.Position + flat)
end

local function isOwnView(held: THeld): boolean
	return held.Character == LocalPlayer.Character and ViewmodelController.IsActive
end

-- The Handle's frame where the spatula is drawn this frame and its part: first person's copy, else the held tool's own.
local function drawnHandle(held: THeld): (CFrame?, BasePart?)
	if isOwnView(held) then return ViewmodelController.GetHandle(), ViewmodelController.GetHandlePart() end
	local handle = held.Tool:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then return nil, nil end
	return handle.CFrame, handle
end

-- How many times its unit size the spatula is drawn this frame: the body's size, or 1 for first person's copy.
local function drawnScale(held: THeld): number
	return if isOwnView(held) then 1 else held.Scale
end

-- A point of the drawn spatula's middle line, `along` studs (at its unit size) from the palm toward the tip.
local function bladePoint(held: THeld, handle: CFrame, along: number): Vector3
	return handle * ((held.Palm - Vector3.zAxis * along) * drawnScale(held))
end

local function setGlow(held: THeld)
	local glow = spatulaMotion.Glow(held.State)
	if math.abs(glow - held.Glow) < Tune.GLOW_STEP then return end
	held.Glow = glow
	for _, surface in held.Surfaces do
		surface.EmissiveStrength = glow
	end
end

-- The meter: each row lit for its third of the charge, all pulsing while the flip is due. First person's copy takes
-- the held cells' Transparency (ViewmodelController's mirrors).
local function setCells(held: THeld, share: number, isFull: boolean)
	local beat = 0.5 + 0.5 * math.cos(held.State.Clock * Tune.FULL_PULSE_RATE * math.pi * 2)
	local pulse = if isFull then Tune.FULL_LIT + (1 - Tune.FULL_LIT) * beat else 1
	for row, cells in held.Cells do
		local lit = math.clamp(share * CELL_ROWS - (row - 1), 0, 1) * pulse
		if math.abs(lit - held.CellsLit[row]) < Tune.CELL_STEP then continue end
		held.CellsLit[row] = lit
		for _, cell in cells do
			cell.Transparency = 1 - lit
		end
	end
end

-- The flip's charge off the last swing's count: the share of the way to it, and whether the next swing is it.
local function charge(held: THeld): (number, boolean)
	local every = SpatulaCore.FlipEvery(held.Gun)
	return (held.Count % every) / (every - 1), SpatulaCore.IsFlip(held.Count + 1, held.Gun)
end

-- ================================================================ Sounds

local function playPooled(node: string, at: Vector3, isOwn: boolean)
	local cache = if isOwn then ownSoundPools else soundPools
	local pools = cache[node] or {}
	-- Asked again while empty: the bag may not be in the tree yet.
	if #pools == 0 then
		pools = SoundsCore.CreateVariantPools(SOUND_GROUP, node, Tune.SOUND_VOICES)
		cache[node] = pools
	end
	SoundsCore.PlayPooledRandom(pools, at)
end

-- Whether a drawn body stands in swing `count`'s sector of `gun` from the holder's `feet` along `way`: the smack is
-- heard as the blade meets one. What it hits is still the server's; this only puts the sound on the blade instead of a
-- round trip after it.
local function hasBodyInSector(feet: Vector3, way: Vector3, count: number, gun: TData.TGun): boolean
	local reach, cosHalf = SpatulaCore.Sector(count, gun)
	for _, cframe in DrawnBodiesQuery do
		local position = (cframe :: CFrame).Position
		local dx, dz = position.X - feet.X, position.Z - feet.Z
		if SpatulaCore.InSector(dx, dz, Tune.BODY_RADIUS, way.X, way.Z, reach, cosHalf) then return true end
	end
	return false
end

-- A standing body a batted one of a swing of `swing` at `at` (its middle) knocks into: where it stands, or nil.
local function knockedAt(at: Vector3, swing: TData.TGun?): Vector3?
	local bowlRadius = SpatulaCore.Bowl(swing)
	local reachSq = bowlRadius * bowlRadius
	for _, cframe in DrawnBodiesQuery do
		local position = (cframe :: CFrame).Position
		local dx, dz = position.X - at.X, position.Z - at.Z
		if dx * dx + dz * dz > reachSq then continue end
		if math.abs(at.Y - position.Y - SpatulaTune.BAT_HEIGHT) > SpatulaTune.BOWL_HEIGHT then continue end
		return position
	end
	return nil
end

-- Each batted body's first knock is heard (one at most each BOWL_GAP); a body is let go once it knocks or lands.
local function stepKnockers(now: number)
	for index = #knockers, 1, -1 do
		local knocker = knockers[index]
		local flight = knocker.Launch.Flight
		local t = now - knocker.Launch.LeftAt
		local isFlying = t < flight.Seconds and SpatulaCore.Height(flight, t) <= SpatulaTune.BOWL_HEIGHT
		local knocked = if isFlying then knockedAt(knocker.Body.center, knocker.Launch.Swing) else nil
		if knocked or t >= flight.Seconds then
			knockers[index] = knockers[#knockers]
			knockers[#knockers] = nil
		end
		if knocked and now - lastKnockAt >= Tune.BOWL_GAP then
			lastKnockAt = now
			playPooled("Bowl", knocked + Vector3.yAxis * SpatulaTune.BAT_HEIGHT, false)
		end
	end
end

local function shakeOwn(held: THeld, magnitude: number)
	if held.Character ~= LocalPlayer.Character then return end
	CameraController.Shake(magnitude, Tune.SHAKE_ROUGHNESS, Tune.SHAKE_SECONDS)
end

-- The swing's blade crossing the front: its smack and its air, the polish flaring, the holder's view jolted.
local function strike(held: THeld, impact: TImpact, handle: CFrame)
	local root = held.Root
	if not root then return end
	-- First person flashes at the tip, further from the eye than the blade's middle.
	local isClose = isOwnView(held)
	local at = bladePoint(held, handle, if isClose then MotionTune.TIP else MotionTune.BLADE_MIDDLE)
	local feet = root.Position - Vector3.yAxis * (FEET_UNDER_ROOT * held.Scale)
	spatulaFx.Smack(at, feet, impact.Way, impact.IsFlip, isClose, held.Gun)
	spatulaMotion.Struck(held.State)
	shakeOwn(held, if impact.IsFlip then Tune.FLIP_SHAKE else Tune.SMACK_SHAKE)
	if impact.IsFlip then
		held.FlipStruckAt = os.clock()
		return
	end

	-- The flip's own take carries its strike; a plain swing smacks only what it meets.
	if impact.HasBody then playPooled("Smack", at, held.Character == LocalPlayer.Character) end
	if SpatulaCore.IsFlip(held.Count + 1, held.Gun) then held.ReadyAt = os.clock() + Tune.READY_AFTER end
end

-- The spark box on the blade, and a spark off it now and then, more as the flip charges.
local function spark(held: THeld, handle: CFrame, host: BasePart, now: number)
	local key = held.Character
	local scale = drawnScale(held)
	local frame = handle * CFrame.new((held.Palm - Vector3.zAxis * SPARK_ALONG) * scale)
	spatulaFx.Polish(key, host, frame, SPARK_BOX * scale, isOwnView(held))
	if now < held.NextSparkAt then return end
	held.NextSparkAt = now + spatulaFx.SparkGap(held.State.Charge)
	spatulaFx.Spark(key)
end

local function stepHeld(held: THeld, dt: number, now: number)
	if now >= held.ReadyAt then
		held.ReadyAt = math.huge
		local root = held.Root
		if root then SoundsCore.PlayNamedOnPart(SOUND_GROUP, "Ready", root) end
	end

	held.Scale = bodyFit.Of(held.Root)
	local state = held.State
	local share, isFull = charge(held)
	spatulaMotion.SetCharge(state, share, isFull)
	spatulaMotion.Step(state, dt)
	setGlow(held)
	setCells(held, share, isFull)

	local torsoFrame = torsoFrameOf(held)
	torsoFrames[held.Character] = if torsoFrame and not isOwnView(held) then torsoFrame else nil
	local handle, host = drawnHandle(held)
	if not handle or not host then return end

	spatulaFx.Blade(
		held.Character,
		host,
		bladePoint(held, handle, Tune.BLADE_ROOT),
		bladePoint(held, handle, MotionTune.TIP),
		spatulaMotion.IsCutting(state)
	)
	spark(held, handle, host, now)
	local impact = held.Impact
	if impact and now >= impact.At then
		held.Impact = nil
		strike(held, impact, handle)
	end
	-- The flip swings its giant ghost from the draw until its fade is done.
	if held.IsFlipping then
		local scale = if isOwnView(held) then Tune.CLOSE_GHOST else 1
		spatulaFx.Ghost(held.Character, held.Body, host, handle, held.FlipStruckAt, scale)
		if now - held.FlipStruckAt > spatulaFx.GHOST_SECONDS then held.IsFlipping = false end
	end
end

-- Every character holding a spatula gets one; one whose tool is gone, or whose holder is down, is dropped.
local function track()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if not character then continue end
		local tool = character:FindFirstChildOfClass("Tool")
		local gun = if tool then GunsCore.FromToolName(tool.Name) else nil
		local held = helds[character]
		if held and held.Tool ~= tool then
			drop(character)
			held = nil
		end
		if not held and tool and gun and gun.Hold == "Melee" then
			local made = newHeld(character, tool, wornEquipment.Shape(gun, player))
			if made then helds[character] = made end
		end
	end

	for character, held in helds do
		local humanoid = held.Humanoid
		if not character.Parent or not held.Tool.Parent or (humanoid and humanoid.Health <= 0) then drop(character) end
	end
end

local function render(frameDt: number)
	track()
	local dt = SpatulaController.GetDeltaTime(frameDt)
	local now = os.clock()
	for _, held in helds do
		stepHeld(held, dt, now)
	end
	if #knockers > 0 then stepKnockers(now) end
	spatulaFx.Step()
end

-- After the Animator: the right arm on the palm and the spatula in its hand, through the tool's grip weld, turned as
-- the motion has it.
local function animate()
	for character, torsoFrame in torsoFrames do
		local held = helds[character]
		local torso, shoulder = if held then held.Torso else nil, if held then held.RightShoulder else nil
		if not held or not torso or not shoulder then continue end
		local scale = held.Scale
		local handEnd = bodyFit.Sized(HAND_END, scale)
		local heldFrame = torsoFrame * bodyFit.Sized(spatulaMotion.Held(held.State), scale)
		local arm = bodyFit.ReachArm(torso, shoulder, heldFrame.Position, handEnd)

		local grip = held.Grip
		if not grip or not grip.Parent then
			local rightArm = character:FindFirstChild("Right Arm")
			local found = if rightArm then rightArm:FindFirstChild("RightGrip") else nil
			grip = if found and found:IsA("Weld") then found else nil
			held.Grip = grip
		end
		if not grip then continue end
		-- The palm is where the arm's hand is, so the spatula never floats off it.
		local handle = CFrame.new((arm * handEnd).Position) * heldFrame.Rotation * CFrame.new(-held.Palm * scale)
		jointWrites.Grip(grip, arm, handle)
	end
end

-- ViewmodelController's Poser for "Melee": the held spatula's Handle and both hands as first person draws them, in
-- the view's space.
local function pose(tool: Tool): (CFrame?, Vector3?, Vector3?)
	local character = tool.Parent
	local held = if character and character:IsA("Model") then helds[character] else nil
	if not held or held.Tool ~= tool then return nil, nil, nil end
	local palm = spatulaMotion.HeldFirstPerson(held.State)
	return palm * CFrame.new(-held.Palm), palm.Position, Tune.FIRST_PERSON_LEFT
end

local function cast(gun: TData.TGun, shooter: Model, target: Vector3, count: number, isOwn: boolean)
	local held = helds[shooter]
	if not held then
		local tool = shooter:FindFirstChildOfClass("Tool")
		local made = if tool then newHeld(shooter, tool, gun) else nil
		if not made then return end
		held = made
		helds[shooter] = made
	end
	local root = held.Root
	if not root then return end

	held.Gun = gun
	held.Count = count
	local isFlip = SpatulaCore.IsFlip(count, gun)
	local rate = if isOwn then 1 + WeaponController.GetFireRateBonus() else 1
	local kind = spatulaMotion.Swing(held.State, isFlip, gun.FireInterval / rate)
	local head = root.Position + Vector3.yAxis * GunsCore.Tune.EYE_HEIGHT
	local way = SpatulaCore.Away(head, target, root.CFrame.LookVector)
	local feet = head - Vector3.yAxis * FEET_UNDER_EYE
	launches.Swing(feet, way, count, gun)
	-- Asked at the press: by the time the blade crosses, the server's kill may have taken the body it meets (with no
	-- latency it arrives first, and a knocked-down range dummy stays out of the query while it lies there).
	held.Impact = {
		At = os.clock() + spatulaMotion.ImpactAfter(held.State, kind),
		IsFlip = isFlip,
		Way = way,
		HasBody = not isFlip and hasBodyInSector(feet, way, count, gun),
	}
	if isFlip then
		held.IsFlipping = true
		held.FlipStruckAt = math.huge
	end
	-- Each take is built to its loudest as the blade crosses at the gun's own pace (0.12 s in, the flip's 0.144); a
	-- Fire Rate card brings the crossing a little sooner.
	playPooled(if isFlip then "Flip" else "Swing", head, isOwn)
end

-- Every flight a body starts: drawn, its bat heard (a plain swing's own kill: a flip's are its strike's), and followed
-- for its first knock while it may still bowl (SpatulaCore's BOWL_GENERATIONS, as the server bowls).
local function flying(launch: launches.TLaunch, corpse: any)
	spatulaFx.Batted(launch, corpse)
	if launch.IsFlip then return end
	if launch.Generation == 1 then playPooled("Bat", launch.Flight.From, false) end
	if launch.Generation <= SpatulaTune.BOWL_GENERATIONS then
		knockers[#knockers + 1] = { Launch = launch, Body = corpse }
	end
end

-- A flip's body come down: heard where it lands (the six of one flip merge into one, SoundsCore), and a shake near it.
local function landed(at: Vector3)
	SoundsCore.PlayWorldNamed(SOUND_GROUP, "Land", at)

	local distance = (Workspace.CurrentCamera.CFrame.Position - at).Magnitude
	local share = 1 - distance / Tune.LAND_SHAKE_REACH
	if share <= 0 then return end
	CameraController.Shake(Tune.LAND_SHAKE * share * share, Tune.SHAKE_ROUGHNESS, Tune.SHAKE_SECONDS)
end

SpatulaController.OnCharacterRemoving = function(character: Model)
	drop(character)
end

SpatulaController.OnStart = function()
	WeaponController.SpellCasters.Smack = cast
	ViewmodelController.Posers.Melee = pose
	launches.OnFlying = flying
	spatulaFx.OnLanded = landed
	-- After the camera's and WeaponController's PreRender: the view and the aim are this frame's.
	RunService.PreRender:Connect(frameLabel("SpatulaController1", render))
	RunService.PreSimulation:Connect(frameLabel("SpatulaController2", animate))
end

return Ignis.Register(SpatulaController)
