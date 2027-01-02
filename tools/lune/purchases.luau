-- Headless check that a Robux purchase is granted exactly once: the real PurchasesService, DatabaseService, ShopService
-- and DocumentService on servers that crash, against a stand-in for the DataStore and for Roblox's receipts, on a clock
-- of its own. Every case prints what the player holds and what Roblox was told; then random runs of crashes, outages,
-- server hops and shutdowns. A server is a lobby (with the real UndeliveredService) or a match, whose handlers are
-- stand-ins for MatchService's: a run's product must end as its effect or its worth in Gems.
-- Run after changing a product's handler, a gift's path or how the profile is saved.
--   lune run tools/lune/purchases.luau "$PWD" [random runs] [folder of other copies of the three services to run]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local serde = require("@lune/serde")

local ROOT = process.args[1]
local RUNS = tonumber(process.args[2]) or 300
local OTHER = process.args[3]
local H = require("./harness")(ROOT)
local ShopCore = H.require("ReplicatedStorage/GlobalShared/Core/ShopCore")
local RunProductsCore = H.require("ReplicatedStorage/GlobalShared/Core/RunProductsCore")
local EmotesCore = H.require("ReplicatedStorage/GlobalShared/Core/EmotesCore")
local EquipmentCore = H.require("ReplicatedStorage/GlobalShared/Core/EquipmentCore")
local EGiftResult = H.require("ReplicatedStorage/Types/Enums/EGiftResult")
local EProducts = H.require("ReplicatedStorage/Types/Enums/EProducts")

local PACKAGE = "Packages/_Index/anthony0br_documentservice@1.2.2/documentservice/target/roblox"
local SERVICES = "ServerScriptService/GlobalServer/Services/"
local FRAME = 1 / 20
local LATENCY = 0.2
-- How often Roblox sends an unanswered receipt again to a server its buyer is on (its staff, 2026-09). Its docs promise
-- only the next purchase and the next join: POLL off plays that.
local POLL_SECONDS = 10

local SMALL = ShopCore.ByName.GemsSmall
local SMALL_GEMS = SMALL.Contents[1].Amount
local STARTER = ShopCore.ByName.StarterPack
-- A product of the check's own, that waits for its dialog.
local DIALOG_PRODUCT = 900001
local DIALOG_GEMS = 7

local function worthOf(productId: number): number
	return ShopCore.RobuxToGems(RunProductsCore.ById[productId].Robux)
end

local failures = 0
local function check(ok: any, what: string)
	if ok then return end
	failures += 1
	print(`    FAIL: {what}`)
end

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local out = {}
	for key, inner in value do
		out[key] = copy(inner)
	end
	return out
end

-- ============================== The world ==============================

local World = {}
World.__index = World

function World.new(hasPoll: boolean?)
	return setmetatable({
		Now = 1000,
		Seq = 0,
		Events = {},
		Servers = {},
		Data = {},
		Writes = {},
		Receipts = {},
		Passes = {},
		-- Passes on a free trial: Active, not Owned.
		Trials = {},
		-- Who is no friend of anybody's, by user id; everybody else is everybody's.
		Strangers = {},
		-- Whom Roblox restricts paid random items for, by user id.
		Restricted = {},
		-- MarketplaceService has GetPassOwnershipAsync (set before Start), and whether it errors.
		CanTellTrials = false,
		IsOwnershipDown = false,
		-- PolicyService errors until then (world time).
		PolicyDownUntil = 0,
		IsDown = false,
		-- The write goes through and its answer is lost.
		IsAnswerLost = false,
		HasPoll = hasPoll ~= false,
		IsQuiet = false,
		-- What the lobby told clients it paid in place of a purchase (Shop.Undelivered).
		Cards = {},
		-- EquipmentService itself in place of its stand-in.
		HasEquipment = false,
	}, World)
end

function World:At(seconds: number, server: any, fn: () -> ())
	self.Seq += 1
	local event = { Time = self.Now + seconds, Seq = self.Seq, Server = server, Fn = fn }
	local events = self.Events
	local low, high = 1, #events + 1
	while low < high do
		local mid = (low + high) // 2
		local other = events[mid]
		-- Soonest last, so the next one is popped off the end.
		if other.Time < event.Time or (other.Time == event.Time and other.Seq < event.Seq) then
			high = mid
		else
			low = mid + 1
		end
	end
	table.insert(events, low, event)
end

function World:Run(seconds: number)
	local untilTime = self.Now + seconds
	while #self.Events > 0 and self.Events[#self.Events].Time <= untilTime do
		local event = table.remove(self.Events)
		self.Now = event.Time
		if not event.Server or not event.Server.IsDead then event.Fn() end
	end
	self.Now = untilTime
end

-- ============================== A server ==============================

local function signalOf(task: any)
	local listeners = {}
	return {
		Connect = function(_, fn)
			table.insert(listeners, fn)
			return { Disconnect = function() end }
		end,
		Fire = function(_, ...)
			for _, fn in listeners do
				task.spawn(fn, ...)
			end
		end,
	}
end

local function taskOf(world: any, server: any)
	local cancelled = setmetatable({}, { __mode = "k" })
	local function resume(thread, ...)
		if cancelled[thread] or server.IsDead then return end
		local ok, err = coroutine.resume(thread, ...)
		if not ok then table.insert(server.Errors, tostring(err)) end
	end
	local function threadOf(fn)
		return if type(fn) == "thread" then fn else coroutine.create(fn)
	end

	local task = {}
	function task.spawn(fn, ...)
		local thread = threadOf(fn)
		resume(thread, ...)
		return thread
	end
	function task.delay(seconds, fn, ...)
		local thread = threadOf(fn)
		local args = table.pack(...)
		world:At(seconds, server, function()
			resume(thread, table.unpack(args, 1, args.n))
		end)
		return thread
	end
	function task.defer(fn, ...)
		return task.delay(0, fn, ...)
	end
	function task.wait(seconds)
		local from = world.Now
		local thread = coroutine.running()
		world:At(math.max(seconds or 0, FRAME), server, function()
			resume(thread)
		end)
		coroutine.yield()
		return world.Now - from
	end
	function task.cancel(thread)
		cancelled[thread] = true
	end
	return task
end

local function dataStoreOf(world: any, server: any, task: any, name: string)
	local store = {}
	local function reach()
		task.wait(LATENCY / 2)
		if world.IsDown then error("502: the DataStore is down", 0) end
	end
	function store:GetAsync(key)
		reach()
		return copy(world.Data[`{name}/{key}`])
	end
	function store:UpdateAsync(key, transform)
		reach()
		local path = `{name}/{key}`
		local ok, value = pcall(transform, copy(world.Data[path]), {})
		if not ok then error(value, 0) end
		if value ~= nil then
			world:NoteStored(server, world.Data[path], value)
			world.Data[path] = copy(value)
			world.Writes[path] = world.Writes[path] or {}
			table.insert(world.Writes[path], world.Now)
		end
		if world.IsAnswerLost then error("504: the answer was lost", 0) end
		task.wait(LATENCY / 2)
		return copy(value)
	end
	return store
end

-- Anything called on it answers nothing: the network and the services a purchase only tells.
local silent
silent = setmetatable({}, {
	__index = function()
		return silent
	end,
	__call = function() end,
})

local Enum = setmetatable({}, {
	__index = function(_, kind)
		return setmetatable({}, {
			__index = function(_, item)
				-- The one kind whose Name is read (AnalyticsEventsService's fields).
				return if kind == "AnalyticsCustomFieldKeys" then { Name = item } else item
			end,
		})
	end,
})

local sources: { [string]: any } = {}
local function compiled(path: string)
	sources[path] = sources[path] or luau.compile(fs.readFile(path))
	return sources[path]
end

-- Which server first wrote each receipt into its buyer's profile: what came with it is what they are left with.
function World:NoteStored(server: any, before: any, after: any)
	if type(after) ~= "table" or type(after.data) ~= "table" or not after.data.Receipts then return end
	local held = if type(before) == "table" and before.data then before.data.Receipts else {}
	for _, id in after.data.Receipts do
		local receipt = self.Receipts[tonumber(string.match(id, "^r(%d+)$"))]
		if receipt and not table.find(held, id) then receipt.StoredBy = server end
	end
end

-- The stand-ins for MatchService's handlers (RegisterForRun), as it asks for them: the dialog waited for, and what each
-- needs of the run. Each effect is written down on its receipt.
local function registerRun(world: any, server: any)
	local function effect(receiptId: string)
		local receipt = world.Receipts[tonumber(string.sub(receiptId, 2))]
		table.insert(receipt.Effects, { Server = server, Run = server.Run })
	end
	local function register(productId: number, can: (player: any) -> boolean, isAfterDialog: any)
		server.Purchases.RegisterForRun(productId, function(player, _, receiptId)
			if not server.IsRunning or not can(player) then return false end
			return true, function()
				effect(receiptId)
			end
		end, isAfterDialog)
	end
	register(EProducts.NukeAll, function()
		return server.HasMonsters
	end, true)
	for _, name in { "HealAll", "ChargeUltimate", "RunWeapon", "GoldPackSmall", "GoldPackLarge" } do
		register(EProducts[name], function()
			return true
		end, true)
	end
	register(EProducts.QuickRevive, function(player)
		return server.IsDown[player.UserId] == true
	end, function()
		return not server.IsClaimed
	end)
	server.Purchases.RegisterForRun(EProducts.DoubleGemsLarge, function(_, profile, receiptId)
		if server.IsRunning or server.RunGems == 0 then return false end
		profile.Gems += server.RunGems
		server.RunGems = 0
		return true, function()
			effect(receiptId)
		end
	end)
end

-- A lobby, or a match (`isMatch`) with its run going.
function World:Start(isMatch: boolean?)
	local server: any = {
		Errors = {},
		Players = {},
		Closers = {},
		Logs = {},
		Topics = {},
		GiftResults = {},
		IsMatch = isMatch == true,
		IsRunning = isMatch == true,
		Run = 1,
		HasMonsters = true,
		IsClaimed = false,
		IsDown = {},
		RunGems = 0,
	}
	local task = taskOf(self, server)
	server.Task = task
	table.insert(self.Servers, server)

	local modules = {}
	local finished, passFinished = signalOf(task), signalOf(task)
	server.DialogClosed, server.PassBought = finished, passFinished
	server.Marketplace = {
		PromptProductPurchaseFinished = finished,
		PromptGamePassPurchaseFinished = passFinished,
		PromptRobloxSubscriptionPurchaseFinished = signalOf(task),
		PromptProductPurchase = function(_, player, productId)
			server.Prompted = { Player = player, ProductId = productId }
		end,
		UserOwnsGamePassAsync = function(_, userId, passId)
			task.wait(0.05)
			-- A trial makes it true, as Roblox's does.
			return self.Passes[`{userId}/{passId}`] == true or self.Trials[`{userId}/{passId}`] == true
		end,
	}
	if self.CanTellTrials then
		server.Marketplace.GetPassOwnershipAsync = function(_, player, passId)
			task.wait(0.05)
			if self.IsOwnershipDown then error("500: ownership unknown", 0) end
			local key = `{player.UserId}/{passId}`
			local isOwned = self.Passes[key] == true
			return { Owned = isOwned, Active = isOwned or self.Trials[key] == true }
		end
	end
	local services = {
		MarketplaceService = server.Marketplace,
		-- Told to every server up, as Roblox does, half a second later.
		MessagingService = {
			PublishAsync = function(_, topic, data)
				for _, other in self.Servers do
					local heard = other.Topics[topic]
					if not heard or other.IsDead then continue end
					other.Task.delay(0.5, heard, { Data = data })
				end
			end,
			SubscribeAsync = function(_, topic, fn)
				server.Topics[topic] = fn
			end,
		},
		UserService = {
			GetUserInfosByUserIdsAsync = function(_, userIds)
				task.wait(0.05)
				return { { Id = userIds[1], Username = `P{userIds[1]}`, DisplayName = `P{userIds[1]}` } }
			end,
		},
		TeleportService = { TeleportInitFailed = signalOf(task) },
		HttpService = {
			JSONEncode = function(_, value)
				return serde.encode("json", value)
			end,
		},
		DataStoreService = {
			GetDataStore = function(_, name)
				return dataStoreOf(self, server, task, name)
			end,
			GetRequestBudgetForRequestType = function()
				return 100
			end,
		},
		RunService = {
			Heartbeat = { Connect = function() end },
			IsStudio = function()
				return false
			end,
		},
		PolicyService = {
			GetPolicyInfoForPlayerAsync = function(_, player)
				task.wait(0.05)
				if self.Now < self.PolicyDownUntil then error("500: no policy", 0) end
				return { ArePaidRandomItemsRestricted = self.Restricted[player.UserId] == true }
			end,
		},
		Players = {
			GetPlayerByUserId = function(_, userId)
				return server.Players[userId]
			end,
			GetPlayers = function()
				local list = {}
				for _, player in server.Players do
					table.insert(list, player)
				end
				return list
			end,
		},
	}

	local net = { Handlers = {} }
	server.Net = net
	local stubs = {
		["ReplicatedStorage/Packages/Signal"] = {
			new = function()
				return signalOf(task)
			end,
		},
		["ReplicatedStorage/Packages/Ignis"] = {
			Register = function(module)
				table.insert(modules, module)
				return module
			end,
			RegisterLifecycle = function(name)
				return {
					Fire = function(_, ...)
						for _, module in modules do
							if module[name] then task.spawn(module[name], ...) end
						end
					end,
				}
			end,
		},
		["ServerScriptService/GlobalServer/NetworkMeta"] = {
			Server = setmetatable({
				Shop = setmetatable({
					Undelivered = {
						Fire = function(player, productId, gems)
							local card = { UserId = player.UserId, ProductId = productId, Gems = gems, At = self.Now }
							table.insert(self.Cards, card)
						end,
					},
					GiftResult = {
						Fire = function(_, _, name, result)
							table.insert(server.GiftResults, { Name = name, Result = result })
						end,
					},
				}, { __index = silent }),
			}, { __index = silent }),
			Client = setmetatable({}, {
				__index = function()
					return setmetatable({}, {
						__index = function(_, event)
							return {
								On = function(fn)
									net.Handlers[event] = fn
								end,
							}
						end,
					})
				end,
			}),
		},
		[SERVICES .. "EquipmentService"] = setmetatable({
			OpenOutfitSlot = function()
				return true
			end,
			GiveCosmetic = function(profile, name)
				profile.Equipment = profile.Equipment or { Owned = {}, Equipped = {} }
				profile.Equipment.CosmeticsOwned = profile.Equipment.CosmeticsOwned or {}
				profile.Equipment.CosmeticsOwned[name] = true
			end,
		}, { __index = silent }),
	}

	if self.HasEquipment then stubs[SERVICES .. "EquipmentService"] = nil end

	local cache = {}
	local proxyOf
	local env
	local function fileOf(path: string): string?
		if path == "ReplicatedStorage/Packages/DocumentService" then return `{ROOT}/{PACKAGE}/init.luau` end
		local child = string.match(path, "^ReplicatedStorage/Packages/DocumentService/(.+)$")
		if child then return `{ROOT}/{PACKAGE}/{child}.luau` end
		local name = string.match(path, "^" .. SERVICES .. "(.+)$")
		if OTHER and name and fs.isFile(`{OTHER}/{name}.luau`) then return `{OTHER}/{name}.luau` end
		local rest = string.match(path, "^ServerScriptService/GlobalServer/(.+)$")
		if rest then return `{ROOT}/src/Global/Server/{rest}.luau` end
		local lobby = string.match(path, "^ServerScriptService/Server/(.+)$")
		return if lobby then `{ROOT}/src/Lobby/Server/{lobby}.luau` else nil
	end
	local function load(proxy)
		local path = rawget(proxy, "Path")
		if stubs[path] then return stubs[path] end
		if cache[path] then return cache[path] end
		local file = fileOf(path)
		if not file then return H.require(path) end
		local own = setmetatable(table.clone(env), { __index = _G })
		own.script = proxyOf(path)
		cache[path] = luau.load(compiled(file), { debugName = path, environment = own })()
		return cache[path]
	end
	function proxyOf(path: string)
		return setmetatable({ Path = path }, {
			__index = function(_, key)
				if key == "Parent" then return proxyOf(string.match(path, "^(.*)/[^/]+$") :: string) end
				if key == "FindFirstChild" or key == "WaitForChild" then
					return function(_, child)
						return proxyOf(`{path}/{child}`)
					end
				end
				return proxyOf(`{path}/{key}`)
			end,
		})
	end
	env = {
		task = task,
		require = load,
		Enum = Enum,
		warn = function(...)
			table.insert(server.Logs, table.concat({ ... }, " "))
		end,
		print = function() end,
		Instance = {
			new = function()
				return {}
			end,
		},
		typeof = type,
		Random = {
			new = function()
				return {
					NextNumber = function()
						return math.random()
					end,
				}
			end,
		},
		os = {
			clock = function()
				return self.Now
			end,
			time = function()
				return 1_760_000_000 + math.floor(self.Now)
			end,
		},
		game = {
			-- The Lobby (EPlaceIds).
			PlaceId = 105859632802526,
			GetService = function(_, name)
				return services[name] or proxyOf(name)
			end,
			BindToClose = function(_, fn)
				table.insert(server.Closers, fn)
			end,
		},
	}

	server.Database = load(proxyOf(SERVICES .. "DatabaseService"))
	server.Purchases = load(proxyOf(SERVICES .. "PurchasesService"))
	server.Shop = load(proxyOf(SERVICES .. "ShopService"))
	server.Trials = load(proxyOf("ServerScriptService/GlobalServer/Utils/passTrials"))
	if self.HasEmotes then load(proxyOf(SERVICES .. "EmotesService")) end
	server.Modules = modules
	-- The console's `gift`, its commands kept as they are registered (what it only tells is silent).
	server.LoadGift = function()
		for _, name in { "AbilityService", "AchievementsService", "GlobalCommandsService", "LeaderboardService" } do
			stubs[SERVICES .. name] = silent
		end
		stubs["ReplicatedStorage/Types/CommandTypes"] = silent
		local commands = {}
		stubs["ReplicatedStorage/Packages/conch"] = setmetatable({
			register = function(name, command)
				commands[name] = command
			end,
		}, { __index = silent })
		load(proxyOf(SERVICES .. "SaveCommandsService")).OnStart()
		server.Commands = commands
		server.Context = load(proxyOf("ServerScriptService/GlobalServer/Utils/commandContext"))
	end

	server.Purchases.Register(DIALOG_PRODUCT, function(_, profile)
		profile.Gems += DIALOG_GEMS
		return true
	end, true)
	if server.IsMatch then
		registerRun(self, server)
	else
		load(proxyOf("ServerScriptService/Server/Services/UndeliveredService"))
	end
	for _, module in modules do
		if module.OnStart then task.spawn(module.OnStart) end
	end

	return server
end

function World:Crash(server: any)
	server.IsDead = true
	if not server.IsClosed then server.IsCrashed = true end
	for _, receipt in self.Receipts do
		receipt.Running[server] = nil
	end
end

-- The players are let go and the closers run; the process ends when they have, 30 s at most.
function World:Shutdown(server: any)
	server.IsClosed = true
	local left = #server.Closers
	for _, fn in server.Closers do
		server.Task.spawn(function()
			fn()
			left -= 1
			if left > 0 then return end
			self:At(0, nil, function()
				self:Crash(server)
			end)
		end)
	end
	for userId in table.clone(server.Players) do
		self:Leave(server, userId)
	end
	self:At(30, nil, function()
		self:Crash(server)
	end)
end

-- ============================== Roblox ==============================

function World:Deliver(server: any, receipt: any)
	if receipt.IsTold or receipt.Running[server] or server.IsDead then return end
	receipt.Running[server] = true
	server.Task.spawn(function()
		local ok, decision = pcall(server.Marketplace.ProcessReceipt, {
			PurchaseId = receipt.Id,
			PlayerId = receipt.UserId,
			ProductId = receipt.ProductId,
			CurrencySpent = if receipt.IsAd then 0 else 1,
			ProductPurchaseChannel = receipt.Channel or if receipt.IsAd then "AdReward" else "InExperience",
		})
		receipt.Running[server] = nil
		receipt.Answer = if ok then decision else `error ({decision})`
		if not ok or decision ~= "PurchaseGranted" or receipt.IsTold then return end
		receipt.IsTold = true
		-- The rule itself: what Roblox is told was granted is in the DataStore already.
		local stored = self:Stored(receipt.UserId)
		receipt.WasStored = stored ~= nil and table.find(stored.Receipts, receipt.Id) ~= nil
		if not self.IsQuiet then check(receipt.WasStored, `{receipt.Id} told granted and not in the DataStore`) end
	end)
end

function World:Poll(server: any, player: any)
	self:At(POLL_SECONDS, server, function()
		if server.Players[player.UserId] ~= player then return end
		self:DeliverAll(server, player.UserId)
		self:Poll(server, player)
	end)
end

function World:DeliverAll(server: any, userId: number)
	for _, receipt in self.Receipts do
		if receipt.UserId == userId then self:Deliver(server, receipt) end
	end
end

-- `channel`: ProductPurchaseChannel's name, InExperience (or AdReward) by default.
function World:Buy(server: any, userId: number, productId: number, isAd: boolean?, channel: string?)
	local receipt = {
		Id = `r{#self.Receipts + 1}`,
		UserId = userId,
		ProductId = productId,
		IsAd = isAd == true,
		Channel = channel,
		Running = {},
		Effects = {},
	}
	table.insert(self.Receipts, receipt)
	self:DeliverAll(server, userId)
	return receipt
end

-- Asks for `productId` as the HUD does, pays, and closes the dialog `closeAfter` seconds later (nil: never heard of).
function World:BuyInRun(server: any, userId: number, productId: number, closeAfter: number?)
	server.Purchases.Ask(server.Players[userId], productId)
	local receipt = self:Buy(server, userId, productId)
	if closeAfter then
		self:At(closeAfter, server, function()
			server.DialogClosed:Fire(userId, productId, true)
		end)
	end
	return receipt
end

-- PLAY AGAIN: another run on the same server.
function World:PlayAgain(server: any)
	server.Run += 1
	server.IsRunning = true
	server.Purchases.ForgetAsked()
end

-- ============================== Players ==============================

function World:Join(server: any, userId: number)
	local player: any = { UserId = userId, Name = `P{userId}`, DisplayName = `P{userId}`, Parent = server }
	player.Kick = function(_, why)
		table.insert(server.Logs, `kicked: {why}`)
		self:Leave(server, userId)
	end
	player.IsFriendsWithAsync = function(_, otherId)
		server.Task.wait(0.05)
		return not self.Strangers[otherId]
	end
	player.GetPropertyChangedSignal = function()
		return signalOf(server.Task)
	end
	server.Players[userId] = player
	for _, module in server.Modules do
		if module.OnPlayerConnected then server.Task.spawn(module.OnPlayerConnected, player) end
	end
	self:DeliverAll(server, userId)
	if self.HasPoll then self:Poll(server, player) end
	return player
end

function World:Leave(server: any, userId: number)
	local player = server.Players[userId]
	if not player then return end
	server.Players[userId] = nil
	for _, module in server.Modules do
		if module.OnPlayerDisconnected then server.Task.spawn(module.OnPlayerDisconnected, player) end
	end
	player.Parent = nil
end

-- `giver` picks `receiver` for a gift of `offer` and, once the dialog is up, buys it `afterSeconds` later.
function World:Gift(server: any, giver: number, receiver: number, offer: any)
	server.Prompted = nil
	server.Task.spawn(server.Net.Handlers.Gift, server.Players[giver], ShopCore.IndexOf[offer.Name], receiver)
end

function World:StorePath(userId: number): string
	local store = H.require("ReplicatedStorage/GlobalShared/Utils/Functions/getStoreName")()
	return `{store}/{H.require("ServerScriptService/GlobalServer/Utils/userKey").Of(userId)}`
end

function World:Stored(userId: number): any
	local document = self.Data[self:StorePath(userId)]
	return if document then document.data else nil
end

-- Everything up again and a fresh server: both players load, the receipts come, they leave. What is left is for good.
function World:Settle(userIds: { number })
	self.IsDown = false
	self.IsAnswerLost = false
	for _ = 1, 2 do
		local server = self:Start()
		for _, userId in userIds do
			self:Join(server, userId)
		end
		self:Run(90)
		for _, userId in userIds do
			self:Leave(server, userId)
		end
		self:Run(60)
	end
end

local function gemsOf(profile: any): string
	return if profile then `{profile.Gems} Gems` else "nothing"
end

local function told(receipt: any): string
	return if receipt.IsTold then "granted" else `nothing yet (last answer {receipt.Answer or "none"})`
end

-- ============================== The cases ==============================

local A, B, C = 1, 2, 3

local function case(name: string, fn: () -> ())
	print(`\n{name}`)
	fn()
end

local function say(when: string, world: any, server: any?, receipt: any)
	local profile = if server
			and not server.IsDead
			and server.Players[receipt.UserId]
		then server.Database.Get(server.Players[receipt.UserId])
		else nil
	print(
		string.format(
			"    %-34s here: %-12s saved: %-12s Roblox told: %s",
			when,
			gemsOf(profile),
			gemsOf(world:Stored(receipt.UserId)),
			told(receipt)
		)
	)
end

local function open(hasPoll: boolean?): (any, any)
	local world = World.new(hasPoll)
	local server = world:Start()
	world:Join(server, A)
	world:Run(5)
	return world, server
end

local function finish(world: any, receipts: { any }, gems: number)
	world:Settle({ A })
	for _, receipt in receipts do
		check(receipt.IsTold, `{receipt.Id} never granted`)
	end
	local held = world:Stored(A).Gems
	say("in the end", world, nil, receipts[1])
	check(held == gems, `{held} Gems held, {gems} paid for`)
end

case("A purchase: instant, then told", function()
	local world, server = open()
	local receipt = world:Buy(server, A, SMALL.ProductId)
	say("the same frame", world, server, receipt)
	check(server.Database.Get(server.Players[A]).Gems == SMALL_GEMS, "not granted at once")
	check(not receipt.IsTold, "told before the save")
	world:Run(1)
	say("a second later", world, server, receipt)
	check(receipt.IsTold, "not told within a second")
	finish(world, { receipt }, SMALL_GEMS)
end)

for _, after in { 0, 0.05, 0.15, 0.25, 30 } do
	case(`The server crashes {after} s after the purchase`, function()
		local world, server = open(false)
		local receipt = world:Buy(server, A, SMALL.ProductId)
		world:Run(after)
		world:Crash(server)
		say("crashed", world, server, receipt)
		local nextServer = world:Start()
		world:Join(nextServer, A)
		world:Run(30)
		say("30 s into the next server", world, nextServer, receipt)
		check(receipt.IsTold, "the next server did not answer it")
		finish(world, { receipt }, SMALL_GEMS)
	end)
end

case("Five receipts close together", function()
	local world, server = open()
	world:Run(10)
	local path = world:StorePath(A)
	local writes = #world.Writes[path]
	local receipts = {}
	for index = 1, 5 do
		receipts[index] = world:Buy(server, A, SMALL.ProductId)
		world:Run(0.5)
	end
	world:Run(12)
	local times = world.Writes[path]
	local apart = if #times > 1 then times[#times] - times[#times - 1] else 0
	print(string.format("    %d writes for 5 receipts, %.1f s apart", #times - writes, apart))
	check(#times - writes <= 2, "more than two writes")
	check(apart >= 5.9, "two writes closer than 6 s")
	finish(world, receipts, 5 * SMALL_GEMS)
end)

case("The DataStore is down, then back, same server", function()
	local world, server = open()
	world.IsDown = true
	local receipt = world:Buy(server, A, SMALL.ProductId)
	world:Run(60)
	say("down for 60 s", world, server, receipt)
	check(not receipt.IsTold, "told with nothing saved")
	check(server.Database.Get(server.Players[A]).Gems == SMALL_GEMS, "granted again by a retry")
	world.IsDown = false
	world:Run(40)
	say("back for 40 s", world, server, receipt)
	check(receipt.IsTold, "not answered once it was back")
	finish(world, { receipt }, SMALL_GEMS)
end)

case("The DataStore is down and the server crashes", function()
	local world, server = open()
	world.IsDown = true
	local receipt = world:Buy(server, A, SMALL.ProductId)
	world:Run(60)
	world:Crash(server)
	world.IsDown = false
	say("crashed", world, server, receipt)
	finish(world, { receipt }, SMALL_GEMS)
end)

case("The write goes through and its answer is lost, then a crash", function()
	local world, server = open()
	world.IsAnswerLost = true
	local receipt = world:Buy(server, A, SMALL.ProductId)
	world:Run(40)
	say("every answer lost", world, server, receipt)
	world:Crash(server)
	finish(world, { receipt }, SMALL_GEMS)
end)

case("The player leaves in the same frame, and while the save waits its turn", function()
	for _, after in { 0, 2 } do
		local world, server = open()
		local first = if after > 0 then world:Buy(server, A, SMALL.ProductId) else nil
		world:Run(after)
		local receipt = world:Buy(server, A, SMALL.ProductId)
		world:Leave(server, A)
		world:Run(5)
		say(`left {after} s after another`, world, server, receipt)
		finish(world, { receipt, first }, if first then 2 * SMALL_GEMS else SMALL_GEMS)
	end
end)

case("The server shuts down with receipts waiting", function()
	local world, server = open()
	local receipts = { world:Buy(server, A, SMALL.ProductId) }
	world:Run(1)
	-- One waits its turn to be saved, one waits on its dialog.
	table.insert(receipts, world:Buy(server, A, SMALL.ProductId))
	table.insert(receipts, world:Buy(server, A, DIALOG_PRODUCT))
	world:Run(0.1)
	world:Shutdown(server)
	world:Run(40)
	for _, receipt in receipts do
		say(`shut down, {receipt.Id}`, world, server, receipt)
	end
	finish(world, receipts, 2 * SMALL_GEMS + DIALOG_GEMS)
end)

case(
	"A close that fails, another server takes the lock, plays and closes, and the first one's autosave wakes",
	function()
		local world, server = open()
		world:Run(10)
		world.IsDown = true
		local receipt = world:Buy(server, A, SMALL.ProductId)
		world:Leave(server, A)
		world:Run(40)
		world.IsDown = false
		say("the close failed", world, server, receipt)
		local other = world:Start()
		world:Join(other, A)
		world:Run(30)
		say("in the other server", world, other, receipt)
		local second = world:Buy(other, A, SMALL.ProductId)
		world:Run(10)
		world:Leave(other, A)
		world:Run(5)
		say("both bought, left", world, nil, second)
		world:Run(400)
		say("after the first one's autosaves", world, nil, second)
		finish(world, { receipt, second }, 2 * SMALL_GEMS)
	end
)

case("Two receipts waiting on their dialogs at once", function()
	local world, server = open()
	local receipts = { world:Buy(server, A, DIALOG_PRODUCT), world:Buy(server, A, DIALOG_PRODUCT) }
	world:Run(1)
	server.DialogClosed:Fire(A, DIALOG_PRODUCT, true)
	world:Run(25)
	for _, receipt in receipts do
		say(`{receipt.Id}`, world, server, receipt)
		check(receipt.IsTold, `{receipt.Id} was left waiting`)
	end
	finish(world, receipts, 2 * DIALOG_GEMS)
end)

-- ---- What is bought for a run ----

-- A match with A in it, a moment into its run.
local function openRun(hasPoll: boolean?): (any, any)
	local world = World.new(hasPoll)
	local server = world:Start(true)
	world:Join(server, A)
	world:Run(8)
	return world, server
end

-- Everybody through a lobby twice: what `receipt` left its buyer with, as it is printed.
local function settled(world: any, what: string, receipts: { any }, effects: number, gems: number)
	world:Settle({ A })
	local used = 0
	for _, receipt in receipts do
		used += #receipt.Effects
		check(receipt.IsTold, `{receipt.Id} never granted`)
	end
	local held = world:Stored(A).Gems
	print(string.format("    %-58s effects: %d, Gems: %d", what, used, held))
	check(used == effects, `{used} effects, {effects} expected`)
	check(held == gems, `{held} Gems, {gems} expected`)
end

case("Every run's product: priced in RunProductsCore, given by MatchService for its own run only", function()
	local match = fs.readFile(`{ROOT}/src/Game/Server/Services/MatchService.luau`)
	check(not string.find(match, "PurchasesService.Register(", 1, true), "MatchService registers one for any run")
	for name in RunProductsCore.ROBUX do
		-- The revives and the doublings are registered in loops over their lists.
		local isListed = table.find(RunProductsCore.REVIVES, EProducts[name]) ~= nil
			and string.find(match, "in RunProductsCore.REVIVES do", 1, true) ~= nil
		local isDouble = RunProductsCore.DoubleCapOf(name) ~= nil
			and string.find(match, "in doubleGems.ProductIds() do", 1, true) ~= nil
		local isThere = string.find(match, `%(EProducts%.{name}%f[%W]`) ~= nil
			or (name == "RunWeapon" and string.find(match, "(WeaponPadCore.PRODUCT", 1, true) ~= nil)
			or isListed
			or isDouble
		check(isThere, `{name} is not registered by MatchService`)
	end
end)

case("A nuke that goes off: used, saved, told, and nothing more in the lobby", function()
	local world, server = openRun()
	local receipt = world:BuyInRun(server, A, EProducts.NukeAll, 1)
	world:Run(5)
	check(receipt.IsTold and #receipt.Effects == 1, "not used and told within 5 s")
	settled(world, "used", { receipt }, 1, 0)
	check(#world.Cards == 0, "the lobby told of it")
end)

case(
	"The server crashes at each step of a nuke: its effect or its Gems, both only when its save never went in",
	function()
		local worth = worthOf(EProducts.NukeAll)
		local counts = { ["not used, Gems"] = 0, ["used, saved, no Gems"] = 0, ["used, lost with the crash, Gems"] = 0 }
		for step = 0, 120 do
			local world, server = openRun(step % 2 == 0)
			local receipt = world:BuyInRun(server, A, EProducts.NukeAll, 1)
			world:Run(step * 0.02)
			local stored = world:Stored(A)
			local isSaved = table.find(stored.Receipts, receipt.Id) ~= nil
			local isUsed = #receipt.Effects > 0
			world:Crash(server)
			world:Settle({ A })
			local held = world:Stored(A).Gems
			local what = if not isUsed
				then "not used, Gems"
				elseif isSaved then "used, saved, no Gems"
				else "used, lost with the crash, Gems"
			counts[what] += 1
			check(held == (if isSaved then 0 else worth), `crash at {step * 0.02} s ({what}): {held} Gems`)
			check(receipt.IsTold and #receipt.Effects <= 1, `crash at {step * 0.02} s: {#receipt.Effects} effects`)
			check(#world.Cards == (if isSaved then 0 else 1), `crash at {step * 0.02} s: {#world.Cards} cards`)
		end
		for what, count in counts do
			print(string.format("    %-40s %d crashes", what, count))
			check(count > 0, `no crash landed on "{what}"`)
		end
	end
)

case("Bought, and the run is over before it can be given", function()
	local world, server = openRun()
	server.IsRunning = false
	local receipt = world:BuyInRun(server, A, EProducts.HealAll, 1)
	world:Run(5)
	check(not receipt.IsTold, "told with nothing given")
	settled(world, "paid in the lobby", { receipt }, 0, worthOf(EProducts.HealAll))
	check(#world.Cards == 1 and world.Cards[1].Gems == worthOf(EProducts.HealAll), "no card, or a wrong one")
end)

case("Left over from another run and a match is reached first: it never goes off there", function()
	for _, hasPoll in { true, false } do
		local world, server = openRun(hasPoll)
		local old = world:BuyInRun(server, A, EProducts.NukeAll, 5)
		world:Run(1)
		world:Crash(server)
		local nextMatch = world:Start(true)
		world:Join(nextMatch, A)
		world:Run(60)
		check(#old.Effects == 0, "it went off by itself")
		-- The dialog of another opened and turned down, which sends what is pending again.
		nextMatch.Purchases.Ask(nextMatch.Players[A], EProducts.NukeAll)
		world:DeliverAll(nextMatch, A)
		nextMatch.DialogClosed:Fire(A, EProducts.NukeAll, false)
		world:Run(30)
		check(#old.Effects == 0, "it went off as another was turned down")
		local new = world:BuyInRun(nextMatch, A, EProducts.NukeAll, 1)
		world:Run(30)
		check(#new.Effects == 1 and #old.Effects == 0, "the one bought here is not the one used")
		settled(world, "the old one paid, the new one used", { old, new }, 1, worthOf(EProducts.NukeAll))
	end
end)

case("PLAY AGAIN: what the last run never gave does not go off in the next", function()
	local world, server = openRun()
	server.HasMonsters = false
	local old = world:BuyInRun(server, A, EProducts.NukeAll, 1)
	world:Run(5)
	-- And one whose dialog is still up as the run starts over.
	local under = world:BuyInRun(server, A, EProducts.HealAll, 6)
	world:Run(1)
	server.HasMonsters = true
	world:PlayAgain(server)
	world:Run(60)
	check(#old.Effects == 0 and #under.Effects == 0, "it went off in the next run")
	local new = world:BuyInRun(server, A, EProducts.NukeAll, 1)
	world:Run(30)
	local gems = worthOf(EProducts.NukeAll) + worthOf(EProducts.HealAll)
	settled(world, "two paid, the new one used", { old, under, new }, 1, gems)
end)

case("In its own run, one that had to wait is still given", function()
	local world, server = openRun()
	server.HasMonsters = false
	local receipt = world:BuyInRun(server, A, EProducts.NukeAll, 1)
	world:Run(15)
	check(#receipt.Effects == 0, "used with nothing to kill")
	server.HasMonsters = true
	world:Run(15)
	settled(world, "used once there were monsters", { receipt }, 1, 0)
end)

case("QUICK REVIVE: before the dialog's OK under a boss, after it otherwise, beaten to it by a free one", function()
	for _, isClaimed in { true, false } do
		local world, server = openRun()
		server.IsDown[A], server.IsClaimed = true, isClaimed
		local receipt = world:BuyInRun(server, A, EProducts.QuickRevive, 3)
		world:Run(0.5)
		check((#receipt.Effects == 1) == isClaimed, "the wrong side of its dialog")
		world:Run(5)
		settled(world, if isClaimed then "a boss on them" else "down", { receipt }, 1, 0)
	end
	local world, server = openRun()
	server.IsDown[A] = true
	local receipt = world:BuyInRun(server, A, EProducts.QuickRevive, 3)
	server.IsDown[A] = false
	world:Run(10)
	settled(world, "up already, never down again", { receipt }, 0, worthOf(EProducts.QuickRevive))
end)

case("An effect once through an outage, and its answer once it is over", function()
	local world, server = openRun()
	world.IsDown = true
	local receipt = world:BuyInRun(server, A, EProducts.GoldPackSmall, 1)
	world:Run(60)
	check(#receipt.Effects == 1 and not receipt.IsTold, "not used once, or told with nothing saved")
	world.IsDown = false
	world:Run(60)
	check(receipt.IsTold, "not told once it was back")
	settled(world, "used", { receipt }, 1, 0)
end)

case("The lobby pays through an outage and a crash of its own", function()
	local world, server = openRun()
	server.IsRunning = false
	local receipt = world:BuyInRun(server, A, EProducts.RunWeapon, 1)
	world:Run(5)
	world:Leave(server, A)
	world:Run(5)
	local lobby = world:Start()
	world:Join(lobby, A)
	world:Run(0.5)
	world.IsDown = true
	world:Run(60)
	world:Crash(lobby)
	settled(world, "paid once", { receipt }, 0, worthOf(EProducts.RunWeapon))
end)

case("The buyer hops to the lobby with the dialog still up in the match", function()
	for _, after in { 0, 0.5, 2, 9.9, 10.1, 10.3 } do
		local world, server = openRun()
		local receipt = world:BuyInRun(server, A, EProducts.NukeAll, nil)
		world:Run(after)
		local isUsed = #receipt.Effects > 0
		world:Leave(server, A)
		local lobby = world:Start()
		world:Join(lobby, A)
		world:Run(30)
		local gems = if isUsed then 0 else worthOf(EProducts.NukeAll)
		settled(world, `left {after} s after paying`, { receipt }, if isUsed then 1 else 0, gems)
	end
end)

case("Four left by one crash: paid together, as the player joins", function()
	local world, server = openRun()
	local receipts, gems = {}, 0
	for index, name in { "NukeAll", "HealAll", "GoldPackLarge", "ChargeUltimate" } do
		receipts[index] = world:BuyInRun(server, A, EProducts[name], nil)
		gems += worthOf(EProducts[name])
	end
	world:Crash(server)
	local lobby = world:Start()
	world:Join(lobby, A)
	world:Run(40)
	local first, last = world.Cards[1], world.Cards[#world.Cards]
	print(string.format("    %d told, %.2f s apart", #world.Cards, last.At - first.At))
	check(#world.Cards == 4 and last.At - first.At < 0.3, "not told together")
	settled(world, "paid", receipts, 0, gems)
end)

case("DOUBLE YOUR GEMS, bought or by its ad, under the results or never given", function()
	local double = EProducts.DoubleGemsLarge
	local world, server = openRun()
	server.IsRunning, server.RunGems = false, 300
	local receipt = world:BuyInRun(server, A, double, 1)
	world:Run(5)
	settled(world, "bought, doubled", { receipt }, 1, 300)
	-- Never given, a doubling pays what it would have doubled up to where the next tier starts (RunProductsCore
	-- .DoubleCapOf: the large 2,499), the dearest however much, and at least its price.
	local ultra = EProducts.DoubleGemsUltra
	local cases = {
		{ Product = double, Last = 150, Pays = 150 },
		{ Product = double, Last = 5000, Pays = 2499 },
		{ Product = ultra, Last = 50000, Pays = 50000 },
		{ Product = double, Pays = 0 },
	}
	for _, at in cases do
		for _, isAd in { true, false } do
			world, server = openRun()
			server.Database.Update(server.Players[A], function(profile)
				if at.Last then profile.LastMatch = { Gems = at.Last } end
				return true
			end)
			server.Purchases.Ask(server.Players[A], at.Product)
			receipt = world:Buy(server, A, at.Product, isAd)
			world:Leave(server, A)
			world:Run(5)
			local how = `{if isAd then "its ad" else "bought"}, left; the last run's Gems: {at.Last or "none"}`
			settled(world, how, { receipt }, 0, if isAd then at.Pays else math.max(at.Pays, worthOf(at.Product)))
		end
	end

	-- A run's Gems are doubled once: the second bought for the same run pays its price.
	world, server = openRun()
	server.Database.Update(server.Players[A], function(profile)
		profile.LastMatch = { Gems = 50000 }
		return true
	end)
	local pair = {}
	for index = 1, 2 do
		server.Purchases.Ask(server.Players[A], ultra)
		pair[index] = world:Buy(server, A, ultra)
	end
	world:Leave(server, A)
	world:Run(5)
	settled(world, "two for one run", pair, 0, 50000 + worthOf(ultra))
end)

case("Bought on the game's own page, so a lobby has it first", function()
	local world, server = open()
	local receipt = world:Buy(server, A, EProducts.NukeAll)
	world:Run(5)
	settled(world, "paid", { receipt }, 0, worthOf(EProducts.NukeAll))
end)

case("Outfit slots up to the last, and one past it (EquipmentService itself)", function()
	local world = World.new()
	world.HasEquipment = true
	local server = world:Start()
	world:Join(server, A)
	world:Run(5)
	local receipts = {}
	local sold = EquipmentCore.OUTFITS - EquipmentCore.FREE_OUTFITS - #EquipmentCore.REWARD_OUTFITS
	for index = 1, sold + 1 do
		receipts[index] = world:Buy(server, A, EProducts.OutfitSlot)
		server.DialogClosed:Fire(A, EProducts.OutfitSlot, true)
		world:Run(8)
	end
	for _, err in server.Errors do
		check(false, err)
	end
	local slots = EquipmentCore.OutfitSlotsOf(world:Stored(A).Equipment)
	check(slots == EquipmentCore.FREE_OUTFITS + sold, `{slots} slots`)
	for _, reward in EquipmentCore.REWARD_OUTFITS do
		check(not EquipmentCore.IsOutfitOpen(world:Stored(A).Equipment, reward.Slot), `slot {reward.Slot} was bought`)
	end
	check(#world.Cards == 1 and world.Cards[1].ProductId == EProducts.OutfitSlot, "not told once")
	settled(
		world,
		`{sold} slots opened, one more paid`,
		receipts,
		0,
		ShopCore.RobuxToGems(EquipmentCore.OUTFIT_SLOT_ROBUX)
	)
end)

case("Slots of the emote wheel up to the last, and one past it (EmotesService itself)", function()
	local world = World.new()
	world.HasEmotes = true
	local server = world:Start()
	world:Join(server, A)
	world:Run(5)
	local receipts = {}
	local sold = EmotesCore.SLOTS - EmotesCore.FREE_SLOTS - #EmotesCore.REWARD_SLOTS
	for index = 1, sold + 1 do
		receipts[index] = world:Buy(server, A, EProducts.EmoteSlot)
		server.DialogClosed:Fire(A, EProducts.EmoteSlot, true)
		world:Run(8)
	end
	for _, err in server.Errors do
		check(false, err)
	end
	local slots = EmotesCore.SlotsOf(world:Stored(A).Emotes)
	check(slots == EmotesCore.FREE_SLOTS + sold, `{slots} slots`)
	for _, reward in EmotesCore.REWARD_SLOTS do
		check(not EmotesCore.IsOpen(world:Stored(A).Emotes, reward.Slot), `slot {reward.Slot} was bought`)
	end
	check(#world.Cards == 1 and world.Cards[1].ProductId == EProducts.EmoteSlot, "not told once")
	settled(world, `{sold} slots opened, one more paid`, receipts, 0, ShopCore.RobuxToGems(EmotesCore.SLOT_ROBUX))
end)

case("The console's `gift everything`: all of it once, no Gems paid in place of a thing, nothing put on", function()
	local world = World.new()
	world.HasEquipment = true
	local server = world:Start()
	local player = world:Join(server, A)
	world:Run(5)
	server.LoadGift()
	local before = copy(server.Database.Get(player))
	local function press(): any
		return server.Context.Run(player, server.Commands.gift.callback, { "everything", `@{player.Name}` })
	end
	local first = press()
	world:Run(5)
	print(`    first: {first.Text}`)
	check(first.IsOk, first.Text)

	local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
	local LoadoutCore = H.require("ReplicatedStorage/GlobalShared/Core/LoadoutCore")
	local AbilitiesCore = H.require("ReplicatedStorage/GlobalShared/Core/AbilitiesCore")
	local TitlesCore = H.require("ReplicatedStorage/GlobalShared/Core/TitlesCore")
	local profile = server.Database.Get(player)
	for _, gun in DataCore.Weapons.All do
		check(LoadoutCore.LevelOf(profile.Loadout.Owned, gun) == LoadoutCore.MAX_LEVEL, `{gun.Name} is not maxed`)
	end
	check(profile.Loadout.HasGold, "no gold skins")
	for _, class in DataCore.Classes.All do
		check(table.find(profile.OwnedClasses, class.Id), `no {class.Name}`)
		for _, level in AbilitiesCore.SlotLevels(profile.AbilityLevels, class) do
			check(level == AbilitiesCore.MAX_LEVEL, `{class.Name} is not maxed`)
		end
	end
	for _, item in DataCore.Equipment.All do
		check(EquipmentCore.IsOwned(profile.Equipment, item), `no {item.Name}`)
	end
	for _, cosmetic in DataCore.Cosmetics.All do
		local isOwned = profile.Equipment.CosmeticsOwned[cosmetic.Name] == true
		check(isOwned == (cosmetic.Leaderboard == nil), `{cosmetic.Name}: owned {isOwned}`)
	end
	for _, title in TitlesCore.TITLES do
		check(TitlesCore.Owns(profile, title), `no title {title.Name}`)
	end
	local gems = 0
	for _, offer in ShopCore.OFFERS do
		if not ShopCore.IsKept(offer) then continue end
		check(ShopCore.HasPass(profile, offer.Name), `no {offer.Name}`)
		for _, content in offer.Contents do
			if content.Kind == "Gems" then
				gems += content.Amount
			end
		end
	end
	local paid = profile.Gems - before.Gems
	print(`    Gems: {paid}, the bundles' own {gems}`)
	check(paid == gems, "Gems paid in place of something")
	check(next(profile.Equipment.Equipped) == nil and profile.Equipment.Looks == nil, "something was put on")

	local second = press()
	world:Run(5)
	print(`    again: {second.Text}`)
	check(not second.IsOk and server.Database.Get(player).Gems == profile.Gems, "a second press gave something")
	for _, err in server.Errors do
		check(false, err)
	end
end)

-- The giver picks, the dialog comes up, they pay. `crashAfter`: from the payment, nil for none.
local function giftCase(crashAfter: number?, whose: string?)
	local world, server = open()
	world:Join(server, B)
	world:Run(10)
	world:Gift(server, A, B, SMALL)
	world:Run(2)
	check(server.Prompted ~= nil, "the gift was never prompted")
	local receipt = world:Buy(server, A, SMALL.GiftProductId)
	if crashAfter then
		world:Run(crashAfter)
		world:Crash(server)
	else
		world:Run(5)
		check(server.Database.Get(server.Players[B]).Gems == SMALL_GEMS, "the receiver has nothing 5 s later")
	end
	world:Settle({ A, B })
	local giver, receiver = world:Stored(A).Gems, world:Stored(B).Gems
	local box = world.Data[`{string.gsub(world:StorePath(B), "/.*", "")}_Gifts/User_{B}`]
	if whose then
		local words = "    %-34s giver: %d Gems, receiver: %d Gems, Roblox told: %s"
		print(string.format(words, whose, giver, receiver, told(receipt)))
	end
	check(receipt.IsTold, "the gift was never answered")
	check(giver == 0 and receiver == SMALL_GEMS, "the gift is not exactly where it was sent")
	check(not box or #box == 0, "the inbox still holds it")
end

case("A gift, and the server they are both on crashing at each step", function()
	giftCase(nil, "no crash")
	-- Past the 6 s the receipt's save may wait after the pick's, and every write that follows it.
	for step = 0, 160 do
		local after = step * 0.05
		giftCase(after, if step % 20 == 0 then string.format("crashed %.1f s after paying", after) else nil)
	end
end)

-- What the giver was last told of a gift (EGiftResult), nil for nothing yet.
local function lastResult(server: any): number?
	local last = server.GiftResults[#server.GiftResults]
	return if last then last.Result else nil
end

-- `A` in a server, `B` (who has played and left) nowhere, or in a lobby of their own.
local function apart(isElsewhere: boolean?): (any, any, any)
	local world = World.new()
	world:Settle({ B })
	local server = world:Start()
	world:Join(server, A)
	local other = if isElsewhere then world:Start() else nil
	if other then world:Join(other, B) end
	world:Run(10)
	return world, server, other
end

local function boxOf(world: any): { any }
	return world.Data[`{string.gsub(world:StorePath(B), "/.*", "")}_Gifts/User_{B}`] or {}
end

case("A gift to a friend who is not in the server: who may be sent one", function()
	local world, server = apart()
	world:Gift(server, A, B, SMALL)
	world:Run(3)
	check(server.Prompted ~= nil, "an absent friend's gift was never prompted")

	world.Strangers[B] = true
	world:Gift(server, A, B, SMALL)
	world:Run(3)
	check(server.Prompted == nil and lastResult(server) == EGiftResult.Left, "sent to somebody who is no friend")
	world.Strangers[B] = nil

	world:Gift(server, A, 77, SMALL)
	world:Run(3)
	check(server.Prompted == nil and lastResult(server) == EGiftResult.NeverPlayed, "sent to one who never played")

	for _, bad in { 0 / 0, -5, 1.5, math.huge } do
		world:Gift(server, A, bad, SMALL)
		world:Run(3)
		check(server.Prompted == nil and lastResult(server) == EGiftResult.Left, `{bad} was taken for a player`)
	end
	for _, err in server.Errors do
		check(false, err)
	end
	print("    a friend who has played: prompted; a stranger, a newcomer, a made up id: refused")
end)

case("A paid random item as a gift: only for somebody who may have it, here or away, and never paid as Gems", function()
	local luck = ShopCore.ByName.Luck
	local function ask(world: any, server: any): (boolean, number?)
		world:Gift(server, A, B, luck)
		world:Run(8)
		return server.Prompted ~= nil, lastResult(server)
	end

	local world, server = apart()
	check(world:Stored(B).IsRandomRestricted == false, "Roblox's word is not in their save")
	check(ask(world, server), "refused for a friend away who may have it")
	world:Buy(server, A, luck.GiftProductId)
	world:Run(20)
	world:Settle({ A, B })
	local stored = world:Stored(B)
	check(stored.Entitlements.Luck == true and stored.Gems == 0, "a friend away did not get the pass itself")

	-- Restricted: away, and in the giver's server.
	world = World.new()
	world.Restricted[B] = true
	world:Settle({ B })
	server = world:Start()
	world:Join(server, A)
	world:Run(10)
	local isAsked, result = ask(world, server)
	check(not isAsked and result == EGiftResult.NotAllowed, "sold for a friend away who may not have it")
	world:Join(server, B)
	world:Run(10)
	isAsked, result = ask(world, server)
	check(not isAsked and result == EGiftResult.NotAllowed, "sold for somebody here who may not have it")

	-- A save from before the word was kept.
	world, server = apart()
	world.Data[world:StorePath(B)].data.IsRandomRestricted = nil
	isAsked, result = ask(world, server)
	check(not isAsked and result == EGiftResult.NotAllowed, "sold with nothing known of them")

	-- The giver restricted.
	world = World.new()
	world.Restricted[A] = true
	world:Settle({ B })
	server = world:Start()
	world:Join(server, A)
	world:Run(10)
	isAsked, result = ask(world, server)
	check(not isAsked and result == EGiftResult.NotAllowed, "sold to a giver who may not buy it")
	print("    allowed: the pass itself; restricted, unknown, or a restricted giver: refused before paying")
end)

case("A gift to a friend offline, the giver's server crashing at each step: theirs as they next join, once", function()
	for step = 0, 32 do
		local world, server = apart()
		world:Gift(server, A, B, SMALL)
		world:Run(3)
		local receipt = world:Buy(server, A, SMALL.GiftProductId)
		if step > 0 then
			world:Run(step * 0.25)
			world:Crash(server)
		else
			world:Run(30)
			check(lastResult(server) == EGiftResult.Sent, "the giver was not told")
			check(server.GiftResults[#server.GiftResults].Name == `P{B}`, "the giver was not told who")
			check(#boxOf(world) == 1 and world:Stored(B).Gems == 0, "it did not wait in the inbox")
		end
		world:Settle({ A, B })
		check(receipt.IsTold, "never answered")
		check(world:Stored(A).Gems == 0 and world:Stored(B).Gems == SMALL_GEMS, `step {step}: not exactly theirs`)
		check(#boxOf(world) == 0, "the inbox still holds it")
	end
end)

case("A gift to a friend in another lobby: there while they stand in it", function()
	local world, server, other = apart(true)
	world:Gift(server, A, B, SMALL)
	world:Run(3)
	local receipt = world:Buy(server, A, SMALL.GiftProductId)
	world:Run(20)
	check(other.Database.Get(other.Players[B]).Gems == SMALL_GEMS, "they have nothing 20 s later")
	world:Settle({ A, B })
	check(receipt.IsTold and world:Stored(B).Gems == SMALL_GEMS, "not granted exactly once")
end)

case("Slots and black market weapons as gifts, and one more than can be held", function()
	local LoadoutCore = H.require("ReplicatedStorage/GlobalShared/Core/LoadoutCore")
	local slot, weapon = ShopCore.ByName.EmoteSlot, ShopCore.ByName.Whip
	local world, server = apart()
	-- Two givers' dialogs up at once for the weapon: neither is paid for as the other is checked, so the second finds
	-- it owned.
	world:Join(server, C)
	world:Run(10)
	for _, giver in { A, C } do
		world:Gift(server, giver, B, weapon)
		world:Run(8)
		check(server.Prompted ~= nil, "the weapon: not prompted")
	end
	for _, giver in { A, C } do
		world:Buy(server, giver, weapon.GiftProductId)
		world:Run(20)
	end
	world:Gift(server, A, B, slot)
	world:Run(8)
	check(server.Prompted ~= nil and server.Prompted.ProductId == slot.GiftProductId, "the slot: not prompted")
	world:Buy(server, A, slot.GiftProductId)
	world:Run(20)
	world:Gift(server, A, B, weapon)
	world:Run(8)
	check(server.Prompted == nil and lastResult(server) == EGiftResult.HasIt, "a weapon waiting for them was sold")
	world:Settle({ A, B })
	local stored = world:Stored(B)
	check(EmotesCore.SlotsOf(stored.Emotes) == EmotesCore.FREE_SLOTS + 1, "the emote slot is not open")
	check(LoadoutCore.LevelOf(stored.Loadout.Owned, LoadoutCore.ByName.Whip) == 1, "the weapon is not theirs")
	print(`    a slot, a weapon, and the same weapon again: {stored.Gems} Gems in its place`)
	check(stored.Gems == ShopCore.RobuxToGems(weapon.Robux), "the second weapon was not paid as its Robux")
	check(world:Stored(A).Gems == 0, "the giver was paid")

	server = world:Start()
	world:Join(server, A)
	world:Run(10)
	world:Gift(server, A, B, weapon)
	world:Run(3)
	check(server.Prompted == nil and lastResult(server) == EGiftResult.HasIt, "a weapon they own was sold")
end)

case("Slots as gifts: none past those sold, here, away or waiting, and never a level's", function()
	for _, name in { "EmoteSlot", "OutfitSlot" } do
		local slot = ShopCore.ByName[name]
		local isEmote = name == "EmoteSlot"
		local sold = if isEmote
			then EmotesCore.SLOTS - EmotesCore.FREE_SLOTS - #EmotesCore.REWARD_SLOTS
			else EquipmentCore.OUTFITS - EquipmentCore.FREE_OUTFITS - #EquipmentCore.REWARD_OUTFITS
		-- Bought by themselves first, from none to all; then gifts until one is refused, them away or here.
		for own = 0, sold do
			for _, isHere in { false, true } do
				local world = World.new()
				world.HasEquipment, world.HasEmotes = true, true
				world:Settle({ B })
				local data = world.Data[world:StorePath(B)].data
				if isEmote then
					data.Emotes = data.Emotes or {}
					for _ = 1, own do
						EmotesCore.Open(data.Emotes)
					end
				else
					data.Equipment = data.Equipment or { Owned = {}, Equipped = {} }
					data.Equipment.OutfitSlots = own
				end
				local server = world:Start()
				world:Join(server, A)
				if isHere then world:Join(server, B) end
				world:Run(10)

				local given = 0
				while given <= sold do
					world:Gift(server, A, B, slot)
					world:Run(8)
					if not server.Prompted then break end
					world:Buy(server, A, slot.GiftProductId)
					-- Asked again at once, before the first is delivered.
					world:Run(if given % 2 == 0 then 1 else 20)
					given += 1
				end
				local label = `{name}, {own} bought, {if isHere then "here" else "away"}`
				check(given == sold - own, `{label}: {given} gifts sold`)
				check(lastResult(server) == EGiftResult.HasIt, `{label}: not told they have it`)
				world:Run(30)
				world:Settle({ A, B })
				local stored = world:Stored(B)
				check(stored.Gems == 0 and world:Stored(A).Gems == 0, `{label}: paid as Gems`)
				if isEmote then
					check(EmotesCore.LeftToBuy(stored.Emotes) == 0, `{label}: one left closed`)
					for _, reward in EmotesCore.REWARD_SLOTS do
						check(not EmotesCore.IsOpen(stored.Emotes, reward.Slot), `{label}: a level's opened`)
					end
				else
					check(stored.Equipment.OutfitSlots == sold, `{label}: {stored.Equipment.OutfitSlots} open`)
					for _, reward in EquipmentCore.REWARD_OUTFITS do
						check(
							not EquipmentCore.IsOutfitOpen(stored.Equipment, reward.Slot),
							`{label}: a level's opened`
						)
					end
				end
			end
		end
	end
end)

case("A game pass with Gems in it: the server crashes after the grant, then it syncs on every load", function()
	local world, server = open()
	world.Passes[`{A}/{STARTER.GamePassId}`] = true
	server.PassBought:Fire(server.Players[A], STARTER.GamePassId, true)
	world:Run(1)
	local gems = server.Database.Get(server.Players[A]).Gems
	print(`    bought: {gems} Gems here, {gemsOf(world:Stored(A))} saved`)
	world:Crash(server)
	world:Settle({ A })
	print(`    after a crash and two loads: {gemsOf(world:Stored(A))} saved`)
	check(gems > 0 and world:Stored(A).Gems == gems, "its contents were not given exactly once")
	check(world:Stored(A).Entitlements.StarterPack, "the pass is not held")
end)

case("The Starter Pack by its product: a crash, held after it, and a second copy paid as Gems", function()
	local world, server = open()
	local receipt = world:Buy(server, A, STARTER.ProductId)
	local gems = server.Database.Get(server.Players[A]).Gems
	check(gems > 0, "not granted at once")
	world:Run(0.05)
	world:Crash(server)
	world:Settle({ A })
	check(receipt.IsTold, "never answered")
	local stored = world:Stored(A)
	print(`    after a crash: held {stored.Entitlements.StarterPack == true}, {stored.Gems} Gems`)
	check(stored.Entitlements.StarterPack == true and stored.Gems == gems, "its contents were not given exactly once")

	server = world:Start()
	world:Join(server, A)
	world:Run(5)
	world:Buy(server, A, STARTER.ProductId)
	world:Run(5)
	world:Settle({ A })
	local paid = world:Stored(A).Gems - gems
	print(`    bought again: {paid} Gems in its place`)
	check(paid == ShopCore.RobuxToGems(STARTER.Robux), "a second copy was lost")
end)

case("The Starter Pack's clock: from the first lobby after a match, once, and no gift of it past its end", function()
	local world, server = open()
	check(server.Database.Get(server.Players[A]).StarterEndsAt == nil, "started before a match")
	server.Database.Update(server.Players[A], function(profile)
		profile.LastMatch = { Wave = 3 }
		return true
	end)
	world:Leave(server, A)
	world:Run(60)
	world:Settle({ A })
	local endsAt = world:Stored(A).StarterEndsAt
	check(type(endsAt) == "number", "not started after a match")
	world:Settle({ A })
	check(world:Stored(A).StarterEndsAt == endsAt, "started again on the next load")
	print(`    ends at {endsAt}, the same after another load`)

	server = world:Start()
	world:Join(server, A)
	world:Join(server, B)
	world:Run(5)
	local index = table.find(ShopCore.OFFERS, STARTER)
	local function pickIsKept(): boolean
		server.Task.spawn(server.Net.Handlers.Gift, server.Players[A], index, B)
		world:Run(5)
		return server.Database.Get(server.Players[A]).PendingGift ~= nil
	end
	server.Database.Update(server.Players[A], function(profile)
		profile.StarterEndsAt = 1
		return true
	end)
	check(not pickIsKept(), "a gift of it was let through past its end")
	server.Database.Update(server.Players[A], function(profile)
		profile.StarterEndsAt = 1e12
		return true
	end)
	check(pickIsKept(), "a gift of it was refused in its time")
end)

-- A lobby that can tell a trial from a purchase, A in it.
local function openTrials(): (any, any)
	local world = World.new()
	world.CanTellTrials = true
	local server = world:Start()
	world:Join(server, A)
	world:Run(5)
	return world, server
end

local function starterOf(world: any): (boolean, number)
	local stored = world:Stored(A)
	return stored.Entitlements.StarterPack == true, stored.Gems
end

case("A pass's free trial gives nothing; bought during it, it is granted once", function()
	local world, server = openTrials()
	local key = `{A}/{STARTER.GamePassId}`
	world.Trials[key] = true
	-- A trial's start closes the dialog as a purchase.
	server.PassBought:Fire(server.Players[A], STARTER.GamePassId, true)
	world:Run(40)
	check(server.Database.Get(server.Players[A]).Gems == 0, "the trial's start paid its contents")
	world:Settle({ A })
	local isHeld, gems = starterOf(world)
	print(`    on trial, after two loads: held {isHeld}, {gems} Gems`)
	check(not isHeld and gems == 0, "a trial was granted for good")

	world.Trials[key] = nil
	world.Passes[key] = true
	server = world:Start()
	world:Join(server, A)
	world:Run(5)
	server.PassBought:Fire(server.Players[A], STARTER.GamePassId, true)
	world:Run(5)
	world:Leave(server, A)
	world:Run(60)
	world:Settle({ A })
	isHeld, gems = starterOf(world)
	print(`    bought, then two more loads: held {isHeld}, {gems} Gems`)
	check(isHeld and gems > 0, "the purchase was not granted")
	world:Settle({ A })
	local _, again = starterOf(world)
	check(again == gems, "the purchase was granted twice")
end)

case(
	"COLORS's free trial unlocks it for the session only, never saved; bought during it, it is held for good",
	function()
		local colors = ShopCore.ByName.Colors
		local key = `{A}/{colors.GamePassId}`
		local world, server = openTrials()
		world.Trials[key] = true
		-- Roblox's Shop fires nothing as a trial starts (for now): the locker's ask finds it.
		server.Task.spawn(server.Net.Handlers.CheckTrials, server.Players[A])
		world:Run(5)
		local isTrying = server.Trials.Has(server.Players[A], "Colors")
		print(`    asked as the locker opens: trying {isTrying}`)
		check(isTrying, "the trial was not found")
		world:Settle({ A })
		check(world:Stored(A).Entitlements.Colors == nil, "a trial was saved as the pass")

		-- The session over: Roblox no longer says it is on.
		world.Trials[key] = nil
		server = world:Start()
		world:Join(server, A)
		world:Run(10)
		isTrying = server.Trials.Has(server.Players[A], "Colors")
		print(`    the next session: trying {isTrying}`)
		check(not isTrying, "the trial outlived its session")

		-- Bought during a trial: held for good, tried no longer counted.
		world.Trials[key] = true
		server.Task.spawn(server.Net.Handlers.CheckTrials, server.Players[A])
		world:Run(5)
		world.Trials[key] = nil
		world.Passes[key] = true
		server.PassBought:Fire(server.Players[A], colors.GamePassId, true)
		world:Run(30)
		world:Settle({ A })
		local isHeld = world:Stored(A).Entitlements.Colors == true
		print(`    bought during it, two loads: held {isHeld}`)
		check(isHeld, "the purchase during a trial was not granted")
	end
)

case(
	"Roblox's ownership erroring: nothing granted, never UserOwnsGamePassAsync's word, granted once it answers",
	function()
		-- Down a few seconds: one of the retries finds it.
		local world, server = openTrials()
		world.Passes[`{A}/{STARTER.GamePassId}`] = true
		world.IsOwnershipDown = true
		server.PassBought:Fire(server.Players[A], STARTER.GamePassId, true)
		world:Run(1)
		check(server.Database.Get(server.Players[A]).Gems == 0, "granted while Roblox could not say")
		world:Run(4)
		world.IsOwnershipDown = false
		world:Run(30)
		local gems = server.Database.Get(server.Players[A]).Gems
		print(`    down 5 s: {gems} Gems here`)
		check(gems > 0, "not granted once Roblox answered again")

		-- Down past every retry: the next join grants it.
		world, server = openTrials()
		world.Passes[`{A}/{STARTER.GamePassId}`] = true
		world.IsOwnershipDown = true
		server.PassBought:Fire(server.Players[A], STARTER.GamePassId, true)
		world:Run(60)
		gems = server.Database.Get(server.Players[A]).Gems
		print(`    down for the whole session: {gems} Gems here`)
		check(gems == 0, "granted on UserOwnsGamePassAsync's word")
		world:Leave(server, A)
		world:Run(60)
		world.IsOwnershipDown = false
		world:Settle({ A })
		local isHeld, stored = starterOf(world)
		print(`    up again, two loads: held {isHeld}, {stored} Gems`)
		check(isHeld and stored > 0, "not granted on the next join")
		world:Settle({ A })
		check(world:Stored(A).Gems == stored, "granted twice")
	end
)

-- A gift copy of the Starter Pack (3 spins, 3 brews) bought with no pick, waiting on another server for A's join while
-- PolicyService does not answer for `downSeconds`.
local function policyCase(downSeconds: number): any
	local world = World.new()
	local other = world:Start()
	local receipt = world:Buy(other, A, STARTER.GiftProductId)
	world.PolicyDownUntil = world.Now + downSeconds
	local server = world:Start()
	world:Join(server, A)
	world:Run(90)
	world:Leave(server, A)
	world:Run(60)
	world:Settle({ A })
	local stored = world:Stored(A)
	local spins = if stored.Spins then stored.Spins.Bought else 0
	print(
		`    PolicyService down {downSeconds} s at the join: {spins} spins, {stored.Gems} Gems, Roblox told: {told(
			receipt
		)}`
	)
	check(receipt.IsTold, "the receipt was never answered")
	return stored
end

case("PolicyService failing at the join: a receipt waits for its answer, then goes on restricted", function()
	local quick = policyCase(5)
	check(quick.Spins and quick.Spins.Bought == 3, "paid in Gems though the policy answered within the wait")
	local slow = policyCase(120)
	check(not slow.Spins or slow.Spins.Bought == 0, "spins given with the policy unknown")
	check(slow.Gems == quick.Gems + 6 * ShopCore.RANDOM_ITEM_GEMS, "the spins and brews were not paid as Gems")

	-- It keeps asking: the player is unrestricted once it answers.
	local world = World.new()
	world.PolicyDownUntil = world.Now + 50
	local server = world:Start()
	local player = world:Join(server, A)
	world:Run(20)
	check(server.Shop.IsRandomRestricted(player), "unrestricted before PolicyService answered")
	world:Run(60)
	check(not server.Shop.IsRandomRestricted(player), "still restricted after PolicyService answered")
end)

case("A gift product bought on the game's page goes to the buyer, whatever was picked here", function()
	local world, server = open()
	world:Join(server, B)
	world:Run(10)
	world:Gift(server, A, B, SMALL)
	world:Run(2)
	check(server.Prompted ~= nil, "the gift was never prompted")
	local receipt = world:Buy(server, A, SMALL.GiftProductId, false, "ExperienceDetailsPage")
	world:Run(10)
	world:Settle({ A, B })
	local giver, receiver = world:Stored(A).Gems, world:Stored(B).Gems
	print(`    giver: {giver} Gems, receiver: {receiver} Gems, Roblox told: {told(receipt)}`)
	check(giver == SMALL_GEMS and receiver == 0, "a purchase outside the game followed the pick")
end)

-- ============================== Random runs ==============================

-- ============================== Saves ==============================

-- Whether `server` sent `userId` away, and why.
local function kickOf(server: any): string?
	for _, line in server.Logs do
		if string.find(line, "^kicked") then return line end
	end
	return nil
end

case("A damaged save: repaired as it loads, the save as read kept in it, an error logged", function()
	local world, server = open()
	server.Database.Update(server.Players[A], function(profile)
		profile.Gems = 700
		return true
	end)
	world:Leave(server, A)
	world:Run(30)
	local stored = world.Data[world:StorePath(A)]
	stored.data.Loadout = "broken"
	stored.data.Index = 12
	stored.data.Settings.IsAutoSkip = "yes"
	-- A key missing is a new one: filled in without a word.
	stored.data.Tutorial = nil
	local again = world:Start()
	world:Join(again, A)
	world:Run(30)
	local profile = again.Players[A] and again.Database.Get(again.Players[A])
	check(profile ~= nil, `not opened: {kickOf(again)}`)
	if not profile then return end
	local recovery: any = profile.Recovery
	print(`    repaired: {if recovery then table.concat(recovery.Reasons, "; ") else "nothing"}`)
	check(profile.Gems == 700, "what was sound was not kept")
	check(
		type(profile.Loadout) == "table"
			and profile.Index == nil
			and profile.Settings.IsAutoSkip == false
			and profile.Tutorial.Step == 0,
		"what was damaged was not replaced"
	)
	check(recovery and recovery.Backup.Loadout == "broken" and recovery.Backup.Index == 12, "the save as read was lost")
	check(recovery and #recovery.Reasons == 3, "not three things wrong")
	check(#again.Errors == 1 and string.find(again.Errors[1], "repaired on load") ~= nil, "no error logged")
	print(`    logged: {again.Errors[1]}`)
	world:Leave(again, A)
	world:Run(30)
	check(world:Stored(A).Recovery ~= nil, "the backup was not saved")

	-- What `savebackup set` and `restore` ask before they write: the damage itself is refused, a mended value kept.
	local database = again.Database
	check(database.Check("Loadout", "broken") ~= nil, "the damaged Loadout would be put back")
	check(database.Check("Gems", nil) ~= nil, "a key every save has could be removed")
	check(database.Check("Daily", nil) == nil, "an optional key could not be removed")
	check(database.Check("Feats", { 1, nil, 3 }) ~= nil, "a list with holes would be kept")
	check(database.Check("Loadout", { Owned = { Pistol = 3 }, Equipped = {} }) == nil, "a mended Loadout refused")
	print(`    refused: {database.Check("Loadout", "broken")}`)

	-- The console's savebackup, with them gone: read, then the backup dropped.
	local lobby = world:Start()
	local read: any, dropped = nil, nil
	lobby.Task.spawn(function()
		read = lobby.Database.ReadUser(A)
		dropped = lobby.Database.UpdateUser(A, function(saved)
			saved.Recovery = nil
			return true
		end)
	end)
	world:Run(40)
	check(read and read.Recovery and read.Recovery.Backup.Loadout == "broken", "not read with them gone")
	check(dropped == true and world:Stored(A).Recovery == nil, "the backup was not dropped with them gone")
	check(world:Stored(A).Gems == 700, "dropping it changed the rest")
end)

case("A save that is no table at all, and one that is a list: a new player's, the old kept", function()
	for _, isWrapped in { false, true } do
		local world, first = open()
		world:Leave(first, A)
		world:Run(30)
		local path = world:StorePath(A)
		if isWrapped then
			-- Saved before the migration, which adds its key to the list.
			world.Data[path].dataSchemaVersion = 0
			world.Data[path].data = { 1, 2, 3 }
		else
			world.Data[path] = "garbage"
		end
		local server = world:Start()
		world:Join(server, A)
		world:Run(30)
		local profile = server.Players[A] and server.Database.Get(server.Players[A])
		check(profile ~= nil, `not opened: {kickOf(server)}`)
		if not profile then continue end
		local recovery: any = profile.Recovery
		print(
			`    {if isWrapped then "a list" else "no table"}: {if recovery
				then table.concat(recovery.Reasons, "; ")
				else "nothing"}`
		)
		check(profile.Gems == 0 and recovery ~= nil, "not a new player's save with a backup")
	end
end)

case("A save from a newer server: refused (repaired here it would roll them back), never written", function()
	local world, server = open()
	world:Leave(server, A)
	world:Run(30)
	local stored = world.Data[world:StorePath(A)]
	stored.lastCompatibleVersion = 99
	stored.data.Gems = 321
	local writes = #(world.Writes[world:StorePath(A)] or {})
	local old = world:Start()
	world:Join(old, A)
	world:Run(30)
	print(`    {kickOf(old)}`)
	check(kickOf(old) ~= nil and string.find(kickOf(old) :: string, "older") ~= nil, "not sent to a newer server")
	check(#(world.Writes[world:StorePath(A)] or {}) == writes and world:Stored(A).Gems == 321, "written over")
end)

case("A write with a NaN in it: that value put back, the rest kept, every save after it still made", function()
	local world, server = open()
	local player = server.Players[A]
	server.Database.Update(player, function(profile)
		profile.Gems = 40
		profile.Xp = 0 / 0
		profile.Feats = { Kills = 0 / 0, Waves = 3 }
		return true
	end)
	local profile: any = server.Database.Get(player)
	check(profile.Gems == 40 and profile.Xp == 0, "the top-level NaN was kept, or the rest lost")
	check(profile.Feats.Kills == 0 and profile.Feats.Waves == 3, "the NaN inside was kept, or the rest lost")
	check(#server.Errors == 1 and string.find(server.Errors[1], "mended") ~= nil, "no error logged")
	print(`    logged: {server.Errors[1]}`)
	-- What no DataStore holds puts its key back whole: a list with holes, a function.
	server.Database.Update(player, function(profile: any)
		profile.Feats = { 1, nil, 3 }
		profile.Stats = { Deaths = 1, Trophies = 0, Hook = print }
		profile.Gems = 45
		return true
	end)
	profile = server.Database.Get(player)
	check(profile.Feats.Waves == 3 and profile.Stats == nil, "an unsavable key kept")
	check(profile.Gems == 45, "the rest of that write lost")
	world:Run(160)
	world:Leave(server, A)
	world:Run(30)
	check(world:Stored(A).Gems == 45 and world:Stored(A).Feats.Waves == 3, "not saved after it")
end)

case("A shutdown: what the players' leave hooks write is in their saves", function()
	local world, server = open()
	table.insert(server.Modules, {
		OnPlayerDisconnected = function(player)
			server.Database.Update(player, function(profile)
				profile.Tutorial.Step = 25
				return true
			end)
		end,
	})
	world:Shutdown(server)
	world:Run(40)
	print(`    saved: tutorial step {world:Stored(A).Tutorial.Step}`)
	check(world:Stored(A).Tutorial.Step == 25, "the leave hook's write was lost")
	for _, err in server.Errors do
		check(false, err)
	end
end)

case("A close that fails, the player back on the same server: the save still open is theirs again", function()
	local world, server = open()
	server.Database.Update(server.Players[A], function(profile)
		profile.Gems = 90
		return true
	end)
	world.IsDown = true
	world:Leave(server, A)
	world:Run(20)
	world:Join(server, A)
	world:Run(5)
	local profile = server.Players[A] and server.Database.Get(server.Players[A])
	print(`    back: {if profile then `{profile.Gems} Gems` else kickOf(server)}`)
	check(profile ~= nil and profile.Gems == 90, "not given back their open save")
	world.IsDown = false
	world:Leave(server, A)
	world:Run(60)
	check(world:Stored(A).Gems == 90, "not saved once the store was back")
end)

print(`\n{RUNS} random runs: purchases, a run's products, gifts, hops between lobbies and matches, crashes, outages`)
-- What the random runs buy for the run they are in.
local RUN_PRODUCTS = { EProducts.NukeAll, EProducts.HealAll, EProducts.GoldPackSmall, EProducts.QuickRevive }
local totals = { Receipts = 0, Crashes = 0, Outages = 0, Hops = 0, Lost = 0, Twice = 0, Early = 0 }
local runTotals = { Receipts = 0, Used = 0, Paid = 0, Both = 0 }
for seed = 1, RUNS do
	local random = H.Random.new(seed * 7919)
	local world = World.new(random:NextNumber() < 0.5)
	world.IsQuiet = true
	local where: { [number]: any } = {}
	local owed = { [A] = 0, [B] = 0 }
	local function enter(userId: number)
		-- Half the time where the other one is, else a server of their own.
		local other = where[if userId == A then B else A]
		local server = if other
				and not other.IsDead
				and not other.IsClosed
				and random:NextNumber() < 0.6
			then other
			else world:Start(random:NextNumber() < 0.5)
		where[userId] = server
		world:Join(server, userId)
	end
	enter(A)
	enter(B)

	for _ = 1, 25 do
		world:Run(random:NextNumber(0.02, 12))
		for userId, server in where do
			if server.IsDead or server.IsClosed or not server.Players[userId] then enter(userId) end
		end
		local userId = random:NextInteger(1, 2)
		local other = if userId == A then B else A
		local server = where[userId]
		if server.IsMatch then
			-- The run moves on: it ends, another starts on the same server, they fall, they are up.
			server.HasMonsters = random:NextNumber() < 0.7
			server.IsDown[userId] = random:NextNumber() < 0.5
			server.IsClaimed = random:NextNumber() < 0.3
			local turn = random:NextNumber()
			if turn < 0.12 then
				server.IsRunning = false
			elseif turn < 0.3 then
				world:PlayAgain(server)
			end
			if random:NextNumber() < 0.5 then
				local productId = RUN_PRODUCTS[random:NextInteger(1, #RUN_PRODUCTS)]
				local closeAfter = if random:NextNumber() < 0.8 then random:NextNumber(0, 12) else nil
				local run = server.Run
				world:Run(random:NextNumber(0, 1))
				if server.IsDead or not server.Players[userId] then continue end
				local receipt = world:BuyInRun(server, userId, productId, closeAfter)
				receipt.Asked = { Server = server, Run = run }
				continue
			end
		end
		local roll = random:NextNumber()
		if roll < 0.04 and not server.IsMatch then
			-- On the game's own page: nobody asked for it in a run.
			world:Buy(server, userId, RUN_PRODUCTS[random:NextInteger(1, #RUN_PRODUCTS)])
		elseif roll < 0.3 then
			for _ = 1, random:NextInteger(1, 3) do
				world:Buy(server, userId, SMALL.ProductId)
				owed[userId] += SMALL_GEMS
			end
		elseif roll < 0.4 then
			world:Buy(server, userId, DIALOG_PRODUCT)
			owed[userId] += DIALOG_GEMS
		elseif roll < 0.6 then
			if where[other] ~= server then continue end
			world:Gift(server, userId, other, SMALL)
			world:Run(random:NextNumber(0.5, 8))
			-- Paid for only with the dialog up, so never before the pick was saved.
			local prompted = server.Prompted
			if not prompted or server.IsDead or server.Players[userId] ~= prompted.Player then continue end
			world:Buy(server, userId, SMALL.GiftProductId)
			owed[other] += SMALL_GEMS
		elseif roll < 0.72 then
			world:Crash(server)
			totals.Crashes += 1
		elseif roll < 0.78 then
			world:Shutdown(server)
		elseif roll < 0.9 then
			world:Leave(server, userId)
			world:Run(random:NextNumber(0, 3))
			enter(userId)
			totals.Hops += 1
		else
			local key = if random:NextNumber() < 0.6 then "IsDown" else "IsAnswerLost"
			(world :: any)[key] = true
			totals.Outages += 1
			world.HasOutage = true
			world:At(random:NextNumber(1, 60), nil, function()
				(world :: any)[key] = false
			end)
		end
	end
	for userId, server in where do
		if not server.IsDead then world:Leave(server, userId) end
	end
	world:Run(700)
	world:Settle({ A, B })

	for _, receipt in world.Receipts do
		totals.Receipts += 1
		if receipt.IsTold and not receipt.WasStored then
			totals.Early += 1
		end
		if not receipt.IsTold then check(false, `seed {seed}: {receipt.Id} never granted`) end
		if not RunProductsCore.ById[receipt.ProductId] then continue end

		-- Its effect or its Gems, by whose write it is in the profile with.
		local name = `seed {seed}: {receipt.Id} ({RunProductsCore.ById[receipt.ProductId].Name})`
		local isPaid = receipt.StoredBy ~= nil and not receipt.StoredBy.IsMatch
		runTotals.Receipts += 1
		if isPaid then
			owed[receipt.UserId] += worthOf(receipt.ProductId)
			runTotals.Paid += 1
		end
		local isUsed = false
		local usedOn = {}
		for _, effect in receipt.Effects do
			local asked = receipt.Asked
			check(asked and asked.Server == effect.Server and asked.Run == effect.Run, `{name} went off in another run`)
			check(not usedOn[effect.Server], `{name} went off twice on one server`)
			usedOn[effect.Server] = true
			isUsed = true
			if effect.Server == receipt.StoredBy then continue end
			runTotals.Both += 1
			-- Both, only by a crash or an outage before the save.
			check(effect.Server.IsCrashed or world.HasOutage, `{name} was used and paid with nothing lost`)
		end
		if isUsed then
			runTotals.Used += 1
		end
		check(isPaid or usedOn[receipt.StoredBy], `{name} left neither its effect nor its Gems`)
	end
	for userId, gems in owed do
		local held = world:Stored(userId).Gems
		if held < gems then
			totals.Lost += 1
		end
		if held > gems then
			totals.Twice += 1
		end
		check(held == gems, `seed {seed}: player {userId} holds {held} Gems, {gems} paid for`)
	end
end
check(totals.Early == 0, `{totals.Early} receipts told granted before they were saved`)
print(
	`    {totals.Receipts} receipts through {totals.Crashes} crashes, {totals.Outages} outages and {totals.Hops} hops: `
		.. `{totals.Early} told early, {totals.Lost} players short, {totals.Twice} paid twice`
)

print(
	`    {runTotals.Receipts} for a run: {runTotals.Used} used, {runTotals.Paid} paid in Gems, `
		.. `{runTotals.Both} both (a crash or an outage before the save)`
)

print(if failures == 0 then "\nEvery purchase granted exactly once." else `\n{failures} FAILED`)
process.exit(if failures == 0 then 0 else 1)
