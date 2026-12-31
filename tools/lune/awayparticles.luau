-- fxBudget while the window is away and after a freeze: what was thrown away is cleared as it comes back, a burst after a freeze is let go
-- of, a warning (Throw) never is, and what is not there does not count. From the repo root: lune run tools/lune/awayparticles.luau
local fs, luau, process = require("@lune/fs"), require("@lune/luau"), require("@lune/process")
local source = fs.readFile(process.args[1] or "src/Global/Client/Utils/fxBudget.luau")
local clock, bad = 100, 0
local function check(isGood: boolean, what: string)
	if not isGood then
		bad += 1
	end
	print((if isGood then "ok   " else "FAIL ") .. what)
end
local function event()
	local own = {}
	function own:Connect(run)
		own.Fire = run
	end
	return own
end
local released, focused, beat = event(), event(), event()
local services = {
	RunService = { Heartbeat = beat },
	UserInputService = { WindowFocusReleased = released, WindowFocused = focused },
	Workspace = { CurrentCamera = nil },
}
local function node(name: string): any
	return setmetatable({ Name = name }, {
		__index = function(_, key)
			return node(key)
		end,
	})
end
local modules = {
	GraphicsQualityController = {
		Tier = function()
			return 3
		end,
	},
	frameLabel = function(_, run)
		return run
	end,
	hiddenBodies = {
		Bodies = {},
		Covers = function()
			return false
		end,
	},
}
local fxBudget = luau.load(luau.compile(source), {
	environment = {
		game = {
			GetService = function(_, name)
				return services[name]
			end,
		},
		script = node("script"),
		os = {
			clock = function()
				return clock
			end,
		},
		Random = {
			new = function()
				return {
					NextNumber = function()
						return 0.5
					end,
				}
			end,
		},
		require = function(at)
			return modules[at.Name]
		end,
	},
	injectGlobals = true,
})()
local function emitter(isThere: boolean?): any
	local own = { Held = 0, Cleared = 0 }
	function own:Emit(count)
		own.Held += count
	end
	function own:Clear()
		own.Held, own.Cleared = 0, own.Cleared + 1
	end
	function own:IsDescendantOf()
		return isThere ~= false
	end
	return own
end
local function frame(seconds: number)
	clock += seconds
	beat.Fire()
end

local aura, warning = emitter(), emitter()
frame(0)
focused.Fire()
fxBudget.Emit(aura, 10)
check(aura.Held == 10, "in front: a burst is whole")
focused.Fire()
check(aura.Cleared == 0, "in front: nothing to clear")
released.Fire()
for _ = 1, 3000 do
	frame(1 / 60)
	fxBudget.Emit(aura, 10)
	fxBudget.Throw(warning, 1)
end
check(aura.Held > 1000 and warning.Held == 3000, "away: it piles up")
focused.Fire()
check(aura.Held == 0 and warning.Held == 0 and aura.Cleared == 1, "back: all of it cleared, once")
check(fxBudget.Alive() == 0, "back: what was cleared does not count")
fxBudget.Emit(aura, 700)
check(aura.Held == 700, "back: the next burst is whole")
frame(20)
aura.Held, warning.Held = 0, 0
clock += 5
fxBudget.Emit(aura, 500)
fxBudget.Throw(warning, 1)
check(aura.Held == 0, "after a freeze: the burst is let go of")
check(warning.Held == 1, "after a freeze: a warning is not")
check(fxBudget.Alive() < 1, "after a freeze: what was not thrown does not count")
frame(0)
fxBudget.Emit(aura, 5)
check(aura.Held == 5, "the frame after: thrown again")
released.Fire()
local from = os.clock()
for _ = 1, 20000 do
	fxBudget.Throw(emitter(false), 1)
end
check(os.clock() - from < 2, "away: thousands of emitters come and gone are let go of")
print(bad .. " failed")
