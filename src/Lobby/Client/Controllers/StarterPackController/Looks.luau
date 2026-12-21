--!nonstrict
-- How each offer stands on the badge (Badge), by offer Name: its picture's pieces and how each comes and what it does, its
-- name and the colours round it. The pictures are cut by Assets/ui/rendered/starter/layers.py and bundles/layers.py.
local StarterPlayer = game:GetService("StarterPlayer")
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local BundlePieces = require(script.Parent.BundlePieces)
local Pieces = require(script.Parent.Pieces)
local Types = require(script.Parent.Types)

local Palette = Theme.Palette

local AMBER = Color3.fromRGB(255, 171, 48)
-- The bundles' burst colours no palette has; their names are lettered in them (bundles/layers.py's COLORS).
local RED = Color3.fromRGB(255, 82, 72)
local ORANGE = Color3.fromRGB(255, 150, 40)
local VIOLET = Color3.fromRGB(170, 116, 255)

-- A bundle's landing sounds start with their thing's flight (Assets/sounds/Review/Bundles): Badge.luau's Timing.FLY.
local LAND_LEAD = 0.34

-- A bundle's saving, where its picture's upper right holds what must be read.
local UPPER_LEFT = Vector2.new(58, 34)

-- A Gem thrown out last: `index` from the first, 1 up.
local function gem(index: number): Types.TThingLook
	local way = if index % 2 == 1 then 1 else -1
	return {
		Leaves = 0.82 + 0.06 * index,
		Turn = 210 * way,
		Bow = -0.35 * way,
		Depth = 1.1 + 0.08 * index,
		Lean = 5 + index,
	}
end

local Looks: { [string]: Types.TBadgeLook } = {
	StarterPack = {
		Image = "rbxassetid://84347553783009",
		Pieces = Pieces,
		Title = "STARTER PACK",
		Sounds = "UI.StarterPack",
		Color = Palette.Green,
		Glow = AMBER,
		Things = {
			Wheel = { Leaves = 0.36, Turn = 0, Bow = 0, Depth = 0.25, Lands = "Wheel" },
			Pointer = { Leaves = 0.36, Turn = 0, Bow = 0, Depth = 0.25 },
			-- GOOBER tips his head under the hand, the brew tips.
			Goober = { Leaves = 0.48, Turn = -360, Bow = 0.35, Depth = 0.45, Lean = 6, Lands = "Goober" },
			Rifle = { Leaves = 0.6, Turn = 360, Bow = -0.5, Depth = 0.7, Lands = "Rifle" },
			-- Onto the rifle's barrel once it is there, and spread with it, or the hand would pull it off.
			Hanger = { Leaves = 0.71, Turn = -200, Bow = 0.35, Depth = 0.7, Lands = "Hanger" },
			Brew = { Leaves = 0.8, Turn = -150, Bow = 0.4, Depth = 1, Lean = -7, Lands = "Brew" },
			GemA = { Leaves = 0.88, Turn = 220, Bow = -0.4, Depth = 1.1, Lean = 5 },
			GemB = { Leaves = 0.94, Turn = -240, Bow = 0.35, Depth = 1.25, Lean = 9 },
			GemC = { Leaves = 1, Turn = 200, Bow = -0.3, Depth = 1.3, Lean = 8 },
		},
		Twinkles = { Vector2.new(0.08, 0.24), Vector2.new(-0.27, -0.33), Vector2.new(-0.3, 0.22) },
	},
	MinotaurBundle = {
		Image = "rbxassetid://113481989442259",
		Pieces = BundlePieces.MinotaurBundle,
		Title = "MINOTAUR BUNDLE",
		Sounds = "UI.Bundles.Minotaur",
		LandLead = LAND_LEAD,
		Color = RED,
		Glow = RED,
		Things = {
			Horns = {
				Leaves = 0.36,
				Turn = 0,
				Bow = 0,
				Depth = 0.35,
				Act = { Kind = "Toss", Reach = 7 },
				Lands = "Horns",
			},
			Axe = {
				Leaves = 0.54,
				Turn = 720,
				Bow = -0.4,
				Depth = 0.6,
				Act = { Kind = "Spin", Reach = 360 },
				Lands = "Axe",
			},
			Belt = {
				Leaves = 0.72,
				Turn = 0,
				Bow = 0,
				Depth = 0.9,
				Act = { Kind = "Hop", Reach = 0.04, Delay = 0.3 },
				Lands = "Belt",
			},
			GemA = gem(1),
			GemB = gem(2),
			GemC = gem(3),
		},
		Twinkles = { Vector2.new(0.1, -0.33), Vector2.new(-0.39, -0.2), Vector2.new(0.11, 0.35) },
	},
	LichBundle = {
		Image = "rbxassetid://139696638414416",
		Pieces = BundlePieces.LichBundle,
		Title = "LICH BUNDLE",
		Sounds = "UI.Bundles.Lich",
		LandLead = LAND_LEAD,
		Color = Palette.Green,
		Glow = Palette.Green,
		Sticker = UPPER_LEFT,
		Things = {
			Crown = {
				Leaves = 0.38,
				Turn = 0,
				Bow = 0,
				Depth = 0.4,
				Act = { Kind = "Hop", Reach = 0.09 },
				Lands = "Crown",
			},
			Staff = {
				Leaves = 0.56,
				Turn = 360,
				Bow = -0.5,
				Depth = 0.75,
				Act = { Kind = "Toss", Reach = 9, Delay = 0.12 },
				Lands = "Staff",
			},
			-- Hung by its top.
			Phylactery = {
				Leaves = 0.74,
				Turn = -300,
				Bow = 0.4,
				Depth = 1,
				Act = { Kind = "Swing", Reach = 17, Delay = 0.06 },
				Lands = "Phylactery",
			},
			GemA = gem(1),
			GemB = gem(2),
		},
		Twinkles = { Vector2.new(-0.07, -0.2), Vector2.new(0.17, 0.02), Vector2.new(-0.05, 0.29) },
	},
	GargoyleBundle = {
		Image = "rbxassetid://125023447214645",
		Pieces = BundlePieces.GargoyleBundle,
		Title = "GARGOYLE BUNDLE",
		Sounds = "UI.Bundles.Gargoyle",
		LandLead = LAND_LEAD,
		Color = ORANGE,
		Glow = ORANGE,
		Things = {
			Statue = {
				Leaves = 0.38,
				Turn = 0,
				Bow = 0,
				Depth = 0.35,
				Act = { Kind = "Roar", Reach = 0.09 },
				Lands = "Statue",
			},
			Boulder = {
				Leaves = 0.62,
				Turn = 540,
				Bow = -0.4,
				Depth = 0.9,
				Act = { Kind = "Spin", Reach = 360 },
				Lands = "Boulder",
			},
			GemA = gem(1),
			GemB = gem(2),
		},
		Twinkles = { Vector2.new(-0.27, -0.38), Vector2.new(0.09, -0.37), Vector2.new(-0.19, 0.33) },
	},
	BogMonsterBundle = {
		Image = "rbxassetid://119404346850974",
		Pieces = BundlePieces.BogMonsterBundle,
		Title = "MANDRAKE BUNDLE",
		Sounds = "UI.Bundles.Mandrake",
		LandLead = LAND_LEAD,
		Color = VIOLET,
		Glow = VIOLET,
		Things = {
			Pod = {
				Leaves = 0.48,
				Turn = 0,
				Bow = 0.3,
				Depth = 0.6,
				Act = { Kind = "Toss", Reach = 11, Delay = 0.1 },
				Lands = "Pod",
			},
			Toad = {
				Leaves = 0.36,
				Turn = 0,
				Bow = 0,
				Depth = 0.4,
				Act = { Kind = "Hop", Reach = 0.12 },
				Lands = "Toad",
			},
			Launcher = {
				Leaves = 0.66,
				Turn = 360,
				Bow = -0.45,
				Depth = 0.9,
				Act = { Kind = "Recoil", Reach = 0.09, Aim = -10, Delay = 0.34 },
				Lands = "FrogLauncher",
			},
			GemA = gem(1),
			GemB = gem(2),
		},
		Twinkles = { Vector2.new(-0.44, -0.12), Vector2.new(0.28, -0.32), Vector2.new(-0.36, 0.32) },
	},
	WitchBundle = {
		Image = "rbxassetid://136777305406686",
		Pieces = BundlePieces.WitchBundle,
		Title = "WITCH BUNDLE",
		Sounds = "UI.Bundles.Witch",
		LandLead = LAND_LEAD,
		Color = Palette.Pink,
		Glow = Palette.Pink,
		Things = {
			Hat = {
				Leaves = 0.38,
				Turn = -360,
				Bow = 0,
				Depth = 0.4,
				Act = { Kind = "Hop", Reach = 0.08 },
				Lands = "Hat",
			},
			Broom = {
				Leaves = 0.56,
				Turn = 360,
				Bow = -0.6,
				Depth = 0.7,
				Act = { Kind = "Loop", Reach = 0.15 },
				Lands = "Broom",
			},
			GemA = gem(1),
			GemB = gem(2),
			Flask = {
				Leaves = 0.74,
				Turn = -300,
				Bow = 0.4,
				Depth = 1,
				Act = { Kind = "Toss", Reach = 13, Delay = 0.1 },
				Lands = "Flask",
			},
		},
		Twinkles = { Vector2.new(-0.39, -0.24), Vector2.new(0.17, 0.25), Vector2.new(-0.1, 0.32) },
	},
	SharkLauncher = {
		Image = "rbxassetid://102124056810280",
		Pieces = BundlePieces.SharkLauncher,
		Title = "SHARK LAUNCHER",
		Sounds = "UI.Bundles.Shark",
		LandLead = LAND_LEAD,
		Color = Palette.Gold,
		Glow = Palette.Gold,
		Sticker = UPPER_LEFT,
		Things = {
			Launcher = {
				Leaves = 0.42,
				Turn = 360,
				Bow = 0,
				Depth = 0.45,
				Act = { Kind = "Recoil", Reach = 0.13, Aim = -14 },
				Lands = "SharkLauncher",
			},
			GemA = gem(1),
			GemB = gem(2),
			GemC = gem(3),
			GemD = gem(4),
			GemE = gem(5),
		},
		Twinkles = { Vector2.new(0.33, -0.17), Vector2.new(0, 0.24), Vector2.new(-0.42, 0.18) },
	},
	ArsenalBundle = {
		Image = "rbxassetid://98356695497996",
		Pieces = BundlePieces.ArsenalBundle,
		Title = "ARSENAL BUNDLE",
		Sounds = "UI.Bundles.Arsenal",
		LandLead = LAND_LEAD,
		Color = Palette.Gold,
		Glow = Palette.Gold,
		Sticker = UPPER_LEFT,
		-- They fire one after another, the biggest last.
		Things = {
			Harpoon = {
				Leaves = 0.4,
				Turn = 360,
				Bow = 0.3,
				Depth = 0.5,
				Act = { Kind = "Recoil", Reach = 0.1, Aim = -14, Delay = 0.48 },
				Lands = "Harpoon",
			},
			Grenade = {
				Leaves = 0.56,
				Turn = -360,
				Bow = -0.3,
				Depth = 0.6,
				Act = { Kind = "Recoil", Reach = 0.08, Aim = -14, Delay = 0.32 },
				Lands = "Grenade",
			},
			Shotgun = {
				Leaves = 0.72,
				Turn = 360,
				Bow = 0.35,
				Depth = 0.8,
				Act = { Kind = "Recoil", Reach = 0.07, Aim = -14, Delay = 0.16 },
				Lands = "Shotgun",
			},
			Pistol = {
				Leaves = 0.88,
				Turn = -360,
				Bow = -0.35,
				Depth = 1.1,
				Act = { Kind = "Recoil", Reach = 0.05, Aim = -14 },
				Lands = "Pistol",
			},
		},
		Twinkles = { Vector2.new(0.4, -0.38), Vector2.new(-0.1, -0.1), Vector2.new(-0.33, 0.33) },
	},
}

return table.freeze(Looks)
