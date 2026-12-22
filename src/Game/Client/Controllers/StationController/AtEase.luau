-- Squad Bravo's four in the quiet evening before the meteor hits (scene 1, PlanTutorial.md), each busy with a thing of
-- their own from the first frame and each on their own tell (Bravo.md is the rule: who does what is never changed here).
-- Reyes on the radio, an arm out to one after another as he counts them, turned round by their faces to what is behind
-- him; Kane, his machine gun hung from his other hand, and Doc at rock, paper, scissors (PLAY), Kane big and loud over it and
-- Doc a beat behind; Mira looking her rifle over and never once looking up; Doc the first to see the sky and get down.
-- A plain module: Dig places the four and steps this for each until the hit (Shaken has them after).
local Commander = require(script.Parent.Commander)
local Curve = require(script.Parent.Curve)

local AtEase = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
-- The order of the four (TutorialCore.BRAVO), as a beat names who it looks at.
local NAMES = table.freeze({ Reyes = 1, Kane = 2, Mira = 3, Doc = 4 })

local Tune = table.freeze({
	-- Mira turns her rifle over in her hand and back (seconds from the start), a slow wobble of this much on it.
	TURN_OVER = table.freeze({ 0.45, 1.05 }),
	TURN_BACK = table.freeze({ 1.55, 2.15 }),
	RIFLE_WOBBLE = 0.1,
	-- How stiffly the two at their game follow their keys, and how much later than them each part comes: the torso, the
	-- head, the right arm, the left (the playing hand leads, the shoulders and the rest go with it).
	PLAY_RATE = 24,
	PLAY_LAGS = table.freeze({ 0.035, 0.08, 0.06, 0 }),
})

-- Where each stands off Bravo's middle (studs toward the pit, and to their right as they face it), what they face (the
-- pit, out from the middle, or one of the others by name) and the pose they start in; whether the gun is in their hand
-- (Reyes's is slung: the hand is on the radio), and held from it instead of its weld so it can be turned there; their
-- pose under the cut to the first hand. Spread over the first shot's frame, seen from behind: Kane and Doc near the lens
-- on the left, side on to it and close, their game between them in the open; Reyes beyond them with his back to the pit,
-- his face to his people and the lens; Mira by herself near it on the right, the nearest where the first hand comes up
-- (TutorialCore.DigHand).
export type TPost = {
	X: number,
	Z: number,
	Faces: string,
	Pose: string,
	-- Where they are under the cut to the first hand, out of its lens (nil: where they are left).
	Aside: Vector3?,
	HasGun: boolean,
	IsTurned: boolean,
	Guard: string,
}
AtEase.POSTS = table.freeze({
	{ X = 4.5, Z = 1, Faces = "Kane", Pose = "RadioCount", HasGun = false, IsTurned = false, Guard = "RadioHold" },
	{
		X = -9,
		Z = -11.9,
		Faces = "Doc",
		Pose = "KaneFistDown",
		Aside = Vector3.new(-1, 0, -10),
		HasGun = true,
		IsTurned = true,
		Guard = "KaneWall",
	},
	{ X = -7.2, Z = 1.8, Faces = "Out", Pose = "Inspect", HasGun = true, IsTurned = true, Guard = "Ready" },
	{
		X = -9,
		Z = -5,
		Faces = "Kane",
		Pose = "DocFistDown",
		Aside = Vector3.new(-1.6, 0, -5),
		HasGun = true,
		IsTurned = false,
		Guard = "DocPeek",
	},
} :: { TPost })

-- A beat (seconds from the start): a pose sprung to (its pace and damping), a push on a channel, what they look at from
-- then on ("Rifle", "Sky" the meteor, or one of the four), and whether they turn round to the pit.
type TBeat = {
	At: number,
	Pose: string?,
	Rate: number?,
	Damp: number?,
	Kick: string?,
	KickAt: number?,
	KickBy: number?,
	Look: string?,
	IsTurning: boolean?,
}
local BEATS: { { TBeat } } = table.freeze({
	-- Reyes: his report, an arm out to Kane and Doc, to Mira, to Doc again; they all stare past him and he turns round to
	-- it, that arm thrown back to keep them behind him.
	table.freeze({
		{ At = 0, Look = "Kane" },
		{ At = 0.5, Pose = "RadioOut", Rate = 8, Damp = 0.75, Look = "Mira" },
		{ At = 1.15, Pose = "RadioCount", Rate = 7, Damp = 0.85, Look = "Doc" },
		{ At = 1.7, Pose = "RadioOut", Rate = 9, Damp = 0.7, Kick = "HEAD", KickBy = -1.2, Look = "Doc" },
		{ At = 2.25, Pose = "RadioCount", Rate = 4, Damp = 0.9, Look = "Kane" },
		{ At = 2.85, Pose = "RadioHold", Rate = 7, Damp = 0.75, Look = "Sky", IsTurning = true },
	} :: { TBeat }),
	-- Kane: his game (PLAY), then the sky over Doc's shoulder, and he plants himself at it with the gun in both hands.
	table.freeze({
		{ At = 0, Look = "Doc" },
		{ At = 2.62, Pose = "KaneBig", Rate = 7, Damp = 0.8, Look = "Sky", IsTurning = true },
	} :: { TBeat }),
	-- Mira: the rifle up close to her eyes as she turns it over, down, turned the other way over it as she turns it back,
	-- a pat on its side, up again to its sight. The sky roars and lights her back; she never looks round.
	table.freeze({
		{ At = 0, Look = "Rifle" },
		{ At = 0.4, Pose = "InspectHigh", Rate = 4, Kick = "ARM_R", KickBy = 0.9 },
		{ At = 1.2, Pose = "Inspect", Rate = 3.5 },
		{ At = 1.5, Pose = "InspectTilt", Rate = 3.5, Kick = "TORSO", KickAt = 3, KickBy = 0.4 },
		{ At = 2.3, Pose = "Inspect", Rate = 3, Kick = "ARM_L", KickBy = 1.6 },
		{ At = 2.8, Pose = "InspectHigh", Rate = 5 },
		{ At = 3.45, Pose = "InspectTilt", Rate = 4, Kick = "ARM_L", KickBy = 1.8 },
	} :: { TBeat }),
	-- Doc: his game (PLAY), at Kane for one more; the sky, his arm up at it, already going down.
	table.freeze({
		{ At = 0, Look = "Kane" },
		{ At = 2.42, Pose = "DocSky", Rate = 10, Damp = 0.75, Look = "Sky" },
		{ At = 3.25, Pose = "DocPeek", Rate = 6, Damp = 0.85 },
	} :: { TBeat }),
})

-- Kane's and Doc's game, as keys (seconds, pose, and how far Kane's gun is turned up about his fist) their bodies are led
-- through until UNTIL: two fists already going on the first frame, one, two, three together, and out: Kane's rock and
-- Doc's scissors a beat behind it, held there until both have read them; Kane's gun and fist up to the sky and the laugh,
-- Doc's hand to his helmet and straight back at him. SHAPES: what the playing hand is from when
-- (fingerHands: the one thing here no plain arm can say, so only these two hands have fingers, and only for the game; Dig
-- takes them off while the lens is up on the meteor).
type TPlay = {
	Until: number,
	Keys: Curve.TKeys,
	Shapes: { { At: number, Shape: string, Rate: number } },
}
local PLAY: { [number]: TPlay } = table.freeze({
	[2] = {
		Until = 2.62,
		Keys = {
			{ 0, "KaneFistDown", -0.1 },
			{ 0.17, "KaneFistUp", -0.25 },
			{ 0.36, "KaneFistDown", -0.1 },
			{ 0.54, "KaneFistUp", -0.25 },
			{ 0.73, "KaneFistDown", -0.1 },
			{ 0.92, "KaneFistUp", -0.3 },
			{ 1.12, "KaneThrow", 0.05 },
			{ 1.62, "KaneThrow", -0.1 },
			{ 1.92, "KaneWon", 0.4 },
			{ 2.12, "KaneLaugh", 0.7 },
			{ 2.32, "KaneWon", 0.42 },
			{ 2.52, "KaneLaugh", 0.65 },
			{ 3, "KaneLaugh", 0 },
		},
		Shapes = { { At = 0, Shape = "Fist", Rate = 20 } },
	},
	[4] = {
		Until = 2.42,
		Keys = {
			{ 0, "DocFistDown", 0 },
			{ 0.2, "DocFistUp", 0 },
			{ 0.39, "DocFistDown", 0 },
			{ 0.57, "DocFistUp", 0 },
			{ 0.76, "DocFistDown", 0 },
			{ 0.96, "DocFistUp", 0 },
			{ 1.2, "DocThrow", 0 },
			{ 1.66, "DocThrow", 0 },
			{ 1.9, "DocLost", 0 },
			{ 2.1, "DocLost", 0 },
			{ 2.36, "DocTalkAt", 0 },
			{ 2.6, "DocTalkAt", 0 },
		},
		Shapes = {
			{ At = 0, Shape = "Fist", Rate = 20 },
			{ At = 1.06, Shape = "Scissors", Rate = 26 },
			{ At = 1.78, Shape = "Open", Rate = 14 },
			{ At = 2.2, Shape = "Point", Rate = 18 },
		},
	},
} :: { [number]: TPlay })
-- Commander's channels by part, as PLAY_LAGS has them (the legs stand by themselves).
local PLAYED = table.freeze({ { 1, 6 }, { 7, 9 }, { 10, 12 }, { 13, 15 } })

-- One of the four until the hit: its body and who it is, its next beat, what it looks at, and how far its gun is turned
-- in its hand (Mira's about its length; Kane's up about his fist); the game's pose it is led to, and the shape its left
-- hand is to take (nil: none asked) at that pace.
export type TAtEase = {
	Body: Commander.TBody,
	Index: number,
	Next: number,
	Look: string?,
	Roll: number,
	Tip: number,
	Led: { number },
	Shape: string?,
	ShapeRate: number,
}

-- Where what they look at is, each frame: the four's heads, Mira's rifle (its middle), the meteor (nil until it is seen)
-- and the pit.
export type TAround = { Heads: { Vector3 }, Rifle: Vector3?, Meteor: Vector3?, Pit: Vector3 }

local function span(t: number, window: { number }): number
	return Curve.Ease((t - window[1]) / (window[2] - window[1]))
end

-- Whether trooper `index` is one of the two at the game.
function AtEase.IsPlaying(index: number): boolean
	return PLAY[index] ~= nil
end

function AtEase.New(body: Commander.TBody, index: number): TAtEase
	return {
		Body = body,
		Index = index,
		Next = 1,
		Look = nil,
		Roll = 0,
		Tip = 0,
		Led = table.clone(body.Value),
		Shape = nil,
		ShapeRate = 12,
	}
end

-- The way `post` faces at `at`, with the others at `posts` and the pit along `ahead` from Bravo's middle at `bravo`.
function AtEase.Facing(post: TPost, at: Vector3, posts: { Vector3 }, bravo: Vector3, ahead: Vector3): Vector3
	local other = NAMES[post.Faces]
	local way = if other then (posts[other] - at) * FLAT elseif post.Faces == "Out" then (at - bravo) * FLAT else ahead
	return if way.Magnitude > 1e-3 then way.Unit else ahead
end

local function lookAt(look: string?, around: TAround): Vector3?
	if look == "Rifle" then return around.Rifle end
	if look == "Sky" then return around.Meteor or around.Pit + UP * 60 end
	local other = if look then NAMES[look] else nil
	return if other then around.Heads[other] else nil
end

-- `each` led through its game at `t`: its gun's turn to the last key, its body until the game is over, its hand's shape.
local function play(each: TAtEase, game: TPlay, t: number)
	local body, led = each.Body, each.Led
	local poses = Commander.POSES :: any
	local keys = game.Keys
	for group, range in PLAYED do
		local a, b, c, d, wa, wb, wc, wd = Curve.Shares(keys, t - Tune.PLAY_LAGS[group])
		local pa, pb, pc, pd = poses[keys[a][2]], poses[keys[b][2]], poses[keys[c][2]], poses[keys[d][2]]
		for i = range[1], range[2] do
			led[i] = pa[i] * wa + pb[i] * wb + pc[i] * wc + pd[i] * wd
		end
		-- The gun turns with the arm that holds it.
		if group == 3 then each.Tip = keys[a][3] * wa + keys[b][3] * wb + keys[c][3] * wc + keys[d][3] * wd end
		if group == 1 and t < game.Until then Commander.Footing(body, pb) end
	end
	if t < game.Until then
		body.Target, body.Frequency, body.Damping = led, Tune.PLAY_RATE, 1
	end
	for _, shape in game.Shapes do
		if t >= shape.At then
			each.Shape, each.ShapeRate = shape.Shape, shape.Rate
		end
	end
end

-- A frame of `each`, `t` seconds in. Its gun's Roll and Tip are the holder's to draw (Dig's placeRifle).
function AtEase.Step(each: TAtEase, t: number, around: TAround)
	local body = each.Body
	local beats = BEATS[each.Index]
	while beats[each.Next] and t >= beats[each.Next].At do
		local due = beats[each.Next]
		each.Next += 1
		if due.Pose then Commander.Pose(body, (Commander.POSES :: any)[due.Pose], due.Rate, due.Damp or 0.9) end
		if due.Kick then
			Commander.Kick(body, (Commander.CHANNELS :: any)[due.Kick] + (due.KickAt or 0), due.KickBy or 0)
		end
		if due.Look then each.Look = due.Look end
		if due.IsTurning then Commander.Face(body, (around.Pit - body.Frame.Position) * FLAT) end
	end
	local game = PLAY[each.Index]
	if game then play(each, game, t) end
	body.LookPoint = lookAt(each.Look, around)
	if each.Index == NAMES.Mira then
		each.Roll = math.pi * (span(t, Tune.TURN_OVER) - span(t, Tune.TURN_BACK))
			+ Tune.RIFLE_WOBBLE * math.sin(t * 2.3)
	end
end

return AtEase
