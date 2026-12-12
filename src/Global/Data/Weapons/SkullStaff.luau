local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.SkullStaff,
	Name = "Skull Staff",
	Enabled = true,
	ModelName = "SkullStaff",
	Icon = EIcons.WeaponSkullStaff,
	Rarity = "Mythic",
	Tier = 4,
	-- Its worth in the tier's order: the Lich bundle is the only way to get it (PlanEquipment.md section 6).
	Price = 27000,
	Bundle = "Lich",
	Kinds = { "Arcane" },
	-- Every cast three flaming skulls burst out of its jaws and hunt: each bites three bodies near the aim, one after
	-- another, for Damage a bite (SkullStaffCore); every 6th cast is the Death's Head, a giant skull that chomps its way
	-- down the aim and bursts into eight more. Balance.md section 3 (2026-12-06): 6.69 beside the Double Axe's 6.63,
	-- 604 a second into a boss (the axe's 616). A hunter finds the few and is capped in the thick by its bites a second:
	-- 2.26 kills a second into 6 bodies (their flight's wait), 11.2 into 45.
	Damage = 112,
	Spell = "Skulls",
	FireInterval = 0.85,
	Pellets = 1,
	SpreadDeg = 0,
	-- How far the aim assist and auto-fire look for a body.
	Range = 160,
	Pierce = 0,
	HitRadius = 0.5,
	Length = 9,
	IsPixelArt = true,
	Hold = "Skull",
	-- Its skull looks along the model's +Z (make_skullstaff.py's FACE_LOOKS), and side on along the barrel a picture
	-- looks at its -Z: half a turn round the staff's own line shows the face, the skull still to the right.
	PictureView = { YawDeg = 0, PitchDeg = 0, RollDeg = 180 },
	-- Diagonal in its pictures, the skull up.
	PictureTiltDeg = 35,
	-- Carried in the right hand on its leather grip (BlockyPack/bake.py), planted by its foot: posed by skullStaffMotion.
	Hands = { Right = Vector2.new(0.266, 0.5), Left = Vector2.new(0.365, 0.5) },
	Barrel = 0.5,
	HasCasing = false,
	RecoilDeg = 0.5,
	Shake = 0,
}

return table.freeze(data)
