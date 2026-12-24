-- The drop pods' scenes' shots (PodController): the arrival's one move from the front, its keys the eyes podViews works
-- out from where the pods stand (the server landed them where that way is clear), and the lift-off's shots. The
-- lift-off's are laid out in the scene's own frame: on the floor in the middle of the pods, -Z the way their doors
-- face.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Timeline = require(script.Parent.Timeline)
local cameraPath = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.cameraPath)
local podViews = require(ReplicatedStorage.Shared.Utils.podViews)

local ARRIVAL = Timeline.ARRIVAL
local ease = Timeline.Ease
local span = Timeline.Span
local FLAT = Vector3.new(1, 0, 1)

local Tune = table.freeze({
	-- The fall is followed through keys these many seconds before the last touchdown, aimed SKY_AIM over each pod's foot.
	-- Until SKY_FROM on the scene's clock, when the last pod comes into sight, it waits on where they will be then.
	SKY_FROM = 1.5,
	SKY_KEYS = table.freeze({ 3.7, 2.2, 1.6, 1.1, 0.7, 0.35 }),
	SKY_AIM = 4,
	FOV_SKY = 64,
	FOV_LAND = 54,
})

local Shots = {}

-- How wide the lift-off's shots stand for `count` pods: one is framed closer than four.
local function spread(count: number): number
	return 0.62 + 0.38 * math.clamp((count - 1) / 3, 0, 1)
end

-- The arrival's path for `pods` in their `frame` on a screen `aspect` wide for its height: down with them from the
-- floor in front, in as the squad walks out, and held there as the pods leave behind it. `fallAt(index, clock)` is where
-- a pod is drawn then.
function Shots.Arrival(
	frame: CFrame,
	pods: { CFrame },
	aspect: number,
	fallAt: (index: number, clock: number) -> Vector3
): cameraPath.TPath
	local front = podViews.Front(frame, pods)
	local keys: { cameraPath.TKey } = {}
	local function key(t: number, eye: Vector3, look: Vector3, fov: number)
		table.insert(keys, { Time = t, Eye = eye, Look = look, Fov = podViews.FovOn(fov, aspect), Roll = 0 })
	end

	-- Up at them, halfway between the highest and the lowest as this eye sees them.
	local last = ARRIVAL.LAST_LAND
	local low = front.Low
	local ahead = (front.PodLook - low) * FLAT
	for _, before in Tune.SKY_KEYS do
		local t = last - before
		local highest, lowest = -math.huge, math.huge
		for i in pods do
			local away = fallAt(i, math.max(t, Tune.SKY_FROM)) + Vector3.yAxis * Tune.SKY_AIM - low
			local angle = math.atan2(away.Y, (away * FLAT).Magnitude)
			highest, lowest = math.max(highest, angle), math.min(lowest, angle)
		end
		local angle = (highest + lowest) / 2
		local way = ahead.Unit * math.cos(angle) + Vector3.yAxis * math.sin(angle)
		key(t, low, low + way * ahead.Magnitude, Tune.FOV_SKY)
	end
	key(last + 0.4, front.Far, front.PodLook, Tune.FOV_LAND)
	key(last + 1.6, front.Near, front.PodLook, podViews.FOV_PODS)
	key(ARRIVAL.DRAW - 0.5, front.Squad, front.SquadLook, podViews.FOV_SQUAD)
	key(ARRIVAL.HAND_BACK + 0.9, front.Last, front.LastLook, podViews.FOV_PODS)

	return cameraPath.new({ keys })
end

-- The lift-off's shot at `clock`: (eye, look, field of view). `frame` is the scene's, `middle` the pods' middle as they
-- are drawn now, `star` the frame of the pod whose window the close shot rides; its `beats` (Timeline.ExtractionFor). With
-- `isCave` the pods leave down through the floor and `star` is where that pod stood.
function Shots.Extraction(
	frame: CFrame,
	count: number,
	middle: Vector3,
	star: CFrame,
	clock: number,
	beats: Timeline.TExtraction,
	isCave: boolean
): (Vector3, Vector3, number)
	local wide = spread(count)
	if isCave then
		-- One move: on the floor before them, in and down with them as their drills take them under it, then up over the hole
		-- `star` left, its cut rock still hot, down which its drill's light is lost.
		local u = ease(clock / beats.SHOT_WINDOW)
		local over = ease(span(clock, beats.SHOT_WINDOW, beats.OVER))
		local on = span(clock, beats.SHOT_WINDOW, beats.FADE_OUT + 1 - beats.SHOT_WINDOW)
		local eye = frame * Vector3.new(11 * wide, 4.5, -27 * wide):Lerp(Vector3.new(7 * wide, 3.4, -19 * wide), u)
		local look = frame * Vector3.new(0, 5 - 3.2 * u, 0)
		local above = star * Vector3.new(5 - 2.5 * on, 12.5 + 1.5 * on, -12 + 2.5 * on)
		-- By way of a point over the straight line, so it comes up and over and never skims the slabs.
		local by = eye:Lerp(above, 0.5) + Vector3.yAxis * 4
		return eye:Lerp(by, over):Lerp(by:Lerp(above, over), over),
			look:Lerp(star * Vector3.new(0, -2.5, 0.3), over),
			50 + 6 * (1 - u) + 6 * over
	end
	if clock < beats.SHOT_WINDOW then
		-- Low and wide on the floor, tipping up after them as they leave it.
		local u = ease(clock / beats.SHOT_WINDOW)
		local eye = Vector3.new(10 * wide, 2, -27 * wide):Lerp(Vector3.new(7 * wide, 1.3, -22 * wide), u)
		return frame * eye, middle + Vector3.yAxis * 5, 56 - 4 * u
	elseif clock < beats.SHOT_AWAY then
		-- Riding beside the window: the body in its seat, the world falling away behind it.
		local u = ease(span(clock, beats.SHOT_WINDOW, beats.SHOT_AWAY - beats.SHOT_WINDOW))
		local eye = Vector3.new(3.4, 6.2, -11):Lerp(Vector3.new(1.6, 5.7, -8.5), u)
		return star * eye, star * Vector3.new(0, 5.3, -1.5), 42
	end
	-- From the floor they left: the pods small on their fire, climbing out of sight.
	local u = ease(span(clock, beats.SHOT_AWAY, 9 - beats.SHOT_AWAY))
	return frame * Vector3.new(-16 * wide, 2.5, -34 * wide), middle + Vector3.yAxis * 4, 58 - 20 * u
end

return Shots
