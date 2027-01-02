-- The bots a party's host fills its free places with (LobbyService seats them, BotsService plays them): who each is, its
-- class and the guns it climbs. A friend of the host's in their own avatar, by name; with no friend left to call on, one
-- of the three recruits, in Bravo's kit with a face of their own (bravoFace). A host with no friends at all who has brought Bravo
-- home has the four drawn with the recruits, each as likely (HasBravo). A bot is said to be one wherever it is
-- named (TAG): nobody is to think their friend is playing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local BotsCore = {}

-- UserId 0: one of ours, by their number in OURS (0 for a friend). Guns: a gun a tier, the ladder it climbs; one gun alone
-- is kept for the whole run.
export type TBot = {
	UserId: number,
	Recruit: number,
	Name: string,
	Class: number,
	Guns: { number },
}

BotsCore.MOST = 3
-- The friends a save counts waves with (TProfile.PlayedWith).
BotsCore.MOST_PLAYED_WITH = 40
BotsCore.TAG = "BOT"
-- On the wire a bot is a character of the ids after the players' own (CharacterIdsService stops at 1000).
BotsCore.INSTANCE_ID = 1000

-- Face: their number in bravoFace's drawings. Bravo.md is the four's; these are never one of them.
BotsCore.RECRUITS = table.freeze({
	table.freeze({ Name = "Ace", Face = 5, Skin = Color3.fromRGB(222, 170, 122), Suit = Color3.fromRGB(96, 62, 40) }),
	table.freeze({ Name = "Juno", Face = 6, Skin = Color3.fromRGB(168, 108, 74), Suit = Color3.fromRGB(74, 48, 116) }),
	table.freeze({ Name = "Brick", Face = 7, Skin = Color3.fromRGB(240, 192, 164), Suit = Color3.fromRGB(38, 82, 74) }),
})

-- The four, by their number (bravoFace's and TutorialCore.BRAVO's too): their look, their own gun and the face each fights with. bravoSquad dresses
-- them in the story from here.
local BRAVO_SUIT = Color3.fromRGB(44, 52, 86)
BotsCore.BRAVO = table.freeze({
	table.freeze({
		Name = "Reyes",
		Face = 1,
		Skin = Color3.fromRGB(204, 142, 105),
		Suit = BRAVO_SUIT,
		Gun = EWeaponsIds.Scar,
		Mood = "Aim",
	}),
	table.freeze({
		Name = "Kane",
		Face = 2,
		Skin = Color3.fromRGB(141, 92, 66),
		Suit = BRAVO_SUIT,
		Gun = EWeaponsIds.M249,
		Mood = "Determined",
	}),
	table.freeze({
		Name = "Mira",
		Face = 3,
		Skin = Color3.fromRGB(245, 208, 176),
		Suit = BRAVO_SUIT,
		Gun = EWeaponsIds.Dragunov,
		Mood = "Aim",
	}),
	table.freeze({
		Name = "Doc",
		Face = 4,
		Skin = Color3.fromRGB(234, 184, 146),
		Suit = BRAVO_SUIT,
		Gun = EWeaponsIds.Spas12,
		Mood = "Determined",
	}),
})

-- Gun, Mood: one of the four's (nil: a recruit, who climbs the ladder).
export type TOwn = { Name: string, Face: number, Skin: Color3, Suit: Color3, Gun: number?, Mood: string? }

-- The recruits, then the four: what a bot's Recruit counts in.
local ours: { TOwn } = {}
for _, list in { BotsCore.RECRUITS, BotsCore.BRAVO } :: { { TOwn } } do
	for _, own in list do
		table.insert(ours, own)
	end
end
BotsCore.OURS = table.freeze(ours)

local BRAVO_MISSION = "Bravo"

-- Whether the four may be drawn for a host of `profile` on `mission` (one with no friends: botFriends): once they brought them
-- home, and never on the mission that frees them, where they stand in their crystals.
function BotsCore.HasBravo(profile: TProfile.TProfile, mission: string?): boolean
	return mission ~= BRAVO_MISSION and MissionsCore.Has(profile, BRAVO_MISSION, "IsDone")
end

-- One more wave cleared beside each of `friends` (user ids), in a profile being written: a write of nothing else clones only
-- PLAYED_ROOTS (DatabaseService.Update). Past MOST_PLAYED_WITH the ones least played with are forgotten, never one of today's.
BotsCore.PLAYED_ROOTS = table.freeze({ "PlayedWith" })
function BotsCore.CountWave(profile: TProfile.TProfile, friends: { number })
	local waves = profile.PlayedWith or {}
	local isHere: { [string]: boolean } = {}
	for _, userId in friends do
		local key = tostring(userId)
		waves[key] = (waves[key] or 0) + 1
		isHere[key] = true
	end
	local count = 0
	for _ in waves do
		count += 1
	end
	while count > BotsCore.MOST_PLAYED_WITH do
		local least, fewest = nil, math.huge
		for key, cleared in waves do
			if not isHere[key] and cleared < fewest then
				least, fewest = key, cleared
			end
		end
		if not least then break end
		waves[least] = nil
		count -= 1
	end
	profile.PlayedWith = waves
end

-- The classes a bot may be, and which of the class's abilities it casts (by slot): only one that is thrown from where
-- the bot stands and is over by itself. One that carries its caster's body, grows out of it or is fed needs a player.
-- The Dragon is the prize of level 250 and nobody's by chance.
BotsCore.CLASSES = table.freeze({
	[EClassesIds.Human] = 1,
	[EClassesIds.Gargoyle] = 1,
	[EClassesIds.Lich] = 1,
	[EClassesIds.Witch] = 1,
	[EClassesIds.Slime] = 1,
}) :: { [number]: number }

-- The ability a bot of class `classId` casts, nil for none.
function BotsCore.AbilityOf(classId: number): TData.TAbility?
	local class = DataCore.Classes.ById[classId]
	local slot = BotsCore.CLASSES[classId]
	return if class and slot then class.Abilities[slot] else nil
end

-- The hold of a gun a bot's arms take as any other player's do (BodyPoseController's own hold alone): a melee weapon, a
-- book or an instrument poses the body through its player's own code.
local HOLDS: { [string]: true } = table.freeze({ Pistol = true, Rifle = true, Heavy = true, Launcher = true })

-- The guns of the first weeks alone: a bot never shows off what its own player is still saving for.
local RARITIES: { [string]: true } = table.freeze({ Common = true, Uncommon = true, Rare = true })

-- Whether a bot can carry `gun`: it shoots plain bullets and is anybody's to have.
function BotsCore.CanCarry(gun: TData.TGun): boolean
	if
		not RARITIES[gun.Rarity]
		or not HOLDS[gun.Hold]
		or gun.Spell
		or gun.ProjectileSpeed
		or gun.Bundle
		or gun.IsDailyPrize
	then
		return false
	end
	return SwitchesCore.IsOn("Weapons", gun.Name)
end

-- A gun a tier, drawn with `random`; a tier with none a bot can carry keeps the gun of the one before.
function BotsCore.DrawGuns(random: Random): { number }
	local drawn: { number } = {}
	for tier, guns in LoadoutCore.ByTier do
		local fit: { number } = {}
		for _, gun in guns do
			if BotsCore.CanCarry(gun) then table.insert(fit, gun.Id) end
		end
		drawn[tier] = if #fit > 0 then fit[random:NextInteger(1, #fit)] else drawn[tier - 1]
	end
	return drawn
end

-- One class more or less at random: none that is in `taken` while another is left.
function BotsCore.DrawClass(random: Random, taken: { number }): number
	local free: { number }, all: { number } = {}, {}
	for classId in BotsCore.CLASSES do
		local class = DataCore.Classes.ById[classId]
		if not class or not class.Enabled or not SwitchesCore.IsOn("Classes", class.Name) then continue end
		table.insert(all, classId)
		if not table.find(taken, classId) then table.insert(free, classId) end
	end
	-- A dictionary's order is nobody's: drawn from a list that has one.
	table.sort(free)
	table.sort(all)
	local from = if #free > 0 then free else all
	return if #from > 0 then from[random:NextInteger(1, #from)] else EClassesIds.Human
end

return table.freeze(BotsCore)
