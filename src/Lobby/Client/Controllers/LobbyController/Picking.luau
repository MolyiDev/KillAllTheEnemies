-- Picking a party on the mission map: the host's presses, checked here as the server will check them and sent to it as
-- they are made, so whoever they invited sees each one; a friend's presses, which vote for a mission and change nothing
-- else; and the host's picks as a friend sees them. The sources are LobbyController's (Types.TLobbyState).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local PadsCore = require(ReplicatedStorage.Shared.Core.PadsCore)
local Parts = require(script.Parent.Party.Parts)
local Types = require(script.Parent.Types)
local TData = require(ReplicatedStorage.Types.TData)

local ClientNetworkLobby = NetworkMeta.Client.Lobby

export type TDeps = {
	-- Keeps the interface's clock running for a pick's gestures, or for `seconds`.
	Stir: (seconds: number?) -> (),
	Notice: (kind: Types.TNoticeKind, text: string) -> (),
	-- What the server last said of this player's pad.
	Latest: () -> { Difficulty: number, MaxPlayers: number, IsFriendsOnly: boolean }?,
}
export type TPicking = {
	-- The map opens for the pad's host or a friend, on the mission the host has; its screen comes in `arrives` seconds
	-- from now.
	Open: (isHost: boolean, hostMission: number, arrives: number) -> (),
	-- A friend's screen takes on what the host has picked.
	Follow: () -> (),
	-- The host's picks go to the server; `isMade` makes the party of them.
	Send: (isMade: boolean) -> (),
	Create: () -> (),
	Mission: (id: number) -> (),
	Step: (step: number) -> (),
	Difficulty: (difficulty: string) -> (),
	-- The page has shown its mission unlocking; the mission on it is asked for with Robux; and what this player has of the
	-- missions came in again.
	MissionShown: () -> (),
	Buy: () -> (),
	Refresh: () -> (),
	-- The page has shown difficulty `index` (MapsCore.DIFFICULTIES) of its mission unlocking.
	Shown: (index: number) -> (),
	Players: (count: number) -> (),
	FriendsOnly: (isFriendsOnly: boolean) -> (),
}

local Picking = {}

function Picking.New(state: Types.TLobbyState, deps: TDeps): TPicking
	local picking = {}

	local function deny()
		uiSounds.Play("Back")
	end

	-- Only the host picks what the party is: a friend's press is turned down with a word.
	local function isRefused(): boolean
		if state.IsHost() then return false end
		deny()
		deps.Notice("Vote", Translate.Mark("Press a mission to vote for it."))
		return true
	end

	local function difficultyIndex(): number
		return table.find(MapsCore.DIFFICULTIES, state.PickDifficulty()) or 1
	end

	-- The hardest difficulty of `mission` open to this player, and the hardest they have seen unlock.
	local function hardestOf(mission: TData.TMission): (number, number)
		return MapsCore.HardestOpenBy(state.DifficultyBests()[mission.Name]), state.DifficultyShown()[mission.Name] or 1
	end

	-- The host's `mission` is put on the page: `missionDelay` from now it unlocks if they have not seen it open, and
	-- `delay` from now (or once it has) what opened on it since they last saw it, one after the other. A friend's page
	-- is the host's, so nothing plays on it.
	local function playUnlocks(mission: TData.TMission, delay: number, missionDelay: number)
		local isNew = state.IsHost() and Parts.IsMissionNews(state, mission.Id)
		state.MissionOpenAt(if isNew then UiClock.Now() + missionDelay else -math.huge)
		if isNew then
			delay = missionDelay + Parts.MissionUnlock.LAST
			deps.Stir(delay)
		end
		local hardest, shown = hardestOf(mission)
		local isNews = state.IsHost() and hardest > shown and Parts.IsMissionOpen(state, mission.Id)
		state.UnlockFrom(shown)
		state.UnlockAt(if isNews then UiClock.Now() + delay else -math.huge)
		if isNews then deps.Stir(delay + Parts.UnlockSeconds(hardest - shown)) end
	end

	-- The furthest mission of the story open to this player that they have not seen unlock.
	local function newMission(): TData.TMission?
		local new: TData.TMission? = nil
		for _, mission in MissionsCore.STORY do
			if Parts.IsMissionNews(state, mission.Id) then new = mission end
		end
		return new
	end

	-- The mission the host is shown first: one to unlock, the last with a difficulty to unlock, or else the furthest open
	-- to them.
	local function firstMission(): TData.TMission
		local first = newMission()
		if first then return first end
		for _, mission in MissionsCore.LIST do
			local hardest, shown = hardestOf(mission)
			if hardest > shown and Parts.IsMissionOpen(state, mission.Id) then first = mission end
		end
		return first or MissionsCore.FirstFor(Parts.Standing(state))
	end

	-- The difficulty picked if it is open on `mission`, or else the hardest one that is.
	local function difficultyFor(mission: TData.TMission): string
		local picked = difficultyIndex()
		while picked > 1 and not Parts.IsDifficultyOpen(state, mission, picked) do
			picked -= 1
		end

		-- The easiest itself may be switched off live: then the first one left on.
		return MapsCore.DifficultyOn(MapsCore.DIFFICULTIES[picked])
	end

	-- What it was before is remembered, for the prizes' roll.
	local function setDifficulty(difficulty: string, now: number)
		state.DifficultyFrom(state.PickDifficulty())
		state.PickDifficulty(difficulty)
		state.DifficultyAt(now)
	end

	function picking.Open(isHost: boolean, hostMission: number, arrives: number)
		local first = if isHost then firstMission() else nil
		local mission = first or MissionsCore.Of(hostMission) or MissionsCore.LIST[1]
		state.PickMission(mission.Id)
		state.MissionFrom(mission.Id)
		state.MissionAt(-math.huge)
		if isHost then state.PickDifficulty(difficultyFor(mission)) end
		playUnlocks(mission, arrives + Parts.Unlock.AFTER_OPEN, arrives + Parts.MissionUnlock.AFTER_OPEN)
	end

	function picking.Follow()
		local pad = deps.Latest()
		if not pad or not state.IsChoosing() or state.IsHost() then return end
		local now = UiClock.Now()
		local difficulty = MapsCore.DIFFICULTIES[pad.Difficulty]
		vide.batch(function()
			if difficulty and difficulty ~= state.PickDifficulty() then setDifficulty(difficulty, now) end
			state.PickPlayers(pad.MaxPlayers)
			state.PickFriendsOnly(pad.IsFriendsOnly)
		end)
		deps.Stir()
	end

	-- Nothing goes for a mission not open to the host: the party stays on the last one that was.
	function picking.Send(isMade: boolean)
		if not state.IsChoosing() or not state.IsHost() then return end
		local mission = state.PickMission()
		if not Parts.IsMissionOpen(state, mission) then return end
		ClientNetworkLobby.PickParty.Fire(
			state.PickPlayers(),
			mission,
			difficultyIndex(),
			state.PickFriendsOnly(),
			isMade
		)
	end

	function picking.Create()
		if isRefused() then return end
		local now = UiClock.Now()
		deps.Stir()
		if
			not Parts.IsMissionOpen(state, state.PickMission())
			or not Parts.IsDifficultyOpen(state, Parts.PickedMission(state), difficultyIndex())
		then
			state.PartyRefusedAt(now)
			deny()
			return
		end
		state.CreatedAt(now)
		picking.Send(true)
	end

	-- Puts mission `id` on the page, locked or not: the globe turns to it. A friend votes for it.
	function picking.Mission(id: number)
		local mission = MissionsCore.Of(id)
		if not mission or not state.IsChoosing() then return end
		if not state.IsHost() and MissionsCore.IsInGame(mission) then ClientNetworkLobby.VoteMission.Fire(id) end
		if id == state.PickMission() then return end
		local now = UiClock.Now()
		vide.batch(function()
			state.MissionFrom(state.PickMission())
			state.PickMission(id)
			state.MissionAt(now)
			local difficulty = if state.IsHost() then difficultyFor(mission) else state.PickDifficulty()
			if difficulty ~= state.PickDifficulty() then setDifficulty(difficulty, now) end
			playUnlocks(mission, Parts.Unlock.AFTER_TURN, Parts.MissionUnlock.AFTER_TURN)
		end)
		deps.Stir()
		picking.Send(false)
	end

	function picking.MissionShown()
		local mission = Parts.PickedMission(state)
		state.MissionPoppedAt(UiClock.Now())
		if state.MissionsShown()[mission.Name] then return end
		local all = table.clone(state.MissionsShown())
		all[mission.Name] = true
		state.MissionsShown(all)
		ClientNetworkLobby.MissionShown.Fire(mission.Id)
	end

	-- The server opens Roblox's dialog: it checks the mission is for sale, and holds the pad's time meanwhile.
	function picking.Buy()
		if isRefused() then return end
		local mission = Parts.PickedMission(state)
		if not MissionsCore.PriceFor(mission, Parts.Standing(state)) then return end
		state.BuyAskedAt(UiClock.Now())
		deps.Stir()
		ClientNetworkLobby.BuyMission.Fire(mission.Id)
	end

	function picking.Refresh()
		if not state.IsChoosing() or not state.IsHost() then return end
		-- One is unlocking already, or about to.
		if UiClock.Now() < state.MissionOpenAt() + Parts.MissionUnlock.LAST then return end
		local mission = newMission()
		if not mission then return end
		if mission.Id ~= state.PickMission() then
			picking.Mission(mission.Id)
			return
		end
		state.BuyAskedAt(-math.huge)
		playUnlocks(mission, 0, Parts.MissionUnlock.AFTER_BUY)
		picking.Send(false)
	end

	function picking.Shown(index: number)
		local mission = Parts.PickedMission(state)
		local _, shown = hardestOf(mission)
		if index <= shown then return end
		local all = table.clone(state.DifficultyShown())
		all[mission.Name] = index
		state.DifficultyShown(all)
		ClientNetworkLobby.DifficultyShown.Fire(mission.Id, index)
	end

	function picking.Step(step: number)
		local list = MissionsCore.LIST
		for index, mission in list do
			if mission.Id ~= state.PickMission() then continue end
			picking.Mission(list[(index - 1 + step) % #list + 1].Id)
			return
		end
	end

	function picking.Difficulty(difficulty: string)
		local index = table.find(MapsCore.DIFFICULTIES, difficulty)
		if not index or difficulty == state.PickDifficulty() or isRefused() then return end
		local now = UiClock.Now()
		deps.Stir()
		local mission = Parts.PickedMission(state)
		if not Parts.IsDifficultyOpen(state, mission, index) then
			state.PartyRefusedAt(now)
			deny()
			local bests = state.DifficultyBests()[mission.Name]
			deps.Notice("Locked", MapsCore.DifficultyRequirementText(index, bests, Translate.T))
			return
		end

		vide.batch(function()
			-- Picked before its padlock has given: every unlock still playing is over at once.
			if state.UnlockAt() ~= -math.huge then
				picking.Shown((hardestOf(mission)))
				state.UnlockAt(-math.huge)
			end
			setDifficulty(difficulty, now)
		end)
		picking.Send(false)
	end

	function picking.Players(count: number)
		if count == state.PickPlayers() or count < 1 or count > PadsCore.MAX_PLAYERS or isRefused() then return end
		-- Never smaller than who is already in it.
		if count < #state.Members() then return end
		state.PickPlayers(count)
		deps.Stir()
		picking.Send(false)
	end

	function picking.FriendsOnly(isFriendsOnly: boolean)
		if isFriendsOnly == state.PickFriendsOnly() or isRefused() then return end
		state.PickFriendsOnly(isFriendsOnly)
		deps.Stir()
		picking.Send(false)
	end

	return picking
end

return Picking
