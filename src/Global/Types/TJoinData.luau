-- What travels from a lobby pad to the match. See JoinData.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BotsCore = require(ReplicatedStorage.GlobalShared.Core.BotsCore)

export type TJoin = {
	TeleportData: {
		SecureToken: string,
	}?,
	-- Set by Roblox on a join through a player's invite or referral link: that player's user id (0 or nil for none).
	ReferredByPlayerId: number?,
	-- Set by Roblox from the invite's ExperienceInviteOptions.LaunchData: the surprise gift's tag on an invite sent from
	-- its toast (InvitesService).
	LaunchData: string?,
	-- Set by Roblox on a teleport: the place they came from.
	SourcePlaceId: number?,
}

export type TMessage = {
	-- How many players the pad sent, so the match waits for the whole party before its first round.
	SupposedPlayers: number,
	-- The pad the party queued on, and the map it was for (MapsCore.MAPS).
	PadName: string,
	MapName: string,
	-- The difficulty the host picked (MapsCore.DIFFICULTIES); nil on a token from before there was a choice.
	Difficulty: string?,
	-- The mission the host picked (TMission.Name); nil for a run with none, the waves alone.
	Mission: string?,
	-- The reserved server's access code, so the match can list itself for friends its players invite (OpenMatches).
	AccessCode: string?,
	-- A friend invited into a running match: not one of the party the first round waits for.
	IsInvited: boolean?,
	-- The party's host as it left the pad: the one who pauses the match's rests. nil on an invite.
	HostUserId: number?,
	-- A new player's run is the tutorial (LobbyTutorialService): theirs alone, and nothing of it is kept.
	IsTutorial: boolean?,
	-- The bots the host filled the party with (BotsCore).
	Bots: { BotsCore.TBot }?,
	-- When the lobby launched the party, as unix milliseconds: the match times its arrival from it (arrivalTimes).
	SentAtMs: number?,
	-- The host's benchmark goes on there with these words (BenchService.GoToMap).
	Bench: string?,
}

-- A match taking friends, as the lobby finds it (JoinData.OpenAsync).
export type TOpenMatch = {
	AccessCode: string,
	MapName: string,
	Difficulty: string,
}

return nil
