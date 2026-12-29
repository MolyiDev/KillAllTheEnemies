--!strict
-- The player list's state and actions, as the controller keeps them and the view (Board, Row) reads them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local NameMarksCore = require(ReplicatedStorage.GlobalShared.Core.NameMarksCore)

type Source<T> = vide.Source<T>

-- One player on the list, from the moment they are in the server until their row has closed after they left. Stamps
-- are UiClock time.
export type TEntry = {
	UserId: number,
	-- Their display name, as Roblox's own list shows it.
	Name: string,
	IsSelf: boolean,
	-- Their figures (Profile.Public), and whether they have come yet: a row stands with no numbers until they do.
	HasFigures: Source<boolean>,
	Level: Source<number>,
	-- The Gems shown roll from GemsFrom to Gems from GemsAt.
	Gems: Source<number>,
	GemsFrom: Source<number>,
	GemsAt: Source<number>,
	-- When their level last rose, when they last climbed a place, when their row opened (-math.huge for those already
	-- here as the lobby opened), when they left (math.huge while here).
	LevelAt: Source<number>,
	ClimbedAt: Source<number>,
	JoinedAt: Source<number>,
	LeftAt: Source<number>,
	-- Their place among the players here (1 the first), and their row's slot in the list (the players leaving keep
	-- theirs while it closes).
	Place: Source<number>,
	Slot: Source<number>,
	IsVip: () -> boolean,
	-- An owner's or a YouTuber's mark; its icon stands in for VIP's and a friend's.
	Mark: () -> NameMarksCore.TMark?,
	-- The donation tier they have reached (DonationsCore.TIERS), 0 for none: its bill stands after the badge.
	DonorTier: () -> number,
	-- A friend of this player, and when a friend request was last asked for from their row.
	IsFriend: Source<boolean>,
	RequestedAt: Source<number>,
}

export type TPlayerListState = {
	Now: Source<number>,
	-- Every row in slot order, the closing ones included.
	Entries: Source<{ TEntry }>,
	-- The lobby's 1080 page fit and how far down the screen's top is taken, whether a screen covers the lobby, when the lobby opened, the
	-- highest card on the right while one is up (LobbyController's).
	PageScale: () -> number,
	PageTop: () -> number,
	TopReach: () -> number,
	IsCovered: () -> boolean,
	EnteredAt: () -> number,
	-- The lobby HUD's slide for a piece of its own (0 in place, 1 off its edge) and the light crossing it as it lands,
	-- `delay` after the lobby opens (LobbyController.Away, Landing).
	Away: (delay: number) -> () -> number,
	Landing: (delay: number) -> () -> number,
	RightCardTop: () -> number?,
	-- Page px from the screen's right edge to the top bar's Settings button's right edge, nil until laid out: the
	-- board ends level with it.
	RightMargin: () -> number?,
	-- The rows are folded up under the header, and when that last changed.
	IsFolded: Source<boolean>,
	FoldedAt: Source<number>,
	-- The row whose actions are open (its user id, 0 for none) and when that last changed; the one before it, which
	-- closes meanwhile.
	Picked: Source<number>,
	PickedAt: Source<number>,
	Unpicked: Source<number>,
}

export type TPlayerListActions = {
	Fold: () -> (),
	Pick: (userId: number) -> (),
	AddFriend: (userId: number) -> (),
	Inspect: (userId: number) -> (),
}

return nil
