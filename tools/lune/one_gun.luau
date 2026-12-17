-- One gun's score as guns.luau works it out (score.luau: its kills a second over its tier's crowds, its damage a second
-- into a boss, and its kills on the wave the next step is bought), with numbers to try, without scoring every gun (a few
-- seconds a try):
--   lune run tools/lune/one_gun.luau "$PWD" "<Gun Name>" [field=value ...]
-- A field inside a table is written with a dot (Stick.Damage=20). Values split by a slash are each tried, every mix of them:
--   ... "Pistol" Damage=12/14/16
-- BOULDER_PLAIN=1 scores the Boulder on the plain rhythm (guns.luau's).
local process = require("@lune/process")
local H = require("./harness")(process.args[1])
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local Crowd = require("./crowd")(H)
local Score = require("./score")(H, Crowd)
Crowd.BoulderTimed = process.env.BOULDER_PLAIN == nil

local name = process.args[2]
local base = nil
for _, data in DataCore.Weapons.Every do
	if data.Name == name then base = data end
end
assert(base, `no gun {name}`)

-- Every mix of the values asked for, the last field's turning fastest.
local tries = { {} }
for index = 3, #process.args do
	local field, values = string.match(process.args[index], "^([%w.]+)=(.+)$")
	assert(field, `not field=value: {process.args[index]}`)
	local grown = {}
	for _, try in tries do
		for value in string.gmatch(values, "[^/]+") do
			local more = table.clone(try)
			table.insert(more, { Field = field, Value = tonumber(value) or value })
			table.insert(grown, more)
		end
	end
	tries = grown
end

local function withFields(try)
	local gun = table.clone(base)
	local words = {}
	for _, set in try do
		local part, field = string.match(set.Field, "^(%w+)%.(%w+)$")
		if part then
			gun[part] = table.clone(gun[part])
			gun[part][field] = set.Value
		else
			gun[set.Field] = set.Value
		end
		table.insert(words, `{set.Field}={set.Value}`)
	end
	return gun, table.concat(words, " ")
end

for _, try in tries do
	local gun, words = withFields(try)
	gun = Score.Shape(gun)
	local score, kills = Score.Of(gun)
	local cells = {}
	for index, count in kills do
		cells[index] = string.format("%5.2f", count)
	end
	local crowd = Score.STEPS[gun.Tier + 1]
	print(
		string.format(
			"%-14s %-30s %5.2f | %s | boss %4.0f%s",
			name,
			words,
			score,
			table.concat(cells, " "),
			Score.BossDps(gun),
			if crowd then string.format(" | wave %d %5.2f", crowd[1], Score.Kills(gun, crowd)) else ""
		)
	)
end
