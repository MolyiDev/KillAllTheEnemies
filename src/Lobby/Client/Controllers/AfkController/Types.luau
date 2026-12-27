-- The AFK panel's state and what the lobby hands it (AfkController, Panel).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)

type Source<T> = vide.Source<T>

export type TAfkState = {
	-- UiClock time, written only while something moves (UiClock.Motion).
	Now: Source<number>,
	-- The HUD's scale (Theme.HudScale).
	Scale: Source<number>,
	-- Whether the server has sent the session yet: the panel waits for it.
	IsLive: Source<boolean>,
	-- Real time (os.clock), written once a second: the session's clock and the payout's countdown read it.
	Clock: Source<number>,
	-- The session's seconds as the server last said, and os.clock() when it said so.
	Seconds: Source<number>,
	SecondsAt: Source<number>,
	-- What the session has paid, Gems and XP (percents of a level), the payouts still in the air included.
	Gems: Source<number>,
	Xp: Source<number>,
	-- The BOX SNACKS found by luck, and UiClock's stamp of the last.
	Snacks: Source<number>,
	SnackAt: Source<number>,
	-- os.clock() of the next payout, the interval, and what one pays this player.
	NextAt: Source<number>,
	Interval: Source<number>,
	GemsPer: Source<number>,
	XpPer: Source<number>,
	-- The bar's fill in whole design px, written only as it reaches another.
	Fill: Source<number>,
	-- UiClock stamp of the last payout, and what it paid.
	PaidAt: Source<number>,
	PaidGems: Source<number>,
	PaidXp: Source<number>,
	-- UiClock stamp of the last Gem landing in the HUD (the chip's pulse).
	LandedAt: Source<number>,
	-- The line under the panel: the idle move coming, or a move that failed ("" for none), and its colour's kind.
	Status: Source<string>,
	StatusKind: Source<"Warn" | "Bad">,
	StatusAt: Source<number>,
}

-- The Gems and XP still in the air: the panel's totals and the HUD's count them as they land.
export type THeld = {
	Gems: () -> number,
	Xp: () -> number,
}

-- What the lobby hands the panel so it comes and goes with its HUD (LobbyController.MountAfk).
export type THost = {
	IsCovered: () -> boolean,
	Away: (delay: number) -> () -> number,
	Landing: (delay: number) -> () -> number,
	-- How far down the HUD's top row (the level plate, the Gems counter) reaches, in its 1080 units.
	TopRowBottom: number,
}

export type TAfkActions = {
	Leave: () -> (),
}

return nil
