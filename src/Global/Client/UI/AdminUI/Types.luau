-- What the admin panel's pieces read and what they may ask for. AdminController owns every source and writes them from
-- the hand and the server's answers; the pieces only read them and call the actions.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local AdminCore = require(ReplicatedStorage.GlobalShared.Core.AdminCore)

export type Source<T> = vide.Source<T>

-- A player in the server, on the panel's list. One table a player while they are here.
export type TPlayer = {
	UserId: number,
	Name: string,
	DisplayName: string,
	IsSelf: boolean,
	-- When something last landed on them or was taken off them (a UiClock stamp), the tag it throws up, and which.
	GotAt: Source<number>,
	GotText: Source<string>,
	IsLoss: Source<boolean>,
}

-- One piece flying from the picture into a player's row: pooled. `At` is when it sets off.
export type TFlight = {
	Icon: Source<string?>,
	Tint: Source<Color3>,
	At: Source<number>,
	-- Which piece of its throw, for its bend, and whose row it lands on, or leaves from on its way back (taken).
	Index: Source<number>,
	To: Source<number>,
	IsBack: Source<boolean>,
}

export type TAdminState = {
	Scale: Source<number>,
	-- The panels' top, in design px on the 1920 x 1080: under whatever the place stands in the top strip.
	Top: Source<number>,
	Now: Source<number>,
	IsOpen: Source<boolean>,
	ToggledAt: Source<number>,
	-- What this player may do here (AdminCore's tabs less what their role cannot).
	Tabs: Source<{ AdminCore.TTab }>,
	Tab: Source<number>,
	-- When the cards last changed: a tab picked, or a search begun or ended.
	TabAt: Source<number>,
	-- What is searched for, "" for nothing.
	Query: Source<string>,
	-- The action on the details, and when it was picked.
	Picked: Source<AdminCore.TAction?>,
	PickedAt: Source<number>,
	Players: Source<{ TPlayer }>,
	-- The players picked, by UserId.
	Chosen: Source<{ [number]: boolean }>,
	Amount: Source<number>,
	AmountAt: Source<number>,
	-- Which of the action's choices, from 1, and what is typed for it.
	Choice: Source<number>,
	Text: Source<string>,
	-- Whether what can be given is taken instead.
	IsTaking: Source<boolean>,
	-- What the one player picked has (AdminCore.Holdings); nil until the server has said, and with none or several picked.
	Held: Source<{ [string]: number }?>,
	-- The section the next tab opens on, "" for its top.
	JumpTo: Source<string>,
	-- A dangerous action pressed once, waiting for the second press until this (-math.huge for none).
	ArmedAt: Source<number>,
	-- A press waiting on the server.
	IsAsking: Source<boolean>,
	-- The server's last answer to what is on the details: its words ("" for none), whether it was done, and when.
	Answer: Source<string>,
	IsAnswerGood: Source<boolean>,
	AnsweredAt: Source<number>,
	-- A press that could not be sent, or that the server turned down.
	RefusedAt: Source<number>,
	-- How many pieces taken have come home to the picture, for it to swallow each.
	Caught: Source<number>,
	Flights: { TFlight },
	-- Written by the pieces as they are laid out, in design px, for a throw to set off and land: the details' picture's
	-- middle from the panels' top, and how far down the player list is scrolled.
	PictureY: Source<number>,
	ListScroll: Source<number>,
}

export type TAdminActions = {
	Close: () -> (),
	PickTab: (index: number) -> (),
	Search: (text: string) -> (),
	Pick: (action: AdminCore.TAction) -> (),
	TogglePlayer: (userId: number) -> (),
	ToggleAll: () -> (),
	SetAmount: (value: number) -> (),
	-- One step up (1) or down (-1), bigger for a bigger number.
	StepAmount: (direction: number) -> (),
	SetChoice: (index: number) -> (),
	SetText: (text: string) -> (),
	SetTaking: (isTaking: boolean) -> (),
	-- The tab called `word`, opened on its section called `section`.
	Jump: (word: string, section: string) -> (),
	Run: () -> (),
	Stir: (seconds: number) -> (),
}

return nil
