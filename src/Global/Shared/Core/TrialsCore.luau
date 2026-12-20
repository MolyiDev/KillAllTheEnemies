-- The shop's free trials, the game's own (never Roblox's pass trials, ShopCore.TRIALS): STYLE PASS for a day, once a
-- player, and bought at any time during it. The rules, the same on both sides: TrialsService starts and ends them,
-- ShopController offers and tells.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local TProfile = require(ReplicatedStorage.Types.TProfile)

-- Why a trial cannot start (CanStart), for the screen to say.
export type TRefusal = "None" | "Owned" | "Tried" | "Bare"

local TrialsCore = {}

-- How long each offer that has a trial lasts, in seconds: no entry, no trial.
TrialsCore.SECONDS = table.freeze({ Colors = 24 * 60 * 60 } :: { [string]: number })

-- How long a trial of `name` lasts, in the words its buttons and cards say: "24 HOURS".
function TrialsCore.LengthOf(name: string): string
	return `{math.round((TrialsCore.SECONDS[name] or 0) / 3600)} HOURS`
end

function TrialsCore.Of(profile: TProfile.TProfile, name: string): TProfile.TTrial?
	local trials = profile.Trials
	return if trials then trials[name] else nil
end

-- Whether `trial` is on at `now` (os.time() on the server, the server's time on a client).
function TrialsCore.IsOn(trial: TProfile.TTrial?, now: number): boolean
	if not trial or trial.IsOver then return false end
	return now < trial.EndsAt
end

-- Whether `profile` earned or bought a look the STYLE pass can paint or move (a worn piece or a cosmetic, a class's own
-- parts too; never one everybody has, TEquipment.EarlyUnlock): a trial of it is offered only then, with something of
-- theirs to show.
function TrialsCore.HasStylable(profile: TProfile.TProfile): boolean
	local save = EquipmentCore.SaveOf(profile.Equipment)
	local cosmetics = save.CosmeticsOwned or {}
	for _, look in EquipmentCore.Looks do
		if #EquipmentCore.ColorSlotsOf(look) == 0 and not EquipmentCore.CanAdjust(look) then continue end
		local isOwned = if look.Piece then save.Owned[look.Piece.Name] == true else cosmetics[look.Name] == true
		if isOwned then return true end
	end

	return false
end

-- Whether `profile` may start a trial of `name` now: never one held for good, never twice, and never with nothing of
-- theirs to paint or move.
function TrialsCore.CanStart(profile: TProfile.TProfile, name: string): (boolean, TRefusal)
	if not TrialsCore.SECONDS[name] then return false, "None" end
	if ShopCore.HasPass(profile, name) then return false, "Owned" end
	if TrialsCore.Of(profile, name) then return false, "Tried" end
	if not TrialsCore.HasStylable(profile) then return false, "Bare" end
	return true, "None"
end

return table.freeze(TrialsCore)
