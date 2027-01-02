-- Who an ultimate has empowered for now (Frenzy): their abilities bigger, free and quick to come back, and their
-- passives raised. A leaf: the ultimate's kind writes it, the other kinds read the size (a kind never requires
-- another), AbilityService reads the price and the cooldown, and whatever sums a player's passives in the place (the
-- match's Utils/passives, the range's shots) adds Stat, so a weapon grows by an ultimate as it does by a worn piece.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

local Empower = {}

export type TEmpower = {
	-- TimeCore.GameClock it began and ends.
	Since: number,
	Until: number,
	-- How many times their own body the caster is: what their abilities grow by.
	Size: number,
	-- Seconds between two casts of each ability meanwhile.
	Cooldown: number,
	-- What it adds to their passives meanwhile, by name. Every client is told what shapes a weapon (the Area): what
	-- is drawn is what is dealt.
	Passives: { [TData.TPassive]: number }?,
	-- How far the body they ride reaches from its middle now, for what is thrown out of it (a Giant Slime's mouth).
	Reach: number?,
	-- The kinds of ability it makes free and quick: nil for every one (a Doomsday's Corpse Lance alone).
	Kinds: { [TData.TAbilityKind]: true }?,
}

local states: { [Player]: TEmpower } = {}

-- Empowers `player` as `state` says, or with nil ends it.
function Empower.Set(player: Player, state: TEmpower?)
	states[player] = state
end

-- The body `player` rides reaches `reach` studs now.
function Empower.SetReach(player: Player, reach: number)
	local state = states[player]
	if state then state.Reach = reach end
end

-- What empowers `player` at `now`, or nil.
function Empower.Of(player: Player, now: number): TEmpower?
	local state = states[player]
	if not state or now >= state.Until then return nil end
	return state
end

-- What empowering `player` adds to passive `name` now: 0 unless empowered. Whoever empowers ends it (Set with nil),
-- so this asks no clock.
function Empower.Stat(player: Player, name: TData.TPassive): number
	local state = states[player]
	local added = if state then state.Passives else nil
	return if added then added[name] or 0 else 0
end

-- The passives empowering `player` adds now, or nil: a new table each time they change, for whoever keeps something
-- worked out from them.
function Empower.Passives(player: Player): { [TData.TPassive]: number }?
	local state = states[player]
	return if state then state.Passives else nil
end

-- How many times their own body `player` is at `now`: 1 unless empowered.
function Empower.SizeOf(player: Player, now: number): number
	local state = Empower.Of(player, now)
	return if state then state.Size else 1
end

return Empower
