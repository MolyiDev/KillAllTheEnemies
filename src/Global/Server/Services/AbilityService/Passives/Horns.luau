-- The Horns passive: a holder on the move shoulders aside the bodies they walk into, so they are never boxed in. A
-- shove (TField.Push), no damage; a holder an ultimate has grown reaches and throws further.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Network = require(ServerScriptService.GlobalServer.Network)
local Empower = require(script.Parent.Parent.Empower)
local Field = require(script.Parent.Parent.Field)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local Tune = table.freeze({
	-- Looked for this often (game seconds), by a holder moving at least MIN_SPEED studs a second.
	EVERY = 0.1,
	MIN_SPEED = 6,
	-- A body whose side is within REACH of the holder's middle (times their size), not behind them, on their floor
	-- (the holder's hips within HEIGHT of its feet), is shoved SHOVE studs (times their size) out of their way and a
	-- little on along it (AHEAD of the sideways part), and not again for AGAIN seconds.
	REACH = 2.4,
	HEIGHT = 7,
	SHOVE = 5,
	AHEAD = 0.35,
	AGAIN = 0.6,
	-- The widest body's half width: the spatial hash keeps a body by its middle.
	MAX_BODY_RADIUS = 4,
})

local Horns = {}

local accumulator = 0
-- The game clock each body may be shoved again at.
local shovedUntil: { [Types.TBody]: number } = {}

-- Scratch, reused so a look allocates nothing.
local candidates: { Types.TBody } = {}
local one: { Types.TBody } = table.create(1)

local function shoulder(holder: Types.TCaster, now: number)
	local root = holder.Root
	local humanoid = World:get(holder.CharacterEntity, Components.Humanoid)
	if not humanoid then return end
	local velocity = root.AssemblyLinearVelocity
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local speed = flat.Magnitude
	if speed < Tune.MIN_SPEED then return end

	local way = flat / speed
	local size = Empower.SizeOf(holder.Player, now)
	local reach = Tune.REACH * size
	local feet = getCharacterFeet(root, humanoid, 0)
	local field = Field.Get()
	local nearest: vector? = nil

	field.Bodies(Vector3.new(feet.x, feet.y, feet.z), reach + Tune.MAX_BODY_RADIUS, candidates)
	for _, body in candidates do
		if (shovedUntil[body] or 0) > now or field.IsBoss(body) then continue end
		local position = field.Feet(body)
		local aim = field.Shape(body)
		if not position or not aim or math.abs(position.y - feet.y) > Tune.HEIGHT then continue end
		local dx, dz = position.x - feet.x, position.z - feet.z
		local near = reach + aim.z
		if dx * dx + dz * dz > near * near or dx * way.X + dz * way.Z < 0 then continue end

		local across = dz * way.X - dx * way.Z
		local out = Vector3.new(-way.Z, 0, way.X) * (if across >= 0 then 1 else -1) + way * Tune.AHEAD
		shovedUntil[body] = now + Tune.AGAIN
		one[1] = body
		field.Push(one, out, Tune.SHOVE * size)
		nearest = nearest or position
	end

	if nearest then ServerNetworkAbilities.HornsShoved.FireAll(holder.InstanceId, nearest :: any, size) end
end

function Horns.Step(now: number, dt: number, holders: { Types.TCaster })
	accumulator += dt
	if accumulator < Tune.EVERY then return end
	accumulator = 0
	for _, holder in holders do
		shoulder(holder, now)
	end
end

function Horns.Clear()
	table.clear(shovedUntil)
end

function Horns.BodyRemoving(body: Types.TBody)
	shovedUntil[body] = nil
end

return Horns :: Types.TPassive
