-- The player's eye steps aside from a giant's hand that comes by it: a hand is no wall to the PlayerModule, and one at the lens hid the whole fight. Each
-- hand kept off is a post round its palm; it pushes the eye before it and to one side, and the eye comes back by itself once it is past, or gone.
local CameraController = require(script.Parent.Parent.Parent.GlobalClient.Controllers.CameraController)

local shatteredEye = {}

local UP = Vector3.yAxis

local Tune = table.freeze({
	-- How wide a post is, how much of its push goes to the side, and how fast the eye comes back (a second, eased).
	POST = 9,
	BIAS = 0.8,
	BACK = 4,
	-- A palm this far under the floor is not there yet.
	UNDER = 3,
	-- Never faster than this unless its owner says so (studs a second): a hand out of the floor at once is no jump of the view.
	FASTEST = 34,
	STILL = 0.05,
})

type TPalms = () -> (Vector3?, Vector3?)
local kept: { [string]: { Palms: TPalms, Floor: number, Speed: number } } = {}
-- How far aside it stands, to which side, and when that was last asked.
local off, side, askedAt = Vector3.zero, 0, 0

local function clear(from: Vector3, eye: Vector3): Vector3
	-- The camera's own time: it comes back though he is gone and nothing steps him any more.
	local now = os.clock()
	local dt = math.min(now - askedAt, 0.1)
	askedAt = now
	off *= math.exp(-Tune.BACK * dt)
	local across = (eye - from):Cross(UP)
	if across.Magnitude < 0.1 then return eye + off end

	across = across.Unit
	for _, keep in kept do
		local left, right = keep.Palms()
		for index = 1, 2 do
			local palm = if index == 1 then left else right
			if not palm or palm.Y < keep.Floor - Tune.UNDER then continue end
			local away = (eye + off - palm) * Vector3.new(1, 0, 1)
			local far = away.Magnitude
			if far >= Tune.POST then continue end
			-- Always round it by the side it came to first.
			if side == 0 then side = if away:Dot(across) < 0 then -1 else 1 end
			local way = (if far > 0.1 then away.Unit else Vector3.zero) + across * side * Tune.BIAS
			if way.Magnitude < 0.1 then continue end
			off += way.Unit * math.min(Tune.POST - far, keep.Speed * dt)
		end
	end
	if off.Magnitude < Tune.STILL then
		off, side = Vector3.zero, 0
		-- Back where it was with no hand left: let go of here, never as they go, which would be a jump.
		if not next(kept) then CameraController.KeepOff(nil) end
	end

	return eye + off
end

-- From now on the eye keeps off the palms `palms` gives, over a floor at `floor`. `speed`: how fast it may step (nil: gently).
function shatteredEye.Keep(id: string, palms: TPalms, floor: number, speed: number?)
	kept[id] = { Palms = palms, Floor = floor, Speed = speed or Tune.FASTEST }
	CameraController.KeepOff(clear)
end

function shatteredEye.LetGo(id: string)
	kept[id] = nil
end

-- The fight over: back at once.
function shatteredEye.Clear()
	table.clear(kept)
	off, side = Vector3.zero, 0
	CameraController.KeepOff(nil)
end

return shatteredEye
