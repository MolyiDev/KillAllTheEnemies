-- The Rex Legs' stomp drawn: the boss's own Stomp at a player's size where the wearer lands (a pool of green light, a
-- shock out to the stomp's reach, a pillar of pixels, dust, bricks and a crater of the floor), a wave rolled out along
-- the floor, the tail slammed down and the jaw snapping, the legs' crystal flaring, and what it kills thrown out of it.
-- The local player's is drawn the moment they land, and the server told (Tricks.Landed), which draws it for everybody
-- else.
--
-- Whether it is ready shows on every wearer's legs: right after a stomp the crystal goes dim and fills back over the
-- recharge; ready, the claws glint and the crystal is held bright and breathing, green motes rising off the claws and
-- the knee's spur; ready in the air, it burns brighter and the motes stream, charging the landing. Only the local
-- player's recharge is the server's word (Tricks.Charged); anybody else's is counted from their last stomp.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local GraphicsQualityController = require(script.Parent.Parent.Parent.GraphicsQualityController)
local blasts = require(script.Parent.Parent.Parent.Parent.Utils.blasts)
local trexFx = require(script.Parent.Parent.Parent.Parent.Utils.trexFx)
local voxels = require(script.Parent.Parent.Parent.Parent.Utils.voxels)
local Local = require(script.Parent.Parent.Local)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)

local ClientNetworkTricks = Network.Client.Tricks

local STOMP = TricksCore.TRICKS.Stomp

local Tune = table.freeze({
	-- The boss's Stomp at this size (trexFx.WornStomp): its square shock's sides 11 studs out from the feet, so its
	-- corners (and its echo's) land on the stomp's reach, 14 and the grace. Measured from above in ror: the shock's side
	-- stands 18 studs out a unit of size; at 0.85 it stood 15.3 out and the echo 23 (rings far past what it deals, the
	-- user saw). Its crater this wide (the boss's 9.6 stood taller than the crowd).
	SIZE = 0.61,
	CRATER = 4.5,
	-- A wave rolled out along the floor to the reach at this speed and strength, lifting chunks as it passes.
	WAVE_SPEED = 50,
	WAVE_STRENGTH = 0.45,
	-- The floor is looked for from this far over the feet.
	FLOOR_LOOK = 1.5,
	-- What it kills is thrown out of a blast this far over the floor.
	BLAST_RISE = 1.5,
	-- The legs' crystal: a flare as it lands, and a short one as it is ready again.
	FLARE = 9,
	FLARE_SECONDS = 0.7,
	READY_FLARE = 3.5,
	READY_SECONDS = 0.45,
	-- Felt as { magnitude, seconds }.
	SHAKE = { 2.4, 0.45 },
	-- The legs' crystal while it comes back: this dim right after a stomp, filling to REST (build_models.luau's rest
	-- strength) over the recharge, written this often (seconds). Ready it is held at READY_HOLD, breathing READY_PULSE
	-- either side; ready in the air at AIR_HOLD, breathing AIR_PULSE.
	DIM = 0.12,
	REST = 0.6,
	FILL_EVERY = 0.1,
	READY_HOLD = 1.5,
	READY_PULSE = 0.35,
	AIR_HOLD = 3.4,
	AIR_PULSE = 0.7,
	-- Faster than this up or down (studs a second) is in the air: the velocity replicates for every body
	-- (BodyPoseController's figure). It counts as in the air this long after, so the top of a jump, slow for a
	-- moment, never lets the charge drop.
	AIRBORNE_SPEED = 6,
	AIR_HOLD_SECONDS = 0.25,
	-- The wearers are looked for this often (seconds).
	LOOK_EVERY = 0.25,
	-- The glint on the claws as it comes back, at this share of the boss's (its heart about 0.4 studs).
	GLINT = 0.035,
	-- Where on a leg the claws and the knee's spur are, studs from its foot attachment (the sole's middle).
	TOES = Vector3.new(0, 0.2, -1.15),
	SPUR = Vector3.new(0, 1.15, -1.05),
	-- Green motes off each spot a second while ready, and charging in the air, at graphics scale 1.
	MOTES = 4,
	AIR_MOTES = 20,
	-- The name of the attachments the motes ride, on the legs' handles.
	SPOT_NAME = "StompMotes",
})

-- One wearer's legs: when its stomp is ready, what is shown of it, and its motes.
type TLegs = {
	Root: BasePart?,
	ReadyAt: number,
	IsReady: boolean,
	IsCharging: boolean,
	-- os.clock it was last seen moving fast up or down.
	AirAt: number,
	FilledAt: number,
	-- The attachments on the legs: every one the motes rise off, and the claws' (where it glints).
	Spots: { Attachment },
	Claws: { Attachment },
	Motes: { ParticleEmitter },
	Rate: number,
}

local Stomp = {}

local isWorn = false
-- os.clock the local stomp is ready at, as the server last said.
local readyAt = math.huge
local selfCharacter: Model? = nil
local leftFloorAt: number? = nil
local stateConnection: RBXScriptConnection? = nil
local wearers: { [Model]: TLegs } = {}
local found: { Model } = {}
local lookedAt = -math.huge

-- A spot at `at` on `handle`, with a mote emitter on it (the kit's Beam's green pixel, rising off it) when the kit is
-- in the place.
local function spot(handle: BasePart, at: Vector3, legs: TLegs): Attachment
	local attachment = Instance.new("Attachment")
	attachment.Name = Tune.SPOT_NAME
	attachment.Position = at
	attachment.Parent = handle
	table.insert(legs.Spots, attachment)
	local emitter = trexFx.Emitter("Beam", "Mote")
	if not emitter then return attachment end
	local grown = voxels.Grown(emitter)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3 * grown),
		NumberSequenceKeypoint.new(0.4, 0.22 * grown),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Lifetime = NumberRange.new(0.45, 0.8)
	emitter.Speed = NumberRange.new(1.2, 2.6)
	emitter.SpreadAngle = Vector2.new(35, 35)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Acceleration = Vector3.new(0, 3, 0)
	emitter.Drag = 1.5
	emitter.LockedToPart = false
	emitter.Rate = 0
	-- The kit's templates are bursts, kept off; this one runs on its Rate.
	emitter.Enabled = true
	emitter.Parent = attachment
	table.insert(legs.Motes, emitter)
	return attachment
end

local function footOf(handle: BasePart): Attachment?
	local foot = handle:FindFirstChild("LeftFootAttachment") or handle:FindFirstChild("RightFootAttachment")
	return if foot and foot:IsA("Attachment") then foot else nil
end

local function legsOf(character: Model, now: number): TLegs
	local root = character:FindFirstChild("HumanoidRootPart")
	local isSelf = character == selfCharacter
	local at = if isSelf and isWorn then readyAt else now
	local legs: TLegs = {
		Root = if root and root:IsA("BasePart") then root else nil,
		ReadyAt = at,
		-- Ready when first seen is shown ready at once, with no glint: nothing goes off on load.
		IsReady = now >= at,
		IsCharging = false,
		AirAt = -math.huge,
		FilledAt = -math.huge,
		Spots = {},
		Claws = {},
		Motes = {},
		Rate = 0,
	}
	for _, handle in Local.HandlesOf(character, "Stomp") do
		local foot = footOf(handle)
		if not foot then continue end
		table.insert(legs.Claws, spot(handle, foot.Position + Tune.TOES, legs))
		spot(handle, foot.Position + Tune.SPUR, legs)
	end
	if legs.IsReady then Local.Hold(character, "Stomp", Tune.READY_HOLD, Tune.READY_PULSE) end
	return legs
end

local function forget(character: Model, legs: TLegs)
	wearers[character] = nil
	for _, attachment in legs.Spots do
		attachment:Destroy()
	end
	Local.Hold(character, "Stomp", nil)
end

-- `character`'s stomp went off at `now`: dark, filling back from here.
local function spent(character: Model, now: number)
	local legs = wearers[character]
	if not legs then return end
	legs.ReadyAt = now + STOMP.RECHARGE
	legs.IsReady = false
	legs.IsCharging = false
	legs.FilledAt = now
	Local.Hold(character, "Stomp", Tune.DIM)
end

local function draw(character: Model, feet: Vector3, isSelf: boolean, now: number)
	local floor, normal, color = trexFx.FloorUnder(feet + Vector3.yAxis * Tune.FLOOR_LOOK)
	local at = floor or feet
	if floor then
		-- In the colour the legs' crystals are painted.
		trexFx.Painted(Local.GlowOf(character, "Stomp"), function()
			trexFx.WornStomp(floor, normal, color, Tune.SIZE, Tune.CRATER)
			trexFx.Wave(floor, STOMP.RADIUS, Tune.WAVE_SPEED, Tune.WAVE_STRENGTH)
		end)
	end
	blasts.Add(at + Vector3.yAxis * Tune.BLAST_RISE, STOMP.RADIUS)
	spent(character, now)
	Local.Flare(character, "Stomp", Tune.FLARE, Tune.FLARE_SECONDS, now)
	Local.Jolt(character, "Stomp")
	Local.Shake(at, Tune.SHAKE, if isSelf then 1 else 0.7)
	Local.Play("Stomp", at)
end

-- The local body touched down: drawn and told when it was up long enough, worn, ready and standing. A match held
-- still is the server's to refuse (it says when the stomp really is ready: Charged); the lobby has no game clock.
local function landed(character: Model, root: BasePart)
	local left = leftFloorAt
	leftFloorAt = nil
	local now = os.clock()
	if not isWorn or not left or now - left < STOMP.AIR or now < readyAt then return end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then return end
	readyAt = now + STOMP.RECHARGE
	draw(character, root.Position - Vector3.yAxis * 3, true, now)
	ClientNetworkTricks.Landed.Fire(true)
end

function Stomp.Fired(_what: number, character: Model, _root: BasePart, at: Vector3, isSelf: boolean)
	draw(character, at, isSelf, os.clock())
end

function Stomp.Charged(seconds: number)
	local now = os.clock()
	isWorn = seconds < TricksCore.NOT_WORN
	readyAt = if isWorn then now + seconds else math.huge
	local character = selfCharacter
	local legs = if character then wearers[character] else nil
	if not legs or not isWorn then return end
	legs.ReadyAt = readyAt
	-- Not ready after all (the server's word on a body first shown ready): it fills from here, and glints when back.
	if seconds > 0 and legs.IsReady then
		legs.IsReady = false
		legs.IsCharging = false
		legs.FilledAt = -math.huge
	end
end

-- Comes back on `character`: the claws glint, the crystal flares and is held bright.
local function comeBack(character: Model, legs: TLegs, now: number)
	legs.IsReady = true
	local points = {}
	for _, attachment in legs.Claws do
		table.insert(points, attachment.WorldPosition)
	end
	trexFx.Painted(Local.GlowOf(character, "Stomp"), function()
		trexFx.WornGlint(points, Tune.GLINT)
	end)
	Local.Flare(character, "Stomp", Tune.READY_FLARE, Tune.READY_SECONDS, now)
	Local.Hold(character, "Stomp", Tune.READY_HOLD, Tune.READY_PULSE)
	local first = points[1]
	if first then Local.Play("StompReady", first) end
end

local function show(character: Model, legs: TLegs, now: number)
	if not legs.IsReady then
		if now >= legs.ReadyAt then
			comeBack(character, legs, now)
		elseif now - legs.FilledAt >= Tune.FILL_EVERY then
			legs.FilledAt = now
			local filled = 1 - math.clamp((legs.ReadyAt - now) / STOMP.RECHARGE, 0, 1)
			Local.Hold(character, "Stomp", Tune.DIM + (Tune.REST - Tune.DIM) * filled)
		end
	end

	local root = legs.Root
	if root and math.abs(root.AssemblyLinearVelocity.Y) > Tune.AIRBORNE_SPEED then legs.AirAt = now end
	local isCharging = legs.IsReady and now - legs.AirAt < Tune.AIR_HOLD_SECONDS
	if isCharging ~= legs.IsCharging then
		legs.IsCharging = isCharging
		if isCharging then
			Local.Hold(character, "Stomp", Tune.AIR_HOLD, Tune.AIR_PULSE)
		elseif legs.IsReady then
			Local.Hold(character, "Stomp", Tune.READY_HOLD, Tune.READY_PULSE)
		end
	end

	local rate = if isCharging then Tune.AIR_MOTES elseif legs.IsReady then Tune.MOTES else 0
	rate *= GraphicsQualityController.Scale()
	if rate == legs.Rate then return end
	legs.Rate = rate
	for _, emitter in legs.Motes do
		emitter.Rate = rate
	end
end

function Stomp.Step(_dt: number, now: number)
	if now - lookedAt >= Tune.LOOK_EVERY then
		lookedAt = now
		Local.Wearing("Stomp", found)
		for character, legs in wearers do
			if not table.find(found, character) then forget(character, legs) end
		end
		for _, character in found do
			if not wearers[character] then wearers[character] = legsOf(character, now) end
		end
		-- The motes in the colour the crystals are painted, a repaint caught here (written only when it changes).
		for character, legs in wearers do
			trexFx.PaintEmitters(legs.Motes, Local.GlowOf(character, "Stomp"))
		end
	end

	for character, legs in wearers do
		if not character.Parent then
			forget(character, legs)
			continue
		end
		show(character, legs, now)
	end
end

function Stomp.SelfCharacter(character: Model?)
	local connection = stateConnection
	if connection then connection:Disconnect() end
	stateConnection = nil
	selfCharacter = character
	leftFloorAt = nil
	if not character then return end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then return end
	stateConnection = humanoid.StateChanged:Connect(function(_, new: Enum.HumanoidStateType)
		if new == Enum.HumanoidStateType.Jumping or new == Enum.HumanoidStateType.Freefall then
			leftFloorAt = leftFloorAt or os.clock()
		elseif new == Enum.HumanoidStateType.Landed or new == Enum.HumanoidStateType.Running then
			if leftFloorAt then landed(character, root) end
		end
	end)
end

return Stomp
