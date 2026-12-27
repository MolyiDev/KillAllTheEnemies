-- What a look at ORDERS has asked for and is still to be seen landing: how much of what the server has paid the HUD
-- holds back while it flies. One for the boards and one for the achievements.
--
-- Each prize asked for is an entry of its own, with what has not left yet apart from what is in the air, so a new board
-- dealt, the screen shut or the same place asked for again never touches what an earlier look still has in the air: the
-- counter only ever climbs. Nothing is held before the server has paid it: until then the balance is without it too.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)

export type TKind = "Gems" | "Xp"
type TAmounts = { Gems: number, Xp: number }
type TEntry = {
	-- What was asked for (order or achievement Ids).
	Ids: { number },
	IsPaid: boolean,
	-- Not thrown yet, and thrown and not landed.
	Left: TAmounts,
	Air: TAmounts,
}
export type THeld = {
	-- What the HUD holds back. Vide sources.
	Gems: () -> number,
	Xp: () -> number,
	-- The prize at place `key` (a slot, an achievement) is asked for. One asked for there before and never paid is this
	-- one.
	Ask: (key: number, ids: { number }, gems: number, xp: number) -> (),
	-- What is still to leave from `key` will not fly: the HUD has it at once.
	LetThrough: (key: number) -> (),
	-- Lets through what is left at `key` and forgets it if it was never paid: another look asks for all that waits.
	Drop: (key: number) -> (),
	-- The server's word on what still waits: whatever was asked for and no longer does is paid.
	Settle: (isWaiting: (id: number) -> boolean) -> (),
	-- Takes what is left of `kind` at `keys` to be thrown in one flight. Returns how much, and what to call with how
	-- much of it is still to land (GemPayout.Burst's onLand).
	Throw: (kind: TKind, keys: { number }) -> (number, (left: number) -> ()),
}

local heldPrizes = {}

function heldPrizes.New(): THeld
	local heldGems, heldXp = vide.source(0), vide.source(0)
	local entries: { [TEntry]: true } = {}
	-- The last asked for at each place.
	local current: { [number]: TEntry } = {}

	local function tell()
		local gems, xp = 0, 0
		for entry in entries do
			local left, air = entry.Left, entry.Air
			if left.Gems + left.Xp + air.Gems + air.Xp <= 0 then
				entries[entry] = nil
			elseif entry.IsPaid then
				gems += left.Gems + air.Gems
				xp += left.Xp + air.Xp
			end
		end
		heldGems(gems)
		heldXp(xp)
	end

	local function letThrough(key: number)
		local entry = current[key]
		if not entry then return end
		entry.Left.Gems, entry.Left.Xp = 0, 0
		tell()
	end

	local function drop(key: number)
		letThrough(key)
		local entry = current[key]
		if entry and not entry.IsPaid then entries[entry] = nil end
		current[key] = nil
	end

	return {
		Gems = heldGems,
		Xp = heldXp,
		LetThrough = letThrough,
		Drop = drop,
		Ask = function(key: number, ids: { number }, gems: number, xp: number)
			drop(key)
			local entry: TEntry =
				{ Ids = ids, IsPaid = false, Left = { Gems = gems, Xp = xp }, Air = { Gems = 0, Xp = 0 } }
			current[key] = entry
			entries[entry] = true
		end,
		Settle = function(isWaiting: (id: number) -> boolean)
			for entry in entries do
				if entry.IsPaid then continue end
				local isPaid = true
				for _, id in entry.Ids do
					if isWaiting(id) then isPaid = false end
				end
				entry.IsPaid = isPaid
			end
			tell()
		end,
		Throw = function(kind: TKind, keys: { number }): (number, (left: number) -> ())
			local parts = {}
			local total = 0
			for _, key in keys do
				local entry = current[key]
				local amount = if entry then entry.Left[kind] else 0
				if amount <= 0 then continue end
				entry.Left[kind] = 0
				entry.Air[kind] += amount
				table.insert(parts, { Entry = entry, Amount = amount, Before = total, Landed = 0 })
				total += amount
			end

			return total,
				function(left: number)
					-- The first asked for lands first.
					for _, part in parts do
						local landed = math.clamp(total - left - part.Before, 0, part.Amount)
						part.Entry.Air[kind] -= landed - part.Landed
						part.Landed = landed
					end
					tell()
				end
		end,
	}
end

return table.freeze(heldPrizes)
