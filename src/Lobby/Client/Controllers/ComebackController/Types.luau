-- What the WELCOME BACK screen reads and asks for (ComebackController's init owns every source).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local TData = require(ReplicatedStorage.Types.TData)

export type Source<T> = vide.Source<T>

-- One card of the gift.
export type TPrizeCard = {
	Kind: "Gems" | "Spins" | "Brews",
	Amount: number,
	Picture: string,
	-- Its word on the card's plate, marked for the screen (Translate.Mark).
	Word: string,
	Accent: Color3,
	Color: Color3,
	-- Its picture's size beside the others': the wheel's fills its box where the Gems' does not.
	Share: number,
}

-- What it opens with. Slipped is the day the streak would be on and Day the one it is on, 0 when it did not slip (or to
-- day 1); Gun the weapon they can nearly pay for, nil for their next level.
export type TView = {
	Prizes: { TPrizeCard },
	Slipped: number,
	Day: number,
	Gun: TData.TGun?,
	-- The player's as it opens.
	Gems: number,
	Level: number,
	Xp: number,
}

export type TState = {
	-- Screen px per px of the 1920 x 1080 page, and the screen's size in the page's px.
	Scale: Source<number>,
	Screen: Source<Vector2>,
	-- UiClock time, written while it is up.
	Now: Source<number>,
	IsOpen: Source<boolean>,
	-- The opening's 0 (moved back by a press that hurries it), and when it was thanked for and the server had paid
	-- (math.huge until then).
	OpenedAt: Source<number>,
	TakenAt: Source<number>,
	-- THANKS pressed, and a press that hurried the opening: their moments.
	PressedAt: Source<number>,
	HurriedAt: Source<number>,
}

export type TActions = {
	-- A press anywhere while it comes in, or on the button.
	Press: () -> (),
	-- Where the wheel and the flask are kept in the lobby, on the page (nil while it is not there).
	KeptAt: (kind: string) -> Vector2?,
}

return nil
