-- Squad Bravo's four from the meteor's hit to the cut to the first hand (scene 1, PlanTutorial.md), each on their own
-- tell (Bravo.md is the rule: who does what is never changed here): Reyes back on the radio before he is upright, an arm
-- out to his people as he counts them; Kane putting himself between Doc and the crater; Mira's rifle flung out of her
-- hands and her after it, down for it on the sand and up with it; Doc down under his own arm, then up beside Kane. Each
-- ducks as the floor's wave passes under them and the crystals burst up. Every body on its own beats, its parts on
-- Commander's springs (no two on one clock, none held still).
-- A plain module: Dig steps it for each of the four, and so does the offline film (Assets/cinematics/bravo_life).
local Commander = require(script.Parent.Commander)
local Curve = require(script.Parent.Curve)

local Shaken = {}

local ease = Curve.Ease

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
-- The order of the four (TutorialCore.BRAVO), as a beat names who it looks at.
local NAMES = table.freeze({ Reyes = 1, Kane = 2, Mira = 3, Doc = 4 })

local Tune = table.freeze({
	-- Mira goes for her rifle this fast, stopping this far short of it and this far to its left (so it lies under her
	-- right hand), and only when it lies further than GO_FROM. Going down on a knee by it her hand goes to it over
	-- REACH_IN after REACH_AFTER, and closes on it once it is within CLOSE of the grip (GRAB_LATEST at the latest). It
	-- comes up with the hand: she is off the knee LIFT after that, the other hand to it at UP, and the point it was
	-- taken from lets her arm go over REACH_OUT.
	GO_SPEED = 9,
	GO_SHORT = 1,
	GO_LEFT = 0.95,
	GO_FROM = 1.7,
	REACH_AFTER = 0.02,
	REACH_IN = 0.26,
	CLOSE = 0.1,
	GRAB_LATEST = 0.5,
	LIFT = 0.06,
	UP = 0.36,
	REACH_OUT = 0.38,
	-- Kane to where he covers Doc: this far from Doc toward the crater, and this far to the left of him, so the arm he
	-- throws out with the gun in it (his right) is across Doc; at this pace.
	SHIELD_OUT = 3.2,
	SHIELD_SIDE = 3,
	SHIELD_SPEED = 9,
	-- The floor's wave passing under each of them: thrown away from the crater (radians a second of lean), dipped (studs
	-- a second down) and the head ducked.
	WAVE_LEAN = 1.8,
	WAVE_DIP = 1.2,
	WAVE_HEAD = 1.5,
})

-- A push on one of Commander's channels (its part's first channel and how far on, radians or studs a second).
type TKick = { Channel: number, Speed: number }
local function kick(part: string, offset: number, speed: number): TKick
	return table.freeze({ Channel = (Commander.CHANNELS :: any)[part] + offset, Speed = speed })
end

-- A beat of one of the four (seconds after the hit): a pose sprung to (its pace and damping), pushes, what they look at
-- from then on (a name: see lookAt; "None" lets the head go), and what they go for: Mira's "Go" for her rifle, Kane's
-- "Shield" to before Doc.
type TBeat = {
	At: number,
	Pose: string?,
	Rate: number,
	Damp: number,
	Kicks: { TKick }?,
	Look: string?,
	Act: string?,
}
local function beat(
	at: number,
	pose: string?,
	rate: number,
	damp: number,
	kicks: { TKick }?,
	look: string?,
	act: string?
): TBeat
	return table.freeze({ At = at, Pose = pose, Rate = rate, Damp = damp, Kicks = kicks, Look = look, Act = act })
end

local BEATS: { { TBeat } } = table.freeze({
	-- Reyes: blown back on his heels, a hand to the radio before he is upright, the other arm out behind him, and he
	-- counts them: Kane, Doc, Mira; then at the crater, that arm still keeping them back.
	table.freeze({
		beat(0, "ReyesThrown", 9, 0.55, { kick("TORSO", 3, 2.6), kick("HEAD", 0, -2.2) }, "None"),
		beat(0.32, "ReyesLow", 9, 0.75, { kick("HEAD", 1, 2) }, "Doc"),
		beat(0.8, "RadioOut", 8, 0.8, { kick("TORSO", 4, 0.8) }, "Kane"),
		beat(1.2, nil, 0, 0, nil, "Mira"),
		beat(1.55, "RadioHold", 8, 0.8, nil, "Crater"),
		beat(2.6, nil, 0, 0, nil, "Skull"),
	}),
	-- Kane: hunched over his machine gun, his first look for Doc, and he goes and puts himself between Doc and it, wide,
	-- an arm across him.
	table.freeze({
		beat(0, "KaneThrown", 8, 0.6, { kick("TORSO", 4, -2.2), kick("TORSO", 1, -1.5) }, "None"),
		beat(0.3, "KaneHunker", 6, 0.75, nil, "Doc"),
		beat(0.4, "KaneWall", 9, 0.8, nil, nil, "Shield"),
		beat(1.3, nil, 0, 0, { kick("TORSO", 1, -1.2) }, "Crater"),
		beat(2.6, nil, 0, 0, nil, "Skull"),
	}),
	-- Mira, the blast at her back: her rifle out of her hands (Dig) and her after it, her right arm out for it; catching
	-- herself low, eyes on it as it falls, then to it (Go, and the rest in stepMira).
	table.freeze({
		beat(0, "MiraChase", 15, 0.55, { kick("TORSO", 3, -2.8), kick("HEAD", 0, 1.5) }, "Rifle"),
		beat(0.34, "MiraCatch", 6, 0.7, { kick("ARM_L", 0, -2) }, nil),
		beat(0.36, nil, 0, 0, nil, nil, "Go"),
	}),
	-- Doc: down small, an arm over his helmet, his gun hugged; from under it he looks for Kane, up at what is still
	-- falling (down again), and up with a hand out to Kane.
	table.freeze({
		beat(0, "DocCover", 13, 0.6, { kick("TORSO", 1, -2.4) }, "None"),
		beat(0.45, nil, 0, 0, { kick("HEAD", 0, 1.4) }, "Kane"),
		beat(0.8, "DocPeek", 9, 0.8, nil, "Sky"),
		beat(1.25, "DocCover", 12, 0.7, { kick("TORSO", 1, -1) }, "Kane"),
		beat(1.65, "DocReach", 8, 0.75, nil, "Kane"),
		beat(2.6, nil, 0, 0, nil, "Skull"),
	}),
})

-- Where everything they react to is, each frame: the crater, the skull in the pit, each of the four's heads (by
-- trooper), Mira's rifle while it is out of her hands (where her hand closes on it) and that hand.
export type TAround = {
	Crater: Vector3,
	Skull: Vector3,
	Heads: { Vector3 },
	Rifle: Vector3?,
	Hand: Vector3?,
}

-- One of the four: its body and who it is, its next beat, what it looks at, when the floor's wave reaches it (seconds
-- after the hit) and whether it has; Mira's way to her rifle (walking to it, the moment she knelt by it, whether her hand
-- has closed on it and when, and how far up with it she is).
export type TShaken = {
	Body: Commander.TBody,
	Index: number,
	Next: number,
	Look: string?,
	WaveAt: number,
	HasFlinched: boolean,
	IsGoing: boolean,
	KneltAt: number?,
	HasGrabbed: boolean,
	GrabbedAt: number,
	IsLifting: boolean,
	IsUp: boolean,
}

function Shaken.New(body: Commander.TBody, index: number, waveAt: number): TShaken
	return {
		Body = body,
		Index = index,
		Next = 1,
		Look = nil,
		WaveAt = waveAt,
		HasFlinched = false,
		IsGoing = false,
		KneltAt = nil,
		HasGrabbed = false,
		GrabbedAt = 0,
		IsLifting = false,
		IsUp = false,
	}
end

-- The point named `look`: the crater, the skull, high over the crater (what rains out of the sky), the
-- rifle, one of the others' heads; nil for none.
local function lookAt(look: string?, around: TAround): Vector3?
	if not look or look == "None" then return nil end
	if look == "Crater" then return around.Crater + UP * 4 end
	if look == "Skull" then return around.Skull + UP * 6 end
	if look == "Sky" then return around.Crater + UP * 50 end
	if look == "Rifle" then return around.Rifle end
	local other = NAMES[look]
	return if other then around.Heads[other] else nil
end

-- Beside the rifle at `rifle` as Mira comes to it along `way`, on her feet's own height `y`: it under her right hand.
local function besideRifle(rifle: Vector3, way: Vector3, y: number): Vector3
	local stop = rifle - way * Tune.GO_SHORT - way:Cross(UP) * Tune.GO_LEFT
	return Vector3.new(stop.X, y, stop.Z)
end

-- Mira after her rifle: to beside it (or down where she is when it is near), down on a knee by it, her right hand going
-- to it and closing on it, then up with it in the hand, its weight first and the other hand after. Gives back true the
-- frame her hand closes.
local function stepMira(shaken: TShaken, h: number, around: TAround): boolean
	local body = shaken.Body
	local poses = Commander.POSES :: any
	local rifle = around.Rifle
	if shaken.IsGoing then
		-- It is still falling and sliding as she sets off: to where it is now.
		local path = body.Path
		if path and rifle then path.Points[1] = besideRifle(rifle, path.Facing, body.Frame.Position.Y) end
		-- Down as she comes to it, not once she has stopped.
		if body.Path and rifle and ((rifle - body.Frame.Position) * FLAT).Magnitude > Tune.GO_SHORT + 0.9 then
			return false
		end
		shaken.IsGoing = false
		shaken.KneltAt = h
		Commander.Pose(body, poses.MiraGrab, 10, 0.9)
	end
	local knelt = shaken.KneltAt
	if not knelt then return false end
	if not shaken.HasGrabbed then
		local since = h - knelt
		if not rifle then return false end
		Commander.Reach(body, function()
			return rifle
		end, ease((since - Tune.REACH_AFTER) / Tune.REACH_IN))
		local hand = around.Hand
		local isOnIt = hand ~= nil and (hand - rifle).Magnitude < Tune.CLOSE
		if not isOnIt and since < Tune.GRAB_LATEST then return false end
		shaken.HasGrabbed, shaken.GrabbedAt = true, h
		return true
	end

	local held = h - shaken.GrabbedAt
	local reach = body.Reach
	if reach then
		reach.Weight = 1 - ease(held / Tune.REACH_OUT)
		if reach.Weight <= 0 then Commander.Reach(body, nil) end
	end
	if not shaken.IsLifting and held >= Tune.LIFT then
		shaken.IsLifting = true
		Commander.Pose(body, poses.MiraLift, 7, 0.85)
	end
	if not shaken.IsUp and held >= Tune.UP then
		shaken.IsUp = true
		Commander.Pose(body, poses.Ready, 6, 0.8)
		shaken.Look = "Crater"
	end
	return false
end

-- Mira's Go: after her rifle where it lies (stopping beside it), or down by it at once when it is near.
local function goForRifle(shaken: TShaken, h: number, around: TAround)
	local body = shaken.Body
	local rifle = around.Rifle
	if not rifle then
		-- No rifle to go for: up on guard.
		shaken.IsUp, shaken.HasGrabbed = true, true
		shaken.IsLifting = true
		Commander.Pose(body, (Commander.POSES :: any).Ready, 4.5, 0.8)
		return
	end
	local from = body.Frame.Position
	local toward = (rifle - from) * FLAT
	local distance = toward.Magnitude
	if distance < Tune.GO_FROM then
		shaken.KneltAt = h
		Commander.Pose(body, (Commander.POSES :: any).MiraGrab, 10, 0.9)
		return
	end
	local way = toward.Unit
	Commander.Go(body, { besideRifle(rifle, way, from.Y) }, Tune.GO_SPEED, way)
	shaken.IsGoing = true
end

-- Kane's Shield: to between Doc and the crater, facing it.
local function goBeforeDoc(shaken: TShaken, around: TAround)
	local body = shaken.Body
	local from, doc = body.Frame.Position, around.Heads[NAMES.Doc]
	if not doc then return end
	local toward = (around.Crater - doc) * FLAT
	toward = if toward.Magnitude > 1e-3 then toward.Unit else body.Frame.LookVector * FLAT
	local to = doc + toward * Tune.SHIELD_OUT - toward:Cross(UP) * Tune.SHIELD_SIDE
	Commander.Go(body, { Vector3.new(to.X, from.Y, to.Z) }, Tune.SHIELD_SPEED, toward)
end

-- A frame of `shaken`, `h` seconds after the hit, with the crater, the skull, the others and the rifle where `around`
-- has them. Gives back true the frame Mira's hand closes on her rifle (Dig puts it back in her hand from there).
function Shaken.Step(shaken: TShaken, h: number, around: TAround): boolean
	local body = shaken.Body
	local beats = BEATS[shaken.Index]
	while beats and beats[shaken.Next] and h >= beats[shaken.Next].At do
		local due = beats[shaken.Next]
		shaken.Next += 1
		if due.Pose then Commander.Pose(body, (Commander.POSES :: any)[due.Pose], due.Rate, due.Damp) end
		local kicks = due.Kicks
		if kicks then
			for _, push in kicks do
				Commander.Kick(body, push.Channel, push.Speed)
			end
		end
		if due.Look then shaken.Look = due.Look end
		if due.Act == "Go" then goForRifle(shaken, h, around) end
		if due.Act == "Shield" then goBeforeDoc(shaken, around) end
	end
	if not shaken.HasFlinched and h >= shaken.WaveAt then
		shaken.HasFlinched = true
		-- Away from the crater: back for those facing it, forward for one with it behind them.
		local toCrater = (around.Crater - body.Frame.Position) * FLAT
		local facing = if toCrater.Magnitude > 1e-3 and body.Frame.LookVector:Dot(toCrater.Unit) >= 0 then 1 else -1
		Commander.Kick(body, Commander.CHANNELS.TORSO + 3, Tune.WAVE_LEAN * facing)
		Commander.Kick(body, Commander.CHANNELS.TORSO + 1, -Tune.WAVE_DIP)
		Commander.Kick(body, Commander.CHANNELS.HEAD, -Tune.WAVE_HEAD)
	end
	local isGrab = if shaken.Index == NAMES.Mira then stepMira(shaken, h, around) else false
	body.LookPoint = lookAt(shaken.Look, around)
	return isGrab
end

return Shaken
