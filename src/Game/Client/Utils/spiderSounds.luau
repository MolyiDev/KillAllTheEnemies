-- The Spider Queen as it is heard: Sounds.Bosses.SpiderQueen (picked in Assets/sounds/Review/SpiderQueen, its README),
-- each cue played at the place it happens. A cue still open in its review plays the T-Rex take standing in for it
-- (STAND_INS), and one with neither is silent until it ships. A cue that builds into its beat is started Lead seconds
-- early.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local trexSounds = require(script.Parent.trexSounds)

local spiderSounds = {}

local GROUP = "Bosses.SpiderQueen"
-- Seconds each of its cues plays before its beat, as baked (Review/SpiderQueen/shipped.json); one not here starts on it.
local LEAD: { [string]: number } = table.freeze({
	Screech = 0.18,
	Whoosh = 0.167,
	Bite = 0.21,
	Grip = 0.3,
})
-- The T-Rex's take for each cue it has none of yet.
local STAND_INS: { [string]: string } = table.freeze({
	Collapse = "Collapse",
	Fall = "Fall",
})

-- Whether each cue is in its own bank, by name: the bank does not change while the game runs, and Lead is asked every
-- frame of a beat waiting on it.
local owned: { [string]: boolean } = {}

local function isOwn(name: string): boolean
	local cached = owned[name]
	if cached ~= nil then return cached end
	local isFound = SoundsCore.FindNamed(GROUP, name) ~= nil or SoundsCore.FindTakes(GROUP, name) ~= nil
	owned[name] = isFound
	return isFound
end

function spiderSounds.Lead(name: string): number
	if isOwn(name) then return LEAD[name] or 0 end
	local standIn = STAND_INS[name]
	return if standIn then trexSounds.Lead(standIn) else 0
end

-- `owner` as trexSounds.Play's.
function spiderSounds.Play(name: string, at: Vector3, owner: number?)
	local isFound, sound = SoundsCore.PlayWorldNamed(GROUP, name, at)
	if sound and owner then trexSounds.Ring(owner, sound) end
	if isFound then return end
	local standIn = STAND_INS[name]
	if standIn then trexSounds.Play(standIn, at, owner) end
end

-- The `index`-th take of a bag played in order, not rolled (Hurt a quarter of its health, MawHit a shot): its takes
-- are `Spider_<Cue>_<n>` (Review/SpiderQueen/ship_picks.py), and an index past the last plays the last.
function spiderSounds.PlayTake(name: string, index: number, at: Vector3, owner: number?)
	local takes = SoundsCore.FindTakes(GROUP, name)
	if not takes then return end
	local take = math.clamp(index, 1, #takes)
	local _, sound = SoundsCore.PlayWorldNamed(`{GROUP}.{name}`, `Spider_{name}_{take}`, at)
	if sound and owner then trexSounds.Ring(owner, sound) end
end

return spiderSounds
