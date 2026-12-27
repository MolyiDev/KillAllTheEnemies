local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- The Crusher's button (EventsService/Kinds/Crusher): the big button on a mast on top of the press, the one thing of it a shot
-- hits. Immune while the press charges; lit, the first blow on it slams the plate. Its feet stand at the middle of the
-- plate's square, but its only aim piece is up on the press's top (Utils/crusherTune's BUTTON_*: change them together),
-- so the crowd under the plate is shot as if it were not there. It never moves, strikes or dies, and is tiny on the
-- floor so the crowd walks through its feet. Drawn by EventsController.Crusher as parts, never as a rig. Never drawn
-- into a wave.
local data: TData.TEnemy = {
	Id = EEnemiesIds.CrusherButton,
	Name = "Crusher Button",
	Enabled = true,
	Description = "The button on top of the Crusher. Shoot it while it glows to slam the press.",
	ModelName = "CrusherButton",
	AnimationSet = "EggSac",
	-- Its own clank on each blow (a stream: SoundsCore's CROWD_EVENTS), never flesh.
	Sounds = { Group = "Events", Hit = "CrusherButtonHit", IsBloodless = true },
	-- The button's red, its collar's yellow and the hull's navy, for the chips a blow knocks off it.
	Pieces = {
		Of = "Metal",
		Bricks = {
			Color3.fromRGB(78, 86, 112),
			Color3.fromRGB(255, 190, 60),
			Color3.fromRGB(128, 134, 152),
		},
		Hero = Color3.fromRGB(255, 190, 60),
	},
	CollisionSize = Vector3.new(0.2, 0.2, 0.2),
	AimPieces = {
		-- crusherTune's BUTTON_* (32.5, 4 and 2.8 in its file) drawn at its SCALE, 11 / 4.
		{ Ahead = 0, Bottom = 89.375, Height = 11, Radius = 7.7 },
	},
	Mass = 100000,
	-- Never worn down: each blow that slams the press gives it all back.
	BaseMaxHealth = 1000000,
	BaseDamage = 0,
	BaseMovementSpeed = 0,
	Attacks = {},
	IntroRound = 1,
	SpawnWeight = 0,
	GoldDrop = 0,
	IsProp = true,
	-- A shot aimed on it or near it while it is lit goes into it, round the press and over the crowd.
	IsAimMagnet = true,
}

return table.freeze(data)
