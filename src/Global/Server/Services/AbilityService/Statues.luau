-- The Gargoyle's statues standing on the field (PlanAbilities.md, Gargoyle): Stone Ward drops them, Shatter fires their
-- shards, Awakening flies them, and the Stone Heart passive answers their bites. A leaf: each kind reads and changes
-- them here, and no kind reads another. A standing statue is a ward of the field's (TField.PlaceWard: a wall with
-- health monsters bite) standing on the spot held for it from the moment it is dropped (TField.HoldWard), so nothing
-- else is put under its outline (GargoyleCore.OUTLINE: its wings, not only its plinth) while it falls; every client
-- draws it from Abilities.Statue* (Utils/gargoyleFx).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Network = require(ServerScriptService.GlobalServer.Network)
local Field = require(script.Parent.Field)
local outline = require(ServerScriptService.GlobalServer.Utils.outline)
local GargoyleCore = require(ReplicatedStorage.GlobalShared.Core.GargoyleCore)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

-- A statue is a u8 on the wire.
local IDS = 255

-- What an awake statue is doing (Awakening's): waking, hovering over its air place, flying, swooping, settling.
export type TMove = "Wake" | "Hover" | "Fly" | "Swoop" | "Settle"

export type TStatue = {
	Id: number,
	Owner: Player,
	-- The Stone Ward it was dropped with (its health and landing).
	Ability: TData.TAbility,
	-- Its plinth's foot on the floor and the way it faces (radians about Y, its model's +Z).
	At: Vector3,
	Yaw: number,
	-- The field's clock it was dropped at and lands at; whether it has landed, and its ward once it stands (nil while
	-- it falls, and for good once it had nowhere to stand).
	DroppedAt: number,
	LandsAt: number,
	IsDown: boolean,
	WardId: number?,
	-- Its spot held while it falls (nil once it stands, or with nowhere to stand).
	HoldId: number?,
	-- Awake (Awakening's): what it is doing, since and until when, the floor point it is over (its air place) and the
	-- spot it is going for; nil while it stands as stone.
	Move: TMove?,
	MoveAt: number,
	MoveUntil: number,
	Air: Vector3,
	Target: Vector3?,
	-- The Awakening it wakes for: its ability, when it ends, and its caster's character.
	Awakening: TData.TAbility?,
	AwakeUntil: number,
	HasStruck: boolean,
}

local Statues = {}

local Tune = table.freeze({
	-- A point this far outside a statue's outline or over its top is still on it (the client's hit, rounded on the
	-- wire).
	ON_MARGIN = 0.3,
})

local statues: { [number]: TStatue } = {}
local nextId = 0
-- A statue's outline turned its way, reused.
local turned: { Vector3 } = {}
-- Bites since the Stone Heart last looked: the statue bitten and the biter, in pairs.
local bitten: { TStatue } = {}
local biters: { Types.TBody } = {}
-- The pair handed out by the last TakeBites, swapped with the live pair each call.
local takenStatues: { TStatue } = {}
local takenBiters: { Types.TBody } = {}

-- Statue `id`, if it stands (or falls).
function Statues.Get(id: number): TStatue?
	return statues[id]
end

-- Every statue there is, by id.
function Statues.All(): { [number]: TStatue }
	return statues
end

-- `owner`'s statues, oldest first, into `out` (cleared), which is returned.
function Statues.Of(owner: Player, out: { TStatue }): { TStatue }
	table.clear(out)
	for _, statue in statues do
		if statue.Owner == owner then out[#out + 1] = statue end
	end
	table.sort(out, function(a, b)
		return a.DroppedAt < b.DroppedAt
	end)
	return out
end

-- The statue `point` is on (in or on its outline, its height up), if any: what a crosshair on one aims at.
function Statues.At(point: Vector3): TStatue?
	for _, statue in statues do
		local offset = point - statue.At
		if offset.Y < -Tune.ON_MARGIN or offset.Y > GargoyleCore.HEIGHT + Tune.ON_MARGIN then continue end
		local shape = outline.Turn(GargoyleCore.OUTLINE, statue.Yaw, turned)
		if outline.Contains(shape, statue.At, point, Tune.ON_MARGIN) then return statue end
	end

	return nil
end

-- Whether `statue` stands on its plinth as stone (landed, not awake).
function Statues.IsStone(statue: TStatue): boolean
	return statue.IsDown and statue.Move == nil
end

-- A statue breaks (`isQuiet`: it only goes, a new run's or a leaver's): its ward comes down and every client sees it
-- crumble where it draws it, on its plinth or in the air.
function Statues.Remove(statue: TStatue, isQuiet: boolean)
	if statues[statue.Id] ~= statue then return end
	statues[statue.Id] = nil
	local field = Field.Get()
	local wardId = statue.WardId
	statue.WardId = nil
	if wardId then field.RemoveWard(wardId) end
	local holdId = statue.HoldId
	statue.HoldId = nil
	if holdId then field.FreeHold(holdId) end
	ServerNetworkAbilities.StatueCrumbled.FireAll(statue.Id, isQuiet)
end

-- Bites since the last call, as the statue bitten and the biter, pair by pair (two lists, reused: read them before
-- the next call). The Stone Heart's.
function Statues.TakeBites(): ({ TStatue }, { Types.TBody })
	bitten, takenStatues = takenStatues, bitten
	biters, takenBiters = takenBiters, biters
	table.clear(bitten)
	table.clear(biters)
	return takenStatues, takenBiters
end

-- A bite on `statue` by `biter`: none lands while it is awake (it is off its plinth, or waking from it); kept for the
-- Stone Heart.
local function onBitten(statue: TStatue, biter: Types.TBody, damage: number): number
	if statues[statue.Id] ~= statue or statue.Move then return 0 end
	if biter ~= nil then
		bitten[#bitten + 1] = statue
		biters[#biters + 1] = biter
	end
	return damage
end

-- `statue` has landed on its spot: it stands there as a ward from now on, or breaks at once with no spot held for it.
function Statues.Stand(statue: TStatue)
	statue.IsDown = true
	local field = Field.Get()
	local holdId = statue.HoldId
	statue.HoldId = nil
	if not holdId then
		Statues.Remove(statue, false)
		return
	end
	-- Grown with the wave's blows, so a statue stands as long against a late crowd as an early one.
	local health = (statue.Ability.Health or 1) * field.WaveScale()
	statue.WardId = field.PlaceWard(
		statue.Owner,
		holdId,
		GargoyleCore.HEIGHT,
		health,
		function(biter: Types.TBody, damage: number): number
			return onBitten(statue, biter, damage)
		end,
		function()
			statue.WardId = nil
			Statues.Remove(statue, false)
		end
	)
	if not statue.WardId then Statues.Remove(statue, false) end
end

-- A new statue of `owner`'s dropped with `ability` at `at` facing `yaw` (a TField.WardSpot for that turn), landing
-- `drop` seconds after the field's clock `now`, its spot held until it lands. Their oldest breaks first when they
-- already stand GargoyleCore.LIMIT. Every client sees it fall.
function Statues.Drop(
	owner: Player,
	ownerId: number,
	ability: TData.TAbility,
	at: Vector3,
	yaw: number,
	now: number,
	drop: number
): TStatue
	local mine = Statues.Of(owner, {})
	for index = 1, #mine - GargoyleCore.LIMIT + 1 do
		Statues.Remove(mine[index], false)
	end
	repeat
		nextId = nextId % IDS + 1
	until not statues[nextId]

	local statue: TStatue = {
		Id = nextId,
		Owner = owner,
		Ability = ability,
		At = at,
		Yaw = yaw,
		DroppedAt = now,
		LandsAt = now + drop,
		IsDown = false,
		WardId = nil,
		HoldId = Field.Get().HoldWard(at, GargoyleCore.HALF, GargoyleCore.OUTLINE, yaw),
		Move = nil,
		MoveAt = now,
		MoveUntil = now,
		Air = at,
		Target = nil,
		Awakening = nil,
		AwakeUntil = 0,
		HasStruck = false,
	}
	statues[nextId] = statue
	ServerNetworkAbilities.StatueDropped.FireAll(
		nextId,
		ownerId,
		at,
		yaw,
		math.random(1, #GargoyleCore.POSES),
		drop,
		ability.BlastRadius or 0
	)
	return statue
end

-- Every statue goes, harming nothing (a new run).
function Statues.Clear()
	for _, statue in statues do
		Statues.Remove(statue, true)
	end
	table.clear(bitten)
	table.clear(biters)
end

-- `player`'s statues go (they left).
function Statues.PlayerLeft(player: Player)
	for _, statue in statues do
		if statue.Owner == player then Statues.Remove(statue, true) end
	end
end

return Statues
