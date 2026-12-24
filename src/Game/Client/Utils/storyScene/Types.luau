-- A story scene as its data module has it (Scenes/, written by Assets/cinematics/trex_story/game/export.py from its
-- film). Everything is in the stage's own frame, in studs and seconds.
local Track = require(script.Parent.Track)

type TRaw = Track.TRaw

-- A look of a loose crystal from At on: a model of Models.TRexStory, in one of its Floods' pictures if named.
export type TLook = { At: number, Model: string, Picture: string? }
export type TProp = {
	Looks: { TLook },
	Size: number,
	At: number,
	-- Gone at Till (nil: there to the end).
	Till: number?,
	Way: TRaw,
	Shine: TRaw?,
	-- A splinter, thrown and soon gone: left out below High.
	IsSpare: boolean?,
}
-- Loose bits thrown at once (or over Over seconds), as an emitter throws them.
export type TGrains = {
	At: number,
	Over: number?,
	Count: number,
	Place: Vector3,
	Box: Vector3,
	Way: Vector3,
	Speed: { number },
	Spread: number,
	Fall: number,
	Life: { number },
	Size: { number },
	Colors: { Color3 },
	IsLit: boolean?,
}
-- The floor's blocks lifted by what goes under them: Cells the ones it ever reaches (packed x, z), Bumps where it is
-- (x, z, how high, ahead, behind, to a side) along Way.
export type THeave = {
	At: number,
	Till: number,
	Left: number,
	Count: number,
	Cells: string,
	Bumps: { TRaw },
	Way: Vector3?,
}
export type THole = { At: Vector3, T: number, Kind: string, Look: Vector3, Shut: number?, Hot: number? }
export type TStillPart = {
	Name: string,
	Middle: Vector3,
	Size: Vector3,
	Color: Color3,
	Variant: string?,
	HasShadow: boolean?,
}
export type TLamp = { Color: Color3, Range: number, HasShadows: boolean?, Way: TRaw }
export type TRay = { At: number, Till: number, Way: TRaw, Colors: { Color3 }, Taper: number }
export type TDead = { T: number, At: Vector3, Facing: Vector3, Kind: string, Speed: number, Walk: number }
export type TEffect = {
	Kind: string,
	T: number,
	At: Vector3?,
	Size: number?,
	Box: Vector3?,
	Along: Vector3?,
	Way: TRaw?,
	Curtain: TRaw?,
	Seconds: number?,
	Reach: number?,
	Speed: number?,
	Radius: number?,
	Name: string?,
	Layer: string?,
	Count: number?,
	Life: number?,
	Scale: number?,
	Surge: number?,
	Color: Color3?,
	Crater: { Radius: number?, Hold: number?, Size: number? }?,
}
export type TBody = {
	Clip: string,
	-- The rigs of Models.TRexStory it plays on, or "Boss": the match's own.
	Rigs: { string },
	Root: CFrame,
	Till: number?,
	-- A mesh's looks: true its own, a picture of its Floods, false unseen.
	Shown: { [string]: { { At: number, Look: boolean | string } } }?,
	Heart: TRaw?,
	Shine: TRaw?,
}
export type TScene = {
	Seconds: number,
	-- Played on the map; false: in a place of its own, away from it.
	HasMap: boolean,
	Lens: { TRaw },
	Jolts: { { At: number, Size: number } },
	Wander: number,
	Black: TRaw,
	White: TRaw,
	Bars: TRaw,
	Title: { Name: string, Role: string, At: number, Out: number?, Color: Color3 }?,
	Light: { [string]: { [string]: TRaw } },
	Lamps: { TLamp }?,
	Body: TBody,
	Props: { TProp }?,
	Grains: { TGrains }?,
	Heaves: { THeave }?,
	Holes: { THole }?,
	Still: { Model: string, Parts: { TStillPart } }?,
	Rays: { TRay }?,
	Pods: { { T: number, At: CFrame } }?,
	Dead: { TDead }?,
	Field: { { At: Vector3, Look: number, Turn: number, Size: number } }?,
	Effects: { TEffect },
	Sounds: { { At: number, Group: string, Name: string } },
	-- The second the last sparks of a burst are taken out of the air, before a quiet, close shot.
	Sweep: number?,
	-- An entrance's: where he stands as it ends, and the second of his Idle he is at.
	EndsAt: CFrame?,
	IdleAt: number?,
}

return {}
