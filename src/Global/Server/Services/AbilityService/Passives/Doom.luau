-- The Doom passive: a skull hangs over the toughest body near each holder (a boss before anything else), and that
-- body takes more from everybody (TField.Curse) and is what hunts the Doomed go for first (the Doomed leaf). The mark
-- stays where it is until its body dies, walks out of reach or is clearly outdone (LichCore.Doom). A marked body that
-- dies leaves a pile of bones where it fell (the Corpses leaf), two if a Grasp of the Grave killed it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Network = require(ServerScriptService.GlobalServer.Network)
local Corpses = require(script.Parent.Parent.Corpses)
local Doomed = require(script.Parent.Parent.Doomed)
local Field = require(script.Parent.Parent.Field)
local LichCore = require(ReplicatedStorage.GlobalShared.Core.LichCore)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local DoomTune = LichCore.Doom

local Tune = table.freeze({
	-- A boss outweighs any body that is not one.
	BOSS_WEIGHT = 1e9,
})

-- The body marked, its holder's character, when its curse was last laid and where the body stood at the last look.
type TMark = { Body: Types.TBody, InstanceId: number, CursedAt: number, Feet: vector }

local Doom = {}

local accumulator = 0
local marks: { [Player]: TMark } = {}
-- The holders seen this look: a mark whose holder is not among them is taken off.
local seen: { [Player]: true } = {}

-- Scratch, reused so a look allocates nothing.
local candidates: { Types.TBody } = {}
local one: { Types.TBody } = table.create(1)
local places: { vector } = {}

local function unmark(player: Player)
	local mark = marks[player]
	if not mark then return end
	marks[player] = nil
	Doomed.SetMarked(mark.Body, false)
	ServerNetworkAbilities.DoomMoved.FireAll(mark.InstanceId, 0)
end

-- `player`'s marked body died: its bones where it fell (PILES, GRASPED_PILES for a Grasp's kill), and the mark off.
local function fallen(player: Player, mark: TMark, now: number)
	local field = Field.Get()
	local feet = field.Feet(mark.Body) or mark.Feet
	local count = if Corpses.WasGrasped(mark.Body, now) then DoomTune.GRASPED_PILES else DoomTune.PILES
	table.clear(places)
	for index = 1, count do
		local turn = index * 2.39996
		local out = if count > 1 then DoomTune.PILE_APART / 2 else 0
		places[index] = feet + vector.create(math.cos(turn), 0, math.sin(turn)) * out
	end
	Corpses.Lay(places, Corpses.DOOM, LichCore.Lance.PILE_SPIKES, DoomTune.PILE_SECONDS, now)
	unmark(player)
end

-- How much a body weighs as the toughest: its max health, a boss over everything.
local function weigh(body: Types.TBody): number
	local field = Field.Get()
	return field.MaxHealth(body) + (if field.IsBoss(body) then Tune.BOSS_WEIGHT else 0)
end

local function look(holder: Types.TCaster, now: number)
	local field = Field.Get()
	local player = holder.Player
	local origin = holder.Root.Position
	local reach2 = DoomTune.REACH * DoomTune.REACH
	local mark: TMark? = marks[player]
	if mark and not field.IsLiving(mark.Body) then
		fallen(player, mark, now)
		mark = nil
	end
	local current = if mark then mark.Body else nil
	local isCurrentNear = false
	local best: Types.TBody? = nil
	local bestWeight, bestDistance2 = 0, math.huge

	field.Bodies(origin, DoomTune.REACH * DoomTune.KEEP, candidates)
	for _, body in candidates do
		local feet = field.Feet(body)
		if not feet or not field.IsLiving(body) then continue end
		if body == current then isCurrentNear = true end
		local dx, dz = feet.x - origin.X, feet.z - origin.Z
		local distance2 = dx * dx + dz * dz
		if distance2 > reach2 then continue end
		local weight = weigh(body)
		if weight < bestWeight or (weight == bestWeight and distance2 >= bestDistance2) then continue end
		best, bestWeight, bestDistance2 = body, weight, distance2
	end

	-- The mark stays on its body unless that one is gone or clearly outdone.
	if current and isCurrentNear and bestWeight <= weigh(current) * DoomTune.STEAL then best = current end
	if not best then
		unmark(player)
		return
	end

	if best ~= current then
		if mark then Doomed.SetMarked(mark.Body, false) end
		local made: TMark = { Body = best, InstanceId = holder.InstanceId, CursedAt = -math.huge, Feet = vector.zero }
		mark = made
		marks[player] = made
		Doomed.SetMarked(best, true)
		ServerNetworkAbilities.DoomMoved.FireAll(holder.InstanceId, field.Id(best) or 0)
	end
	if not mark then return end
	mark.Feet = field.Feet(best) or mark.Feet

	one[1] = best
	Doomed.Add(one, now + DoomTune.HOLD)
	-- The curse is held, not laid each look: it lasts HOLD, and is told to the clients when it is laid.
	if now - mark.CursedAt < DoomTune.HOLD * 0.5 then return end
	mark.CursedAt = now
	local stacks = if field.IsBoss(best) then DoomTune.BOSS_STACKS else DoomTune.STACKS
	field.Curse(one, stacks, DoomTune.HOLD)
end

function Doom.Step(now: number, dt: number, holders: { Types.TCaster })
	accumulator += dt
	if accumulator < DoomTune.EVERY then return end
	accumulator = 0

	table.clear(seen)
	for _, holder in holders do
		seen[holder.Player] = true
		look(holder, now)
	end
	for player in marks do
		if not seen[player] then unmark(player) end
	end
end

function Doom.Clear()
	for player in marks do
		unmark(player)
	end
	Doomed.Clear()
end

function Doom.PlayerLeft(player: Player)
	unmark(player)
end

function Doom.BodyRemoving(body: Types.TBody)
	local field = Field.Get()
	for player, mark in marks do
		if mark.Body ~= body then continue end
		if field.IsLiving(body) then
			unmark(player)
		else
			fallen(player, mark, field.Clock())
		end
	end
	Doomed.Forget(body)
end

return Doom :: Types.TPassive
