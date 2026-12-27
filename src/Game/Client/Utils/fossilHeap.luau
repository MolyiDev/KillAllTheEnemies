-- The T-Rex's fossil heap on the Fossil Dig (BossesCore.FindHeap), as this client draws it: asleep, its crystal a dull
-- grey; waking as the boss's way fills while the T-Rex is the boss to come (its SurfaceAppearance's Color and
-- EmissiveStrength, Assets/models/Bosses/TRex/pixel/fossil_glow.py's, a heartbeat quickening in it, a soft green
-- light), and its bones shivering, more often and harder the nearer he is, only while it is in view and near; gone
-- while he is up (his Rebuild swaps it for his body); back once he is gone, out of sight. Laid as his remains in the
-- tutorial (Lay) it is the wreck the Cannon left of him (Models.TRexStory), a still prop in the heap's place.
-- Its two parts are loose anchored map parts: their CFrame and their appearance's Color and EmissiveStrength are free
-- to write (CLAUDE.md, What a client draws). BossIntroController steps it.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)
local trexFx = require(game:GetService("Players").LocalPlayer.PlayerScripts.GlobalClient.Utils.trexFx)

local fossilHeap = {}

local Tune = table.freeze({
	-- fossil_glow.py's: the crystal's Color asleep and woken, and its EmissiveStrength woken (the boss's).
	ASLEEP = Color3.fromRGB(150, 160, 155),
	AWAKE = Color3.fromRGB(80, 255, 142),
	FULL = 1.5,
	-- How fast what is drawn follows the way (a share a second), so a jump in it is a swell, not a pop; it falls
	-- back faster (a new run, the way to another boss).
	FOLLOW = 0.35,
	FOLLOW_DOWN = 1.4,
	-- The heartbeat: beats a minute from a stir to the way full; a beat is two thumps (the second this far after the
	-- first, this much of it), each this wide (seconds). Between beats the glow holds REST of its level.
	BEAT_FROM = 38,
	BEAT_TO = 112,
	SECOND_AT = 0.19,
	SECOND = 0.6,
	THUMP = 0.055,
	REST = 0.62,
	-- Its light, in its chest: at its brightest with a beat (VFX.md 86: a light that stays peaks at 0.35).
	LIGHT = 0.35,
	LIGHT_REST = 0.55,
	LIGHT_RANGE = 22,
	LIGHT_COLOR = Color3.fromRGB(70, 245, 95),
	-- The chest's middle in the Bone part's frame (his Chest bone on the Rebuild's first frame).
	CHEST = Vector3.new(0.14, 0.83, 0.34),
	-- The shivers: none under STIR of the way; from there one every SHIVER_EVERY seconds (a stir to full), each
	-- SHIVER_SECONDS long, a few jolts in it (JOLTS), its peak turn SHIVER_DEGREES and lift SHIVER_LIFT (studs).
	STIR = 0.2,
	SHIVER_EVERY = table.freeze({ 9, 1.4 }),
	SHIVER_SECONDS = table.freeze({ 0.7, 1.3 }),
	JOLTS = table.freeze({ 3, 6 }),
	SHIVER_DEGREES = table.freeze({ 0.18, 0.75 }),
	SHIVER_LIFT = 0.07,
	-- A jolt rings at this frequency (Hz), damped this much.
	RING_HZ = 8,
	RING_DAMP = 0.32,
	-- A shiver this far up the way shakes dust off it, and past HEARD the heap's tremor is heard (its picked
	-- Rebuild stir), this quiet, at most once every HEARD_EVERY seconds.
	DUSTY = 0.45,
	DUST_STRENGTH = 0.35,
	-- The dust comes off anywhere within this of the heap's middle (studs across and along it).
	DUST_SPREAD = Vector3.new(10, 0, 18),
	HEARD = 0.6,
	HEARD_VOLUME = 0.55,
	HEARD_EVERY = 4,
	-- Drawn only from this near (studs from the camera): the glow, then the shivers.
	GLOW_NEAR = 320,
	SHIVER_NEAR = 150,
	-- After he is gone, back once it is out of view and he has been gone this long, or this long whatever. Game
	-- seconds, as his corpse lies and sinks: a pause holds both, so it is never back while he is still above the floor.
	BACK_AFTER = 15,
	BACK_ANYWAY = 90,
	-- A map with no heap is looked over again this often (seconds), not every frame.
	FIND_EVERY = 2,
})

type TJolt = { At: number, Pitch: number, Roll: number, Lift: number }

local heap: Model? = nil
local lookedAt = -math.huge
local bone: BasePart? = nil
local crystal: BasePart? = nil
local look: SurfaceAppearance? = nil
local light: PointLight? = nil
local boneRest = CFrame.identity
-- Where the map has it (the pit), and whether it is laid elsewhere (Lay: boneRest is there then).
local pitRest = CFrame.identity
local isLaid = false
-- The wreck's heap shown in this one's place while it is laid, inside its Model: whoever finds or hides the heap has
-- both.
local remains: PVInstance? = nil
-- The crystal's part in the bone's frame.
local crystalFromBone = CFrame.identity
local random = Random.new()
-- BulkMoveTo's two lists, kept: the parts (set as the heap is found) and their frames (written each move).
local parts: { BasePart } = {}
local frames: { CFrame } = { CFrame.identity, CFrame.identity }

-- The way as drawn (0 to 1), and what was last written.
local shown = 0
local writtenLevel = -1
local writtenGlow = -1
local writtenLight = -1
local isMoved = false
local isHidden = false
-- The game clock (TimeCore.GameClock) when he was last up.
local goneAt = -math.huge
-- How awake a scene holds it (Wake), in place of the boss's way; nil when no scene does.
local sceneWay: number? = nil
-- Kept gone once gone (Hold).
local isHeld = false
local beatPhase = 0
local jolts: { TJolt } = {}
local nextShiverAt = 0
local heardAt = -math.huge

local function lerp(range: { number }, u: number): number
	return range[1] + (range[2] - range[1]) * u
end

local function setHidden(hidden: boolean)
	if isHidden == hidden or not bone or not crystal then return end
	isHidden = hidden
	local transparency = if hidden then 1 else 0
	bone.Transparency = transparency
	crystal.Transparency = transparency
	if light then light.Enabled = not hidden end
	if hidden then return end
	-- Back asleep, at rest.
	shown = 0
	table.clear(jolts)
end

-- Finds this arena's heap once it is there, and readies its light.
local function find(): boolean
	if heap and heap.Parent then return true end
	heap, bone, crystal, look, light, remains = nil, nil, nil, nil, nil, nil
	local now = os.clock()
	if now - lookedAt < Tune.FIND_EVERY then return false end
	lookedAt = now
	local found = BossesCore.FindHeap()
	if not found then return false end
	local bonePart = found.PrimaryPart :: BasePart
	local crystalPart = found:FindFirstChild("Crystal") :: BasePart?
	local appearance = if crystalPart then crystalPart:FindFirstChildWhichIsA("SurfaceAppearance") else nil
	if not crystalPart or not appearance then return false end
	heap, bone, crystal, look = found, bonePart, crystalPart, appearance
	parts[1], parts[2] = bonePart, crystalPart
	boneRest = bonePart.CFrame
	pitRest, isLaid = boneRest, false
	crystalFromBone = boneRest:ToObjectSpace(crystalPart.CFrame)
	local chest = Instance.new("Attachment")
	chest.Name = "FossilHeapChest"
	chest.Position = Tune.CHEST
	chest.Parent = bonePart
	local glow = Instance.new("PointLight")
	glow.Color = Tune.LIGHT_COLOR
	glow.Range = Tune.LIGHT_RANGE
	glow.Brightness = 0
	glow.Shadows = false
	glow.Parent = chest
	light = glow
	shown, writtenLevel, writtenGlow, writtenLight, isMoved, isHidden = 0, -1, -1, -1, false, false
	table.clear(jolts)
	return true
end

-- This arena has a heap (looked for again every FIND_EVERY seconds while it has none).
function fossilHeap.IsHere(): boolean
	return find()
end

-- Both parts at `frame` for the bone (the crystal rides it).
local function moveTo(frame: CFrame)
	frames[1], frames[2] = frame, frame * crystalFromBone
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Gone at once: his body stands in for it (the Rebuild's first frame is its pose). Laid (his remains), it stays.
function fossilHeap.Hide()
	if not find() or isLaid then return end
	if isMoved then
		isMoved = false
		moveTo(boneRest)
	end
	setHidden(true)
end

-- Gone as he bursts out from under it in a scene (the tutorial's intro): back once out of view after BACK_AFTER, as
-- after his fall.
function fossilHeap.Gone()
	-- His remains stay where he fell whatever asks (the tutorial's every story step asked: they went as the pod boarded).
	if isLaid then return end
	goneAt = TimeCore.GameClock
	fossilHeap.Hide()
end

-- The tutorial's, while `held`: he lies there from now until his rise (Gone), and is kept gone from then on, however long
-- (wherever he walks, his heap is not back in the pit behind him). Put back here: every other run hides it from its first
-- frame, and kept gone it was never there for the shard to fall into (2026-12-26).
function fossilHeap.Hold(held: boolean)
	isHeld = held
	if held and not isLaid and find() then setHidden(false) end
end

-- Whether the tutorial holds it (Hold): its story is on, or about to be.
function fossilHeap.IsHeld(): boolean
	return isHeld
end

-- The wreck's body and its heap (as his Rebuild finds it, and as his Death leaves it: a breath higher, an arm another
-- way), nil unless they are in the place: one of them alone would change him as he lies.
local function wreck(): (TData.TEnemy?, PVInstance?, PVInstance?)
	local models = ReplicatedStorage:FindFirstChild("Models")
	local story = if models then models:FindFirstChild("TRexStory") else nil
	local data = DataCore.Enemies.ById[EEnemiesIds.BrokenTRex]
	if not story or not data or not EnemiesCore.HasModel(data) then return nil end
	local lying, fallen = story:FindFirstChild("WreckHeap"), story:FindFirstChild("WreckFallen")
	if not lying or not lying:IsA("PVInstance") then return nil end
	return data, lying, if fallen and fallen:IsA("PVInstance") then fallen else lying
end

-- Whose body his remains are of: the wreck's data, nil while its models are not in the place (he falls and lies whole).
function fossilHeap.WreckBody(): TData.TEnemy?
	return (wreck())
end

-- What the wreck lies as, for a warm: none as WreckBody.
function fossilHeap.WreckHeaps(): { Instance }
	local _, lying, fallen = wreck()
	if not lying or not fallen then return {} end
	return if fallen == lying then { lying } else { fallen, lying }
end

-- `source` shown where the heap is laid, which is under it unseen: where the scenes read that he lies.
local function show(source: PVInstance)
	if remains then remains:Destroy() end
	local made = source:Clone()
	made:PivotTo(boneRest)
	made.Parent = heap
	remains = made
	setHidden(true)
end

-- Laid where the T-Rex fell (`stage`: his body's frame on the floor, turned as he lay, the frame his Rebuild would rise
-- on), shown at once, asleep, and kept there whatever else asks (the tutorial's: his remains stay where he was killed),
-- broken as the Cannon left him; nil puts it back in the pit, whole, gone until it is out of view as after any fall.
function fossilHeap.Lay(stage: CFrame?)
	if not find() then return end
	isLaid = stage ~= nil
	boneRest = if stage then stage * BossesCore.HEAP_ROOT:Inverse() else pitRest
	isMoved = false
	table.clear(jolts)
	moveTo(boneRest)
	if stage then
		local _, _, fallen = wreck()
		if fallen then
			show(fallen)
		else
			setHidden(false)
		end
		return
	end
	if remains then remains:Destroy() end
	remains = nil
	goneAt = TimeCore.GameClock
	setHidden(true)
end

-- His remains lie from here on as his Rebuild finds them (scene 13's rig stands in for them so): asked while they are out
-- of the picture.
function fossilHeap.Settle()
	local _, lying = wreck()
	if lying and remains then show(lying) end
end

-- Where it is laid (its Bone part's frame), nil while it is the pit's.
function fossilHeap.Laid(): CFrame?
	return if isLaid then boneRest else nil
end

-- Held `level` awake (0 to 1) by a scene, on the scene's own clock (the tutorial's green shard sinking into his skull):
-- drawn at once, the boss's way not followed. Nil hands it back to the way.
function fossilHeap.Wake(level: number?)
	sceneWay = if level then math.clamp(level, 0, 1) else nil
end

-- How far the heap is from the camera, and whether any of it is in view.
local function seen(camera: Camera): (number, boolean)
	local middle = boneRest.Position
	local eye = camera.CFrame.Position
	local toward = middle - eye
	local distance = toward.Magnitude
	if distance < 1 then return distance, true end
	local half = math.rad(camera.FieldOfView) / 2
	local size = camera.ViewportSize
	local aspect = if size.Y > 0 then size.X / size.Y else 1
	-- The view's corner and the heap's own size round its middle.
	local reach = math.atan(math.tan(half) * math.sqrt(1 + aspect * aspect)) + math.atan(30 / distance)
	return distance, camera.CFrame.LookVector:Dot(toward / distance) >= math.cos(math.min(reach, math.pi))
end

-- A shiver: a few jolts over its length, the middle ones hardest.
local function shiver(now: number, u: number)
	local count = random:NextInteger(Tune.JOLTS[1], Tune.JOLTS[2])
	local seconds = lerp(Tune.SHIVER_SECONDS, u)
	local degrees = lerp(Tune.SHIVER_DEGREES, u)
	table.clear(jolts)
	for i = 1, count do
		local share = (i - 0.5) / count
		local size = degrees * math.sin(math.pi * share) * random:NextNumber(0.6, 1)
		local turn = random:NextNumber(0, 2 * math.pi)
		jolts[i] = {
			At = now + seconds * (i - 1) / count + random:NextNumber(0, 0.05),
			Pitch = math.rad(size * math.cos(turn) * 0.6),
			Roll = math.rad(size * math.sin(turn)),
			Lift = Tune.SHIVER_LIFT * size / Tune.SHIVER_DEGREES[2],
		}
	end
end

-- The shivers' turn now: each jolt a damped ring from when it lands.
local function wobble(now: number): (number, number, number)
	local omega = 2 * math.pi * Tune.RING_HZ
	local decay = Tune.RING_DAMP * omega
	local pitch, roll, lift = 0, 0, 0
	local isRinging = false
	for _, jolt in jolts do
		local age = now - jolt.At
		if age < 0 then
			isRinging = true
			continue
		end
		local fade = math.exp(-decay * age)
		if fade > 0.02 then isRinging = true end
		local ring = fade * math.sin(omega * age)
		pitch += jolt.Pitch * ring
		roll += jolt.Roll * ring
		lift += jolt.Lift * ring
	end

	if not isRinging then table.clear(jolts) end
	return pitch, roll, lift
end

-- Once a frame. `way`: how full the boss's way is while the T-Rex is the boss to come (0 when he is not); `isUp`:
-- he is in the match (his body anywhere); `now`: os.clock.
function fossilHeap.Step(dt: number, now: number, way: number, isUp: boolean)
	if not find() then return end
	-- Laid, it is his remains: he is not up (a stale word for a frame or two after his fall).
	if isUp and not isLaid then
		goneAt = TimeCore.GameClock
		fossilHeap.Hide()
		return
	end
	-- Nothing lives in the wreck's.
	if remains then return end
	local distance, isInView = seen(Workspace.CurrentCamera)
	if isHidden then
		if isHeld then return end
		local gone = TimeCore.GameClock - goneAt
		if gone < Tune.BACK_ANYWAY and (gone < Tune.BACK_AFTER or isInView) then return end
		setHidden(false)
	end

	-- The way, followed; a scene's level drawn as it is.
	local target = math.clamp(way, 0, 1)
	if sceneWay then
		shown = sceneWay
	elseif shown < target then
		shown = math.min(shown + Tune.FOLLOW * dt, target)
	else
		shown = math.max(shown - Tune.FOLLOW_DOWN * dt, target)
	end
	if distance > Tune.GLOW_NEAR then return end

	-- The heartbeat in the crystal and its light.
	local level = shown
	local beat = 0
	if level > 0 then
		local perSecond = (Tune.BEAT_FROM + (Tune.BEAT_TO - Tune.BEAT_FROM) * level) / 60
		beatPhase = (beatPhase + dt * perSecond) % 1
		local seconds = beatPhase / perSecond
		local thump = Tune.THUMP
		beat = math.exp(-(seconds / thump) ^ 2) + Tune.SECOND * math.exp(-((seconds - Tune.SECOND_AT) / thump) ^ 2)
		beat = math.min(beat, 1)
	end
	local glow = Tune.FULL * level * (Tune.REST + (1 - Tune.REST) * beat)
	local face = look :: SurfaceAppearance
	-- Two digits are as many as a frame can show.
	local roundedLevel = math.round(level * 200) / 200
	if roundedLevel ~= writtenLevel then
		writtenLevel = roundedLevel
		face.Color = Tune.ASLEEP:Lerp(Tune.AWAKE, roundedLevel)
	end
	local roundedGlow = math.round(glow * 100) / 100
	if roundedGlow ~= writtenGlow then
		writtenGlow = roundedGlow
		face.EmissiveStrength = roundedGlow
	end
	local brightness = math.round(Tune.LIGHT * level * (Tune.LIGHT_REST + (1 - Tune.LIGHT_REST) * beat) * 100) / 100
	if light and brightness ~= writtenLight then
		writtenLight = brightness
		light.Brightness = brightness
	end

	-- The shivers, only where they are seen.
	local isNear = isInView and distance <= Tune.SHIVER_NEAR
	local stir = (level - Tune.STIR) / (1 - Tune.STIR)
	if isNear and stir > 0 and now >= nextShiverAt then
		local u = math.clamp(stir, 0, 1)
		nextShiverAt = now + lerp(Tune.SHIVER_EVERY, u) * random:NextNumber(0.6, 1.4)
		if #jolts == 0 then
			shiver(now, u)
			if level >= Tune.DUSTY then
				local spread = Tune.DUST_SPREAD
				local corner = boneRest:PointToWorldSpace(
					Vector3.new(random:NextNumber(-spread.X, spread.X), 0, random:NextNumber(-spread.Z, spread.Z))
				)
				local floor, normal, color = trexFx.FloorUnder(corner)
				if floor then trexFx.Footfall(floor, normal, color, Tune.DUST_STRENGTH * level) end
			end
			if level >= Tune.HEARD and now - heardAt >= Tune.HEARD_EVERY then
				heardAt = now
				SoundsCore.PlayWorldNamed("Bosses.TRex", "RebuildStir", boneRest.Position, Tune.HEARD_VOLUME)
			end
		end
	end
	if not isNear or #jolts == 0 then
		if isMoved then
			isMoved = false
			moveTo(boneRest)
		end
		return
	end
	local pitch, roll, lift = wobble(now)
	isMoved = true
	moveTo(boneRest * CFrame.new(0, lift, 0) * CFrame.Angles(pitch, 0, roll))
end

return fossilHeap
