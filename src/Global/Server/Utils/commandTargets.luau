-- The players a console command's `who` (CommandTypes.who) names, for every command in both places.
local Players = game:GetService("Players")
local commandContext = require(script.Parent.commandContext)
local runCheats = require(script.Parent.runCheats)

local commandTargets = {}

local ALL = "all"

-- Who `word` (lowercase, no @) names: the player of exactly that name, else of exactly that display name, else
-- everybody whose name or display name starts with it.
local function named(word: string): { Player }
	local players = Players:GetPlayers()
	for _, player in players do
		if string.lower(player.Name) == word then return { player } end
	end
	local exact, starting = {}, {}
	for _, player in players do
		local name, display = string.lower(player.Name), string.lower(player.DisplayName)
		if display == word then table.insert(exact, player) end
		if string.sub(name, 1, #word) == word or string.sub(display, 1, #word) == word then
			table.insert(starting, player)
		end
	end

	return if #exact > 0 then exact else starting
end

-- The command's runner when `who` is empty, everybody for "all", else each player named (an @ before a name is taken
-- off; several are parted by commas). A name nobody has, or that fits more than one player, names nobody at all: the
-- list comes back empty and the console says why. Each player named is off the leaderboards from now, the command having
-- helped their run, unless `isUnmarked` (the runner is marked by GlobalCommandsService's hook).
function commandTargets.Of(who: string?, isUnmarked: boolean?): { Player }
	if not who or string.match(who, "^%s*$") then
		local caller = commandContext.Player()
		return if caller then { caller } else {}
	end

	local found: { Player } = {}
	for _, part in string.split(who, ",") do
		local word = string.lower(string.match(part, "^%s*@?(.-)%s*$") or "")
		if word == "" then continue end
		local matches = if word == ALL then Players:GetPlayers() else named(word)
		if #matches == 0 then
			commandContext.Log("error", `Nobody named {part} is here.`)
			return {}
		end
		if word ~= ALL and #matches > 1 then
			local names = {}
			for index, player in matches do
				names[index] = `@{player.Name}`
			end
			commandContext.Log("error", `{part} fits {#matches} players: {table.concat(names, ", ")}.`)
			return {}
		end
		for _, player in matches do
			if not table.find(found, player) then table.insert(found, player) end
		end
	end

	if not isUnmarked then
		for _, player in found do
			runCheats.Mark(player)
		end
	end
	return found
end

-- `targets` in words, as their runner reads them: "you", "Bob", "you and Bob", "4 players".
function commandTargets.Names(targets: { Player }): string
	local caller = commandContext.Player()
	local function nameOf(player: Player): string
		return if player == caller then "you" else player.DisplayName
	end
	if #targets == 1 then return nameOf(targets[1]) end
	if #targets == 2 then return `{nameOf(targets[1])} and {nameOf(targets[2])}` end

	return `{#targets} players`
end

return commandTargets
