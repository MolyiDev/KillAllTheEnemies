-- What a system hands EdgeMarkController for one mark, and what the controller writes for Mark to draw it by.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)

type Source<T> = vide.Source<T>

-- One thing marked: its picture (an EIcons value), its colour, the world point it points at (its top: the mark stands
-- over it while it is on screen; nil holds the last), and optionally:
-- - Alarm: the seconds left before it is lost (nil: no hurry; 0: going now), ticked over its last few and shaken at.
-- - IsWanted: whether this player needs it shown now (nil: always), as the Crystal Siege's while they man no turret.
-- - ShowFrom: on screen it shows only this many studs or more from the camera's focus (math.huge: only off screen;
--   nil: EdgeMarkController's SHOW_FROM, the thing all but under the crosshair).
-- - Height: how far its foot is under the point marked: the thing counts as on screen while its foot is, though its
--   top is over the view (a tall thing up close).
-- - IsPinnable: false shows it only while its thing is on screen, never pinned to the edge (a second mark on the same
--   thing as another, which would pin on top of it).
-- - IsUpright: with its Height, a thing whose foot is on screen keeps its mark straight over it, held down under the
--   top band where its top is up in it, or beside it at the screen's sides; without it the mark slides along the band
--   toward the middle, over whatever stands there (one crystal of a field of them).
export type TSpec = {
	Picture: string,
	Accent: Color3,
	Where: () -> Vector3?,
	Alarm: (() -> number?)?,
	IsWanted: (() -> boolean)?,
	ShowFrom: number?,
	Height: number?,
	IsPinnable: boolean?,
	IsUpright: boolean?,
}

-- How a mark ended: the thing taken (Done), gone out of reach (Lost), or simply taken off (Gone).
export type TOutcome = "Done" | "Lost" | "Gone"

-- One mark as Mark draws it. Clocks and stamps are UiClock times (-math.huge: never). Position is the card's middle in
-- screen px, Angle the way its pointer points (radians, screen space, y down), Presence how far it is unfolded (0 to 1:
-- it folds away while its thing is on screen and near), IsPinned whether it stands on the screen's edge.
export type TView = {
	Picture: string,
	Accent: Color3,
	-- The gestures' clock, held while none runs, and the brackets' breath's, which never stops.
	Now: () -> number,
	Breath: () -> number,
	Scale: () -> number,
	Position: Source<Vector2>,
	Angle: Source<number>,
	IsPinned: Source<boolean>,
	Presence: Source<number>,
	-- Seconds left before it is lost (-1: no hurry), as the mark draws them: whole seconds over its last few, 0 going.
	Alarm: Source<number>,
	AddedAt: Source<number>,
	HitAt: Source<number>,
	TickAt: Source<number>,
	EndedAt: Source<number>,
	Outcome: Source<TOutcome>,
}

return nil
