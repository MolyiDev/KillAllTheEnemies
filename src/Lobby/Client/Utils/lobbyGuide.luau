-- What the tutorial's lobby part (LobbyTutorialController) holds of the lobby while it runs, read by every piece it
-- touches: the one press that works (Guard, on each screen's actions, so a mouse, a finger and a pad's key are all held
-- alike), the HUD's pieces it has shown so far (OpenedAt), and the gift on show (its price struck out, then paid by
-- GOOBER). Off, nothing here changes anything. Required by `script`'s own path everywhere: each path is a copy of its own.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Signal = require(ReplicatedStorage.Packages.Signal)
local vide = require(ReplicatedStorage.Packages.vide)
local GemFlight = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GemFlight)
local LobbyTutorialCore = require(ReplicatedStorage.Shared.Core.LobbyTutorialCore)

export type TGift = "Gun" | "Level"

local lobbyGuide = {}

-- (the press's name) as the press asked for is made, once it has gone through.
lobbyGuide.OnPressed = Signal.new()

local isOn = vide.source(false)
-- GOOBER points at CHARACTER for the first piece from a boss (GearLeadController): held as the tutorial holds, the HUD whole.
local isLeading = vide.source(false)
local allowed: string? = nil
local opened = vide.source({} :: { [string]: number })
-- When it last ended: what it never showed comes in then.
local endedAt = -math.huge
local gift = vide.source(nil :: TGift?)
local struckAt = vide.source(math.huge)
local payer = vide.source(nil :: GuiObject?)
-- GOOBER's last line is up, over a lobby that is already the player's.
local isFarewell = false

-- Reads a vide source.
function lobbyGuide.IsOn(): boolean
	return isOn()
end

-- The gun the weapons screen opens on: the gift, while it runs.
function lobbyGuide.FirstGun(): number?
	return if vide.untrack(isOn) then LobbyTutorialCore.GUN.Id else nil
end

function lobbyGuide.Begin()
	opened({})
	allowed = nil
	isOn(true)
end

-- Over, at UiClock time `now`: every piece is back, every press works.
function lobbyGuide.End(now: number)
	if not isOn() then return end
	endedAt = now
	allowed = nil
	vide.batch(function()
		gift(nil)
		struckAt(math.huge)
		payer(nil)
		isOn(false)
	end)
end

-- GOOBER's last line comes up or goes, once the tutorial is over (End).
function lobbyGuide.SetFarewell(isUp: boolean)
	isFarewell = isUp
end

-- GOOBER starts or stops pointing at CHARACTER for a boss's piece.
function lobbyGuide.SetLeading(isUp: boolean)
	if not isUp then allowed = nil end
	isLeading(isUp)
end

-- Whether the lobby is held for GOOBER, in the tutorial or pointing: only the press he asks for works. Reads vide sources.
function lobbyGuide.IsHeld(): boolean
	return isOn() or isLeading()
end

-- Whether a screen that opens by itself waits: the lobby is held, or the tutorial's last line is still up. Reads vide sources.
function lobbyGuide.IsTalking(): boolean
	return lobbyGuide.IsHeld() or isFarewell
end

-- Only `press` works from now on; nil for none.
function lobbyGuide.Allow(press: string?)
	allowed = press
end

-- `presses` (a screen's actions) with each one held to what is allowed, but those of `free`, which are no player's
-- press. Changed in place, before anything has read one out of it.
function lobbyGuide.Guard(presses: { [string]: any }, free: { string })
	for name, press in table.clone(presses) do
		if type(press) ~= "function" or table.find(free, name) then continue end
		presses[name] = function(...)
			if not vide.untrack(lobbyGuide.IsHeld) then return press(...) end
			if allowed ~= name then return end
			press(...)
			lobbyGuide.OnPressed:Fire(name)
		end
	end
end

-- When the HUD's `piece` came in: long ago with no tutorial, never yet while it has not shown it. Reads vide sources.
function lobbyGuide.OpenedAt(piece: string): number
	local at = opened()[piece]
	if at then return at end
	return if isOn() then math.huge else endedAt
end

-- `piece` comes in at UiClock time `at`.
function lobbyGuide.Open(piece: string, at: number)
	local next = table.clone(opened())
	next[piece] = at
	opened(next)
end

-- The gift on show, its price struck out from UiClock time `at` (PriceStrike); nil takes it away.
function lobbyGuide.SetGift(kind: TGift?, at: number?)
	vide.batch(function()
		gift(kind)
		struckAt(at or math.huge)
	end)
end

function lobbyGuide.IsGift(kind: TGift): boolean
	return gift() == kind
end

function lobbyGuide.StruckAt(): number
	return struckAt()
end

-- What a gift's Gems fly out of (GOOBER's face), nil while nobody pays for the player.
function lobbyGuide.SetPayer(face: GuiObject?)
	payer(face)
end

function lobbyGuide.Payer(): GuiObject?
	local face = payer()
	return if face and face.Parent then face else nil
end

-- How a page's Gems fly (GemFlight's Grow and ThrowAngle): out of the counter, down; out of whoever pays for the player,
-- under the page, up and bigger.
function lobbyGuide.GemSize(): number
	return if payer() then 1.7 else 1
end

function lobbyGuide.GemThrow(): number
	return if payer() then 90 else GemFlight.THROW_ANGLE
end

return lobbyGuide
