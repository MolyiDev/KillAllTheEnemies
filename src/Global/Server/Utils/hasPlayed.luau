-- Whether a profile has been in a run that counted. The tutorial's keeps nothing (unsavedRun), so whoever has only
-- played that has not: they are who the lobby sends to it, and whom the onboarding funnel counts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TProfile = require(ReplicatedStorage.Types.TProfile)

return function(profile: TProfile.TProfile): boolean
	return profile.LastMatch ~= nil or profile.Stats ~= nil or profile.Index ~= nil or next(profile.Records) ~= nil
end
