-- Headless check of Dragon Form on the server (AbilityService/Kinds/DragonForm): the whole of it on a field of standing
-- bodies, its caster flown along DragonFormCore's arc as their client flies them, and every way it can be cut short; then the
-- caster's own client (AbilityController/Kinds/DragonForm, what it draws stood in for): a press the server refuses gives all
-- of it back, a good one is left alone, and a new cast keeps the camera of one whose lens was still on its way home.
--   lune run tools/lune/dragonform.luau "$PWD"
local process = require("@lune/process")
local H = require("./harness")(process.args[1])
local roblox = require("@lune/roblox")
local V3, CF = roblox.Vector3, roblox.CFrame

local failed, checked = 0, 0
local function check(isTrue: any, what: string)
	checked += 1
	if isTrue then return end
	failed += 1
	print("  FAIL " .. what)
end

local told: { [string]: { any } } = {}
local heard: { [string]: (...any) -> () } = {}
local function event(name: string)
	told[name] = {}
	return {
		FireAll = function(...)
			table.insert(told[name], { ... })
		end,
		FireExcept = function(_, ...)
			table.insert(told[name], { ... })
		end,
	}
end
local function listener(name: string)
	return {
		On = function(run)
			heard[name] = run
		end,
	}
end
H.Stub("ServerScriptService/GlobalServer/NetworkClasses", {
	Server = {
		DragonForm = {
			Leapt = event("Leapt"),
			Moved = event("Moved"),
			Landed = event("Landed"),
			Ended = event("Ended"),
		},
		DragonFire = setmetatable({}, {
			__index = function(self, key)
				local made = event(key)
				rawset(self, key, made)
				return made
			end,
		}),
	},
	Client = { DragonForm = { Moved = listener("Moved"), Landed = listener("Landed"), Left = listener("Left") } },
})
H.Stub("ReplicatedStorage/GlobalShared/ECS/Worlds/World", {
	contains = function()
		return true
	end,
	get = function()
		return 200
	end,
})
H.Stub("ReplicatedStorage/GlobalShared/ECS/Components", { MaxHealth = "MaxHealth" })

local Core = H.require("ReplicatedStorage/GlobalShared/Core/DragonFormCore")
local Fires = H.require("ServerScriptService/GlobalServer/Services/AbilityService/Fires")
local Form = H.require("ServerScriptService/GlobalServer/Services/AbilityService/Form")
local Empower = H.require("ServerScriptService/GlobalServer/Services/AbilityService/Empower")
local Field = H.require("ServerScriptService/GlobalServer/Services/AbilityService/Field")
local Kind = H.require("ServerScriptService/GlobalServer/Services/AbilityService/Kinds/DragonForm")
local ability = H.require("ReplicatedStorage/Data/Abilities/DragonForm")

local clock, extra, shielded = 0, 0, 0
local root: any = nil
type TBody = { At: vector, Health: number, Taken: number, Dealt: { number } }
local crowd: { TBody } = {}
local wallAhead: number? = nil
local function crowded(health: number)
	table.clear(crowd)
	for x = -40, 40, 4 do
		for z = -20, 330, 5 do
			table.insert(crowd, { At = vector.create(x, 0, -z), Health = health, Taken = 0, Dealt = {} })
		end
	end
end
Field.Current = setmetatable({
	Clock = function()
		return clock
	end,
	Root = function()
		return root
	end,
	FloorY = function()
		return 0
	end,
	Sight = function(from, direction)
		if not wallAhead then return nil, 0 end
		local distance = from.Z - wallAhead
		if direction.Z >= 0 or distance > direction.Magnitude then return nil, 0 end
		return {}, distance
	end,
	Bodies = function(center, radius, out)
		table.clear(out)
		for _, body in crowd do
			local dx, dz = body.At.x - center.X, body.At.z - center.Z
			if dx * dx + dz * dz <= radius * radius then table.insert(out, body) end
		end
		return out
	end,
	Feet = function(body)
		return body.At
	end,
	Shape = function()
		return vector.create(2.5, 5, 1)
	end,
	Id = function()
		return 1
	end,
	IsLiving = function(body)
		return body.Health > 0
	end,
	Damage = function(_, bodies, damage)
		for _, body in bodies do
			body.Health -= damage
			body.Taken += damage
			table.insert(body.Dealt, damage)
		end
	end,
	Toss = function() end,
	Push = function() end,
	Slow = function() end,
	Shield = function(_, seconds)
		shielded = math.max(shielded, clock + seconds)
	end,
	AddMaxHealth = function(_, amount)
		extra += amount
	end,
}, {
	__index = function(_, key)
		error(`the kind asks the field for {key}`)
	end,
}) :: any

local player: any = { Name = "Player" }
local FPS = 60
local LANDS_AT = Core.PassEnd(ability.Range) + Core.Tune.FORE
local function press()
	root = { Position = V3.new(0, 3, 0), CFrame = CF.new(0, 3, 0), Anchored = false }
	Kind.Cast({ Player = player, CharacterEntity = 1, InstanceId = 7, Root = root } :: any, ability, V3.new(0, 0, -50))
end
-- Flown for `seconds` from `from` seconds after the press as the client does, landing told of when the pass is over.
-- `flags`: what is asked on its feet; `pace`: what it walks; `isMute`: its client says nothing.
local function play(from: number, seconds: number, flags: number, pace: number, isMute: boolean?)
	for i = 1, math.round(seconds * FPS) do
		clock += 1 / FPS
		local age = from + i / FPS
		if root then
			local isPass = age < Core.PassEnd(ability.Range)
			local speed = if isPass then Core.Pace(age) elseif age < LANDS_AT then 26 else pace
			local at = root.Position
			root.Position = V3.new(0, if age < LANDS_AT then Core.Height(age, 1) else 3, at.Z - speed / FPS)
			if i % 6 == 0 and not isMute then
				local flying = if isPass then Core.Flags.FLYING else 0
				heard.Moved(player, 0, 0, 0, 0, bit32.bor(flying, if age > LANDS_AT then flags else Core.Flags.FIRE))
			end
			if not isMute and age >= LANDS_AT and age - 1 / FPS < LANDS_AT then heard.Landed(player, root.Position) end
		end
		Kind.Step(clock, 1 / FPS, 1 / FPS)
		Fires.Step(clock, 1 / FPS)
	end
end
local function reset()
	Kind.Clear()
	Fires.Clear()
	for _, list in told do
		table.clear(list)
	end
	extra, shielded, wallAhead = 0, 0, nil
end
local function dealt(share: number): number
	local count = 0
	for _, body in crowd do
		if table.find(body.Dealt, ability.Damage * share) then
			count += 1
		end
	end
	return count
end

-- The whole of it.
crowded(1e9)
press()
check(Kind.IsOut(player), "it is out once pressed")
check(Form.IsAloft(player), "its body is let through in the air")
check(shielded > LANDS_AT, "it is unhurt through the flight and the landing")
play(0, 1.45, 0, 0)
for _, body in crowd do
	local x, z = math.abs(body.At.x), -body.At.z
	if x <= 6 and z > 1 and z < 44 then
		local times = #body.Dealt
		check(times == 1 and body.Dealt[1] == ability.Damage, `the leap strikes once at {x}, {z}: {times}`)
	end
	if x > 12 then check(body.Taken == 0, `the leap strikes nobody aside at {x}, {z}`) end
end
local strip = dealt(1)
play(1.45, 0.75, 0, 0)
local gusted = dealt(Core.Tune.STROKE_SHARE)
check(gusted > 20, `the stroke's air reaches a crowd ({gusted})`)
play(2.2, 3.7, 0, 0)
local laid, burnt = #told.FireLaid, dealt(Core.Tune.FLAME_SHARE)
check(laid >= 8 and laid <= 40, `the road is laid ({laid} fires)`)
check(burnt > 40, `the flame comes down on a crowd ({burnt})`)
check(#told.Landed == 1, "it lands once")
check(not Form.IsAloft(player) and Form.Is(player), "on its feet its body is watched again, and holds no gun")
check(extra == 200 * ability.BonusHealth, `its health is added ({extra})`)
check(Empower.Of(player, clock) ~= nil, "its Fire Tornado is free")
check(math.abs(Kind.Guard(player, 100) - 100 * ability.BlowsTaken) < 1e-9, "its blows are cut")
print(`  a full pass: {strip} struck by the leap, {gusted} by its air, {burnt} by the flame, {laid} fires laid`)

-- Breathing, from its feet.
crowded(1e9)
local before = root.Position.Z
for _, body in crowd do
	body.At = vector.create(body.At.x, 0, body.At.z + before)
end
play(6, 3, Core.Flags.FIRE, 8)
local breathed, most = 0, 0
for _, body in crowd do
	if body.Taken > 0 then
		breathed += 1
	end
	most = math.max(most, body.Taken)
end
check(breathed > 30, `its breath reaches a crowd ({breathed})`)
print(`  3 s of breath: {breathed} burnt, the most {math.round(most)}`)

-- Its time is up: the way back, then its caster is theirs.
play(9, LANDS_AT + ability.Duration - 9 + 0.3, 0, 0)
check(#told.Ended == 1 and told.Ended[1][2] == false, "its time up, the way back is told of once")
check(Kind.IsOut(player) and extra == 0, "and is still it, its health given back")
play(30, 2, 0, 0)
check(#told.Ended == 1, "and never again")
check(not Kind.IsOut(player) and not Form.Is(player), "nothing of it is left")
check(Empower.Of(player, clock) == nil, "its Fire Tornado is no longer free")

-- Told of nothing at all, it still lands and ends.
reset()
crowded(1e9)
press()
play(0, 8, 0, 0, true)
check(#told.Landed == 1, "a client that never says it landed is landed where it is")
play(8, ability.Duration + 3, 0, 0, true)
check(not Kind.IsOut(player), "and it ends")

-- Cut short in every state.
local cuts: { [string]: () -> () } = {
	down = function()
		root = nil
	end,
	held = function()
		root.Anchored = true
	end,
	left = function()
		Kind.PlayerLeft(player)
	end,
	scene = function()
		heard.Left(player, true)
	end,
	run = function()
		Kind.Clear()
	end,
	withdrawn = function()
		Kind.Withdraw(player)
	end,
}
for _, at in { 0.2, 0.8, 1.3, 1.8, 3, 4.6, 5.6, 9 } do
	for name, cut in cuts do
		reset()
		crowded(100)
		press()
		play(0, at, Core.Flags.FIRE, 8)
		cut()
		play(at, 0.2, Core.Flags.FIRE, 8)
		check(not Kind.IsOut(player) and not Form.Is(player), `{name} at {at} s: nothing of it is out`)
		check(extra == 0, `{name} at {at} s: its health is given back ({extra})`)
		check(#told.Ended == 1 and told.Ended[1][2] == true, `{name} at {at} s: told of once, at once`)
	end
end
-- And during the way back.
reset()
press()
play(0, LANDS_AT + ability.Duration + 0.6, 0, 0)
check(#told.Ended == 1 and Kind.IsOut(player), "on its way back")
root = nil
play(30, 0.2, 0, 0)
check(#told.Ended == 1 and not Kind.IsOut(player), "down on the way back: over, told of once")

-- A wall ends the flame before it.
reset()
crowded(1e9)
wallAhead = -100
press()
play(0, 2.7, 0, 0)
check(#told.FireLaid > 0, "it burns up to the wall")
for _, fire in told.FireLaid do
	check(fire[2].Z >= -100, `no fire behind the wall ({fire[2].Z})`)
end

-- A leap aimed into a wall turns to the nearest way that is open; an open one, or a wall all round, is left as it is.
do
	local ahead = V3.new(0, 0, -1)
	-- A wall across the way 25 studs off, `half` studs wide to either side.
	local function wallOf(half: number)
		return function(origin: any, direction: any): (any, number)
			local far = direction.Magnitude
			if direction.Z >= -1e-3 then return nil, far end
			local share = (-25 - origin.Z) / direction.Z
			local at = origin + direction * share
			if share > 1 or math.abs(at.X) > half then return nil, far end
			return {}, far * share
		end
	end
	local at = V3.new(0, 3, 0)
	local function turnOf(way: any): number
		return math.round(math.deg(math.acos(math.clamp(way:Dot(ahead), -1, 1))))
	end
	local function open(_, direction: any): (any, number)
		return nil, direction.Magnitude
	end
	local function shut(_, _): (any, number)
		return {}, 20
	end
	check(turnOf(Core.WayFrom(open, at, ahead)) == 0, "an open way is kept")
	check(turnOf(Core.WayFrom(shut, at, ahead)) == 0, "shut in all round, the way is kept")
	check(turnOf(Core.WayFrom(wallOf(8), at, ahead)) == 20, "round a pillar by the least turn")
	check(turnOf(Core.WayFrom(wallOf(20), at, ahead)) == 40, "round a wider one by the next")
	local along = turnOf(Core.WayFrom(wallOf(500), at, ahead))
	check(along == 85, `along a long wall ({along})`)
end

-- A Fire Breath still going as they leap: from the chest, then out of the jaws it is drawn from.
do
	reset()
	press()
	local source = Fires.SourceOf(player)
	check(source and source.Reach == Core.Tune.BREATH_REACH, "a breath goes on with the jaws' reach")
	local from = source.From()
	check((from - root.Position).Magnitude < 1e-3, "from the body while that is what is drawn")
	play(0, 2.5, 0, 0)
	local far, way = source.From()
	local off = far - root.Position
	check(math.abs(-off.Z - Core.Tune.MOUTH_AHEAD) < 0.5 and off.Y > 2, `then from the jaws ({off})`)
	check(way:Dot(V3.new(0, 0, -1)) > 0.99, "along its neck")
	Kind.Clear()
	check(Fires.SourceOf(player) == nil, "and is the caster's own again after it")
end

-- ============================== The caster's own client ==============================
do
	local GLOBAL = "StarterPlayer/StarterPlayerScripts/GlobalClient/"
	local RUNNING = "Players/LocalPlayer/PlayerScripts/GlobalClient/"
	local ABILITIES = GLOBAL .. "Controllers/AbilityController/"
	local function path(at: string): any
		return setmetatable({ __path = at }, {
			__index = function(_, key)
				return path(`{at}/{key}`)
			end,
		})
	end
	H.StubService("Players", { LocalPlayer = path("Players/LocalPlayer") })
	H.Task = { delay = function() end }
	local function quiet(): any
		return setmetatable({}, {
			__index = function()
				return function() end
			end,
		})
	end
	local hears: { [string]: (...any) -> () } = {}
	local sent: { [string]: number } = {}
	local function side(isHeard: boolean)
		return setmetatable({}, {
			__index = function(_, name)
				if isHeard then return {
					On = function(run)
						hears[name] = run
					end,
				} end
				return {
					Fire = function()
						sent[name] = (sent[name] or 0) + 1
					end,
				}
			end,
		})
	end
	H.Stub(GLOBAL .. "NetworkClasses", { Server = { DragonForm = side(true) }, Client = { DragonForm = side(false) } })
	local view = { Ride = nil :: any, IsLocked = false, IsMounted = false, IsScripted = false, IsFirstPerson = false }
	local camera = quiet()
	camera.AimCFrame = CF.new(0, 6, 12)
	camera.IsPointing = false
	camera.Ride = function(step)
		view.Ride = step
	end
	camera.HoldLock = function(_, isHeld)
		view.IsLocked = isHeld
	end
	camera.IsScripted = function()
		return view.IsScripted
	end
	camera.IsMouseFreed = function()
		return false
	end
	camera.RidesToFirstPerson = function()
		return view.Ride ~= nil and view.IsFirstPerson
	end
	local gun = quiet()
	gun.IsAutoFire = false
	gun.SetMounted = function(_, isMounted)
		view.IsMounted = isMounted
	end
	gun.IsTriggerHeld = function()
		return false
	end
	H.Stub(RUNNING .. "Controllers/CameraController", camera)
	H.Stub(RUNNING .. "Controllers/WeaponController", gun)
	for _, name in { "BodyPoseController", "FootstepsController", "GamepadController", "KeybindsController" } do
		H.Stub(RUNNING .. "Controllers/" .. name, quiet())
	end
	H.Stub(GLOBAL .. "UI/DragonHint", quiet())
	for _, name in { "blasts", "dragonFormFx", "fovPunch" } do
		H.Stub(RUNNING .. "Utils/" .. name, quiet())
	end
	H.Stub(RUNNING .. "Utils/dragonFireFx", { Mouths = {} })
	H.Stub(RUNNING .. "Utils/dragonFormBack", { Tune = { TALL = 20 } })
	H.Stub(RUNNING .. "Utils/worldParams", function() end)
	H.Stub(RUNNING .. "Utils/springStep", H.require("StarterPlayer/StarterPlayerScripts/GlobalClient/Utils/springStep"))
	H.Stub(RUNNING .. "Utils/frameLabel", function(_, run)
		return run
	end)
	H.Stub(RUNNING .. "Utils/floorMap", {
		Under = function(from)
			return V3.new(from.X, 0, from.Z)
		end,
	})
	H.Stub(RUNNING .. "Utils/bodyView", {
		New = function()
			return { Distance = 12 }
		end,
		Step = function()
			return CF.new(), 0
		end,
		Release = function(which)
			which.IsReleased = true
		end,
	})
	local standing = 0
	H.Stub(RUNNING .. "Utils/dragonFormShow", {
		New = function(model, _, way)
			standing += 1
			local body = { State = "air", Mind = { Turning = 0, Fire = { Age = 0 } } }
			body.Mouth = function()
				return CF.new()
			end
			local show =
				{ Model = model, Stage = "Change", Age = 0, Last = 0, Way = way, Facing = 0, Bank = 0, Grown = 0 }
			show.At, show.Velocity, show.Wants, show.Lead, show.Pose = V3.zero, V3.zero, V3.zero, 0, 1
			show.Body = body
			return show
		end,
		Step = function(show, dt)
			show.Last = show.Age
			show.Age += dt
			if show.Stage == "Back" and show.Age >= Core.Back.END then show.Stage = "Done" end
		end,
		IsAloft = function(show)
			return show.Stage == "Change"
		end,
		TurnBack = function(show)
			show.Stage, show.Age = "Back", 0
		end,
		CutShort = function()
			return false
		end,
		Destroy = function(show)
			standing -= 1
			show.Stage = "Done"
		end,
		EndChange = function()
			return false
		end,
		ComesDown = function(_, late)
			return late + 1, 32
		end,
		FreeIn = function()
			return 0
		end,
		AirTurning = function(turning)
			return turning
		end,
		Dress = function() end,
		Warm = function() end,
	})
	local TimeCore = { GameClock = 0, TimeScale = 1 }
	H.Stub("ReplicatedStorage/GlobalShared/Core/TimeCore", TimeCore)
	H.Stub(ABILITIES .. "Cues", quiet())
	local Local = H.require(ABILITIES .. "Local")
	local Steer = H.require(ABILITIES .. "Steer")
	local Drawn = H.require(ABILITIES .. "Kinds/DragonForm")

	local humanoid = { Health = 100, WalkSpeed = 16 }
	humanoid.GetState = function() end
	humanoid.ChangeState = function() end
	local body: any = { AssemblyLinearVelocity = V3.zero }
	body.IsA = function()
		return true
	end
	local model: any = { Parent = {} }
	model.FindFirstChild = function(_, name)
		return if name == "HumanoidRootPart" then body else nil
	end
	model.FindFirstChildOfClass = function()
		return humanoid
	end
	body.Parent = model
	Local.Character, Local.Id = model, 7
	local function cast()
		body.Position, body.CFrame = V3.new(0, 3, 0), CF.new(0, 3, 0)
		Drawn.CastAhead(ability, body, V3.new(0, 0, -50))
	end
	local function run(seconds: number)
		for _ = 1, math.round(seconds * 60) do
			TimeCore.GameClock += 1 / 60
			if view.Ride then view.Ride(1 / 60, CF.new(), 12.5, 2, {}) end
			Drawn.Step(TimeCore.GameClock, 1 / 60)
		end
	end
	local function isTheirs(): boolean
		return standing == 0
			and view.Ride == nil
			and not view.IsLocked
			and not view.IsMounted
			and Local.TakesPress == nil
			and Local.UltimateUntil == 0
			and Steer.Way == nil
	end

	cast()
	check(standing == 1 and view.IsMounted and view.IsLocked and Local.TakesPress ~= nil, "a press is a dragon at once")
	run(1)
	check(standing == 1, "it waits a second for the server's word")
	run(0.5)
	check(isTheirs(), "a cast the server refused gives the body, the gun, the lock and the keys back")
	check(sent.Left == nil, "with nothing to tell the server")
	hears.Leapt(7, V3.new(0, 0, -1), 20)
	check(sent.Left == 1 and isTheirs(), "its word come after all is told that they left it")

	cast()
	run(1.1)
	hears.Leapt(7, V3.new(0, 0, -1), 20)
	run(1.5)
	check(standing == 1 and view.IsMounted and view.Ride ~= nil, "one confirmed a second late flies on")

	view.IsFirstPerson = true
	hears.Ended(7, false)
	run(Core.Back.FREE + 0.05)
	check(view.Ride ~= nil and not view.IsMounted, "the body is theirs, the lens still on its way into their head")
	cast()
	local own = view.Ride
	hears.Leapt(7, V3.new(0, 0, -1), 20)
	run(0.5)
	check(view.Ride == own and own ~= nil, "a new cast meanwhile keeps its camera")
	humanoid.Health = 0
	view.IsFirstPerson = false
	run(0.1)
	check(isTheirs(), "and a down gives everything back")
end

print(`{checked} checks, {failed} failed`)
if failed > 0 then process.exit(1) end
