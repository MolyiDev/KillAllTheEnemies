local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EBoxesIds = require(ReplicatedStorage.Types.Enums.Data.EBoxesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The first cosmetic box (PlanCosmeticBoxes.md): kept from players until its screen and its stand are in.
local data: TData.TBox = {
	Id = EBoxesIds.Animal,
	Name = "Animal Box",
	Enabled = false,
	Price = 1000,
	Snacks = 1,
	-- The best first, as its screen shows them.
	Prizes = {
		{
			Name = "Nine Tails",
			Rarity = "Mythic",
			Line = "EARS, TAILS AND A FOX TO RIDE",
			Picture = EIcons.NineTailsSet,
			Looks = { "Fox Ears", "Nine Tails", "Ghost Fox" },
		},
		{ Name = "Turtle Surf", Rarity = "Legendary", Line = "STAND ON A TURTLE AND SURF", Looks = { "Turtle Surf" } },
		{ Name = "Snake Body", Rarity = "Legendary", Line = "YOUR LEGS ARE ONE LONG SNAKE", Looks = { "Snake Body" } },
		{ Name = "Crab Backpack", Rarity = "Epic", Line = "A BIG CRAB HOLDS YOUR BACK", Looks = { "Crab Backpack" } },
		{ Name = "Bat Swarm", Rarity = "Epic", Line = "BATS FLY ALL ROUND YOU", Looks = { "Bat Swarm" } },
		{
			Name = "Cat Ears",
			Rarity = "Rare",
			Line = "THEY TURN AND TWITCH. 4 LOOKS",
			Looks = { "Midnight Cat Ears", "Snow Cat Ears", "Ginger Cat Ears", "Lucky Cat Ears" },
			IsOneLook = true,
		},
		{
			Name = "Cat Tail",
			Rarity = "Rare",
			Line = "IT CURLS AND FLICKS. 4 LOOKS",
			Looks = { "Midnight Cat Tail", "Snow Cat Tail", "Ginger Cat Tail", "Lucky Cat Tail" },
			IsOneLook = true,
		},
		{ Name = "Rabbit Ears", Rarity = "Rare", Line = "ONE UP, ONE DOWN", Looks = { "Rabbit Ears" } },
		{ Name = "Pocket Spider", Rarity = "Rare", Line = "IT SITS ON YOUR SHOULDER", Looks = { "Pocket Spider" } },
		{ Name = "Dog Ears", Rarity = "Common", Line = "THEY FLOP AS YOU RUN", Looks = { "Dog Ears" } },
		{ Name = "Dog Tail", Rarity = "Common", Line = "IT WAGS AND WAGS", Looks = { "Dog Tail" } },
		{ Name = "Rabbit Tail", Rarity = "Common", Line = "A BIG BALL OF FLUFF", Looks = { "Rabbit Tail" } },
		{ Name = "Toad Hat", Rarity = "Common", Line = "A FAT TOAD SLEEPS ON YOUR HEAD", Looks = { "Toad Hat" } },
	},
}

return table.freeze(data)
