-- What goes round a mission's story scene on a client, on the real StoryScenesController with the scene player, the
-- renderer and the pods stood in for: nothing of the match in the picture and all of it back after, the black handed on
-- with no gap, the dusk lying when it should, his bones left, whatever cuts the scene (a skip, the pods' word early, a
-- new run, another scene, a scene that cannot be drawn). Run after changing it:
--   lune run tools/lune/storyscenes_client.luau "$PWD"
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("./harness")(process.args[1])

local checks, failed = 0, 0
local where = ""
local function check(isRight: any, what: string)
	checks += 1
	if isRight then return end
	failed += 1
	print(`FAILED: {where}: {what}`)
end

local clock = 100
local deferred: { () -> () } = {}
H.Os = {
	clock = function()
		return clock
	end,
}
H.Task = {
	defer = function(fn, ...)
		local args = table.pack(...)
		table.insert(deferred, function()
			fn(table.unpack(args, 1, args.n))
		end)
	end,
}
H.Env.warn = function() end

-- A path under PlayerScripts, as the running copies are required by.
local function path(at: string): any
	return setmetatable({ __path = at }, {
		__index = function(_, key)
			return path(`{at}/{key}`)
		end,
	})
end
local function signal()
	local listeners = {}
	return {
		Connect = function(_, fn)
			table.insert(listeners, fn)
		end,
		Fire = function(_, ...)
			for _, fn in listeners do
				fn(...)
			end
		end,
	}
end

local body = { Name = "body" }
local localPlayer = path("Players/LocalPlayer")
rawset(localPlayer, "WaitForChild", function() end)
H.StubService("Players", {
	LocalPlayer = localPlayer,
	GetPlayers = function()
		return { { Character = body } }
	end,
})
local laid: { any } = {}
local bones = {
	IsA = function(_, class: string)
		return class == "PVInstance"
	end,
	Clone = function()
		local made: any = {
			IsA = function()
				return true
			end,
			PivotTo = function(self, at)
				self.At = at
			end,
			Destroy = function(self)
				table.remove(laid, table.find(laid, self))
			end,
		}
		table.insert(laid, made)
		return made
	end,
}

local GLOBAL = "StarterPlayer/StarterPlayerScripts/GlobalClient/"
local RUNNING = "Players/LocalPlayer/PlayerScripts/GlobalClient/"
local CLIENT = "StarterPlayer/StarterPlayerScripts/Client/"
local heard: any = nil
local heardGo: any = nil
-- The scenes the server was told are ready here, in order.
local saidReady: { number } = {}
H.Stub(GLOBAL .. "NetworkMeta", {
	Client = {
		Missions = {
			StoryReady = {
				Fire = function(id)
					table.insert(saidReady, id)
				end,
			},
		},
	},
	Server = {
		Missions = {
			StoryGo = {
				On = function(fn)
					heardGo = fn
				end,
			},
			StoryScene = {
				On = function(fn)
					heard = fn
				end,
			},
		},
	},
})
H.Stub("ReplicatedStorage/Packages/vide", {
	source = function(value)
		return function(...)
			if select("#", ...) > 0 then value = ... end
			return value
		end
	end,
	create = function()
		return function() end
	end,
	mount = function() end,
})
-- What the match looks like on this client.
local now = { Hud = true, Crowd = true, Music = 1, Plate = false, HoldBlack = false }
local CutsceneController = {
	OnSkipped = signal(),
	Begin = function()
		now.Plate = true
	end,
	End = function()
		now.Plate = false
	end,
}
H.Stub(CLIENT .. "Controllers/CutsceneController", CutsceneController)
local taken: { number } = {}
local rigs: { [number]: any } = {}
local bosses: { [number]: any } = {}
H.Stub(CLIENT .. "Controllers/EnemiesController", {
	Bosses = bosses,
	HideCrowd = function(isOn)
		now.Crowd = not isOn
	end,
	TakeBody = function(id)
		table.insert(taken, id)
	end,
	GetModel = function(id)
		return rigs[id]
	end,
})
local MatchController = {
	MapName = "FossilDig",
	OnMatchStarted = signal(),
	OnChanged = signal(),
	BossWayNumber = 1,
	BossWayKills = 0,
	BossWayNeeded = 100,
	IsEnded = false,
}
H.Stub(CLIENT .. "Controllers/MatchController", MatchController)
local mission: any = nil
local MissionsController = {
	SetHidden = function() end,
	State = { IsDone = false },
	OnChanged = signal(),
	DataOf = function()
		return mission
	end,
}
H.Stub(CLIENT .. "Controllers/MissionsController", MissionsController)
local PodController = {
	OnTaking = signal(),
	IsPlaying = function()
		return false
	end,
	EndHold = function()
		now.HoldBlack = false
	end,
	HoldBlack = function()
		now.HoldBlack = true
		now.Hud = false
	end,
}
H.Stub(CLIENT .. "Controllers/PodController", PodController)
H.Stub(RUNNING .. "Controllers/GraphicsQualityController", {
	HIGH = 3,
	Tier = function()
		return 1
	end,
})
H.Stub(RUNNING .. "Controllers/MusicController", {
	Duck = function(level)
		now.Music = level
	end,
})
H.Stub(GLOBAL .. "UI/LoadingGate", { NeedsImages = true })
H.Stub(GLOBAL .. "UI/UiFade", {
	SetHidden = function(isHidden)
		now.Hud = not isHidden
	end,
	Cut = function(isHidden)
		now.Hud = not isHidden
	end,
})
H.Stub(RUNNING .. "Utils/frameLabel", function(_, fn)
	return fn
end)
local hidden: { [any]: true? } = {}
H.Stub(RUNNING .. "Utils/hiddenBodies", {
	Hide = function(character)
		hidden[character] = true
	end,
	Show = function(character)
		hidden[character] = nil
	end,
	Is = function(character)
		return hidden[character] == true
	end,
})
H.Stub(RUNNING .. "Utils/warmAssets", { Refresh = function() end })
H.Stub(RUNNING .. "Utils/thrownPieces", { ClearAll = function() end })
H.Stub(CLIENT .. "Utils/nukeFx", { Stop = function() end })

-- Her shell in the cave: the stage it hangs at, nil while it does not. Never in a scene's picture.
local shellAt: any = nil
H.Stub(CLIENT .. "Utils/hungShell", {
	Hang = function(stage)
		shellAt = stage
	end,
})

-- What his scenes leave on the dig's ground: each by its scene, and whether its hole is open. Never in a scene's picture.
local marks: { any } = {}
H.Stub(CLIENT .. "Utils/storyRemains", {
	Set = function(list)
		marks = list
	end,
	Prepare = function() end,
	Step = function() end,
})

-- The light: a scene gives back what it found, and the dusk is laid over the day.
local light = "day"
local sun = 0
H.Stub(CLIENT .. "Utils/missionDusk", {
	Set = function(share)
		sun = share
		light = if share >= 1 then "dusk" elseif share > 0 then "evening" else "day"
	end,
	Step = function() end,
})
local boss: any = nil
H.Stub(CLIENT .. "Utils/nextBoss", {
	Of = function()
		return boss
	end,
})
local warmed: { number } = {}
local onScreen: any = nil
local canPlay = true
local storyScene = {}
function storyScene.BarShare(_: number): number
	return 0.125
end
function storyScene.RootOf()
	return roblox.CFrame.new()
end
local read: { [number]: boolean } = {}
function storyScene.Load(id)
	check(not read[id], "a scene's data is read twice")
	read[id] = true
end
function storyScene.ClearSparks() end
function storyScene.Warm(id)
	table.insert(warmed, id)
end
-- What this client has got whole: every scene, but for the ones held back here.
local isSlow = false
function storyScene.IsReady(id)
	return not isSlow and warmed[#warmed] == id
end
function storyScene.Refresh() end
local hushedFor: number? = nil
function storyScene.Hush(seconds)
	hushedFor = seconds
end
function storyScene.Play(id, options): boolean
	if onScreen or not canPlay then return false end
	check(shellAt == nil, "her shell hangs in a scene's picture")
	check(#marks == 0, "what he left lies in a scene's picture")
	onScreen = { Id = id, Options = options, Light = light }
	light = "scene"
	return true
end
function storyScene.Stop()
	if not onScreen then return end
	light = onScreen.Light
	onScreen = nil
end
H.Stub(CLIENT .. "Utils/storyScene", storyScene)

-- A giant's fall, drawn on his own body by BossController with a black of its own: it is `giant` while it plays.
local giant: any = nil
local canFall = true
local function endGiant()
	local was = giant
	if not was then return end
	giant = nil
	now.Music, now.Plate = 1, false
	was.OnEnded()
end
H.Stub(CLIENT .. "Controllers/BossController", {
	PlayEnding = function(instanceId, name, stage, onEnded): boolean
		if giant or not canFall then return false end
		giant = { Id = instanceId, Name = name, Stage = stage, At = clock, OnEnded = onEnded }
		now.Music, now.Plate = 0.5, true
		return true
	end,
})
H.Stub(CLIENT .. "Utils/giantEnding", {
	IsPlaying = function()
		return giant ~= nil
	end,
	Skip = endGiant,
	Cut = endGiant,
})

-- Its black is read where it is made, and the place's models are handed to it.
local NAME = CLIENT .. "Controllers/StoryScenesController"
H.Rewrite[NAME] = function(source: string): string
	local out, count = string.gsub(source, 'ReplicatedStorage:FindFirstChild%("Models"%)', "MODELS")
	assert(count == 1, "the models are looked for another way")
	out, count = string.gsub(out, "local black = source%(0%)", "local black = source(0); BLACK(black)", 1)
	assert(count == 1, "its black is made another way")
	return out
end
H.Env.MODELS = {
	FindFirstChild = function()
		return {
			FindFirstChild = function(_, name)
				return if name == "CrystalBones" then bones else nil
			end,
		}
	end,
}
local black: any = nil
H.Env.BLACK = function(read)
	black = read
end
local EStoryScenes = H.require("ReplicatedStorage/Types/Enums/EStoryScenes")
local StoryScenesCore = H.require("ReplicatedStorage/Shared/Core/StoryScenesCore")
local saidWords = H.require(CLIENT .. "Utils/saidWords")
local Stories = H.require(NAME)
Stories.OnStart()

-- ============================== A client's time ==============================

local function flush()
	while deferred[1] do
		table.remove(deferred, 1)()
	end
end
-- `seconds` go by, a scene on screen ending at its own second.
local function run(seconds: number)
	for _ = 1, math.round(seconds * 30) do
		clock += 1 / 30
		H.step(1 / 30)
		local on = onScreen
		if on and clock - (on.Options.StartedAt or clock) >= StoryScenesCore.Seconds(on.Id) then
			on.Options.OnEnded()
			-- Given back right after.
			if onScreen == on then storyScene.Stop() end
		end
		flush()
		-- At no moment is the match itself seen while its bodies are away.
		if not now.Crowd or hidden[body] then
			check(onScreen or giant or black() >= 1, "nothing on screen but an empty match")
		end
	end
end
local STAGE = roblox.Vector3.new(-74, 22, 2)
local function tell(id: number, instanceId: number)
	heard(id, instanceId, STAGE, 0, {})
	check(not onScreen and black() >= 1, "it began before the server's word")
	heardGo()
	flush()
end
local function isWhole(what: string, wanted: string)
	check(now.Crowd, `{what}: the crowd is gone`)
	check(not hidden[body], `{what}: a body is hidden`)
	check(not now.Plate, `{what}: the skip plate is up`)
	check(now.Music == 1, `{what}: the music is down`)
	check(light == wanted, `{what}: the light is {light}`)
	check(not Stories.IsPlaying(), `{what}: still playing`)
end
local DUSK = { Sunset = 0, OpeningScene = EStoryScenes.CrystalOpening }

-- `wanted`: the scenes whose marks lie there, the oldest first, "open" after one whose hole is.
local function areLeft(what: string, wanted: string)
	local found = {}
	for _, left in marks do
		table.insert(found, StoryScenesCore.NameOf(left.Scene) .. (if left.IsOpen then " open" else ""))
		check(left.Stage ~= nil, `{what}: {found[#found]} has no stage`)
	end
	check(table.concat(found, ", ") == wanted, `{what}: he left [{table.concat(found, ", ")}], not [{wanted}]`)
end

local function newRun(name: string, of: any)
	where = name
	run(1)
	mission = of
	MissionsController.State.IsDone = false
	MatchController.BossWayNumber, MatchController.BossWayKills = 1, 0
	table.clear(taken)
	table.clear(warmed)
	MatchController.OnMatchStarted:Fire()
	MissionsController.OnChanged:Fire()
	flush()
end
local function land()
	PodController.OnTaking:Fire()
	now.HoldBlack = false
	flush()
	now.Hud = true
end

-- ============================== Mission 4, whole ==============================

newRun("a run at dusk", DUSK)
check(light == "day", "no sun as the squad lands")
check(warmed[1] == EStoryScenes.CrystalOpening, "its opening is not fetched")
tell(EStoryScenes.CrystalOpening, 0)
check(
	onScreen and not now.Crowd and hidden[body] and not now.Hud and now.Plate and now.Music < 1,
	"the match is in the picture"
)
run(StoryScenesCore.HeldSeconds(EStoryScenes.CrystalOpening) + 0.1)
check(now.HoldBlack and not now.Hud, "no black held for the pods")
isWhole("after the opening", "day")
land()
check(black() == 0, "the black lies over the landing")
MatchController.BossWayKills = 50
MatchController.OnChanged:Fire()
check(light == "evening", "the sun does not go down on the way to him")

boss = { Boss = { EntranceScene = EStoryScenes.CrystalEntrance, EndingScene = EStoryScenes.CrystalDeath } }
MatchController.OnChanged:Fire()
check(warmed[#warmed] ~= EStoryScenes.CrystalEntrance, "his entrance is made in the landing's own frame")
run(1.6)
check(warmed[#warmed] == EStoryScenes.CrystalEntrance, "his entrance is not fetched")
tell(EStoryScenes.CrystalEntrance, 7)
check(not onScreen and black() >= 1, "it began with no rig of his")
run(0.2)
rigs[7] = {}
run(0.1)
check(
	onScreen and onScreen.Options.Boss == rigs[7] and onScreen.Options.InstanceId == 7,
	"his own rig does not play it"
)
run(18)
local rung = StoryScenesCore.Ring(EStoryScenes.CrystalEntrance)
run(rung * 0.5)
check(not onScreen and black() >= 1 and now.Music < 1, "its last sound does not ring on in the black")
run(rung * 0.5 + 0.1)
isWhole("after his entrance", "dusk")
check(now.Hud and #taken == 0, "the HUD is not back, or his body was taken")
run(1)
check(black() == 0, "the black never lifted")
run(1)
check(warmed[#warmed] == EStoryScenes.CrystalDeath, "his death is not fetched")

tell(EStoryScenes.CrystalDeath, 7)
check(taken[1] == 7, "his body was not taken")
check(onScreen.Light == "day", "the scene gives back the dusk")
run(StoryScenesCore.HeldSeconds(EStoryScenes.CrystalDeath) + 0.2)
isWhole("after his death", "day")
areLeft("dead", "CrystalOpening, CrystalEntrance")
check(#laid == 1 and laid[1].Anchored and laid[1].CanCollide == false, "his bones do not lie")
check(saidWords.IsLately("Extinct") and not saidWords.IsLately("BugSpray"), "the word was not said")
MissionsController.State.IsDone = true
MissionsController.OnChanged:Fire()
run(40)
check(light == "day" and #laid == 1, "the day or his bones did not stay")
check(not saidWords.IsLately("Extinct"), "the word is still being said")
-- Told of for a moment after his scene, his own body takes no bones away; back in his Intro, another, they are gone.
bosses[7] = boss
run(0.1)
check(#laid == 1, "his bones went with his own body")
bosses[7] = nil
MatchController.BossWayNumber, MatchController.BossWayKills = 2, 0
MatchController.OnChanged:Fire()
table.clear(warmed)
run(3)
check(#laid == 1, "his bones went before he came back")
check(#warmed == 0, "a scene that will not play again is fetched")
bosses[12] = boss
run(0.1)
check(#laid == 0, "he walks in beside his own bones")
areLeft("he is back", "CrystalOpening, CrystalEntrance")
bosses[12] = nil
run(0.1)
check(#laid == 0 and light == "day", "his second fall left bones, or took the day")

-- ============================== Mission 3, whose boss gets away ==============================

newRun("a run he gets away from", { Sunset = 0.6, OpeningScene = EStoryScenes.BrokenOpening })
boss = { Boss = { EntranceScene = EStoryScenes.BrokenEntrance, EndingScene = EStoryScenes.BrokenEnding } }
land()
local function sunAt(number: number, kills: number, wanted: number, what: string)
	MatchController.BossWayNumber, MatchController.BossWayKills = number, kills
	MatchController.OnChanged:Fire()
	check(math.abs(sun - wanted) < 1e-6, `{what}: the sun is at {sun}, not {wanted}`)
end
sunAt(1, 0, 0, "the landing")
areLeft("as the squad lands", "BrokenOpening open")
sunAt(1, 25, 0.25, "a quarter of the way")
sunAt(1, 100, 1, "the way full")
rigs[7] = {}
tell(EStoryScenes.BrokenEntrance, 7)
run(StoryScenesCore.HeldSeconds(EStoryScenes.BrokenEntrance) + 0.2)
check(sun == 1, "he is up and it is not dark")
areLeft("he is out of the sand", "BrokenOpening, BrokenEntrance")
MissionsController.State.IsDone = true
MissionsController.OnChanged:Fire()
check(sun == 1, "the four freed bring the day back")
tell(EStoryScenes.BrokenEnding, 7)
run(StoryScenesCore.HeldSeconds(EStoryScenes.BrokenEnding) + 0.2)
sunAt(1, 100, 0.6, "gone, his way still full")
areLeft("he got away", "BrokenOpening, BrokenEntrance, BrokenEnding")
sunAt(2, 0, 0.6, "the next way begun")
sunAt(2, 50, 0.8, "half the next way")
sunAt(2, 100, 1, "the next way full")
bosses[8] = boss
run(1)
sunAt(2, 100, 1, "he is up again, with no scene")
areLeft("he comes again", "BrokenOpening, BrokenEntrance, BrokenEnding")
bosses[8] = nil
sunAt(3, 0, 0.6, "gone again")
newRun("the run after it", { Sunset = 0.6, OpeningScene = EStoryScenes.BrokenOpening })
areLeft("before its squad lands", "")
tell(EStoryScenes.BrokenOpening, 0)
run(StoryScenesCore.HeldSeconds(EStoryScenes.BrokenOpening) + 0.2)
land()
areLeft("after its opening", "BrokenOpening open")
bosses[9] = {}
run(0.1)
areLeft("he comes in no scene", "BrokenOpening")
bosses[9] = nil

-- ============================== Joined in the middle ==============================

-- No opening and no pods for them: what is under way is told, and his entrance is still made ahead.
newRun("joined in the middle", { Sunset = 0, OpeningScene = EStoryScenes.CrystalOpening })
boss = { Boss = { EntranceScene = EStoryScenes.CrystalEntrance, EndingScene = EStoryScenes.CrystalDeath } }
sunAt(1, 40, 0.4, "as they come in")
run(39)
check(warmed[#warmed] ~= EStoryScenes.CrystalEntrance, "his entrance is made while pods may still come")
run(4)
check(warmed[#warmed] == EStoryScenes.CrystalEntrance, "his entrance is not made for one who joined")

-- ============================== The Spider Queen's two missions ==============================

local function kitOf(entrance: string, ending: string): any
	return { Boss = { EntranceScene = EStoryScenes[entrance], EndingScene = EStoryScenes[ending] } }
end
local CAVE = StoryScenesCore.StageOf(EStoryScenes.RedEntrance, "SpiderCave")
local function isHung(what: string, isWanted: boolean)
	check((shellAt ~= nil) == isWanted, `{what}: her shell {if isWanted then "does not hang" else "hangs"}`)
	check(not shellAt or shellAt == CAVE, `{what}: it hangs elsewhere`)
end
MatchController.MapName = "SpiderCave"

newRun("her own mission", { OpeningScene = EStoryScenes.QueenOpening })
boss = kitOf("QueenEntrance", "QueenEnding")
check(warmed[1] == EStoryScenes.QueenOpening, "its opening is not fetched")
tell(EStoryScenes.QueenOpening, 0)
run(StoryScenesCore.HeldSeconds(EStoryScenes.QueenOpening) + 0.2)
land()
run(2)
check(warmed[#warmed] == EStoryScenes.QueenEntrance, "her entrance is not fetched")
isHung("she is alive in it", false)
rigs[7] = {}
tell(EStoryScenes.QueenEntrance, 7)
run(StoryScenesCore.HeldSeconds(EStoryScenes.QueenEntrance) + 2.5)
isWhole("after her entrance", "day")
check(warmed[#warmed] == EStoryScenes.QueenEnding, "her ending is not fetched")
tell(EStoryScenes.QueenEnding, 7)
run(StoryScenesCore.HeldSeconds(EStoryScenes.QueenEnding) + 0.2)
isWhole("after her ending", "day")
check(#laid == 0, "she left bones")
-- The next one of the run comes in her Intro and falls in her Death clip: nothing is made ahead.
table.clear(warmed)
MatchController.BossWayNumber = 2
MatchController.OnChanged:Fire()
run(2)
check(#warmed == 0, "a scene that will not play is fetched")
isHung("the run going on", false)

local DRILL = { OpeningScene = EStoryScenes.RedOpening }
for _, way in { "played", "skipped", "none" } do
	newRun(`her shell, the opening {way}`, DRILL)
	boss = kitOf("RedEntrance", "RedEnding")
	isHung("before the squad lands", true)
	if way ~= "none" then
		tell(EStoryScenes.RedOpening, 0)
		isHung("under the opening", false)
		run(3)
		if way == "skipped" then CutsceneController.OnSkipped:Fire() end
		run(if way == "skipped" then 0.5 else StoryScenesCore.HeldSeconds(EStoryScenes.RedOpening) - 2.8)
		check(not onScreen, "the opening is still on")
		isHung("after the opening", true)
	end
	land()
	run(3)
	isHung("through the waves", true)
	-- The console's scenes put it back.
	tell(EStoryScenes.QueenEnding, 0)
	run(StoryScenesCore.HeldSeconds(EStoryScenes.QueenEnding) + 0.2)
	isHung("after a scene of the console's", true)
	rigs[8] = nil
	tell(EStoryScenes.RedEntrance, 8)
	isHung("as she comes, under the black", false)
	rigs[8] = {}
	bosses[8] = boss
	run(2)
	CutsceneController.OnSkipped:Fire()
	run(1)
	isWhole("her entrance skipped", "day")
	isHung("fallen", false)
	tell(EStoryScenes.RedEnding, 8)
	run(StoryScenesCore.HeldSeconds(EStoryScenes.RedEnding) + 0.2)
	bosses[8] = nil
	MatchController.OnChanged:Fire()
	isHung("dead, her way still full", false)
	MatchController.BossWayNumber = 2
	MatchController.OnChanged:Fire()
	run(1)
	isHung("on the way to the next", false)
end
newRun("her shell, the next run", DRILL)
isHung("hung again", true)
bosses[9] = boss
run(0.1)
isHung("she came with no entrance", false)
bosses[9] = nil
run(0.1)
isHung("and is gone", false)
newRun("her shell, joined on the way to the second", DRILL)
MatchController.BossWayNumber = 2
MatchController.OnChanged:Fire()
isHung("one who joined", false)
MatchController.MapName = "FossilDig"
newRun("her shell, off the cave", DRILL)
isHung("on the dig", false)
boss = kitOf("RedEntrance", "RedEnding")
land()
run(2)
check(#warmed == 0, "a scene that cannot play here is fetched")
boss = nil

-- ============================== What cuts one ==============================

newRun("the next run", DUSK)
check(#laid == 0, "the last run's bones lie in it")
check(light == "day", "no sun in the next run")
tell(EStoryScenes.CrystalOpening, 0)
run(2)
CutsceneController.OnSkipped:Fire()
run(0.1)
check(onScreen and black() > 0 and black() < 1, "the skip does not go to black")
check(hushedFor ~= nil, "what a skipped scene plays is not let go")
run(0.3)
check(not onScreen and now.HoldBlack, "skipped, and no black for the pods")
isWhole("the opening skipped", "day")
land()

tell(EStoryScenes.CrystalDeath, 9)
run(3)
CutsceneController.OnSkipped:Fire()
run(0.4)
isWhole("his death skipped", "day")
check(#laid == 1, "skipped, and no bones")
check(not saidWords.IsLately("Extinct"), "a word nobody saw was said")

newRun("the pods' word comes early", DUSK)
tell(EStoryScenes.CrystalOpening, 0)
run(8.3)
check(onScreen, "over early")
land()
check(not onScreen and black() == 0 and not now.HoldBlack, "the opening holds the landing's screen")
isWhole("the pods' word early", "day")

newRun("a new run under a scene", DUSK)
land()
tell(EStoryScenes.CrystalDeath, 9)
run(2)
MatchController.OnMatchStarted:Fire()
flush()
check(#laid == 0, "bones of the run before")
isWhole("started over", "day")

newRun("played again after a wipe", DUSK)
land()
boss = { Boss = { EntranceScene = EStoryScenes.CrystalEntrance, EndingScene = EStoryScenes.CrystalDeath } }
run(1.6)
check(warmed[#warmed] == EStoryScenes.CrystalEntrance, "his entrance is not made")
MatchController.IsEnded = true
MatchController.OnChanged:Fire()
check(warmed[#warmed] == EStoryScenes.CrystalOpening, "the next run's opening is not made under the results")
MatchController.IsEnded = false
MatchController.OnChanged:Fire()
check(warmed[#warmed] == EStoryScenes.CrystalOpening, "the opening is dropped as the run it is for begins")
MatchController.OnMatchStarted:Fire()
flush()
tell(EStoryScenes.CrystalOpening, 0)
run(8.5)
land()

newRun("revived after a wipe", DUSK)
land()
run(1.6)
MatchController.IsEnded = true
MatchController.OnChanged:Fire()
MatchController.IsEnded = false
MatchController.OnChanged:Fire()
run(1.6)
check(warmed[#warmed] == EStoryScenes.CrystalEntrance, "revived, his entrance is not made again")
boss = nil

newRun("a scene that cannot be drawn", DUSK)
land()
canPlay = false
tell(EStoryScenes.CrystalDeath, 9)
canPlay = true
check(#taken == 0, "his body was taken for no scene, so his fall is not seen")
check(#laid == 0, "bones of a death not seen")
isWhole("not drawn", "day")
run(1)
check(black() == 0 and now.Hud, "the screen is not given back")

-- What the server is told, and a wait for somebody else's client.
local function send(id: number, instanceId: number)
	heard(id, instanceId, STAGE, 0, {})
	flush()
end
newRun("told once it is ready", DUSK)
table.clear(saidReady)
land()
boss = { Boss = { EntranceScene = EStoryScenes.CrystalEntrance, EndingScene = EStoryScenes.CrystalDeath } }
isSlow = true
run(2)
check(#saidReady == 0, "said ready before it was")
isSlow = false
run(1)
check(#saidReady == 1 and saidReady[1] == EStoryScenes.CrystalEntrance, "ready, and not said once")
rigs[7] = {}
send(EStoryScenes.CrystalEntrance, 7)
run(3)
check(not onScreen and black() >= 1 and not now.Hud, "the wait is not black")
heardGo()
check(onScreen and math.abs(onScreen.Options.StartedAt - clock) < 0.01, "its clock runs from before the word")
run(18.2)
run(2)
check(saidReady[#saidReady] == EStoryScenes.CrystalDeath, "his ending is not said ready")
send(EStoryScenes.CrystalDeath, 7)
run(1)
CutsceneController.OnSkipped:Fire()
run(0.1)
isWhole("skipped as it waited", "day")
check(#taken == 0, "his body was taken for no scene")
run(1)
check(black() == 0 and now.Hud, "skipped as it waited, the screen is not given back")
heardGo()
check(not onScreen, "a late word starts a scene that is over")

newRun("a word that never comes", DUSK)
land()
send(EStoryScenes.CrystalEntrance, 7)
run(StoryScenesCore.READY_SECONDS + 2)
check(black() >= 1, "let go of too early")
run(4)
check(black() == 0 and now.Hud and not Stories.IsPlaying(), "black for good")

newRun("one nobody foresaw", DUSK)
land()
boss = nil
run(1.6)
table.clear(saidReady)
send(EStoryScenes.BrokenEnding, 0)
run(0.1)
check(warmed[#warmed] == EStoryScenes.BrokenEnding and saidReady[1] == EStoryScenes.BrokenEnding, "it is not made")
heardGo()
run(StoryScenesCore.HeldSeconds(EStoryScenes.BrokenEnding) + 1)
isWhole("one nobody foresaw", "day")
table.clear(rigs)

newRun("the console's", nil)
land()
for name, id in EStoryScenes do
	if StoryScenesCore.GiantFall(id) then continue end
	tell(id, 0)
	run(StoryScenesCore.HeldSeconds(id) + 1)
	isWhole(name, "day")
	check(now.Hud and not now.HoldBlack and black() == 0, `{name}: the screen is not given back`)
end
check(#laid == 0 and #taken == 0, "the console's death left bones")

newRun("one over another", DUSK)
land()
tell(EStoryScenes.CrystalEntrance, 7)
run(1)
tell(EStoryScenes.CrystalDeath, 7)
check(onScreen and onScreen.Id == EStoryScenes.CrystalDeath and not now.Crowd, "the second does not play")
run(StoryScenesCore.HeldSeconds(EStoryScenes.CrystalDeath) + 0.2)
isWhole("both over", "day")

-- ============================== A giant's fall ==============================

newRun("a giant falls", nil)
canPlay = true
local function giantFalls(id: number)
	heard(id, 31, STAGE, 0, {})
	heardGo()
	flush()
end
for name, id in EStoryScenes :: { [string]: number } do
	local fallOf = StoryScenesCore.GiantFall(id)
	if not fallOf then continue end
	where = name
	local ready = #saidReady
	giantFalls(id)
	check(giant and giant.Name == fallOf and giant.Id == 31, "his fall does not begin")
	check(#saidReady == ready and onScreen == nil, "a scene is made or waited for")
	check(not now.Crowd and not now.Hud and Stories.IsPlaying(), "the match is in the picture")
	check(not hidden[body], "the squad is hidden from it")
	check(black() == 0, "it plays under a black")
	run(5)
	check(giant ~= nil, "it is over by itself")
	endGiant()
	check(black() >= 1, "the match is seen before the black")
	flush()
	run(2)
	isWhole("run out", "day")
	check(now.Hud and black() == 0, "the HUD or the black stays")

	giantFalls(id)
	run(1)
	CutsceneController.OnSkipped:Fire()
	flush()
	check(giant == nil, "a skip leaves him falling")
	run(2)
	isWhole("skipped", "day")

	giantFalls(id)
	run(1)
	MatchController.OnMatchStarted:Fire()
	flush()
	run(2)
	isWhole("a new run under it", "day")

	-- Not drawn here (just come in): the match as it is, held.
	canFall = false
	giantFalls(id)
	run(1)
	isWhole("with no body here", "day")
	check(now.Hud and black() == 0, "with no body here the HUD is gone")
	canFall = true
end

print(`{checks} checks, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
