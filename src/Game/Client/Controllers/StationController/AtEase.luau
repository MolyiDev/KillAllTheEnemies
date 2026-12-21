-- Squad Bravo's four in the quiet evening before the meteor hits (scene 1, PlanTutorial.md), each busy with a thing of
-- their own from the first frame and each on their own tell (Bravo.md is the rule: who does what is never changed here).
-- Reyes on the radio, an arm out to one after another as he counts them, turned round by their faces to what is behind
-- him; Kane swinging his machine gun up in one hand as if it weighed nothing, playing to Doc; Mira looking her rifle over
-- and never once looking up; Doc talking at Kane with his whole free arm, the first to see the sky and get down.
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
	-- Kane's gun swung up in his one hand until it stands (radians about his fist), and down into both once he sees the
	-- sky.
	UP = 1.4,
	SWING_UP = table.freeze({ 0.3, 0.85 }),
	SWING_DOWN = table.freeze({ 2.75, 3.15 }),
})

-- Where each stands off Bravo's middle (studs toward the pit, and to their right as they face it), what they face (the
-- pit, out from the middle, or one of the others by name) and the pose they start in; whether the gun is in their hand
-- (Reyes's is slung: the hand is on the radio), and held from it instead of its weld so it can be turned there; their
-- pose under the cut to the first hand. Spread over the first shot's frame, seen from behind: Kane and Doc together on
-- the left, face to face, Kane's gun arm and Doc's talking one both on the lens's side; Reyes beyond them with his back to
-- the pit, his face to his people and the lens; Mira by herself near it on the right, the nearest where the first hand
-- comes up (TutorialCore.DigHand).
export type TPost = {
	X: number,
	Z: number,
	Faces: string,
	Pose: string,
	HasGun: boolean,
	IsTurned: boolean,
	Guard: string,
}
AtEase.POSTS = table.freeze({
	{ X = 4.5, Z = 1, Faces = "Kane", Pose = "RadioCount", HasGun = false, IsTurned = false, Guard = "RadioHold" },
	{ X = -3, Z = -9.4, Faces = "Doc", Pose = "KaneLow", HasGun = true, IsTurned = true, Guard = "KaneWall" },
	{ X = -7.2, Z = 1.8, Faces = "Out", Pose = "Inspect", HasGun = true, IsTurned = true, Guard = "Ready" },
	{ X = -1.6, Z = -4.2, Faces = "Kane", Pose = "DocTalk", HasGun = true, IsTurned = false, Guard = "DocPeek" },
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
	-- Kane: the gun swung up in one hand and pumped there, the other arm up in a flex for Doc, his shoulders rolled, a
	-- laugh; the sky, and he plants himself at it with the gun in both hands.
	table.freeze({
		{ At = 0, Look = "Doc" },
		{ At = 0.15, Kick = "TORSO", KickAt = 1, KickBy = -1.4 },
		{ At = 0.3, Pose = "KaneUp", Rate = 8, Damp = 0.6 },
		{ At = 0.95, Pose = "KaneFlex", Rate = 9, Damp = 0.6, Kick = "TORSO", KickAt = 4, KickBy = 1.2 },
		{ At = 1.4, Kick = "ARM_R", KickBy = 5.5 },
		{ At = 1.75, Kick = "ARM_R", KickBy = 5.5 },
		{ At = 2.1, Pose = "KaneUp", Rate = 5, Damp = 0.6, Kick = "ARM_R", KickBy = 5 },
		{ At = 2.7, Pose = "KaneBig", Rate = 5, Damp = 0.7, Look = "Sky", IsTurning = true },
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
	-- Doc: a point to make, and another, his arm up, at Kane, up again, thrown out; then the sky over Kane's shoulder,
	-- his arm up at it, already going down.
	table.freeze({
		{ At = 0, Look = "Kane", Kick = "HEAD", KickBy = 1.6 },
		{ At = 0.1, Pose = "DocTalkUp", Rate = 12, Damp = 0.65 },
		{ At = 0.55, Pose = "DocTalkAt", Rate = 13, Damp = 0.6, Kick = "HEAD", KickBy = -2 },
		{ At = 1, Pose = "DocTalkUp", Rate = 11, Damp = 0.65, Kick = "HEAD", KickBy = 2 },
		{ At = 1.45, Pose = "DocTalkOut", Rate = 12, Damp = 0.6, Kick = "TORSO", KickAt = 5, KickBy = -1 },
		{ At = 1.95, Pose = "DocTalkAt", Rate = 13, Damp = 0.6, Kick = "HEAD", KickBy = -2 },
		{ At = 2.4, Pose = "DocSky", Rate = 11, Damp = 0.7, Look = "Sky" },
		{ At = 3.3, Pose = "DocPeek", Rate = 5, Damp = 0.85 },
	} :: { TBeat }),
})

-- One of the four until the hit: its body and who it is, its next beat, what it looks at, and how far its gun is turned
-- in its hand (Mira's about its length; Kane's up about his fist).
export type TAtEase = {
	Body: Commander.TBody,
	Index: number,
	Next: number,
	Look: string?,
	Roll: number,
	Tip: number,
}

-- Where what they look at is, each frame: the four's heads, Mira's rifle (its middle), the meteor (nil until it is seen)
-- and the pit.
export type TAround = { Heads: { Vector3 }, Rifle: Vector3?, Meteor: Vector3?, Pit: Vector3 }

local function span(t: number, window: { number }): number
	return Curve.Ease((t - window[1]) / (window[2] - window[1]))
end

function AtEase.New(body: Commander.TBody, index: number): TAtEase
	return { Body = body, Index = index, Next = 1, Look = nil, Roll = 0, Tip = 0 }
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
	body.LookPoint = lookAt(each.Look, around)
	if each.Index == NAMES.Mira then
		each.Roll = math.pi * (span(t, Tune.TURN_OVER) - span(t, Tune.TURN_BACK))
			+ Tune.RIFLE_WOBBLE * math.sin(t * 2.3)
	elseif each.Index == NAMES.Kane then
		each.Tip = Tune.UP * (span(t, Tune.SWING_UP) - span(t, Tune.SWING_DOWN))
	end
end

return AtEase
