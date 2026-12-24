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
-- Through PlayerScripts, the copy that runs (see HudController).
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)

local storyRemains = {}

-- IsOpen: its hole stands open; else the broken floor has fallen back into it, and it is fought over.
export type TLeft = { Scene: number, Stage: CFrame, IsOpen: boolean }

-- The ground each has left, by its scene and stage: made once and kept, out of the world while it does not lie there. Its
-- blocks fall by chance, and would lie another way after each scene.
local grounds: { [string]: Folder } = {}
local lying: { Folder } = {}
local holes: { Vector3 } = {}
local laidAs = ""

local function clear()
	for _, ground in lying do
		ground.Parent = nil
	end
	table.clear(lying)
	for _, at in holes do
		boreHoles.Drop(at)
	end
	table.clear(holes)
end

local function lay(left: TLeft)
	local data = storyScene.DataOf(left.Scene)
	if not data then return end
	local key = `{left.Scene} {left.Stage.Position}`
	local ground = grounds[key]
	if not ground then
		ground = Instance.new("Folder")
		ground.Name = "StoryRemains"
		Floor.Leave(data, left.Stage, ground, GraphicsQualityController.Tier())
		grounds[key] = ground
	end
	ground.Parent = Workspace
	table.insert(lying, ground)

	for _, hole in data.Holes or {} do
		local at = left.Stage * hole.At
		if boreHoles.Stand(hole.Kind, at, left.Stage:VectorToWorldSpace(hole.Look), not left.IsOpen) then
			table.insert(holes, at)
		end
	end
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
		lay(left)
	end
end

-- Once a frame: its holes' walls, on the match's clock.
function storyRemains.Step(scale: number)
	if #holes > 0 then boreFx.Step(scale) end
end

return storyRemains
