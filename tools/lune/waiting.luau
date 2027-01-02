-- What orders and achievements pay, from finishing one to having it (GlobalServer/Utils/waitingPrizes): the real
-- services that count, finish and pay (OrderProgressService, OrdersService, AchievementsService,
-- AchievementsBoardService, prizes) and the real ORDERS screen's controllers, a slow network between them and a save
-- that is only written now and then. Players finish, open, turn tabs, shut, leave halfway, come back, lose their server
-- before a save, are left with a save that takes no writes, get theirs on the next day's board, send the look by hand,
-- and get their save from before there was a wait. In any order of it:
--   every prize finished in the save is either waiting or had, never both, never neither, never twice;
--   nobody has one (nor the title an achievement gives) before looking at its tab, and a look gets what that tab holds;
--   the counter and the plate never show more than is had, never go down, and end on what is had;
--   ORDERS wears its "!" while anything waits, and not once nothing does.
--   tools/lune/waiting.sh                                     1,000 players, ten ranges side by side
--   lune run tools/lune/waiting.luau "$PWD" [first] [last]    players first to last; one alone runs in seconds
-- Run after changing how an order or an achievement finishes or pays, or what ORDERS holds back from the HUD.
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local ROOT = process.args[1] or process.cwd
-- Each player is its own game (its own seed, clock and day), so any one of them runs alone just as it does in a range.
local FROM = tonumber(process.args[2]) or 1
local TO = tonumber(process.args[3]) or if process.args[2] then FROM else 100
local H = require("./harness")(ROOT)
local LOBBY = `{ROOT}/src/Lobby`

local failures, checks = 0, 0
local function check(isRight: boolean, what: string)
	checks += 1
	if isRight then return end
	failures += 1
	if failures <= 15 then print("  WRONG ", what) end
end

local function deepClone(value: any): any
	if type(value) ~= "table" then return value end
	local copy = {}
	for key, inner in value do
		copy[key] = deepClone(inner)
	end
	return copy
end

local function deepEqual(a: any, b: any): boolean
	if a == b then return true end
	if type(a) ~= "table" or type(b) ~= "table" then return false end
	for key, value in a do
		if not deepEqual(value, b[key]) then return false end
	end
	for key in b do
		if a[key] == nil then return false end
	end
	return true
end

local function deepFreeze(value: any): any
	if type(value) ~= "table" or table.isfrozen(value) then return value end
	for _, inner in value do
		deepFreeze(inner)
	end
	return table.freeze(value)
end

-- ============================== Stand-ins

local clock = 1000
-- A Wednesday, midday.
local FIRST_DAY = 20813 * 86400 + 43200
local day = FIRST_DAY
local dayFrom = clock
H.Os = setmetatable({
	clock = function()
		return clock
	end,
	time = function()
		return day + math.floor(clock - dayFrom)
	end,
}, { __index = os })
H.Env.tick = function()
	return clock
end
-- What a service asked for later, the last of it: OrdersService's is the new day's boards.
local later: any = nil
H.Task = setmetatable({
	delay = function(_, fn)
		later = fn
	end,
}, { __index = require("@lune/task") })

local anything: any = setmetatable({}, {
	__index = function(self)
		return self
	end,
	__call = function(self)
		return self
	end,
	__add = function()
		return 0
	end,
	__sub = function()
		return 0
	end,
	__mul = function()
		return 0
	end,
	__div = function()
		return 0
	end,
	__unm = function()
		return 0
	end,
})
local function noop() end
local vide = {
	source = function(value: any)
		return function(...)
			if select("#", ...) > 0 then value = ... end
			return value
		end
	end,
	create = anything,
	effect = noop,
	derive = function(fn)
		return fn
	end,
	batch = function(fn)
		fn()
	end,
	untrack = function(fn)
		return fn()
	end,
}

local GLOBAL = "ReplicatedStorage/GlobalShared/Core/"
local CONTROLLERS = "StarterPlayer/StarterPlayerScripts/Client/Controllers/"
local CLIENT = "StarterPlayer/StarterPlayerScripts/GlobalClient/"
local RUNNING = "Players/LocalPlayer/PlayerScripts/GlobalClient/Controllers/"
local SERVER = "ServerScriptService/GlobalServer/"

-- One wire each way, everything on it in order and LAG late. A listener is by the network and the event it is on.
local LAG = 0.12
local listeners: { [string]: any } = {}
local wires: { { At: number, Key: string, Args: { any } } } = {}
local function network(side: string, isServer: boolean)
	return setmetatable({}, {
		__index = function(_, name)
			return setmetatable({}, {
				__index = function(_, event)
					local key = `{side}.{name}.{event}`
					return {
						On = function(fn)
							listeners[key] = fn
						end,
						Fire = function(...)
							local args = { ... }
							-- The server names who it is to; what comes from a client is handed its sender.
							if isServer then table.remove(args, 1) end
							table.insert(wires, { At = clock + LAG, Key = key, Args = deepClone(args) })
						end,
					}
				end,
			})
		end,
	})
end

-- What each payout throws lands in SLICES from FIRST seconds on (GemPayout); a new burst hands the old one's over.
local FIRST, EVERY, SLICES = 0.8, 0.1, 6
local bursts = 0
local GemPayout = {
	Build = function()
		local land, at, amount, given = nil, 0, 0, 0
		return {
			Layer = {},
			Burst = function(_, total, now, onLand)
				bursts += 1
				if land then land(0) end
				land, at, amount, given = onLand, now, total, 0
			end,
			Step = function(now)
				if not land then return false end
				local due = math.clamp(math.floor((now - at - FIRST) / EVERY) + 1, 0, SLICES)
				if due <= given then return true end
				given = due
				local tell = land
				if due == SLICES then land = nil end
				tell(if due == SLICES then 0 else amount - math.floor(amount * due / SLICES))
				return land ~= nil
			end,
		}
	end,
}

-- The save: `profile` as this server holds it, `saved` as last written.
local player: any = { UserId = 7, Name = "P", Parent = {} }
local profile: any
local saved: any
local isTakingWrites = true
local sources: { [string]: number } = {}
local changed = {
	Listeners = {},
}
function changed.Connect(_, fn)
	table.insert(changed.Listeners, fn)
end
-- As the real one: the save is frozen, and what a write left as it was is the same table after it.
local DatabaseService = { OnProfileChanged = changed, DeepClone = deepClone, Copies = 0 }
function DatabaseService.Get()
	return if player.Parent then profile else nil
end
function DatabaseService.Update(_, mutate)
	if not isTakingWrites then return false end
	DatabaseService.Copies += 1
	local draft = deepClone(profile)
	if mutate(draft) == false then return false end
	local old = profile
	for key, value in draft do
		if deepEqual(value, old[key]) then draft[key] = old[key] end
	end
	profile = deepFreeze(draft)
	for _, fn in changed.Listeners do
		fn(player, draft, old)
	end
	return true
end

-- The client's copy of the balance (ProfileController), told as the server's changes.
local ProfileController = { Gems = 0, Level = 1, Xp = 0, IsLoaded = true }
-- Orders on or off, as the server has it and as the client has been told.
local isSwitchedOn, isClientOn = true, true
local switchObservers: { () -> () } = {}

local function load()
	H.Forget()
	table.clear(listeners)
	table.clear(wires)
	table.clear(changed.Listeners)
	H.PlaceId = 0
	H.StubService("Players", {
		GetPlayers = function()
			return if player.Parent then { player } else {}
		end,
		LocalPlayer = {
			PlayerScripts = {
				GlobalClient = {
					Controllers = setmetatable({}, {
						__index = function(_, name)
							return { __path = RUNNING .. name }
						end,
					}),
				},
			},
			WaitForChild = function()
				return anything
			end,
		},
	})

	-- The server's.
	H.Stub(SERVER .. "NetworkMeta", { Server = network("Server", true), Client = network("Client", false) })
	H.Stub(SERVER .. "Services/DatabaseService", DatabaseService)
	H.Stub(SERVER .. "Services/AnalyticsEventsService", {
		SetSource = function(_, source)
			sources[source] = (sources[source] or 0) + 1
		end,
		LogAchievement = noop,
		LogOrder = noop,
	})
	H.Stub(SERVER .. "Services/BadgesService", { Award = noop, ReadSharesAsync = noop })
	H.Stub(SERVER .. "Services/EquipmentService", {
		GiveCosmetic = function(draft, name)
			draft.Given[name] = (draft.Given[name] or 0) + 1
		end,
		GivePiece = noop,
		OpenOutfitSlot = noop,
	})
	H.Stub("ServerScriptService/Server/Services/EnemiesService", { OnEnemyDied = { Connect = noop } })
	H.Stub("ServerScriptService/Server/Services/RoundService", {
		OnRoundCleared = { Connect = noop },
		OnRoundStarted = { Connect = noop },
	})
	H.Stub("ServerScriptService/Server/Utils/unsavedRun", { IsOn = false })
	H.Stub(SERVER .. "Utils/savedThings", {})
	H.Stub("ReplicatedStorage/GlobalShared/Core/SwitchesCore", {
		IsSystemOn = function()
			return isSwitchedOn
		end,
		IsOn = function()
			return true
		end,
		IsHeldOn = function()
			return true
		end,
	})
	-- The weapons the client knows it has: what the server last told it.
	local levels: { [number]: number } = {}
	H.Stub("ServerScriptService/Server/Services/LoadoutService", {
		Sync = function(player)
			table.clear(levels)
			for name, level in DatabaseService.Get(player).Loadout.Owned do
				levels[H.require(GLOBAL .. "LoadoutCore").ByName[name].Id] = level
			end
		end,
	})
	for _, name in { "OrdersService", "AchievementsBoardService" } do
		H.Replace(`ServerScriptService/Server/Services/{name}`, `{LOBBY}/Server/Services/{name}.luau`)
	end

	local server = {
		Progress = H.require("ServerScriptService/Server/Services/OrderProgressService"),
		Orders = H.require("ServerScriptService/Server/Services/OrdersService"),
		Achievements = H.require(SERVER .. "Services/AchievementsService"),
		Board = H.require("ServerScriptService/Server/Services/AchievementsBoardService"),
		Waiting = H.require(SERVER .. "Utils/waitingPrizes"),
	}

	-- The client's, which hears of a switch later than the server does.
	table.clear(switchObservers)
	isClientOn = isSwitchedOn
	H.Stub("ReplicatedStorage/GlobalShared/Core/SwitchesCore", {
		IsSystemOn = function()
			return isClientOn
		end,
		IsOn = function()
			return true
		end,
		IsHeldOn = function()
			return true
		end,
		Observe = function(fn)
			table.insert(switchObservers, fn)
		end,
	})
	listeners.Switch = function(isOn)
		isClientOn = isOn
		for _, fn in switchObservers do
			fn()
		end
	end
	for _, name in { "heldPrizes", "prizeFlights" } do
		H.Replace(`StarterPlayer/StarterPlayerScripts/Client/Utils/{name}`, `{LOBBY}/Client/Utils/{name}.luau`)
	end
	H.Stub("ReplicatedStorage/Packages/vide", vide)
	H.Stub(CONTROLLERS .. "WeaponsController", {
		Levels = function()
			return levels
		end,
	})
	H.Stub("StarterPlayer/StarterPlayerScripts/Client/Utils/lobbyGuide", {
		IsHeld = function()
			return false
		end,
	})
	-- A weapon revealed is answered at once.
	H.Stub("StarterPlayer/StarterPlayerScripts/Client/Utils/weaponReveal", {
		Warm = noop,
		Play = function(_, _, onEnd)
			onEnd()
			return noop
		end,
	})
	H.Stub(CLIENT .. "NetworkMeta", { Server = network("Server", true), Client = network("Client", false) })
	H.Stub("ReplicatedStorage/Types/NetworkMetaTypes", {})
	for _, name in { "Scrollbar", "Theme", "Kept", "Motion" } do
		H.Stub(`{CLIENT}UI/{name}`, anything)
	end
	H.Stub(CLIENT .. "UI/Stamp", { LANDS_AFTER = 0.1 })
	H.Stub(CLIENT .. "UI/OrderLook", { EdgeOf = noop, ACCENTS = {}, REWARD_COLORS = {} })
	H.Stub(CLIENT .. "UI/ScreenMotion", { LEAVE_SECONDS = 0.3, Timing = { SETTLED = 1 } })
	H.Stub(CLIENT .. "UI/GemPayout", GemPayout)
	H.Stub(CLIENT .. "UI/UiClock", {
		Now = function()
			return clock
		end,
		Motion = function()
			return noop
		end,
	})
	H.Stub(CLIENT .. "Utils/uiSounds", { Count = noop, Tick = noop, Play = noop, Reward = noop })
	H.Stub(CLIENT .. "Utils/frameLabel", function(_, fn)
		return fn
	end)
	H.Stub(GLOBAL .. "SoundsCore", { PlayUINamed = noop, SetMuffled = noop })
	H.Stub(RUNNING .. "BlurController", { SetBlurred = noop })
	H.Stub(RUNNING .. "ProfileController", ProfileController)
	H.Stub(RUNNING .. "GamepadController", { Screen = noop, FirstIn = noop, RootOf = noop })
	H.StubService("Workspace", {
		CurrentCamera = {
			ViewportSize = roblox.Vector2.new(1920, 1080),
			GetPropertyChangedSignal = function()
				return { Connect = noop }
			end,
		},
	})
	H.Stub(CONTROLLERS .. "OrdersController/Screen", { OPEN_SECONDS = 1 })
	H.Stub(CONTROLLERS .. "AchievementsController/Stage", { Build = noop })
	H.Stub(CONTROLLERS .. "AchievementsController/Wall", {
		SpanOf = function()
			return 0
		end,
	})
	-- Every medal and prize has a place on the screen, so whatever is paid flies.
	local piece = {
		Parent = {},
		AbsolutePosition = roblox.Vector2.zero,
		AbsoluteSize = roblox.Vector2.one,
		FindFirstAncestorWhichIsA = noop,
	}
	H.Stub(CONTROLLERS .. "AchievementsController/Page", {
		Build = function(_, actions)
			for index = 1, 200 do
				actions.MarkMedal(index, piece)
			end
			for order = 1, 6 do
				actions.MarkPrize("Stage", order, piece)
			end
		end,
	})
	H.Stub(CLIENT .. "Utils/panelTop", anything)
	H.Stub("StarterPlayer/StarterPlayerScripts/Client/Utils/panelTop", anything)
	-- The payouts are made as the screen is: here, by hand.
	H.Rewrite[CONTROLLERS .. "OrdersController"] = function(text)
		return string.gsub(text, "\nreturn Ignis", function()
			return "\nflights.Build(function() return 1 end, OrdersController.HeldXp)\n"
				.. "function OrdersController.Mark(piece) for board = 1, 2 do for slot = 1, 5 do pictures[board][slot] = { piece, piece } end end end\n"
				.. "return Ignis"
		end)
	end
	for _, name in { "OrdersController", "AchievementsController" } do
		H.Replace(CONTROLLERS .. name, `{LOBBY}/Client/Controllers/{name}/init.luau`)
		for _, child in { "Parts", "Play", "Types" } do
			H.Replace(`{CONTROLLERS}{name}/{child}`, `{LOBBY}/Client/Controllers/{name}/{child}.luau`)
		end
	end

	local game = {
		Progress = server.Progress,
		Orders = server.Orders,
		Achievements = server.Achievements,
		Board = server.Board,
		Waiting = server.Waiting,
		Page = H.require(CONTROLLERS .. "AchievementsController"),
		Screen = H.require(CONTROLLERS .. "OrdersController"),
		List = H.require(GLOBAL .. "AchievementsCore"),
		OrdersCore = H.require(GLOBAL .. "OrdersCore"),
		PrizesCore = H.require(GLOBAL .. "PrizesCore"),
	}
	table.insert(changed.Listeners, function(_, now)
		table.insert(wires, { At = clock + LAG, Key = "Sync", Args = { now.Gems, now.Level, now.Xp } })
	end)
	listeners.Sync = function(gems, level, xp)
		ProfileController.Gems, ProfileController.Level, ProfileController.Xp = gems, level, xp
	end
	game.Page.OnStart()
	game.Screen.OnStart()
	game.Screen.Mark(piece)
	game.Screen.SetGemsTarget(piece)
	game.Screen.SetXpTarget(piece)
	game.Page.BuildPayouts(function()
		return 1
	end, game.Screen.HeldXp)
	game.Page.BuildPage({
		Lift = function()
			return 0
		end,
	}, function()
		return true
	end)
	return game
end

-- ============================== The books

local function newSave(level: number): any
	return {
		Gems = 500,
		Xp = 0,
		Level = level,
		Orders = {},
		Achievements = {},
		Feats = {},
		BossFights = {},
		Loadout = { Owned = {}, Equipped = {} },
		OwnedClasses = {},
		Records = {},
		Entitlements = {},
		Settings = {},
		Given = {},
	}
end

local function xpIn(PrizesCore: any, save: any): number
	local xp = save.Xp
	for below = 1, save.Level - 1 do
		xp += PrizesCore.XpOf(below)
	end
	return xp
end

-- What the save's own finished orders and achievements are worth, against what it has and what waits: kept beside the
-- save (Owed, by the write that finishes one), so a save gone back to goes back whole.
local function worth(game: any, save: any): (number, number)
	local gems, xp = save.Gems, xpIn(game.PrizesCore, save)
	for _, tab in { "Daily", "Weekly", "Achievements" } do
		for _, waiting in game.Waiting.On(save, tab) do
			gems += game.PrizesCore.AmountOf(waiting.Prizes, "Gems")
			xp += game.PrizesCore.AmountOf(waiting.Prizes, "Xp")
		end
	end
	return gems, xp
end

local function named(save: any, game: any): { [string]: number }
	local count = table.clone(save.Given)
	for name in if save.Emotes then save.Emotes.Granted else {} do
		count[name] = (count[name] or 0) + 1
	end
	for _, waiting in game.Waiting.On(save, "Achievements") do
		for _, prize in waiting.Prizes do
			if prize.Name then count[prize.Name] = (count[prize.Name] or 0) + 1 end
		end
	end
	return count
end

local function waits(game: any, save: any): boolean
	for _, tab in { "Daily", "Weekly", "Achievements" } do
		if game.Waiting.On(save, tab)[1] then return true end
	end
	return false
end

-- ============================== A visit

type TVisit = { Game: any, Gems: number, Xp: number, Shown: number }
-- What the save should be worth, by what was finished in it: `owed` for the live one, `owedSaved` as last written.
local owed = { Gems = 0, Xp = 0, Things = {} :: { [string]: number } }
local owedSaved: any

local function join(save: any): any
	profile = deepFreeze(save)
	player.Parent = {}
	local game = load()
	game.Orders.OnStart()
	game.NewDay = later
	game.Orders.OnDataLoaded(player)
	game.Achievements.OnDataLoaded(player)
	game.Board.OnDataLoaded(player)
	ProfileController.Gems, ProfileController.Level, ProfileController.Xp = save.Gems, save.Level, save.Xp
	return game
end

local shown = { Gems = -1, Xp = -1 }

local function look(game: any, what: string)
	local PrizesCore = game.PrizesCore
	local gems, xp = worth(game, profile)
	check(gems == owed.Gems and xp == owed.Xp, `{what}: worth {gems} Gems {xp} XP, finished {owed.Gems} and {owed.Xp}`)
	local gemsShown = ProfileController.Gems - game.Screen.HeldGems()
	local xpShown = xpIn(PrizesCore, ProfileController) - game.Screen.HeldXp()
	check(gemsShown <= profile.Gems, `{what}: {gemsShown} Gems shown, {profile.Gems} had`)
	check(xpShown <= xpIn(PrizesCore, profile), `{what}: more XP shown than had`)
	check(gemsShown >= shown.Gems, `{what}: the counter went down, {shown.Gems} to {gemsShown}`)
	check(xpShown >= shown.Xp, `{what}: the plate went down, {shown.Xp} to {xpShown}`)
	shown.Gems, shown.Xp = gemsShown, xpShown
end

local function run(game: any, seconds: number, what: string)
	local till = clock + seconds
	while clock < till do
		clock += 1 / 30
		-- What reaches a side in one frame is drawn together.
		while wires[1] and wires[1].At <= clock do
			local wire = table.remove(wires, 1) :: any
			local listener = listeners[wire.Key]
			if not listener then continue end
			if string.sub(wire.Key, 1, 7) == "Client." then
				if player.Parent then listener(player, table.unpack(wire.Args)) end
			else
				listener(table.unpack(wire.Args))
			end
		end
		for _, fn in H.Heartbeats do
			fn(1 / 30)
		end
		look(game, what)
	end
end

local function leave(game: any)
	game.Progress.OnPlayerDisconnected(player)
	player.Parent = nil
	game.Achievements.OnPlayerDisconnected(player)
	game.Board.OnPlayerDisconnected(player)
	saved, owedSaved = deepClone(profile), deepClone(owed)
	shown.Gems, shown.Xp = -1, -1
end

-- Finishes a random order of the boards of now, or an achievement a run's feat finishes; the services see it as play.
local function finish(game: any, random: any)
	local function owe(list: any)
		owed.Gems += game.PrizesCore.AmountOf(list, "Gems")
		owed.Xp += game.PrizesCore.AmountOf(list, "Xp")
		for _, prize in list do
			if prize.Name then owed.Things[prize.Name] = (owed.Things[prize.Name] or 0) + 1 end
		end
	end
	if random:NextNumber() < 0.6 then
		local kind = if random:NextNumber() < 0.6 then "Daily" else "Weekly"
		local board = game.OrdersCore.Current(profile.Orders, kind, player.UserId, H.Os.time())
		local slot = random:NextInteger(1, 5)
		local order = game.OrdersCore.ByName[board.Names[slot]]
		if board.Claimed[slot] then return end
		-- Filled to one short of its goal, then the last one counted as in a match, so only it finishes.
		DatabaseService.Update(player, function(draft)
			local now = game.OrdersCore.Current(draft.Orders, kind, player.UserId, H.Os.time())
			now.Progress[slot] = order.Goal
			draft.Orders[kind] = now
			local ready = game.Waiting.KeepReady(draft, kind, now)
			check(#ready == 1 and ready[1] == order, "one order finished")
			-- Beside the save's write, as the worth is read in it.
			owe(order.Prizes)
			return true
		end)
		return
	end
	local entry = game.List.LIST[random:NextInteger(1, #game.List.LIST)]
	if profile.Achievements[entry.Name] or entry.Goal.Kind ~= "Feat" then return end
	local before = table.clone(profile.Achievements)
	local held = shown.Gems
	DatabaseService.Update(player, function(draft)
		draft.Feats[entry.Goal.Of] = math.max(draft.Feats[entry.Goal.Of] or 0, entry.Goal.Target)
		return true
	end)
	-- The judge looks twice a second.
	for _ = 1, 40 do
		clock += 1 / 30
		for _, fn in H.Heartbeats do
			fn(1 / 30)
		end
	end
	for name in profile.Achievements do
		if not before[name] then owe(game.List.ByName[name].Prizes) end
	end
	check(shown.Gems == held, "finishing one moved the counter")
end

-- ============================== His case: LV 4 with 1,255 XP waiting

do
	local save = newSave(4)
	save.Xp = 73
	local game = join(save)
	local names = string.split(
		"GunShow Shapeshifter NewMe PestControl BabySteps PartyCrasher GangnamStyle Untouchable MissionAccomplished "
			.. "Dab BugSpray FindersKeepers Diehard SixSeven PoweredUp Strike LoneWolf HomeSafe",
		" "
	)
	owed = { Gems = save.Gems, Xp = xpIn(game.PrizesCore, save), Things = {} }
	DatabaseService.Update(player, function(draft)
		for _, name in names do
			local entry = game.List.ByName[name]
			draft.Achievements[name] = H.Os.time()
			game.Waiting.Keep(draft, "Achievements", { Name = name, Prizes = entry.Prizes })
			owed.Gems += game.PrizesCore.AmountOf(entry.Prizes, "Gems")
			owed.Xp += game.PrizesCore.AmountOf(entry.Prizes, "Xp")
		end
		return true
	end)
	run(game, 1, "his case")
	check(profile.Level == 4 and profile.Xp == 73 and profile.Gems == 500, "had before the look")
	check(game.Screen.WaitingXp() == 1135, `{game.Screen.WaitingXp()} XP waits`)
	game.Screen.Open()
	game.Screen.TurnTab(-1)
	local levels = {}
	for _ = 1, 40 * 10 do
		run(game, 0.1, "his look")
		local xp = shown.Xp
		local level = 1
		while xp >= game.PrizesCore.XpOf(level) do
			xp -= game.PrizesCore.XpOf(level)
			level += 1
		end
		if level ~= levels[#levels] then table.insert(levels, level) end
	end
	check(profile.Level > 4 and game.Screen.HeldXp() == 0 and game.Screen.UnseenCount() == 0, "the look got them")
	print(
		`his: LV 4, 73/100, 1,135 XP in the achievements; the plate as it lands: LV {table.concat(levels, " ")}, `
			.. `{profile.Xp}/{game.PrizesCore.XpOf(profile.Level)}`
	)
end

-- ============================== A save from before there was a wait

do
	local save = newSave(9)
	save.Achievements = { PestControl = 1797379200, BugSpray = 1797379200 }
	-- One looked at, one paid and never looked at.
	save.AchievementsSeen = { PestControl = 1e9 }
	local first = join(newSave(1))
	local board = first.OrdersCore.Current({}, "Daily", player.UserId, H.Os.time())
	board.Progress[1], board.Claimed[1] = first.OrdersCore.ByName[board.Names[1]].Goal, true
	save.Orders = { Daily = board }
	owed = { Gems = save.Gems, Xp = xpIn(first.PrizesCore, save), Things = {} }
	shown.Gems, shown.Xp = -1, -1
	local game = join(save)
	run(game, 1, "an old save")
	check(game.Screen.UnseenCount() == 0, `an old save has {game.Screen.UnseenCount()} waiting`)
	game.Screen.Open()
	run(game, 8, "an old save's look")
	game.Screen.TurnTab(1)
	run(game, 8, "an old save's look")
	game.Screen.TurnTab(1)
	run(game, 8, "an old save's look")
	check(profile.Gems == 500 and profile.Level == 9 and profile.Xp == 0, "an old save was paid again")
end

-- ============================== A prize that carries snacks

do
	local save = newSave(3)
	shown.Gems, shown.Xp = -1, -1
	local game = join(save)
	owed = { Gems = save.Gems, Xp = xpIn(game.PrizesCore, save), Things = {} }
	DatabaseService.Update(player, function(draft)
		draft.Achievements.PestControl = H.Os.time()
		game.Waiting.Keep(draft, "Achievements", { Name = "PestControl", Prizes = { game.PrizesCore.Snacks(3) } })
		return true
	end)
	run(game, 0.5, "snacks")
	check(profile.Snacks == nil, "snacks had before the look")
	-- They go to another server with it waiting, look, go again, and look again.
	leave(game)
	game = join(deepClone(saved))
	listeners["Client.Achievements.Seen"](player)
	local first = deepClone(profile.Snacks)
	leave(game)
	game = join(deepClone(saved))
	listeners["Client.Achievements.Seen"](player)
	listeners["Client.Achievements.Seen"](player)
	local empty = H.require(GLOBAL .. "BoxesCore").NoSnacks()
	local expected = deepClone(empty)
	H.require(GLOBAL .. "BoxesCore").AddSnacks(expected, 3, false)
	local encode = require("@lune/serde").encode
	check(first ~= nil and encode("json", first, true) == encode("json", expected, true), "the look gave the 3 snacks")
	check(encode("json", profile.Snacks, true) == encode("json", first, true), "given once, on another server too")
	check(profile.Waiting == nil, "nothing left waiting")
end

-- ============================== A title an achievement gives

do
	shown.Gems, shown.Xp = -1, -1
	local save = newSave(3)
	local game = join(save)
	local TitlesCore = H.require(GLOBAL .. "TitlesCore")
	local tried = 0
	for _, entry in game.List.LIST do
		if not entry.GivesTitle or entry.Goal.Kind ~= "Feat" then continue end
		tried += 1
		local title = TitlesCore.ByName[entry.GivesTitle]
		DatabaseService.Update(player, function(draft)
			draft.Feats[entry.Goal.Of] = math.max(draft.Feats[entry.Goal.Of] or 0, entry.Goal.Target)
			return true
		end)
		for _ = 1, 40 do
			clock += 1 / 30
			for _, fn in H.Heartbeats do
				fn(1 / 30)
			end
		end
		check(
			profile.Achievements[entry.Name] ~= nil and not TitlesCore.Owns(profile, title),
			`{title.Name} before the look`
		)
		listeners["Client.Achievements.Seen"](player)
		check(TitlesCore.Owns(profile, title), `{title.Name} after it`)
	end
	check(tried >= 5, `{tried} titles tried`)

	-- The dap is the mission's, and its achievement shows it as a prize.
	local EmotesCore = H.require(GLOBAL .. "EmotesCore")
	local dap = nil
	for _, emote in H.require(GLOBAL .. "DataCore").Emotes.Every do
		if emote.Name == "Dap" then dap = emote end
	end
	DatabaseService.Update(player, function(draft)
		draft.Missions = { Bravo = { IsDone = true } }
		return true
	end)
	for _ = 1, 40 do
		clock += 1 / 30
		for _, fn in H.Heartbeats do
			fn(1 / 30)
		end
	end
	check(profile.Achievements.RescueBravo ~= nil and not EmotesCore.Owns(profile, dap), "the dap before the look")
	listeners["Client.Achievements.Seen"](player)
	check(EmotesCore.Owns(profile, dap), "the dap after it")
end

-- ============================== What is sent and what is written

do
	shown.Gems, shown.Xp = -1, -1
	local game = join(newSave(3))
	run(game, 1, "sent")
	local function states(): number
		local count = 0
		for _, wire in wires do
			if wire.Key == "Server.Orders.State" then
				count += 1
			end
		end
		return count
	end
	table.clear(wires)
	DatabaseService.Update(player, function(draft)
		draft.Settings.CameraMode = 1
		return true
	end)
	check(states() == 0, "a write of something else sent the boards again")
	DatabaseService.Copies = 0
	check(
		not game.Waiting.Redeem(player, "Daily") and DatabaseService.Copies == 0,
		"nothing waits, the save was copied"
	)

	-- A look that gets nothing written is told how it stands, or the client goes on taking it all as got.
	DatabaseService.Update(player, function(draft)
		local board = game.OrdersCore.Current(draft.Orders, "Daily", player.UserId, H.Os.time())
		board.Progress[1] = game.OrdersCore.ByName[board.Names[1]].Goal
		draft.Orders.Daily = board
		game.Waiting.KeepReady(draft, "Daily", board)
		return true
	end)
	check(states() == 1, `one order finished, {states()} States`)
	for _, isOutage in { true, false } do
		table.clear(wires)
		isTakingWrites, isSwitchedOn = not isOutage, isOutage
		listeners["Client.Orders.Seen"](player, 1)
		isTakingWrites, isSwitchedOn = true, true
		check(states() == 1 and profile.Gems == 500, "a look with no write is not answered")
	end
	table.clear(wires)
	DatabaseService.Copies = 0
	listeners["Client.Orders.Seen"](player, 1)
	check(profile.Gems > 500 and DatabaseService.Copies == 2, `a look copied the save {DatabaseService.Copies} times`)
end

-- ============================== Both kinds in the air at once

-- An order's XP still flying as an achievement's is thrown: it lands along the bar from where the bar stands, which is
-- short of both.
do
	shown.Gems, shown.Xp = -1, -1
	local game = join(newSave(30))
	owed = { Gems = profile.Gems, Xp = xpIn(game.PrizesCore, profile), Things = {} }
	local spans = {}
	local span = game.PrizesCore.BarSpan
	local flights = H.require("StarterPlayer/StarterPlayerScripts/Client/Utils/prizeFlights")
	local held = H.require("StarterPlayer/StarterPlayerScripts/Client/Utils/heldPrizes")
	local first, second = held.New(), held.New()
	local function both(): number
		return first.Xp() + second.Xp()
	end
	local target = { Parent = {}, AbsolutePosition = roblox.Vector2.zero, AbsoluteSize = roblox.Vector2.one }
	local ends = {}
	local build = GemPayout.Build
	GemPayout.Build = function(_, at)
		table.insert(ends, at)
		return build()
	end
	for _, holder in { first, second } do
		local flight = flights.New(holder, 1)
		flight.SetXpTarget(target)
		flight.Build(function()
			return 1
		end, both)
		holder.Ask(1, { 1 }, 0, 20)
		holder.Settle(function()
			return false
		end)
		table.insert(spans, flight)
	end
	GemPayout.Build = build
	ProfileController.Xp = 60
	spans[1].Throw("Xp", { 1 }, 1, roblox.Vector2.zero, clock)
	spans[2].Throw("Xp", { 1 }, 1, roblox.Vector2.zero, clock)
	local from = span(ProfileController.Level, 20, 20)
	-- The second of each is the XP's.
	check(math.abs(ends[4](0).X - from) < 1e-6, `thrown to {ends[4](0).X} along the bar, which stands at {from}`)
	ProfileController.Xp = 0
end

-- ============================== Between two frames of a flight

-- One thing waits on tab `tab` (`Keep`), its look begins, and as its first prize leaves (its Gems, the XP a moment
-- later) `cut` happens: the rest of it goes in without going back on what is in the air.
local function cutShort(what: string, tab: string, name: string, turn: number, cut: (game: any) -> ())
	shown.Gems, shown.Xp = -1, -1
	local game = join(newSave(3))
	owed = { Gems = profile.Gems, Xp = xpIn(game.PrizesCore, profile), Things = {} }
	DatabaseService.Update(player, function(draft)
		local list
		if tab == "Achievements" then
			list = game.List.ByName[name].Prizes
			draft.Achievements[name] = H.Os.time()
			game.Waiting.Keep(draft, tab, { Name = name, Prizes = list })
		else
			local board = game.OrdersCore.Current(draft.Orders, tab, player.UserId, H.Os.time())
			local order = game.OrdersCore.ByName[board.Names[1]]
			list = order.Prizes
			board.Progress[1] = order.Goal
			draft.Orders[tab] = board
			game.Waiting.KeepReady(draft, tab, board)
		end
		owed.Gems += game.PrizesCore.AmountOf(list, "Gems")
		owed.Xp += game.PrizesCore.AmountOf(list, "Xp")
		return true
	end)
	run(game, 0.5, what)
	game.Screen.Open()
	if turn ~= 0 then game.Screen.TurnTab(turn) end
	bursts = 0
	local till = clock + 20
	while bursts == 0 and clock < till do
		run(game, 1 / 30, what)
	end
	check(bursts > 0, `{what}: nothing flew`)
	cut(game)
	run(game, 8, what)
	check(profile.Gems == owed.Gems and shown.Gems == owed.Gems, `{what}: {shown.Gems} Gems shown of {owed.Gems}`)
	check(game.Screen.HeldGems() == 0 and game.Screen.HeldXp() == 0, `{what}: {game.Screen.HeldXp()} XP held for good`)
end

-- A new player has every board to look at, so ORDERS opens on the daily one: how many tabs on is the third.
for _, tab in { { "Daily", "", 0 }, { "Weekly", "", 1 }, { "Achievements", "LoneWolf", 2 } } do
	local at, name, turn = table.unpack(tab :: { any })
	cutShort(`{at} shut as it pays`, at, name, turn, function(game)
		game.Screen.Close()
	end)
	cutShort(`{at} left as it pays`, at, name, turn, function(game)
		game.Screen.TurnTab(1)
	end)
	cutShort(`{at} shut and opened again as it pays`, at, name, turn, function(game)
		game.Screen.Close()
		game.Screen.Open()
	end)
	cutShort(`{at} as a new day comes`, at, name, turn, function(game)
		day += 86400
		game.NewDay()
	end)
end

-- ============================== Any order

local counts = { Looks = 0, Finished = 0, Leaves = 0, Crashes = 0, Outages = 0, Days = 0, ByHand = 0, Off = 0 }
for try = FROM, TO do
	local random = H.Random.new(try * 7919 + 11)
	clock, dayFrom, day = 1000, 1000, FIRST_DAY
	local save = newSave(random:NextInteger(1, 40))
	shown.Gems, shown.Xp = -1, -1
	local game = join(save)
	owed = { Gems = save.Gems, Xp = xpIn(game.PrizesCore, save), Things = {} }
	saved, owedSaved = deepClone(profile), deepClone(owed)
	local what = `player {try}`
	run(game, 0.5, what)
	for _ = 1, 14 do
		local act = random:NextInteger(1, 14)
		if act <= 4 then
			counts.Finished += 1
			finish(game, random)
		elseif act <= 7 then
			counts.Looks += 1
			game.Screen.Open()
		elseif act == 8 then
			game.Screen.TurnTab(random:NextInteger(1, 2))
		elseif act == 9 then
			game.Screen.Close()
		elseif act == 10 then
			counts.Leaves += 1
			leave(game)
			game = join(deepClone(saved))
		elseif act == 11 then
			-- The server dies: the save is as last written, what was finished or got since gone with it, together.
			counts.Crashes += 1
			player.Parent = nil
			owed = deepClone(owedSaved)
			shown.Gems, shown.Xp = -1, -1
			game = join(deepClone(saved))
		elseif act == 12 then
			counts.Days += 1
			day += 86400
			game.NewDay()
		elseif act == 13 then
			-- The look sent by hand, any board, many at once.
			counts.ByHand += 1
			for _ = 1, 6 do
				listeners["Client.Orders.Seen"](player, random:NextInteger(0, 255))
				listeners["Client.Orders.Seen"](player, random:NextInteger(1, 2))
				listeners["Client.Achievements.Seen"](player)
			end
			shown.Gems, shown.Xp = -1, -1
		else
			-- A save that takes no writes for a while, or orders switched off, with somebody looking.
			local isOutage = random:NextNumber() < 0.5
			if isOutage then
				counts.Outages += 1
				isTakingWrites = false
			else
				counts.Off += 1
				isSwitchedOn = false
				table.insert(wires, { At = clock + LAG, Key = "Switch", Args = { false } })
			end
			local before = profile.Gems
			game.Screen.Open()
			run(game, random:NextNumber(0.03, 3), `{what}, looking with no write to be had`)
			-- Something else of theirs changes meanwhile, so they are told how it stands.
			for _, fn in changed.Listeners do
				fn(player, profile, profile)
			end
			run(game, random:NextNumber(0.03, 4), `{what}, looking with no write to be had`)
			check(profile.Gems == before, "paid with no write to be had")
			if random:NextNumber() < 0.5 then game.Screen.Close() end
			isTakingWrites, isSwitchedOn = true, true
			table.insert(wires, { At = clock + LAG, Key = "Switch", Args = { true } })
			for _, fn in changed.Listeners do
				fn(player, profile, profile)
			end
			game.Board.OnDataLoaded(player)
		end
		run(game, random:NextNumber(0.03, 7), what)
		if random:NextNumber() < 0.3 then
			saved, owedSaved = deepClone(profile), deepClone(owed)
		end
		for name, count in owed.Things do
			check(
				(named(profile, game)[name] or 0) == count,
				`{what}: {named(profile, game)[name] or 0} {name} for {count}`
			)
		end
		if not game.Screen.IsOpen() then
			run(game, 1.5, what)
			check(
				waits(game, profile) == (game.Screen.UnseenCount() > 0),
				`{what}: ORDERS wears {game.Screen.UnseenCount()}, {if waits(game, profile)
					then "something"
					else "nothing"} waits`
			)
		end
	end

	-- Everything looked at, then nothing waits and all of it is had.
	game.Screen.Close()
	run(game, 2, what)
	game.Screen.Open()
	for _ = 1, 3 do
		run(game, 40, what)
		game.Screen.TurnTab(1)
	end
	game.Screen.Close()
	run(game, 2, what)
	check(not waits(game, profile) and game.Screen.UnseenCount() == 0, `{what}: something waits after a look at it all`)
	check(profile.Gems == owed.Gems and xpIn(game.PrizesCore, profile) == owed.Xp, `{what}: not all of it is had`)
	check(
		game.Screen.HeldGems() == 0 and game.Screen.HeldXp() == 0 and shown.Gems == profile.Gems,
		`{what}: {game.Screen.HeldGems()} Gems and {game.Screen.HeldXp()} XP held for good`
	)
end
print(
	`players {FROM} to {TO}: {counts.Finished} tries at finishing, {counts.Looks} looks, {counts.Leaves} leaves, {counts.Crashes} servers `
		.. `lost, {counts.Days} new days, {counts.ByHand} looks sent by hand, {counts.Outages} times no write went in, {counts.Off} switched off`
)
print(`paid as: {require("@lune/serde").encode("json", sources)}`)
print(if failures == 0 then `every check passed ({checks})` else `{failures} of {checks} failed`)
process.exit(if failures == 0 then 0 else 1)
