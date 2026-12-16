-- Headless check that a Robux purchase is granted exactly once: the real PurchasesService, DatabaseService, ShopService
-- and DocumentService on servers that crash, against a stand-in for the DataStore and for Roblox's receipts, on a clock
-- of its own. Every case prints what the player holds and what Roblox was told; then random runs of crashes, outages,
-- server hops and shutdowns. Run after changing a product's handler, a gift's path or how the profile is saved.
--   lune run tools/lune/purchases.luau "$PWD" [random runs] [folder of other copies of the three services to run]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local ROOT = process.args[1]
local RUNS = tonumber(process.args[2]) or 300
local OTHER = process.args[3]
local H = require("./harness")(ROOT)
local ShopCore = H.require("ReplicatedStorage/GlobalShared/Core/ShopCore")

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
-- Products of the check's own: one that waits for its dialog, and one that lives in the run alone.
local DIALOG_PRODUCT = 900001
local DIALOG_GEMS = 7
local RUN_PRODUCT = 900002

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
		IsDown = false,
		-- The write goes through and its answer is lost.
		IsAnswerLost = false,
		HasPoll = hasPoll ~= false,
		IsQuiet = false,
		RunEffects = 0,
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

local function dataStoreOf(world: any, task: any, name: string)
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
	__index = function()
		return setmetatable({}, {
			__index = function(_, item)
				return item
			end,
		})
	end,
})

local sources: { [string]: any } = {}
local function compiled(path: string)
	sources[path] = sources[path] or luau.compile(fs.readFile(path))
	return sources[path]
end

function World:Start()
	local server: any = { Errors = {}, Players = {}, Closers = {}, IsRunning = false, Logs = {} }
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
			return self.Passes[`{userId}/{passId}`] == true
		end,
	}
	local services = {
		MarketplaceService = server.Marketplace,
		DataStoreService = {
			GetDataStore = function(_, name)
				return dataStoreOf(self, task, name)
			end,
			GetRequestBudgetForRequestType = function()
				return 100
			end,
		},
		RunService = {
			IsStudio = function()
				return false
			end,
		},
		PolicyService = {
			GetPolicyInfoForPlayerAsync = function()
				return { ArePaidRandomItemsRestricted = false }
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
			Server = silent,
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
		return if rest then `{ROOT}/src/Global/Server/{rest}.luau` else nil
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
		os = {
			clock = function()
				return self.Now
			end,
			time = function()
				return 1_760_000_000 + math.floor(self.Now)
			end,
		},
		game = {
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
	server.Modules = modules

	server.Purchases.Register(DIALOG_PRODUCT, function(_, profile)
		profile.Gems += DIALOG_GEMS
		return true
	end, true)
	server.Purchases.Register(RUN_PRODUCT, function()
		if not server.IsRunning then return false end
		return true, function()
			self.RunEffects += 1
		end
	end)
	for _, module in modules do
		if module.OnStart then task.spawn(module.OnStart) end
	end

	return server
end

function World:Crash(server: any)
	server.IsDead = true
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
			CurrencySpent = 1,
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

function World:Buy(server: any, userId: number, productId: number)
	local receipt = { Id = `r{#self.Receipts + 1}`, UserId = userId, ProductId = productId, Running = {} }
	table.insert(self.Receipts, receipt)
	self:DeliverAll(server, userId)
	return receipt
end

-- ============================== Players ==============================

function World:Join(server: any, userId: number)
	local player: any = { UserId = userId, Name = `P{userId}`, DisplayName = `P{userId}`, Parent = server }
	player.Kick = function(_, why)
		table.insert(server.Logs, `kicked: {why}`)
		self:Leave(server, userId)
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
	server.Task.spawn(server.Net.Handlers.Gift, server.Players[giver], table.find(ShopCore.OFFERS, offer), receiver)
end

function World:StorePath(userId: number): string
	return `{H.require("ReplicatedStorage/GlobalShared/Utils/Functions/getStoreName")()}/{userId}`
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

local A, B = 1, 2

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

case(
	"A receipt of the run alone: declined in the lobby, granted in a run, its effect once through an outage",
	function()
		local world, server = open()
		local receipt = world:Buy(server, A, RUN_PRODUCT)
		world:Run(30)
		say("no run", world, server, receipt)
		check(not receipt.IsTold, "told with no run")
		server.IsRunning = true
		world.IsDown = true
		world:Run(60)
		print(`    in a run, DataStore down: effects {world.RunEffects}, Roblox told {told(receipt)}`)
		world.IsDown = false
		world:Run(60)
		print(`    back: effects {world.RunEffects}, Roblox told {told(receipt)}`)
		check(world.RunEffects == 1, `its effect ran {world.RunEffects} times`)
		check(receipt.IsTold, "never told")
	end
)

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
	local box = world.Data[`{string.gsub(world:StorePath(B), "/.*", "")}_Gifts/{B}`]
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

-- ============================== Random runs ==============================

print(`\n{RUNS} random runs: purchases, gifts, hops between servers, crashes, shutdowns, outages`)
local totals = { Receipts = 0, Crashes = 0, Outages = 0, Hops = 0, Lost = 0, Twice = 0, Early = 0 }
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
			else world:Start()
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
		local roll = random:NextNumber()
		if roll < 0.3 then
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

print(if failures == 0 then "\nEvery purchase granted exactly once." else `\n{failures} FAILED`)
process.exit(if failures == 0 then 0 else 1)
