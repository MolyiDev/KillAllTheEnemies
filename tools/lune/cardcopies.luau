-- The shop's live cards run fresh copies of the effects modules (Show/CardCopies), each requiring the others as siblings:
-- a module that requires one its card does not copy breaks the card. Names every sibling a card's list leaves out:
--   lune run tools/lune/cardcopies.luau "$PWD"
local fs = require("@lune/fs")
local process = require("@lune/process")

local root = process.args[1] or "."
local CARDS = root .. "/src/Lobby/Client/Controllers/ShopController/Stage/Show"
local UTILS = root .. "/src/Global/Client/Utils"
-- CardCopies puts its own stand-in beside the copies.
local GIVEN = { fxBudget = true }

local cards, problems = 0, 0
local function fail(words: string)
	problems += 1
	print("FAIL", words)
end

for _, file in fs.readDir(CARDS) do
	local card = string.match(file, "^(%w+)%.luau$")
	local source = if card then fs.readFile(`{CARDS}/{file}`) else ""
	if not string.find(source, "CardCopies.New(", 1, true) or card == "CardCopies" then continue end
	cards += 1
	local list = string.match(source, "local COPIED = table%.freeze%((%b{})%)")
	if not list then
		fail(`{card}: no COPIED list found`)
		continue
	end

	local copied: { [string]: boolean } = {}
	for name in string.gmatch(list, '"(%w+)"') do
		copied[name] = true
	end
	for name in copied do
		local path = `{UTILS}/{name}.luau`
		if not fs.isFile(path) then
			fail(`{card} copies {name}, which is not in Utils`)
			continue
		end
		for line in string.gmatch(fs.readFile(path), "[^\n]+") do
			if string.match(line, "^%s*%-%-") then continue end
			-- Out of its folder a copy finds nothing (kitLayers asked GraphicsQualityController so, and no card was drawn).
			if string.find(line, "require(script.Parent.Parent", 1, true) then
				fail(`{card}: {name} requires what is no sibling: {line}`)
			end
			local sibling = string.match(line, "require%(script%.Parent%.(%w+)%)")
				or string.match(line, 'require%(script%.Parent:WaitForChild%("(%w+)"%)%)')
			if sibling and not copied[sibling] and not GIVEN[sibling] then
				fail(`{card}: {name} requires {sibling}, which it does not copy`)
			end
		end
	end
end

if cards == 0 then fail("no card found: has Show moved?") end
print(`{cards} cards checked, {problems} problems`)
process.exit(if problems > 0 then 1 else 0)
