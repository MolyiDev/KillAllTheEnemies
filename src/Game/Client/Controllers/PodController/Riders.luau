-- The bodies in the drop pods (PodController): a copy of each body stands in for it, its root held in its pod's seat
-- and its whole move the clip's (podClips: getting in, sitting, the ride down, the touchdown, getting out), the real
-- body hidden on this client meanwhile and held (BodyPoseController.Hold), so its movement look (a glide, the Stampede,
-- a mount's seat) eases back in once it takes over instead of appearing whole, its feet heard as they land (podClips'
-- Steps). The copy wears what the body does, its moving looks moved and burning as the body's (EquipmentWearController
-- .StandIn), and walks out empty-handed, drawing a copy of its gun as it stops, held as the body holds it
-- (BodyPoseController, aiming ahead), so nothing appears or jumps as the body takes over (BodyPoseController.TakeOver).
-- A plain module: PodController keeps each rider and steps it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local copyCharacter = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.copyCharacter)
-- By the PlayerScripts path: fxBudget and BodyPoseController read the same copy's hidden bodies.
local hiddenBodies = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.hiddenBodies)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local FootstepsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.FootstepsController)
local EquipmentWearController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController)
local wornLooks = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wornLooks)
local podClips = require(ReplicatedStorage.GlobalShared.Utils.podClips)

local Tune = table.freeze({
	-- A clip fades in over this long; one that does not loop is held on its last pose from this long before its end,
	-- so its pose never drops while the next waits for its beat.
	FADE = 0.12,
	HOLD_BEFORE_END = 0.05,
	-- A clip this far off its clock (seconds) is put back on it.
	DRIFT = 0.08,
	-- A step this far behind the clip's clock is let go silent: a clip begun part way, or a hitch, plays no burst.
	STEP_LATE = 0.2,
	-- The clip that ends standing at the ramp's foot as the body takes over: its copy draws its gun from its hands this
	-- long before its end, over its last two steps (Step2 2.0, Land 2.55 of 2.85), so the draw (BodyPoseController's
	-- HAND_DRAW, 1.1 s) is done as the clip ends.
	DRAW_CLIP = "GetOut",
	DRAW_BEFORE_END = 1.2,
})

-- What a rider's feet come down on in the pod: its metal cabin and ramp, whose parts take no ray. Past the ramp's foot
-- a step is on the floor under it.
local POD_FLOOR = Enum.Material.Metal

export type TRider = {
	-- Nil in a film, which has no players.
	Player: Player?,
	-- The real body, and whether it is hidden behind the copy now.
	Body: Model,
	IsHidden: boolean,
	Puppet: Model,
	Root: BasePart,
	Animator: Animator,
	Tracks: { [string]: AnimationTrack },
	Clip: string?,
	Track: AnimationTrack?,
	-- os.clock the clip playing would have begun at: a clip that does not loop is kept on that clock, however late
	-- its animation arrived.
	ClipAt: number,
	-- The clip's next foot to come down (an index into its Steps).
	NextStep: number,
	Seat: CFrame,
	-- What reaches the real body after it was copied, put on the copy too.
	Dressing: RBXScriptConnection,
	-- The copy's worn pieces' folder, beside it (wornLooks'), and the copy of the gun it holds once it draws.
	Worn: Instance?,
	Gun: Tool?,
}

local Riders = {}

-- Puts `piece`, just added to the real body, on its copy: a body spawned a moment ago gets its clothes and accessories
-- after it arrives, and a copy taken before them would stand in as a bare default body.
local function dress(puppet: Model, humanoid: Humanoid, piece: Instance)
	local isLook = piece:IsA("Clothing") or piece:IsA("ShirtGraphic") or piece:IsA("BodyColors")
	if not isLook and not piece:IsA("Accessory") then return end
	local wasArchivable = piece.Archivable
	piece.Archivable = true
	local copy = piece:Clone()
	piece.Archivable = wasArchivable
	if not copy then return end

	if isLook then
		local old = puppet:FindFirstChildOfClass(piece.ClassName)
		if old then old:Destroy() end
		copy.Parent = puppet
		return
	end
	-- Its weld holds the real body's part: the Humanoid welds the copy to the puppet's own attachment instead.
	for _, part in copy:GetDescendants() do
		if part:IsA("JointInstance") or part:IsA("WeldConstraint") then part:Destroy() end
	end
	humanoid:AddAccessory(copy :: Accessory)
	for _, part in copy:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		part.Anchored = false
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
	end
end

-- The pieces in `worn` (`puppet`'s worn folder) that ride its root and nothing moves (`moved`: the moving looks
-- EquipmentWearController.StandIn took) put on its Head, or its Torso for those under the neck, where they stand now:
-- its root is held in the seat while the clip carries the body out, and they would wait there.
local function ridePuppet(puppet: Model, root: BasePart, worn: Instance, moved: { [BasePart]: true })
	local head = puppet:FindFirstChild("Head")
	local torso = puppet:FindFirstChild("Torso")
	if not head or not head:IsA("BasePart") or not torso or not torso:IsA("BasePart") then return end
	local neckHeight = head.Position.Y - head.Size.Y / 2

	for _, joint in worn:GetDescendants() do
		if not joint:IsA("JointInstance") or (joint.Part0 ~= root and joint.Part1 ~= root) then continue end
		local isPart0 = joint.Part0 == root
		local piece = if isPart0 then joint.Part1 else joint.Part0
		if not piece or moved[piece] then continue end
		local limb = if piece.Position.Y > neckHeight then head else torso
		if isPart0 then
			joint.C0 = limb.CFrame:ToObjectSpace(root.CFrame * joint.C0)
			joint.Part0 = limb
		else
			joint.C1 = limb.CFrame:ToObjectSpace(root.CFrame * joint.C1)
			joint.Part1 = limb
		end
	end
end

-- A copy of the gun the rider's body holds, put in its copy's hand: BodyPoseController draws it from low and holds it
-- as the body holds its own (the copy is Adopted). Nothing of it runs, sounds, glows or collides.
local function draw(rider: TRider)
	local tool = rider.Body:FindFirstChildOfClass("Tool")
	local puppet = rider.Puppet
	local hand = puppet:FindFirstChild("Right Arm")
	if rider.Gun or not tool or not hand or not hand:IsA("BasePart") then return end
	local wasArchivable = tool.Archivable
	tool.Archivable = true
	local gun = wornLooks.CloneTool(tool)
	tool.Archivable = wasArchivable
	local handle = gun:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then
		gun:Destroy()
		return
	end

	for _, child in gun:GetDescendants() do
		local isJoint = child:IsA("JointInstance") or child:IsA("WeldConstraint")
		local part0 = if isJoint then (child :: any).Part0 else nil
		local part1 = if isJoint then (child :: any).Part1 else nil
		-- A joint onto the real body (its hold's grip) would carry the copy's gun with it.
		local isOffGun = (part0 and not part0:IsDescendantOf(gun)) or (part1 and not part1:IsDescendantOf(gun))
		local isAlive = child:IsA("LuaSourceContainer")
			or child:IsA("Sound")
			or child:IsA("ParticleEmitter")
			or child:IsA("Light")
			or child:IsA("Beam")
			or child:IsA("Trail")
		if isOffGun or isAlive then
			child:Destroy()
		elseif child:IsA("BasePart") then
			child.Anchored = false
			child.CanCollide = false
			child.CanQuery = false
			child.CanTouch = false
			child.Massless = true
		end
	end
	-- The hold moves the gun by this weld's C0 (Aim.Hold), named as the Humanoid's own so it is found; made before the
	-- Tool goes in, so the gun is never loose for a frame.
	local grip = Instance.new("Weld")
	grip.Name = "RightGrip"
	grip.Part0 = hand
	grip.Part1 = handle
	grip.C0 = CFrame.new(0, -1, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
	grip.C1 = gun.Grip
	grip.Parent = hand
	BodyPoseController.DrawFromHands(puppet)
	gun.Parent = puppet
	rider.Gun = gun
end

-- Any grip the copy's Humanoid made for its gun besides draw's: two welds on one handle fight.
local function keepOneGrip(rider: TRider)
	local gun = rider.Gun
	local handle = if gun then gun:FindFirstChild("Handle") else nil
	local hand = rider.Puppet:FindFirstChild("Right Arm")
	if not handle or not hand then return end
	local kept = false
	for _, child in hand:GetChildren() do
		if not child:IsA("Weld") or child.Part1 ~= handle then continue end
		if kept then
			child:Destroy()
		else
			kept = true
		end
	end
end

-- A copy of `body` (`player`'s) to ride a pod, its root at `seat` (PodCore.SeatRoot). Nil when it cannot be copied
-- or is no R6 body. Only its root is anchored, so its joints carry the limbs and the clips move them; nothing of it
-- collides.
function Riders.Build(player: Player?, body: Model, seat: CFrame): TRider?
	local puppet = copyCharacter(body)
	if not puppet then return nil end
	local root = puppet:FindFirstChild("HumanoidRootPart")
	local humanoid = puppet:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid or not puppet:FindFirstChild("Torso") then
		puppet:Destroy()
		return nil
	end

	-- A joint the copy took onto something not its own (the Humanoid's grip on the body's gun) would join it to the body,
	-- and the hold would move that one.
	for _, joint in puppet:GetDescendants() do
		if not joint:IsA("JointInstance") and not joint:IsA("WeldConstraint") then continue end
		local part0, part1 = (joint :: any).Part0, (joint :: any).Part1
		local isOwn = (not part0 or part0:IsDescendantOf(puppet)) and (not part1 or part1:IsDescendantOf(puppet))
		if not isOwn then joint:Destroy() end
	end
	for _, part in puppet:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		part.Anchored = part == root
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
	end
	-- Its worn pieces beside it, never in it, as a player's are (wornLooks): every part of a model holding a Humanoid is
	-- one FastCluster, and the crown's glow writes would rebuild the whole copy.
	local found = puppet:FindFirstChild("Equipment")
	local worn = if found and found:IsA("Folder") then found else nil
	if worn then
		wornLooks.Set(puppet, worn)
		ridePuppet(puppet, root, worn, EquipmentWearController.StandIn(puppet, body, worn))
	end
	BodyPoseController.Adopt(puppet, true)
	BodyPoseController.Ahead(puppet, true)
	humanoid.EvaluateStateMachine = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	root.CFrame = seat
	puppet.Name = "PodRider"
	puppet.Parent = Workspace
	-- Only once parented: the Humanoid turns its Torso's collision on as it enters the Workspace.
	for _, part in puppet:GetDescendants() do
		if part:IsA("BasePart") then part.CanCollide = false end
	end
	if worn then worn.Parent = wornLooks.Root() end

	local dressing = body.ChildAdded:Connect(function(piece: Instance)
		dress(puppet, humanoid, piece)
	end)
	BodyPoseController.Hold(body, true)

	return {
		Player = player,
		Body = body,
		IsHidden = false,
		Puppet = puppet,
		Root = root,
		Animator = animator :: Animator,
		Tracks = {},
		Clip = nil,
		Track = nil,
		ClipAt = 0,
		NextStep = 1,
		Seat = seat,
		Dressing = dressing,
		Worn = worn,
		Gun = nil,
	}
end

-- The copy gone and its real body shown again.
function Riders.Destroy(rider: TRider)
	rider.Dressing:Disconnect()
	FootstepsController.Forget(rider.Puppet)
	wornLooks.Set(rider.Puppet, nil)
	rider.Puppet:Destroy()
	if rider.Worn then rider.Worn:Destroy() end
	BodyPoseController.Hold(rider.Body, false)
	Riders.Hide(rider, false)
end

-- The real body kept out of this client's view with all that is drawn on it, or shown again.
function Riders.Hide(rider: TRider, isHidden: boolean)
	if rider.IsHidden == isHidden then return end
	rider.IsHidden = isHidden
	if isHidden then
		hiddenBodies.Hide(rider.Body)
	else
		hiddenBodies.Show(rider.Body)
	end
end

-- The rider's track for the clip `name`, loaded on first asking.
local function trackOf(rider: TRider, name: string): AnimationTrack?
	local clip = podClips.CLIPS[name]
	if not clip then return nil end
	local track = rider.Tracks[name]
	if not track then
		local animation = Instance.new("Animation")
		animation.AnimationId = clip.Id
		track = rider.Animator:LoadAnimation(animation)
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = clip.IsLooped
		rider.Tracks[name] = track
	end
	return track
end

-- Loads the clips in `names` on the rider ahead of their beats, so each starts on its frame.
function Riders.Warm(rider: TRider, names: { string })
	for _, name in names do
		trackOf(rider, name)
	end
end

-- Plays the clip `name` (podClips) from `from` seconds into it, taking over from the one playing. Asked again for the
-- clip it is on, it leaves it be.
function Riders.Play(rider: TRider, name: string, from: number?)
	if rider.Clip == name then return end
	local clip = podClips.CLIPS[name]
	local track = trackOf(rider, name)
	if not clip or not track then return end

	local before = rider.Track
	-- The first clip is the pose it appears in: no fade from standing at rest.
	local fade = if before then Tune.FADE else 0
	if before then before:Stop(fade) end
	track:Play(fade, 1, 1)
	if from and from > 0 then track.TimePosition = math.min(from, math.max(clip.Seconds - Tune.HOLD_BEFORE_END, 0)) end
	rider.Clip = name
	rider.Track = track
	rider.ClipAt = os.clock() - (from or 0)
	rider.NextStep = 1
end

-- The clip's feet that came down by `since` seconds into it, each heard once.
local function stepFeet(rider: TRider, clip: podClips.TClip, since: number)
	local steps = clip.Steps
	local nextStep = steps[rider.NextStep]
	while nextStep and nextStep.At <= since do
		rider.NextStep += 1
		if since - nextStep.At < Tune.STEP_LATE then
			FootstepsController.StepOn(rider.Puppet, nextStep.Foot, if nextStep.OnPod then POD_FLOOR else nil)
		end
		nextStep = steps[rider.NextStep]
	end
end

-- One frame of it: its root in its seat (`seat`: PodCore.SeatRoot of its pod as it is drawn now), and a clip that
-- does not loop held on its last pose.
function Riders.Step(rider: TRider, seat: CFrame)
	if rider.Gun then keepOneGrip(rider) end
	if seat ~= rider.Seat then
		rider.Seat = seat
		rider.Root.CFrame = seat
	end
	local track = rider.Track
	local clip = if rider.Clip then podClips.CLIPS[rider.Clip] else nil
	if not track or not clip or clip.IsLooped or track.Length <= 0 then return end
	local since = os.clock() - rider.ClipAt
	stepFeet(rider, clip, since)
	if rider.Clip == Tune.DRAW_CLIP and since >= clip.Seconds - Tune.DRAW_BEFORE_END then draw(rider) end

	-- On its own clock: an animation that arrived late is caught up, never played from its start behind its beat.
	local last = clip.Seconds - Tune.HOLD_BEFORE_END
	local wanted = math.min(since, last)
	if wanted >= last then
		if track.Speed ~= 0 then
			track.TimePosition = last
			track:AdjustSpeed(0)
		end
	elseif math.abs(track.TimePosition - wanted) > Tune.DRIFT then
		track.TimePosition = wanted
	end
end

-- Whether the clip playing (one that does not loop) has reached its end.
function Riders.IsDone(rider: TRider): boolean
	local clip = if rider.Clip then podClips.CLIPS[rider.Clip] else nil
	if not clip or clip.IsLooped then return false end
	return os.clock() - rider.ClipAt >= clip.Seconds - Tune.HOLD_BEFORE_END
end

return Riders
