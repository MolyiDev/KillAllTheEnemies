-- A Decoy's marks from the throw to the last "!" (the real Kinds/Decoy on the server, Utils/decoyMarks on the client): who
-- its thrower is told of and in what order, that a story's doll tells nobody, and that the marks go one after another.
-- Run from the repo root: lune run tools/lune/decoymarks.luau "$PWD"
local process = require("@lune/process")
local H = require("./harness")(process.args[1])

local failed = 0
local function check(isRight: boolean, words: string)
	print((if isRight then "ok    " else "WRONG ") .. words)
	if not isRight then
		failed += 1
	end
end

-- ============================== The server's half ==============================

local owner = { Parent = true }
local sent: { { Player: any, Fooled: { number }, Bosses: { number } } } = {}
local function silent()
	return { FireAll = function() end }
end
H.Stub("ServerScriptService/GlobalServer/Network", {
	Server = {
		Abilities = {
			DecoyThrown = silent(),
			DecoyPopped = silent(),
			DecoyHit = silent(),
			DecoySeen = {
				Fire = function(player: any, fooled: { number }, bosses: { number })
					table.insert(sent, { Player = player, Fooled = fooled, Bosses = bosses })
				end,
			},
		},
	},
})
H.Stub("ReplicatedStorage/GlobalShared/Utils/Functions/getCharacterFeet", function()
	return vector.zero
end)
H.Stub("ReplicatedStorage/GlobalShared/Utils/Functions/getCharacterEntityFromPlayer", function() end)
H.Stub("ReplicatedStorage/GlobalShared/Core/AbilitiesCore", {
	ClampAim = function(_, aim)
		return aim
	end,
})
H.Stub("ReplicatedStorage/GlobalShared/Utils/decoyPose", {
	Of = function()
		return { Name = "Dab" }
	end,
})
H.Stub("ReplicatedStorage/GlobalShared/ECS/Worlds/World", {
	get = function()
		return {}
	end,
})

local Field = H.require("ServerScriptService/GlobalServer/Services/AbilityService/Field")
local Decoy = H.require("ServerScriptService/GlobalServer/Services/AbilityService/Kinds/Decoy")

-- Thirty monsters, each a stud further than the last by its id, given out of order; the third is gone (no feet) and the fifth a boss.
local takers = {}
for i = 30, 1, -1 do
	table.insert(takers, { Id = i, Feet = vector.create(i, 0, 0), IsGone = i == 3, IsBoss = i == 5 })
end
local wise = { { Id = 99, Feet = vector.create(9, 0, 0), IsBoss = true } }
local clock = 0
local onSeen = nil
local askedFor = 0
local field = {
	Clock = function()
		return clock
	end,
	Landing = function(_, aim)
		return aim
	end,
	SetLure = function(_, _, _, _, seen)
		onSeen = seen
	end,
	ClearLure = function() end,
	Bodies = function(_, _, out)
		return out
	end,
	Feet = function(body)
		return if body.IsGone then nil else body.Feet
	end,
	Id = function(body)
		return body.Id
	end,
	IsBoss = function(body)
		return body.IsBoss
	end,
	Unfooled = function(_, _, seconds)
		askedFor = seconds
		return wise
	end,
}
Field.Get = function()
	return field
end

local ability = { Range = 60, Radius = 44, FlightSeconds = 0.5, Duration = 6, Blows = 12 }
local caster = { Player = owner, CharacterEntity = 1, InstanceId = 7, Root = { Position = vector.zero } }
local function throw()
	onSeen = nil
	Decoy.Cast(caster, ability, vector.zero)
	Decoy.Step(clock, 0, 0)
	assert(onSeen == nil, "marked in the air")
	clock += 0.5
	Decoy.Step(clock, 0, 0)
end

throw()
assert(onSeen, "a doll that lands asks who goes for it")
onSeen(takers)
local told = sent[1]
local isInOrder = #told.Fooled == 16
for i = 2, #told.Fooled do
	isInOrder = isInOrder and told.Fooled[i] > told.Fooled[i - 1]
end
check(#sent == 1 and told.Player == owner, "its thrower alone is told, once")
check(isInOrder and told.Fooled[1] == 1, `the nearest first, 16 at the most: {table.concat(told.Fooled, " ")}`)
check(
	not table.find(told.Fooled, 3) and not table.find(told.Fooled, 5),
	"neither one that is gone nor a boss among the fooled"
)
check(#told.Bosses == 1 and told.Bosses[1] == 99, "the boss that ignores it is named")
check(math.abs(askedFor - 6) < 1e-6, "asked for as long as the doll stands")

clock += 1
wise = {}
throw()
onSeen({})
check(#sent == 1, "nothing is sent when nothing goes for it")

clock += 1
throw()
owner.Parent = nil :: any
onSeen(takers)
check(#sent == 1, "nothing is sent to a thrower who left")
owner.Parent = true

clock += 1
Decoy.Keep(owner, 20, 60)
throw()
check(onSeen == nil, "a story's doll marks nobody")

-- ============================== The client's half ==============================

local scale = 1
H.Stub("StarterPlayer/StarterPlayerScripts/GlobalClient/Controllers/GraphicsQualityController", {
	Scale = function()
		return scale
	end,
})
local decoyMarks = H.require("StarterPlayer/StarterPlayerScripts/GlobalClient/Utils/decoyMarks")
local now = 0
local shown: { { Id: number, At: number } } = {}
-- Those out of view are passed over.
local hidden = {}
local function show(id: number): boolean
	if hidden[id] then return false end
	table.insert(shown, { Id = id, At = now })
	return true
end
local function play(ids: { number }, dt: number)
	table.clear(shown)
	decoyMarks.Start(ids, show)
	for _ = 1, math.ceil(3 / dt) do
		now += dt
		decoyMarks.Step(dt)
	end
end
local function leastGap(): number
	local least = math.huge
	for i = 2, #shown do
		least = math.min(least, shown[i].At - shown[i - 1].At)
	end
	return least
end

local ids = {}
for i = 1, 16 do
	ids[i] = i
end
for _, fps in { 144, 60, 24, 8 } do
	play(ids, 1 / fps)
	local last = shown[#shown]
	check(
		#shown == 10 and shown[1].Id == 1 and last.Id == 10 and leastGap() >= 0.089,
		string.format(
			"%d fps: %d marks in turn, %.3f s apart at the least, all in %.2f s",
			fps,
			#shown,
			leastGap(),
			last.At - shown[1].At
		)
	)
end
hidden = { [1] = true, [4] = true }
play(ids, 1 / 60)
check(#shown == 10 and shown[1].Id == 2, "those out of view are passed over, others marked in their place")
hidden = {}
scale = 0.4
play(ids, 1 / 60)
check(#shown == 4, `lowest graphics: {#shown} marks`)
scale = 1.6
play(ids, 1 / 60)
check(#shown == 10, `highest graphics: {#shown} marks`)

print(if failed == 0 then "decoymarks: all right" else `decoymarks: {failed} wrong`)
process.exit(if failed == 0 then 0 else 1)
