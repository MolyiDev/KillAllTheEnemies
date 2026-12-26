-- A player who leaves as an event names them, against both networks' real code (blink/postprocess.py): the server's
-- packet with that player's place empty, as Roblox hands it over, read by the client. What comes after it must arrive,
-- the event about them alone must not, and one with a list keeps the rest of the list in its places.
--   lune run tools/lune/leavers.luau "$PWD" [another client folder, to see it fail]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local task = require("@lune/task")
local roblox = require("@lune/roblox")

local ROOT = process.args[1]
local CLIENT = process.args[2] or `{ROOT}/src/Global/Client`
local failed, checked = 0, 0
local function check(isTrue: any, what: string)
	checked += 1
	if isTrue then return end
	failed += 1
	print("  FAIL " .. what)
end

local function player(name: string, id: number): any
	return {
		Name = name,
		UserId = id,
		ClassName = "Player",
		Parent = true,
		IsPlayer = true,
		IsA = function(_, class: string)
			return class == "Player"
		end,
	}
end
local joiner, stayer, leaver = player("Joiner", 1), player("Stayer", 2), player("Leaver", 3)

-- One side of a network: its module, what it sent (the server's), and how a packet is handed to it (the client's).
local function side(path: string, isServer: boolean): (any, { any }, { [string]: (...any) -> () }, () -> ())
	local sent, heard = {}, {}
	local beat: (() -> ())? = nil
	local function remote(kind: string)
		return {
			Name = kind,
			FireClient = function(_, to: any, packet: buffer, instances: { any })
				-- The engine copies what it sends; Blink clears its table for the next packet.
				table.insert(sent, { To = to, Packet = packet, Instances = table.clone(instances) })
			end,
			OnClientEvent = {
				Connect = function(_, fn)
					heard[kind] = fn
				end,
			},
			OnServerEvent = { Connect = function() end },
		}
	end
	local signal = { Connect = function() end }
	local services = {
		Players = {
			PlayerRemoving = signal,
			PlayerAdded = signal,
			GetPlayers = function()
				return { joiner }
			end,
		},
		RunService = {
			IsRunning = function()
				return true
			end,
			IsServer = function()
				return isServer
			end,
			IsClient = function()
				return not isServer
			end,
			Heartbeat = {
				Connect = function(_, fn)
					beat = fn
				end,
			},
		},
		ReplicatedStorage = setmetatable({
			FindFirstChild = function(_, name: string)
				return remote(if string.find(name, "UNRELIABLE", 1, true) then "Unreliable" else "Reliable")
			end,
			WaitForChild = function(_, name: string)
				return remote(if string.find(name, "UNRELIABLE", 1, true) then "Unreliable" else "Reliable")
			end,
		}, {
			__index = function()
				return { Utils = { frameCosts = "frameCosts" } }
			end,
		}),
	}
	local env = setmetatable({
		game = {
			GetService = function(_, name: string)
				return services[name]
			end,
		},
		require = function()
			return { IsOn = false, Seconds = {} }
		end,
		task = task,
		Vector3 = roblox.Vector3,
		typeof = function(value: any)
			return if type(value) == "table" and value.IsPlayer then "Instance" else typeof(value)
		end,
		warn = function() end,
		-- Blink marks its scope as running here: each side is a machine of its own.
		_G = {},
	}, { __index = _G })
	local module = luau.load(luau.compile(fs.readFile(path)), { environment = env, debugName = path })()
	return module, sent, heard, function()
		if beat then beat() end
	end
end

for _, case in
	{
		{
			Name = "NetworkMeta",
			Fire = function(server)
				server.Profile.Public.Fire(joiner, leaver, 3, 1, 10, 1, 5, 0)
				server.Profile.Public.Fire(joiner, stayer, 7, 1, 20, 2, 6, 0)
				server.Missions.BravoFreed.Fire(joiner, 2, { stayer, leaver, joiner }, { 10, 20, 30 }, true, 1)
				server.Profile.Sync.Fire(joiner, 500, true, 12, 1)
			end,
			Listen = function(client, got)
				client.Profile.Public.On(function(who, level)
					table.insert(got, `Public {who.Name} {level}`)
				end)
				client.Missions.BravoFreed.On(function(_, takers, golds)
					for i, taker in takers do
						table.insert(got, `Freed {taker.Name} {golds[i]}`)
					end
				end)
				client.Profile.Sync.On(function(gems)
					table.insert(got, `Sync {gems}`)
				end)
			end,
			Wanted = { "Public Stayer 7", "Freed Stayer 10", "Freed Joiner 30", "Sync 500" },
		},
		{
			Name = "Network",
			Fire = function(server)
				server.Rest.Choice.Fire(joiner, leaver, 1)
				server.Events.SiegeGunners.Fire(joiner, { leaver, joiner }, { 4, 5 })
				server.Rest.Choice.Fire(joiner, stayer, 2)
			end,
			Listen = function(client, got)
				client.Rest.Choice.On(function(who, choice)
					table.insert(got, `Choice {who.Name} {choice}`)
				end)
				client.Events.SiegeGunners.On(function(players, turrets)
					for i, gunner in players do
						table.insert(got, `Gunner {gunner.Name} {turrets[i]}`)
					end
				end)
			end,
			Wanted = { "Gunner Joiner 5", "Choice Stayer 2" },
		},
	}
do
	local server, sent, _, send = side(`{ROOT}/src/Global/Server/{case.Name}.luau`, true)
	local client, _, heard = side(`{CLIENT}/{case.Name}.luau`, false)
	local got = {}
	case.Listen(client.Server, got)
	case.Fire(server.Server)
	send()
	check(#sent == 1, `{case.Name}: {#sent} packets, not one`)
	for _, packet in sent do
		for i, instance in packet.Instances do
			if instance == leaver then packet.Instances[i] = nil end
		end
		local isRead, why = pcall(heard.Reliable, packet.Packet, packet.Instances)
		check(isRead, `{case.Name}: {why}`)
	end
	check(
		table.concat(got, ", ") == table.concat(case.Wanted, ", "),
		`{case.Name}: got [{table.concat(got, ", ")}], not [{table.concat(case.Wanted, ", ")}]`
	)
end

print(`{checked} checks, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
