-- A stage for the abilities that run the local body (AbilityController's client kinds), with no engine: the kind, Steer and
-- whoever writes the walk speed are the real files, everything they only draw or sound with is stood in. A match's walk is
-- written by the real TimeController, the lobby's by the real bodyWalk. For bodywalk.luau and giantslime.luau.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local V3, CF = (roblox :: any).Vector3, (roblox :: any).CFrame

local FILES = {
	Steer = "src/Global/Client/Controllers/AbilityController/Steer.luau",
	Local = "src/Global/Client/Controllers/AbilityController/Local.luau",
	Bodies = "src/Global/Client/Controllers/AbilityController/Bodies.luau",
	springStep = "src/Global/Client/Utils/springStep.luau",
	TimeController = "src/Game/Client/Controllers/TimeController.luau",
	bodyWalk = "src/Lobby/Client/Utils/bodyWalk.luau",
}
for _, core in { "GiantSlimeCore", "BullRushCore", "FrenzyCore", "WitchCore" } do
	FILES[core] = `src/Global/Shared/Core/{core}.luau`
end
for _, kind in { "GiantSlime", "MidnightRide", "Frenzy", "BullRush" } do
	FILES[kind] = `src/Global/Client/Controllers/AbilityController/Kinds/{kind}.luau`
end

-- Every call answers nothing, every field is another such, and what is set stays set.
local function quiet(own: { [any]: any }?): any
	return setmetatable(own or {}, {
		__index = function(self, key)
			local made = quiet()
			rawset(self, key, made)
			return made
		end,
		__call = function()
			return nil
		end,
	})
end

return function(root: string)
	local stage = { V3 = V3, CF = CF, Clock = 0, Ping = 0.05, InWeb = false, Stowed = {} :: { [number]: any } }
	local time = quiet({ GameClock = 0, TimeScale = 1, EnemyClock = 0, IsPaused = false, GRAVITY = 196.2 })
	local heard: { [string]: (...any) -> () } = {}
	local steps: { [string]: (number) -> () } = {}
	-- A network: what its listeners are told goes by the event's name.
	local function network(): any
		return setmetatable({}, {
			__index = function(self, key)
				if key == "On" or key == "Fire" then return nil end
				return setmetatable({}, {
					__index = function(_, name)
						local event = setmetatable({}, {
							__index = function(_, inner)
								return {
									On = function(fn)
										heard[inner] = fn
									end,
									Fire = function() end,
								}
							end,
						})
						return event
					end,
				})
			end,
		})
	end
	local body =
		{ WalkSpeed = 16, Health = 100, UseJumpPower = true, JumpPower = 50, JumpHeight = 7, FloorMaterial = nil }
	function body.ChangeState() end
	local rootPart = { Position = V3.new(0, 3, 0), CFrame = CF.new(0, 3, 0), Size = V3.new(2, 2, 1), Anchored = false }
	rootPart.Parent = true
	rootPart.AssemblyLinearVelocity = V3.zero
	function rootPart.IsA()
		return true
	end
	body.RootPart = rootPart
	local character = quiet({ Humanoid = body, HumanoidRootPart = rootPart, Parent = true })
	character.FindFirstChildOfClass = function()
		return body
	end
	character.FindFirstChild = function(_, name)
		return if name == "HumanoidRootPart" then rootPart else nil
	end
	stage.Body, stage.Root, stage.Character = body, rootPart, character

	local camera = { CFrame = CF.new(0, 10, 20) }
	local players = quiet({
		LocalPlayer = quiet({
			GetNetworkPing = function()
				return stage.Ping
			end,
		}),
		GetPlayers = function()
			return {}
		end,
		GetPlayerFromCharacter = function()
			return nil
		end,
	})
	local function signalOf(name: string)
		return {
			Connect = function(_, fn)
				steps[name] = fn
			end,
		}
	end
	local services = {
		Players = players,
		Workspace = quiet({ CurrentCamera = camera, Gravity = 196.2 }),
		RunService = { PreSimulation = signalOf("PreSimulation"), PreRender = signalOf("PreRender") },
	}

	local function floorOf(at)
		return V3.new(at.X, 0, at.Z), nil
	end
	local stands = {
		TimeCore = time,
		Network = network(),
		NetworkClasses = network(),
		Signal = {
			new = function()
				return quiet()
			end,
		},
		Ignis = {
			Register = function(module)
				return module
			end,
		},
		frameLabel = function(_, fn)
			return fn
		end,
		giantSlimeFx = quiet({
			Floor = floorOf,
			FrameOf = function()
				return CF.new(rootPart.Position.X, 0, rootPart.Position.Z)
			end,
			ReachOf = function()
				return 9
			end,
		}),
		minotaurFx = quiet({
			Floor = function(at)
				return V3.new(at.X, 0, at.Z)
			end,
		}),
		bodyFit = quiet({
			Of = function()
				return 1
			end,
		}),
		Cues = quiet({
			ModelOf = function()
				return nil
			end,
		}),
		CameraController = quiet({ AimCFrame = camera.CFrame }),
		AbilitiesCore = {
			ClampAim = function(_, aim)
				return aim
			end,
		},
		bodyPull = quiet({ Walk = 1, Gravity = 1 }),
		LoadingGate = { IsLifted = true },
		CutsceneController = {
			IsPlaying = function()
				return false
			end,
		},
		PodController = {
			IsPlaying = function()
				return false
			end,
		},
		UpgradePickController = {
			GetStat = function()
				return 0
			end,
		},
		wornEquipment = quiet({
			StatOf = function()
				return 0.25
			end,
		}),
		UpgradesCore = {
			WalkScale = function(more)
				return 1 + more
			end,
		},
		spiderFx = {
			IsInWeb = function()
				return stage.InWeb
			end,
		},
		getCharacterFeet = function()
			return nil
		end,
	}

	local cache: { [string]: any } = {}
	local load: (string) -> any
	local function node(name: string): any
		return setmetatable({ __name = name }, {
			__index = function(_, key)
				return node(key)
			end,
			__call = function() end,
		})
	end
	function load(name: string): any
		if stands[name] then return stands[name] end
		if cache[name] ~= nil then return cache[name] end
		local file = FILES[name]
		if not file then
			cache[name] = quiet()
			return cache[name]
		end
		local env = setmetatable({
			game = {
				GetService = function(_, service)
					return services[service] or node(service)
				end,
			},
			script = node("script"),
			require = function(at)
				return load(rawget(at, "__name"))
			end,
			Vector3 = V3,
			CFrame = CF,
			Color3 = (roblox :: any).Color3,
			Enum = quiet(),
			NumberRange = {
				new = function(low, high)
					return { Min = low, Max = high or low }
				end,
			},
			Random = {
				new = function()
					return {
						NextNumber = function(_, low, high)
							return if low then (low + high) / 2 else 0.5
						end,
						NextUnitVector = function()
							return V3.yAxis
						end,
					}
				end,
			},
		}, { __index = _G })
		local source = fs.readFile(`{root}/{file}`)
		cache[name] = luau.load(luau.compile(source), { debugName = name, environment = env })()
		return cache[name]
	end
	-- What sits under PlayerScripts is named by its last word like the rest.
	players.LocalPlayer.PlayerScripts = node("PlayerScripts")

	stage.Load = load
	stage.Steer = load("Steer")
	stage.Bodies = load("Bodies")
	stage.Bodies.Stow = function(id: number, how: string?)
		stage.Stowed[id] = how
	end
	stage.Bodies.GetCFrame = function()
		return rootPart.CFrame
	end
	stage.Local = load("Local")
	stage.Local.Id = 7
	stage.Local.Character = character
	stands.Cues.ModelOf = function()
		return character
	end

	-- An event told to the client, by its name.
	function stage.Tell(name: string, ...: any)
		local listener = heard[name]
		assert(listener, `nobody listens to {name}`)
		listener(...)
	end

	-- `seconds` of frames at 60 a second: the kind's step (PreRender), then the walk's writer; `each` after both.
	function stage.Run(seconds: number, kind: any, walk: (dt: number) -> (), each: ((clock: number) -> ())?)
		local dt = 1 / 60
		for _ = 1, math.round(seconds * 60) do
			stage.Clock += dt
			time.GameClock = stage.Clock
			kind.Step(stage.Clock, dt)
			walk(dt)
			if each then each(stage.Clock) end
		end
	end

	-- The match's walk: the real TimeController on this body.
	function stage.Match(): (number) -> ()
		local controller = load("TimeController")
		controller.OnSelfCharacterAdded(character)
		controller.OnStart()
		return steps.PreSimulation
	end

	-- The lobby's: the real bodyWalk, laid on each frame as RangeController does.
	function stage.Lobby(): ((number) -> (), any)
		local walk = load("bodyWalk")
		walk.SetBody(body)
		return function()
			walk.SetPace(stage.Steer.Pace)
		end, walk
	end

	return stage
end
