-- The lava a giant's blows leave on the floor, and his pool run over its edge: who stands in it burns, on the one clock the field's
-- own lava burns by (BindField). Monsters do not: lava is floor to the crowd.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local CharacterService = require(ServerScriptService.Server.Services.CharacterService)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local EBossMoves = require(ReplicatedStorage.Types.Enums.EBossMoves)
local Escape = require(script.Parent.Escape)
local Types = require(script.Parent.Types)
local Watch = require(script.Parent.Watch)
local Ways = require(script.Parent.Ways)

local Lava = {}

local Tune = table.freeze({
	-- A new patch past the most that may lie at once cools the oldest, in this long.
	COOLS = 0.6,
	-- Higher than this over their floor nobody burns (getCharacterFeet is 2 studs up on an R6 body as it stands).
	CLEARANCE = 3.5,
	-- With no field bound (a harness, a map without one): this share of their health, this often.
	SHARE = 0.1,
	EVERY = 0.5,
})

local burntAt: { [any]: number } = {}
local field: Types.TField? = nil

function Lava.Bind(lent: Types.TField)
	field = lent
	Ways.Bind(lent)
	Escape.Bind(lent)
end

-- `most`: patches lying at once.
function Lava.New(most: number): Types.TLava
	return { Patches = {}, Ring = nil, Number = 0, Most = most }
end

-- Whoever this is stands in something that burns: on the field's clock, so that two of them never burn twice.
function Lava.Burn(entity: any)
	if field then
		field.Burn(entity)
		return
	end
	local now = TimeCore.EnemyClock
	if now < (burntAt[entity] or -math.huge) + Tune.EVERY then return end
	burntAt[entity] = now
	CharacterService.Damage(entity, (World:get(entity, Components.MaxHealth) or 100) * Tune.SHARE, nil)
end

local function coolOldest(tools: Types.TTools, body: Types.TBody, lava: Types.TLava)
	local oldest = table.remove(lava.Patches, 1)
	if not oldest then return end
	tools.FireMove(body, EBossMoves.LavaCools, oldest.Number, oldest.At, oldest.To or oldest.At, Tune.COOLS)
end

-- All of it that lies goes dark.
function Lava.CoolAll(tools: Types.TTools, body: Types.TBody, lava: Types.TLava)
	while #lava.Patches > 0 do
		coolOldest(tools, body, lava)
	end
end

-- Lava lies from now for `seconds`: a disc of radius `size` round `at`, or a strip `size` wide from `at` to `to`. Where it would
-- shut somebody in with what lies already the oldest goes first, and it does not lie at all when that is not enough.
function Lava.Lie(
	tools: Types.TTools,
	body: Types.TBody,
	lava: Types.TLava,
	at: vector,
	to: vector?,
	size: number,
	seconds: number
)
	local now = TimeCore.EnemyClock
	local patches = lava.Patches
	if #patches >= lava.Most then coolOldest(tools, body, lava) end
	local patch: Types.TPatch = {
		Number = lava.Number % 255 + 1,
		At = at,
		To = to,
		Size = size,
		From = now,
		Until = now + seconds,
	}
	local giant = body.Giant
	local isOnPlatforms = Escape.IsOn()
	while giant do
		-- On platforms a way out is jumped: it is not the walk over the floor that Ways counts.
		local isShutting = if isOnPlatforms
			then Escape.IsShutting(giant, now, patch)
			else Ways.IsShutting(lava, giant.Watch, giant.Root, patch)
		if not isShutting then break end
		if #patches == 0 then return end
		coolOldest(tools, body, lava)
	end
	lava.Number = patch.Number
	table.insert(patches, patch)
	tools.FireMove(body, EBossMoves.LavaLies, lava.Number, at, to or at, seconds, size)
end

-- His pool runs over its edge, from `reach` studs out to `to` over `seconds`, and lies there until it is let back.
function Lava.Rise(
	tools: Types.TTools,
	body: Types.TBody,
	lava: Types.TLava,
	root: vector,
	reach: number,
	to: number,
	seconds: number
)
	local speed = (to - reach) / seconds
	lava.Ring = { Reach = reach, Speed = speed, To = to, Until = math.huge }
	tools.FireMove(body, EBossMoves.PoolRises, if Escape.IsOn() then to else 0, root, root, speed, reach)
end

-- It runs back into the pool over `seconds`, burning nobody from now.
function Lava.Fall(tools: Types.TTools, body: Types.TBody, lava: Types.TLava, root: vector, seconds: number)
	if not lava.Ring then return end
	lava.Ring = nil
	tools.FireMove(body, EBossMoves.PoolFalls, 0, root, root, seconds)
end

function Lava.Step(lava: Types.TLava, watch: Types.TWatch, root: vector, now: number, dt: number)
	local patches, ring = lava.Patches, lava.Ring
	for i = #patches, 1, -1 do
		if now >= patches[i].Until then table.remove(patches, i) end
	end
	if ring then ring.Reach = math.min(ring.Reach + ring.Speed * dt, ring.To) end
	if #patches == 0 and not ring then return end

	for _, watched in watch.List do
		local feet = watched.Feet
		if watched.High - feet.y > Tune.CLEARANCE or not Watch.IsLevel(root, feet) then continue end
		local _, out = Watch.Round(root, feet)
		local isBurning = ring ~= nil and out < ring.Reach
		for _, patch in patches do
			isBurning = isBurning or Ways.IsIn(patch, feet)
		end
		if isBurning then Lava.Burn(watched.Entity) end
	end
end

-- What lies told to a player who comes late, with what is left of it.
function Lava.Tell(tools: Types.TTools, body: Types.TBody, lava: Types.TLava, root: vector, now: number, player: Player)
	for _, patch in lava.Patches do
		local left = patch.Until - now
		tools.TellMove(
			player,
			body,
			EBossMoves.LavaLies,
			patch.Number,
			patch.At,
			patch.To or patch.At,
			left,
			patch.Size
		)
	end
	local ring = lava.Ring
	if not ring then return end
	local speed = if ring.Reach < ring.To then ring.Speed else 0
	local to = if Escape.IsOn() then ring.To else 0
	tools.TellMove(player, body, EBossMoves.PoolRises, to, root, root, speed, ring.Reach)
end

return Lava
