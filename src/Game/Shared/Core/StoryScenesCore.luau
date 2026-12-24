-- The missions' story scenes (EStoryScenes), as both sides need them: how long each holds the match, where its stage is
-- on a map and where the boss stands as an entrance ends. Everything a scene shows is the client's alone
-- (Client/Utils/storyScene, one data module a scene, exported from its film). The numbers here are that export's
-- (Assets/cinematics/trex_story/game/checks): change both together.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EStoryScenes = require(ReplicatedStorage.Types.Enums.EStoryScenes)

-- Opening: as the squad lands. Entrance: a boss comes, and stands at EndsAt as it ends. Ending: a boss falls.
export type TKind = "Opening" | "Entrance" | "Ending"

type TScene = {
	Name: string,
	Kind: TKind,
	Seconds: number,
	-- In the stage's frame: the floor under his feet's middle, +Z the way he faces (a boss's stage, BossIntroService).
	EndsAt: CFrame?,
}

local StoryScenesCore = {}

local SCENES: { [number]: TScene } = table.freeze({
	[EStoryScenes.BrokenOpening] = table.freeze({ Name = "BrokenOpening", Kind = "Opening", Seconds = 10.6 }),
	[EStoryScenes.BrokenEntrance] = table.freeze({
		Name = "BrokenEntrance",
		Kind = "Entrance",
		Seconds = 12.4,
		EndsAt = CFrame.new(0.2547, 0, -0.7355, 0, -0.017452, 0, 0.999848),
	}),
	[EStoryScenes.BrokenEnding] = table.freeze({ Name = "BrokenEnding", Kind = "Ending", Seconds = 8.8 }),
	[EStoryScenes.CrystalOpening] = table.freeze({ Name = "CrystalOpening", Kind = "Opening", Seconds = 8.4 }),
	[EStoryScenes.CrystalEntrance] = table.freeze({
		Name = "CrystalEntrance",
		Kind = "Entrance",
		Seconds = 18,
		EndsAt = CFrame.new(-0.784, 0, 1.416, 0, 0.116303, 0, 0.993214),
	}),
	[EStoryScenes.CrystalDeath] = table.freeze({ Name = "CrystalDeath", Kind = "Ending", Seconds = 14.2 }),
}) :: any

-- Where the films stood on the maps they were made on: open sand west of the dig's pit, the pit toward +X. On whole pairs
-- of studs, so the holes and the floor's lifted blocks lie on the map's own cells.
local STAGES: { [string]: CFrame } = table.freeze({
	FossilDig = CFrame.new(-74, 22, 2),
})

-- The scene's name (its data module, its clip), nil for a number that is no scene.
function StoryScenesCore.NameOf(sceneId: number): string?
	local scene = SCENES[sceneId]
	return if scene then scene.Name else nil
end

function StoryScenesCore.Kind(sceneId: number): TKind?
	local scene = SCENES[sceneId]
	return if scene then scene.Kind else nil
end

-- How long it plays, in real seconds: what the match is held for. 0 for a number that is no scene.
function StoryScenesCore.Seconds(sceneId: number): number
	local scene = SCENES[sceneId]
	return if scene then scene.Seconds else 0
end

-- Its stage on the map named `mapName` (MapsCore), nil on a map it was not made on.
function StoryScenesCore.StageOf(sceneId: number, mapName: string): CFrame?
	if not SCENES[sceneId] then return nil end
	return STAGES[mapName]
end

-- Where the boss stands as an entrance ends, in the stage's frame; nil for the others.
function StoryScenesCore.EndsAt(sceneId: number): CFrame?
	local scene = SCENES[sceneId]
	return if scene then scene.EndsAt else nil
end

-- The stage that puts the boss at `bossAt` as the scene ends (a map with none of its own: a spot picked for him). For a
-- scene no boss is left standing by, the spot is the stage.
function StoryScenesCore.StageFor(sceneId: number, bossAt: CFrame): CFrame
	local endsAt = StoryScenesCore.EndsAt(sceneId)
	return if endsAt then bossAt * endsAt:Inverse() else bossAt
end

return StoryScenesCore
