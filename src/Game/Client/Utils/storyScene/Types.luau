-- A story scene as its data module has it (Scenes/, written by Assets/cinematics/trex_story/game/export.py from its
-- film, and by Assets/cinematics/queen_story/game/export.py for the Spider Queen's: what only hers have is optional).
-- Everything is in the stage's own frame, in studs and seconds.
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
	-- Seen close, or one of the pieces something is made of: never left out, whatever the device.
	IsKept: boolean?,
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
	-- Its air's drag, the clock it flies on (a track of how fast that runs), how thin it is of its length.
	Drag: number?,
	Pace: TRaw?,
	Narrow: number?,
	-- Thinned by the tier alone, whatever else is in the air.
	IsWhole: boolean?,
}
-- Grains drawn in to one place, faster and faster: Linear of the way evenly, the rest by Power. Grains: a key each, where
-- from (3), where to (3), from and till when, how big, how high it hops. Long: a shred this long, laid along its way.
export type TPull = { Grains: TRaw, Linear: number, Power: number, Color: Color3, IsLit: boolean?, Long: number? }
-- What glitters where it is until the scene's end. Spots: a key each, its place (3), from when, how big.
export type TGlitter = { Spots: TRaw, Color: Color3 }
-- The floor's blocks lifted by what goes under them: Cells the ones it ever reaches (packed x, z), Bumps where it is
-- (x, z, how high, ahead, behind, to a side) along Way.
export type THeave = {
	At: number,
	Till: number,
	Left: number,
	-- How far a block leans down the side of what lifts it (degrees).
	Tilt: number,
	Count: number,
	Cells: string,
	Bumps: { TRaw },
	Way: Vector3?,
}
-- T under 0: it stood open long before the scene.
export type THole = { At: Vector3, T: number, Kind: string, Look: Vector3, Shut: number?, Hot: number? }
export type TStillPart = {
	Name: string,
	Middle: Vector3,
	Size: Vector3,
	Color: Color3,
	Variant: string?,
	HasShadow: boolean?,
}
-- At and Rise: shoved up out of the floor by so many studs at that second (nil: there from the start). IsSceneOnly: none
-- of it is left on the map after the scene. IsLeft: it is only there after it (what rose a part at a time, in one).
export type TStill = {
	Model: string,
	Turn: number?,
	At: number?,
	Rise: number?,
	IsSceneOnly: boolean?,
	IsLeft: boolean?,
	Parts: { TStillPart },
}
-- Way: its place (3), how bright; with an Angle a spot light, and what it is aimed at (3). IsSpare: not on a weak device.
export type TLamp = {
	Color: Color3,
	Range: number,
	HasShadows: boolean?,
	Angle: number?,
	IsSpare: boolean?,
	-- The light of its pod (which of Pods): with nobody in it, it does not come.
	Pod: number?,
	Way: TRaw,
}
-- Land: how loud it lands, a share. IsBiteHeard: its drill is heard in the rock. HeardFrom: the second it is heard
-- coming from.
export type TPod = { T: number, At: CFrame, Land: number?, IsBiteHeard: boolean?, HeardFrom: number? }
export type TRay = { At: number, Till: number, Way: TRaw, Colors: { Color3 }, Taper: number }
export type TDead = { T: number, At: Vector3, Facing: Vector3, Kind: string, Speed: number, Walk: number }
export type TEffect = {
	Kind: string,
	T: number,
	-- His eyes': out again.
	Till: number?,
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
	-- The Spider Queen's kit: a second place (where a spit flies to), each blade a slam came down on, how hard; dust's
	-- own colour, and how fast it falls (studs a second squared).
	To: Vector3?,
	Feet: { Vector3 }?,
	Strength: number?,
	Tint: Color3?,
	Down: number?,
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
	-- In the picture from this second on, and its clip begins there; nil: from the scene's first.
	At: number?,
	-- How hard each mesh's own glow burns (its EmissiveStrength), and how much of its colour's light it has (1 all of it).
	Shines: { [string]: TRaw }?,
	Tones: { [string]: TRaw }?,
}
-- One of the match's monsters: a rig of Models.Enemies on its set's clips. Way: frames, its feet's middle, facing -Z.
export type TCrew = {
	Kind: string,
	Set: string,
	At: number,
	Till: number?,
	Way: TRaw,
	Clips: { { At: number, Name: string, Speed: number?, Fade: number? } },
}
-- One of her young. Clips: a row each time the clip changes; Time: which second of it, unwrapped.
export type TYoung = { At: number, Till: number?, Way: TRaw, Clips: { { At: number, Name: string } }, Time: TRaw }
-- What happens to a line of silk: struck (Size: studs), a hump of light run along it (Size: its seconds; IsBack: from
-- its second end), its sag changed (Size, at Rate), parted for good (Size: how far along).
export type TSilkCue = {
	T: number,
	Kind: "Pluck" | "Pulse" | "Slack" | "Cut",
	Size: number,
	Rate: number?,
	IsBack: boolean?,
}
-- A line of silk. Way: both its ends (6; one key: it stands still). IsSolid: lit by the scene as the cave's own webs;
-- Lit: a flat colour whatever the light; neither: glowing as in the fight. Sway (3): how far its middle is off its
-- place, less toward its ends (the sine of the share along).
export type TStrand = {
	Lengths: number,
	Thick: number,
	Sag: number,
	At: number,
	Till: number?,
	Way: TRaw,
	Lit: Color3?,
	IsSolid: boolean?,
	Cues: { TSilkCue },
	Sway: TRaw?,
}
-- Mission 1's signal thread, by the film's own formula (Assets/cinematics/queen_story/m1_opening.py: `thread`, `fall`,
-- `pulse`): from the web's Knot (3) to a Stone on the floor, Long studs, struck at its Notches, the call let go at Go and
-- down it in Down seconds. Ties: where in the web its four short ends are (3).
export type TSignal = {
	Knot: TRaw,
	Stone: Vector3,
	Long: number,
	Notches: { { T: number, Size: number, IsBack: boolean? } },
	Go: number,
	Down: number,
	Ties: { TRaw },
	Color: Color3,
}
-- A thin ring of air running out from At, square to Way, From to To studs from its middle, Drift studs along Way by its
-- end. Square: 4 a rounded square, 2 a circle. Colors: its line, and the wider one behind it.
export type TRing = {
	T: number,
	Seconds: number,
	At: Vector3,
	Way: Vector3,
	From: number,
	To: number,
	Bright: number,
	Thick: number,
	Drift: number,
	Square: number,
	Colors: { Color3 },
}
-- A soft field of light in the haze, Long along Up and Wide across. Bright: 0 to 1.
export type TGlow = {
	At: Vector3,
	Up: Vector3,
	Long: number,
	Wide: number,
	Emission: number,
	Color: Color3,
	Bright: TRaw,
}
-- A ray's halo alone, a glow with no edge. Way: from (3), its unit way (3), how long, how wide.
export type TSoft = { At: number, Till: number, Way: TRaw, Color: Color3, Taper: number }
-- Her voice out of her mouth. Way: the mouth (3), the way it faces (3), how hard. Open: how far the inner and the outer
-- jets lean off that way (degrees); Clear: how far out what flies is first seen.
export type TVoice = {
	T: number,
	Till: number,
	Way: TRaw,
	Size: number,
	Rate: number,
	Clear: number,
	Open: { number },
}
-- An eye catching the light, at Way (3).
export type TGleam = {
	T: number,
	Seconds: number,
	Way: TRaw,
	Size: number,
	Sparks: number,
	Front: number,
	Tint: Color3,
	Heart: Color3,
}
-- A plain part on a way of its own (frames), there from At to Till, or riding a Bone of the scene's first body at Rest
-- (in the frame of the rig at rest). Like: the floor's or the roof's own rock, Dark times its colour.
export type TChunk = {
	Size: Vector3,
	Way: TRaw?,
	Bone: string?,
	Rest: CFrame?,
	At: number,
	Till: number?,
	Color: Color3?,
	Like: ("Floor" | "Roof")?,
	Dark: number?,
	IsLit: boolean?,
	HasShadow: boolean?,
	IsSpare: boolean?,
}
-- The map's floor taken out over a square, Half studs each way, for blocks of the scene's own.
export type TCut = { At: number, Till: number?, Place: Vector3, Half: number, Deep: number }
-- The map's rock out of the lens's way: Posts, what is thinner than 8 studs with its middle within Reach of a place and
-- over Over; Crystals, the map's own within Reach of a place (HasCrystals false: every one); Bare: the moss on the
-- ground between two corners in the ground's own look, Dark times its colour.
export type THidesRock = {
	Posts: { { X: number, Z: number, Reach: number, Over: number } }?,
	Crystals: { { X: number, Z: number, Reach: number } }?,
	HasCrystals: boolean?,
	Bare: { X0: number, Z0: number, X1: number, Z1: number, Dark: number }?,
}
export type TScene = {
	-- The folder its models and clips are under (Models, Animations.Enemies); TRexStory without one.
	Story: string?,
	Seconds: number,
	-- Played on the map; false: in a place of its own, away from it.
	HasMap: boolean,
	Lens: { TRaw },
	-- Pod: what a pod does (which of Pods), and gone with it.
	Jolts: { { At: number, Size: number, Pod: number? } },
	Wander: number,
	Black: TRaw,
	White: TRaw,
	Bars: TRaw,
	Title: { Name: string, Role: string, At: number, Out: number?, Color: Color3 }?,
	Light: { [string]: { [string]: TRaw } },
	-- Light is laid over the dig's dusk, as the T-Rex's films were lit; false: over nothing, it has every number.
	HasDusk: boolean?,
	Lamps: { TLamp }?,
	Body: TBody,
	Props: { TProp }?,
	Grains: { TGrains }?,
	Heaves: { THeave }?,
	Holes: { THole }?,
	-- What the map lies on out of the picture from one second to another: the lens is down a hole.
	Under: { number }?,
	-- What stands still in it, a mesh a colour, each made in the frame Turn (a yaw) stands in.
	Still: { TStill }?,
	Rays: { TRay }?,
	Pods: { TPod }?,
	-- However many come, they come down where the film's did, the first of Pods first: the lens goes between them. The
	-- squad lands at the map's places after it.
	HasOwnPlaces: boolean?,
	Dead: { TDead }?,
	-- The meteor's crystals standing round it. Up: the way they grow (nil: up); Palette: a colourway of meteorLayouts.
	-- FieldShine: how much of their own light they give.
	Field: { { At: Vector3, Look: number, Turn: number, Size: number, Up: Vector3?, Palette: string? } }?,
	FieldShine: TRaw?,
	Effects: { TEffect },
	Sounds: { { At: number, Group: string, Name: string } },
	-- The second the last sparks of a burst are taken out of the air, before a quiet, close shot.
	Sweep: number?,
	-- His eye catching is in the scene's own sounds: its usual cue would be heard twice.
	IsEyeSilent: boolean?,
	-- An entrance's: where he stands as it ends, and the second of his Idle he is at.
	EndsAt: CFrame?,
	IdleAt: number?,
	-- More bodies, each on a clip and rigs of its own.
	Bodies: { TBody }?,
	Crew: { TCrew }?,
	Young: { TYoung }?,
	Silk: { TStrand }?,
	Signal: TSignal?,
	-- How far the silk of her den is shaken off its place (3), all of it as one.
	Den: TRaw?,
	-- The map's silk out of the picture: children of the map's Silk, by name or a prefix ending in *.
	HidesMap: { string }?,
	HidesRock: THidesRock?,
	Rings: { TRing }?,
	Glows: { TGlow }?,
	Softs: { TSoft }?,
	Voices: { TVoice }?,
	Gleams: { TGleam }?,
	Chunks: { TChunk }?,
	Pulls: { TPull }?,
	Glitter: { TGlitter }?,
	Cuts: { TCut }?,
	-- How bright the map's own lamps burn, and its hung crystals (1 as they are).
	Lanterns: TRaw?,
	Crystals: TRaw?,
	-- The kits held back for the whole scene: the share of what they throw, by layer; the seconds (from, till) in which no
	-- blow leaves broken slabs standing; the colour of what they knock off the floor.
	Thin: { [string]: number }?,
	Flat: { { number } }?,
	FloorColor: Color3?,
}

return {
	-- The folder of a scene that names none.
	HIS = "TRexStory",
}
