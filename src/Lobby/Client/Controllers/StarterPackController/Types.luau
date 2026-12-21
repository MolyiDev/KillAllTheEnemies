--!strict
-- The badge's state, actions and looks, shared by its controller, its view (Badge) and what each offer looks like on it
-- (Looks).
local Pieces = require(script.Parent.Pieces)

-- What a piece does as the badge calls and under the hand and a press, `Delay` seconds in: turned whole turns (Spin),
-- rocked (Toss) or swung from its top (Swing) by `Reach` degrees; thrown up and down twice (Hop), kicked back off where
-- it points, `Aim` degrees (Recoil), or flown round (Loop) by `Reach` of the picture; swollen by `Reach`, shaking (Roar).
export type TAct = {
	Kind: "Spin" | "Toss" | "Swing" | "Hop" | "Recoil" | "Loop" | "Roar",
	Reach: number,
	Aim: number?,
	Delay: number?,
}

export type TThingLook = {
	-- When it leaves the point, seconds into the way in.
	Leaves: number,
	-- How far it turns on its way out (degrees), how far its path bows aside (a share of its trip), and how much of the
	-- hand's spread it takes: what stands in front goes furthest.
	Turn: number,
	Bow: number,
	Depth: number,
	-- How far it turns under the hand, degrees.
	Lean: number?,
	Act: TAct?,
	-- What its landing plays, in its look's Sounds.
	Lands: string?,
}

export type TBadgeLook = {
	Image: string,
	-- Back to front, the burst first.
	Pieces: { Pieces.TPiece },
	Title: string,
	Color: Color3,
	-- The light behind it.
	Glow: Color3,
	Things: { [string]: TThingLook },
	-- Its sounds' bank folder (SoundsCore's dotted group): its things' landings and, past the Starter Pack, its Act.
	Sounds: string,
	-- How long before its thing lands a landing's sound starts (its flight is in it).
	LandLead: number?,
	-- Where the light catches it, from the picture's middle (shares of it), one after another.
	Twinkles: { Vector2 },
	-- The saving's middle from the badge's top left, when not at the picture's upper right.
	Sticker: Vector2?,
}

export type TBadgeState = {
	-- The 1080 page's scale.
	Scale: () -> number,
	-- Page px from the screen's right edge to where what stands on the right ends (LobbyController's), nil until laid out.
	RightMargin: () -> number?,
	-- UiClock time, written while a gesture runs (Badge.ARRIVE_SECONDS and the rest say how long each does).
	Now: () -> number,
	-- UiClock time for the light turning behind it, written while the badge is on show; never on the Low tier.
	Idle: () -> number,
	-- How far off its edge it stands (0 in place, 1 gone): it steps aside as the HUD does.
	Away: () -> number,
	-- When it burst in, last called, was last flicked by the hand, was pressed, and ran out (-math.huge for never).
	ShownAt: () -> number,
	CallAt: () -> number,
	FlickAt: () -> number,
	PressedAt: () -> number,
	EndedAt: () -> number,
	-- Whole seconds the offer has left; one with a price instead (Robux) does not run out.
	Left: () -> number,
	Robux: (() -> number)?,
	-- The offer's saving, in whole percents (ShopCore.Saving); under Badge.LEAST_SAVING none is slapped on.
	Percent: number,
}

export type TBadgeActions = {
	-- The hand came onto it: the owner stamps FlickAt once the last flick is over.
	Hover: () -> (),
	-- Pressed: the owner stamps PressedAt and opens the offer's card Badge.OPEN_DELAY later, so the burst is seen.
	Press: () -> (),
}

return nil
