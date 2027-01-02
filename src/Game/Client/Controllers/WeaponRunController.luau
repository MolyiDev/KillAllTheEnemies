-- The gun's part of the run, which the lobby's range has none of: buying the next step of the player's ladder (V) and
-- the step landing in the hands, and the run's rules on the trigger (WeaponController.CanFire / GetFireRateBonus):
-- no shot while picking an upgrade or paused or with a loan run dry, and the Fire Rate upgrade. WeaponService holds the same rules. The Eye
-- Book, the Spatula and the Potion Flask run on the match's clock (their controllers' GetDeltaTime).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local AxeController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AxeController)
local HarpoonController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.HarpoonController)
local FrogController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.FrogController)
local GiantHandsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GiantHandsController)
local SlimeBlasterController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.SlimeBlasterController)
local SharkController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.SharkController)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local BoomboxController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BoomboxController)
local BoulderController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BoulderController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local DiceController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.DiceController)
local EyeBookController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EyeBookController)
local FireballController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.FireballController)
local FlaskController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.FlaskController)
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local GuitarController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GuitarController)
local KeybindsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.KeybindsController)
local MeleeController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.MeleeController)
local SpecialMeleeController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.SpecialMeleeController)
local PairController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.PairController)
local SpatulaController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.SpatulaController)
local SkullStaffController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.SkullStaffController)
local StaffController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.StaffController)
local ViewmodelController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.ViewmodelController)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)
local WhipController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WhipController)
local LoanerController = require(script.Parent.LoanerController)
local MatchController = require(script.Parent.MatchController)
local TweensController = require(script.Parent.TweensController)
local UpgradePickController = require(script.Parent.UpgradePickController)
local cannotAfford = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.cannotAfford)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local wornEquipment = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wornEquipment)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local lentGuns = require(ReplicatedStorage.GlobalShared.Utils.lentGuns)
local LoanerCore = require(ReplicatedStorage.Shared.Core.LoanerCore)
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local EKeybinds = require(ReplicatedStorage.Types.Enums.EKeybinds)
local ESoundsIds = require(ReplicatedStorage.Types.Enums.Sounds.ESoundsIds)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local ClientNetworkWeapons = Network.Client.Weapons
local ServerNetworkWeapons = Network.Server.Weapons

local GUNS = DataCore.Weapons.ById

local Tune = table.freeze({
	-- A bought upgrade landing in the hands: the view breathes out this many degrees and back over this long, the
	-- arms hoist the new gun with this many shots' jolt, and the camera kicks up this many studs at its peak (past
	-- any shotgun's), a share of it sideways, on a softer spring than a shot's so it settles with the breath.
	UPGRADE_FOV_PUNCH = 7,
	UPGRADE_FOV_RETURN = 0.55,
	UPGRADE_POSE_KICK = 2.8,
	UPGRADE_KICK_PEAK = 0.45,
	UPGRADE_KICK_SIDE_SHARE = 0.3,
	UPGRADE_RECOIL_FREQUENCY = 14,
	UPGRADE_RECOIL_DAMPING = 0.55,
	-- WeaponController's shot spring's roll, so the upgrade's kick rolls the same.
	RECOIL_ROLL = 0.25,
})

local UPGRADE_KICK_IMPULSE = Tune.UPGRADE_KICK_PEAK
	/ CameraController.RecoilPeakPerImpulse(Tune.UPGRADE_RECOIL_FREQUENCY, Tune.UPGRADE_RECOIL_DAMPING)

local WeaponRunController = {}

-- The step up the ladder is bought by the player's keys for it (KeybindsCore).
WeaponRunController.UPGRADE_ACTION = EKeybinds.UpgradeWeapon

-- This player's run ladder, from their lobby loadout (Weapons.Ladder); the starters' until the server sends it.
WeaponRunController.Ladder = GunsCore.STARTER_LADDER :: { GunsCore.TLadderStep }

-- os.clock of the last upgrade asked for, and the last one the purse refused.
WeaponRunController.UpgradeAskedAt = -math.huge
WeaponRunController.UpgradeDeniedAt = -math.huge
-- os.clock of the last thing the weapon card sold that the server confirmed: a step up the ladder or a run weapon level.
WeaponRunController.BoughtAt = -math.huge
-- The run weapon levels bought past the ladder's top (Weapons.Leveled).
WeaponRunController.Levels = 0

local selfCharacter: Model? = nil
local selfHumanoid: Humanoid? = nil
-- The last WeaponController.UpgradedAt celebrated.
local celebratedAt = -math.huge
local random = Random.new()
-- Every player's ladder as the server sent it (Weapons.Ladder: each step's gun and the look it is held in), their
-- character, and which step of it the Tool in its hands is; the guns warmed now, keyed `"<gunId> <look>"`.
type TSentLadder = { Guns: { number }, Looks: { number } }
type TWarmedGun = { Id: number, Look: number }
local ladders: { [Player]: TSentLadder } = {}
local characters: { [Player]: Model } = {}
local heldSteps: { [Player]: number } = {}
local warmed: { [string]: TWarmedGun } = {}
local toolWatches: { [Model]: RBXScriptConnection } = {}
-- The ladder's first gun sold from nothing in hand (firstStep), kept so the card reads one table.
local firstSold: GunsCore.TLadderStep? = nil
-- The run weapon level steps the card shows, by gun and level: made once, read every UI step.
local levelSteps: { [number]: { [number]: GunsCore.TLadderStep } } = {}

local function levelStep(gunId: number, level: number): GunsCore.TLadderStep
	local ofGun = levelSteps[gunId]
	if not ofGun then
		ofGun = {}
		levelSteps[gunId] = ofGun
	end
	local step = ofGun[level]
	if not step then
		step = GunsCore.RunLevelStep(gunId, level)
		ofGun[level] = step
	end
	return step
end

-- The ladder's first gun as it is sold from nothing in hand (GunsCore.FIRST_PRICE), made once a ladder.
local function firstStep(ladder: { GunsCore.TLadderStep }): GunsCore.TLadderStep?
	local first = ladder[1]
	if not first then return nil end
	if firstSold and firstSold.Gun == first.Gun then return firstSold end
	firstSold = table.freeze({ Gun = first.Gun, Price = GunsCore.FIRST_PRICE, Label = first.Label })
	return firstSold
end

-- What the weapon card sells next: the ladder's next step, or once it is climbed the next run weapon level of the gun
-- at its top.
function WeaponRunController.Offer(): GunsCore.TLadderStep?
	local ladder = WeaponRunController.Ladder
	if WeaponController.IsUnarmed then return firstStep(ladder) end
	local step = math.max(WeaponController.Step, 1)
	local nextStep = ladder[step + 1]
	if nextStep then return nextStep end
	return levelStep(ladder[#ladder].Gun, WeaponRunController.Levels + 1)
end

-- What the weapon card last sold: the step in hand, or the last run weapon level bought past the top.
function WeaponRunController.Held(): GunsCore.TLadderStep?
	local ladder = WeaponRunController.Ladder
	local step = math.max(WeaponController.Step, 1)
	local levels = WeaponRunController.Levels
	if levels == 0 or step < #ladder then return ladder[step] end
	return levelStep(ladder[#ladder].Gun, levels)
end

-- Asks for what the weapon card sells next. Refused here, for the HUD to show it, when there is nothing, the body is
-- down or the Gold is short; the server checks them all again.
function WeaponRunController.Upgrade()
	local offer = WeaponRunController.Offer()
	local humanoid = selfHumanoid
	local isArmed = WeaponController.Gun ~= nil or WeaponController.IsUnarmed
	local isStanding = isArmed and humanoid ~= nil and humanoid.Health > 0
	local now = os.clock()
	if not offer or not isStanding or MatchController.Gold < offer.Price then
		WeaponRunController.UpgradeDeniedAt = now
		if offer and isStanding then cannotAfford("RunWeapon", offer.Gun) end
		return
	end

	WeaponRunController.UpgradeAskedAt = now
	ClientNetworkWeapons.Upgrade.Fire()
end

local function celebrate()
	SoundsCore.PlayUISound(ESoundsIds.WeaponUpgrade)
	ViewmodelController.Flourish()
	BodyPoseController.Kick(selfCharacter, Tune.UPGRADE_POSE_KICK)
	TweensController.PunchFov(Tune.UPGRADE_FOV_PUNCH, Tune.UPGRADE_FOV_RETURN)
	CameraController.SetRecoilSpring(Tune.UPGRADE_RECOIL_FREQUENCY, Tune.UPGRADE_RECOIL_DAMPING, Tune.RECOIL_ROLL)
	local side = UPGRADE_KICK_IMPULSE * Tune.UPGRADE_KICK_SIDE_SHARE * random:NextNumber(-1, 1)
	CameraController.AddRecoil(UPGRADE_KICK_IMPULSE, side)
end

-- Whether this player's loan has just run dry: still in their hands and firing nothing until their own is back
-- (WeaponService.Empty).
local function isDry(): boolean
	local loan = LoanerController.Loans[Players.LocalPlayer]
	if not loan or not loan.EndedAt or loan.Why ~= LoanerCore.EEnds.Dry then return false end
	return WeaponController.Gun == loan.Gun and TimeCore.GameClock - loan.EndedAt < LoanerCore.DRY_SECONDS
end

-- Holds the guns each player draws next (warmAssets): the step in their hands and the one after it, and the one GOOBER has
-- for this player or has lent them, letting go of the rest. Below High graphics (a phone) a teammate's next step is fetched
-- as they take it up. All of them here: a gun coming on loan may be somebody's own by then, and is let go of by nobody else.
local function warmLadders()
	local wanted: { [string]: TWarmedGun } = {}
	local isLean = GraphicsQualityController.Tier() < GraphicsQualityController.HIGH
	for player, ladder in ladders do
		local step = heldSteps[player] or 1
		local last = math.min(if isLean and player ~= Players.LocalPlayer then step else step + 1, #ladder.Guns)
		for index = step, last do
			local gunId = ladder.Guns[index]
			local look = ladder.Looks[index] or 0
			wanted[`{gunId} {look}`] = { Id = gunId, Look = look }
		end
	end

	local loan = LoanerController.Loans[Players.LocalPlayer]
	local lent = if loan and not loan.EndedAt then loan.Gun else nil
	if lent then wanted[`{lent.Id} 0`] = { Id = lent.Id, Look = 0 } end
	local coming = LoanerController.Next.Gun
	if coming then wanted[`{coming.Id} 0`] = { Id = coming.Id, Look = 0 } end

	for key, gun in warmed do
		if not wanted[key] then warmAssets.ForgetGun(gun.Id, gun.Look) end
	end
	for _, gun in wanted do
		warmAssets.Gun(gun.Id, gun.Look)
	end
	warmed = wanted
end

-- The step of `player`'s ladder `tool` is, nil when it is none of it (not a gun, a gun the console gave).
local function stepOf(player: Player, tool: Instance): number?
	if not tool:IsA("Tool") then return nil end
	local gun = GunsCore.FromToolName(tool.Name)
	local ladder = ladders[player]
	return if gun and ladder then table.find(ladder.Guns, gun.Id) else nil
end

-- `tool` came into `player`'s hands: a step of their ladder held is the one to fetch past.
local held = frameLabel("Held.warm", function(player: Player, tool: Instance)
	local step = stepOf(player, tool)
	if not step or step == heldSteps[player] then return end
	heldSteps[player] = step
	warmLadders()
end)

WeaponRunController.OnSelfCharacterAdded = function(character)
	selfCharacter = character
	selfHumanoid = character.Humanoid
end :: TCharacterEvents.OnCharacterAdded

WeaponRunController.OnSelfCharacterRemoving = function()
	selfCharacter = nil
	selfHumanoid = nil
end :: TCharacterEvents.OnCharacterRemoving

WeaponRunController.OnCharacterAdded = function(character: TCharacter.TCharacter)
	local player = Players:GetPlayerFromCharacter(character)
	if not player then return end
	characters[player] = character
	local tool = character:FindFirstChildOfClass("Tool")
	if tool then held(player, tool) end
	toolWatches[character] = character.ChildAdded:Connect(function(child: Instance)
		held(player, child)
	end)
end :: TCharacterEvents.OnCharacterAdded

WeaponRunController.OnCharacterRemoving = function(character: TCharacter.TCharacter)
	local watch = toolWatches[character]
	if watch then watch:Disconnect() end
	toolWatches[character] = nil
	local player = Players:GetPlayerFromCharacter(character)
	if player and characters[player] == character then characters[player] = nil end
end :: TCharacterEvents.OnCharacterRemoving

WeaponRunController.OnPlayerDisconnected = function(player: Player)
	ladders[player] = nil
	characters[player] = nil
	heldSteps[player] = nil
	warmLadders()
end :: TPlayerEvents.OnPlayerDisconnected

WeaponRunController.OnStart = function()
	GraphicsQualityController.OnChanged:Connect(warmLadders)
	local warmLoan = frameLabel("Loaner.warm", warmLadders)
	LoanerController.OnChanged:Connect(function(player: Player)
		if player == Players.LocalPlayer then warmLoan() end
	end)

	-- The server takes no shot in a stopped match: a trigger held into it draws none either.
	WeaponController.CanFire = function(): boolean
		return not TimeCore.IsPaused and not isDry()
	end
	WeaponController.GetFireRateBonus = function(): number
		local gun = WeaponController.Gun
		local boost = if gun then lentGuns.BoostOf(Players.LocalPlayer, gun.Id) else nil
		local lent = if boost then boost.Passives.FireRate or 0 else 0
		return UpgradePickController.GetStat(EUpgradesIds.FireRate) + wornEquipment.StatOf("FireRate") + lent
	end
	-- The book's motion and shots hold with the match.
	EyeBookController.GetDeltaTime = TimeCore.GetDeltaTime
	SpatulaController.GetDeltaTime = TimeCore.GetDeltaTime
	StaffController.GetDeltaTime = TimeCore.GetDeltaTime
	FlaskController.GetDeltaTime = TimeCore.GetDeltaTime
	FireballController.GetDeltaTime = TimeCore.GetDeltaTime
	BoulderController.GetDeltaTime = TimeCore.GetDeltaTime
	BoomboxController.GetDeltaTime = TimeCore.GetDeltaTime
	GuitarController.GetDeltaTime = TimeCore.GetDeltaTime
	DiceController.GetDeltaTime = TimeCore.GetDeltaTime
	WhipController.GetDeltaTime = TimeCore.GetDeltaTime
	AxeController.GetDeltaTime = TimeCore.GetDeltaTime
	MeleeController.GetDeltaTime = TimeCore.GetDeltaTime
	SpecialMeleeController.GetDeltaTime = TimeCore.GetDeltaTime
	HarpoonController.GetDeltaTime = TimeCore.GetDeltaTime
	SharkController.GetDeltaTime = TimeCore.GetDeltaTime
	FrogController.GetDeltaTime = TimeCore.GetDeltaTime
	GiantHandsController.GetDeltaTime = TimeCore.GetDeltaTime
	SlimeBlasterController.GetDeltaTime = TimeCore.GetDeltaTime
	SkullStaffController.GetDeltaTime = TimeCore.GetDeltaTime
	PairController.GetDeltaTime = TimeCore.GetDeltaTime

	KeybindsController.Bind(WeaponRunController.UPGRADE_ACTION, function(isDown: boolean)
		if isDown then WeaponRunController.Upgrade() end
	end)

	-- The step lands on Weapons.Equipped, which WeaponController hears; it is celebrated on the next frame.
	celebratedAt = WeaponController.UpgradedAt
	RunService.PreRender:Connect(frameLabel("WeaponRunController", function()
		if WeaponController.UpgradedAt == celebratedAt then return end
		celebratedAt = WeaponController.UpgradedAt
		WeaponRunController.BoughtAt = celebratedAt
		celebrate()
	end))
end

-- A run weapon level bought is celebrated as a step is; a new run's 0 is not.
ServerNetworkWeapons.Leveled.On(function(levels: number)
	local isBought = levels > WeaponRunController.Levels
	WeaponRunController.Levels = levels
	if not isBought then return end
	WeaponRunController.BoughtAt = os.clock()
	celebrate()
end)

-- Every player's ladder: the gun they hold and the next fetched before either is drawn; this player's own is the one
-- climbed.
ServerNetworkWeapons.Ladder.On(function(player: Player, gunIds: { number }, looks: { number })
	if #gunIds ~= #GunsCore.LADDER_PRICES then return end

	ladders[player] = { Guns = gunIds, Looks = looks }
	local character = characters[player]
	local tool = if character then character:FindFirstChildOfClass("Tool") else nil
	local step = if tool then stepOf(player, tool) else nil
	if step then heldSteps[player] = step end
	warmLadders()

	if player ~= Players.LocalPlayer then return end

	local ladder = table.create(#gunIds)
	for index, gunId in gunIds do
		local gun = GUNS[gunId]
		if not gun then return end
		ladder[index] = GunsCore.LadderStep(gun, index)
	end

	WeaponRunController.Ladder = table.freeze(ladder)
end)

return Ignis.Register(WeaponRunController)
