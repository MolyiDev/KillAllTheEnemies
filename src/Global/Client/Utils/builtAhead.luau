-- The floor a weapon or an ability breaks and the bricks it throws, built a few pieces a frame once it is known to be coming: made
-- by its first blow, the forty or more parts and their joints were 5 ms of one frame on a PC and 70 to 100 on a phone. The
-- effects that break the floor say what theirs is made of (Add, under their kit's name in ReplicatedStorage.Effects), and
-- whoever fetches that kit (warmAssets) asks for it (Want).
local RunService = game:GetService("RunService")
local brokenFloor = require(script.Parent.brokenFloor)
local frameLabel = require(script.Parent.frameLabel)
local thrownPieces = require(script.Parent.thrownPieces)

local builtAhead = {}

type TWork = {
	Slabs: brokenFloor.TPool,
	Bricks: thrownPieces.TPool,
	Parts: () -> ({ BasePart }, { BasePart }),
	Rest: (() -> boolean)?,
}

-- Slabs built ahead of a pool, at most: a big blow or two. Its limit is a whole fight's.
local MOST_SLABS = 60
-- Pieces a frame: a millisecond each on a phone, and out of the world until they are all there (motorParts).
local PIECES = 3

local works: { [string]: TWork } = {}
-- The kits asked for (some before their effect's module was there to say what it is made of), and those of them still to
-- be built.
local asked: { [string]: boolean } = {}
local waiting: { TWork } = {}
local step: RBXScriptConnection? = nil

-- True once all of `work` stands ready.
local function build(work: TWork, rubble: { BasePart }, debris: { BasePart }): boolean
	local rest = work.Rest
	return brokenFloor.Warm(work.Slabs, rubble, math.min(work.Slabs.Limit, MOST_SLABS), 1)
		and thrownPieces.Warm(work.Bricks, debris)
		and (not rest or rest())
end

local function buildNext()
	for index = #waiting, 1, -1 do
		local work = waiting[index]
		-- Its templates may still be on their way: the others go before it.
		local rubble, debris = work.Parts()
		if #rubble == 0 or #debris == 0 then continue end
		for _ = 1, PIECES do
			if not build(work, rubble, debris) then continue end
			table.remove(waiting, index)
			break
		end
		return
	end
	local running = step
	if #waiting > 0 or not running then return end
	running:Disconnect()
	step = nil
end

local function queue(work: TWork)
	table.insert(waiting, work)
	step = step or RunService.Heartbeat:Connect(frameLabel("BuiltAhead", buildNext))
end

-- Kit `name`'s effect breaks the floor into `slabs` and throws `bricks`; `parts` finds their templates,
-- the floor's and the bricks', both empty until they are there; `rest` builds one more of what else its blow takes, true once
-- there is no more.
function builtAhead.Add(
	name: string,
	slabs: brokenFloor.TPool,
	bricks: thrownPieces.TPool,
	parts: () -> ({ BasePart }, { BasePart }),
	rest: (() -> boolean)?
)
	local work = { Slabs = slabs, Bricks = bricks, Parts = parts, Rest = rest }
	works[name] = work
	if asked[name] then queue(work) end
end

-- Kit `name` is coming: its pieces are built from now on, once. A kit no effect has added (yet) is nothing to build.
function builtAhead.Want(name: string)
	if asked[name] then return end
	asked[name] = true
	local work = works[name]
	if work then queue(work) end
end

return builtAhead
