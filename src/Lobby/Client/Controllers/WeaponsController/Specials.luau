-- What the weapons screen's ? says a gun does beyond shooting (its special attack or what its shot leaves), worked
-- out from its data and its core's numbers so the words follow a rebalance, and from the local player's worn pieces
-- (PassivesCore.Shape) so they say what their gun does in their hands: a big move every 6th shot, not 8th. A gun that
-- only shoots has none, and no ?: its trait tags already say what its bullets do.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local wornEquipment = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wornEquipment)
local AxeCore = require(ReplicatedStorage.GlobalShared.Core.AxeCore)
local BoomboxCore = require(ReplicatedStorage.GlobalShared.Core.BoomboxCore)
local DiceCore = require(ReplicatedStorage.GlobalShared.Core.DiceCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local DrumCore = require(ReplicatedStorage.GlobalShared.Core.DrumCore)
local DebuffsCore = require(ReplicatedStorage.GlobalShared.Core.DebuffsCore)
local EyeBookCore = require(ReplicatedStorage.GlobalShared.Core.EyeBookCore)
local GiantHandsCore = require(ReplicatedStorage.GlobalShared.Core.GiantHandsCore)
local GuitarCore = require(ReplicatedStorage.GlobalShared.Core.GuitarCore)
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local FrogCore = require(ReplicatedStorage.GlobalShared.Core.FrogCore)
local SharkCore = require(ReplicatedStorage.GlobalShared.Core.SharkCore)
local SkullStaffCore = require(ReplicatedStorage.GlobalShared.Core.SkullStaffCore)
local SlimeBlasterCore = require(ReplicatedStorage.GlobalShared.Core.SlimeBlasterCore)
local BoulderCore = require(ReplicatedStorage.GlobalShared.Core.BoulderCore)
local SpatulaCore = require(ReplicatedStorage.GlobalShared.Core.SpatulaCore)
local TData = require(ReplicatedStorage.Types.TData)

local LocalPlayer = Players.LocalPlayer

-- The special melee weapons' (TGun.Spell "Special"), by ModelName: their rules' numbers are in Core/MeleeRules.
local MELEE: { [string]: { string } } = table.freeze({
	YoYo = table.freeze({
		"It flies out through every monster in its way, spins in the crowd for a moment, then snaps back: it hits on the way out and on the way home.",
		"One yo-yo out at a time.",
	}),
	BoxingGloves = table.freeze({
		"Fast punches, left and right: each one hits ONE monster very hard.",
		"Made for bosses and big monsters.",
	}),
	FryingPan = table.freeze({
		"Smacks every monster close in front of you.",
		"A monster it breaks flies on as a spray of bricks that hits the ones behind.",
	}),
	Katana = table.freeze({
		"Every swing sends a wide slash through the crowd and leaves a mark on every monster it cuts.",
		"Every 6th swing cuts every mark again, all at once.",
	}),
	Vacuum = table.freeze({
		"Pulls in the crowd in front of you and swallows every monster it kills.",
		"When the tank is full, it BLASTS everything back out.",
	}),
	LawnMower = table.freeze({
		"Mows every monster you push it into, harder while you move.",
		"Bricks spray out of its side into the crowd.",
	}),
	Jackhammer = table.freeze({
		"Pounds the floor around you: stand your ground and the broken floor grows.",
		"Every 8th blow breaks through and throws every monster on it up.",
	}),
	Scythe = table.freeze({
		"Every sweep cuts the WHOLE front, and a monster left with little health is reaped at once.",
		"Every sweep that reaps or hits a boss feeds the blade a soul.",
		"When it is full, the next swing is the HARVEST: it cuts everything all around you.",
	}),
	DragonClaw = table.freeze({
		"One claw on each hand: every swipe flies on as a wide claw of fire through the whole crowd.",
		"A swipe from above is narrow and flies further, and a boss takes all three edges of each.",
		"Every 6th swipe, both claws cut a burning X that flies out too, and a GIANT dragon's claw comes out of it and rakes across everybody in front of you.",
	}),
})

local Specials = {}

-- "6th", "12th", "21st".
local function ordinal(count: number): string
	local tens = count % 100
	local last = count % 10
	if tens >= 11 and tens <= 13 then return Translate.F("{count}th", { count = count }) end
	if last == 1 then return Translate.F("{count}st", { count = count }) end
	if last == 2 then return Translate.F("{count}nd", { count = count }) end
	if last == 3 then return Translate.F("{count}rd", { count = count }) end
	return Translate.F("{count}th", { count = count })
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
		lines[count] = Translate.T("Monsters it kills fly off and knock the crowd over like pins.")
		count += 1
		lines[count] = Translate.F(
			"Every {nth} swing is a FLIP: a huge scoop that hits up to {flipStruck} monsters and throws them high.",
			{ nth = ordinal(SpatulaCore.FlipEvery(gun)), flipStruck = SpatulaCore.Tune.FLIP_STRUCK }
		)
	elseif gun.Spell == "Eye" then
		count += 1
		lines[count] = Translate.T("Every shot is an eye that pulls nearby monsters together and bursts.")
		count += 1
		lines[count] = Translate.F(
			"Every {nth} shot opens a HOLE that drags the whole crowd in and blows it apart.",
			{ nth = ordinal(EyeBookCore.HoleEvery(gun)) }
		)
	elseif gun.Spell == "Blob" then
		count += 1
		lines[count] = Translate.F(
			"Every shot is a slime that sticks to a monster: {full} of them and it swells up and POPS, hurting everybody around it.",
			{ full = SlimeBlasterCore.Full(false) }
		)
		count += 1
		lines[count] =
			Translate.T("Every pop leaves a slime on the monsters around it, so they pop too, one after another.")
		count += 1
		lines[count] =
			Translate.F("A boss takes {full} slimes, which all pop together.", { full = SlimeBlasterCore.Full(true) })
	elseif gun.Spell == "Fireball" and gun.SplashRadius then
		count += 1
		lines[count] = Translate.T(
			"Bursts on the first monster it hits, burning everything around it and throwing the monsters it kills."
		)
	elseif gun.Spell == "Beat" then
		count += 1
		lines[count] =
			Translate.T("Every shot is a beat: a ring of sound that hits every monster around you and slows it down.")
		count += 1
		lines[count] = Translate.F(
			"Every {nth} beat is the BASS DROP: a bigger ring that hits harder and blasts the crowd back.",
			{ nth = ordinal(PassivesCore.Every(BoomboxCore.Tune.DROP_EVERY, gun)) }
		)
	elseif gun.Spell == "Strum" then
		count += 1
		lines[count] = Translate.T(
			"Every strum sends a wave of sound down your aim that hits every monster in it and knocks it back."
		)
		count += 1
		lines[count] = Translate.F(
			"Every {nth} strum is the PYRO: a wall of fire rolls out after the wave, jets bursting up all across it, scorching everything in front of you.",
			{ nth = ordinal(PassivesCore.Every(GuitarCore.Tune.PYRO_EVERY, gun)) }
		)
	elseif gun.Spell == "Drum" then
		count += 1
		lines[count] =
			Translate.T("Every hit lands on a ghost drum and sends out a wave that hits every monster in front of you.")
		count += 1
		lines[count] = Translate.F(
			"Every {nth} hit is the SKULL DRUM: a huge wave all around you that hits {times} times as hard and blasts the crowd back.",
			{ nth = ordinal(DrumCore.Every(gun)), times = DrumCore.Tune.SKULL }
		)
	elseif gun.Pair and gun.Pair.IsSplit then
		count += 1
		lines[count] = Translate.T(
			"Each hand shoots its own monster: the right one the one you aim at, the left one the next closest."
		)
	elseif gun.Pair then
		count += 1
		lines[count] = Translate.T(
			"Two streams of bullets that sweep across the crowd and close on your aim like scissors, over and over. Both stay on a boss."
		)
	elseif gun.Spell == "Crack" then
		count += 1
		lines[count] = Translate.T(
			"Every crack lashes out to where you aim: its tip SNAPS the monsters there, and the lash stings any it passes."
		)
		count += 1
		lines[count] = Translate.T("The farther away the tip lands, the harder it hits.")
	elseif gun.Spell == "Chop" then
		count += 1
		lines[count] = Translate.T(
			"Every swing sweeps the WHOLE front, left then right: a slash flies out and cuts every monster in front of you."
		)
		count += 1
		lines[count] = Translate.F(
			"Every {nth} swing is a SLAM: the axe crashes down and a fissure tears through the crowd ahead.",
			{ nth = ordinal(AxeCore.SlamEvery(gun)) }
		)
		count += 1
		lines[count] = Translate.F(
			"The lower your health, the harder it hits: up to {rageMost} times as hard.",
			{ rageMost = AxeCore.Tune.RAGE_MOST }
		)
		count += 1
		lines[count] = Translate.T("Every monster it kills gives you a little health back.")
	elseif gun.Spell == "Special" then
		for _, line in MELEE[gun.ModelName] or {} do
			count += 1
			lines[count] = Translate.T(line)
		end
	elseif gun.Swing then
		count += 1
		lines[count] = Translate.T(
			if gun.Swing.Shape == "Arc"
				then "Every swing cuts every monster in front of you."
				elseif gun.Swing.Shape == "Circle" then "Every blow crushes every monster in a circle in front of you."
				else "Every stab goes through every monster in a line in front of you."
		)
	elseif gun.Spell == "Dice" then
		count += 1
		lines[count] = Translate.T(
			"Throws two dice that bowl through monsters and blow up where they stop: the higher the roll, the bigger the blast."
		)
		count += 1
		lines[count] = Translate.T("DOUBLES fuse into a GIANT DIE that drops and crushes everything under it.")
		count += 1
		lines[count] = Translate.F(
			"Every {nth} throw is LUCKY: golden dice that roll high and land doubles far more often.",
			{ nth = ordinal(DiceCore.LuckyEvery(gun)) }
		)
		count += 1
		lines[count] = Translate.F(
			"Every {nth} throw is MEGA LUCKY: THREE golden dice with triple the luck. Double sixes hit like a JACKPOT.",
			{ nth = ordinal(DiceCore.MegaEvery(gun)) }
		)
	elseif gun.Spell == "Harpoon" and gun.Harpoon then
		count += 1
		lines[count] = Translate.T(
			"Fires a harpoon to where you aim: it goes through every monster on its way and drags them along with it."
		)
		count += 1
		lines[count] = Translate.F(
			"Where it lands it SLAMS them down, hitting everything around: the more monsters it drags (up to {most}), the bigger the slam.",
			{ most = gun.Harpoon.Most }
		)
	elseif gun.Spell == "Shark" then
		count += 1
		lines[count] =
			Translate.T("Launches a SHARK at where you aim: it BITES every monster it flies through on its way.")
		count += 1
		lines[count] = Translate.T(
			"Then it DIVES into the ground with a CHOMP and a shockwave, throwing the monsters into the air."
		)
		count += 1
		lines[count] = Translate.T(
			"The further it flies, the BIGGER it grows and the harder it bites: shoot from far to let it build up."
		)
		count += 1
		lines[count] = Translate.F(
			"Every {nth} shot is a GIANT SHARK: black, with a huge bite that swallows what it kills.",
			{ nth = ordinal(SharkCore.GiantEvery(gun)) }
		)
	elseif gun.Spell == "Frog" then
		count += 1
		lines[count] = Translate.T(
			"Launches a TOAD at where you aim: it lands on a monster's head, SQUASHES it and splashes bog water on everything around."
		)
		count += 1
		lines[count] = Translate.F(
			"Then it HOPS on from monster to monster, deeper into the crowd: {hops} landings every shot.",
			{ hops = FrogCore.Tune.HOPS }
		)
		count += 1
		lines[count] = Translate.F(
			"Every {nth} shot is a GIANT BULLFROG: huge and purple, its landings SLAM the ground and throw monsters into the air.",
			{ nth = ordinal(FrogCore.BullEvery(gun)) }
		)
	elseif gun.Spell == "Hands" then
		count += 1
		lines[count] = Translate.T(
			"You pull the strings of a GIANT: every shot, a huge stone hand bursts out of the floor under the monsters."
		)
		count += 1
		lines[count] = Translate.T(
			"One hand punches them into the air and SLAMS down flat. The next one GRABS everybody around it and crushes them."
		)
		count += 1
		lines[count] = Translate.F(
			"Every {nth} shot is the CLAP: two even bigger hands smash together with the whole crowd between them.",
			{ nth = ordinal(GiantHandsCore.ClapEvery(gun)) }
		)
	elseif gun.Spell == "Skulls" then
		local tune = SkullStaffCore.Tune
		count += 1
		lines[count] = Translate.F(
			"Every cast, {skulls} flaming skulls burst out of its jaws and HUNT: each one bites {bites} different monsters near your aim, one after another.",
			{ skulls = tune.SKULLS, bites = tune.BITES }
		)
		count += 1
		lines[count] = Translate.F(
			"Every {nth} cast is the DEATH'S HEAD: a giant skull that chomps its way through the crowd, swallowing what it kills, then bursts into {swarm} more skulls.",
			{ nth = ordinal(SkullStaffCore.HeadEvery(gun)), swarm = tune.SWARM }
		)
	elseif gun.Spell == "Boulder" then
		count += 1
		lines[count] = Translate.T(
			"Rips a rock out of the ground and throws it: it SMASHES into a crowd and bursts into flying stones."
		)
		local last = ordinal(#BoulderCore.STAGES)
		count += 1
		lines[count] = Translate.F(
			"Every throw's rock is BIGGER than the last, up to a giant BOULDER on the {last} that FLATTENS everything in a line, then it starts small again.",
			{ last = last }
		)
		count += 1
		lines[count] = Translate.T(
			"Press fire again just as the ring of stones closes on your rock: it SNAPS together and flies at once, bigger. Too early and it CRACKS."
		)
	elseif gun.Spell == "Flask" and gun.Puddle then
		count += 1
		lines[count] = Translate.F(
			"Shatters where it lands and leaves a poison puddle for {seconds} seconds that melts every monster standing in it.",
			{ seconds = seconds(gun.Puddle.Seconds) }
		)
	end
	if gun.Stick then
		count += 1
		lines[count] = Translate.F(
			"Bolts stick in what they hit and EXPLODE a moment later. Up to {maxbolts} bolts in the same monster make one GIANT blast.",
			{ maxbolts = gun.Stick.MaxBolts }
		)
	end
	-- A fire that travels (TDebuffMark Catch and Spread: the Flare Gun's).
	for _, mark in gun.Marks or {} do
		if mark.Debuff ~= "Burn" or not (mark.Catch or mark.Spread) then continue end
		count += 1
		lines[count] = Translate.F(
			"Flares stick in what they hit and set it BURNING for {seconds} seconds.",
			{ seconds = seconds(DebuffsCore.Seconds(mark) * (gun.DurationScale or 1)) }
		)
		count += 1
		lines[count] = Translate.T(
			"The fire CATCHES every monster pressed against a burning one, and LEAPS to the next monster when a burning one dies."
		)
	end
	-- A chill that freezes and shatters (TDebuffMark "Chill": the Freeze Ray's).
	for _, mark in gun.Marks or {} do
		if mark.Debuff ~= "Chill" or mark.Strength <= 0 then continue end
		local tune = DebuffsCore.Tune
		if gun.Charge then
			count += 1
			lines[count] =
				Translate.T("Each shot CHARGES up, then fires a thick ray of frost through everything in its way.")
		end
		count += 1
		lines[count] = Translate.F(
			"Frost CHILLS what it hits, slowing it down. The {nth} hit FREEZES it solid: it takes {percent}% more from every blow.",
			{ nth = ordinal(math.ceil(1 / mark.Strength - 1e-6)), percent = math.round((tune.BRITTLE_SCALE - 1) * 100) }
		)
		count += 1
		lines[count] = Translate.F(
			"A monster killed while frozen SHATTERS, blasting ice into up to {shatterMost} monsters around it.",
			{ shatterMost = tune.SHATTER_MOST }
		)
	end
	if gun.Chain then
		count += 1
		lines[count] = Translate.F("Each bolt jumps on to {jumps} more monsters nearby.", { jumps = gun.Chain.Jumps })
	end
	if gun.Strike then
		count += 1
		lines[count] = Translate.F(
			"Every {nth} shot calls down a THUNDER STRIKE that blasts everything around the target.",
			{ nth = ordinal(gun.Strike.Every) }
		)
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
