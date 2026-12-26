-- The emote wheel's hand, played headless: the real EmotesController/Wheel on stand-ins for the engine and the
-- controllers round it (a mouse, a pad, a clock moved by hand).
--   lune run tools/lune/emotewheel.luau "$PWD"
-- What a tap, a hold, the middle, a locked slot, a lost window, a screen coming up and a shared pad button must do.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local ROOT = process.args[1] or "."
local Vector2 = roblox.Vector2
local failures = 0
local function check(name: string, isTrue: boolean)
	if not isTrue then
		failures += 1
	end
	print(`{if isTrue then "ok  " else "FAIL"} {name}`)
end

-- A world of its own for each case.
local function world(options: { [string]: any })
	local w = {
		Time = 100,
		Delayed = {} :: { { At: number, Run: () -> () } },
		Deferred = {} :: { () -> () },
		Steps = {} :: { [any]: () -> () },
		Played = {} :: { number },
		Bound = {} :: { [string]: (boolean, any) -> () },
		Mouse = Vector2.new(0, 0),
		Stick = Vector2.new(0, 0),
		IsMenu = false,
		Sounds = {} :: { string },
		IsPointing = false,
		Last = options.Last or 0,
		MouseBehavior = options.MouseBehavior or "Default",
	}
	local signals: { [string]: { (...any) -> () } } = {}
	local function signal(name: string)
		signals[name] = signals[name] or {}
		return {
			Connect = function(_, listener)
				table.insert(signals[name], listener)
				local isStep = name == "PreRender"
				if isStep then w.Steps[listener] = listener end
				return {
					Disconnect = function()
						w.Steps[listener] = nil
					end,
				}
			end,
		}
	end
	function w.Fire(name: string, ...)
		for _, listener in signals[name] or {} do
			listener(...)
		end
	end
	local function source(value)
		return function(...)
			if select("#", ...) > 0 then value = ... end
			return value
		end
	end
	local effects = {}
	local vide = {
		source = source,
		derive = function(run)
			return run
		end,
		effect = function(run)
			table.insert(effects, run)
			run()
		end,
		untrack = function(run)
			return run()
		end,
		-- As vide's: what destroys it first, then what it returned.
		root = function(run)
			return function() end, run()
		end,
		batch = function(run)
			run()
		end,
	}
	local layout = options.Layout or { 1, 2, 3, 4 }
	local owned = options.Owned or { [1] = true, [2] = true, [3] = true, [4] = true }
	local emotes = {
		IsLoaded = source(true),
		Owned = source(owned),
		Layout = source(layout),
		Last = function(id)
			if id then w.Last = id end
			return w.Last
		end,
		CanPlay = function()
			return true
		end,
		Play = function(id)
			table.insert(w.Played, id)
			w.Last = id
		end,
	}
	local byId = {}
	for id = 1, 8 do
		byId[id] = { Id = id }
	end
	local keys = options.Keys or { Emotes = { B = true, DPadLeft = true }, AutoSkip = { DPadLeft = true } }
	local stubs: { [string]: any } = {
		vide = vide,
		BlurController = { SetSoft = function() end },
		CameraController = {
			IsScripted = function()
				return false
			end,
			IsMouseFreed = function()
				return false
			end,
			SetPointing = function(isOn)
				w.IsPointing = isOn
			end,
		},
		GamepadController = {
			IsMenuOpen = function()
				return w.IsMenu
			end,
			Rumble = function() end,
			PushBack = function()
				return function() end
			end,
		},
		KeybindsController = {
			Bind = function(action, listener)
				w.Bound[action] = listener
			end,
			Key = function()
				return source(nil)
			end,
		},
		EmotesCore = {
			WheelOf = function(layout_)
				local open = {}
				for _, id in layout_ do
					if id ~= 255 then table.insert(open, id) end
				end
				return open
			end,
		},
		DataCore = { Emotes = { ById = byId } },
		KeybindsCore = {
			InputValue = function(input)
				return input.KeyCode
			end,
			IsBound = function(action, value)
				return keys[action] ~= nil and keys[action][value] == true
			end,
			IsHeld = function()
				return false
			end,
		},
		SoundsCore = {
			PlayHover = function()
				table.insert(w.Sounds, "Tick")
			end,
			PlayClick = function() end,
			-- As a place whose sounds have no wheel yet.
			PlayFlatNamed = function()
				return nil
			end,
		},
		EmoteButton = { OnPressed = signal("Hand") },
		EmoteWheel = {
			OPEN_SECONDS = 1,
			PICK_SECONDS = 1,
			SHUT_SECONDS = 1,
			Share = function()
				return 0
			end,
		},
		Kept = {
			Mount = function(_, _, isWanted)
				w.IsDrawn = isWanted
			end,
		},
		LoadingGate = { IsLifted = true, OnLifted = function() end },
		Pad = {
			IsTouch = function()
				return options.Device == "Phone"
			end,
			IsActive = function()
				return options.Device == "Pad"
			end,
			RightStick = function()
				return w.Stick
			end,
		},
		Switched = {
			IsSystemOn = function()
				return options.IsOff ~= true
			end,
		},
		UiClock = {
			Now = function()
				return w.Time
			end,
			-- Run as if it always moved: its last write is past the end it was asked for.
			Motion = function(clock)
				w.Clock = clock
				return function() end
			end,
		},
		UiFade = {
			IsHidden = function()
				return false
			end,
			Middle = source(1),
		},
		uiSounds = {
			Play = function(name)
				table.insert(w.Sounds, name)
			end,
		},
		EKeybinds = { Emotes = "Emotes", AutoSkip = "AutoSkip", Fire = "Fire" },
		EKeybindsPlatform = { PC = 1, Gamepad = 2 },
		ESystems = { Emotes = "Emotes" },
		frameLabel = function(_, run)
			return run
		end,
	}
	local function path(name: string): any
		return setmetatable({ __name = name }, {
			__index = function(_, key)
				return path(key)
			end,
		})
	end
	local services: { [string]: any } = {
		GuiService = { MenuIsOpen = false, MenuOpened = signal("MenuOpened") },
		RunService = { PreRender = signal("PreRender") },
		Workspace = { CurrentCamera = { ViewportSize = Vector2.new(1920, 1080) } },
		Players = {
			LocalPlayer = {
				WaitForChild = function()
					return nil
				end,
			},
		},
		UserInputService = setmetatable({
			InputBegan = signal("InputBegan"),
			WindowFocusReleased = signal("FocusLost"),
			GetMouseDelta = function()
				local moved = w.Mouse
				w.Mouse = Vector2.new(0, 0)
				return moved
			end,
		}, {
			__index = function(_, key)
				return if key == "MouseBehavior" then w.MouseBehavior else nil
			end,
			__newindex = function(_, _, value)
				w.MouseBehavior = value
			end,
		}),
	}
	local source_ = fs.readFile(`{ROOT}/src/Global/Client/Controllers/EmotesController/Wheel.luau`)
	local Wheel = luau.load(luau.compile(source_), {
		debugName = "Wheel",
		environment = {
			game = {
				GetService = function(_, name)
					return services[name] or path(name)
				end,
			},
			script = path("Wheel"),
			require = function(module)
				return stubs[module.__name] or error(`no stand-in for {module.__name}`)
			end,
			Vector2 = Vector2,
			Enum = {
				MouseBehavior = { Default = "Default", LockCurrentPosition = "LockCurrentPosition" },
				UserInputType = { Touch = "Touch" },
			},
			task = {
				delay = function(seconds, run)
					table.insert(w.Delayed, { At = w.Time + seconds, Run = run })
				end,
				defer = function(run)
					table.insert(w.Deferred, run)
				end,
			},
			os = {
				clock = function()
					return w.Time
				end,
			},
		},
	})()
	Wheel.Build(emotes)
	w.Wheel = Wheel

	-- Lets `seconds` go by at 60 frames a second.
	function w.Run(seconds: number)
		for _ = 1, math.max(math.round(seconds * 60), 1) do
			w.Time += 1 / 60
			for index = #w.Delayed, 1, -1 do
				local one = w.Delayed[index]
				if w.Time < one.At then continue end
				table.remove(w.Delayed, index)
				one.Run()
			end
			w.Clock(w.Time)
			for _, step in table.clone(w.Steps) do
				step()
			end
		end
	end
	function w.Settle()
		local list = w.Deferred
		w.Deferred = {}
		for _, run in list do
			run()
		end
	end
	function w.Key(isDown: boolean, key: string?)
		local name = key or "B"
		local input = {
			KeyCode = name,
			UserInputType = { Name = if string.sub(name, 1, 4) == "DPad" then "Gamepad1" else "Keyboard" },
		}
		w.Bound.Emotes(isDown, input)
		return input
	end
	return w
end

local function played(w): string
	return table.concat(w.Played, ",")
end

do
	local w = world({ Last = 3 })
	w.Key(true)
	w.Run(0.1)
	w.Key(false)
	w.Settle()
	w.Run(0.5)
	check("a tap plays the last one again and opens nothing", played(w) == "3" and not w.IsPointing)
end
do
	local w = world({})
	w.Key(true)
	w.Run(0.3)
	check("a hold opens it and the view stands still", w.IsPointing)
	w.Mouse = Vector2.new(80, 4)
	w.Run(0.1)
	w.Key(false)
	w.Settle()
	w.Run(0.5)
	check("let go on the right slot plays it", played(w) == "2")
	check("and the view is given back", not w.IsPointing and w.MouseBehavior == "Default")
end
do
	local w = world({})
	w.Key(true)
	w.Run(0.3)
	w.Mouse = Vector2.new(0, 900)
	w.Run(0.1)
	w.Mouse = Vector2.new(0, -100)
	w.Run(0.1)
	w.Key(false)
	w.Settle()
	check("back in the middle after a wide throw plays nothing", played(w) == "")
end
do
	local w = world({ Owned = { [2] = true } })
	w.Key(true)
	w.Run(0.3)
	w.Mouse = Vector2.new(0, -90)
	w.Run(0.1)
	w.Key(false)
	w.Settle()
	check("a locked slot is refused", played(w) == "" and table.find(w.Sounds, "Back") ~= nil)
end
do
	local w = world({ Last = 1 })
	w.Key(true)
	w.Run(0.3)
	w.Mouse = Vector2.new(90, 0)
	w.Run(0.1)
	-- KeybindsController lets go of every key as the window goes, whichever of the two hears it first.
	w.Key(false)
	w.Fire("FocusLost")
	w.Settle()
	w.Run(0.5)
	check("a lost window shuts it and plays nothing", played(w) == "" and not w.IsPointing)
end
do
	local w = world({ Last = 1 })
	w.Key(true)
	w.Run(0.05)
	w.Fire("FocusLost")
	w.Key(false)
	w.Settle()
	w.Run(0.5)
	check("a window lost during a press plays nothing", played(w) == "")
end
do
	local w = world({})
	w.Key(true)
	w.Run(0.3)
	w.IsMenu = true
	w.Run(0.1)
	check("a screen coming up shuts it", not w.IsPointing)
	w.IsMenu = false
	w.Key(false)
	w.Settle()
	w.Run(0.3)
	check("and its key let go after plays nothing", played(w) == "")
end
do
	local w = world({})
	w.Key(true)
	w.Run(0.05)
	w.Key(false)
	w.Settle()
	check("a first tap opens it", w.IsPointing)
	w.Mouse = Vector2.new(-90, 0)
	w.Run(0.2)
	w.Key(true)
	w.Run(0.05)
	w.Key(false)
	w.Settle()
	w.Run(0.5)
	check("and the next press picks", played(w) == "4" and not w.IsPointing)
end
do
	local w = world({ Device = "Pad", Last = 2 })
	local input = w.Key(true, "DPadLeft")
	check("a shared button does nothing as it goes down", not w.Wheel.Acts(true, input))
	w.Run(0.08)
	check("and is the other's on a tap", w.Wheel.Acts(false, input))
	w.Key(false, "DPadLeft")
	w.Settle()
	w.Run(0.5)
	check("whose tap plays no emote", played(w) == "")
end
do
	local w = world({ Device = "Pad" })
	local input = w.Key(true, "DPadLeft")
	w.Run(0.3)
	w.Stick = Vector2.new(0, -1)
	w.Run(0.1)
	w.Stick = Vector2.new(0, 0)
	w.Run(0.05)
	check("held, a shared button is never the other's", not w.Wheel.Acts(false, input))
	w.Key(false, "DPadLeft")
	w.Settle()
	check("a thumb just off the stick still plays its pick", played(w) == "3")
end
do
	local w = world({ Device = "Pad" })
	w.Key(true, "DPadLeft")
	w.Run(0.3)
	w.Stick = Vector2.new(1, 0)
	w.Run(0.1)
	w.Stick = Vector2.new(0, 0)
	w.Run(0.3)
	w.Key(false, "DPadLeft")
	w.Settle()
	check("the stick back in the middle plays nothing", played(w) == "")
end
do
	local w = world({ Device = "Pad", IsOff = true })
	local input = w.Key(true, "DPadLeft")
	w.Run(0.5)
	check("with the emotes off the button is the other's however long", w.Wheel.Acts(false, input))
end
do
	local w = world({ Keys = { Emotes = { B = true }, AutoSkip = { DPadLeft = true } }, Device = "Pad" })
	local input = { KeyCode = "DPadLeft", UserInputType = { Name = "Gamepad1" } }
	check("on a key of its own the other acts at once", w.Wheel.Acts(true, input) and not w.Wheel.Acts(false, input))
end
do
	local w = world({ Layout = { 1, 2, 3, 4, 5, 6, 7, 8 }, Owned = { [1] = true, [2] = true } })
	w.Key(true)
	w.Run(0.3)
	w.Mouse = Vector2.new(100, 0)
	w.Run(0.05)
	local ticks = #w.Sounds
	for _ = 1, 20 do
		w.Mouse = Vector2.new(0, 2)
		w.Run(1 / 60)
		w.Mouse = Vector2.new(0, -2)
		w.Run(1 / 60)
	end
	check("a hand trembling on a slot never ticks", #w.Sounds == ticks)
end
do
	-- One diagonal bought (4, the lower right): five slices, clockwise, and the closed ones are not among them.
	local w = world({ Layout = { 1, 255, 2, 5, 3, 255, 4, 255 }, Owned = { [5] = true } })
	w.Key(true)
	w.Run(0.3)
	w.Mouse = Vector2.new(60, 85)
	w.Run(0.05)
	w.Key(false)
	w.Settle()
	check("a slot bought is where it stands in the locker, among the open ones", played(w) == "5")
end
do
	local w = world({ MouseBehavior = "LockCenter" })
	w.Key(true)
	w.Run(0.3)
	check("a mouse locked to the middle is left alone", w.MouseBehavior == "LockCenter")
	w.Wheel.Shut()
	w.Run(0.5)
	check("Shut takes it down with nothing played", not w.IsPointing and played(w) == "")
	w.Run(1)
	check("shut and gone it is not drawn", w.IsDrawn() == false)
	w.Wheel.Open()
	check("Open brings it up, drawn", w.IsPointing and w.IsDrawn() == true)
end

print(if failures == 0 then "emote wheel: all right" else `emote wheel: {failures} wrong`)
if failures > 0 then process.exit(1) end
