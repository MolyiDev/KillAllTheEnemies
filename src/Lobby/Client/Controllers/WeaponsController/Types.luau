-- What the weapons screen's pieces read and what they may ask for. init.luau owns every source and writes them from
-- the network and the hand; the pieces only read them and call the actions.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local ShardsCore = require(ReplicatedStorage.GlobalShared.Core.ShardsCore)

export type Source<T> = vide.Source<T>

-- What a press is waiting on the server for.
export type TRequest = "Buy" | "Claim" | "Upgrade" | "Equip" | "Show"

-- A level asked for and not answered yet: the gun Id, and the Gems and shards it costs.
export type TUpgradeAsk = { Gun: number, Cost: number, Shards: { ShardsCore.TCost }? }

export type TWeaponsState = {
	Scale: Source<number>,
	-- UiClock time, written only while a timed gesture runs.
	Now: Source<number>,
	-- UiClock time, written every frame while the screen is drawn: only the stage reads it (the idle sway and the gun
	-- in the hand).
	StageClock: Source<number>,
	IsOpen: Source<boolean>,
	ToggledAt: Source<number>,
	-- The tier on show, and when it was last switched to.
	Tier: Source<number>,
	TierAt: Source<number>,
	-- The gun on the stage and in the info panel (a gun Id), and when it changed.
	Selected: Source<number>,
	SelectedAt: Source<number>,
	-- The look of it on show (GunsCore.Look: 0 its own, or the number of one of its skins), owned or not, and when
	-- the hand last picked another. It starts on the look the gun is held in each time a gun comes on.
	Look: Source<number>,
	LookAt: Source<number>,
	-- From Loadout.Sync: owned gun Id -> level, and the gun each tier holds.
	Levels: Source<{ [number]: number }>,
	Equipped: Source<{ number }>,
	-- From Loadout.Sync too, by owned gun Id: the look it is held in, and the looks owned of it (a bit each, the
	-- first skin's the lowest).
	Looks: Source<{ [number]: number }>,
	OwnedLooks: Source<{ [number]: number }>,
	-- The gun worn on the back (a gun Id, 0 for none), when a SHOW or HIDE was last answered and for which gun.
	Shown: Source<number>,
	ShownAt: Source<number>,
	ShownFor: Source<number>,
	Gems: Source<number>,
	-- The shards held, by EShardsIds (MutationController.Energy): a gun's last levels ask for some.
	Energy: () -> { [number]: number },
	-- Whether the player is a Roblox Plus member (Shop.Plus): a gun members get free reads CLAIM FREE, not GET PLUS.
	IsPlusMember: Source<boolean>,
	-- The purchase, claim, equip or SHOW waiting on the server, nil for none.
	Pending: Source<TRequest?>,
	-- The levels asked for and not answered yet, oldest first, and each granted level's moment its Gems set off from
	-- the pill, by gun Id and star: its star lights as they land (LevelStars).
	UpgradeAsks: Source<{ TUpgradeAsk }>,
	UpgradeFlights: Source<{ [number]: { [number]: number } }>,
	-- The answers worth a gesture: the gun, and when its moment starts. A purchase's moment starts once the Gems have
	-- flown into it (Flight), so its stamp is in the future when it is written.
	BoughtGun: Source<number>,
	BoughtAt: Source<number>,
	UpgradedGun: Source<number>,
	UpgradedAt: Source<number>,
	-- When the Gems for the last purchase set off, and where Gems set off from: the HUD's Gems glyph in his 1920 x
	-- 1080, read as they set off.
	PaidAt: Source<number>,
	PaidFor: Source<TRequest>,
	GemsFrom: Source<Vector2>,
	EquippedAt: Source<number>,
	-- A press the server turned down, or one the screen knew it would.
	RefusedAt: Source<number>,
	-- A press on the bottom slab turned down (an EQUIP of a look not owned, a purchase the Gems do not cover), or on
	-- UPGRADE for a gun not owned: the bottom slab shakes, and the gun's lock or price with it.
	LockedAt: Source<number>,
	-- Whether the ? is open (what the gun does beyond shooting, for a gun that does more).
	IsHelpOpen: Source<boolean>,
	-- COLORS (Paint): whether the gun on show can be painted, whether its colours are up in place of its stats and when they last
	-- came or went, and whether a paint is tried on without the pass (the bottom slab sells it).
	CanPaint: () -> boolean,
	IsPainting: () -> boolean,
	PaintingAt: () -> number,
	IsSellingPass: () -> boolean,
}

export type TWeaponsActions = {
	Close: () -> (),
	PickTier: (tier: number) -> (),
	Select: (gunId: number) -> (),
	-- Puts another look of the selected gun on show.
	PickLook: (look: number) -> (),
	-- The bottom slab's press on a gun not owned: buys it with Gems, opens its bundle's card or its Plus card, or claims
	-- it for a Plus member.
	Get: () -> (),
	Upgrade: () -> (),
	-- Puts the selected gun in its tier, held in the look on show; refused for a look not owned.
	Equip: () -> (),
	-- Wears the selected gun on the back, or takes it off when it is the one worn.
	Show: () -> (),
	-- COLORS: the gun's colours in place of its stats, or back (DONE); in them RANDOM, RESET and the way to the pass.
	Paint: () -> (),
	RandomColors: () -> (),
	ResetColors: () -> (),
	BuyPass: () -> (),
	-- Opens or shuts the ?.
	ToggleHelp: () -> (),
	-- Shuts the screen and takes the selected gun to the shooting range in the look on show, owned or not.
	Try: () -> (),
	-- Keeps the clock ticking for a gesture a view starts on its own.
	Stir: (seconds: number) -> (),
}

return nil
