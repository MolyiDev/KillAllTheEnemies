-- When a client on Automatic draws less (GraphicsQualityController) with no engine: the real module over made-up frame
-- rates. `lune run tools/lune/graphics.luau "$PWD"` after changing it.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local root = process.args[1] or "."

local function signal()
	local listeners = {}
	return {
		Connect = function(_, listener)
			listeners[listener] = true
			return {
				Disconnect = function()
					listeners[listener] = nil
				end,
			}
		end,
		Fire = function(_, ...)
			for listener in table.clone(listeners) do
				listener(...)
			end
		end,
		Count = function()
			local count = 0
			for _ in listeners do
				count += 1
			end
			return count
		end,
	}
end

local any
any = setmetatable({}, {
	__index = function()
		return any
	end,
	__call = function()
		return any
	end,
})

-- The module as a client starts it. `saved`: the player's own level, 0 for Automatic.
local function start(isPhone: boolean, saved: number)
	local preRender, focused, released = signal(), signal(), signal()
	local changes = 0
	local services = {
		RunService = { PreRender = preRender },
		UserInputService = {
			TouchEnabled = isPhone,
			KeyboardEnabled = not isPhone,
			WindowFocused = focused,
			WindowFocusReleased = released,
		},
		Lighting = {
			GlobalShadows = true,
			GetChildren = function()
				return {}
			end,
		},
	}
	local modules = {
		Ignis = {
			Register = function(module)
				return module
			end,
		},
		Signal = {
			new = function()
				local made = signal()
				made:Connect(function()
					changes += 1
				end)
				return made
			end,
		},
		frameLabel = function(_, hook)
			return hook
		end,
	}
	local tree
	tree = setmetatable({}, {
		__index = function(_, key)
			return modules[key] or (if key == "UiClock" or key == "SoundsCore" or key == "vide" then any else tree)
		end,
	})
	local module = luau.load(fs.readFile(`{root}/src/Global/Client/Controllers/GraphicsQualityController.luau`), {
		debugName = "GraphicsQualityController",
		environment = {
			game = {
				GetService = function(_, name: string)
					return services[name] or tree
				end,
			},
			script = tree,
			require = function(asked)
				return asked
			end,
			UserSettings = function()
				return {
					GetService = function()
						return setmetatable({
							SavedQualityLevel = { Value = saved },
							GetPropertyChangedSignal = signal,
						}, {
							__index = function()
								error("a script may not read it")
							end,
						})
					end,
				}
			end,
		},
	})()
	module.OnStart()

	return {
		Module = module,
		Focused = focused,
		Released = released,
		PreRender = preRender,
		Changes = function()
			return changes
		end,
		Play = function(fps: number, seconds: number)
			for _ = 1, math.round(fps * seconds) do
				preRender:Fire(1 / fps)
			end
		end,
	}
end

local failures = 0
local function check(name: string, isRight: boolean, said: string)
	if not isRight then
		failures += 1
	end
	print(`{if isRight then "ok  " else "FAIL"} {name}: {said}`)
end
local function checkDrawn(name: string, client, scale: number, tier: number)
	local module = client.Module
	check(name, module.Scale() == scale and module.Tier() == tier, `scale {module.Scale()}, tier {module.Tier()}`)
end

local phone = start(true, 0)
phone.Play(58, 60)
checkDrawn("a phone smooth on wave 1", phone, 1, 2)
-- Its windows follow each other, so the first slow one may be 40 s in, and the next 20 s after.
phone.Play(12, 60)
checkDrawn("then at 12 for 60 s", phone, 0.4, 1)
check("and is watched no more", phone.PreRender.Count() == 0, `{phone.Changes()} changes in all`)

phone = start(true, 0)
phone.Play(58, 60)
phone.Play(12, 40)
checkDrawn("at 12 for 40 s", phone, 0.7, 1)
phone.Play(50, 120)
checkDrawn("smooth again: one step down, for good", phone, 0.7, 1)

phone = start(true, 0)
phone.Play(58, 45)
for _ = 1, 20 do
	phone.PreRender:Fire(1.8)
	phone.Play(58, 28)
end
checkDrawn("twenty freezes of 1.8 s (a nuke)", phone, 1, 2)
phone.Play(10, 8)
phone.Play(55, 60)
checkDrawn("8 s at 10", phone, 1, 2)
phone.PreRender:Fire(300)
phone.Play(58, 60)
checkDrawn("the app put away for 5 minutes", phone, 1, 2)

phone = start(true, 0)
phone.Play(35, 60)
checkDrawn("35 as the place opens, and on", phone, 0.7, 1)
phone.Play(30, 300)
checkDrawn("30 for 5 minutes more (battery saver)", phone, 0.7, 1)

phone = start(true, 4)
local own = phone.Module.Scale()
phone.Play(10, 300)
checkDrawn("a level of the player's own at 10", phone, own, 2)

local pc = start(false, 0)
pc.Play(60, 60)
pc.Released:Fire()
pc.Play(15, 300)
checkDrawn("a PC's window out of front at 15", pc, 1, 3)
pc.Focused:Fire()
pc.Play(60, 60)
checkDrawn("and back in front", pc, 1, 3)
pc.Play(15, 45)
checkDrawn("a PC at 15 in front", pc, 0.4, 1)

local timed = start(true, 0)
timed.Play(58, 45)
local from = os.clock()
for _ = 1, 1_000_000 do
	timed.PreRender:Fire(1 / 60)
end
local all = os.clock() - from
local empty = signal()
empty:Connect(function() end)
from = os.clock()
for _ = 1, 1_000_000 do
	empty:Fire(1 / 60)
end
print(string.format("\nthe watching itself: %.3f microseconds a frame here", all - (os.clock() - from)))

print(if failures == 0 then "All right." else `{failures} FAILED`)
process.exit(if failures == 0 then 0 else 1)
