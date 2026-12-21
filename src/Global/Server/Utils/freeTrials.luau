-- A free trial (TrialsCore) written on a profile's draft (DatabaseService.Update): begun, ended, bought, its end's
-- question answered or its toast turned down. Plain functions: TrialsService decides when, ShopService settles a purchase.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TrialsCore = require(ReplicatedStorage.GlobalShared.Core.TrialsCore)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local freeTrials = {}

-- Writes `trial` as `profile`'s trial of `name`.
local function put(profile: TProfile.TProfile, name: string, trial: TProfile.TTrial)
	local trials = table.clone(profile.Trials or {})
	trials[name] = trial
	profile.Trials = trials
end

-- Starts a trial of `name` on `profile` at `now` (os.time()). Returns whether it started (TrialsCore.CanStart).
function freeTrials.Begin(profile: TProfile.TProfile, name: string, now: number): boolean
	local seconds = TrialsCore.SECONDS[name]
	if not seconds or not TrialsCore.CanStart(profile, name) then return false end
	put(profile, name, { StartedAt = now, EndsAt = now + seconds })
	return true
end

-- Ends `profile`'s trial of `name` now: bought (`isBought`: no question at its end) or cut short (the console's
-- `trials end`). Returns whether one was on.
function freeTrials.End(profile: TProfile.TProfile, name: string, isBought: boolean): boolean
	local trial = TrialsCore.Of(profile, name)
	if not trial or trial.IsOver then return false end
	local over = table.clone(trial)
	over.IsOver = true
	if isBought then
		over.IsBought = true
		over.IsAsked = true
	end
	put(profile, name, over)
	return true
end

-- Answers `profile`'s ended trial of `name` (its end's question asked: TTrial.IsAsked). Returns whether it changed.
function freeTrials.Answer(profile: TProfile.TProfile, name: string): boolean
	local trial = TrialsCore.Of(profile, name)
	if not trial or trial.IsAsked or TrialsCore.IsOn(trial, os.time()) then return false end
	local answered = table.clone(trial)
	answered.IsAsked = true
	put(profile, name, answered)
	return true
end

-- Turns down the lobby's toast telling `profile` of `name`'s free trial (TProfile.TrialsDeclined). Returns whether it
-- changed.
function freeTrials.Decline(profile: TProfile.TProfile, name: string): boolean
	if not TrialsCore.SECONDS[name] then return false end
	local declined = profile.TrialsDeclined
	if declined and declined[name] then return false end
	local copy = table.clone(declined or {})
	copy[name] = true
	profile.TrialsDeclined = copy
	return true
end

return table.freeze(freeTrials)
