-- The Decoy: a doll thrown to a spot that every enemy within its Radius goes for until it pops, its pop blasting what
-- is round it. One doll a thrower.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(ServerScriptService.GlobalServer.Network)
local Field = require(script.Parent.Parent.Field)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local decoyPose = require(ReplicatedStorage.GlobalShared.Utils.decoyPose)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local Tune = table.freeze({
	-- Lures take ids from here up (TField.SetLure): characters' stop at 1000.
	LURE_ID_BASE = 2000,
	-- A decoy is on a u8 on the wire.
	DECOY_IDS = 255,
	-- A blow on a decoy counts once in this long, so a crowd pressed against it costs it a blow a window, not one a
	-- body (CharacterService's hurt window, for the same reason).
	HURT_SECONDS = 0.3,
	-- The pop's blast reaches no body whose feet are further than this above or below the doll's.
	BLAST_HEIGHT = 10,
	-- The most monsters a thrower is told their doll fooled (DecoySeen): more than are marked, since some are out of
	-- their view.
	MOST_SEEN = 16,
})

type TDecoy = {
	Id: number,
	Owner: Player,
	Ability: TData.TAbility,
	Feet: vector,
	-- The field's clock it comes down (and starts to draw the crowd) and goes whatever is left of it.
	LandsAt: number,
	EndsAt: number,
	IsOut: boolean,
	Blows: number,
	HurtUntil: number,
	-- How far it draws the crowd from (flat studs): the ability's Radius, or a story's (Keep).
	Reach: number,
	-- A story's (Keep): what it does there is the scene's, not its own.
	IsKept: boolean,
}

local Decoy = {}

-- (player, pose) Their doll stands and does the pose of that decoyPose name.
Decoy.OnStood = Signal.new()

local decoys: { [number]: TDecoy } = {}
-- Whose next doll stands a story's own time (Keep), how long, and how far it draws the crowd from (nil: its own).
local kept: { [Player]: { Seconds: number, Reach: number? }? } = {}
local nextDecoyId = 0

-- Scratch, reused so a blast allocates nothing.
local candidates: { Types.TBody } = {}
local struck: { Types.TBody } = {}
local unfooled: { Types.TBody } = {}

-- One blow on every body round a standing doll, credited to its thrower, and on the boss that crushed it (`crusher`)
-- however far its feet are: its jaws were on it.
local function blast(decoy: TDecoy, crusher: Types.TBody?)
	local ability = decoy.Ability
	local damage = ability.Damage
	local radius = ability.BlastRadius
	if not damage or not radius then return end
	local field = Field.Get()
	local feet = decoy.Feet
	local count = 0

	table.clear(struck)
	field.Bodies(Vector3.new(feet.x, feet.y, feet.z), radius, candidates, true)
	for _, body in candidates do
		local position = field.Feet(body)
		if not position or math.abs(position.y - feet.y) > Tune.BLAST_HEIGHT then continue end
		count += 1
		struck[count] = body
	end

	if crusher and field.Feet(crusher) and not table.find(struck, crusher) then
		count += 1
		struck[count] = crusher
	end

	if count == 0 then return end
	field.Damage(getCharacterEntityFromPlayer(decoy.Owner), struck, damage)
end

-- `isBlast`: it pops in the arena (worn out, timed out, replaced, crushed by `crusher`) rather than being cleared away
-- with the run or its thrower.
local function pop(decoy: TDecoy, isBlast: boolean, crusher: Types.TBody?)
	decoys[decoy.Id] = nil
	if decoy.IsOut then Field.Get().ClearLure(Tune.LURE_ID_BASE + decoy.Id) end
	ServerNetworkAbilities.DecoyPopped.FireAll(decoy.Id)
	if isBlast and decoy.IsOut then blast(decoy, crusher) end
end

-- A crushing blow (`crusher`, a boss's) pops it whatever it has left.
local function strike(decoy: TDecoy, crusher: Types.TBody?)
	if decoys[decoy.Id] ~= decoy then return end
	if crusher then
		pop(decoy, true, crusher)
		return
	end

	local now = Field.Get().Clock()
	if now < decoy.HurtUntil then return end
	decoy.HurtUntil = now + Tune.HURT_SECONDS
	decoy.Blows -= 1
	if decoy.Blows <= 0 then
		pop(decoy, true)
		return
	end

	ServerNetworkAbilities.DecoyHit.FireAll(decoy.Id)
end

-- Tells its thrower which monsters go for their doll as it comes down (`takers`), and which bosses do not.
local function tellSeen(decoy: TDecoy, takers: { Types.TBody })
	if not decoy.Owner.Parent then return end
	local field = Field.Get()
	local feet = decoy.Feet

	-- The nearest MOST_SEEN, kept in order as they are read, with the square of how far each is.
	local fooledIds: { number } = {}
	local fooledSq: { number } = {}
	for _, body in takers do
		local position = field.Feet(body)
		local id = field.Id(body)
		if not position or not id or field.IsBoss(body) then continue end
		local dx, dz = position.x - feet.x, position.z - feet.z
		local sq = dx * dx + dz * dz
		local place = #fooledSq + 1
		while place > 1 and fooledSq[place - 1] > sq do
			place -= 1
		end
		if place > Tune.MOST_SEEN then continue end
		table.insert(fooledIds, place, id)
		table.insert(fooledSq, place, sq)
		fooledIds[Tune.MOST_SEEN + 1] = nil
		fooledSq[Tune.MOST_SEEN + 1] = nil
	end

	local bossIds: { number } = {}
	for _, body in field.Unfooled(feet, decoy.Reach, decoy.EndsAt - field.Clock(), unfooled) do
		local id = field.Id(body)
		if id then table.insert(bossIds, id) end
	end

	if #fooledIds == 0 and #bossIds == 0 then return end
	ServerNetworkAbilities.DecoySeen.Fire(decoy.Owner, fooledIds, bossIds)
end

function Decoy.Cast(caster: Types.TCaster, ability: TData.TAbility, aimPoint: Vector3)
	local player = caster.Player
	-- One doll a thrower: the last one goes as the next leaves the hand.
	for _, decoy in decoys do
		if decoy.Owner == player then pop(decoy, true) end
	end

	local humanoid = World:get(caster.CharacterEntity, Components.Humanoid)
	if not humanoid then return end
	local root = caster.Root
	local feet = Field.Get()
		.Landing(getCharacterFeet(root, humanoid, 0), AbilitiesCore.ClampAim(root.Position, aimPoint, ability.Range))

	repeat
		nextDecoyId = nextDecoyId % Tune.DECOY_IDS + 1
	until not decoys[nextDecoyId]

	local now = Field.Get().Clock()
	local flight = ability.FlightSeconds or 0
	local keptFor = kept[player]
	kept[player] = nil
	local life = if keptFor then keptFor.Seconds else ability.Duration
	decoys[nextDecoyId] = {
		Id = nextDecoyId,
		Owner = player,
		Ability = ability,
		Feet = feet,
		LandsAt = now + flight,
		EndsAt = now + flight + life,
		IsOut = false,
		Blows = if keptFor then math.huge else ability.Blows or 1,
		HurtUntil = 0,
		Reach = if keptFor and keptFor.Reach then keptFor.Reach else ability.Radius or 0,
		IsKept = keptFor ~= nil,
	}
	ServerNetworkAbilities.DecoyThrown.FireAll(nextDecoyId, caster.InstanceId, feet :: any, flight, life)
end

function Decoy.Step(now: number, _: number, _: number)
	for _, decoy in decoys do
		if now >= decoy.EndsAt then
			pop(decoy, true)
		elseif not decoy.IsOut and now >= decoy.LandsAt then
			decoy.IsOut = true
			-- A story's doll marks nobody: its scene shows what it does.
			local onSeen = if decoy.IsKept
				then nil
				else function(takers: { Types.TBody })
					tellSeen(decoy, takers)
				end
			Field.Get().SetLure(Tune.LURE_ID_BASE + decoy.Id, decoy.Feet, decoy.Reach, function(crusher)
				strike(decoy, crusher)
			end, onSeen)
			if not decoy.IsKept then Decoy.OnStood:Fire(decoy.Owner, decoyPose.Of(decoy.Id).Name) end
		end
	end
end

-- A doll of theirs still stands.
function Decoy.IsBusy(player: Player): boolean
	for _, decoy in decoys do
		if decoy.Owner == player then return true end
	end

	return false
end

function Decoy.Detonate(player: Player)
	for _, decoy in decoys do
		if decoy.Owner == player then pop(decoy, true) end
	end
end

-- A story has the next doll `player` throws stand `seconds`, whatever blows land on it, drawing the crowd from `reach`
-- (the tutorial's, thrown from the pod's door, taking every one of the dead round it, and watched until the commander
-- is out and has seen what it does); nil seconds takes it back.
function Decoy.Keep(player: Player, seconds: number?, reach: number?)
	kept[player] = if seconds then { Seconds = seconds, Reach = reach } else nil
end

function Decoy.Clear()
	for _, decoy in decoys do
		pop(decoy, false)
	end
end

function Decoy.PlayerLeft(player: Player)
	kept[player] = nil
	for _, decoy in decoys do
		if decoy.Owner == player then pop(decoy, false) end
	end
end

return Decoy :: Types.TKind
