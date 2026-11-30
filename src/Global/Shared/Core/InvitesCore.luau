-- Invites, as both places see them: the tags an invite carries in ExperienceInviteOptions' LaunchData, which Roblox
-- hands the friend who joins through it (Player:GetJoinData().LaunchData). A friend always lands in the lobby (the
-- start place): a match runs on a reserved server, which an invite cannot reach, so the lobby sends them on.
local InvitesCore = {}

-- The surprise gift's toast put this on its invite.
InvitesCore.GIFT_LAUNCH_DATA = "InviteGift"
-- An invite from inside a match: this, then the match server's JobId.
InvitesCore.MATCH_LAUNCH_PREFIX = "Match:"
-- A match takes friends while it holds fewer than this: a pad's party at most (PadsCore.MAX_PLAYERS).
InvitesCore.MATCH_MAX_PLAYERS = 4

-- The tag for an invite into the match running on server `jobId`.
function InvitesCore.MatchLaunchData(jobId: string): string
	return InvitesCore.MATCH_LAUNCH_PREFIX .. jobId
end

-- The match server a join's LaunchData points at, or nil when it is not a match invite.
function InvitesCore.MatchOf(launchData: string?): string?
	if type(launchData) ~= "string" then return nil end
	local prefix = InvitesCore.MATCH_LAUNCH_PREFIX
	if string.sub(launchData, 1, #prefix) ~= prefix then return nil end
	local jobId = string.sub(launchData, #prefix + 1)
	return if jobId ~= "" then jobId else nil
end

return table.freeze(InvitesCore)
