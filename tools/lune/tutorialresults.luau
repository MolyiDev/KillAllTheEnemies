-- The tutorial's run on the lobby's results, on the real modules with what they call stood in for: what MatchService
-- writes as the story ends (and that no record, Gem or Xp comes of it), that the Starter Pack's clock passes over it, when
-- its badge comes in and whether with its price or its time, and when LobbyTutorialController points at the results' LOBBY
-- and starts GOOBER's part.
--   lune run tools/lune/tutorialresults.luau "$PWD"
local fs = require("@lune/fs")
local process = require("@lune/process")
local ROOT = process.args[1]
local H = require("./harness")(ROOT)

local checks, failed = 0, 0
local function check(isRight: any, what: string)
	checks += 1
	if not isRight then
		failed += 1
	end
	print(`  {if isRight then "ok  " else "FAIL"} {what}`)
end

-- Stands for whatever a module reaches and this check does not look at: read, called or connected to, it is itself.
local anything: any = {}
setmetatable(anything, {
	__index = function()
		return anything
	end,
	__call = function()
		return anything
	end,
	__iter = function()
		return next, {}
	end,
})

-- `fields` as they are, and `anything` for the rest.
local function standing(fields: { [string]: any }): any
	return setmetatable(fields, getmetatable(anything))
end

local function signal()
	local listeners = {}
	return {
		Connect = function(_, fn)
			table.insert(listeners, fn)
			return { Disconnect = function() end }
		end,
		Fire = function(_, ...)
			for _, fn in listeners do
				fn(...)
			end
		end,
	}
end

-- `path` (its file `file`) loaded with every module it requires stood in for, but those in `given` (by the last name of
-- its path); `exports` are locals of its main chunk handed out as Module.Probe.
local function load(path: string, file: string, name: string, given: { [string]: any }, exports: { string }): any
	local source = fs.readFile(`{ROOT}/{file}`)
	local ends = `return Ignis.Register({name})`
	assert(string.find(source, ends, 1, true), `{file} no longer ends in {ends}`)
	H.Replace(path, `{ROOT}/{file}`)
	H.Rewrite[path] = function(text: string): string
		-- One too long for its line is broken after the equals sign.
		text = string.gsub(text, "=%s+require%(([^\n]-)%)\n", function(at: string)
			local last = string.match(at, "([%w_]+)$") :: string
			return if last == "Ignis" then `= require({at})\n` else `= Given.{last}\n`
		end)
		local fields = {}
		for _, export in exports do
			table.insert(fields, `{export} = {export}`)
		end
		local at = string.find(text, ends, 1, true) :: number
		return `{string.sub(text, 1, at - 1)}{name}.Probe = \{ {table.concat(fields, ", ")} \}\n{string.sub(text, at)}`
	end
	H.Env.Given = setmetatable(given, {
		__index = function()
			return anything
		end,
	})
	return H.require(path)
end

local player: any = { UserId = 7, Name = "Kid", Parent = true }
H.StubService("Players", {
	GetPlayers = function()
		return { player }
	end,
	LocalPlayer = anything,
	PlayerAdded = signal(),
	PlayerRemoving = signal(),
})
for _, name in { "DataStoreService", "MessagingService", "MarketplaceService", "TeleportService" } do
	H.StubService(name, anything)
end
H.StubService("RunService", {
	Heartbeat = signal(),
	IsStudio = function()
		return false
	end,
})

-- ============================== The save

print("The run written as the story ends")
local profile: any = { Gems = 40, Xp = 3, Level = 1, Records = {}, Equipment = {} }
local Database = standing({
	Get = function()
		return profile
	end,
	Update = function(_, mutate)
		return mutate(profile)
	end,
})
local unsavedRun = { IsOn = true }
local Economy = load(
	"ServerScriptService/Server/Services/EconomyService",
	"src/Game/Server/Services/EconomyService.luau",
	"EconomyService",
	{ DatabaseService = Database, unsavedRun = unsavedRun },
	{}
)
Economy.AddGold(player, 300, "Kill")
Economy.TrySpendGold(player, 250, "Gun")
Economy.AddGold(player, 259, "Kill")
check(
	Economy.GetGold(player) == 309 and Economy.GetRunGold(player) == 559,
	"the Gold is all that was earned, not what is left"
)

local Tutorial = standing({ OnFinished = signal(), IsOn = false })
local Match = load(
	"ServerScriptService/Server/Services/MatchService",
	"src/Game/Server/Services/MatchService.luau",
	"MatchService",
	{
		DatabaseService = Database,
		EconomyService = Economy,
		TutorialService = Tutorial,
		unsavedRun = unsavedRun,
		TimeCore = { GameClock = 262.7 },
		AbilityService = standing({
			GetClass = function()
				return { Id = 1 }
			end,
		}),
		EquipmentCore = standing({ PackDress = function() end }),
		RoundService = standing({ RecordKey = "FossilDig:Solo", Round = 1 }),
	},
	{ "runs", "scores", "saveRun" }
)
Match.Probe.runs[player] = { LevelBefore = 1, XpBefore = 3 }
Match.Probe.scores[player] = { Kills = 34 }

Match.State = Match.EMatchState.Running
Match.Probe.saveRun(player, 1, 100)
check(profile.LastMatch == nil, "nothing for one who leaves half way")

-- As TutorialService's finish does: off first, then told.
unsavedRun.IsOn = false
Tutorial.OnFinished:Fire()
local record = profile.LastMatch
check(record ~= nil, "written once the story is over")
if record then
	check(record.Kills == 34 and record.SquadKills == 34 and record.Seconds == 262, "its kills and its time")
	check(record.TutorialGold == 559, "marked the tutorial's, with its Gold")
	check(#record.Squad == 1 and record.Squad[1].Name == "Kid" and record.Squad[1].Kills == 34, "the player in it")
	check(record.Gems == 0 and record.XpWaves == 0 and record.XpBosses == 0, "no Gems or Xp shown")
end
check(next(profile.Records) == nil and profile.Stats == nil, "no record and no trophy")
check(profile.Gems == 40 and profile.Xp == 3, "nothing paid")
check(Match.State == Match.EMatchState.Returning, "and they are sent to the lobby")

-- ============================== The Starter Pack

print("The Starter Pack's clock")
H.PlaceId = 1
local Shop = load(
	"ServerScriptService/GlobalServer/Services/ShopService",
	"src/Global/Server/Services/ShopService.luau",
	"ShopService",
	{ DatabaseService = Database, ShopCore = standing({ STARTER_SECONDS = 100 }) },
	{ "startStarterClock" }
)
Shop.Probe.startStarterClock(player)
check(profile.StarterEndsAt == nil, "not started by the tutorial")
profile.LastMatch = { Wave = 3 }
Shop.Probe.startStarterClock(player)
check(profile.StarterEndsAt ~= nil, "started by the first match")

print("The Starter Pack's badge")
H.StubService("Workspace", {
	GetServerTimeNow = function()
		return os.time()
	end,
})
-- A visit to the lobby, stepped by hand: `shop` is what ShopController answers, `lobby` what covers it.
local function visit(shop: { [string]: any }, lobby: { [string]: any })
	local clock = 100
	local function source(value: any): any
		return function(...)
			if select("#", ...) > 0 then value = ... end
			return value
		end
	end
	local sounds: { boolean } = {}
	local function no()
		return false
	end
	-- A copy with a state of its own each visit.
	H.Forget()
	local Pack = load(
		"StarterPlayer/StarterPlayerScripts/Client/Controllers/StarterPackController",
		"src/Lobby/Client/Controllers/StarterPackController/init.luau",
		"StarterPackController",
		{
			vide = standing({ source = source }),
			ShopCore = {
				STARTER = "StarterPack",
				ByName = { StarterPack = {}, LichBundle = {} },
				Saving = function()
					return 0.5
				end,
			},
			ShopController = {
				StarterEndsAt = function()
					return shop.EndsAt
				end,
				BundleOfDay = function()
					return shop.Bundle
				end,
				IsOffering = function()
					return true
				end,
				PriceOf = function()
					return 99
				end,
				HasReceipt = no,
				IsPopupUp = no,
			},
			LoadingGate = { IsLifted = true },
			LobbyController = standing({
				EnteredAt = function()
					return 0
				end,
				IsCovered = function()
					return lobby.IsCovered
				end,
				RightCardTop = function()
					return nil
				end,
			}),
			lobbyGuide = {
				IsTalking = function()
					return lobby.IsTalking
				end,
			},
			LobbyEnteringController = { IsOpen = no },
			TitleToastController = { IsShowing = no },
			EmoteToastController = { IsShowing = no },
			TrialsController = { IsShowing = no },
			RangeController = { IsInside = no },
			GraphicsQualityController = {
				LOW = 1,
				Tier = function()
					return 1
				end,
			},
			UiClock = {
				Now = function()
					return clock
				end,
				Motion = function()
					return function() end
				end,
			},
			uiSounds = {
				NewScore = function()
					return anything
				end,
			},
			Timer = { LAST_SECONDS = 10 },
			Looks = { StarterPack = {}, LichBundle = {} },
			Badge = standing({
				ARRIVE_SECONDS = 2.8,
				END_SECONDS = 1.4,
				CALL_SECONDS = 1.3,
				LEAST_SAVING = 5,
				AddArrival = function(_, _, _, _, hasPrice: boolean)
					table.insert(sounds, hasPrice)
				end,
			}),
		},
		{ "step", "state" }
	)
	return {
		Run = function(seconds: number)
			for _ = 1, math.ceil(seconds * 30) do
				clock += 1 / 30
				Pack.Probe.step()
			end
		end,
		IsUp = Pack.IsStanding,
		-- "price", or "time".
		Under = function(): string
			return if Pack.Probe.state.Robux then "price" else "time"
		end,
		Sounds = sounds,
	}
end

local farAway = os.time() + 432000
-- EndsAt as ShopController.StarterEndsAt has it: nil while the pack is not offered, 0 with no clock.
local shop: any = {}
local lobby: any = { IsCovered = false, IsTalking = false }
local badge = visit(shop, lobby)
badge.Run(10)
check(not badge.IsUp(), "never before the server has said what they hold")
shop.EndsAt, lobby.IsCovered = 0, true
badge.Run(10)
check(not badge.IsUp(), "not while GOOBER's part or a screen covers the lobby")
lobby.IsCovered, lobby.IsTalking = false, true
badge.Run(10)
check(not badge.IsUp(), "nor beside his last line")
lobby.IsTalking = false
badge.Run(2)
check(not badge.IsUp(), "the lobby clear a moment first")
badge.Run(1)
check(badge.IsUp() and badge.Under() == "price", "then in, with its price: no match played yet")
check(#badge.Sounds == 1 and badge.Sounds[1] == true, "heard once, as a price")
badge.Run(60)
check(badge.IsUp() and #badge.Sounds == 1, "and it stays")
shop.EndsAt, shop.Bundle = nil, "LichBundle"
badge.Run(30)
check(not badge.IsUp() and #badge.Sounds == 1, "bought: gone, and nothing takes its place this visit")

shop = { EndsAt = farAway }
badge = visit(shop, lobby)
badge.Run(4)
check(badge.IsUp() and badge.Under() == "time" and badge.Sounds[1] == false, "after the first match, with its time")
shop.EndsAt = 0
badge.Run(4)
check(badge.IsUp() and badge.Under() == "price", "its clock cleared by the console: in again with its price")
shop.EndsAt = farAway
badge.Run(4)
check(badge.IsUp() and badge.Under() == "time", "and set again, with its time")

badge = visit({ Bundle = "LichBundle" }, lobby)
badge.Run(4)
check(badge.IsUp() and badge.Under() == "price", "the pack behind them: the day's bundle, with its price")

-- ============================== The arrow by LOBBY

print("LOBBY pointed at")
local now = 0
local isResults, isLifted = true, true
local toldStep: any = nil
local arrows: { any } = {}
local shields, lines = 0, 0
local steps = signal()
H.StubService("RunService", { Heartbeat = steps })
local button = {
	Name = "Lobby",
	Visible = true,
	AbsoluteSize = { X = 399 },
	IsA = function(_, class: string)
		return class == "GuiButton" or class == "GuiObject"
	end,
}
local gui: any = {
	Enabled = true,
	GetDescendants = function()
		return { button }
	end,
	IsA = function()
		return false
	end,
}
(button :: any).Parent = gui
H.StubService("Players", {
	LocalPlayer = {
		WaitForChild = function()
			return {
				FindFirstChild = function(_, name: string)
					return if name == "LobbyEntering" then gui else nil
				end,
			}
		end,
	},
})
load(
	"StarterPlayer/StarterPlayerScripts/Client/Controllers/LobbyTutorialController",
	"src/Lobby/Client/Controllers/LobbyTutorialController/init.luau",
	"LobbyTutorialController",
	{
		LobbyTutorialCore = {
			ESteps = { None = 0, Sent = 9, Weapon = 1, Ability = 2 },
			ESeen = standing({}),
			GUN = standing({}),
			CLASS = standing({}),
		},
		NetworkMeta = {
			Server = {
				Lobby = {
					TutorialStep = {
						On = function(fn)
							toldStep = fn
						end,
					},
				},
			},
			Client = anything,
		},
		LobbyController = standing({
			State = standing({
				IsCovered = function()
					return isResults
				end,
				EnteredAt = function()
					return 0
				end,
			}),
		}),
		LobbyEnteringController = {
			IsOpen = function()
				return isResults
			end,
		},
		WeaponsController = standing({
			IsOpen = function()
				return false
			end,
		}),
		LoadingGate = {
			IsLifted = isLifted,
			OnLifted = function(fn)
				fn()
			end,
		},
		UiClock = {
			Now = function()
				return now
			end,
		},
		Arrow = {
			Beside = function(_, target)
				local arrow = { At = now, Target = target, GoneAt = nil :: number? }
				table.insert(arrows, arrow)
				return function()
					arrow.GoneAt = now
				end
			end,
		},
		-- GOOBER's first line is as far as this goes.
		Line = {
			New = function()
				return standing({
					Say = function()
						lines += 1
					end,
				})
			end,
		},
		Shield = {
			New = function()
				shields += 1
				return anything
			end,
		},
		lobbyGuide = standing({
			OnPressed = signal(),
			OpenedAt = function()
				return 0
			end,
		}),
		frameLabel = function(_, fn)
			return fn
		end,
	},
	{}
)
-- `isPressed` is asked every frame; returns when the results went.
local function run(seconds: number, isPressed: () -> boolean): number?
	local wentAt: number? = nil
	local ends = now + seconds
	while now < ends do
		now += 1 / 30
		if isResults and isPressed() then
			isResults = false
			wentAt = now
		end
		steps:Fire(1 / 30)
	end

	return wentAt
end

toldStep(1)
run(4.5, function()
	return false
end)
check(#arrows == 0, "not while the numbers are still being read (4.5 s)")
run(1, function()
	return false
end)
check(#arrows == 1 and arrows[1].Target == button, "an arrow by LOBBY after it")
run(30, function()
	return false
end)
check(#arrows == 1 and arrows[1].GoneAt == nil and shields == 0, "one arrow, and GOOBER waits however long they read")
local wentAt = run(0.5, function()
	return true
end)
check(arrows[1].GoneAt == wentAt, "gone as LOBBY is pressed")
check(shields == 0, "the lobby seen for a moment")
run(1, function()
	return false
end)
check(shields == 1 and lines == 1 and #arrows == 1, "then GOOBER's part starts")

print(`\n{checks} checks, {failed} failed`)
if failed > 0 then process.exit(1) end
