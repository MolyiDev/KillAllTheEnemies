-- loaners.luau's `game`: the real LoanerService over the real RoundService, EventsService, EnemiesService and WeaponService,
-- the engine, the network and the rest stood in for. A run is played by players who kill as fast as they are told and shoot
-- as they are told, and everything sent is read back: who gets what and when, what waits for what, how one ends, what is in
-- hand and how strong at every moment.
local process = require("@lune/process")

return function(ROOT: string)
	local H = require("./harness")(ROOT)
	H.Seed = 21

	local checks, failed = 0, 0
	local where = ""
	local function check(isRight: any, what: string)
		checks += 1
		if isRight then return end
		failed += 1
		print(`FAILED: {where}: {what}`)
	end

	H.Env.Vector3 = {
		new = function(x, y, z)
			return vector.create(x or 0, y or 0, z or 0)
		end,
		zero = vector.zero,
		one = vector.one,
		xAxis = vector.create(1, 0, 0),
		yAxis = vector.create(0, 1, 0),
		zAxis = vector.create(0, 0, 1),
	}
	H.Env.warn = function() end
	local clock = 0
	H.Os = {
		clock = function()
			return clock
		end,
		time = os.time,
		date = os.date,
	}
	local deferred: { () -> () } = {}
	local function defer(fn, ...)
		local args = table.pack(...)
		table.insert(deferred, function()
			fn(table.unpack(args, 1, args.n))
		end)
	end
	H.Task = { defer = defer, spawn = defer, delay = function() end, wait = function() end, cancel = function() end }

	-- ============================== What is stood in for ==============================

	-- Everything sent: its name, who to (nil: everybody), what, and the game clock then.
	type TSent = { Name: string, To: any, Args: { any }, At: number }
	local sent: { TSent } = {}
	local heard: { [string]: (...any) -> () } = {}
	local TimeCore
	local function network()
		local function side()
			return setmetatable({}, {
				__index = function(domains, domain: string)
					local events = setmetatable({}, {
						__index = function(_, name: string)
							local key = `{domain}.{name}`
							local function log(to, ...)
								local at = if TimeCore then TimeCore.GameClock else 0
								table.insert(sent, { Name = key, To = to, Args = { ... }, At = at })
							end
							return {
								FireAll = function(...)
									log(nil, ...)
								end,
								Fire = log,
								FireList = log,
								FireExcept = log,
								On = function(fn)
									heard[key] = fn
								end,
							}
						end,
					})
					rawset(domains, domain, events)
					return events
				end,
			})
		end
		return { Server = side(), Client = side() }
	end
	local function every(name: string, to: any?): { TSent }
		local list = {}
		for _, message in sent do
			if message.Name == name and (to == nil or message.To == to) then table.insert(list, message) end
		end
		return list
	end
	local function last(name: string, to: any?): any
		local list = every(name, to)
		return list[#list]
	end

	local function signal(): any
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
	local function quiet(fields: { [string]: any }?): any
		return setmetatable(fields or {}, {
			__index = function(self, key)
				if not string.match(key, "^On%u") then
					return function() end
				end
				local made = setmetatable(signal(), { __call = function() end })
				rawset(self, key, made)
				return made
			end,
		})
	end
	local function always(value: any): () -> any
		return function()
			return value
		end
	end

	local players: { any } = {}
	H.StubService("Players", {
		GetPlayers = function()
			return table.clone(players)
		end,
	})
	local GLOBAL, SERVICES, UTILS =
		"ServerScriptService/GlobalServer/", "ServerScriptService/Server/Services/", "ServerScriptService/Server/Utils/"
	H.Stub(GLOBAL .. "Network", network())
	H.Stub(GLOBAL .. "NetworkMeta", network())
	H.Stub(GLOBAL .. "NetworkClasses", network())
	local profiles: { [any]: any } = {}
	H.Stub(GLOBAL .. "Services/DatabaseService", {
		Get = function(player)
			return profiles[player]
		end,
		Update = function(player, mutate)
			return mutate(profiles[player])
		end,
	})
	local notes: { string } = {}
	H.Stub(GLOBAL .. "Services/VisitsService", {
		Note = function(player, text)
			table.insert(notes, `{player.Name} {text}`)
		end,
	})
	H.Stub(GLOBAL .. "Services/PurchasesService", quiet())
	for _, name in { "prizes", "runCheats", "bodySize" } do
		H.Stub(GLOBAL .. "Utils/" .. name, quiet())
	end
	local function newTool(gun)
		local tool: any = { Gun = gun }
		function tool.Clone()
			return newTool(gun)
		end
		function tool.Destroy(self)
			self.Parent = nil
		end
		return tool
	end
	H.Stub(GLOBAL .. "Utils/buildGunTool", newTool)
	for _, name in { "EnemyAttacksService", "FeatsService", "DebuffsService", "RelicsService" } do
		H.Stub(SERVICES .. name, quiet())
	end
	H.Stub(SERVICES .. "AOIService", quiet({ GetCameraLook = always(vector.create(0, 0, -1)) }))
	local CharacterService = quiet({
		IsStanding = function(player)
			return not player.IsDown
		end,
	})
	H.Stub(SERVICES .. "CharacterService", CharacterService)
	local pushed: { any } = {}
	H.Stub(
		SERVICES .. "EnemyMovementService",
		quiet({
			Push = function(list)
				table.insert(pushed, list[1])
			end,
		})
	)
	H.Stub(SERVICES .. "NavService", { CharacterFields = {}, INF = 4294967295 })
	H.Stub(SERVICES .. "EconomyService", quiet({ TrySpendGold = always(true), AddGameplayGems = always(0) }))
	local pod = { IsDue = false, IsHeld = false }
	H.Stub(
		SERVICES .. "UpgradesService",
		quiet({
			IsPodDue = function()
				return pod.IsDue
			end,
			IsPodOut = always(false),
			HoldForEvent = function(isHeld)
				pod.IsHeld = isHeld
			end,
		})
	)
	local scene = { IsOn = false }
	H.Stub(
		SERVICES .. "StoryScenesService",
		quiet({
			IsOpening = function()
				return scene.IsOn
			end,
			IsEnding = always(false),
		})
	)
	H.Stub(SERVICES .. "CutsceneService", quiet({ IsPlaying = always(false) }))
	H.Stub(UTILS .. "unsavedRun", { IsOn = true })
	H.Stub("ReplicatedStorage/GlobalShared/Core/ConfigsCore", { Observe = function() end })
	-- No passive is on but a loan's own (lentGuns). `Times`: what a shot's blow is times its gun's own.
	local lentGuns = H.require("ReplicatedStorage/GlobalShared/Utils/lentGuns")
	H.Stub(UTILS .. "passives", {
		Get = always(0),
		Reshape = function() end,
		Shape = function(player, gun, scale)
			local boost = lentGuns.BoostOf(player, gun.Id)
			local times = scale * (if boost then boost.Damage else 1)
			return { Id = gun.Id, Spell = gun.Spell, Range = gun.Range, Times = times }
		end,
	})
	H.Stub(UTILS .. "upgradeStats", { Get = always(0) })
	H.Stub(UTILS .. "bodyWatch", { IsOut = always(false) })
	H.Stub(UTILS .. "roofSites", quiet({ HasRoof = always(false) }))
	local floorsHeld: { [string]: boolean } = {}
	H.Stub(
		UTILS .. "mapRoom",
		quiet({
			IsClear = always(true),
			IsFree = always(true),
			Hold = function(key)
				floorsHeld[key] = true
			end,
			Free = function(key)
				floorsHeld[key] = nil
			end,
		})
	)
	H.Stub(UTILS .. "navFoot", quiet({ IsOpen = always(true), Wall = always({}) }))
	H.Stub("ReplicatedStorage/GlobalShared/Utils/domes", quiet({ IsAny = always(false) }))
	H.Stub("ReplicatedStorage/GlobalShared/Utils/isRealPoint", always(true))
	H.Stub("ReplicatedStorage/GlobalShared/Utils/sightCast", always(nil))
	-- One event, that runs until the check ends it.
	local event: any = { IsOn = false, Gunner = nil }
	for _, name in { "Boulder", "Crusher", "Drill", "Hunt", "Meteor", "Potato", "Siege", "Totem", "Treasure" } do
		H.Stub(`{SERVICES}EventsService/Kinds/{name}`, {
			Name = name,
			Group = name,
			FirstRound = 99,
			Events = {},
			Start = function()
				event.IsOn = true
				return true
			end,
			Running = function()
				return if event.IsOn and name == "Totem" then 1 else nil
			end,
			Settles = always(0),
			SendState = function() end,
			IsGunner = function(player)
				return event.Gunner == player
			end,
			Step = function() end,
			Sink = function() end,
			Stop = function()
				event.IsOn = false
			end,
		})
	end
	-- What each shot was fired with, as the server shaped it.
	local shots: { any } = {}
	local function shoot(_, gun)
		table.insert(shots, gun)
	end
	local SPELLS =
		"Beat Blob Boulder Chop Crack Dice Drum Eye Fireball Flask Frog Harpoon Shark Skulls Smack Strum Swing"
	for name in string.gmatch(SPELLS, "%a+") do
		H.Stub(`{SERVICES}WeaponService/Spells/{name}`, { Cast = shoot, Step = function() end, Clear = function() end })
	end
	-- A native vector has no Magnitude nor Unit here.
	local function plain(source: string): string
		source = string.gsub(source, "([%w_]+)%.Magnitude", "vector.magnitude(%1)")
		return (string.gsub(source, "([%w_]+)%.Unit%f[%W]", "vector.normalize(%1)"))
	end
	H.Rewrite[SERVICES .. "LoanerService"] = plain
	-- The live game, where it is only what IS_LIVE says.
	local isLive = false
	H.Env.CHECK_LIVE = function()
		return isLive
	end
	H.Rewrite["ReplicatedStorage/Shared/Core/LoanerCore"] = function(source: string): string
		local count
		source, count = string.gsub(source, " or RunService:IsStudio%(%)", " or not CHECK_LIVE()")
		assert(count == 1, "LoanerCore.IsOut asks another way")
		return source
	end
	H.Env.CHECK_SHOOT = shoot
	H.Rewrite[SERVICES .. "WeaponService"] = function(source: string): string
		local count
		source, count = string.gsub(
			source,
			"magnet, magnetPoint = magnetAt%([^\n]+",
			"do CHECK_SHOOT(characterEntity, gun) return end"
		)
		assert(count == 1, "WeaponService's Fire looks for its magnet another way")
		return plain(source)
	end

	local ArenaCore = H.require("ReplicatedStorage/Shared/Core/ArenaCore")
	ArenaCore.FlatY = 0
	local Components = H.require("ReplicatedStorage/GlobalShared/ECS/Components")
	local Tags = H.require("ReplicatedStorage/GlobalShared/ECS/Tags")
	local World = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/World")
	local EnemyWorld = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/EnemyWorld")
	local jecs = H.require("ReplicatedStorage/Packages/jecs")
	TimeCore = H.require("ReplicatedStorage/GlobalShared/Core/TimeCore")
	local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
	local LoadoutCore = H.require("ReplicatedStorage/GlobalShared/Core/LoadoutCore")
	local GunsCore = H.require("ReplicatedStorage/GlobalShared/Core/GunsCore")
	local SwitchesCore = H.require("ReplicatedStorage/GlobalShared/Core/SwitchesCore")
	local EnemiesCore = H.require("ReplicatedStorage/Shared/Core/EnemiesCore")
	local LoanerCore = H.require("ReplicatedStorage/Shared/Core/LoanerCore")
	local RoundCore = H.require("ReplicatedStorage/Shared/Core/RoundCore")
	local EEnemiesIds = H.require("ReplicatedStorage/Types/Enums/Data/EEnemiesIds")
	local ESystems = H.require("ReplicatedStorage/Types/Enums/ESystems")
	local EnemiesService = H.require(SERVICES .. "EnemiesService")
	EnemiesCore.HasModel = always(true)
	EnemiesCore.AimShape = always(vector.create(3, 2, 6))
	EnemiesCore.ViewSphere = EnemiesCore.AimShape

	local bossAt: number? = nil
	local BossIntro = { OnArriving = signal() }
	function BossIntro.Arrive(dataId: number, healthScale: number?, damageScale: number?)
		local _, entity = EnemiesService.Spawn(dataId, vector.create(0, 0, 60), healthScale, damageScale, 1)
		bossAt = TimeCore.GameClock
		return entity
	end
	H.Stub(SERVICES .. "BossIntroService", BossIntro)

	local RoundService = H.require(SERVICES .. "RoundService")
	local EventsService = H.require(SERVICES .. "EventsService")
	local WeaponService = H.require(SERVICES .. "WeaponService")
	local LoanerService = H.require(SERVICES .. "LoanerService")
	local isSwitchedOn = true
	local isSystemOn = SwitchesCore.IsSystemOn
	SwitchesCore.IsSystemOn = function(name)
		return if name == ESystems.Loaners then isSwitchedOn else isSystemOn(name)
	end
	check(LoanerCore.IsOut(), "it is not out in Studio")

	-- ============================== A run ==============================

	local STEP = 1 / 20
	local COMING = LoanerCore.FALL_SECONDS + LoanerCore.OPEN_SECONDS + LoanerCore.FLY_SECONDS
	local EEnds = LoanerCore.EEnds
	local LADDER = GunsCore.STARTER_LADDER
	local GUNS = DataCore.Weapons.ById
	local nextUserId = 0

	-- A new body for `player`, armed as a revive arms it.
	local function stand(player)
		if player.Body then World:delete(player.Body) end
		local body = World:entity()
		World:add(body, jecs.pair(jecs.ChildOf, player.Entity))
		World:add(body, Tags.Character)
		World:add(body, Tags.Alive)
		local character = { IsA = always(true) }
		World:set(body, Components.HumanoidRootPart, {
			Position = vector.create(12 * (player.UserId % 5), 3, 0),
			CFrame = { LookVector = vector.create(0, 0, -1) },
			Parent = character,
		})
		World:set(body, Components.Humanoid, {
			Parent = character,
			EquipTool = function(_, tool)
				tool.Parent = character
				player.Tool = tool
			end,
		})
		World:set(body, Components.InstanceId, player.UserId)
		World:set(body, Components.CurrentHealth, 100)
		World:set(body, Components.MaxHealth, 100)
		player.Body = body
		player.IsDown = false
		CharacterService.OnCharacterReady:Fire(body, player)
	end

	local function fall(player)
		player.IsDown = true
		World:remove(player.Body, Tags.Alive)
	end

	-- `back`: who left comes back, the same user.
	local function join(back: any?): any
		if not back then
			nextUserId += 1
		end
		local userId = if back then back.UserId else nextUserId
		local player: any = { Name = `player{userId}`, UserId = userId, Parent = H.Env }
		player.Entity = World:entity()
		World:set(player.Entity, Components.Player, player)
		profiles[player] = {
			Records = {},
			Settings = { IsAutoSkip = false },
			Entitlements = {},
			Level = 1,
			Xp = 0,
			Gems = 0,
			Loadout = { Owned = {}, Equipped = {}, Looks = {} },
		}
		table.insert(players, player)
		stand(player)
		WeaponService.OnDataLoaded(player)
		return player
	end

	local function leave(player)
		table.remove(players, table.find(players, player))
		RoundService.OnPlayerDisconnected(player)
		WeaponService.OnPlayerDisconnected(player)
		LoanerService.OnPlayerDisconnected(player)
		World:delete(player.Body)
		World:delete(player.Entity)
		profiles[player] = nil
	end

	local function gunOf(player): any
		return player.Tool.Gun
	end

	local isShooting = true
	local function frame()
		clock += STEP
		H.step(STEP)
		for _, run in table.clone(deferred) do
			run()
		end
		table.clear(deferred)
		if not isShooting then return end
		for _, player in players do
			if not player.IsDown then heard["Weapons.Fire"](player, vector.create(0, 0, -50), false) end
		end
	end

	-- Kills at most `rate` a second, none before a wave has had WALK seconds to come within reach.
	local WALK = 3
	local rate, due = 0, 0
	local waveAt = 0
	RoundService.OnRoundStarted:Connect(function()
		waveAt = TimeCore.GameClock
	end)
	local function kill()
		if TimeCore.GameClock < waveAt + WALK then return end
		due = math.min(due + rate * STEP, math.max(rate, 1))
		if due < 1 then return end
		local list = {}
		for entity, data in EnemyWorld:query(Components.Data) do
			if not data.IsProp and not data.IsBoss then table.insert(list, entity) end
		end
		for _, entity in list do
			if due < 1 then return end
			due -= 1
			EnemiesService.Kill(players[1].Body, entity, 1)
		end
	end

	-- Plays until `isOver` or `seconds` of the match are gone: whether it was over.
	local function play(seconds: number, isOver: (() -> boolean)?): boolean
		local from = TimeCore.GameClock
		while TimeCore.GameClock - from < seconds do
			kill()
			frame()
			if isOver and isOver() then return true end
		end
		return isOver == nil
	end

	local function begin(playerCount: number, round: number)
		RoundService.Stop()
		RoundService.IsScripted = false
		EnemiesService.ClearAll()
		isShooting, rate, due = false, 0, 0
		frame()
		while players[1] do
			leave(players[1])
		end
		event.IsOn, pod.IsDue, scene.IsOn, isSwitchedOn = false, false, false, true
		event.Gunner = nil
		for _ = 1, playerCount do
			join()
		end
		WeaponService.ResetRun()
		LoanerService.ResetRun()
		table.clear(sent)
		table.clear(notes)
		table.clear(pushed)
		table.clear(shots)
		bossAt = nil
		isShooting = true
		RoundService.MapName = "Baseplate"
		RoundService.Difficulty = "Normal"
		RoundService.JumpTo(round)
		play(20, function()
			return RoundService.State == RoundService.ERoundState.Fighting
		end)
	end

	local function isDropped(): boolean
		return #every("Loaners.Dropped") > 0
	end
	local function isEnded(): boolean
		return isDropped() and #every("Loaners.Ended") >= #every("Loaners.Dropped")
	end
	-- What `player` was last told is coming, and on which wave.
	local function coming(player): (number, number)
		local word = last("Loaners.Next", player)
		if not word then return 0, 0 end
		return word.Args[1], word.Args[2]
	end
	local function near(a: number, b: number): boolean
		return math.abs(a - b) <= 2.5 * STEP
	end

	-- ============================== One, from the word of it to dry ==============================

	where = "alone, wave 3"
	begin(1, 1)
	local one = players[1]
	local ownGun = gunOf(one)
	rate = 4
	play(1)
	local teased, teasedWave = coming(one)
	check(teased ~= 0 and teasedWave == LoanerCore.FIRST_WAVE, `{teased} is told, on wave {teasedWave}`)
	check(play(120, isDropped), "none comes")
	-- They have their time with it: what is left of the wave stays.
	rate = 0
	local dropped = last("Loaners.Dropped")
	check(RoundService.Round == LoanerCore.FIRST_WAVE, `it comes on wave {RoundService.Round}`)
	check(dropped.Args[1] == one and dropped.Args[2] == teased, "it is not what was teased")
	check(dropped.Args[4] == LoanerCore.FALL_SECONDS and #dropped.Args[5] == #LoanerCore.BOOSTED, "it is told of wrong")
	check(gunOf(one) == ownGun, "it is in hand before it lands")
	check(not pod.IsHeld and EventsService.IsBusy(), "the pod waits for it, or the mission's T-Rex does not")
	check(next(floorsHeld) ~= nil, "its floor is nobody's")
	local at = dropped.Args[3]
	local _, beside = EnemiesService.Spawn(EEnemiesIds.Basic, vector.create(at.x + 6, 0, at.z), 1, 1, 1)
	local _, far = EnemiesService.Spawn(EEnemiesIds.Basic, vector.create(at.x + 30, 0, at.z), 1, 1, 1)
	play(LoanerCore.FALL_SECONDS + 2 * STEP)
	check(table.find(pushed, beside) and not table.find(pushed, far), "its landing throws the wrong bodies")
	play(COMING - LoanerCore.FALL_SECONDS - 4 * STEP)
	check(gunOf(one) == ownGun, "it is in hand before it has flown there")
	play(4 * STEP)
	local loan = GUNS[teased]
	check(gunOf(one) == loan, `they hold the {gunOf(one).Name}`)
	check(notes[1] == `{one.Name} Loaner: {loan.Name}`, "the visit does not note it")
	check(last("Weapons.Equipped", one).Args[2] == 1, "the loan is told as another step of the ladder")
	table.clear(shots)
	play(4)
	local started = last("Loaners.Started")
	check(started and near(started.At, dropped.At + COMING), "the charge does not run from the first shot")
	local times = LoanerCore.DamageOf(loan, ownGun, 1)
	check(#shots > 0 and math.abs(shots[#shots].Times - times) < 1e-6, `it does not hit {times} times its own`)

	where = "a step bought meanwhile"
	local stepGun = GUNS[LADDER[2].Gun]
	check(WeaponService.Upgrade(one), "it is not sold")
	check(gunOf(one) == loan, "it takes the loan out of their hands")
	local word = last("Weapons.Equipped", one)
	check(word.Args[1] == loan.Id and word.Args[2] == 2, "their client is not told of the step")
	check(WeaponService.HeldGun(one).Id == stepGun.Id, "a trick reads the loan as theirs")
	play(4)
	local stronger = LoanerCore.DamageOf(loan, stepGun, 1)
	check(math.abs(shots[#shots].Times - stronger) < 1e-6, "the loan is not set against what they bought")
	check(play(LoanerCore.CHARGE_SECONDS + 1, isEnded), "it never runs dry")
	local ended = last("Loaners.Ended")
	check(near(ended.At, started.At + LoanerCore.CHARGE_SECONDS), `it lasts {ended.At - started.At} s`)
	check(ended.Args[2] == EEnds.Dry, "it ends another way")
	local nextId, nextWave = coming(one)
	check(last("Loaners.Next", one).At == ended.At, "the next is not told with its end")
	check(nextWave == LoanerCore.FIRST_WAVE + LoanerCore.EVERY_WAVES, `the next is told for wave {nextWave}`)
	check(nextId ~= teased and nextId ~= ownGun.Id and nextId ~= stepGun.Id, "the next is one they had")
	table.clear(shots)
	play(LoanerCore.DRY_SECONDS - 3 * STEP)
	check(#shots == 0 and gunOf(one) == loan, "dry, it still fires or is gone at once")
	play(2)
	check(gunOf(one) == stepGun, `they have the {gunOf(one).Name} back, not what they bought`)
	check(#shots > 0 and shots[#shots].Id == stepGun.Id and shots[#shots].Times == 1, "theirs does not fire as theirs")
	check(next(floorsHeld) == nil, "its floor is still held")
	check(not EventsService.IsBusy(), "it holds the events still")

	-- ============================== A whole run ==============================

	where = "four in a squad, thirty waves"
	begin(4, 1)
	rate = 14
	local had: { [any]: { [number]: boolean } } = {}
	local waves: { number } = {}
	for _, player in players do
		had[player] = {}
		for _, step in LADDER do
			had[player][step.Gun] = true
		end
	end
	local most, seen, longestWait = 0, 0, 0
	local waitFrom: number? = nil
	play(3000, function()
		if bossAt then
			for entity in EnemyWorld:query(Components.Data):with(Tags.Boss) do
				check(next(floorsHeld) == nil, "a boss comes with one out")
				EnemiesService.Kill(players[1].Body, entity, 1)
				bossAt = nil
				break
			end
		end
		if RoundService.State == RoundService.ERoundState.Resting then RoundService.EndRest() end
		-- How long a boss due is kept waiting by them alone.
		if RoundService.IsWaitingForEvent() then
			waitFrom = waitFrom or TimeCore.GameClock
			longestWait = math.max(longestWait, TimeCore.GameClock - (waitFrom :: number))
		else
			waitFrom = nil
		end
		local now = every("Loaners.Dropped")
		if #now > seen then
			local together: { [number]: boolean } = {}
			table.insert(waves, RoundService.Round)
			most = math.max(most, #now - seen)
			for index = seen + 1, #now do
				local player, gunId = now[index].Args[1], now[index].Args[2]
				check(not had[player][gunId], "one comes that its player had or has on their ladder")
				check(not together[gunId], "two of the squad get the same")
				check(now[index].At == now[seen + 1].At, "they do not come together")
				had[player][gunId], together[gunId] = true, true
			end
			seen = #now
		end
		return RoundService.Round >= 30
	end)
	check(most == 4 and #waves >= 5, `{#waves} times in thirty waves, {most} at once`)
	for index, wave in waves do
		local before = waves[index - 1]
		check(not before or wave - before >= LoanerCore.EVERY_WAVES, `they come on waves {before} and {wave}`)
		check(wave % RoundCore.BOSS_EVERY ~= 0, `one comes on the boss's wave, {wave}`)
	end
	check(longestWait < 2 + LoanerCore.DRY_SECONDS, `the boss waits {longestWait} s for them with nobody to shoot`)
	print(`  thirty waves of four: they came on waves {table.concat(waves, ", ")}`)

	-- ============================== What they wait for, and what waits for them ==============================

	where = "a wave nearly fought out"
	begin(1, 3)
	scene.IsOn = true
	rate = 0
	play(3)
	-- One at a time: with a quarter of it left the next countdown would begin (WayCore.OpensNext).
	rate = 4
	play(30, function()
		local left, whole = RoundService.WaveLeft()
		return left < whole * 0.5
	end)
	rate = 0
	scene.IsOn = false
	play(15)
	check(not isDropped(), "one comes over an empty map")
	rate = 30
	play(30, function()
		return RoundService.Round > 3
	end)
	rate = 0
	check(play(30, isDropped) and RoundService.Round == 4, "it does not come on the next wave")

	where = "an event"
	begin(1, 8)
	check(select(2, coming(players[1])) == 8, "a run that starts on wave 8 has none there")
	-- Neither waits for the other (the user, 2026-12-29).
	event.IsOn = true
	check(play(6, isDropped) and RoundService.Round == 8, "it waits for an event")
	begin(1, 8)
	check(play(6, isDropped), "none comes")
	check(EventsService.Start("Totem"), "an event waits for it")
	play(1)
	check(#every("Loaners.Ended") == 0, "the event ends it")

	where = "the upgrade pod"
	begin(1, 8)
	pod.IsDue = true
	check(play(6, isDropped) and RoundService.Round == 8, "it waits for the pod")

	where = "at a turret as they come"
	begin(2, 8)
	event.IsOn, event.Gunner = true, players[1]
	check(play(6, isDropped), "the other's waits for the gunner")
	play(5)
	check(
		#every("Loaners.Dropped") == 1 and last("Loaners.Dropped").Args[1] == players[2],
		"the gunner's comes to a turret"
	)
	event.Gunner = nil
	play(4 * STEP)
	check(#every("Loaners.Dropped") == 2 and last("Loaners.Dropped").Args[1] == players[1], "the gunner's never comes")
	play(30, isEnded)
	check(select(2, coming(players[1])) == 13, `the gunner's next is on wave {select(2, coming(players[1]))}`)
	begin(1, 8)
	event.IsOn, event.Gunner = true, players[1]
	play(6)
	check(not isDropped(), "one comes to a turret, alone")
	event.Gunner = nil
	check(play(1, isDropped), "none comes off the turret, alone")

	where = "auto-skip, killing fast"
	begin(1, 1)
	profiles[players[1]].Settings.IsAutoSkip = true
	rate = 40
	check(play(240, isDropped), "none comes")
	-- The countdown to the next wave is on already: it is the last one opened that counts.
	local opened = last("Rounds.Started").Args[1]
	check(opened == LoanerCore.FIRST_WAVE, `the first comes on wave {opened}`)
	play(30, isEnded)
	check(select(2, coming(players[1])) == opened + LoanerCore.EVERY_WAVES, "the next is counted from another wave")

	where = "a scene"
	begin(1, 8)
	scene.IsOn = true
	play(12)
	check(not isDropped(), "one comes in a scene")
	scene.IsOn = false
	check(play(10, isDropped), "none comes after it")

	where = "every monster dead as it comes"
	begin(1, 3)
	rate = 0
	check(play(10, isDropped), "none comes")
	local count = #every("Rounds.Preparing")
	rate = 60
	check(
		play(60, function()
			return #every("Rounds.Preparing") > count
		end),
		"no wave has a countdown any more"
	)
	local after = last("Rounds.Preparing").Args[1]
	check(after == 3 + LoanerCore.RUSHED_WAVES + 1, `the first countdown after is wave {after}'s`)

	where = "the boss due with one out"
	begin(1, 18)
	rate = 0
	check(play(10, isDropped), "none comes two waves before him")
	play(COMING + 1)
	rate = 90
	local dueAt: number? = nil
	play(90, function()
		if not dueAt and RoundService.IsBossTime() then dueAt = TimeCore.GameClock end
		return bossAt ~= nil
	end)
	check(bossAt ~= nil, "he never comes")
	check(next(floorsHeld) == nil and isEnded(), "he comes with it still out")
	check(dueAt ~= nil and (bossAt or 0) - (dueAt or 0) < 8, "he is kept waiting with nobody to shoot")
	print(
		string.format("  the boss due with one out and nobody to shoot: in %.1f s later", (bossAt or 0) - (dueAt or 0))
	)

	where = "the boss due with one out and an event on"
	begin(1, 18)
	rate = 0
	check(play(10, isDropped), "none comes")
	check(EventsService.Start("Totem"), "no event comes beside it")
	play(COMING + 1)
	rate = 90
	play(90, function()
		return RoundService.IsWaitingForEvent()
	end)
	local waitedFrom = TimeCore.GameClock
	check(play(6, isEnded) and TimeCore.GameClock - waitedFrom < 2, "it waits on the event with nobody to shoot")
	event.IsOn = false
	check(
		play(10, function()
			return bossAt ~= nil
		end),
		"he never comes"
	)

	where = "one after another"
	begin(1, 21)
	rate = 0
	local came: { [number]: number }, kinds, lentAll = {}, 0, 0
	for _, gun in DataCore.Weapons.All do
		if LoanerCore.IsLent(gun) and not WeaponService.IsOwn(players[1], gun) then
			lentAll += 1
		end
	end
	check(lentAll >= 18, `only {lentAll} to come`)
	-- One past them all, no more: from a wave whose boss is far enough off for all of them, as one due holds the next back.
	for index = 1, lentAll + 1 do
		table.clear(sent)
		LoanerService.ComeNow()
		check(isDropped(), `none comes the {index}th time`)
		if not isDropped() then break end
		local gun = GUNS[last("Loaners.Dropped").Args[2]]
		check(
			gun.Rarity == "Epic" or gun.Rarity == "Legendary" or gun.Rarity == "Mythic",
			`the {gun.Name} comes, a {gun.Rarity}`
		)
		check(came[gun.Id] == nil or index > lentAll, `the {gun.Name} comes again with others left`)
		if not came[gun.Id] then
			kinds += 1
		end
		check(came[gun.Id] ~= index - 1, `the {gun.Name} comes twice running`)
		came[gun.Id] = index
		play(40, isEnded)
		play(1)
	end
	check(kinds == lentAll, `{kinds} of {lentAll} came`)
	print(`  {lentAll} weapons to come to somebody on the starters`)

	-- ============================== How one ends early ==============================

	where = "down as it falls"
	begin(2, 3)
	rate = 0
	check(play(10, isDropped), "none comes")
	local first, second = players[1], players[2]
	play(1)
	fall(first)
	play(2 * STEP)
	local gone = every("Loaners.Ended")
	check(#gone == 1 and gone[1].Args[1] == first and gone[1].Args[2] == EEnds.Down, "it goes on without them")
	play(3)
	check(lentGuns.BoostOf(second, gunOf(second).Id) ~= nil, "the other's never comes")

	where = "down with it in hand, and up again"
	local held = gunOf(second).Id
	fall(second)
	play(2 * STEP)
	check(#every("Loaners.Ended") == 2 and not EventsService.IsBusy(), "it goes on")
	stand(first)
	stand(second)
	check(gunOf(second).Id == LADDER[1].Gun, "they stand up with it")
	table.clear(shots)
	play(2)
	check(#shots > 0 and shots[#shots].Times == 1, "they hit as with it")
	check(select(2, coming(second)) == 8 and select(2, coming(first)) == 8, "they are not told the next wave")
	check(coming(second) ~= held, "they are to get what they had")

	where = "a leaver, and back"
	begin(2, 3)
	rate = 0
	play(10, isDropped)
	play(COMING + 1)
	first, second = players[1], players[2]
	held = gunOf(first).Id
	leave(first)
	play(1)
	check(not isEnded() and next(floorsHeld) ~= nil, "the other's ends with them")
	for _ = 1, 30 do
		local back = join(first)
		play(0.3)
		local again = coming(back)
		check(again ~= held and again ~= 0, "back, they are to get what they had")
		leave(back)
	end
	local late = join()
	table.clear(sent)
	LoanerService.SendState(late)
	local state = last("Loaners.Dropped", late)
	check(state and state.Args[1] == second and state.Args[4] < 0, "a late one is not told what is out")
	check(last("Loaners.Started", late) ~= nil, "nor what is left of it")
	play(LoanerCore.CHARGE_SECONDS + 1)
	check(gunOf(late).Id == LADDER[1].Gun, "a late one has one with no capsule")
	check(not EventsService.IsBusy(), "it holds on after the last")

	where = "a weapon bought for the run"
	begin(1, 3)
	one = players[1]
	rate = 0
	play(0.5)
	local wanted = GUNS[(coming(one))]
	WeaponService.GiveForRun(one, wanted)
	play(0.5)
	check(coming(one) ~= wanted.Id, "they are lent what they just bought")
	check(play(20, isDropped), "none comes")
	play(COMING + 1)
	local padGun = LoadoutCore.ByTier[LoadoutCore.TIERS][1]
	if gunOf(one) == padGun then padGun = LoadoutCore.ByTier[LoadoutCore.TIERS][2] end
	WeaponService.GiveForRun(one, padGun)
	check(gunOf(one) ~= padGun, "a pad's weapon takes the loan away")
	play(LoanerCore.CHARGE_SECONDS + 2)
	check(gunOf(one) == padGun, "they do not have it after")

	where = "never fired"
	begin(1, 3)
	rate = 0
	play(20, isDropped)
	isShooting = false
	check(play(60, isEnded), "it is kept for good")
	local lasted = last("Loaners.Ended").At - last("Loaners.Dropped").At
	check(
		math.abs(lasted - COMING - LoanerCore.GRACE_SECONDS - LoanerCore.CHARGE_SECONDS) < 4 * STEP,
		`it lasts {lasted} s`
	)

	where = "the console's equip"
	begin(1, 3)
	rate = 0
	play(20, isDropped)
	play(COMING + 1)
	WeaponService.Equip(players[1], LADDER[3].Gun)
	play(1)
	check(isEnded() and last("Loaners.Ended").Args[2] == EEnds.Over, "it is not over")
	check(gunOf(players[1]).Id == LADDER[3].Gun and not EventsService.IsBusy(), "it stays")

	where = "a new run with one out"
	begin(1, 3)
	rate = 0
	play(20, isDropped)
	play(COMING + 1)
	WeaponService.ResetRun()
	LoanerService.ResetRun()
	check(isEnded() and last("Loaners.Ended").Args[2] == EEnds.Over, "it is not over")
	check(gunOf(players[1]).Id == LADDER[1].Gun, "they begin with it")

	-- ============================== Off ==============================

	where = "switched off"
	begin(1, 2)
	play(1)
	check(coming(players[1]) ~= 0, "nothing is told while it is on")
	isSwitchedOn = false
	rate = 4
	play(1)
	check(coming(players[1]) == 0, "its shape stays on the HUD")
	play(60)
	check(not isDropped(), "one comes")
	isSwitchedOn = true
	check(play(60, isDropped), "none comes once it is on again")

	where = "the tutorial"
	begin(1, 2)
	RoundService.IsScripted = true
	table.clear(sent)
	rate = 4
	play(60)
	check(#every("Loaners.Next") == 0 and not isDropped(), "it has them")

	where = "the live game"
	isLive = true
	begin(1, 2)
	rate = 4
	play(60)
	check(LoanerCore.IS_LIVE or (#every("Loaners.Next") == 0 and not isDropped()), "it has them")
	isLive = false

	-- ============================== The console ==============================

	where = "the console"
	begin(2, 5)
	rate = 0
	play(1)
	check(LoanerService.Give(players[1], LoadoutCore.ByName.Pistol) == nil, "a Pistol comes")
	local asked = LoadoutCore.ByName["Freeze Ray"]
	local came, why = LoanerService.Give(players[1], asked)
	check(came == asked, `the {asked.Name} does not come: {why}`)
	play(COMING + 1)
	check(gunOf(players[1]) == asked, "they do not hold it")
	came = LoanerService.Give(players[1], nil)
	check(came and came ~= asked, "another does not take its place")
	check(#every("Loaners.Ended") == 1, "the one before is not over")
	play(COMING + LoanerCore.CHARGE_SECONDS + 3)
	check(select(2, coming(players[1])) == 8, "it moves the waves they come on")
	local many = LoanerService.ComeNow()
	check(many == 2, `{many} come at once`)

	where = "what is told of a loan"
	for _, gun in DataCore.Weapons.All do
		check(LoanerCore.ROWS[gun.Name], `the {gun.Name} has no row (loaners.luau rows)`)
		for name in LoanerCore.PassivesOf(gun) do
			check(table.find(LoanerCore.BOOSTED, name), `the {gun.Name}'s {name} is never told`)
		end
	end

	print(if failed == 0 then `all {checks} checks passed` else `{failed} of {checks} checks FAILED`)
	if failed > 0 then process.exit(1) end
end
