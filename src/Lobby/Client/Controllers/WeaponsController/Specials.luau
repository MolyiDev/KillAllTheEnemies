-- What the weapons screen's ? says a gun does beyond shooting (its special attack or what its shot leaves), worked
-- out from its data and its core's numbers so the words follow a rebalance, and from the local player's worn pieces
-- (PassivesCore.Shape) so they say what their gun does in their hands: a big move every 6th shot, not 8th. A gun that
-- only shoots has none, and no ?: its trait tags already say what its bullets do.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local wornEquipment = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wornEquipment)
local AxeCore = require(ReplicatedStorage.GlobalShared.Core.AxeCore)
local BoomboxCore = require(ReplicatedStorage.GlobalShared.Core.BoomboxCore)
local DiceCore = require(ReplicatedStorage.GlobalShared.Core.DiceCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local DebuffsCore = require(ReplicatedStorage.GlobalShared.Core.DebuffsCore)
local EyeBookCore = require(ReplicatedStorage.GlobalShared.Core.EyeBookCore)
local GuitarCore = require(ReplicatedStorage.GlobalShared.Core.GuitarCore)
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local FrogCore = require(ReplicatedStorage.GlobalShared.Core.FrogCore)
local SharkCore = require(ReplicatedStorage.GlobalShared.Core.SharkCore)
local SkullStaffCore = require(ReplicatedStorage.GlobalShared.Core.SkullStaffCore)
local BoulderCore = require(ReplicatedStorage.GlobalShared.Core.BoulderCore)
local SpatulaCore = require(ReplicatedStorage.GlobalShared.Core.SpatulaCore)
local TData = require(ReplicatedStorage.Types.TData)

local LocalPlayer = Players.LocalPlayer

local Specials = {}

-- "6th", "12th", "21st".
local function ordinal(count: number): string
	local tens = count % 100
	if tens >= 11 and tens <= 13 then return `{count}th` end
	local last = count % 10
	local suffix = if last == 1 then "st" elseif last == 2 then "nd" elseif last == 3 then "rd" else "th"
	return `{count}{suffix}`
end

-- "4", "4.5": seconds a duration passive can leave uneven.
local function seconds(value: number): string
	local tenths = math.round(value * 10)
	return if tenths % 10 == 0 then tostring(tenths // 10) else string.format("%.1f", tenths / 10)
end

-- The gun's words, nil for a gun that only shoots.
local function words(gun: TData.TGun): string?
	local lines = {}
	local count = 0

	if gun.Spell == "Smack" then
		count += 1
		lines[count] = "Monsters it kills fly off and knock the crowd over like pins."
		count += 1
		lines[count] =
			`Every {ordinal(SpatulaCore.FlipEvery(gun))} swing is a FLIP: a huge scoop that hits up to {SpatulaCore.Tune.FLIP_STRUCK} monsters and throws them high.`
	elseif gun.Spell == "Eye" then
		count += 1
		lines[count] = "Every shot is an eye that pulls nearby monsters together and bursts."
		count += 1
		lines[count] =
			`Every {ordinal(EyeBookCore.HoleEvery(gun))} shot opens a HOLE that drags the whole crowd in and blows it apart.`
	elseif gun.Spell == "Fireball" and gun.SplashRadius then
		count += 1
		lines[count] =
			"Bursts on the first monster it hits, burning everything around it and throwing the monsters it kills."
	elseif gun.Spell == "Beat" then
		count += 1
		lines[count] = "Every shot is a beat: a ring of sound that hits every monster around you and slows it down."
		count += 1
		lines[count] =
			`Every {ordinal(PassivesCore.Every(BoomboxCore.Tune.DROP_EVERY, gun))} beat is the BASS DROP: a bigger ring that hits harder and blasts the crowd back.`
	elseif gun.Spell == "Strum" then
		count += 1
		lines[count] =
			"Every strum sends a wave of sound down your aim that hits every monster in it and knocks it back."
		count += 1
		lines[count] =
			`Every {ordinal(PassivesCore.Every(GuitarCore.Tune.PYRO_EVERY, gun))} strum is the PYRO: a wall of fire rolls out after the wave, jets bursting up all across it, scorching everything in front of you.`
	elseif gun.Spell == "Crack" then
		count += 1
		lines[count] =
			"Every crack lashes out to where you aim: its tip SNAPS the monsters there, and the lash stings any it passes."
		count += 1
		lines[count] = "The farther away the tip lands, the harder it hits."
	elseif gun.Spell == "Chop" then
		count += 1
		lines[count] =
			"Every swing sweeps the WHOLE front, left then right: a slash flies out and cuts every monster in front of you."
		count += 1
		lines[count] =
			`Every {ordinal(AxeCore.SlamEvery(gun))} swing is a SLAM: the axe crashes down and a fissure tears through the crowd ahead.`
		count += 1
		lines[count] = `The lower your health, the harder it hits: up to {AxeCore.Tune.RAGE_MOST} times as hard.`
		count += 1
		lines[count] = "Every monster it kills gives you a little health back."
	elseif gun.Spell == "Dice" then
		count += 1
		lines[count] =
			"Throws two dice that bowl through monsters and blow up where they stop: the higher the roll, the bigger the blast."
		count += 1
		lines[count] = "DOUBLES fuse into a GIANT DIE that drops and crushes everything under it."
		count += 1
		lines[count] =
			`Every {ordinal(DiceCore.LuckyEvery(gun))} throw is LUCKY: golden dice that roll high and land doubles far more often.`
		count += 1
		lines[count] =
			`Every {ordinal(DiceCore.MegaEvery(gun))} throw is MEGA LUCKY: THREE golden dice with triple the luck. Double sixes hit like a JACKPOT.`
	elseif gun.Spell == "Harpoon" and gun.Harpoon then
		count += 1
		lines[count] =
			"Fires a harpoon to where you aim: it goes through every monster on its way and drags them along with it."
		count += 1
		lines[count] =
			`Where it lands it SLAMS them down, hitting everything around: the more monsters it drags (up to {gun.Harpoon.Most}), the bigger the slam.`
	elseif gun.Spell == "Shark" then
		count += 1
		lines[count] = "Launches a SHARK at where you aim: it BITES every monster it flies through on its way."
		count += 1
		lines[count] = "Then it DIVES into the ground with a CHOMP and a shockwave, throwing the monsters into the air."
		count += 1
		lines[count] =
			"The further it flies, the BIGGER it grows and the harder it bites: shoot from far to let it build up."
		count += 1
		lines[count] =
			`Every {ordinal(SharkCore.GiantEvery(gun))} shot is a GIANT SHARK: black, with a huge bite that swallows what it kills.`
	elseif gun.Spell == "Frog" then
		count += 1
		lines[count] =
			"Launches a TOAD at where you aim: it lands on a monster's head, SQUASHES it and splashes bog water on everything around."
		count += 1
		lines[count] =
			`Then it HOPS on from monster to monster, deeper into the crowd: {FrogCore.Tune.HOPS} landings every shot.`
		count += 1
		lines[count] =
			`Every {ordinal(FrogCore.BullEvery(gun))} shot is a GIANT BULLFROG: huge and purple, its landings SLAM the ground and throw monsters into the air.`
	elseif gun.Spell == "Skulls" then
		local tune = SkullStaffCore.Tune
		count += 1
		lines[count] =
			`Every cast, {tune.SKULLS} flaming skulls burst out of its jaws and HUNT: each one bites {tune.BITES} different monsters near your aim, one after another.`
		count += 1
		lines[count] =
			`Every {ordinal(SkullStaffCore.HeadEvery(gun))} cast is the DEATH'S HEAD: a giant skull that chomps its way through the crowd, swallowing what it kills, then bursts into {tune.SWARM} more skulls.`
	elseif gun.Spell == "Boulder" then
		count += 1
		lines[count] =
			"Rips a rock out of the ground and throws it: it SMASHES into a crowd and bursts into flying stones."
		local last = ordinal(#BoulderCore.STAGES)
		count += 1
		lines[count] =
			`Every throw's rock is BIGGER than the last, up to a giant BOULDER on the {last} that FLATTENS everything in a line, then it starts small again.`
		count += 1
		lines[count] =
			"Press fire again just as the ring of stones closes on your rock: it SNAPS together and flies at once, bigger. Too early and it CRACKS."
	elseif gun.Spell == "Flask" and gun.Puddle then
		count += 1
		lines[count] =
			`Shatters where it lands and leaves a poison puddle for {seconds(gun.Puddle.Seconds)} seconds that melts every monster standing in it.`
	end
	if gun.Stick then
		count += 1
		lines[count] =
			`Bolts stick in what they hit and EXPLODE a moment later. Up to {gun.Stick.MaxBolts} bolts in the same monster make one GIANT blast.`
	end
	-- A fire that travels (TDebuffMark Catch and Spread: the Flare Gun's).
	for _, mark in gun.Marks or {} do
		if mark.Debuff ~= "Burn" or not (mark.Catch or mark.Spread) then continue end
		count += 1
		lines[count] = `Flares stick in what they hit and set it BURNING for {seconds(
			DebuffsCore.Seconds(mark) * (gun.DurationScale or 1)
		)} seconds.`
		count += 1
		lines[count] =
			"The fire CATCHES every monster pressed against a burning one, and LEAPS to the next monster when a burning one dies."
	end
	-- A chill that freezes and shatters (TDebuffMark "Chill": the Freeze Ray's).
	for _, mark in gun.Marks or {} do
		if mark.Debuff ~= "Chill" or mark.Strength <= 0 then continue end
		local tune = DebuffsCore.Tune
		if gun.Charge then
			count += 1
			lines[count] = "Each shot CHARGES up, then fires a thick ray of frost through everything in its way."
		end
		count += 1
		lines[count] =
			`Frost CHILLS what it hits, slowing it down. The {ordinal(math.ceil(1 / mark.Strength - 1e-6))} hit FREEZES it solid: it takes {math.round(
				(tune.BRITTLE_SCALE - 1) * 100
			)}% more from every blow.`
		count += 1
		lines[count] =
			`A monster killed while frozen SHATTERS, blasting ice into up to {tune.SHATTER_MOST} monsters around it.`
	end
	if gun.Chain then
		count += 1
		lines[count] = `Each bolt jumps on to {gun.Chain.Jumps} more monsters nearby.`
	end
	if gun.Strike then
		count += 1
		lines[count] =
			`Every {ordinal(gun.Strike.Every)} shot calls down a THUNDER STRIKE that blasts everything around the target.`
	end
	if count == 0 then return nil end

	return table.concat(lines, "\n")
end

-- Each gun's words by its Id as anybody holds it, worked out once: only the guns that do more than shoot are in it,
-- whatever is worn.
Specials.ByGunId = {} :: { [number]: string }
for _, gun in DataCore.Weapons.All do
	Specials.ByGunId[gun.Id] = words(gun)
end
table.freeze(Specials.ByGunId)

-- Each gun's words by its Id as the local player holds it now, by what they wear.
function Specials.Worn(): { [number]: string }
	local texts = {}
	for _, gun in DataCore.Weapons.All do
		texts[gun.Id] = words(wornEquipment.Shape(gun, LocalPlayer))
	end

	return texts
end

return table.freeze(Specials)
