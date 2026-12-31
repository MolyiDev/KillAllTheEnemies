-- The Crystal Siege (EventsService/Kinds/Siege) on this client: the server's word handed to Utils/siegeShow, which
-- draws it, and the turret this player mans. A turret's prompt held through asks for it; once the server names this
-- player its gunner the body is held at its seat (put back there each step: the server reads where it stands), the
-- view locked over the gun, up and to its right (in first person too: CameraController.Seat), its own gun hidden and quiet (WeaponController.IsMounted), both
-- hands on the turret's grips (BodyPoseController.GripOf, for every gunner on every client), and the trigger and
-- crosshair drive the turret: drawn at once here, sent to the server about fifteen times a second (Siege.SiegeAim). A
-- jump gets off. Bar is what the HUD's siege panel draws. Its screen mark (EdgeMarkController) shows the crystal to a
-- player manning no turret while it is far or out of view, jolted at each tenth of its health lost; so do arrows on the
-- floor, to its turrets, until they are by them (goalGuide).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local CoinsController = require(script.Parent.Parent.Parent.CoinsController)
local EdgeMarkController = require(script.Parent.Parent.Parent.EdgeMarkController)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local DamageNumbersController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.DamageNumbersController)
local PromptController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.PromptController)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)
local siegeShow = require(script.Parent.Parent.Parent.Parent.Utils.siegeShow)
local goalGuide = require(script.Parent.Parent.Parent.Parent.Utils.goalGuide)
local bodyFit = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.bodyFit)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local wornLooks = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wornLooks)
local SiegeCore = require(ReplicatedStorage.Shared.Core.SiegeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local ServerNetworkEvents = Network.Server.Events
local ClientNetworkSiege = Network.Client.Siege
local LocalPlayer = Players.LocalPlayer

local Tune = table.freeze({
	-- The aim is sent this often while a turret is manned.
	AIM_SECONDS = 1 / 15,
	-- A shot's kick on the view, degrees, on its recoil spring; a shake under it.
	KICK_DEG = 0.32,
	KICK_SIDE = 0.35,
	RECOIL_FREQUENCY = 20,
	RECOIL_DAMPING = 0.55,
	RECOIL_ROLL = 0.2,
	SHOT_SHAKE = 0.12,
	SHOT_SHAKE_ROUGHNESS = 0.5,
	SHOT_SHAKE_SECONDS = 0.08,
	-- How far the crosshair's ray looks for the arena.
	AIM_REACH = 400,
	-- The gunner's view (in third person always, as a stationary turret is in Halo: the body is what the cosmetics are
	-- for) turns round VIEW_UP over the gunner's root, VIEW_OFFSET right and up of that, VIEW_DISTANCE behind, never
	-- within VIEW_CLEAR of the crystal's line (its plinth reaches 7.35, its shards 7.2 and their size) nor under
	-- VIEW_FLOOR over its floor: the turrets stand far enough out (SiegeCore's GUN_RADIUS) for it to stay clear. High
	-- enough that the crosshair stands over the gun looking down at the rush (the user, 2026-12-12: at 2.5 it sat on the
	-- gun). Filmed: Assets/models/Events/CrystalSiege/preview_gunner.py, preview/gunner_view_up/compare_up.png.
	VIEW_UP = 4,
	VIEW_OFFSET = Vector3.new(3, 2, 0),
	VIEW_DISTANCE = 11,
	VIEW_CLEAR = 8.5,
	VIEW_FLOOR = 1.5,
	-- Prompt names drawn in the house look: one a turret, up to the server's most.
	MOST_TURRETS = 8,
	-- Its screen mark shows on screen only this many studs or more off the camera's focus (its turrets stand 24 out),
	-- pointing over the crystal's heart (where it falls, until it is drawn).
	MARK_FROM = 45,
	MARK_UP = 6,
	-- About how far the plinth's floor is under the point marked.
	MARK_HEIGHT = 18,
})

-- Its screen mark's key.
local MARK_KEY = "CrystalSiege"

local Siege = {}

-- (as it starts falling, or a player comes in on it): the HUD's panel.
Siege.OnStarted = Signal.new()
-- (outcome (EOutcome), this player's step, Gold and Gems), as it ends.
Siege.OnEnded = Signal.new()
Siege.EOutcome = siegeShow.EOutcome
Siege.Bar = siegeShow.Bar

local lastFrameAt = os.clock()
local random = Random.new()
local aimAccumulator = 0
local wasFiring = false
-- What mounting changed, to give back as it gets off: the shoulder lock as it was, and the parts of the gun it hid.
local wasLocked = false
local hiddenGuns: { [Player]: { [BasePart]: true } } = {}
-- The crystal's health last frame, in tenths: each tenth lost jolts its mark (it is bitten all the time; a jolt a bite
-- would only shake it).
local lastTenths = 10
local seatConnection: RBXScriptConnection? = nil
-- The flat way the gunner's view last looked (its seat is worked out along it).
local seatWay = -Vector3.zAxis

local Context = siegeShow.Context
Context.Shake = CameraController.Shake
Context.Punch = fovPunch.Punch
Context.Word = DamageNumbersController.ShowWord
Context.Gold = DamageNumbersController.ShowGold
Context.Gems = DamageNumbersController.ShowGems
Context.Throw = function(from: Vector3, amount: number, isGem: boolean, taker: Player)
	CoinsController.Throw(from, amount, isGem, "Fountain", taker)
end
Context.IsSelf = function(player: Player): boolean
	return player == LocalPlayer
end
Context.RootOf = function(): BasePart?
	local entity = getCharacterEntityFromPlayer(LocalPlayer)
	return if entity then World:get(entity, Components.HumanoidRootPart) else nil
end
Context.Shot = function(muzzle: Attachment, to: Vector3, isOwn: boolean)
	WeaponController.ShowShot(SiegeCore.GUN, muzzle, to, nil, not isOwn)
end
Context.Kick = function()
	CameraController.SetRecoilSpring(Tune.RECOIL_FREQUENCY, Tune.RECOIL_DAMPING, Tune.RECOIL_ROLL)
	local impulse = Tune.KICK_DEG / CameraController.RecoilPeakPerImpulse(Tune.RECOIL_FREQUENCY, Tune.RECOIL_DAMPING)
	CameraController.AddRecoil(impulse, impulse * Tune.KICK_SIDE * random:NextNumber(-1, 1))
	CameraController.Shake(Tune.SHOT_SHAKE, Tune.SHOT_SHAKE_ROUGHNESS, Tune.SHOT_SHAKE_SECONDS)
end
Context.Mount = function(index: number)
	if siegeShow.MountedIndex ~= 0 or not siegeShow.IsStanding() then return end
	ClientNetworkSiege.SiegeMount.Fire(index)
end

-- How far the gunner's view may go along `back` from `point`, at most `distance`, before it is within VIEW_CLEAR of the
-- line of the crystal standing at `at` (flat) or under VIEW_FLOOR over its floor.
local function clearOfCrystal(at: Vector3, point: Vector3, back: Vector3, distance: number): number
	if back.Y < -1e-3 then distance = math.min(distance, (point.Y - at.Y - Tune.VIEW_FLOOR) / -back.Y) end
	local px, pz = point.X - at.X, point.Z - at.Z
	local a = back.X * back.X + back.Z * back.Z
	local b = 2 * (px * back.X + pz * back.Z)
	local c = px * px + pz * pz - Tune.VIEW_CLEAR * Tune.VIEW_CLEAR
	if c <= 0 then return 0 end
	local disc = b * b - 4 * a * c
	if a < 1e-6 or disc < 0 then return math.max(distance, 0) end
	local enters = (-b - math.sqrt(disc)) / (2 * a)
	return math.max(if enters < 0 then distance else math.min(distance, enters), 0)
end

-- The root of `player`'s body, nil while it is not loaded.
local function rootOf(player: Player): BasePart?
	local entity = getCharacterEntityFromPlayer(player)
	return if entity then World:get(entity, Components.HumanoidRootPart) else nil
end

-- `player`'s held gun hidden while they man a turret (its look drawn outside the character: wornLooks). Asked every
-- frame: first person shows it again as the view pulls back off it (ViewmodelController), and an upgrade brings another.
local function hideGun(player: Player)
	local character = player.Character
	local tool = if character then character:FindFirstChildOfClass("Tool") else nil
	if not tool then return end
	local parts = hiddenGuns[player]
	for _, item in wornLooks.ToolDescendants(tool) do
		if not item:IsA("BasePart") or item.LocalTransparencyModifier == 1 then continue end
		item.LocalTransparencyModifier = 1
		parts[item] = true
	end
end

-- The gun of one who got off given back.
local function showGun(player: Player)
	for part in hiddenGuns[player] do
		part.LocalTransparencyModifier = 0
	end
	hiddenGuns[player] = nil
end

-- This player's body held at its turret's seat, still: put back there before the physics step and again before it is
-- drawn (a body standing still sends the server where it stands).
local function holdSeat()
	local seat = siegeShow.SeatOf(siegeShow.MountedIndex)
	local root = rootOf(LocalPlayer)
	if not seat or not root then return end
	local lift = (SiegeCore.Tune.ROOT_HEIGHT * bodyFit.Of(root)) - SiegeCore.Tune.ROOT_HEIGHT
	root.CFrame = seat + Vector3.yAxis * lift
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
end

local function mount(index: number)
	if siegeShow.MountedIndex == index then return end
	siegeShow.MountedIndex = index
	siegeShow.Bar.IsMounted = true
	WeaponController.IsMounted = true
	wasLocked = CameraController.IsLocked
	CameraController.IsLocked = true
	local seat, at = siegeShow.SeatAlong(index, seatWay)
	local root = rootOf(LocalPlayer)
	if seat and at and root then
		-- A bigger body sits higher (holdSeat's lift).
		local up = Vector3.yAxis * (SiegeCore.Tune.ROOT_HEIGHT * (bodyFit.Of(root) - 1) + Tune.VIEW_UP)
		CameraController.Seat({
			Focus = function(look: Vector3): Vector3
				local flat = Vector3.new(look.X, 0, look.Z)
				if flat.Magnitude > 1e-3 then seatWay = flat.Unit end
				local along = siegeShow.SeatAlong(index, seatWay)
				return (if along then along.Position else root.Position) + up
			end,
			Offset = Tune.VIEW_OFFSET,
			Distance = Tune.VIEW_DISTANCE,
			Clear = function(point: Vector3, back: Vector3, distance: number): number
				return clearOfCrystal(at, point, back, distance)
			end,
		})
	end
	if not seatConnection then
		seatConnection = RunService.PreSimulation:Connect(frameLabel("EventsController.Kinds.Siege", holdSeat))
	end
	holdSeat()
end

local function dismount()
	if siegeShow.MountedIndex == 0 then return end
	siegeShow.MountedIndex = 0
	siegeShow.Bar.IsMounted = false
	WeaponController.IsMounted = false
	CameraController.IsLocked = wasLocked
	CameraController.Seat(nil)
	-- Now, not at the server's word: back in first person by then, it would show over the view's own gun.
	if hiddenGuns[LocalPlayer] then showGun(LocalPlayer) end
	wasFiring = false
	local connection = seatConnection
	seatConnection = nil
	if connection then connection:Disconnect() end
end

-- Where the crosshair is: the point on the body it is on, or where its ray meets the arena.
local function aimPoint(): Vector3
	local onBody = WeaponController.AimOnBody
	if onBody then return onBody end
	local origin, direction = WeaponController.PointerRay()
	local hit = sightCast(origin, direction * Tune.AIM_REACH)
	return if hit then hit.Position else origin + direction * Tune.AIM_REACH * 0.5
end

-- The arrows end GOAL_PAST studs out past its turrets, and its beat runs out to them.
local GOAL_PAST = 3
local goal = goalGuide.New({
	Priority = goalGuide.EPriority.Event,
	Until = "Near",
	IsWanted = function(): boolean
		return not siegeShow.Bar.IsMounted
	end,
})

-- The crystal's mark: shown to a player manning no turret, while it is far or out of view.
local function addMark(at: Vector3)
	local up = Vector3.yAxis * Tune.MARK_UP
	lastTenths = math.ceil(siegeShow.Bar.Health * 10)
	EdgeMarkController.Add(MARK_KEY, {
		Picture = EIcons.SiegeCrystal,
		Accent = SiegeCore.COLOR,
		ShowFrom = Tune.MARK_FROM,
		Height = Tune.MARK_HEIGHT,
		Where = function(): Vector3
			return (siegeShow.Heart() or at) + up
		end,
		IsWanted = function(): boolean
			return not siegeShow.Bar.IsMounted
		end,
	})
end

ServerNetworkEvents.SiegeFalling.On(function(at: Vector3, yaw: number, count: number, seconds: number)
	dismount()
	siegeShow.Falling(at, yaw, count, seconds)
	addMark(at)
	goalGuide.Expect(goal, MARK_KEY, at)
	Siege.OnStarted:Fire()
end)

ServerNetworkEvents.SiegeLanded.On(
	function(at: Vector3, yaw: number, count: number, left: number, health: number, isShown: boolean)
		local isNew = siegeShow.Landed(at, yaw, count, left, health, isShown)
		local out = SiegeCore.Tune.GUN_RADIUS
		goalGuide.Stand(goal, MARK_KEY, at, out + GOAL_PAST, out, at + Vector3.yAxis * Tune.MARK_UP)
		if not isNew then return end
		addMark(at)
		Siege.OnStarted:Fire()
	end
)

ServerNetworkEvents.SiegeGunners.On(function(players: { Player }, indices: { number })
	siegeShow.Gunners(players, indices)
	-- One who has just left is a gap in the list (blink/postprocess.py), where a table.find would stop.
	local gunOf: { [Player]: number } = {}
	for i, player in players do
		gunOf[player] = indices[i]
	end
	local own = gunOf[LocalPlayer]
	if own then
		mount(own)
	else
		dismount()
	end
	for player in hiddenGuns do
		if not gunOf[player] then showGun(player) end
	end
	for player in gunOf do
		if not hiddenGuns[player] then hiddenGuns[player] = {} end
	end
end)

ServerNetworkEvents.SiegeAims.On(siegeShow.Aims)

ServerNetworkEvents.SiegeShots.On(siegeShow.Shots)

ServerNetworkEvents.SiegeSouls.On(siegeShow.Souls)

ServerNetworkEvents.SiegeProgress.On(siegeShow.Progress)

ServerNetworkEvents.SiegeEnded.On(
	function(
		outcome: number,
		step: number,
		gold: number,
		gems: number,
		players: { Player },
		steps: { number },
		turrets: { number }
	)
		dismount()
		for player in hiddenGuns do
			showGun(player)
		end
		siegeShow.Ended(outcome, step, gold, gems, players, steps, turrets)
		local EOutcome = siegeShow.EOutcome
		EdgeMarkController.End(
			MARK_KEY,
			if outcome == EOutcome.Done then "Done" elseif outcome == EOutcome.Broken then "Lost" else "Gone"
		)
		goalGuide.Drop(goal, MARK_KEY, false)
		Siege.OnEnded:Fire(outcome, step + 1, gold, gems)
	end
)

-- A jump gets off the turret (the server lets it go; this client at once).
UserInputService.JumpRequest:Connect(function()
	if siegeShow.MountedIndex == 0 then return end
	ClientNetworkSiege.SiegeMount.Fire(0)
	dismount()
end)

-- Every gunner's hands on their turret's grips, on every client.
BodyPoseController.GripOf = function(model: Model): (Vector3?, Vector3?, Vector3?)
	if not siegeShow.Bar.IsUp then return nil, nil, nil end
	local player = Players:GetPlayerFromCharacter(model)
	if not player then return nil, nil, nil end
	return siegeShow.GripsOf(player)
end

for index = 1, Tune.MOST_TURRETS do
	PromptController.Draw(`SiegeTurret{index}`, EIcons.Rifle, siegeShow.PROMPT_PLACEMENT)
end

-- Once a frame from EventsController's step (PreRender).
function Siege.Step()
	local now = os.clock()
	local dt = now - lastFrameAt
	lastFrameAt = now
	if siegeShow.MountedIndex ~= 0 then
		local root = rootOf(LocalPlayer)
		if not root or not siegeShow.IsStanding() then
			dismount()
		else
			holdSeat()
			-- The phone's fire lock fires the turret as it does the gun: its target is set only with a body in sight,
			-- so it holds over an empty field.
			local autoTarget = WeaponController.AutoTarget
			local isFiring = autoTarget ~= nil or WeaponController.IsTriggerHeld()
			local aim = siegeShow.Own(autoTarget or aimPoint(), isFiring)
			aimAccumulator += dt
			if aimAccumulator >= Tune.AIM_SECONDS or isFiring ~= wasFiring then
				aimAccumulator = 0
				wasFiring = isFiring
				ClientNetworkSiege.SiegeAim.Fire(aim, isFiring)
			end
		end
	end
	for player in hiddenGuns do
		hideGun(player)
	end
	siegeShow.Step(dt)
	local tenths = math.ceil(siegeShow.Bar.Health * 10)
	if tenths < lastTenths then EdgeMarkController.Hit(MARK_KEY) end
	lastTenths = tenths
end

return Siege
