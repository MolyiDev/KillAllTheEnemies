local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.EyeBook,
	Name = "Eye Book",
	Enabled = true,
	ModelName = "EyeBook",
	Icon = EIcons.WeaponEyeBook,
	Rarity = "Mythic",
	Tier = 4,
	Price = 26000,
	IsBlackMarket = true,
	Kinds = { "Arcane" },
	-- Placed by Balance.md section 3. Quick eyes that land and burst fast (EyeBookCore): bought on a weapon pad on
	-- wave 1 it has to run over it, and at an eye every 0.28 s taking up to 0.85 s to burst it cleared wave 3 slower than
	-- the free Assault Rifle (the user, 2026-12-16; tools/lune/early.luau). Its aim passes over the bodies an eye up will
	-- already take (WeaponController's spellPoint). A burst is never a crit, so it hits harder than a gun's average would
	-- need.
	Damage = 320,
	HoleDamage = 1500,
	Spell = "Eye",
	FireInterval = 0.2,
	Pellets = 1,
	SpreadDeg = 0,
	Range = 160,
	Pierce = 0,
	HitRadius = 0.45,
	Length = 2.2,
	IsPixelArt = true,
	-- The eye's cover faces -Z with the spine on +X (make_book.py): half a turn round shows the cover with the spine
	-- on the left, and a little less shows a sliver of the spine.
	PictureView = { YawDeg = 155, PitchDeg = 10 },
	Hold = "Book",
	-- Unused by a book (eyeBookMotion places its hands), required of every gun.
	Hands = { Right = Vector2.new(0.5, 0.5), Left = Vector2.new(0.5, 0.5) },
	Barrel = 0.5,
	-- A light push a cast, and no rumble: a stream of spells is no minigun.
	RecoilDeg = 0.3,
	Shake = 0,
}

return table.freeze(data)
