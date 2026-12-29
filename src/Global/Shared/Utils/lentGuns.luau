-- The weapon each player holds on loan (LoanerCore) and what the loan makes of it: how many times its damage, and the
-- passives (PassivesCore: Area, Pierce, Shove, ...) it adds to it alone. Set on both sides, so what a client draws is what
-- the server deals: the server as it hands one over, every client as the capsule is told of, before the weapon is in
-- anybody's hands. A leaf: whoever shapes a weapon (passives, wornEquipment) asks it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

export type TBoost = {
	-- Times its damage; the server's alone, as nothing drawn reads the damage.
	Damage: number,
	-- What it adds to each passive that shapes it.
	Passives: { [TData.TPassive]: number },
}
type TLent = { GunId: number, Boost: TBoost }

local lentGuns = {}

local lent: { [Player]: TLent } = {}

-- `player` has gun `gunId` on loan with `boost`. Whoever keeps shapes shapes theirs again after it.
function lentGuns.Set(player: Player, gunId: number, boost: TBoost)
	lent[player] = { GunId = gunId, Boost = boost }
end

function lentGuns.Clear(player: Player)
	lent[player] = nil
end

-- What the loan makes of gun `gunId` in `player`'s hands, nil when it is their own.
function lentGuns.BoostOf(player: Player, gunId: number): TBoost?
	local own = lent[player]
	return if own and own.GunId == gunId then own.Boost else nil
end

return lentGuns
