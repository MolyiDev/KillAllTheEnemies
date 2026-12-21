-- Squad Bravo's four from the meteor's hit to the cut to the first hand (scene 1, PlanTutorial.md): each thrown by the
-- blast their own way, getting their feet back, ducking as the floor's wave passes under them and the crystals burst
-- up, looking round at them and at one another, and back at the crater; Mira, the blast at her back, thrown forward
-- with her rifle flung out of her hands, catching herself low, going for it on the sand and up with it. Every body on
-- its own beats, its parts on Commander's springs (no two on one clock, none held still).
-- A plain module: Dig steps it for each of the four, and so does the offline film (Assets/cinematics/bravo_life).
local Commander = require(script.Parent.Commander)

local Shaken = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
-- The order of the four (TutorialCore.BRAVO), as a beat names who it looks at.
local NAMES = table.freeze({ Reyes = 1, Kane = 2, Mira = 3, Doc = 4 })

local Tune = table.freeze({
	-- Mira goes for her rifle on her stride this fast, stopping this far short of it and this far to its left (so it lies
	-- under her right hand), and only when it lies further than GO_FROM; once down on a knee her hand reaches it over
	-- REACH_IN after REACH_AFTER, closes on it at GRAB, lets the reach go over REACH_OUT, and she is up at UP.
	GO_SPEED = 10,
	GO_SHORT = 1.3,
	GO_LEFT = 1,
	GO_FROM = 1.7,
	REACH_AFTER = 0.06,
	REACH_IN = 0.18,
	GRAB = 0.28,
	REACH_OUT = 0.22,
	UP = 0.4,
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
-- from then on (a name: see lookAt; "None" lets the head go), and Mira's "Go" for her rifle.
type TBeat = {
	At: number,
	Pose: string?,
	Rate: number,
	Damp: number,
	Kicks: { TKick }?,
	Look: string?,
	Act: string?,
}
local function beat(at: number, pose: string?, rate: number, damp: number, kicks: { TKick }?, look: string?): TBeat
	return table.freeze({ At = at, Pose = pose, Rate = rate, Damp = damp, Kicks = kicks, Look = look, Act = nil })
end

local BEATS: { { TBeat } } = table.freeze({
	-- Reyes, nearest the crater: blown back on his heels, bent over dazed with a hand to his helmet, shaking his head,
	-- back on the radio staring at the crater, a look to Kane, back at it.
	table.freeze({
		beat(0, "ReyesThrown", 9, 0.55, { kick("TORSO", 3, 2.6), kick("HEAD", 0, -2.2) }, "None"),
		beat(0.34, "ReyesDazed", 4.5, 0.75, { kick("HEAD", 1, 2.6) }, nil),
		beat(0.6, nil, 0, 0, { kick("HEAD", 1, -3.4), kick("HEAD", 2, 1.5) }, nil),
		beat(0.95, "Radio", 4, 0.85, nil, "Crater"),
		beat(1.4, nil, 0, 0, { kick("TORSO", 4, 0.8) }, "Kane"),
		beat(1.75, nil, 0, 0, nil, "Crater"),
		beat(2.6, nil, 0, 0, nil, "Skull"),
	}),
	-- Kane: turned away hunched over his machine gun, then hunkered under it looking out left as the crystals burst up,
	-- then right, a look to Doc, up on guard at the crater.
	table.freeze({
		beat(0, "KaneThrown", 8, 0.6, { kick("TORSO", 4, -2.2), kick("TORSO", 1, -1.5) }, "None"),
		beat(0.42, "KaneHunker", 4.2, 0.8, nil, "Left"),
		beat(1, "KaneHunkerRight", 3.6, 0.85, nil, "Right"),
		beat(1.42, nil, 0, 0, nil, "Doc"),
		beat(1.72, "Ready", 3.5, 0.9, { kick("TORSO", 5, 0.6) }, "Crater"),
		beat(2.6, nil, 0, 0, nil, "Skull"),
	}),
	-- Mira, the blast at her back: thrown forward, her arms flung out (the rifle out of them: Dig), catching herself
	-- low with a hand toward the sand, eyes on the rifle as it falls, then after it (Go, and the rest in stepMira).
	table.freeze({
		beat(0, "MiraThrown", 10, 0.55, { kick("TORSO", 3, -2.8), kick("HEAD", 0, 1.5) }, "Rifle"),
		beat(0.3, "MiraCatch", 6, 0.7, { kick("ARM_L", 0, -2) }, nil),
		table.freeze({ At = 0.45, Pose = nil, Rate = 0, Damp = 0, Kicks = nil, Look = nil, Act = "Go" }),
	}),
	-- Doc: dropped low with an arm over his head, his head up at the sky as it rains, halfway up with his shotgun and a
	-- look to Kane, at the crater, low on guard.
	table.freeze({
		beat(0, "DocThrown", 9, 0.55, { kick("TORSO", 1, -2) }, "None"),
		beat(0.48, nil, 0, 0, { kick("HEAD", 0, 1.8) }, "Sky"),
		beat(0.98, "DocRise", 3.8, 0.8, { kick("TORSO", 5, -0.7) }, "Kane"),
		beat(1.5, nil, 0, 0, nil, "Crater"),
		beat(1.8, "GuardLow", 3, 0.9, nil, nil),
		beat(2.4, nil, 0, 0, nil, "Skull"),
	}),
})

-- Where everything they react to is, each frame: the crater, the skull in the pit, each of the four's heads (by
-- trooper), and Mira's rifle while it is out of her hands (its handle's middle).
export type TAround = {
	Crater: Vector3,
	Skull: Vector3,
	Heads: { Vector3 },
	Rifle: Vector3?,
}

-- One of the four: its body and who it is, its next beat, what it looks at, when the floor's wave reaches it (seconds
-- after the hit) and whether it has; Mira's way to her rifle (walking to it, the moment she knelt by it, the reach's
-- weight, and whether her hand has closed on it).
export type TShaken = {
	Body: Commander.TBody,
	Index: number,
	Next: number,
	Look: string?,
	WaveAt: number,
	HasFlinched: boolean,
	IsGoing: boolean,
	KneltAt: number?,
	Reach: number,
	HasGrabbed: boolean,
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
		Reach = 0,
		HasGrabbed = false,
		IsUp = false,
	}
end

local function ease(share: number): number
	share = math.clamp(share, 0, 1)
	return share * share * (3 - 2 * share)
end

-- The point named `look` for `shaken`: the crater, the skull, high over the crater (what rains out of the sky), the
-- rifle, out to their left or right over the crystals, one of the others' heads; nil for none.
local function lookAt(shaken: TShaken, look: string?, around: TAround): Vector3?
	if not look or look == "None" then return nil end
	local frame = shaken.Body.Frame
	local head = frame.Position + UP * 1.5
	if look == "Crater" then return around.Crater + UP * 4 end
	if look == "Skull" then return around.Skull + UP * 6 end
	if look == "Sky" then return around.Crater + UP * 50 end
	if look == "Rifle" then return around.Rifle end
	if look == "Left" then return head + frame.LookVector * 12 - frame.RightVector * 18 + UP * 2 end
	if look == "Right" then return head + frame.LookVector * 12 + frame.RightVector * 18 + UP * 2 end
	local other = NAMES[look]
	return if other then around.Heads[other] else nil
end

-- Mira after her rifle: on her stride to beside it (or down where she is when it is near), down on a knee by it, her
-- right hand reaching it and closing on it, the reach let go and up with it. Gives back true the frame her hand closes.
local function stepMira(shaken: TShaken, h: number, around: TAround): boolean
	local body = shaken.Body
	local poses = Commander.POSES :: any
	local rifle = around.Rifle
	if shaken.IsGoing then
		if body.Path then return false end
		shaken.IsGoing = false
		shaken.KneltAt = h
		Commander.Pose(body, poses.MiraGrab, 7, 0.8)
		if rifle then Commander.Face(body, (rifle - body.Frame.Position) * FLAT) end
	end
	local knelt = shaken.KneltAt
	if not knelt then return false end
	local since = h - knelt
	local isGrab = not shaken.HasGrabbed and since >= Tune.GRAB
	if isGrab then shaken.HasGrabbed = true end
	shaken.Reach = if shaken.HasGrabbed
		then 1 - ease((since - Tune.GRAB) / Tune.REACH_OUT)
		else ease((since - Tune.REACH_AFTER) / Tune.REACH_IN)
	if rifle and not shaken.HasGrabbed then
		Commander.Reach(body, function()
			return rifle
		end, shaken.Reach)
	elseif shaken.Reach > 0 then
		local reach = body.Reach
		if reach then reach.Weight = shaken.Reach end
	else
		Commander.Reach(body, nil)
	end
	if not shaken.IsUp and since >= Tune.UP then
		shaken.IsUp = true
		Commander.Pose(body, poses.Ready, 4.5, 0.8)
		Commander.Kick(body, Commander.CHANNELS.TORSO + 3, 1.2)
		shaken.Look = "Crater"
	end
	return isGrab
end

-- Mira's Go: after her rifle where it lies (stopping beside it), or down by it at once when it is near.
local function goForRifle(shaken: TShaken, h: number, around: TAround)
	local body = shaken.Body
	local rifle = around.Rifle
	if not rifle then
		-- No rifle to go for: up on guard.
		shaken.IsUp, shaken.HasGrabbed = true, true
		Commander.Pose(body, (Commander.POSES :: any).Ready, 4.5, 0.8)
		return
	end
	local from = body.Frame.Position
	local toward = (rifle - from) * FLAT
	local distance = toward.Magnitude
	if distance < Tune.GO_FROM then
		shaken.KneltAt = h
		Commander.Pose(body, (Commander.POSES :: any).MiraGrab, 7, 0.8)
		return
	end
	local way = toward.Unit
	local stop = rifle - way * Tune.GO_SHORT - way:Cross(UP) * Tune.GO_LEFT
	Commander.Go(body, { Vector3.new(stop.X, from.Y, stop.Z) }, Tune.GO_SPEED, way)
	Commander.Pose(body, (Commander.POSES :: any).MiraThrown, 5, 0.85)
	shaken.IsGoing = true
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
	body.LookPoint = lookAt(shaken, shaken.Look, around)
	return isGrab
end

return Shaken
