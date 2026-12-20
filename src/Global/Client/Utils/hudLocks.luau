-- Which of the HUD's buttons a story keeps out of sight until it teaches them (the tutorial, Ballarc's way: each button
-- shown where it always is, one at a time, as it is taught), read by every piece that draws one through Shown. Off,
-- every button is shown (an ordinary run, the lobby's range). Opened stamps are UiClock time, for a piece that pops in.
-- Required by `StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.hudLocks` everywhere: each path is a copy of its own.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)

export type TName = "Health" | "Weapon" | "GoldPacks" | "Items" | "ChargeNow" | "Ability1" | "Ability2" | "Ultimate"

local hudLocks = {}

local isOn = vide.source(false)
local opened = vide.source({} :: { [string]: number })

-- Whether `name` is drawn now.
function hudLocks.Shown(name: TName): boolean
	return not isOn() or opened()[name] ~= nil
end

-- The UiClock time `name` was opened, or nil while it is locked (or no story locks anything).
function hudLocks.OpenedAt(name: TName): number?
	return opened()[name]
end

-- A story starts: every button is locked.
function hudLocks.LockAll()
	opened({})
	isOn(true)
end

-- `name` is taught: drawn from now on, opened at `at`.
function hudLocks.Open(name: TName, at: number)
	local next = table.clone(opened())
	next[name] = at
	opened(next)
end

-- The story is over: every button is drawn again.
function hudLocks.Release()
	isOn(false)
	opened({})
end

return hudLocks
