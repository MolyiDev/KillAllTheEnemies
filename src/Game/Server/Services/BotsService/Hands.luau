-- What a bot does with its hands besides shooting (BotsService): it answers a hand a player holds out near it, waves back,
-- copies a dance others can join, and now and then holds a hand out itself, for a dap or rock paper scissors, when
-- nothing is to be shot. A teammate who plays goes first: a bot leaves a hand to them for a while.
-- It stands still for all of it, looking at who it is for, and where a pair leaves it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local EmotesService = require(ServerScriptService.GlobalServer.Services.EmotesService)
local RoundService = require(script.Parent.Parent.RoundService)
local Types = require(script.Parent.Types)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EmotesCore = require(ReplicatedStorage.GlobalShared.Core.EmotesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)
local TData = require(ReplicatedStorage.Types.TData)

local Tune = table.freeze({
	-- A bot answers this long after the hand is held out (game seconds): sooner alone with its player, later with somebody
	-- else there who might.
	ANSWER_LEAST = 0.45,
	ANSWER_MOST = 1,
	OTHERS_FIRST = 2.5,
	-- Within this of the hand (studs): a little less than the two may be apart (EmotesCore.REACH), as both move meanwhile.
	NEAR = 13,
	-- One of its own: the odds as a wave is cleared and as a rest opens, how long a hand waits after that, and no sooner
	-- than so long after the last.
	OFFER_WAVE = 0.3,
	OFFER_REST = 0.8,
	OFFER_LEAST = 1.5,
	OFFER_MOST = 4,
	OFFER_EVERY = 45,
	-- An offer nothing came of in this long is dropped.
	OFFER_STALE = 14,
})

type TAnswer = { Member: Types.TMember, Player: Player, Emote: TData.TEmote, At: number }

local Hands = {}

local current: { Types.TMember } = {}
local answers: { TAnswer } = {}
local offerAt: number? = nil
local lastOfferAt = -math.huge
local random = Random.new()

-- `player`'s body while it stands, nil down or loading.
function Hands.EntityOf(player: Player): any
	local entity = getCharacterEntityFromPlayer(player)
	return if entity and World:has(entity, Tags.Alive) then entity else nil
end

local function rootOf(player: Player): BasePart?
	local entity = Hands.EntityOf(player)
	return if entity then World:get(entity, Components.HumanoidRootPart) else nil
end

local function isIdle(member: Types.TMember): boolean
	return TimeCore.GameClock >= member.Gunner.FreeAt and not EmotesService.IsPlaying(member.Actor)
end

-- It stands where it is until `untilAt`, turned to `to`.
local function face(member: Types.TMember, to: Vector3, untilAt: number)
	local gunner = member.Gunner
	local way = Vector3.new(to.X - gunner.At.x, 0, to.Z - gunner.At.z)
	if way.Magnitude > 0.1 then gunner.Yaw = math.atan2(way.X, way.Z) end
	gunner.FreeAt, gunner.IsWalking, gunner.Target = untilAt, false, nil
end

-- The idle bots within NEAR of `at`, the nearest first.
local function idleNear(at: Vector3): { Types.TMember }
	local near: { Types.TMember } = {}
	local far: { [Types.TMember]: number } = {}
	for _, member in current do
		local away = (member.Actor.Root.Position - at).Magnitude
		if away > Tune.NEAR or not isIdle(member) then continue end
		far[member] = away
		table.insert(near, member)
	end
	table.sort(near, function(a, b)
		return far[a] < far[b]
	end)
	return near
end

local function isAnybodyElseNear(player: Player, at: Vector3): boolean
	for _, other in Players:GetPlayers() do
		local root = if other ~= player then rootOf(other) else nil
		if root and (root.Position - at).Magnitude <= EmotesCore.REACH then return true end
	end
	return false
end

local function onPlayed(player: Player, emote: TData.TEmote)
	local root = rootOf(player)
	if not root or #current == 0 then return end
	local isPair, isWave = emote.Kind == "Pair", emote.Id == EEmotesIds.Wave
	if not isPair and not isWave and not emote.Joins then return end
	local wait = if isPair and isAnybodyElseNear(player, root.Position) then Tune.OTHERS_FIRST else 0
	-- One hand takes one; a wave the nearest; a dance whoever is about.
	for index, member in idleNear(root.Position) do
		if index > 1 and not emote.Joins then break end
		local at = TimeCore.GameClock + wait + random:NextNumber(Tune.ANSWER_LEAST, Tune.ANSWER_MOST) * index
		table.insert(answers, { Member = member, Player = player, Emote = emote, At = at })
	end
end

local function answer(one: TAnswer)
	local root = rootOf(one.Player)
	if not root or not isIdle(one.Member) then return end
	local now = TimeCore.GameClock
	if one.Emote.Id == EEmotesIds.Wave then
		if EmotesService.PlayAs(one.Member.Actor, one.Emote) then
			face(one.Member, root.Position, now + one.Emote.Seconds)
		end
		return
	end
	if not EmotesService.AnswerAs(one.Member.Actor, one.Player) then return end
	-- A pair's own place is set as it begins (onPaired).
	if one.Emote.Joins then face(one.Member, root.Position, now + one.Emote.Seconds) end
end

-- A pair with `actor` in it: they stand where it leaves them (`mark`, across the floor) until it is over in `seconds`.
local function onPaired(actor: EmotesService.TBotActor, player: Player, mark: Vector3, seconds: number)
	local member = current[actor.Bot]
	local root = rootOf(player)
	if not member or member.Actor ~= actor or not root then return end
	face(member, root.Position, TimeCore.GameClock + seconds)
	local at = member.Gunner.At
	member.Gunner.At = vector.create(mark.X, at.y, mark.Z)
end

local function offer(leaderOf: (Types.TMember) -> Player?)
	local dap, throws = DataCore.Emotes.ById[EEmotesIds.Dap], DataCore.Emotes.ById[EEmotesIds.RockPaperScissors]
	local start = random:NextInteger(1, #current)
	for step = 0, #current - 1 do
		local member = current[(start + step - 1) % #current + 1]
		local leader = leaderOf(member)
		local root = if leader then rootOf(leader) else nil
		if not leader or not root or not isIdle(member) or member.Gunner.Target then continue end
		if (root.Position - member.Actor.Root.Position).Magnitude > Tune.NEAR then continue end
		if EmotesService.IsPlaying(leader) then continue end
		local emote = if random:NextNumber() < 0.5 then dap else throws
		if not EmotesService.PlayAs(member.Actor, emote) then continue end
		face(member, root.Position, TimeCore.GameClock + EmotesCore.OFFER_SECONDS)
		lastOfferAt = TimeCore.GameClock
		offerAt = nil
		return
	end
end

local function owe(odds: number)
	local now = TimeCore.GameClock
	if #current == 0 or now - lastOfferAt < Tune.OFFER_EVERY or random:NextNumber() > odds then return end
	offerAt = now + random:NextNumber(Tune.OFFER_LEAST, Tune.OFFER_MOST)
end

function Hands.Step(members: { Types.TMember }, now: number, leaderOf: (Types.TMember) -> Player?)
	current = members
	for index = #answers, 1, -1 do
		local one = answers[index]
		if now < one.At then continue end
		table.remove(answers, index)
		if current[one.Member.Index] == one.Member then answer(one) end
	end
	local at = offerAt
	if not at or now < at then return end
	if now > at + Tune.OFFER_STALE then
		offerAt = nil
		return
	end
	offer(leaderOf)
end

function Hands.Clear()
	table.clear(answers)
	current = {}
	offerAt, lastOfferAt = nil, -math.huge
end

function Hands.Start()
	EmotesService.OnPlayed:Connect(onPlayed)
	EmotesService.OnBotPaired:Connect(onPaired)
	RoundService.OnRoundCleared:Connect(function()
		owe(Tune.OFFER_WAVE)
	end)
	RoundService.OnRestStarted:Connect(function()
		owe(Tune.OFFER_REST)
	end)
end

return Hands
