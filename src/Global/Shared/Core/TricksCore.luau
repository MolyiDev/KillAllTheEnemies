-- The equipment's tricks (TEquipment.Trick), the same on both sides: each one's numbers, what a set that ties tricks
-- together changes in them, and how the equipment screen says each. A trick's damage is a share of the shot of the gun
-- its wearer holds, as that wearer holds it (PassivesCore.Shape), so it grows with the run as the guns do.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

type TTrick = TData.TEquipmentTrick

local TricksCore = {}

-- Each trick's number on the wire (Tricks.Charged), in this order.
TricksCore.ORDER = table.freeze({ "Roar", "BoneShield", "Stomp" } :: { TTrick })
-- What happened, on the wire (Tricks.Fired).
TricksCore.FIRED = table.freeze({ Roar = 1, ShieldGrown = 2, ShieldBurst = 3, Stomp = 4, ShieldGone = 5 })
-- Tricks.Charged's seconds for a trick no longer worn.
TricksCore.NOT_WORN = 255

-- Seconds of the game clock.
TricksCore.TRICKS = table.freeze({
	-- A blow that leaves its wearer under UNDER of their health (and standing) lets out a roar: every body within
	-- RADIUS studs is shoved SHOVE studs away, and for SECONDS every blow takes TAKEN of itself. Then RECHARGE.
	Roar = table.freeze({
		Name = "Roar",
		UNDER = 0.3,
		RADIUS = 20,
		SHOVE = 12,
		SECONDS = 3,
		TAKEN = 0.5,
		RECHARGE = 60,
	}),
	-- A plate of bone grows over the back GROW seconds after the last one went (and once at the match's start): the
	-- next blow that lands is taken whole, and the plate bursts into shards that hit every body within RADIUS for SHARE
	-- of the held gun's shot.
	BoneShield = table.freeze({
		Name = "Bone Shield",
		GROW = 20,
		FIRST_GROW = 3,
		RADIUS = 10,
		SHARE = 3,
	}),
	-- Landing after at least AIR seconds off the floor shakes it: every body within RADIUS takes SHARE of the held gun's
	-- shot and the living are shoved SHOVE studs away. Then RECHARGE.
	Stomp = table.freeze({
		Name = "Stomp",
		AIR = 0.3,
		RADIUS = 14,
		SHARE = 4,
		SHOVE = 9,
		RECHARGE = 5,
	}),
})

-- What a whole set (EquipmentCore.SETS) does to its pieces' tricks.
TricksCore.SETS = table.freeze({
	-- Every stomp grows the Bone Shield back, and the roar recharges ROAR_RECHARGE as long.
	Tyrant = table.freeze({ STOMP_GROWS_SHIELD = true, ROAR_RECHARGE = 0.5 }),
})

-- The bodies a trick reaches past what is drawn of it, never short of it (a player's area blow).
TricksCore.GRACE = 1.5

-- Seconds `trick` takes to come back, with `setName` the set its wearer has whole (nil for none).
function TricksCore.Recharge(trick: TTrick, setName: string?): number
	if trick == "Roar" then
		local set = if setName then TricksCore.SETS[setName] else nil
		local share = if set and set.ROAR_RECHARGE then set.ROAR_RECHARGE else 1
		return TricksCore.TRICKS.Roar.RECHARGE * share
	end
	if trick == "Stomp" then return TricksCore.TRICKS.Stomp.RECHARGE end

	return TricksCore.TRICKS.BoneShield.GROW
end

-- Whether a stomp grows the Bone Shield back for a wearer with `setName` whole.
function TricksCore.StompGrowsShield(setName: string?): boolean
	local set = if setName then TricksCore.SETS[setName] else nil
	return set ~= nil and set.STOMP_GROWS_SHIELD == true
end

local function percent(share: number): string
	return `{math.round(share * 100)}%`
end

-- `trick` as the equipment screen says it: its name, then a sentence with every number passed through `accent` (the
-- screen colours them).
function TricksCore.Text(trick: TTrick, accent: (string) -> string): (string, string)
	if trick == "Roar" then
		local roar = TricksCore.TRICKS.Roar
		return roar.Name,
			`Hurt under {accent(percent(roar.UNDER))} health, you roar: every monster within {accent(
				`{roar.RADIUS} studs`
			)} is shoved back and every blow takes {accent("half")} for {accent(`{roar.SECONDS} s`)}. Every {accent(
				`{roar.RECHARGE} s`
			)}.`
	end
	if trick == "Stomp" then
		local stomp = TricksCore.TRICKS.Stomp
		return stomp.Name,
			`Land a jump to shake the ground: monsters within {accent(`{stomp.RADIUS} studs`)} take {accent(
				`{stomp.SHARE}x`
			)} your gun's shot and are thrown back. Every {accent(`{stomp.RECHARGE} s`)}.`
	end

	local shield = TricksCore.TRICKS.BoneShield
	return shield.Name,
		`Every {accent(`{shield.GROW} s`)} a plate of bone grows on your back and takes the next blow whole, then bursts: monsters within {accent(
			`{shield.RADIUS} studs`
		)} take {accent(`{shield.SHARE}x`)} your gun's shot.`
end

return table.freeze(TricksCore)
