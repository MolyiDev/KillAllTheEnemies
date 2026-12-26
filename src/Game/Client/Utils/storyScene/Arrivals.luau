-- Who comes in a mission's opening: the squad's pods falling round the hole, each with its player in the seat
-- (PodController's Riders), and the dead climbing out of the sand after, on the match's own rigs and clips. The scene's
-- alone: the match's own are held, and out of sight.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local boreHoles = require(script.Parent.Parent.boreHoles)
local dropPodShow = require(script.Parent.Parent.dropPodShow)
local meteorFx = require(script.Parent.Parent.meteorFx)
local mummyFx = require(script.Parent.Parent.mummyFx)
local upgradePodFx = require(script.Parent.Parent.upgradePodFx)
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local hiddenBodies = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.hiddenBodies)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local Ground = require(script.Parent.Ground)
local Piece = require(script.Parent.Piece)
local Riders = require(script.Parent.Parent.Parent.Controllers.PodController.Riders)
local Types = require(script.Parent.Types)

local Arrivals = {}

local PARK = Piece.PARK
-- The clips and the climb's sand and sound of every look of the match's basic dead.
local SET = "Mummy"

local Tune = table.freeze({
	RISE_SECONDS = 2.2,
	-- The walk comes in over the end of the climb.
	WALK_EARLY = 0.2,
	WALK_FADE = 0.25,
	-- Studs a second it steps up or down as it walks.
	STEP_SPEED = 14,
	-- Up to pace over this long.
	PACE_IN = 0.5,
	-- The film's sound (Assets/sounds/Review/TRexStory/scenes.py, `bed`): two falls, come in from HEARD_FROM on (or the
	-- pod's own HeardFrom), no legs and no brakes; the two farther landings under the near ones, one settling.
	FALLS_HEARD = 2,
	HEARD_FROM = 4.25,
	HEARD_IN = 0.35,
	FAR_VOLUME = 0.63,
	-- How many of the dead are drawn, by tier.
	DEAD = table.freeze({ 5, 7, 10 }),
})

type TDead = {
	Data: Types.TDead,
	Model: Model,
	-- From the model's pivot to the floor under it.
	Foot: CFrame,
	Spawn: AnimationTrack?,
	Walk: AnimationTrack?,
	UpAt: number?,
	Feet: Vector3,
	Way: Vector3,
	IsPlaced: boolean,
	-- The floor under it over the stage's own.
	Base: number?,
}
-- Fall: its fall, or its drill in the rock, coming in from HeardFrom on.
type TPod = {
	Pod: dropPodShow.TPod,
	-- Whose it is, until their copy is made, and the copy in its seat.
	Player: Player?,
	Rider: Riders.TRider?,
	LandAt: number,
	Fall: Sound?,
	FallVolume: number,
	IsFallAsked: boolean,
	HeardFrom: number,
}
export type TArrivals = {
	Data: Types.TScene,
	Pods: { TPod },
	Dead: { TDead },
	Stage: CFrame,
}

local function clip(name: string): Animation?
	local animations = ReplicatedStorage:FindFirstChild("Animations")
	local enemies = if animations then animations:FindFirstChild("Enemies") else nil
	local set = if enemies then enemies:FindFirstChild(SET) else nil
	local found = if set then set:FindFirstChild(name) else nil
	return if found and found:IsA("Animation") then found else nil
end

local function load(model: Model, name: string): AnimationTrack?
	local animator = model:FindFirstChildWhichIsA("Animator", true)
	local found = clip(name)
	if not animator or not found then return nil end
	local track = (animator :: Animator):LoadAnimation(found)
	track.Looped = name == "Walk"
	track.Priority = Enum.AnimationPriority.Action
	return track
end

function Arrivals.New(data: Types.TScene, holder: Folder, pace: () -> ()): TArrivals
	local arrivals: TArrivals = { Data = data, Pods = {}, Dead = {}, Stage = CFrame.identity }
	local list = data.Dead
	if not list then return arrivals end
	for i = 1, math.min(#list, Tune.DEAD[GraphicsQualityController.Tier()]) do
		local one = list[i]
		local template = EnemiesCore.GetModelNamed(one.Kind)
		if not template then
			warn(`[storyScene] no rig ReplicatedStorage.Models.Enemies.{one.Kind}`)
			continue
		end
		local model = template:Clone() :: any
		for _, part in model:GetDescendants() do
			if not part:IsA("BasePart") then continue end
			Piece.Loosen(part)
		end
		local root = model:FindFirstChild("Root", true)
		local foot = if root and root:IsA("Bone") then root.WorldPosition else model:GetPivot().Position
		local offset = CFrame.new(foot):ToObjectSpace(model:GetPivot())
		model:PivotTo(PARK)
		model.Parent = holder
		table.insert(arrivals.Dead, {
			Data = one,
			Model = model,
			Foot = offset,
			Spawn = load(model, "Spawn"),
			Walk = load(model, "Walk"),
			UpAt = nil,
			Feet = one.At,
			Way = one.Facing.Unit,
			IsPlaced = false,
			Base = nil,
		})
		pace()
	end
	return arrivals
end

-- `frames`: where the squad's own pods come down, one a player (nil: the film's own, all of them). A scene that keeps its
-- own places takes only their number. `riders`: who sits in them, in the same order.
function Arrivals.Begin(arrivals: TArrivals, stage: CFrame, t: number, frames: { CFrame }?, riders: { Player }?)
	arrivals.Stage = stage
	local isOwn = arrivals.Data.HasOwnPlaces == true
	local isDrillHeard, heardFrom = false, nil :: number?
	for i, one in arrivals.Data.Pods or {} do
		heardFrom = heardFrom or one.HeardFrom
		if one.T < t then continue end
		if frames and not frames[i] then break end
		local base = Ground.At(stage, one.At.X, one.At.Z) or 0
		local frame = if frames and not isOwn then frames[i] else stage * CFrame.new(0, base, 0) * one.At
		local player = if riders then riders[i] else nil
		local pod = dropPodShow.New(frame, one.T, if player then player.DisplayName else nil)
		if not pod then break end
		pod.IsFallHeard, pod.IsLegsHeard, pod.IsBrakeHeard = true, true, true
		local drill = pod.Bore
		if drill then
			-- The cave's: as the Queen's scenes were mixed over them.
			drill.IsInHeard = true
			pod.LandVolume = one.Land
			pod.IsSettleHushed = true
			isDrillHeard = isDrillHeard or one.IsBiteHeard == true
			table.insert(arrivals.Pods, {
				Pod = pod,
				Player = player,
				Rider = nil,
				LandAt = one.T - drill.Plan.BreakAt - dropPodShow.Tune.BORE_IN_LEAD,
				Fall = nil,
				FallVolume = 0,
				IsFallAsked = not one.IsBiteHeard,
				HeardFrom = one.HeardFrom or 0,
			})
			continue
		end
		if i > Tune.FALLS_HEARD then pod.LandVolume = Tune.FAR_VOLUME end
		pod.IsSettleHushed = i > 1
		-- The sand between them is the picture: what they broke up goes back into it at once.
		pod.CraterHold = 0
		table.insert(arrivals.Pods, {
			Pod = pod,
			Player = player,
			Rider = nil,
			LandAt = one.T,
			Fall = nil,
			FallVolume = 0,
			IsFallAsked = i > Tune.FALLS_HEARD,
			HeardFrom = one.HeardFrom or Tune.HEARD_FROM,
		})
	end
	-- With those heard in the film not there, the first that comes is.
	local first = arrivals.Pods[1]
	if first and first.Pod.Bore and not isDrillHeard then
		first.IsFallAsked = false
		first.HeardFrom = heardFrom or 0
	end
end

-- Its fall, heard from HEARD_FROM on, part way into it: nothing is heard of the pods over his tail.
local function stepFall(pod: TPod, t: number)
	local isDrill = pod.Pod.Bore ~= nil
	-- A drill's begins at LandAt, a little before it is through the roof.
	local isDue = t >= pod.HeardFrom and (not isDrill or t >= pod.LandAt)
	if not pod.IsFallAsked and isDue then
		pod.IsFallAsked = true
		local name = if isDrill then "BoreIn" else "PodFall"
		local sound = SoundsCore.PlayNamedOnPart("Events", name, pod.Pod.Rig.Heart)
		if sound then
			local gone = if isDrill then t - pod.LandAt else dropPodShow.FALL_SHOWN - (pod.LandAt - t)
			sound.TimePosition = math.max(gone, 0)
			pod.Fall, pod.FallVolume = sound, sound.Volume
			sound.Volume = 0
		end
	end
	local sound = pod.Fall
	if not sound then return end
	local share = math.min((t - pod.HeardFrom) / Tune.HEARD_IN, 1)
	sound.Volume = pod.FallVolume * share * share
	if share >= 1 then pod.Fall = nil end
end

-- A copy of the next player whose pod has none yet: one a frame, all of them in before the first pod is seen.
local function seatNext(arrivals: TArrivals)
	for _, pod in arrivals.Pods do
		local player = pod.Player
		if not player then continue end
		-- Their body is not here yet: asked again next frame.
		local body = player.Character
		if not body or not body:FindFirstChild("HumanoidRootPart") then continue end
		pod.Player = nil
		-- Out of the picture under a scene (StoryScenesController): shown while it is copied, or its trails come switched off.
		local isHidden = hiddenBodies.Is(body)
		if isHidden then hiddenBodies.Show(body) end
		local rider = Riders.Build(player, body, PodCore.SeatRoot(pod.Pod.At))
		if isHidden then hiddenBodies.Hide(body) end
		if rider then Riders.Warm(rider, { "Ride", "Impact", "Seat" }) end
		pod.Rider = rider
		return
	end
end

local function stepDead(arrivals: TArrivals, dead: TDead, t: number, dt: number)
	local data, stage = dead.Data, arrivals.Stage
	if t < data.T then return end
	local upAt = dead.UpAt or t + Tune.RISE_SECONDS / data.Speed - Tune.WALK_EARLY
	local isFirst = dead.UpAt == nil
	if isFirst then
		dead.UpAt = upAt
		if dead.Spawn then dead.Spawn:Play(0, 1, data.Speed) end
		local base = Ground.At(stage, data.At.X, data.At.Z) or 0
		local ground = stage * CFrame.new(0, base, 0) * CFrame.lookAlong(data.At, -dead.Way)
		mummyFx.RiseBeats(SET, ground, 0)
		SoundsCore.PlayWorldNamed("Horde.Rise", SET, ground.Position)
	end
	local isWalking = t >= upAt and data.Walk > 0
	if isWalking then
		if dead.Walk and not dead.Walk.IsPlaying then
			dead.Walk:Play(Tune.WALK_FADE, 1, 1)
			-- Each on its own beat.
			dead.Walk.TimePosition = (data.At.X * 0.37 + data.At.Z * 0.23) % 1 * math.max(dead.Walk.Length, 0)
			if dead.Spawn then dead.Spawn:Stop(Tune.WALK_FADE) end
		end
		dead.Feet += dead.Way * (data.Walk * math.min((t - upAt) / Tune.PACE_IN, 1) * dt)
	elseif dead.IsPlaced then
		return
	end
	dead.IsPlaced = not isFirst
	local base = Ground.At(stage, dead.Feet.X, dead.Feet.Z) or 0
	-- Up a step as it walks off one, not in a frame.
	dead.Base = if dead.Base and isWalking
		then dead.Base + math.clamp(base - dead.Base, -dt * Tune.STEP_SPEED, dt * Tune.STEP_SPEED)
		else base
	-- A rig's front is its +Z.
	local frame = stage * CFrame.new(0, dead.Base or 0, 0) * CFrame.lookAlong(dead.Feet, -dead.Way)
	dead.Model:PivotTo((if isFirst then frame - Piece.UNDER else frame) * dead.Foot)
end

function Arrivals.Step(arrivals: TArrivals, t: number, dt: number)
	seatNext(arrivals)
	for _, pod in arrivals.Pods do
		dropPodShow.Step(pod.Pod, t, dt)
		local rider = pod.Rider
		-- They left the server under the scene: their pod comes down empty.
		if rider and rider.Player and not rider.Player.Parent then
			Riders.Destroy(rider)
			pod.Rider, rider = nil, nil
		end
		-- Its door stays shut to the scene's end.
		if rider then Riders.ComeDown(rider, t - pod.Pod.LandAt, pod.Pod.Frame, pod.Pod.IsShown) end
		stepFall(pod, t)
	end
	if #arrivals.Pods > 0 then
		upgradePodFx.Step(1)
		meteorFx.Step(1)
	end
	for _, dead in arrivals.Dead do
		stepDead(arrivals, dead, t, dt)
	end
end

function Arrivals.End(arrivals: TArrivals)
	local hasDrilled = false
	for _, pod in arrivals.Pods do
		hasDrilled = hasDrilled or pod.Pod.Bore ~= nil
		if pod.Rider then Riders.Destroy(pod.Rider) end
		dropPodShow.Destroy(pod.Pod)
	end
	table.clear(arrivals.Pods)
	-- The rock they came through whole again: the squad's own pods break it where they land.
	if hasDrilled then boreHoles.ClearAll() end
end

return Arrivals
