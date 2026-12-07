-- The Stone Heart passive: a monster that bites one of its holder's statues, or its holder, who is a statue too, breaks
-- its teeth on stone. It takes a chip of damage in its holder's name and walks slowed for a while, and every client sees
-- chips knocked off the stone into its face, a statue knocked by the bite (Abilities.StatueBitten, one a statue a
-- frame; Abilities.GargoyleBitten, one a holder a frame). Read off the bites Statues keeps and the blows
-- AbilityService.Struck hands on; a bite on a statue whose owner does not hold it still shows, and costs the biter
-- nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Network = require(ServerScriptService.GlobalServer.Network)
local Field = require(script.Parent.Parent.Field)
local Statues = require(script.Parent.Parent.Statues)
local GargoyleCore = require(ReplicatedStorage.GlobalShared.Core.GargoyleCore)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local HeartTune = GargoyleCore.Heart

local StoneHeart = {}

-- Blows on players since the last step: the player struck and the monster, in pairs.
local struckPlayers: { Player } = {}
local struckBodies: { Types.TBody } = {}

-- Scratch, reused: each statue or holder bitten this frame and its biters, and who holds the passive now.
local byStatue: { [Statues.TStatue]: { Types.TBody } } = {}
local byHolder: { [Types.TCaster]: { Types.TBody } } = {}
local holding: { [Player]: Types.TCaster } = {}
local spare: { { Types.TBody } } = {}

-- Kept only for a player who held it last step: every blow in a match comes through here, a Gargoyle's or not.
function StoneHeart.Struck(player: Player, body: Types.TBody)
	if not holding[player] then return end
	local count = #struckPlayers + 1
	struckPlayers[count] = player
	struckBodies[count] = body
end

-- The ids of `list` on the wire.
local function idsOf(field: Types.TField, list: { Types.TBody }): { number }
	local ids = table.create(#list)
	local count = 0

	for _, body in list do
		local id = field.Id(body)
		if not id then continue end
		count += 1
		ids[count] = id
	end

	return ids
end

-- `key`'s list of biters this frame, made from a spare one at its first.
local function biterList<K>(lists: { [K]: { Types.TBody } }, key: K): { Types.TBody }
	local list = lists[key]
	if list then return list end
	list = table.remove(spare) or {}
	lists[key] = list
	return list
end

local function answerStatues(field: Types.TField)
	local bitten, biters = Statues.TakeBites()
	if #bitten == 0 then return end

	for index, statue in bitten do
		local list = biterList(byStatue, statue)
		local biter = biters[index]
		if field.IsLiving(biter) and not table.find(list, biter) then list[#list + 1] = biter end
	end

	for statue, list in byStatue do
		byStatue[statue] = nil
		if #list > 0 then
			ServerNetworkAbilities.StatueBitten.FireAll(statue.Id, idsOf(field, list))
			local holder = holding[statue.Owner]
			if holder then
				field.Damage(holder.CharacterEntity, list, HeartTune.DAMAGE)
				field.Slow(list, HeartTune.SLOW, HeartTune.SLOW_SECONDS)
			end
		end
		table.clear(list)
		spare[#spare + 1] = list
	end
end

-- Whether `body`'s blow on `holder` is a bite: a living monster up close, never a boss (a statue answers none).
local function isBite(field: Types.TField, holder: Types.TCaster, body: Types.TBody): boolean
	if not field.IsLiving(body) or field.IsBoss(body) then return false end
	local feet = field.Feet(body)
	local shape = field.Shape(body)
	if not feet or not shape then return false end
	local middle = holder.Root.Position
	if math.abs(middle.Y - feet.y) > HeartTune.HEIGHT then return false end
	local dx, dz = middle.X - feet.x, middle.Z - feet.z
	local reach = HeartTune.REACH + shape.z
	return dx * dx + dz * dz <= reach * reach
end

local function answerHolders(field: Types.TField)
	if #struckPlayers == 0 then return end

	for index, player in struckPlayers do
		local holder = holding[player]
		local body = struckBodies[index]
		if not holder or not isBite(field, holder, body) then continue end
		local list = biterList(byHolder, holder)
		if not table.find(list, body) then list[#list + 1] = body end
	end
	table.clear(struckPlayers)
	table.clear(struckBodies)

	for holder, list in byHolder do
		byHolder[holder] = nil
		ServerNetworkAbilities.GargoyleBitten.FireAll(holder.InstanceId, idsOf(field, list))
		field.Damage(holder.CharacterEntity, list, HeartTune.DAMAGE)
		field.Slow(list, HeartTune.SLOW, HeartTune.SLOW_SECONDS)
		table.clear(list)
		spare[#spare + 1] = list
	end
end

function StoneHeart.Step(_: number, _: number, holders: { Types.TCaster })
	local field = Field.Get()
	table.clear(holding)
	for _, holder in holders do
		holding[holder.Player] = holder
	end

	answerStatues(field)
	answerHolders(field)
end

function StoneHeart.Clear()
	table.clear(struckPlayers)
	table.clear(struckBodies)
end

return StoneHeart :: Types.TPassive
