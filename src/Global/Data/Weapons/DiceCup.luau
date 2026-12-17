local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.DiceCup,
	Name = "Dice Cup",
	Enabled = true,
	ModelName = "DiceCup",
	Icon = EIcons.WeaponDiceCup,
	Rarity = "Mythic",
	Tier = 2,
	Price = 4500,
	IsBlackMarket = true,
	Kinds = { "Blast" },
	-- Placed by Balance.md section 3. Each die's blow by its face (DiceCore FACE_SHARE: 0.55 a 1 to 1.55 a 6, an
	-- average of 1, in a square FACE_REACH round it), each body a die rolls through DiceCore ROLL_SHARE of it, doubles one
	-- giant crush (DiceCore.Giant), every sixth throw lucky (DiceCore LUCKY_ROLLS). Width buys its crowds and damage its
	-- boss: they pull apart, so turn both.
	Damage = 53,
	Spell = "Dice",
	FireInterval = 0.8,
	Pellets = 1,
	SpreadDeg = 0,
	-- The farthest the dice are thrown (DiceCore.Throw: never nearer than its MIN_REACH).
	Range = 42,
	Pierce = 0,
	HitRadius = 0.7,
	-- A blow's shove at a share of 1, out of its middle (WeaponService/Spells/Dice).
	Knockback = 3,
	Length = 2.3,
	IsPixelArt = true,
	-- Its pictures stand it up, its mouth on top (its model lies along X with the mouth at -X), turned to show a seal
	-- and looking a little down into the mouth at its dice. A negative yaw faces it right, as every gun does.
	PictureView = { YawDeg = -30, PitchDeg = 20, RollDeg = 90 },
	Hold = "Cup",
	-- Both on the wall's middle (BlockyPack/bake.py): it is held in one hand, posed by diceMotion.
	Hands = { Right = Vector2.new(0.443, 0.5), Left = Vector2.new(0.443, 0.5) },
	Barrel = 0.5,
	-- The slam nudges the view; each blow shakes it by its face and how near it is (DiceController).
	RecoilDeg = 0.7,
	Shake = 0,
}

return table.freeze(data)
