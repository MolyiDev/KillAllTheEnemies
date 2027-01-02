-- The save migrations that rename the look Wing Flight to Gargoyle Flight (6 -> 7) and the Multi Pistol to the Twin Pistols (7 -> 8), run as they
-- are written in DatabaseService's MIGRATIONS.
--   lune run tools/lune/renames.luau "$PWD"
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local source = fs.readFile(process.args[1] .. "/src/Global/Server/Services/DatabaseService.luau")
local function migration(step: string): (data: any) -> any
	local at = assert(string.find(source, `-- {step}:`, 1, true), `the migration {step} is gone`)
	local from = assert(string.find(source, "function(data: any): any", at, true))
	local to = assert(string.find(source, "\n\t\tend),", from, true))
	return luau.load(luau.compile("return " .. string.sub(source, from, to) .. "\t\tend"))()
end
local migrate = migration("6 -> 7")
local WAS, NOW = "Wing Flight", "Gargoyle Flight"
local checks, failed = 0, 0
local function is(ok: boolean, what: string)
	checks += 1
	if ok then return end
	failed += 1
	print("FAIL", what)
end
local function has(value: any, name: string): boolean
	if value == name then return true end
	if type(value) ~= "table" then return false end
	for key, inner in value do
		if key == name or has(inner, name) then return true end
	end
	return false
end
local function frozen(value: any): any
	for _, inner in value do
		if type(inner) == "table" then frozen(inner) end
	end
	return table.freeze(value)
end
local save = frozen({
	Gems = 5,
	Equipment = {
		Owned = { ["Rex Skull"] = true },
		Equipped = { Head = "Rex Skull" },
		Looks = { Movement = WAS, Head = "Stone Horns" },
		CosmeticsOwned = { [WAS] = true, ["Stone Wings"] = true },
		CosmeticsHeldUntil = { [WAS] = 9 },
		New = { [WAS] = true },
		Colors = { [WAS] = { "a" }, ["Stone Wings"] = { "b" } },
		Adjust = { [WAS] = { 1 } },
		Outfits = { ["2"] = { Looks = { Movement = WAS }, Colors = { [WAS] = { "c" } } } },
	},
})
local new = migrate(save)
local gear = new.Equipment
is(not has(new, WAS), "the old name is left somewhere")
is(gear.Looks.Movement == NOW and gear.Looks.Head == "Stone Horns", "worn")
is(gear.CosmeticsOwned[NOW] == true and gear.CosmeticsOwned["Stone Wings"] == true, "owned")
is(gear.CosmeticsHeldUntil[NOW] == 9 and gear.New[NOW] == true, "held and new")
is(gear.Colors[NOW][1] == "a" and gear.Colors["Stone Wings"][1] == "b" and gear.Adjust[NOW][1] == 1, "paint and place")
is(gear.Outfits["2"].Looks.Movement == NOW and gear.Outfits["2"].Colors[NOW][1] == "c", "an outfit")
is(gear.Owned["Rex Skull"] == true and gear.Equipped.Head == "Rex Skull" and new.Gems == 5, "the rest kept")
is(save.Equipment.Looks.Movement == WAS, "the old save changed")
for _, bare in { {}, { Equipment = {} }, { Equipment = { Owned = {}, Equipped = {} } } } do
	is(pcall(migrate, frozen(bare)), "a save without them")
end

do
	local toTwins = migration("7 -> 8")
	local OLD, TWINS = "Multi Pistol", "Twin Pistols"
	local old = frozen({
		Gems = 5,
		Cheated = { [`Gun:{OLD}`] = 2, ["Gun:UZI"] = 1 },
		Loadout = {
			Owned = { [OLD] = 4, UZI = 2 },
			Equipped = { ["1"] = OLD, ["2"] = "SMG" },
			Shown = OLD,
			Skins = { [OLD] = "Gold" },
			SkinsOwned = { [OLD] = { Gold = true } },
			Paints = { [OLD] = { "a", "b", "c" }, UZI = { "d" } },
			HasGold = true,
		},
	})
	local now = toTwins(old)
	local guns = now.Loadout
	is(not has(now, OLD) and now.Cheated[`Gun:{OLD}`] == nil, "the old weapon is left somewhere")
	is(guns.Owned[TWINS] == 4 and guns.Owned.UZI == 2, "owned at its level")
	is(guns.Equipped["1"] == TWINS and guns.Equipped["2"] == "SMG" and guns.Shown == TWINS, "equipped and on the back")
	is(guns.Skins[TWINS] == "Gold" and guns.SkinsOwned[TWINS].Gold == true and guns.HasGold == true, "its gold")
	is(guns.Paints[TWINS] == nil and guns.Paints.UZI[1] == "d", "its paint let go, the others' kept")
	is(
		now.Cheated[`Gun:{TWINS}`] == 2 and now.Cheated["Gun:UZI"] == 1 and now.Gems == 5,
		"what commands gave, and the rest"
	)
	is(old.Loadout.Owned[OLD] == 4, "the old save changed")
	local both = toTwins(frozen({ Loadout = { Owned = { [OLD] = 2, [TWINS] = 5 }, Equipped = {} } }))
	is(both.Loadout.Owned[TWINS] == 5 and both.Loadout.Owned[OLD] == nil, "both owned: the higher level")
	for _, bare in { {}, { Loadout = {} }, { Loadout = { Owned = {}, Equipped = {} } } } do
		is(pcall(toTwins, frozen(bare)), "a save without it")
	end
end
print(`{checks} checks, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
