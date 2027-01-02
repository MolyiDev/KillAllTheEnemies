-- What stands round a giant's scene and is thrown in it (Shared's giantScenes): the place that answers every knock (giantPlace), the chunks (giantChunks), and the
-- kits' own effects as every other boss's scene throws them (storyScene's Effects). Made a little a frame from the scene's first; whoever plays the scene steps it.
local Workspace = game:GetService("Workspace")
local giantChunks = require(script.Parent.giantChunks)
local giantPlace = require(script.Parent.giantPlace)
local giantScenes = require(game:GetService("ReplicatedStorage").Shared.Utils.giantScenes)
local Effects = require(script.Parent.storyScene.Effects)

local giantStage = {}

-- So long a frame may be spent on making what comes later (seconds).
local A_FRAME = 0.002
-- No slab of the kits' stands up out of the floor but where a scene says (Broken): the lens lies low before him.
local LAST = 60

export type TStage = {
	Holder: Folder,
	Place: giantPlace.TPlace,
	Chunks: giantChunks.TChunks,
	Effects: Effects.TEffects?,
	IsOver: boolean,
}

function giantStage.New(scene: giantScenes.TScene, frame: CFrame): TStage
	local holder = Instance.new("Folder")
	holder.Name = "GiantStage"
	holder.Parent = Workspace
	local stage: TStage = {
		Holder = holder,
		Place = giantPlace.New(frame, holder),
		Chunks = giantChunks.New(scene.Chunks or {}, frame, holder),
		Effects = nil,
		IsOver = false,
	}
	local list = scene.Effects
	if not list then return stage end
	-- In the scene's own seconds: what is thrown does not wait for him while he is slow.
	local own = table.create(#list)
	for index, one in list do
		local copy = table.clone(one)
		copy.T = giantScenes.RealAt(scene, one.T)
		own[index] = copy
	end
	local flat, at = {}, 0
	for _, open in scene.Broken or {} do
		table.insert(flat, { at, giantScenes.RealAt(scene, open[1]) })
		at = giantScenes.RealAt(scene, open[2])
	end
	table.insert(flat, { at, LAST })
	task.spawn(function()
		local from = os.clock()
		local made = Effects.New({ Effects = own, Story = "QueenStory", Flat = flat } :: any, holder, function()
			if os.clock() - from < A_FRAME then return end
			task.wait()
			from = os.clock()
		end)
		if stage.IsOver then return end
		stage.Effects = made
	end)
	return stage
end

-- A knock of the view, `size` of the scene's own number; nothing thrown nearer the lens than `clear`.
function giantStage.Knock(stage: TStage, size: number, clear: number)
	giantPlace.Knock(stage.Place, size, clear)
end

-- At `clock` of his clip, `real` seconds since the scene began, seen from `lens`.
function giantStage.Step(stage: TStage, frame: CFrame, clock: number, real: number, dt: number, lens: CFrame)
	giantPlace.Step(stage.Place, dt)
	giantChunks.Step(stage.Chunks, clock)
	local effects = stage.Effects
	if not effects then return end
	if effects.IsOver then Effects.Begin(effects, frame, real) end
	Effects.Step(effects, real, dt, nil, lens)
end

function giantStage.End(stage: TStage)
	stage.IsOver = true
	local effects = stage.Effects
	if effects then Effects.End(effects) end
	giantPlace.End(stage.Place)
	stage.Holder:Destroy()
end

return giantStage
