-- How a last-tier weapon feels in a run's first waves (bought on a weapon pad): each gun's seconds to clear a wave and
-- the health the wave takes from a player who stands still, beside the starters' on the same wave. At its first level, so
-- a pad's (at the top one) is a little better still. A weapon paid for on wave 1 has to run over it.
--   lune run tools/lune/early.luau "$PWD" [wave ...]
local process = require("@lune/process")
local H = require("./harness")(process.args[1])
local LoadoutCore = H.require("ReplicatedStorage/GlobalShared/Core/LoadoutCore")
local RoundCore = H.require("ReplicatedStorage/Shared/Core/RoundCore")
local Crowd = require("./crowd")(H)
local Score = require("./score")(H, Crowd)

local SEEDS = 4
local waves = {}
for index = 2, #process.args do
	table.insert(waves, tonumber(process.args[index]))
end
if #waves == 0 then waves = { 1, 2, 3, 5, 8 } end

local function row(gun)
	local shaped = Score.Shape(gun)
	local cells = {}
	for _, wave in waves do
		local seconds, hurt = 0, 0
		for seed = 1, SEEDS do
			local ran, _, taken = Crowd.Wave(shaped, wave, RoundCore.GetCount(wave, 1), seed)
			seconds += ran / SEEDS
			hurt += taken / SEEDS
		end
		table.insert(cells, string.format("%5.1f s %4.0f", seconds, hurt))
	end
	print(string.format("%-16s %s", gun.Name, table.concat(cells, " | ")))
end

print(string.format("%-16s %s", "wave", table.concat(waves, "            | ")))
for tier = 1, LoadoutCore.TIERS - 1 do
	row(LoadoutCore.Starters[tier])
end
print("")
for _, gun in LoadoutCore.ByTier[LoadoutCore.TIERS] do
	row(gun)
end
