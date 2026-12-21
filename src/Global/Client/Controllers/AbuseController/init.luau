-- Admin abuse on this client, in both places (AbuseService starts and ends it, AbuseCore says what there is): a banner
-- saying what was set loose and by whom, and each thing drawn by its own effect. Decides nothing.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local AbuseBanner = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.AbuseBanner)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local bodyPull = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.bodyPull)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local screenTop = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.screenTop)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local AbuseCore = require(ReplicatedStorage.GlobalShared.Core.AbuseCore)
local AdminCore = require(ReplicatedStorage.GlobalShared.Core.AdminCore)
local Bodies = require(script.Bodies)
local Disco = require(script.Disco)
local Moon = require(script.Moon)
local Rain = require(script.Rain)
local Types = require(script.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)

local ServerNetworkAbuse = NetworkMeta.Server.Abuse
local LocalPlayer = Players.LocalPlayer
local Palette = Theme.Palette
local create = vide.create
local source = vide.source

local AbuseController = {}

local Tune = table.freeze({
	-- Over the HUD, under the admin panel (14), whose owner is the one who pressed.
	DISPLAY_ORDER = 13,
	DESIGN = Vector2.new(1920, 1080),
	BANNER_SECONDS = 3.6,
	-- An announcement stays long enough to be read.
	SPEECH_SECONDS = 3.5,
	SPEECH_PER_LETTER = 0.06,
	MOST_QUEUED = 4,
})

local EFFECTS: { [string]: Types.TEffect } = {
	Disco = Disco,
	Moon = Moon,
	GemRain = Rain.New("Gem"),
	GoldRain = Rain.New("Coin"),
	Giant = Bodies.Size(AbuseCore.GIANT_SIZE),
	Tiny = Bodies.Size(AbuseCore.TINY_SIZE),
	Speed = Bodies.Speed(),
	Power = Bodies.Power(),
}

-- Each kind's picture and colour on the banner.
local LOOKS: { [string]: { Icon: string, Accent: Color3 } } = table.freeze({
	Disco = { Icon = EIcons.DiscoBall, Accent = Palette.Pink },
	Moon = { Icon = EIcons.SpaceHelmet, Accent = Palette.Violet },
	GemRain = { Icon = EIcons.GemRain, Accent = Color3.fromRGB(80, 205, 255) },
	GoldRain = { Icon = EIcons.GoldRain, Accent = Palette.Gold },
	Giant = { Icon = EIcons.GiantMushroom, Accent = Theme.Rarities.Mythic.Accent },
	Tiny = { Icon = EIcons.TinyMushroom, Accent = Color3.fromRGB(58, 140, 255) },
	Speed = { Icon = EIcons.UpgradeSpeed, Accent = Palette.Green },
	Power = { Icon = EIcons.UltimateBurst, Accent = Palette.Gold },
	Launch = { Icon = EIcons.Rocket, Accent = Palette.Gold },
})

-- What is on, by AbuseCore's id: whose it is, for one that is personal.
local running: { [number]: { Players: { Player } } } = {}
-- The effects still stepping, some of them on their way out.
local stepping: { [string]: Types.TEffect } = {}
local stepConnection: RBXScriptConnection? = nil

local now = source(0)
local banner = source(nil :: AbuseBanner.TBanner?)
local shownAt = source(-math.huge)
local scale = source(1)
local stir = UiClock.Motion(now)
local queue: { AbuseBanner.TBanner } = {}
local isShowing = false

-- ============================== The banner ==============================

local function showNext()
	local nextBanner = table.remove(queue, 1)
	if not nextBanner then
		isShowing = false
		banner(nil)
		return
	end
	isShowing = true
	local at = UiClock.Now()
	vide.batch(function()
		now(at)
		shownAt(at)
		banner(nextBanner)
	end)
	stir(at + nextBanner.Seconds)
	if nextBanner.IsSpeech then
		uiSounds.Play("Deal")
	else
		uiSounds.Reveal("Legendary")
	end
	-- On the UI's own clock, which stands still through a freeze.
	UiClock.Wake(function(clock: number): boolean
		if clock < at + nextBanner.Seconds then return true end
		showNext()
		return false
	end)
end

local function announce(nextBanner: AbuseBanner.TBanner)
	if #queue >= Tune.MOST_QUEUED then return end
	table.insert(queue, nextBanner)
	if not isShowing then showNext() end
end

-- ============================== The effects ==============================

local function step(dt: number)
	local clock = os.clock()
	for name, effect in stepping do
		if not effect.Step(clock, dt) then stepping[name] = nil end
	end
	if next(stepping) or not stepConnection then return end
	stepConnection:Disconnect()
	stepConnection = nil
end

local function run(name: string)
	stepping[name] = EFFECTS[name]
	if stepConnection then return end
	stepConnection = RunService.PreRender:Connect(frameLabel("AbuseController", step))
end

local function stop(kindId: number)
	local kind = AbuseCore.ById[kindId]
	if not kind or not running[kindId] then return end
	running[kindId] = nil
	EFFECTS[kind.Name].Stop()
	run(kind.Name)
end

local function playersOf(userIds: { number }): { Player }
	local players = {}
	for _, userId in userIds do
		local player = Players:GetPlayerByUserId(userId)
		if player then table.insert(players, player) end
	end

	return players
end

-- The lobby has no TimeController: while any of them is pulled the walk, the jump and the fall are written here, and put
-- back once none is. A body somebody else holds still (a walk of 0: a screen, a pad) is theirs until they let it go.
-- Returns whether there is more to do.
local isHeld = false
local function pullLobby(): boolean
	local isPulled = bodyPull.Walk ~= 1 or bodyPull.Gravity ~= 1
	local character = LocalPlayer.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not humanoid then return isPulled end

	local jump = StarterPlayer.CharacterJumpHeight / bodyPull.Gravity
	if humanoid.JumpHeight ~= jump then humanoid.JumpHeight = jump end
	local walk = StarterPlayer.CharacterWalkSpeed * bodyPull.Walk
	if humanoid.WalkSpeed == 0 and not isHeld then return isPulled or walk ~= 0 end
	if humanoid.WalkSpeed ~= walk then humanoid.WalkSpeed = walk end
	isHeld = walk == 0

	return isPulled
end

AbuseController.OnStart = function()
	local function updateScale()
		local viewport = Workspace.CurrentCamera.ViewportSize
		scale(math.max(math.min(viewport.Y / Tune.DESIGN.Y, viewport.X / Tune.DESIGN.X), 0.01))
	end
	updateScale()
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)

	vide.mount(function()
		return create("ScreenGui")({
			Name = "Abuse",
			ResetOnSpawn = false,
			ScreenInsets = Enum.ScreenInsets.None,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = Tune.DISPLAY_ORDER,
			Enabled = function()
				return banner() ~= nil
			end,
			create("Frame")({
				Name = "Root",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(0.5, 0),
				Size = UDim2.fromOffset(Tune.DESIGN.X, Tune.DESIGN.Y),
				BackgroundTransparency = 1,
				create("UIScale")({ Scale = scale }),
				AbuseBanner.Build(banner, shownAt, now, function(): number
					return screenTop.Bottom() / scale()
				end),
			}),
		})
	end, LocalPlayer:WaitForChild("PlayerGui"))

	if AdminCore.IsMatch then return end
	local connection: RBXScriptConnection? = nil
	local function follow()
		Workspace.Gravity = bodyPull.OwnGravity * bodyPull.Gravity
		if connection then return end
		connection = RunService.PreSimulation:Connect(frameLabel("AbuseLobbyBody", function()
			if pullLobby() or not connection then return end
			connection:Disconnect()
			connection = nil
		end))
	end
	bodyPull.OnGravity:Connect(follow)
	bodyPull.OnWalk:Connect(follow)
end

AbuseController.OnCharacterAdded = function(character: TCharacter.TCharacter)
	local player = Players:GetPlayerFromCharacter(character)
	if not player then return end
	for kindId, entry in running do
		local kind = AbuseCore.ById[kindId]
		local effect = EFFECTS[kind.Name]
		if effect.BodyAdded and table.find(entry.Players, player) then
			effect.BodyAdded(player, character)
			run(kind.Name)
		end
	end
end :: TCharacterEvents.OnCharacterAdded

AbuseController.OnSelfCharacterAdded = function(character: TCharacter.TCharacter)
	Disco.SetRoot(character.HumanoidRootPart)
	Rain.SetRoot(character.HumanoidRootPart)
end :: TCharacterEvents.OnCharacterAdded

AbuseController.OnSelfCharacterRemoving = function()
	Disco.SetRoot(nil)
	Rain.SetRoot(nil)
end :: TCharacterEvents.OnCharacterRemoving

ServerNetworkAbuse.Started.On(function(start)
	local kind = AbuseCore.ById[start.Kind]
	if not kind then return end
	local players = playersOf(start.Players)
	-- A thing done to somebody is their news: the rest see it on them.
	if not start.IsLate and (not kind.IsPersonal or table.find(players, LocalPlayer)) then
		local look = LOOKS[kind.Name]
		announce({
			Title = kind.Title,
			Text = kind.Subtitle,
			IsSpeech = false,
			By = start.By,
			ById = start.ById,
			Icon = look.Icon,
			Accent = look.Accent,
			Seconds = Tune.BANNER_SECONDS,
		})
	end
	if kind.Name == "Launch" then
		for _, player in players do
			Bodies.Launch(player)
		end
		return
	end

	-- Made one thing, they are no longer the other (AbuseCore.OPPOSITES): a body that comes back is only the last.
	local opposite = running[AbuseCore.OPPOSITES[start.Kind] or 0]
	if opposite then
		for _, player in players do
			local at = table.find(opposite.Players, player)
			if at then table.remove(opposite.Players, at) end
		end
	end
	running[start.Kind] = { Players = players }
	EFFECTS[kind.Name].Start({ Seconds = start.Seconds, Amount = start.Amount, Players = players })
	run(kind.Name)
end)

ServerNetworkAbuse.Ended.On(stop)

ServerNetworkAbuse.Announced.On(function(by: string, byId: number, text: string)
	announce({
		Title = Translate.F("{name} SAYS", { name = string.upper(by) }),
		Text = text,
		IsSpeech = true,
		By = by,
		ById = byId,
		Icon = EIcons.Megaphone,
		Accent = Palette.Pink,
		Seconds = Tune.SPEECH_SECONDS + Tune.SPEECH_PER_LETTER * (utf8.len(text) or 0),
	})
end)

return Ignis.Register(AbuseController)
