-- What is turned off in the live game right now (MainConfig.json's Disabled; Architecture.md, "Turning something off
-- live"): a name of a kind, or a whole system. SwitchesCatalog reads the config into the set kept here, the same on the
-- server and on every client.
--
-- It only ever takes away: whoever lists, deals, drops, sells or spawns asks it BESIDE the record's own Enabled
-- (DataCore's All), never in its place. DataCore's lists stay whole, so a total counted off them (a title's "every
-- relic") does not move with a switch.
--
-- Two questions. IsOn: is it offered, dealt, dropped or spawned now. IsHeldOn: does what a player already carries count,
-- which in a match is settled as a run starts (Settle), so nothing leaves a player's hands in the middle of one.
--
-- Requires nothing but the product ids: every Core may ask it, and tools/lune loads it bare.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EProducts = require(ReplicatedStorage.Types.Enums.EProducts)

export type TKind =
	"Weapons"
	| "Classes"
	| "Maps"
	| "Missions"
	| "Difficulties"
	| "Enemies"
	| "Bosses"
	| "Events"
	| "Relics"
	| "Upgrades"
	| "Potions"
	| "Equipment"
	| "Cosmetics"
	| "Boxes"
	| "Products"
	| "Systems"
-- What is off, by kind, then Name -> true.
export type TOff = { [TKind]: { [string]: boolean } }

local SwitchesCore = {}

-- In the order MainConfig.json and the console list them.
SwitchesCore.KINDS = table.freeze({
	"Weapons",
	"Classes",
	"Maps",
	"Missions",
	"Difficulties",
	"Enemies",
	"Bosses",
	"Events",
	"Relics",
	"Upgrades",
	"Potions",
	"Equipment",
	"Cosmetics",
	"Boxes",
	"Products",
	"Systems",
} :: { TKind })

local NOTHING: { [string]: boolean } = table.freeze({}) :: any

local live: { [string]: { [string]: boolean } } = {}
local held: { [string]: { [string]: boolean } } = {}
for _, kind in SwitchesCore.KINDS do
	live[kind] = NOTHING
	held[kind] = NOTHING
end
-- Whether a change waits for Settle (a match's server), and the version of what is off, for whoever keeps something
-- worked out from it.
local isHoldingChanges = false
local observers: { () -> () } = {}
local heldObservers: { () -> () } = {}
SwitchesCore.Version = 0

-- A developer product's name by its id: what is prompted is known by its id alone. A pass is asked for by its offer
-- (ShopCore.IsOnSale).
local productNames: { [number]: string } = {}
for name, id in EProducts :: { [string]: number } do
	if id ~= 0 then productNames[id] = name end
end

function SwitchesCore.IsOn(kind: TKind, name: string): boolean
	return live[kind][name] == nil
end

-- Whether `name` still counts for a player who carries it (a weapon in a tier, the class worn, a piece, a look).
function SwitchesCore.IsHeldOn(kind: TKind, name: string): boolean
	return held[kind][name] == nil
end

-- `system`: an ESystems value.
function SwitchesCore.IsSystemOn(system: string): boolean
	return live.Systems[system] == nil
end

-- Whether a developer product may be prompted. Never asked of a receipt: what was paid for is always granted.
function SwitchesCore.IsProductOn(productId: number): boolean
	local name = productNames[productId]
	return name == nil or live.Products[name] == nil
end

-- An enemy's kind here: a boss has a list of its own.
function SwitchesCore.IsEnemyOn(enemy: { Name: string, IsBoss: boolean? }): boolean
	return live[if enemy.IsBoss then "Bosses" else "Enemies"][enemy.Name] == nil
end

-- What is off in `kind` (Name -> true): read, never written.
function SwitchesCore.Off(kind: TKind): { [string]: boolean }
	return live[kind]
end

-- Calls back after every change of what is off. Never called for a first value that turns nothing off.
function SwitchesCore.Observe(callback: () -> ())
	observers[#observers + 1] = callback
end

-- The same for what players carry (IsHeldOn).
function SwitchesCore.ObserveHeld(callback: () -> ())
	heldObservers[#heldObservers + 1] = callback
end

local function isSame(a: { [string]: boolean }, b: { [string]: boolean }): boolean
	for name in a do
		if not b[name] then return false end
	end
	for name in b do
		if not a[name] then return false end
	end
	return true
end

-- Brings `into` in line with `from`, kind by kind. Returns whether anything moved.
local function take(into: { [string]: { [string]: boolean } }, from: { [string]: { [string]: boolean } }): boolean
	local hasChanged = false
	for _, kind in SwitchesCore.KINDS do
		local names = from[kind] or NOTHING
		if isSame(into[kind], names) then continue end
		into[kind] = names
		hasChanged = true
	end
	return hasChanged
end

-- What players carry takes what is off now: as a run starts, and at once wherever nothing is being played.
function SwitchesCore.Settle()
	if not take(held, live) then return end
	for _, callback in heldObservers do
		task.spawn(callback)
	end
end

-- From now on a change waits for Settle before it reaches what players carry: the Game place's server, once.
function SwitchesCore.HoldChanges()
	isHoldingChanges = true
end

-- What is off becomes `off` (SwitchesCatalog.Resolve's: names this game has, none it must keep).
function SwitchesCore.Set(off: TOff)
	if not take(live, off :: any) then return end

	SwitchesCore.Version += 1
	if not isHoldingChanges then SwitchesCore.Settle() end
	for _, callback in observers do
		task.spawn(callback)
	end
end

return SwitchesCore
