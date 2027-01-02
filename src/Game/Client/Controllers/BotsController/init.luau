-- The party's bots as this client draws them (BotsService): each comes down in a pod of its own as the run begins, gets up
-- out of it as a player does (podClips), takes up its gun and goes with the squad where the server says (allyWalk), firing,
-- arming itself anew, casting (it is a character of the wire's to whatever draws an ability: BotsCore.INSTANCE_ID) and
-- playing emotes with the players (EmotesController). Out of the picture while a scene has the HUD out.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local jecs = require(ReplicatedStorage.Packages.jecs)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local EnemiesController = require(script.Parent.EnemiesController)
-- Through PlayerScripts, the copy that runs (see HudController).
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local EmotesController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EmotesController)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local allyWalk = require(script.Parent.Parent.Utils.allyWalk)
local bravoSquad = require(script.Parent.Parent.Utils.bravoSquad)
local dropPodShow = require(script.Parent.Parent.Utils.dropPodShow)
local botBody = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.botBody)
local bravoFace = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.bravoFace)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local fxLater = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxLater)
local gunFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.gunFx)
local hiddenBodies = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.hiddenBodies)
local BotsCore = require(ReplicatedStorage.GlobalShared.Core.BotsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local WorldRef = require(ReplicatedStorage.GlobalShared.ECS.References.WorldRef)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local podClips = require(ReplicatedStorage.GlobalShared.Utils.podClips)

local ServerNetworkBots = NetworkMeta.Server.Bots

local UP = Vector3.yAxis
-- Out of sight, far under the map (moved there, never faded: a skinned body's Transparency is rebuilt every write).
local AWAY = Vector3.new(0, -600, 0)

local Tune = table.freeze({
	-- After its pod's touchdown it opens, and its rider gets up once the ramp is down: the arrival's own beats
	-- (PodController/Timeline), which BotsService has too.
	OPEN_AFTER = 1.05,
	OUT_AFTER = 1.6,
	-- Its rider out, the pod shuts and goes this long after.
	SHUT_AFTER = 0.05,
	LIFT_AFTER = 0.4,
	CATCH_UP = 0.4,
	CHEST = 2.4,
	FADE = 0.2,
	-- A recruit's face, sat in their pod and in the fight (the four have their own there).
	MOOD_RIDE = "Determined",
	MOOD_FIGHT = "Aim",
})

type TBot = {
	Index: number,
	Name: string,
	Recruit: number,
	Class: number,
	GunId: number,
	-- As bravoSquad fires one; nil until its body is made.
	Trooper: bravoSquad.TTrooper?,
	Walk: allyWalk.TWalk?,
	Entity: jecs.Entity<any>?,
	-- The server's last word of where it stands.
	At: Vector3?,
	Yaw: number,
	-- Its pod, where it stands and lands (this clock); nil once it has gone, or for one who came in later.
	Pod: dropPodShow.TPod?,
	PodAt: CFrame,
	LandAt: number,
	Tracks: { [string]: AnimationTrack },
	Clip: string?,
}

local BotsController = {}

local bots: { [number]: TBot } = {}
-- Each time the bots are told anew: a body still being fetched for the ones before is thrown away as it comes.
local setNumber = 0
local clock = 0
local later: fxLater.TCalls = {}
local random = Random.new()
local isHidden = false
local folder: Folder? = nil

local function folderOf(): Folder
	local found = folder
	if found then return found end
	local made = Instance.new("Folder")
	made.Name = "Bots"
	made.Parent = Workspace
	folder = made
	return made
end

local function drop(bot: TBot)
	EmotesController.SetBot(bot.Index, nil)
	WorldRef:Unlist(BotsCore.INSTANCE_ID + bot.Index)
	local entity = bot.Entity
	if entity and World:contains(entity) then World:delete(entity) end
	if bot.Pod then dropPodShow.Destroy(bot.Pod) end
	local trooper = bot.Trooper
	if not trooper then return end
	if hiddenBodies.Is(trooper.Model) then hiddenBodies.Show(trooper.Model) end
	trooper.Model:Destroy()
end

local function clear()
	setNumber += 1
	for _, bot in bots do
		drop(bot)
	end
	table.clear(bots)
	table.clear(later)
end

-- Its gun in its hands, drawn up from where they hang.
local function arm(bot: TBot)
	local trooper = bot.Trooper
	local data = DataCore.Weapons.ById[bot.GunId]
	if not trooper or not data then return end
	local gun = bravoSquad.Arm(trooper.Model, bot.GunId)
	botBody.Quiet(trooper.Model)
	local handle = if gun then gun:FindFirstChild("Handle") else nil
	local muzzle = if handle then handle:FindFirstChild("Muzzle") else nil
	trooper.Gun = gun
	trooper.Muzzle = if muzzle and muzzle:IsA("Attachment") then muzzle else nil
	trooper.Data = data
	trooper.Kit = gunFx.KitFor(data)
	BodyPoseController.DrawFromHands(trooper.Model)
	-- Given while a scene has the bots out of the picture: out of it too.
	if isHidden then hiddenBodies.Hide(trooper.Model) end
end

-- On its feet at `feet`, armed.
local function stand(bot: TBot, trooper: bravoSquad.TTrooper, feet: Vector3, yaw: number)
	for _, track in bot.Tracks do
		track:Stop(0)
	end
	table.clear(bot.Tracks)
	bot.Clip = nil
	bot.Walk = allyWalk.New(trooper.Model, feet, yaw, clock)
	bravoSquad.Place(trooper, allyWalk.Frame(bot.Walk :: allyWalk.TWalk))
	arm(bot)
	local own = BotsCore.OURS[bot.Recruit]
	if own then bravoFace.SetMood(own.Face, own.Mood or Tune.MOOD_FIGHT) end
	-- Nobody has a name over their head in a run: what it holds out says whose it is, and that it is a bot.
	EmotesController.SetBot(bot.Index, trooper.Model, `{bot.Name} ({BotsCore.TAG})`)
end

-- Its pod and, once its body is here, the ride down in it and the way out: then it is on its feet.
local function stepRide(bot: TBot, dt: number)
	local pod, trooper = bot.Pod, bot.Trooper
	if pod then
		dropPodShow.Step(pod, clock, dt)
		if pod.IsGone then
			dropPodShow.Destroy(pod)
			bot.Pod = nil
		end
	end
	if not trooper or bot.Walk then return end

	local since = clock - bot.LandAt
	local outAt = Tune.OUT_AFTER + podClips.CLIPS.GetOut.Seconds
	if since >= outAt then
		-- One who came in later, or whose body did, stands where the server has it.
		local foot = PodCore.FootRoot(bot.PodAt)
		local look = foot.LookVector
		local isLate = bot.At ~= nil and since > outAt + 0.5
		local feet = if isLate then bot.At :: Vector3 else foot.Position - UP * PodCore.ROOT_HEIGHT
		if not isLate and bot.LandAt == -math.huge then return end
		stand(bot, trooper, feet, if isLate then bot.Yaw else math.atan2(look.X, look.Z))
		return
	end
	local isSeen = pod ~= nil and pod.IsShown
	local seat = PodCore.SeatRoot(if pod and since < Tune.OUT_AFTER then pod.Frame else bot.PodAt)
	trooper.Root.CFrame = if isSeen then seat else seat + AWAY
	local model = trooper.Model
	if since < 0 then
		botBody.Play(bot, model, "Ride", Tune.FADE)
	elseif since < podClips.CLIPS.Impact.Seconds then
		botBody.Play(bot, model, "Impact", Tune.FADE, since)
	elseif since < Tune.OUT_AFTER then
		botBody.Play(bot, model, "Seat", Tune.FADE)
	else
		botBody.Play(bot, model, "GetOut", Tune.FADE, since - Tune.OUT_AFTER)
	end
end

local function loadBody(bot: TBot, userId: number, ofSet: number)
	local model = botBody.LoadAsync(userId, bot.Recruit)
	if not model then return end
	if setNumber ~= ofSet then
		model:Destroy()
		return
	end
	local root = model.PrimaryPart :: BasePart
	root.CFrame = CFrame.new(AWAY)
	model.Parent = folderOf()
	botBody.Dress(model, bot.Recruit, bot.Class)
	BodyPoseController.Adopt(model, true)
	BodyPoseController.Ahead(model, true)
	bot.Trooper = {
		Index = bot.Index,
		Model = model,
		Root = root,
		Gun = nil,
		Muzzle = nil,
		Data = DataCore.Weapons.ById[bot.GunId],
		Kit = "",
		NextShot = 0,
	}
	local own = BotsCore.OURS[bot.Recruit]
	if own then bravoFace.SetMood(own.Face, Tune.MOOD_RIDE) end

	-- A character of the wire's, so an ability it casts is drawn from its body (AbilityController/Cues.ModelOf). Never
	-- tagged one: it is nobody's to aim at, count or frame.
	local entity = World:entity()
	World:set(entity, Components.Model, model)
	World:set(entity, Components.HumanoidRootPart, root)
	WorldRef:List(BotsCore.INSTANCE_ID + bot.Index, entity)
	bot.Entity = entity
end

ServerNetworkBots.Set.On(function(list, landsIn: number)
	clear()
	for index, told in list do
		local at = told.Pod
		local podAt = PodCore.Frame(Vector3.new(at.x, at.y, at.z), told.Yaw)
		local isLanding = landsIn > 0
		local landAt = if isLanding then clock + landsIn else -math.huge
		local pod = if isLanding then dropPodShow.New(podAt, landAt, told.Name) else nil
		if pod then
			local outAt = landAt + Tune.OUT_AFTER + podClips.CLIPS.GetOut.Seconds
			dropPodShow.Open(pod, landAt + Tune.OPEN_AFTER)
			dropPodShow.Shut(pod, outAt + Tune.SHUT_AFTER)
			dropPodShow.Lift(pod, outAt + Tune.LIFT_AFTER)
		end
		local bot: TBot = {
			Index = index,
			Name = told.Name,
			Recruit = told.Recruit,
			Class = told.Class,
			GunId = told.Gun,
			Trooper = nil,
			Walk = nil,
			Entity = nil,
			At = nil,
			Yaw = 0,
			Pod = pod,
			PodAt = podAt,
			LandAt = landAt,
			Tracks = {},
			Clip = nil,
		}
		bots[index] = bot
		task.spawn(loadBody, bot, told.UserId, setNumber)
	end
end)

ServerNetworkBots.Moves.On(function(who: { number }, feet, yaws: { number })
	for i, index in who do
		local bot = bots[index]
		if not bot then continue end
		local at = feet[i]
		bot.At = Vector3.new(at.x, at.y, at.z)
		bot.Yaw = yaws[i] / 256 * 2 * math.pi
		if bot.Walk then allyWalk.Told(bot.Walk, bot.At :: Vector3, bot.Yaw, clock) end
	end
end)

ServerNetworkBots.Shots.On(function(index: number, instanceId: number, rounds: number)
	local bot = bots[index]
	local trooper = if bot then bot.Trooper else nil
	if not bot or not trooper or not bot.Walk then return end
	local every = bravoSquad.Every(trooper)
	for round = 1, rounds do
		fxLater.Add(later, clock + every * (round - 1), function()
			local target = EnemiesController.GetPosition(instanceId)
			if not target or bots[index] ~= bot or isHidden then return end
			bravoSquad.Fire(trooper, target + UP * Tune.CHEST, true, random)
		end)
	end
end)

ServerNetworkBots.Armed.On(function(index: number, gunId: number)
	local bot = bots[index]
	if not bot then return end
	bot.GunId = gunId
	if bot.Walk then arm(bot) end
end)

-- A scene has the HUD out: the bots are out of the picture with it, as its players' bodies are.
local function setHidden(isOut: boolean)
	isHidden = isOut
	for _, bot in bots do
		local trooper = bot.Trooper
		if not trooper then continue end
		local isIn = hiddenBodies.Is(trooper.Model)
		if isOut and not isIn then
			hiddenBodies.Hide(trooper.Model)
		elseif not isOut and isIn then
			hiddenBodies.Show(trooper.Model)
		end
	end
end

-- Before the Animator: a body put on its feet lets its clip go and is moved in one frame.
local function step(realDt: number)
	if next(bots) == nil then return end
	local dt = if TimeCore.IsPaused then 0 else math.min(realDt, Tune.CATCH_UP) * TimeCore.TimeScale
	clock += dt
	fxLater.Step(later, clock)
	-- Every frame while a scene plays: a body that stands up meanwhile is hidden too.
	local isOut = UiFade.IsHidden()
	if isOut or isHidden then setHidden(isOut) end
	local hasFace = false
	for _, bot in bots do
		if bot.Recruit > 0 then hasFace = true end
		local walk, trooper = bot.Walk, bot.Trooper
		if bot.Pod or not walk then stepRide(bot, dt) end
		if not walk or not trooper then continue end
		if allyWalk.Step(walk, clock, dt) then bravoSquad.Place(trooper, allyWalk.Frame(walk)) end
	end
	if hasFace then bravoFace.Step() end
end

local function swing()
	for index, bot in bots do
		if bot.Walk and not EmotesController.OfBot(index) then allyWalk.Swing(bot.Walk) end
	end
end

BotsController.OnStart = function()
	RunService.PreAnimation:Connect(frameLabel("Bots", step))
	RunService.PreSimulation:Connect(frameLabel("BotsLegs", swing))
end

return Ignis.Register(BotsController)
