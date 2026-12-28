-- Headless check of the shop's free trials (TrialsCore), through the real freeTrials and ShopService: COLORS lasts a
-- day, once a player, never once held and only with something of theirs to paint; its question waits for its end; bought during it, the pass is granted with
-- nothing paid back as Gems and the trial settled with no question. Run after changing TrialsCore or freeTrials.
--   lune run tools/lune/trials.luau "$PWD"
local process = require("@lune/process")

local H = require("./harness")(process.args[1])
local Signal = H.require("ReplicatedStorage/Packages/Signal")
local GLOBAL_SERVER = "ServerScriptService/GlobalServer/"

local failures = 0
local function check(ok: any, what: string)
	if ok then return end
	failures += 1
	print(`  FAIL: {what}`)
end

local function clone(value: any): any
	if type(value) ~= "table" then return value end
	local out = {}
	for key, inner in value do
		out[key] = clone(inner)
	end
	return out
end

local nothing
nothing = setmetatable({}, {
	__index = function()
		return nothing
	end,
	__call = function()
		return nothing
	end,
})
for _, name in { "EGamePasses", "EProducts" } do
	local path = `ReplicatedStorage/Types/Enums/{name}`
	local ids = clone(H.require(path))
	local standIn = 1
	for key, id in ids do
		if id ~= 0 then continue end
		ids[key] = standIn
		standIn += 1
	end
	H.Stub(path, ids)
end
H.StubService("Players", {
	PlayerRemoving = Signal.new(),
	PlayerAdded = Signal.new(),
	GetPlayers = function()
		return {}
	end,
})
local current: any = nil
local told: { Refund: number }? = nil
H.Stub(`{GLOBAL_SERVER}Services/DatabaseService`, {
	DeepClone = clone,
	OnProfileChanged = Signal.new(),
	Get = function()
		return current
	end,
	Update = function(_, mutate)
		return mutate(current) ~= false
	end,
})
H.Stub(`{GLOBAL_SERVER}Services/PurchasesService`, {
	Register = function() end,
	WaitBeforeGrant = function() end,
})
H.Stub(`{GLOBAL_SERVER}Services/VisitsService`, { Note = function() end })
H.Stub(`{GLOBAL_SERVER}Services/AnalyticsEventsService`, { SetSource = function() end, LogOffer = function() end })
local passBought = Signal.new()
H.StubService("MarketplaceService", {
	PromptGamePassPurchaseFinished = passBought,
	GetPassOwnershipAsync = function()
		return { Owned = true, Active = true }
	end,
})
H.StubService("DataStoreService", {
	GetDataStore = function()
		return {}
	end,
})
H.Stub(`{GLOBAL_SERVER}NetworkMeta`, {
	Server = setmetatable({
		Shop = setmetatable({
			Granted = {
				Fire = function(_, _, _, refund)
					told = { Refund = refund }
				end,
			},
		}, getmetatable(nothing)),
	}, getmetatable(nothing)),
	Client = nothing,
})
H.Stub(`{GLOBAL_SERVER}Network`, { Server = nothing, Client = nothing })

local ShopCore = H.require("ReplicatedStorage/GlobalShared/Core/ShopCore")
local EquipmentCore = H.require("ReplicatedStorage/GlobalShared/Core/EquipmentCore")
local TrialsCore = H.require("ReplicatedStorage/GlobalShared/Core/TrialsCore")
local EClassesIds = H.require("ReplicatedStorage/Types/Enums/Data/EClassesIds")
local freeTrials = H.require(`{GLOBAL_SERVER}Utils/freeTrials`)
local ShopService = H.require(`{GLOBAL_SERVER}Services/ShopService`)
ShopService.OnStart()
local PLAYER = { UserId = 1, Parent = true }
ShopService.SetRestrictedOverride(PLAYER, true)

local NOW = 1_800_000_000
local COLORS = ShopCore.ByName.Colors

-- A player owning one piece COLORS paints (`isBare`: nothing at all).
local function profileOf(isBare: boolean?): any
	local save = clone(EquipmentCore.EMPTY)
	if not isBare then
		for _, look in EquipmentCore.Looks do
			if look.Piece and #EquipmentCore.ColorSlotsOf(look) > 0 then
				save.Owned[look.Piece.Name] = true
				break
			end
		end
	end
	return {
		Gems = 0,
		Xp = 0,
		Level = 1,
		Loadout = { Owned = {}, Equipped = {} },
		OwnedClasses = { EClassesIds.Human },
		SelectedClass = EClassesIds.Human,
		Equipment = save,
		Entitlements = {},
		Records = {},
		Titles = { Worn = nil },
	}
end

-- Only COLORS has one.
for _, offer in ShopCore.OFFERS do
	if offer.Name == "Colors" then continue end
	check(not TrialsCore.CanStart(profileOf(), offer.Name), `{offer.Name} has a free trial`)
end

-- A day, once.
local profile = profileOf()
current = profile
check(freeTrials.Begin(profile, "Colors", NOW), "COLORS's trial did not start")
local trial = TrialsCore.Of(profile, "Colors")
check(trial and trial.EndsAt == NOW + 24 * 3600, "COLORS does not last a day")
check(TrialsCore.IsOn(trial, NOW + 23 * 3600), "COLORS is over before its day")
check(not TrialsCore.IsOn(trial, NOW + 24 * 3600), "COLORS outlives its day")
check(select(2, TrialsCore.CanStart(profile, "Colors")) == "Tried", "COLORS can be tried twice")
check(not freeTrials.Begin(profile, "Colors", NOW + 1), "COLORS started again over its own trial")
check(freeTrials.Answer(profile, "Colors") == false, "COLORS's question is answered while it is on")

-- Cut short (the console's `trials end`): over, its question waiting.
check(freeTrials.End(profile, "Colors", false), "COLORS's trial did not end")
trial = TrialsCore.Of(profile, "Colors")
check(
	trial and trial.IsOver and not trial.IsBought and not trial.IsAsked,
	"COLORS cut short is not waiting for its question"
)
check(not TrialsCore.IsOn(trial, NOW + 1), "COLORS is still on once ended")
check(freeTrials.Answer(profile, "Colors"), "COLORS's question cannot be answered once it ended")
check(freeTrials.Answer(profile, "Colors") == false, "COLORS's question is answered twice")
print("COLORS: a day, once, its question at its end")

-- Never with nothing to paint, offered as soon as a cosmetic is owned.
profile = profileOf(true)
check(select(2, TrialsCore.CanStart(profile, "Colors")) == "Bare", "COLORS can be tried with nothing to paint")
check(not freeTrials.Begin(profile, "Colors", NOW), "COLORS started with nothing to paint")
for _, look in EquipmentCore.Looks do
	if look.Cosmetic and #EquipmentCore.ColorSlotsOf(look) > 0 then
		profile.Equipment.CosmeticsOwned = { [look.Name] = true }
		break
	end
end
check(TrialsCore.CanStart(profile, "Colors"), "COLORS cannot be tried with a cosmetic to paint")

-- Never once held.
profile = profileOf()
profile.Entitlements.Colors = true
check(select(2, TrialsCore.CanStart(profile, "Colors")) == "Owned", "COLORS can be tried while held")

-- Bought during it: granted, nothing paid back, the trial settled with no question.
profile = profileOf()
current = profile
freeTrials.Begin(profile, "Colors", NOW)
told = nil
passBought:Fire(PLAYER, COLORS.GamePassId, true)
local refund = if told then told.Refund else -1
check(refund == 0, `COLORS bought during its trial paid {refund} back`)
check(ShopCore.HasPass(profile, "Colors"), "COLORS is not held once bought during its trial")
trial = TrialsCore.Of(profile, "Colors")
check(trial and trial.IsOver and trial.IsBought and trial.IsAsked, "COLORS's trial is not settled as bought")
print("COLORS: bought during its trial")

-- After the trial, an outfit painted during it is worn again with its paint kept (drawn in its own colours until COLORS
-- is bought); paint new to the player still needs the pass.
local ColorsCore = H.require("ReplicatedStorage/GlobalShared/Core/ColorsCore")
profile = profileOf()
local save = profile.Equipment
local painted = nil
for _, look in EquipmentCore.Looks do
	if look.Piece and save.Owned[look.Piece.Name] and #EquipmentCore.ColorSlotsOf(look) > 0 then
		painted = look
		break
	end
end
check(painted, "no painted look to test an outfit with")
if painted then
	local dress = EquipmentCore.DressOf(save)
	EquipmentCore.PutOn(dress, painted, nil, function()
		return true
	end)
	local paints = table.create(#EquipmentCore.ColorSlotsOf(painted), ColorsCore.FromSwatch(3))
	dress.Paints[painted.Id] = paints
	check(EquipmentCore.CanWear(save, dress, true), "the outfit cannot be worn during the trial")
	EquipmentCore.Wear(save, dress)
	save.Outfits = { ["1"] = EquipmentCore.OutfitOf(EquipmentCore.DressOf(save)) }
	-- The day over: the worn look's paint taken off, then the outfit put on again without the pass.
	save.Colors = nil
	local outfit = EquipmentCore.DressOfOutfit(save, save.Outfits["1"])
	check(EquipmentCore.CanWear(save, outfit, false), "an outfit painted during the trial cannot be worn after it")
	EquipmentCore.Wear(save, outfit)
	check(
		ColorsCore.SamePaints(EquipmentCore.PaintOf(save, painted), paints),
		"the outfit's paint is not kept once worn after the trial"
	)
	local other = EquipmentCore.CloneDress(outfit)
	other.Paints[painted.Id] = table.create(#paints, ColorsCore.FromSwatch(5))
	check(not EquipmentCore.CanWear(save, other, false), "new paint is worn without the pass")
	print("COLORS: an outfit painted during the trial is worn after it, its paint kept")
end

-- ADJUST is the pass's too: a new move needs it, one kept (worn, or in an outfit) goes back on without it, and a look put
-- back at rest never needs it.
profile = profileOf()
save = profile.Equipment
local movable = nil
for _, look in EquipmentCore.Looks do
	if look.Piece and save.Owned[look.Piece.Name] and EquipmentCore.CanAdjust(look) then
		movable = look
		break
	end
end
check(movable, "no movable look to test ADJUST with")
if movable then
	local dress = EquipmentCore.DressOf(save)
	EquipmentCore.PutOn(dress, movable, nil, function()
		return true
	end)
	local moved = EquipmentCore.RestAdjust()
	moved[1] = 80
	dress.Adjusts[movable.Id] = moved
	check(not EquipmentCore.CanWear(save, dress, false), "a new move is worn without the pass")
	check(EquipmentCore.CanWear(save, dress, true), "a move cannot be worn with the pass")
	EquipmentCore.Wear(save, dress)
	save.Outfits = { ["1"] = EquipmentCore.OutfitOf(EquipmentCore.DressOf(save)) }
	check(EquipmentCore.CanWear(save, EquipmentCore.DressOf(save), false), "a kept move cannot be worn after the trial")
	save.Adjust = nil
	local outfit = EquipmentCore.DressOfOutfit(save, save.Outfits["1"])
	check(EquipmentCore.CanWear(save, outfit, false), "an outfit moved during the trial cannot be worn after it")
	local rest = EquipmentCore.CloneDress(outfit)
	rest.Adjusts[movable.Id] = EquipmentCore.RestAdjust()
	check(EquipmentCore.CanWear(save, rest, false), "a look put back at rest needs the pass")
	local other = EquipmentCore.CloneDress(outfit)
	other.Adjusts[movable.Id][2] = 20
	check(not EquipmentCore.CanWear(save, other, false), "a move new to the player is worn without the pass")
	print("STYLE PASS: ADJUST needs it, a kept move does not")
end

if failures > 0 then
	print(`{failures} checks failed`)
	process.exit(1)
end
print("every check passed")
