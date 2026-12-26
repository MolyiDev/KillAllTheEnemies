-- The tutorial's last part, in the lobby (PlanTutorial.md section 5): the first gun and the first ability level, both
-- GOOBER's gift, and then the lobby is theirs. Which step a player is on is worked out from their profile, never kept:
-- whoever leaves half way comes back to what they have not had yet.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local LobbyTutorialCore = {}

-- TProfile.Tutorial.Step: the run is done (the Game place's TutorialService writes it; the lobby's for whoever has played
-- a run without it), and the first party after it has
-- left (LobbyTutorialService.Finish).
LobbyTutorialCore.RUN_DONE = 1
LobbyTutorialCore.ALL_DONE = 2

-- The step a player is on, as the network carries it (Lobby.TutorialStep).
LobbyTutorialCore.ESteps = table.freeze({
	-- Not in it: both gifts had, done, or the run not played yet.
	None = 0,
	-- The gun is theirs to take.
	Weapon = 1,
	-- The ability's second level is.
	Ability = 2,
	-- A new player on their way to the tutorial's run: the loading screen stays over the lobby until they are gone.
	Sent = 3,
})

-- What a client tells the server it has got to (Lobby.TutorialSeen): the screen off the lobby, each button lit, each page
-- open and the lobby handed over, for the onboarding funnel alone; and Ready, told by everybody: it runs, and its loading
-- screen is drawn, so it can be sent on to another place (LobbyTutorialService.WaitReadyAsync).
LobbyTutorialCore.ESeen = table.freeze({
	Lifted = 1,
	WeaponsAsked = 2,
	WeaponsOpened = 3,
	GunAsked = 4,
	CharacterAsked = 5,
	CharacterOpened = 6,
	LevelAsked = 7,
	Freed = 8,
	Ready = 9,
})

-- A tier 1 gun, so it is in their hands from the next run's first wave, and one that shows more a hit than the Pistol's
-- 12: a fast gun's small numbers read as a weaker gun, whatever its damage a second.
LobbyTutorialCore.GUN = LoadoutCore.ByName.Revolver
-- The ability the run taught first.
LobbyTutorialCore.CLASS = DataCore.Classes.ById[EClassesIds.Human]
LobbyTutorialCore.SLOT = 1

local ESteps = LobbyTutorialCore.ESteps

-- One switched off live is passed over: its screen would refuse the press the step waits on.
function LobbyTutorialCore.StepOf(profile: TProfile.TProfile): number
	if profile.Tutorial.Step ~= LobbyTutorialCore.RUN_DONE then return ESteps.None end
	local gun, class = LobbyTutorialCore.GUN, LobbyTutorialCore.CLASS
	if
		gun.Enabled
		and SwitchesCore.IsOn("Weapons", gun.Name)
		and not LoadoutCore.LevelOf(profile.Loadout.Owned, gun)
	then
		return ESteps.Weapon
	end
	local ability = AbilitiesCore.AbilityAt(class, LobbyTutorialCore.SLOT)
	if
		ability
		and SwitchesCore.IsOn("Classes", class.Name)
		and AbilitiesCore.LevelOf(profile.AbilityLevels, class, ability) == 1
	then
		return ESteps.Ability
	end

	return ESteps.None
end

-- What `gun` costs this player: nothing while it is the tutorial's gift to them.
function LobbyTutorialCore.PriceOf(profile: TProfile.TProfile, gun: TData.TGun): number
	if gun == LobbyTutorialCore.GUN and LobbyTutorialCore.StepOf(profile) == ESteps.Weapon then return 0 end
	return gun.Price
end

-- Whether the next level of `class`'s ability in `slot` is the tutorial's gift to them.
function LobbyTutorialCore.IsLevelFree(profile: TProfile.TProfile, class: TData.TClass, slot: number): boolean
	return class == LobbyTutorialCore.CLASS
		and slot == LobbyTutorialCore.SLOT
		and LobbyTutorialCore.StepOf(profile) == ESteps.Ability
end

return table.freeze(LobbyTutorialCore)
