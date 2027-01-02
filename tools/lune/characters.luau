-- Headless check of the character entities (GlobalShared/Modding/CharacterEvents) while bodies load: somebody who leaves,
-- or stands up as another body, before theirs is whole must leave nothing in the world. In the live game such a leaver
-- broke it for whoever watched (jecs: "invalid entities", then "columns_map" at every later look for a character).
-- Run from the repo root after changing CharacterEvents, PlayerEvents or the jecs package:
--   lune run tools/lune/characters.luau "$PWD" [another CharacterEvents.luau to try in its place]
local process = require("@lune/process")
local task = require("@lune/task")

local H = require("./harness")(process.args[1])
if process.args[2] then H.Replace("ReplicatedStorage/GlobalShared/Modding/CharacterEvents", process.args[2]) end

local failed = 0
local function check(isRight: any, what: string)
	if not isRight then
		failed += 1
	end
	print(`  {if isRight then "ok  " else "FAIL"} {what}`)
end

local function signal()
	local listeners: { [any]: true } = {}
	return {
		Connect = function(_, fn)
			listeners[fn] = true
			return {
				Disconnect = function()
					listeners[fn] = nil
				end,
			}
		end,
		Fire = function(_, ...)
			for fn in table.clone(listeners) do
				task.spawn(fn, ...)
			end
		end,
	}
end

-- As the package's: once destroyed it is an empty table.
local Butler = {}
Butler.__index = Butler
function Butler.new()
	return setmetatable({ Held = {} }, Butler)
end
function Butler.Connect(self: any, from: any, fn: any)
	table.insert(self.Held, from:Connect(fn))
end
Butler.Once = Butler.Connect
function Butler.Destroy(self: any)
	for _, held in self.Held do
		held:Disconnect()
	end
	setmetatable(self, nil)
end

local fired: { [string]: number } = {}
H.Stub("ReplicatedStorage/Packages/Butler", Butler)
H.Stub("ReplicatedStorage/Packages/Ignis", {
	Register = function(module)
		return module
	end,
	RegisterLifecycle = function(name: string)
		return {
			Fire = function()
				fired[name] = (fired[name] or 0) + 1
			end,
		}
	end,
})
H.StubService("RunService", {
	IsStudio = function()
		return false
	end,
	IsClient = function()
		return false
	end,
	IsServer = function()
		return true
	end,
})

local CharacterEvents = H.require("ReplicatedStorage/GlobalShared/Modding/CharacterEvents")
local World = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/World")
local WorldRef = H.require("ReplicatedStorage/GlobalShared/ECS/References/WorldRef")
local Components = H.require("ReplicatedStorage/GlobalShared/ECS/Components")
local find = H.require("ReplicatedStorage/GlobalShared/Utils/Functions/getCharacterEntityFromPlayer")

-- A body whose parts come when `load` is called.
local function newBody()
	local parts: { [string]: any } = {}
	local function wait(_, name: string)
		while not parts[name] do
			task.wait()
		end
		return parts[name]
	end
	local body: any = { WaitForChild = wait }
	function body.Load()
		parts.HumanoidRootPart, parts.Head, parts.Animator = {}, {}, {}
	end
	parts.Humanoid = { Health = 100, Died = signal(), WaitForChild = wait }
	return body
end

local function join(body: any?): any
	local player: any = { Character = body, CharacterAdded = signal(), CharacterRemoving = signal() }
	local entity = WorldRef:EntityRef(player)
	World:set(entity, Components.Player, player)
	World:set(entity, Components.Butler, Butler.new())
	task.spawn(function()
		local ok, err = pcall(CharacterEvents.OnPlayerConnected, player, entity)
		if not ok then check(false, `joining: {string.sub(string.gsub(tostring(err), "%s+", " "), -90)}`) end
	end)
	function player.Leave()
		World:get(entity, Components.Butler):Destroy()
		WorldRef:Nuke(player, entity)
	end
	return player
end

local function look(player: any): (boolean, any)
	local ok, entity = pcall(find, player)
	return ok, if ok and entity then World:get(entity, Components.Model) else entity
end

local function stand(player: any, body: any)
	if player.Character then player.CharacterRemoving:Fire(player.Character) end
	player.Character = body
	player.CharacterAdded:Fire(body)
end

local first = newBody()
first.Load()
local stays = join(first)
local ok, model = look(stays)
check(ok and model == first and fired.OnCharacterAdded == 1, "whoever is in with a whole body has it, told once")

local halfway = newBody()
local leaver = join(halfway)
leaver.Leave()
halfway.Load()
task.wait(0.1)
check(WorldRef:Search(halfway) == nil, "a leaver's body that comes whole after them is nobody's")

for number = 1, 5 do
	local body = newBody()
	local player = join(body)
	body.Load()
	task.wait(0.05)
	local isFine, found = look(player)
	check(isFine and found == body, `who joins after them has a body ({number})`)
end

local again = newBody()
again.Load()
stand(stays, again)
ok, model = look(stays)
check(ok and model == again, "whoever was in stands up anew")

local slow, quick = newBody(), newBody()
local changer = join(slow)
quick.Load()
stand(changer, quick)
slow.Load()
task.wait(0.1)
ok, model = look(changer)
check(ok and model == quick, "a second body before the first was whole: the second is theirs")
check(WorldRef:Search(slow) == nil, "and the first is nobody's")

local late = join(nil)
local body = newBody()
stand(late, body)
body.Load()
task.wait(0.05)
ok, model = look(late)
check(ok and model == body, "whoever joins with no body yet has it once it stands")

print(`{failed} failed`)
if failed > 0 then process.exit(1) end
