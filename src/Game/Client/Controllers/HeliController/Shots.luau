-- The aircraft's scenes' shots: (eye, look, field of view) at a scene's clock, framed on the landing, the aircraft as
-- it is now and the squad. The arrival's end blends from its last shot onto the player's own camera (init); the
-- preview (Assets/models/Heli/preview) films the same shots.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Squad = require(script.Parent.Squad)
local Timeline = require(script.Parent.Timeline)
local heliRig = require(script.Parent.Parent.Parent.Utils.heliRig)
local HeliCore = require(ReplicatedStorage.Shared.Core.HeliCore)

local ARRIVAL = Timeline.ARRIVAL
local EXTRACTION = Timeline.EXTRACTION
local ease = Timeline.Ease
local span = Timeline.Span
local UP = Vector3.yAxis
-- The aircraft's middle in the landing frame, what the wide shots look at.
local CENTRE = Vector3.new(-0.23, 0.05, 0.35)

local Shots = {}

-- What a shot frames.
export type TScene = {
	Rig: heliRig.TRig?,
	Landing: CFrame,
	Actors: { Squad.TActor },
	Clock: number,
}

local function at(scene: TScene, point: Vector3): Vector3
	return scene.Landing:PointToWorldSpace(point)
end

local function heliMiddle(scene: TScene): Vector3
	local rig = scene.Rig
	return if rig then rig.Pivot:PointToWorldSpace(CENTRE) else at(scene, CENTRE)
end

local function squadHeads(scene: TScene): Vector3
	return Squad.Middle(scene.Actors, scene.Landing) + UP * (HeliCore.ROOT_HEIGHT + 1.5)
end

-- The right rotor's hub (heliRig's first), what its close-up looks at.
local function rotorHub(scene: TScene): Vector3
	local rig = scene.Rig
	local hub = if rig then heliRig.RotorHub(rig, 1) else nil
	return hub or heliMiddle(scene)
end

-- The arrival's shot at its clock, before the hand back.
function Shots.Arrival(scene: TScene): (Vector3, Vector3, number)
	local clock = scene.Clock
	if clock < ARRIVAL.SHOT_DOOR then
		local u = ease(clock / ARRIVAL.SHOT_DOOR)
		local eye = Vector3.new(49.77, -3.9, -55.65):Lerp(Vector3.new(47.77, 3.05, -17.65), u)
		return at(scene, eye), heliMiddle(scene), 50 - 5 * u
	elseif clock < ARRIVAL.SHOT_INSIDE then
		local u = ease(span(clock, ARRIVAL.SHOT_DOOR, ARRIVAL.SHOT_INSIDE - ARRIVAL.SHOT_DOOR))
		local eye = Vector3.new(15.77, -2.45, 32.35):Lerp(Vector3.new(10.77, -3.45, 29.35), u)
		local look = Vector3.new(-0.23, -2.95, 11.35):Lerp(Vector3.new(-0.23, -3.15, 10.35), u)
		return at(scene, eye), at(scene, look), 50
	elseif clock < ARRIVAL.SHOT_RAMP then
		return at(scene, Vector3.new(1.17, 1.05, 10.35)), squadHeads(scene), 55
	elseif clock < ARRIVAL.SHOT_FOLLOW then
		-- Low off the pad's corner as they come off the ramp and pull up on the line.
		local u = ease(span(clock, ARRIVAL.SHOT_RAMP, ARRIVAL.SHOT_FOLLOW - ARRIVAL.SHOT_RAMP))
		local eye = Vector3.new(17, -4.1, 33):Lerp(Vector3.new(15, -3.9, 34.5), u)
		return at(scene, eye), squadHeads(scene), 55
	end
	-- Behind the squad and out past the tail's fins (anything nearer is inside the aircraft), looking out the way they
	-- face.
	local middle = Squad.Middle(scene.Actors, scene.Landing)
	local eye = middle + scene.Landing:VectorToWorldSpace(Vector3.new(16, 7, -7))
	local look = middle + scene.Landing:VectorToWorldSpace(Vector3.new(0, 3, 14))
	return eye, look, 60
end

-- The extraction's shot at its clock.
function Shots.Extraction(scene: TScene): (Vector3, Vector3, number)
	local clock = scene.Clock
	local rig = scene.Rig
	if clock < EXTRACTION.SHOT_DOOR then
		local u = ease(clock / EXTRACTION.SHOT_DOOR)
		local theta = math.rad(35 + 85 * u)
		local eye = Vector3.new(math.sin(theta) * 80, 17 - 5 * u, -math.cos(theta) * 80)
		return at(scene, eye), heliMiddle(scene), 50
	elseif clock < EXTRACTION.SHOT_RAMP then
		local middle = Squad.Middle(scene.Actors, scene.Landing)
		local eye = middle + scene.Landing:VectorToWorldSpace(Vector3.new(2.4, 8.5, 15))
		return eye, at(scene, Vector3.new(-0.23, -4.4, 17.5)), 55
	elseif clock < EXTRACTION.SHOT_REAR then
		local u = ease(span(clock, EXTRACTION.SHOT_RAMP, EXTRACTION.SHOT_REAR - EXTRACTION.SHOT_RAMP))
		local eye = Vector3.new(15, -3.6, 24):Lerp(Vector3.new(14.5, -3.4, 22), u)
		return at(scene, eye), squadHeads(scene), 55
	elseif clock < EXTRACTION.SHOT_ROTOR then
		local u = ease(span(clock, EXTRACTION.SHOT_REAR, EXTRACTION.SHOT_ROTOR - EXTRACTION.SHOT_REAR))
		local eye = Vector3.new(2.27, -2.45, 29.35):Lerp(Vector3.new(1.77, -1.95, 27.35), u)
		return at(scene, eye), at(scene, Vector3.new(0.27, -1.2, 0)), 55
	elseif clock < EXTRACTION.SHOT_GROUND then
		local u = ease(span(clock, EXTRACTION.SHOT_ROTOR, EXTRACTION.SHOT_GROUND - EXTRACTION.SHOT_ROTOR))
		-- Over the wing, the rotor turned up flat below the eye.
		local eye = Vector3.new(36.77, 10.5, -18.65):Lerp(Vector3.new(32.77, 9.5, -14.65), u)
		return at(scene, eye), rotorHub(scene), 50
	elseif clock < EXTRACTION.SHOT_LIFT then
		return at(scene, Vector3.new(45.23, -4.3, -52.65)), heliMiddle(scene), 45
	elseif clock < EXTRACTION.AWAY then
		return at(scene, Vector3.new(61.77, -4.3, 36.35)), heliMiddle(scene), 50
	elseif clock < EXTRACTION.FLYBY or not rig then
		local e = clock - EXTRACTION.AWAY
		local pivot = if rig then rig.Pivot.Position else scene.Landing.Position
		local eye = pivot + scene.Landing:VectorToWorldSpace(Vector3.new(-20, 12, 55 + 3 * e * e))
		return eye, pivot + UP * 4, 60
	end
	-- The flyby: a long lens it passes close over.
	local u = span(clock, EXTRACTION.FLYBY, EXTRACTION.FADE_OUT + 1 - EXTRACTION.FLYBY)
	return at(scene, Vector3.new(20, 25, -150)), heliMiddle(scene), 70 - 32 * ease(u)
end

return Shots
