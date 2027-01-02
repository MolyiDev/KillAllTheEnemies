local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.GiantHands,
	Name = "Giant Hands",
	Enabled = true,
	ModelName = "GiantHands",
	Icon = EIcons.WeaponGiantHands,
	Rarity = "Mythic",
	Tier = 4,
	-- Never bought: what wave 100's boss is beaten for, on every mission and every difficulty.
	Price = 28000,
	Achievement = "FinalBoss",
	Kinds = { "Blast" },
	-- Every shot a giant's hand bursts out of the floor under the crowd, by turns a Slam and a Grab, and every 6th is two
	-- that clap (GiantHandsCore: each blow's share of this, its reach and its second). Placed by Balance.md section 3.
	Damage = 1100,
	Spell = "Hands",
	FireInterval = 0.85,
	Pellets = 1,
	SpreadDeg = 0,
	Range = 110,
	Pierce = 0,
	HitRadius = 0.5,
	-- Only how wide the smart aim looks for a crowd (AreaAimCore): the Grab's.
	SplashRadius = 8,
	Knockback = 3,
	Length = 2.2,
	IsPixelArt = true,
	Hold = "Puppet",
	Hands = { Right = Vector2.new(0.5, 0.5), Left = Vector2.new(0.5, 0.5) },
	Barrel = 0.5,
	HasCasing = false,
	-- No barrel to it: along its frame a stone hides the heart; from here its body and its five crystals show.
	PictureView = { YawDeg = 95, PitchDeg = 26 },
	-- The blows shake the view by how near they are, not the shot.
	RecoilDeg = 0,
	Shake = 0,
}

return table.freeze(data)
