-- Loads the project's modules under lune by mapping Roblox paths onto files, with the engine stubbed.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local ROOT = ""
local MOUNTS = {
	["ReplicatedStorage/Packages"] = "Packages",
	["ReplicatedStorage/Shared"] = "src/Game/Shared",
	["ReplicatedStorage/GlobalShared"] = "src/Global/Shared",
	["ReplicatedStorage/Types"] = "src/Global/Types",
	["ReplicatedStorage/Data"] = "src/Global/Data",
	["ServerScriptService/Server"] = "src/Game/Server",
	["ServerScriptService/GlobalServer"] = "src/Global/Server",
	["ServerScriptService/GlobalServer"] = "src/Global/Server",
	["StarterPlayer/StarterPlayerScripts/Client"] = "src/Game/Client",
	["StarterPlayer/StarterPlayerScripts/GlobalClient"] = "src/Global/Client",
}
local STUBS = {
	["ReplicatedStorage/Packages/jabby"] = { register = function() end, applets = { world = {} } },
	["ReplicatedStorage/Packages/Butler"] = {},
	["ReplicatedStorage/Packages/Ignis"] = {
		Register = function(module)
			return module
		end,
	},
	["ReplicatedStorage/Packages/Signal"] = {
		new = function()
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
		end,
	},
}

-- PlaceId: what `game.PlaceId` reads, for a module that does one thing in the lobby and another in a match.
-- Task, Os: the `task` and `os` modules are given (a check on a clock of its own stands them in).
-- Env: globals given in place of the harness's own (a CFrame on native vectors, a `warn` that is counted).
-- Rewrite: by a module's path, its source as it is to be loaded (a native vector has no Magnitude here).
local Harness = {
	Gravity = 196.2,
	Heartbeats = {},
	-- What waits for the next step alone (a signal's Once).
	Next = {},
	PlaceId = 0,
	Task = require("@lune/task"),
	Os = os,
	Seed = nil :: number?,
	Env = {} :: { [string]: any },
	Rewrite = {} :: { [string]: (string) -> string },
}
local cache = {}
local proxyOf

local function fileFor(path: string): string?
	for prefix, dir in MOUNTS do
		if path == prefix or string.sub(path, 1, #prefix + 1) == prefix .. "/" then
			local rest = string.sub(path, #prefix + 2)
			local file = ROOT .. "/" .. dir .. (if rest ~= "" then "/" .. rest else "")
			for _, candidate in { file .. ".luau", file .. ".lua", file .. "/init.luau", file .. "/init.lua" } do
				if fs.isFile(candidate) then return candidate end
			end
			local project = file .. "/default.project.json"
			if fs.isFile(project) then
				local tree = serde.decode("json", fs.readFile(project)).tree
				if tree["$path"] then return file .. "/" .. tree["$path"] end
			end
			if fs.isDir(file) then return file end
		end
	end
	return nil
end

local signal = {
	Connect = function(_, fn)
		table.insert(Harness.Heartbeats, fn)
		return { Disconnect = function() end }
	end,
	-- Run as the next step begins.
	Once = function(_, fn)
		table.insert(Harness.Next, fn)
		return { Disconnect = function() end }
	end,
}
local services = {
	RunService = {
		Heartbeat = signal,
		PreSimulation = signal,
		PreRender = signal,
		IsStudio = function()
			return true
		end,
	},
	Workspace = {
		Gravity = 196.2,
		FindFirstChild = function()
			return nil
		end,
		GetDescendants = function()
			return {}
		end,
	},
}

-- Roblox's Random, as far as the modules loaded here use it. Not the engine's sequence: only as repeatable.
local Random = {}
Random.__index = Random

-- What a Random made with no seed starts from: the clock, or each its own from Harness.Seed on, for a check that must
-- run the same again.
local function unseeded(): number
	if not Harness.Seed then return os.clock() * 1e6 end
	Harness.Seed += 1
	return Harness.Seed
end

function Random.new(seed: number?)
	return setmetatable({ State = (math.floor(seed or unseeded()) * 2654435761 + 1013904223) % 4294967296 }, Random)
end

function Random:NextNumber(low: number?, high: number?): number
	local state = self.State
	state = bit32.bxor(state, bit32.lshift(state, 13))
	state = bit32.bxor(state, bit32.rshift(state, 17))
	state = bit32.bxor(state, bit32.lshift(state, 5))
	self.State = state
	local unit = state / 4294967296
	return if low then low + (high - low) * unit else unit
end

function Random:NextInteger(low: number, high: number): number
	return math.min(low + math.floor(self:NextNumber() * (high - low + 1)), high)
end

Harness.Random = Random

-- A module (by its Roblox path, `ServerScriptService/Server/Services/RoundService`) or a service (`Players`) stood in
-- for, so a module whose requires reach the engine or a whole service can be loaded with them faked.
function Harness.Stub(path: string, value: any)
	STUBS[path] = value
end

function Harness.StubService(name: string, value: any)
	services[name] = value
end

-- A module's file in place of the one its path maps to (a before copy of it, for a before / after), by Roblox path.
local REPLACED = {}

function Harness.Replace(path: string, file: string)
	REPLACED[path] = file
end

-- Every module loaded is loaded again from here on: a module that reads its place (Harness.PlaceId) as it loads, tried
-- in another.
function Harness.Forget()
	table.clear(cache)
	table.clear(Harness.Heartbeats)
	table.clear(Harness.Next)
end

local function requireModule(proxy)
	local path = rawget(proxy, "__path")
	if STUBS[path] then return STUBS[path] end
	if cache[path] ~= nil then return cache[path] end
	local file = REPLACED[path] or fileFor(path)
	assert(file and fs.isFile(file), "cannot resolve " .. path)
	local isInit = string.find(file, "/init%.luau?$") ~= nil
	local env = setmetatable({
		game = proxyOf("game"),
		script = proxyOf(path),
		require = requireModule,
		Vector3 = roblox.Vector3,
		CFrame = roblox.CFrame,
		Vector2 = roblox.Vector2,
		UDim2 = roblox.UDim2,
		Random = Random,
		Color3 = roblox.Color3,
		NumberRange = {
			new = function(low: number, high: number?)
				return { Min = low, Max = high or low }
			end,
		},
		Enum = (roblox :: any).Enum,
		-- Only what a module makes to hand back to the engine (DataStoreGetOptions).
		Instance = {
			new = function()
				return {}
			end,
		},
		debug = { profilebegin = function() end, profileend = function() end },
		warn = print,
		task = Harness.Task,
		os = Harness.Os,
	}, { __index = _G })
	for name, value in Harness.Env do
		env[name] = value
	end
	local source = fs.readFile(file)
	local rewrite = Harness.Rewrite[path]
	if rewrite then source = rewrite(source) end
	local fn = luau.load(luau.compile(source), { debugName = path, environment = env, codegenEnabled = true })
	local result = fn()
	cache[path] = result
	return result
end

function proxyOf(path: string)
	return setmetatable({ __path = path }, {
		__index = function(self, key)
			if key == "Parent" then
				local parent = string.match(path, "^(.*)/[^/]+$")
				return proxyOf(parent or "game")
			end
			if key == "PlaceId" and path == "game" then return Harness.PlaceId end
			if key == "GetService" then
				return function(_, name)
					return services[name] or proxyOf(name)
				end
			end
			if key == "PlaceId" and Harness.PlaceId then return Harness.PlaceId end
			if key == "WaitForChild" then
				return function(_, child)
					return proxyOf(path .. "/" .. child)
				end
			end
			if key == "FindFirstChild" then
				-- A module or a folder of ours (DeepCore's Fields); nothing else is in a place here.
				return function(_, child)
					local childPath = path .. "/" .. tostring(child)
					return if fileFor(childPath) then proxyOf(childPath) else nil
				end
			end
			if key == "GetChildren" then
				return function()
					local dir = fileFor(path)
					local out = {}
					if dir and fs.isDir(dir) then
						for _, name in fs.readDir(dir) do
							local base = string.match(name, "^(.-)%.luau?$")
							if base then
								local child = proxyOf(path .. "/" .. base)
								rawset(child, "IsA", function(_, class)
									return class == "ModuleScript"
								end)
								table.insert(out, child)
							end
						end
					end
					return out
				end
			end
			if key == "Name" then return string.match(path, "[^/]+$") end
			return proxyOf(path .. "/" .. key)
		end,
	})
end

function Harness.require(path: string)
	return requireModule(proxyOf(path))
end

function Harness.step(dt: number)
	local waiting = Harness.Next
	Harness.Next = {}
	for _, fn in waiting do
		fn(dt)
	end
	for _, fn in Harness.Heartbeats do
		fn(dt)
	end
end

return function(root)
	ROOT = root
	return Harness
end
