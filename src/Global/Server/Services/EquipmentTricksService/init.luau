-- The tricks of the pieces players wear (TEquipment.Trick), in both places: who wears which while their body stands
-- where tricks play, each frame's step, the blows they soften and what a hurt sets off. Where they play is the place's
-- own field (SetField: the match's arena, the lobby's shooting range), which also says when a blow lands (Guard, Hurt).
-- What a trick does is its kind's (Tricks/, one module a TEquipmentTrick), whatever else is worn: pieces are picked one
-- by one, so none asks for another.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local jecs = require(ReplicatedStorage.Packages.jecs)
local EquipmentService = require(script.Parent.EquipmentService)
local Shared = require(script.Shared)
local Bite = require(script.Tricks.Bite)
local BoneShield = require(script.Tricks.BoneShield)
local CrystalPull = require(script.Tricks.CrystalPull)
local Hatch = require(script.Tricks.Hatch)
local Hoard = require(script.Tricks.Hoard)
local Impale = require(script.Tricks.Impale)
local Roar = require(script.Tricks.Roar)
local Service = require(script.Tricks.Service)
local SilkTrail = require(script.Tricks.SilkTrail)
local SoulJar = require(script.Tricks.SoulJar)
local Stomp = require(script.Tricks.Stomp)
local Trophies = require(script.Tricks.Trophies)
local WarCall = require(script.Tricks.WarCall)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local Types = require(script.Types)

-- The code behind each TEquipmentTrick: a new trick is a module in Tricks/ and its line here (and in
-- EquipmentTricksController's).
local TRICKS: { [TData.TEquipmentTrick]: Types.TTrick } = table.freeze({
	Roar = Roar,
	BoneShield = BoneShield,
	Stomp = Stomp,
	Impale = Impale,
	Bite = Bite,
	SilkTrail = SilkTrail,
	SoulJar = SoulJar,
	Trophies = Trophies,
	Service = Service,
	CrystalPull = CrystalPull,
	Hatch = Hatch,
	WarCall = WarCall,
	Hoard = Hoard,
})
-- The order a blow meets them in: a shield takes it whole before a skull or a roar halves it (a skull breaks only on a
-- blow that reaches it).
local GUARD_ORDER = table.freeze({ "BoneShield", "Trophies", "Roar" } :: { TData.TEquipmentTrick })

local Tune = table.freeze({
	-- How often who stands where tricks play, and what each wears, is read again.
	REREAD_SECONDS = 0.25,
})

local EquipmentTricksService = {}

local Wearers = Shared.Wearers
local rereadIn = 0

-- Whether `wearer` has `trick` on.
local function has(wearer: Types.TWearer, trick: TData.TEquipmentTrick): boolean
	return table.find(wearer.Tricks, trick) ~= nil
end

local function stop(player: Player)
	local wearer = Wearers[player]
	if not wearer then return end
	Wearers[player] = nil
	for _, trick in wearer.Tricks do
		TRICKS[trick].End(wearer)
	end
end

-- Reads what `player` wears and where they stand, and starts or stops their tricks to match: none while their body is
-- down, gone, or out of where tricks play.
local function refresh(player: Player)
	local field = Shared.Field
	if not field then return end
	local characterEntity, root, instanceId = field.Standing(player)
	local pieces = EquipmentService.WornOf(player)
	local tricks: { TData.TEquipmentTrick } = {}
	local isOn = SwitchesCore.IsSystemOn(ESystems.Tricks)
	for _, item in pieces do
		if item.Trick and isOn then table.insert(tricks, item.Trick) end
	end

	local wearer = Wearers[player]
	local isPlaying = characterEntity ~= nil and root ~= nil and instanceId ~= nil and #tricks > 0
	local isSame = isPlaying
		and wearer ~= nil
		and wearer.CharacterEntity == characterEntity
		and #wearer.Tricks == #tricks
	if isSame and wearer then
		for _, trick in tricks do
			if not has(wearer, trick) then isSame = false end
		end
	end
	if isSame then return end

	stop(player)
	if wearer then
		for _, trick in wearer.Tricks do
			if not isPlaying or not table.find(tricks, trick) then
				Shared.Charged(player, trick, TricksCore.NOT_WORN)
			end
		end
	end
	if not isPlaying then return end

	local made: Types.TWearer = {
		Player = player,
		CharacterEntity = characterEntity :: jecs.Entity<any>,
		InstanceId = instanceId :: number,
		Root = root :: BasePart,
		Tricks = tricks,
	}
	Wearers[player] = made
	local now = field.Clock()
	for _, trick in tricks do
		TRICKS[trick].Begin(made, now)
	end
end

-- What a trick keeps of a player between their lives (recharges, hunger, silk laid), let go.
local function forget(player: Player)
	Roar.Forget(player)
	Stomp.Forget(player)
	Impale.Forget(player)
	SilkTrail.Forget(player)
	SoulJar.Forget(player)
	Trophies.Forget(player)
	Service.Forget(player)
	CrystalPull.Forget(player)
	Hatch.Forget(player)
	WarCall.Forget(player)
	Hoard.Forget(player)
end

-- Where tricks play in this place, set once as it starts: until then nothing plays.
function EquipmentTricksService.SetField(field: Types.TField)
	Shared.Field = field
end

-- The field's clock started again at 0 (a new run): every recharge from before goes, and everybody standing starts
-- their tricks fresh.
function EquipmentTricksService.ResetRun()
	for _, player in Players:GetPlayers() do
		stop(player)
		forget(player)
		refresh(player)
	end
end

-- A blow of `amount` landing on `player`'s `characterEntity`, past any window that ignores it and before their armour,
-- from `from` if anywhere: what is left of it once their tricks have taken it (0: taken whole). The field calls it.
function EquipmentTricksService.Guard(
	player: Player,
	characterEntity: jecs.Entity<any>,
	amount: number,
	from: Vector3?
): number
	local field = Shared.Field
	local wearer = Wearers[player]
	if not field or not wearer or wearer.CharacterEntity ~= characterEntity then return amount end
	local now = field.Clock()
	for _, trick in GUARD_ORDER do
		if not has(wearer, trick) then continue end
		local guard = TRICKS[trick].Guard
		if guard then amount = guard(wearer, amount, from, now) end
		if amount <= 0 then return 0 end
	end

	return amount
end

-- A blow landed on `player`'s `characterEntity` and left it standing on `share` of its health. The field calls it.
function EquipmentTricksService.Hurt(player: Player, characterEntity: jecs.Entity<any>, share: number)
	local field = Shared.Field
	local wearer = Wearers[player]
	if not field or not wearer or wearer.CharacterEntity ~= characterEntity then return end
	local now = field.Clock()
	for _, trick in wearer.Tricks do
		local hurt = TRICKS[trick].Hurt
		if hurt then hurt(wearer, share, now) end
	end
end

-- A body went down on the field with its feet at `at`, put down by `killer`'s blow (nil: nobody's). The field calls it,
-- from inside the blow: each trick only notes it (Types.TTrick.Killed).
function EquipmentTricksService.Killed(at: Vector3, killer: Player?)
	local field = Shared.Field
	if not field then return end
	local now = field.Clock()
	for player, wearer in Wearers do
		for _, trick in wearer.Tricks do
			local killed = TRICKS[trick].Killed
			if killed then killed(wearer, at, player == killer, now) end
		end
	end
end

-- A body that went down with its feet at `at` paid `player` Gold, a jackpot if `isJackpot`. The field calls it, from inside the blow.
function EquipmentTricksService.Paid(player: Player, at: Vector3, isJackpot: boolean)
	local wearer = Wearers[player]
	if not wearer then return end
	for _, trick in wearer.Tricks do
		local paid = TRICKS[trick].Paid
		if paid then paid(wearer, at, isJackpot) end
	end
end

-- The console's: sets `player`'s `trick` off now, ready or not (the shield grows). Returns whether it plays for them.
function EquipmentTricksService.Force(player: Player, trick: TData.TEquipmentTrick): boolean
	refresh(player)
	local field = Shared.Field
	local wearer = Wearers[player]
	if not field or not wearer or not has(wearer, trick) then return false end
	local now = field.Clock()
	if trick == "Roar" then
		Roar.Force(wearer, now)
	elseif trick == "Stomp" then
		Stomp.Force(wearer, now)
	elseif trick == "Impale" then
		Impale.Force(wearer, now)
	elseif trick == "BoneShield" then
		BoneShield.Grow(wearer, now)
	elseif trick == "SoulJar" then
		SoulJar.Force(wearer, now)
	elseif trick == "Trophies" then
		Trophies.Force(wearer)
	elseif trick == "Service" then
		Service.Force(wearer)
	elseif trick == "CrystalPull" then
		CrystalPull.Force(wearer, now)
	elseif trick == "Hatch" then
		Hatch.Force(wearer)
	elseif trick == "WarCall" then
		WarCall.Force(wearer, now)
	elseif trick == "Hoard" then
		Hoard.Force(wearer, now)
	else
		return false
	end

	return true
end

EquipmentTricksService.OnPlayerDisconnected = function(player: Player)
	stop(player)
	forget(player)
end :: TPlayerEvents.OnPlayerDisconnected

RunService.Heartbeat:Connect(function(dt: number)
	local field = Shared.Field
	if not field then return end
	rereadIn -= dt
	if rereadIn <= 0 then
		rereadIn = Tune.REREAD_SECONDS
		for _, player in Players:GetPlayers() do
			refresh(player)
		end
	end

	if field.IsPaused() then return end
	local now = field.Clock()
	for _, wearer in Wearers do
		for _, trick in wearer.Tricks do
			local step = TRICKS[trick].Step
			if step then step(wearer, now) end
		end
	end
end)

return Ignis.Register(EquipmentTricksService)
