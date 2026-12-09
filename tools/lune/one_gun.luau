-- One gun's score as guns.luau works it out (the geometric mean of its kills a second over the five crowds), with
-- numbers to try, without scoring every gun (about two seconds a try):
--   lune run tools/lune/one_gun.luau "$PWD" "<Gun Name>" [field=value ...]
-- BOULDER_PLAIN=1 scores the Boulder on the plain rhythm (guns.luau's).
local process = require("@lune/process")
local H = require("./harness")(process.args[1])
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local Crowd = require("./crowd")(H)
Crowd.BoulderTimed = process.env.BOULDER_PLAIN == nil

local CROWDS = { { 4, 20 }, { 8, 6 }, { 8, 20 }, { 8, 45 }, { 12, 45 } }
local SEEDS = 4

local name = process.args[2]
local gun = nil
for _, data in DataCore.Weapons.Every do
	if data.Name == name then gun = table.clone(data) end
end
assert(gun, `no gun {name}`)
for index = 3, #process.args do
	local field, value = string.match(process.args[index], "^(%w+)=(.+)$")
	assert(field, `not field=value: {process.args[index]}`)
	gun[field] = tonumber(value) or value
end

local cells, logSum = {}, 0
for _, crowd in CROWDS do
	local kills = 0
	for seed = 1, SEEDS do
		kills += Crowd.Hold(gun, crowd[1], crowd[2], seed) / SEEDS
	end
	cells[#cells + 1] = string.format("%5.2f", kills)
	logSum += math.log(kills)
end
print(string.format("%-16s %5.2f | %s", name, math.exp(logSum / #CROWDS), table.concat(cells, " ")))
