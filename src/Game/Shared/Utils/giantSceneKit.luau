-- What the giants' scenes are written with (giantScenes, giantSceneMolten, giantSceneShattered, giantSceneCore): the types of a scene's table and the short
-- ways of writing its rows. Places are in his own frame: his left +X, up +Y from the floor his hands rest on, ahead of him +Z.
local giantSceneKit = {}

-- Beside: with somebody of the squad small before him, the eye is by them instead: so far behind them from him (Z), over their floor (Y) and to the side his
-- middle is on (X). Turns: the whole of a run of such keys is mirrored where bodies stand in its way on this side.
export type TKey = {
	Time: number,
	Eye: Vector3,
	Look: Vector3,
	Fov: number,
	Roll: number,
	Beside: Vector3?,
	Turns: boolean?,
}
-- At: on the scene's clock. In, Hold and Out: real seconds, down to Scale, at it, and back.
export type TSlow = { At: number, Scale: number, In: number, Hold: number, Out: number }
-- A number at a second of the scene.
export type TMark = { number }
-- A light of the scene's own: on a bone of his or, with none, at a place in his frame.
export type TLamp = { Bone: string?, Offset: Vector3, Color: Color3, Range: number, Lit: { TMark } }
-- A soft field of light standing in the haze, in his frame.
export type TGlow = { At: Vector3, Wide: number, Long: number, Color: any, Bright: { { number } }, Emission: number? }
-- What of Lighting and its effects by the clock (a second, a value; "Was": as it was found), and fields in the haze.
export type TPlaceLight = { Keys: { [string]: { [string]: { { any } } } }, Glows: { TGlow } }
-- `Count` stones out of `Box` round `Place`, thrown `Way` with so much of any other way, within `Over` seconds.
export type TChunks = {
	At: number,
	Place: Vector3,
	Box: Vector3,
	Way: Vector3,
	Spread: number,
	Speed: { number },
	Size: { number },
	Count: number,
	Like: string,
	Over: number?,
	-- They were there before it: lifted off the lava from From to Last, round its middle, under from Under on and all of them by Shut (coreGather).
	Gather: { From: number, Last: number, Under: number, Shut: number, Out: { number } }?,
}
-- One lot of his light in the air (storyScene's Grains): when on the clip, from where in his frame, in which of the light's colours.
export type TMote = {
	At: number,
	Place: Vector3,
	Box: Vector3,
	Hue: string,
	Count: number,
	Over: number?,
	Life: { number },
	Speed: { number },
	Size: { number },
	IsSpray: boolean?,
}
-- What of him outlasts the burst: a column of light through him, his colour over the whole picture and the day after it, his light coming down, his crystals.
export type TAfter = {
	Column: { At: number, Bone: string, Behind: number, Wide: number },
	Motes: { TMote },
	-- From this second no ember of the lava's flies before his face.
	StillAt: number,
	-- What they are (Models.CoreGiant's), his thrown crystal where it does not say; and from where on him.
	Piece: string?,
	PieceFrom: Vector3?,
	Pieces: { { number } },
}
export type TScene = {
	Seconds: number,
	-- The webs and the posts of the map that stand in the way of these shots are out of this client's world till it is over.
	TakesOut: boolean?,
	-- What his light is through it (giantScenes.AIRS): "Violet" where it does not say.
	Hue: string?,
	Slow: { TSlow },
	Shots: { { TKey } },
	-- The first shot is no cut: the lens goes from where the player's own stood onto its keys within so many seconds.
	Glide: number?,
	Jolts: { TMark },
	-- How much a voice that goes on and on sways the view, slowly.
	Sway: { TMark }?,
	-- From when nobody is seen near the lens.
	Alone: number?,
	Handheld: { TMark },
	Saturation: { TMark },
	Contrast: { TMark },
	Brightness: { TMark },
	Tint: { { any } },
	Lamps: { TLamp },
	TitleAt: number,
	-- A death's: the word it leaves, up from TitleAt till TitleOut; the second he comes down on what lies before him; and which way he is turned for it, degrees
	-- of the world by map (the one with the least of the platforms under him: moves/v4/lies.txt), under the first cut.
	Word: { Name: string, Role: string }?,
	TitleOut: number?,
	Falls: number?,
	-- The platforms his body comes down on, by map: the first gives right after his blow (BREAKS), the others together.
	Under: { [string]: { number } }?,
	-- The sound of the lava going back is held down till this second.
	TideAt: number?,
	-- A death's: what is heard of the place under what it leaves, flat and quiet, come in from At over In and gone with the black (a sound the game has: its group and name, from From in its file).
	-- (Map: heard on that one alone.)
	Bed: { Map: string?, At: number, In: number, Group: string, Name: string, From: number? }?,
	-- The colour of his own dust while it is up, whatever floor it comes off (else the floor's).
	Dust: Color3?,
	-- The loose bricks' sound stops, or starts again, over so many seconds.
	Bricks: { { At: number, IsOn: boolean, Seconds: number } }?,
	After: TAfter?,
	-- Thrown by the clock: the kits' own effects (storyScene's Effects, a Queen's scene's list), and stones big enough to be seen turning.
	Effects: { { [string]: any } }?,
	Chunks: { TChunks }?,
	-- From when till when nothing loose is thrown nearer the lens than his face.
	Clear: { number }?,
	-- When what the kits throw may break the floor (from, till), for good till the scene lets go.
	Broken: { { number } }?,
	-- How dark it goes round his eyes as they catch in a line of light (LIGHT.Star "Line").
	Blink: { { number } }?,
	-- The place's own light by the clock, for each map: what of Lighting and its effects (a second, a value; "Was": as it was found), and fields in the haze.
	Light: { [string]: TPlaceLight }?,
	Faces: { [string]: number }?,
	-- How much of the lava's and the map's light there is: (second, share, seconds to get there).
	Dims: { { number } }?,
	-- How far out from under him the lava is alight by the clock (studs), the light run in to him past that, and what is left of it there.
	Drains: { TMark }?,
	-- How black it is behind him (0 to 1): a day's sky has no other way to go out.
	Backs: { TMark }?,
	-- How white the whole picture is.
	White: { TMark }?,
}

-- (As one kind of row: each effect has fields of its own.)
function giantSceneKit.Effects(list: { any }): { any }
	return list
end
function giantSceneKit.Key(time: number, eye: Vector3, look: Vector3, fov: number, roll: number?): TKey
	return { Time = time, Eye = eye, Look = look, Fov = fov, Roll = roll or 0 }
end
function giantSceneKit.Beside(time: number, eye: Vector3, look: Vector3, fov: number, by: Vector3): TKey
	return { Time = time, Eye = eye, Look = look, Fov = fov, Roll = 0, Beside = by }
end
function giantSceneKit.Turns(time: number, eye: Vector3, look: Vector3, fov: number): TKey
	return { Time = time, Eye = eye, Look = look, Fov = fov, Roll = 0, Turns = true }
end

-- `share` of his `kind` over the place's own `color`.
export type THis = { Kind: string, Share: number, Over: Color3 }
function giantSceneKit.His(kind: string, share: number, over: Color3): THis
	return { Kind = kind, Share = share, Over = over }
end

function giantSceneKit.Chunks(
	at: number,
	place: Vector3,
	box: Vector3,
	way: Vector3,
	spread: number,
	speed: { number },
	size: { number },
	count: number,
	like: string
): TChunks
	return {
		At = at,
		Place = place,
		Box = box,
		Way = way,
		Spread = spread,
		Speed = speed,
		Size = size,
		Count = count,
		Like = like,
	}
end

type TMoteMore = { Over: number?, Life: { number }?, Speed: { number }?, IsSpray: boolean? }
function giantSceneKit.Mote(
	at: number,
	place: Vector3,
	box: Vector3,
	hue: string,
	count: number,
	more: TMoteMore
): TMote
	local isSpray = more.IsSpray
	return {
		At = at,
		Place = place,
		Box = box,
		Hue = hue,
		Count = count,
		Over = more.Over,
		Life = more.Life or (if isSpray then { 2.6, 5 } else { 4.5, 7 }),
		Speed = more.Speed or (if isSpray then { 16, 62 } else { 4.2, 7.3 }),
		Size = if isSpray then { 0.2, 0.7 } else { 0.14, 0.36 },
		IsSpray = isSpray,
	}
end

return giantSceneKit
