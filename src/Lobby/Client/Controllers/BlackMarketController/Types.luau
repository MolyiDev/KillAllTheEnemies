-- The black market screen's state and what its pieces ask of the controller.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

export type TState = {
	Scale: (number?) -> number,
	-- UI time (UiClock), stepped only while something moves.
	Now: (number?) -> number,
	IsOpen: (boolean?) -> boolean,
	ToggledAt: (number?) -> number,
	-- This player's six, in cocoon order: their own restock while it lasts, everybody's otherwise.
	Stock: ({ TData.TGun }?) -> { TData.TGun },
	-- When the cards were last dealt again (a restock), on UI time.
	DealtAt: (number?) -> number,
	-- When the cards on show began to leave for a new six (a restock), on UI time; the new are dealt at DealtAt.
	LeftAt: (number?) -> number,
	-- Each gun held, by data Id (WeaponsController), and the shards held by EShardsIds (MutationController).
	Levels: () -> { [number]: number },
	Energy: () -> { [number]: number },
	-- The cocoon picked, 0 for none.
	Picked: (number?) -> number,
	-- The gun a Buy is out for, 0 for none.
	Pending: (number?) -> number,
	-- A sale's show: the gun, and when the server allowed it (UI time); the cards stand aside while it plays.
	SoldGun: (number?) -> number,
	SoldAt: (number?) -> number,
	-- The card that refused a press, and when.
	Refused: (number?) -> number,
	RefusedAt: (number?) -> number,
	-- Whole seconds to the next restock, counted from the server's clock.
	SecondsLeft: (number?) -> number,
	-- Half hours from now to the stock everybody's is sure to hold a Mythic and a Legendary by (1: the next one); one
	-- may come sooner by the roll.
	MythicIn: (number?) -> number,
	LegendaryIn: (number?) -> number,
	-- Whether the restock is offered to this player, and whether their six are a restock of their own.
	CanRestock: (boolean?) -> boolean,
	IsOwnStock: (boolean?) -> boolean,
	-- The page on show (1 STOCK, 2 ALL) and when it was last picked. Away from her cave (asked for by a weapon's slab)
	-- the screen is the ALL page alone: the cocoons are only sold in her legs.
	Tab: (number?) -> number,
	TabAt: (number?) -> number,
	IsAway: (boolean?) -> boolean,
	-- The weapon the weapons screen sent here, 0 for none, and one just bought on the ALL page, and when (UI time).
	Focus: (number?) -> number,
	RobuxGun: (number?) -> number,
	RobuxAt: (number?) -> number,
}

export type TActions = {
	Close: () -> (),
	-- The hand on a cocoon's card (0: on none), and off it again.
	Pick: (index: number) -> (),
	Leave: (index: number) -> (),
	Buy: (index: number) -> (),
	Restock: () -> (),
	PickTab: (index: number) -> (),
	-- Roblox's dialog for a weapon sold only here.
	BuyRobux: (gunId: number) -> (),
	-- The gift list for one of them (ShopController's), owned by this player or not.
	GiftRobux: (gunId: number) -> (),
}

return nil
