-- Which of the HUD's buttons a story keeps out of sight until it teaches them (the tutorial, Ballarc's way: each button
-- shown where it always is, one at a time, as it is taught), read by every piece that draws one through Shown. Off,
-- every button is shown (an ordinary run, the lobby's range). Opened stamps are UiClock time, for a piece that pops in.
-- Required by `StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.hudLocks` everywhere: each path is a copy of its own.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)

export type TName =
	"Health"
	| "Weapon"
	| "GoldPacks"
	| "Items"
	| "ChargeNow"
	| "Ability1"
	| "Ability2"
	| "Ultimate"
	| "Skip"
	| "AutoSkip"

-- How a button comes in once it is opened: grown from nothing on the hotbar slot's loose spring, whose overshoot is the
-- punch (Hotbar's Arrive).
local ARRIVE_PERIOD, ARRIVE_DAMPING = 0.39, 0.52

local hudLocks = {}

local isOn = vide.source(false)
local opened = vide.source({} :: { [string]: number })

-- Whether `name` is drawn now.
function hudLocks.Shown(name: TName): boolean
	return not isOn() or opened()[name] ~= nil
end

-- 0 while `name` is kept hidden, 1 once it is drawn, past 1 for a moment as it comes in: what its piece is scaled by.
function hudLocks.PresenceOf(name: TName): () -> number
	local presence = Hand.Spring(function(): number
		return if hudLocks.Shown(name) then 1 else 0
	end, ARRIVE_PERIOD, ARRIVE_DAMPING)
	return function(): number
		return math.max(presence(), 0)
	end
end

-- The UiClock time `name` was opened, or nil while it is locked (or no story locks anything).
function hudLocks.OpenedAt(name: TName): number?
	return opened()[name]
end

-- A story starts: every button is locked but `kept`, which stay as they are (the ones a run opens with never blink out).
function hudLocks.LockAll(kept: { TName }?)
	local open: { [string]: number } = {}
	for _, name in kept or {} do
		open[name] = -math.huge
	end
	opened(open)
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
