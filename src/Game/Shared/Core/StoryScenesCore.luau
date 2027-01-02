-- The missions' story scenes (EStoryScenes), as both sides need them: how long each holds the match, where its stage is
-- on a map and where the boss stands as an entrance ends. Everything a scene shows is the client's alone
-- (Client/Utils/storyScene, one data module a scene, exported from its film). The numbers here are that export's
-- (Assets/cinematics/trex_story/game/checks, and queen_story's): change both together.
--
-- A giant of the great pool falls in one too (Giant), on his own body, which every client has: nothing of it is fetched or
-- waited for, and all of its numbers are giantScenes'.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EStoryScenes = require(ReplicatedStorage.Types.Enums.EStoryScenes)
local TData = require(ReplicatedStorage.Types.TData)
local DeepCore = require(ReplicatedStorage.Shared.Core.DeepCore)
local giantScenes = require(ReplicatedStorage.Shared.Utils.giantScenes)

-- Opening: as the squad lands. Entrance: a boss comes, and stands at EndsAt as it ends. Ending: a boss falls.
export type TKind = "Opening" | "Entrance" | "Ending"

type TScene = {
	Name: string,
	Kind: TKind,
	Seconds: number,
	-- In the stage's frame: the floor under his feet's middle, +Z the way he faces (a boss's stage, BossIntroService).
	EndsAt: CFrame?,
	-- An opening's: who it shows out of the floor, where each is as it ends. They are the first wave (RoundService.
	-- BeginStanding), so what the squad is shown is there.
	Stands: { TStand }?,
	-- An opening the squad's pods come down in, one a player, who then stands at it: where they land in the stage's frame, in
	-- the order they are given out (its data's Pods). Empty: at the map's own places (arenaMap.PlaceOf), by the squad's size.
	Pods: { CFrame }?,
	-- Where it leaves a hole open in the floor until its boss comes, in the stage's frame (its data's Holes).
	Hole: Vector3?,
	-- It needs its own map (the Spider Queen's: her webs, her den, the roof her shell hangs from): anywhere else its boss
	-- comes and falls as one with no scene.
	IsBound: boolean?,
	-- How long its black stays past its last picture, when not RING_SECONDS.
	Ring: number?,
	-- A giant's fall: its name in giantScenes.Fall.
	Giant: string?,
}
-- On the stage's floor. Id: its type (EEnemiesIds); nil: one of the wave's own.
export type TStand = { At: Vector3, Id: number? }

local StoryScenesCore = {}

-- A scene waits this long at most, the match held and every screen black, for whoever has not got it all yet.
StoryScenesCore.READY_SECONDS = 4
-- A scene run out stays black this long, the match still held: its last sound rings on into it and is gone by the time the
-- black lifts (storyScene's ring). A skipped one is out with its fade to black.
local RING_SECONDS = 1.8

-- A giant's fall, on the maps his film was made for (Faces), his great pool its stage.
local function giantFall(name: string): TScene
	local fall = giantScenes.Fall[name]
	return table.freeze({
		Name = `{name}GiantFall`,
		Kind = "Ending" :: TKind,
		Seconds = giantScenes.RealAt(fall, fall.Seconds),
		IsBound = true,
		Giant = name,
	})
end

local SCENES: { [number]: TScene } = table.freeze({
	[EStoryScenes.BrokenOpening] = table.freeze({
		Name = "BrokenOpening",
		Kind = "Opening",
		Seconds = 10.6,
		-- Its data's Dead, in their order, as far as each has walked (tools/lune/storyscenes.luau holds the two together).
		Stands = table.freeze({
			{ At = Vector3.new(10, 0, 0.6) },
			{ At = Vector3.new(18.6, 0, -9.4) },
			{ At = Vector3.new(16.7, 0, 9.6) },
			{ At = Vector3.new(24.2, 0, -1.7) },
			{ At = Vector3.new(28.8, 0, -13.6) },
			{ At = Vector3.new(25, 0, 16.1) },
			{ At = Vector3.new(25.9, 0, 6.4) },
			{ At = Vector3.new(32.8, 0, -7.2) },
			{ At = Vector3.new(37.8, 0, -12) },
			{ At = Vector3.new(22.5, 0, 4.4) },
		}),
		Pods = table.freeze({
			CFrame.new(7.72, 0, -20.3475, 0, 0.85718, 0, 0.515018),
			CFrame.new(-2.34, 0, 14.4325, 0, 0.85718, 0, 0.515018),
			CFrame.new(27.54, 0, -23.52, 0, 0.85718, 0, 0.515018),
			CFrame.new(16.255, 0, 24.235, 0, 0.85718, 0, 0.515018),
		}),
		Hole = Vector3.new(-12, 0, -6),
	}) :: any,
	[EStoryScenes.BrokenEntrance] = table.freeze({
		Name = "BrokenEntrance",
		Kind = "Entrance",
		Seconds = 12.4,
		EndsAt = CFrame.new(0.2547, 0, -0.7355, 0, -0.017452, 0, 0.999848),
	}),
	[EStoryScenes.BrokenEnding] = table.freeze({ Name = "BrokenEnding", Kind = "Ending", Seconds = 8.8 }),
	[EStoryScenes.CrystalOpening] = table.freeze({
		Name = "CrystalOpening",
		Kind = "Opening",
		Seconds = 19.4,
		-- As BrokenOpening's: its data's Dead, as far as each has walked, and its Pods.
		Stands = table.freeze({
			{ At = Vector3.new(4.9, 0, 19.5) },
			{ At = Vector3.new(-0.1, 0, 26.9) },
			{ At = Vector3.new(11.8, 0, 18.9) },
			{ At = Vector3.new(6.7, 0, 27.9) },
			{ At = Vector3.new(0.3, 0, 34.5) },
			{ At = Vector3.new(18, 0, 21.8) },
			{ At = Vector3.new(13.6, 0, 25.9) },
			{ At = Vector3.new(6.9, 0, 36.3) },
			{ At = Vector3.new(15.2, 0, 33.3) },
			{ At = Vector3.new(9.8, 0, 23.5) },
		}),
		Pods = table.freeze({
			CFrame.new(3, 0, -8.5, 0, -0.579658, 0, 0.81486),
			CFrame.new(-28.2, 0, 9.9, 0, 0.954408, 0, 0.298506),
			CFrame.new(17.8, 0, -9.6, 0, -0.731334, 0, 0.68202),
			CFrame.new(-33.4, 0, 23.8, 0, 0.99232, 0, 0.1237),
		}),
	}) :: any,
	[EStoryScenes.CrystalEntrance] = table.freeze({
		Name = "CrystalEntrance",
		Kind = "Entrance",
		Seconds = 18,
		EndsAt = CFrame.new(-0.784, 0, 1.416, 0, 0.116303, 0, 0.993214),
	}),
	[EStoryScenes.CrystalDeath] = table.freeze({ Name = "CrystalDeath", Kind = "Ending", Seconds = 14.2 }),
	[EStoryScenes.QueenOpening] = table.freeze({
		Name = "QueenOpening",
		Kind = "Opening",
		Pods = table.freeze({}),
		Seconds = 18.9,
		IsBound = true,
		-- Her two openings' Crew, each where it is as the scene ends: the best seen in the last picture first, as a squad of
		-- one stands only the first few.
		Stands = table.freeze({
			{ At = Vector3.new(-0.4, 0, 11.2), Id = EEnemiesIds.InfestedMiner },
			{ At = Vector3.new(11.3, 0, 7.9), Id = EEnemiesIds.InfestedMiner },
			{ At = Vector3.new(3, 0, 1.9), Id = EEnemiesIds.InfestedMiner },
			{ At = Vector3.new(9.1, 0, -0.4), Id = EEnemiesIds.InfestedMiner },
			{ At = Vector3.new(-4.3, 0, 0.1), Id = EEnemiesIds.InfestedMiner },
			{ At = Vector3.new(16.5, 0, -3.5), Id = EEnemiesIds.InfestedMiner },
			{ At = Vector3.new(4.8, 0, -7.9), Id = EEnemiesIds.InfestedMiner },
		}),
	}),
	[EStoryScenes.QueenEntrance] = table.freeze({
		Name = "QueenEntrance",
		Kind = "Entrance",
		Seconds = 20.12,
		EndsAt = CFrame.new(-3.5006, 0, -13.9974, 0, -0.142605, 0, 0.98978),
		IsBound = true,
	}),
	[EStoryScenes.QueenEnding] = table.freeze({
		Name = "QueenEnding",
		Kind = "Ending",
		Seconds = 15,
		IsBound = true,
		-- What cracked her shell is not seen: it is the black that says something is coming.
		Ring = 3,
	}),
	[EStoryScenes.RedOpening] = table.freeze({
		Name = "RedOpening",
		Kind = "Opening",
		Pods = table.freeze({}),
		Seconds = 21.3,
		IsBound = true,
		Stands = table.freeze({
			{ At = Vector3.new(20.5, 0, 7), Id = EEnemiesIds.InfestedMiner },
			{ At = Vector3.new(12.9, 0, 2.3), Id = EEnemiesIds.InfestedMiner },
			{ At = Vector3.new(-1.7, 0, 16.5), Id = EEnemiesIds.InfestedMiner },
			{ At = Vector3.new(19, 0, -2), Id = EEnemiesIds.InfestedMiner },
			{ At = Vector3.new(-3.9, 0, 9.7), Id = EEnemiesIds.InfestedMiner },
			{ At = Vector3.new(5.8, 0, -1), Id = EEnemiesIds.InfestedMiner },
			{ At = Vector3.new(-9.8, 0, 12), Id = EEnemiesIds.InfestedMiner },
			{ At = Vector3.new(8, 0, -5), Id = EEnemiesIds.InfestedMiner },
			{ At = Vector3.new(-5, 0, -1), Id = EEnemiesIds.InfestedMiner },
			{ At = Vector3.new(-16, 0, 6.1), Id = EEnemiesIds.InfestedMiner },
			{ At = Vector3.new(-13, 0, -3.5), Id = EEnemiesIds.InfestedMiner },
			-- A Bent Miner and a Burst Tick in the scene, who come from waves 5 and 4 on: one of the wave's own.
			{ At = Vector3.new(15.1, 0, 12.1) },
			{ At = Vector3.new(-19.7, 0, 13.4) },
		} :: { TStand }),
	}),
	[EStoryScenes.RedEntrance] = table.freeze({
		Name = "RedEntrance",
		Kind = "Entrance",
		Seconds = 21.78,
		EndsAt = CFrame.new(-0.1713, 0, -5.9639),
		IsBound = true,
	}),
	[EStoryScenes.RedEnding] = table.freeze({ Name = "RedEnding", Kind = "Ending", Seconds = 20.28, IsBound = true }),
	[EStoryScenes.CrystalGiantFall] = giantFall("Crystal"),
	[EStoryScenes.MoltenGiantFall] = giantFall("Molten"),
	[EStoryScenes.ShatteredGiantFall] = giantFall("Shattered"),
	[EStoryScenes.TheCoreFall] = giantFall("Core"),
}) :: any

-- Where the films stood on the maps they were made on: open sand west of the dig's pit, the pit toward +X. On whole pairs
-- of studs, so the holes and the floor's lifted blocks lie on the map's own cells.
local STAGES: { [string]: CFrame } = table.freeze({
	FossilDig = CFrame.new(-74, 22, 2),
})
-- Rescue Bravo's three: that sand is where the four stand in their crystals (breakerTune.SITES, the tutorial's own
-- place), so he comes further west on it, the pit still toward +X and his lens clear of the map (each eye and what it
-- looks at, through all three).
local BRAVO_STAGES: { [string]: CFrame } = table.freeze({
	FossilDig = CFrame.new(-114, 22, 0),
})
-- The Spider Queen's six: the cave's open floor, her great web and her den behind it (-Z), the squad's pods before it.
local QUEEN_STAGES: { [string]: CFrame } = table.freeze({
	SpiderCave = CFrame.new(-38, 2.4, 26),
})
-- Its opening ten further west: the four's crystals stand in it, and what comes out of the sand comes up short of them; and
-- six aside, off the dead tree at (-157, 0) that stood in his tail. The sand ends at x -193, half a stud past his print:
-- moved further west, the print hangs over the edge.
local BRAVO_OPENING_STAGES: { [string]: CFrame } = table.freeze({
	FossilDig = CFrame.new(-124, 22, -6),
})
local STAGES_OF: { [number]: { [string]: CFrame } } = table.freeze({
	[EStoryScenes.BrokenOpening] = BRAVO_OPENING_STAGES,
	[EStoryScenes.BrokenEntrance] = BRAVO_STAGES,
	[EStoryScenes.BrokenEnding] = BRAVO_STAGES,
	[EStoryScenes.QueenOpening] = QUEEN_STAGES,
	[EStoryScenes.QueenEntrance] = QUEEN_STAGES,
	[EStoryScenes.QueenEnding] = QUEEN_STAGES,
	[EStoryScenes.RedOpening] = QUEEN_STAGES,
	[EStoryScenes.RedEntrance] = QUEEN_STAGES,
	[EStoryScenes.RedEnding] = QUEEN_STAGES,
})

-- Clear by 3 studs or more, for a squad of any size, of his holes, marks and bones in both missions, Bravo's crystals, the
-- breaker and all that stands on the map: the only such place there.
local SHOPS: { [string]: Vector3 } = table.freeze({
	FossilDig = Vector3.new(-36, 0, -68),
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

-- How long it plays, in real seconds, to its last picture. 0 for a number that is no scene.
function StoryScenesCore.Seconds(sceneId: number): number
	local scene = SCENES[sceneId]
	return if scene then scene.Seconds else 0
end

-- How long its black stays past that, its last sound ringing on.
function StoryScenesCore.Ring(sceneId: number): number
	local scene = SCENES[sceneId]
	return if scene then scene.Ring or RING_SECONDS else 0
end

-- What the match is held for: the scene and its ring.
function StoryScenesCore.HeldSeconds(sceneId: number): number
	return StoryScenesCore.Seconds(sceneId) + StoryScenesCore.Ring(sceneId)
end

-- The giant's fall it is, by its name in giantScenes.Fall and whole; nil for any other scene.
function StoryScenesCore.GiantFall(sceneId: number): (string?, giantScenes.TScene?)
	local scene = SCENES[sceneId]
	local name = if scene then scene.Giant else nil
	if not name then return nil, nil end
	return name, giantScenes.Fall[name]
end

-- Its stage on the map named `mapName` (MapsCore), nil on a map it was not made on.
function StoryScenesCore.StageOf(sceneId: number, mapName: string): CFrame?
	if not SCENES[sceneId] then return nil end
	local _, fall = StoryScenesCore.GiantFall(sceneId)
	if fall then
		-- Where he stands, turned the way he falls.
		local face = if fall.Faces then fall.Faces[mapName] else nil
		local pool = if face then DeepCore.PoolOf(mapName) else nil
		return if pool and face then CFrame.new(pool.Center) * CFrame.Angles(0, math.rad(face), 0) else nil
	end
	return (STAGES_OF[sceneId] or STAGES)[mapName]
end

-- Whether it can play on the map named `mapName` (nil: none of ours): one bound to its map, there alone.
function StoryScenesCore.PlaysOn(sceneId: number, mapName: string?): boolean
	local scene = SCENES[sceneId]
	if not scene then return false end
	return not scene.IsBound or mapName ~= nil and StoryScenesCore.StageOf(sceneId, mapName) ~= nil
end

-- A story is told once a run: past his first time a boss is only a boss, however long the squad stays on.
--
-- The scene a boss (its kit) comes in on the map named `mapName`; nil: its Intro. `hasCome`: it has come in this run already.
function StoryScenesCore.EntranceOf(kit: TData.TEnemyBoss?, mapName: string?, hasCome: boolean): number?
	local sceneId = if kit then kit.EntranceScene else nil
	if not sceneId or not StoryScenesCore.PlaysOn(sceneId, mapName) then return nil end
	return if hasCome then nil else sceneId
end

-- The scene a boss (its kit) falls in on the map named `mapName`; nil: its Death clip. `hasFallen`: it has fallen in one in
-- this run already.
function StoryScenesCore.EndingOf(kit: TData.TEnemyBoss?, mapName: string?, hasFallen: boolean): number?
	local sceneId = if kit then kit.EndingScene else nil
	return if sceneId and not hasFallen and StoryScenesCore.PlaysOn(sceneId, mapName) then sceneId else nil
end

-- Whether `stage` is one a film was made on: its shots are clear of that map as it is.
function StoryScenesCore.IsOwnStage(sceneId: number, stage: CFrame): boolean
	if not SCENES[sceneId] then return false end
	for _, own in STAGES_OF[sceneId] or STAGES do
		if (own.Position - stage.Position).Magnitude < 0.1 then return true end
	end
	return false
end

-- Where the boss stands as an entrance ends, in the stage's frame; nil for the others.
function StoryScenesCore.EndsAt(sceneId: number): CFrame?
	local scene = SCENES[sceneId]
	return if scene then scene.EndsAt else nil
end

-- Where the squad's pods come down in an opening, in the stage's frame (empty: at the map's own places); nil for one that
-- shows none.
function StoryScenesCore.Pods(sceneId: number): { CFrame }?
	local scene = SCENES[sceneId]
	return if scene then scene.Pods else nil
end

-- The hole `sceneId` leaves open on the map named `mapName`, in the world; nil for none.
function StoryScenesCore.HoleOn(sceneId: number, mapName: string): Vector3?
	local scene = SCENES[sceneId]
	local stage = if scene and scene.Hole then StoryScenesCore.StageOf(sceneId, mapName) else nil
	return if stage and scene.Hole then stage:PointToWorldSpace(scene.Hole) else nil
end

-- How far from the map's own places the trader's stall and the pods before it are set up in the T-Rex's missions
-- (arenaMap.MoveStall): his scenes' ground is those places' too, and what he leaves on it stays. Nil: at them.
function StoryScenesCore.ShopBy(mapName: string): Vector3?
	return SHOPS[mapName]
end

-- Who an opening leaves standing, in the stage's frame; nil for one that shows nobody.
function StoryScenesCore.Stands(sceneId: number): { TStand }?
	local scene = SCENES[sceneId]
	return if scene then scene.Stands else nil
end

-- The stage that puts the boss at `bossAt` as the scene ends (a map with none of its own: a spot picked for him). For a
-- scene no boss is left standing by, the spot is the stage.
function StoryScenesCore.StageFor(sceneId: number, bossAt: CFrame): CFrame
	local endsAt = StoryScenesCore.EndsAt(sceneId)
	return if endsAt then bossAt * endsAt:Inverse() else bossAt
end

return StoryScenesCore
