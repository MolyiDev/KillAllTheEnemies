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

print("GET IT pointed at")
local now = 0
local isGiftDown, isPicking = false, false
local lights = { Lit = 0, Left = 0, Pressed = 0, On = "" }
local daily = { IsBuilt = true, IsUp = false, IsClaimable = false, Shown = 0, Opened = 0 }
local guide = { Pressed = signal(), Allowed = nil :: string?, IsOn = false }
local isCovered = false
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
-- The HUD's PLAY, and the daily page's cards, each a button in the piece named for its day.
local function screenWith(names: { string }, piece: string?): any
	local screen: any = { Enabled = true }
	local buttons = {}
	for index, name in names do
		buttons[index] = {
			Name = piece or name,
			Visible = true,
			Parent = screen,
			AbsoluteSize = { X = 200 },
			IsA = button.IsA,
			FindFirstAncestor = function(_, asked: string)
				return if asked == name then { Name = name } else nil
			end,
			Day = name,
		}
	end
	screen.GetDescendants = function()
		return buttons
	end
	screen.IsA = gui.IsA
	return screen
end
local hudGui = screenWith({ "WEAPONS", "PLAY" })
local dailyGui = screenWith({ "Day1", "Day2", "Day3" }, "Card")
H.StubService("Players", {
	LocalPlayer = {
		WaitForChild = function()
			return {
				FindFirstChild = function(_, name: string)
					return if name == "LobbyEntering"
						then gui
						elseif name == "Daily" then dailyGui
						elseif name == "Lobby" then hudGui
						else nil
				end,
			}
		end,
	},
})
local Lesson = load(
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
					return isResults or isCovered
				end,
				CurrentPad = function()
					return 0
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
			LeadTo = function() end,
			IsLed = function()
				return true
			end,
			IsGiftDown = function()
				return isGiftDown
			end,
			IsGiftTaken = function()
				return false
			end,
			IsPicking = function()
				return isPicking
			end,
		},
		HeldPictures = {
			Hold = function()
				return {}
			end,
			LetGo = function() end,
		},
		Spotlight = {
			New = function()
				return standing({
					Focus = function(target)
						lights.Lit += 1
						lights.On = target.Day or target.Name
					end,
					Leave = function()
						lights.Left += 1
					end,
					Press = function()
						lights.Pressed += 1
					end,
				})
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
			Over = function(_, target)
				local arrow = { At = now, Target = target, GoneAt = nil :: number? }
				table.insert(arrows, arrow)
				return function()
					arrow.GoneAt = now
				end
			end,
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
					Destroy = function() end,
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
			OnPressed = guide.Pressed,
			OpenedAt = function()
				return 0
			end,
			IsOn = function()
				return guide.IsOn
			end,
			Begin = function()
				guide.IsOn = true
			end,
			End = function()
				guide.IsOn = false
			end,
			Allow = function(press: string?)
				guide.Allowed = press
			end,
		}),
		DailyRewardsCore = { WEEK = 7 },
		DailyRewardsController = {
			IsClaimable = function()
				return daily.IsClaimable
			end,
			ClaimsShown = function()
				return daily.Shown
			end,
			Day = function()
				return 1
			end,
		},
		DailyController = {
			IsOpen = function()
				return daily.IsUp
			end,
			Prepare = function()
				return daily.IsBuilt
			end,
			Open = function()
				daily.IsUp = true
				daily.Opened += 1
			end,
			Close = function()
				daily.IsUp = false
			end,
		},
		frameLabel = function(_, fn)
			return fn
		end,
	},
	{ "advance" }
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

local function wait(seconds: number)
	run(seconds, function()
		return false
	end)
end

toldStep(1)
wait(3)
check(#arrows == 0 and lights.Lit == 0, "not before the gun has landed, however long its picture takes")
isGiftDown = true
wait(0.7)
check(#arrows == 0 and lights.Lit == 0, "not over its landing")
wait(0.5)
check(lights.Lit == 1 and #arrows == 1 and arrows[1].Target == button, "then lit in the dark, an arrow by it")
isPicking = true
wait(0.1)
check(lights.Left == 1, "the dark goes as they open the photo")
isPicking = false
wait(30)
check(lights.Lit == 1 and lights.Left == 1, "dark once, and never again")
check(#arrows == 1 and arrows[1].GoneAt == nil and shields == 0, "one arrow, and GOOBER waits however long they read")
local wentAt = run(0.5, function()
	return true
end)
check(arrows[1].GoneAt == wentAt, "gone as GET IT is pressed")
check(shields == 0, "the lobby seen for a moment")
run(1, function()
	return false
end)
check(shields == 1 and lines == 1 and #arrows == 1, "then GOOBER's part starts")

-- ============================== The day's reward, and PLAY

print("The day's reward before PLAY")
-- Both gifts had: what comes next as the server says so.
local function giftsHad(isClaimable: boolean, isBuilt: boolean)
	daily.IsClaimable, daily.IsBuilt, daily.Opened, daily.IsUp = isClaimable, isBuilt, 0, false
	lights.On, isCovered = "", false
	toldStep(0)
	Lesson.Probe.advance()
end
giftsHad(true, true)
wait(0.5)
check(daily.IsUp, "its page is opened for them")
wait(1)
check(lights.On == "Day1" and guide.Allowed == "Claim", "today's card lit, and nothing else to press")
wait(20)
check(daily.IsUp and lights.On == "Day1", "waited for as long as they take")
guide.Pressed:Fire("Claim")
wait(3)
check(guide.Allowed == nil, "pressed: not asked for again while the server answers")
wait(1)
check(guide.Allowed == "Claim", "and asked for again when no answer comes")
guide.Pressed:Fire("Claim")
daily.IsClaimable = false
wait(1)
check(daily.IsUp, "claimed, its Gems still flying")
daily.Shown += 1
wait(0.6)
check(lights.On == "Day2", "then tomorrow's is lit")
wait(3)
check(not daily.IsUp and lights.On == "Day2", "and the page goes by itself")
wait(1.4)
check(lights.On == "PLAY" and guide.Allowed == "Play" and guide.IsOn, "PLAY lit, and nothing else to press")
local before = #arrows
wait(1.8)
check(not guide.IsOn and #arrows == before + 1, "then the lobby is theirs, an arrow over PLAY")
wait(60)
check(arrows[#arrows].GoneAt == nil, "which stays while they stand there")
isCovered = true
wait(0.1)
check(arrows[#arrows].GoneAt ~= nil, "and goes as they open something")

isCovered = false
toldStep(1)
wait(3)
giftsHad(false, true)
wait(1.4)
check(daily.Opened == 0 and lights.On == "PLAY", "today's had already: straight to PLAY")
isCovered = true
wait(0.1)
check(not guide.IsOn, "PLAY pressed in the dark: nothing of it stays")

isCovered = false
toldStep(1)
wait(3)
giftsHad(true, false)
wait(7)
check(daily.Opened == 0 and lights.On == "", "a page not built yet is waited for")
wait(3)
check(daily.Opened == 0 and lights.On == "PLAY", "and given up on: PLAY all the same")
isCovered = true
wait(0.1)

isCovered = false
toldStep(1)
wait(3)
giftsHad(true, true)
wait(2)
guide.Pressed:Fire("Claim")
daily.IsClaimable = false
wait(12.5)
check(not daily.IsUp and lights.On ~= "Day1", "a claim whose showing never ends lets them go")

isCovered = true
wait(0.1)
toldStep(0)
wait(1)
isCovered, daily.IsUp = false, true
toldStep(1)
check(not daily.IsUp and guide.IsOn, "his part told of late: the rewards that had opened make way")

print(`\n{checks} checks, {failed} failed`)
if failed > 0 then process.exit(1) end
