-- What the T-Rex's story leaves on the dig for the rest of the run, as this client alone sees it: the marks he lay in and the
-- way he dragged himself, the floor he lifted, and his holes. Each is made from its scene's own data, on its stage,
-- as it lies once the scene is over, so a squad that skipped it, or somebody who came later, has it too. Nothing collides
-- but an open hole's walls (boreHoles), which the server walls for the crowd (MissionsService/Kinds/Bravo). A scene plays
-- on bare ground: StoryScenesController takes all of it away while one does.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local boreFx = require(script.Parent.boreFx)
local boreHoles = require(script.Parent.boreHoles)
local storyScene = require(script.Parent.storyScene)
local Floor = require(script.Parent.storyScene.Floor)
local Types = require(script.Parent.storyScene.Types)
-- Through PlayerScripts, the copy that runs (see HudController).
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)

local storyRemains = {}

-- Of each frame, what the ground being made ahead may take.
local MAKE_SECONDS = 0.001

-- IsOpen: its hole stands open; else the broken floor has fallen back into it, and it is fought over.
export type TLeft = { Scene: number, Stage: CFrame, IsOpen: boolean }

-- The ground each has left, by its scene and stage: made once and kept, out of the world while it does not lie there. Its
-- blocks fall by chance, and would lie another way after each scene.
local grounds: { [string]: Folder } = {}
local lying: { Folder } = {}
-- What is still to be laid, one a frame: a scene's ground (no Hole), or one of its holes.
type TWaiting = { Left: TLeft, Hole: Types.THole? }
local waiting: { TWaiting } = {}
-- The ground being made ahead (Prepare).
local making: { Key: string, Thread: thread, Until: number }? = nil
local holes: { Vector3 } = {}
local laidAs = ""

local function keyOf(scene: number, stage: CFrame): string
	return `{scene} {stage.Position}`
end

-- Goes on with the ground being made until os.clock is `till`.
local function make(till: number)
	local job = making
	if not job then return end
	job.Until = till
	local isFine, problem = coroutine.resume(job.Thread)
	if not isFine then warn(`[storyRemains] {job.Key} could not be made: {problem}`) end
	if coroutine.status(job.Thread) == "dead" then making = nil end
end

-- The ground `scene` will leave on `stage`, made from now on a little a frame: its blocks and meshes together would hold the
-- very frame the match is given back in.
function storyRemains.Prepare(scene: number, stage: CFrame)
	local key = keyOf(scene, stage)
	local data = storyScene.DataOf(scene)
	if not data or grounds[key] or making and making.Key == key then return end
	local job = { Key = key, Thread = nil :: any, Until = 0 }
	job.Thread = coroutine.create(function()
		local ground = Instance.new("Folder")
		ground.Name = "StoryRemains"
		Floor.Leave(data, stage, ground, GraphicsQualityController.Tier(), function()
			if os.clock() >= job.Until then coroutine.yield() end
		end)
		grounds[key] = ground
	end)
	making = job
end

local function clear()
	table.clear(waiting)
	for _, ground in lying do
		ground.Parent = nil
	end
	table.clear(lying)
	for _, at in holes do
		boreHoles.Drop(at)
	end
	table.clear(holes)
end

local function lay(one: TWaiting)
	local left, hole = one.Left, one.Hole
	if hole then
		local at = left.Stage * hole.At
		if boreHoles.Stand(hole.Kind, at, left.Stage:VectorToWorldSpace(hole.Look), not left.IsOpen) then
			table.insert(holes, at)
		end
		return
	end
	-- What is not made yet is made now.
	storyRemains.Prepare(left.Scene, left.Stage)
	local key = keyOf(left.Scene, left.Stage)
	if not grounds[key] then make(math.huge) end
	local ground = grounds[key]
	if not ground then return end
	ground.Parent = Workspace
	table.insert(lying, ground)
end

-- What lies there from now on, the oldest first (a later hole takes the place of one it overlaps); none: nothing. Asked again
-- with nothing changed, it does nothing.
function storyRemains.Set(list: { TLeft })
	local as = ""
	for _, left in list do
		as ..= `{left.Scene} {left.Stage.Position} {left.IsOpen};`
	end
	if as == laidAs then return end
	laidAs = as
	clear()
	for _, left in list do
		table.insert(waiting, { Left = left })
		local data = storyScene.DataOf(left.Scene)
		if not data then continue end
		for _, hole in data.Holes or {} do
			table.insert(waiting, { Left = left, Hole = hole })
		end
	end
end

-- Once a frame no scene plays in: what is still to be laid or made, and its holes' walls, on the match's clock.
function storyRemains.Step(scale: number)
	local one = table.remove(waiting, 1)
	if one then
		lay(one)
	elseif making and game:IsLoaded() and Players.LocalPlayer.Character then
		-- The map is all here by then: the blocks lie on its floor.
		make(os.clock() + MAKE_SECONDS)
	end
	if #holes > 0 then boreFx.Step(scale) end
end

return storyRemains
