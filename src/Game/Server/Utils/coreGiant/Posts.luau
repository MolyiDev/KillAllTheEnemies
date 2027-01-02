-- The stone posts The Core's flood brings up, one in the middle of each island: something to be behind, and no floor. Read off the
-- map's own field, never by a ray: the server's boxes for them are unseen (Ground.Raise), and sightCast goes through what is unseen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DeepCore = require(ReplicatedStorage.Shared.Core.DeepCore)

local Posts = {}

-- Side runs along its width, Way through it.
type TPost = { At: vector, Way: vector, Side: vector, Deep: number, Wide: number }

local FLAT = vector.create(1, 0, 1)

local posts: { TPost } = {}
-- Counts up whenever others stand: what was worked out round them is worked out again.
Posts.Version = 0

-- Those of the flood's levels up to `level` stand (each as its level is told, as the field's do); none at 0.
function Posts.Stand(mapName: string?, root: vector, level: number)
	local raw = if mapName and level > 0 then DeepCore.Raw(mapName, math.huge) :: any else nil
	local pool = if raw then raw.Pools[1] else nil
	local standing: { TPost } = {}
	if pool then
		for _, row in raw.Shade or {} do
			if row.level > level then continue end
			local yaw = math.rad(row.yaw or 0)
			table.insert(standing, {
				At = vector.create(root.x + row.x - pool.x, root.y, root.z + row.z - pool.z),
				Way = vector.create(math.sin(yaw), 0, math.cos(yaw)),
				Side = vector.create(math.cos(yaw), 0, -math.sin(yaw)),
				Deep = row.thick / 2,
				Wide = row.wide / 2,
			})
		end
	end
	if #standing == 0 and #posts == 0 then return end
	posts = standing
	Posts.Version += 1
end

-- Whether `at` is in one, or nearer than `within` to it.
function Posts.IsNear(at: vector, within: number): boolean
	for _, post in posts do
		local offset = (at - post.At) * FLAT
		local aside = math.max(math.abs(vector.dot(offset, post.Side)) - post.Wide, 0)
		local along = math.max(math.abs(vector.dot(offset, post.Way)) - post.Deep, 0)
		if aside * aside + along * along <= within * within then return true end
	end

	return false
end

-- From where to where along a line, as shares of it, it is within `half` of a post on one of its axes: the line starts
-- `starts` off its middle there and goes `over` along. Never: a last before the first.
local function within(starts: number, over: number, half: number): (number, number)
	if math.abs(over) < 1e-4 then return 0, if math.abs(starts) > half then -1 else 1 end
	local a, b = (-half - starts) / over, (half - starts) / over
	return math.min(a, b), math.max(a, b)
end

-- Whether one stands on the line between the two.
function Posts.IsBetween(from: vector, to: vector): boolean
	local way = (to - from) * FLAT
	for _, post in posts do
		local offset = (from - post.At) * FLAT
		local first, last = within(vector.dot(offset, post.Side), vector.dot(way, post.Side), post.Wide)
		local first2, last2 = within(vector.dot(offset, post.Way), vector.dot(way, post.Way), post.Deep)
		if math.max(first, first2, 0) < math.min(last, last2, 1) then return true end
	end

	return false
end

return Posts
