-- A story scene's lens: the film's own path, then the hand that holds it and the jolt of each blow, as its kit adds them
-- (Assets/cinematics/trex_story/kit.py, `camera`: change both).
local Track = require(script.Parent.Track)
local Types = require(script.Parent.Types)

local Lens = {}

local Tune = table.freeze({
	-- A jolt is there at once and gone over about this long; at 1 it moves the eye this many studs, rolls the picture
	-- this many degrees and opens it by this many.
	JOLT_SECONDS = 0.16,
	JOLT_STUDS = 0.35,
	JOLT_ROLL = 1.2,
	JOLT_FOV = 5,
	-- Past this many of its seconds nothing is left of one.
	JOLT_GONE = 8,
	-- A jolt this near a landing is its own.
	SAME_SECONDS = 0.04,
	-- The hand's wander is written for something this many studs off.
	HAND_STUDS = 30,
})

-- Still: the seconds of the jolts left out.
export type TLens = { Shots: { Track.TTrack }, Data: Types.TScene, Shot: number, Still: { [number]: true } }

function Lens.New(data: Types.TScene): TLens
	local shots = table.create(#data.Lens)
	for i, raw in data.Lens do
		shots[i] = Track.Read(raw)
	end
	return { Shots = shots, Data = data, Shot = 0, Still = {} }
end

-- What lands at second `at` does not come this time: nor does its jolt. `pod`: which of the scene's pods it is.
function Lens.Hush(lens: TLens, at: number, pod: number?)
	for _, one in lens.Data.Jolts do
		if pod and one.Pod == pod or math.abs(one.At - at) < Tune.SAME_SECONDS then lens.Still[one.At] = true end
	end
end

-- The picture at second `t` in the stage's frame: its camera, its field of view, what it looks at and whether it is the
-- first of a new shot.
function Lens.At(lens: TLens, t: number): (CFrame, number, Vector3, boolean)
	local index = 1
	for i, shot in lens.Shots do
		if t >= shot.Times[1] - 1e-4 then index = i end
	end
	local isCut = index ~= lens.Shot
	lens.Shot = index
	local path = lens.Shots[index]
	local at = Track.SmoothAt
	local eye = Vector3.new(at(path, t, 1), at(path, t, 2), at(path, t, 3))
	local look = Vector3.new(at(path, t, 4), at(path, t, 5), at(path, t, 6))
	local fov, roll = at(path, t, 7), at(path, t, 8)

	local jolt = 0
	for _, one in lens.Data.Jolts do
		if lens.Still[one.At] then continue end
		local age = (t - one.At) / Tune.JOLT_SECONDS
		if age >= 0 and age < Tune.JOLT_GONE then
			jolt += one.Size * math.exp(-age)
		end
	end

	local sin = math.sin
	eye += Vector3.new(sin(t * 83), sin(t * 97 + 1), sin(t * 71 + 2)) * (Tune.JOLT_STUDS * jolt)
	local wander = lens.Data.Wander * (look - eye).Magnitude / Tune.HAND_STUDS
	look += Vector3.new(sin(t * 1.9) + 0.5 * sin(t * 3.1 + 1), 0.7 * sin(t * 2.3 + 2), sin(t * 1.7 + 4)) * wander
	local up = if math.abs((eye - look).Unit.Y) < 0.995 then Vector3.yAxis else -Vector3.zAxis
	local turn = math.rad(roll + Tune.JOLT_ROLL * jolt * sin(t * 61))
	return CFrame.lookAt(eye, look, up) * CFrame.Angles(0, 0, turn), fov + Tune.JOLT_FOV * jolt, look, isCut
end

return Lens
