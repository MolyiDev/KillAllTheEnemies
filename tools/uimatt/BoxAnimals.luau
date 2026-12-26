--!nonstrict
-- What is in the Animal Box (PlanCosmeticBoxes.md 4b), best first, as the boxes' stories draw it: BoxFeed its screen, BoxCards every
-- piece on its card.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local BoxAnimals = {}

-- A piece with a picture of its own (Assets/ui/cosmetic_boxes/pictures, made by its icons/icons.py); Star only holds its place until it is packed.
-- Wide: how much bigger one lying down is drawn on a card, which is wider than it is tall.
local function animal(name: string, kind: string, rarity: string, file: string, line: string, wide: number?): any
	return {
		Name = name,
		Kind = kind,
		Rarity = rarity,
		Picture = EIcons.Star,
		File = file,
		Line = line,
		Wide = wide or 1,
	}
end
BoxAnimals.Items = {
	animal("NINE TAILS", "SET", "Mythic", "NineTails", "EARS, TAILS AND A FOX TO RIDE", 1.12),
	animal("TURTLE SURF", "MOVEMENT", "Legendary", "TurtleSurf", "STAND ON A TURTLE AND SURF", 1.12),
	animal("SNAKE BODY", "MOVEMENT", "Legendary", "SnakeBody", "YOUR LEGS ARE ONE LONG SNAKE", 1.12),
	animal("CRAB BACKPACK", "BACK", "Epic", "CrabBackpack", "A BIG CRAB HOLDS YOUR BACK", 1.12),
	animal("BAT SWARM", "AURA", "Epic", "BatSwarm", "BATS FLY ALL ROUND YOU", 1.12),
	animal("CAT EARS", "BACK", "Rare", "CatEars_Midnight", "THEY TURN AND TWITCH. 4 LOOKS", 1.12),
	animal("CAT TAIL", "BACK", "Rare", "CatTail_Midnight", "IT CURLS AND FLICKS. 4 LOOKS", 1.12),
	animal("RABBIT EARS", "BACK", "Rare", "RabbitEars", "ONE UP, ONE DOWN", 1.12),
	animal("POCKET SPIDER", "BACK", "Rare", "PocketSpider", "IT SITS ON YOUR SHOULDER", 1.12),
	animal("DOG EARS", "BACK", "Common", "DogEars", "THEY FLOP AS YOU RUN", 1.12),
	animal("DOG TAIL", "BACK", "Common", "DogTail", "IT WAGS AND WAGS", 1.12),
	animal("RABBIT TAIL", "BACK", "Common", "RabbitTail", "A BIG BALL OF FLUFF", 1.12),
	animal("TOAD HAT", "BACK", "Common", "ToadHat", "A FAT TOAD SLEEPS ON YOUR HEAD", 1.12),
}
-- What one win of the Mythic gives: three pieces, each under the place it is worn in.
BoxAnimals.Pieces = {
	animal("FOX EARS", "HEAD", "Mythic", "FoxEars", "", 1.12),
	animal("NINE TAILS", "EXTRA", "Mythic", "Tails", "", 1.12),
	animal("GHOST FOX", "MOVEMENT", "Mythic", "GhostFox", "", 1.12),
}

return BoxAnimals
