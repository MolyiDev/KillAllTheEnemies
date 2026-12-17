-- The Phylactery (TricksCore.TRICKS.SoulJar): the souls of the bodies going down near its wearer, by anybody's blow,
-- fill the jar (two for the wearer's own arcane kill); full, it opens and for a few seconds its rays strike the nearest
-- body, a share of the held gun's shot each. What it holds is kept between the wearer's lives, and let go with the run.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)
local Shared = require(script.Parent.Parent.Shared)
local Types = require(script.Parent.Parent.Types)

local JAR = TricksCore.TRICKS.SoulJar

local Tune = table.freeze({
	-- A body this far above or below the wearer's root is on another floor: its soul is not caught.
	RISE = 8,
	-- An R6 root's middle over its feet: the rays reach from the feet across the floor.
	ROOT_HEIGHT = 3,
})

-- The souls held; the bodies caught since the last step (their feet, and whether each counts twice); when the jar
-- opened (nil: shut), when its next ray goes and when it shuts.
type TState = {
	Souls: number,
	Caught: { Vector3 },
	IsTwice: { boolean },
	OpenAt: number?,
	RayAt: number,
	ShutAt: number,
}

local SoulJar = {}

local states: { [Player]: TState } = {}

local function stateOf(player: Player): TState
	local state = states[player]
	if not state then
		state = { Souls = 0, Caught = {}, IsTwice = {}, OpenAt = nil, RayAt = 0, ShutAt = 0 }
		states[player] = state
	end
	return state
end

-- Whether the wearer has a weapon in hand whose damage is arcane (the Eye Book).
local function isArcane(wearer: Types.TWearer): boolean
	local character = wearer.Root.Parent
	local tool = if character then character:FindFirstChildOfClass("Tool") else nil
	local gun = if tool then GunsCore.FromToolName(tool.Name) else nil
	return gun ~= nil and table.find(gun.Kinds, "Arcane") ~= nil
end

-- Everybody hears how full the jar is (a new body in play draws it as it is).
local function tell(wearer: Types.TWearer, state: TState)
	Shared.Fire(wearer, TricksCore.FIRED.SoulFill, Vector3.new(state.Souls / JAR.FULL, 0, 0))
end

local function shut(wearer: Types.TWearer, state: TState)
	state.OpenAt = nil
	tell(wearer, state)
end

function SoulJar.Begin(wearer: Types.TWearer, _now: number)
	local state = stateOf(wearer.Player)
	table.clear(state.Caught)
	table.clear(state.IsTwice)
	tell(wearer, state)
end

-- An open jar is shut with its wearer gone (downed, out of the range): its rays are lost. A wearer still standing has
-- left where tricks play, or taken it off: every client draws it full and calm again.
function SoulJar.End(wearer: Types.TWearer)
	local state = states[wearer.Player]
	if state then state.OpenAt = nil end
	local field = Shared.Field
	if field and field.Standing(wearer.Player) then
		Shared.Fire(wearer, TricksCore.FIRED.SoulFill, Vector3.new(-1, 0, 0))
	end
end

function SoulJar.Forget(player: Player)
	states[player] = nil
end

function SoulJar.Killed(wearer: Types.TWearer, at: Vector3, isOwn: boolean, _now: number)
	local state = stateOf(wearer.Player)
	if state.OpenAt then return end
	local offset = at - wearer.Root.Position
	if math.abs(offset.Y) > Tune.RISE then return end
	local flat = Vector3.new(offset.X, 0, offset.Z)
	if flat:Dot(flat) > JAR.RADIUS * JAR.RADIUS then return end
	table.insert(state.Caught, at)
	table.insert(state.IsTwice, isOwn and isArcane(wearer))
end

-- The jar opens now: everybody draws the lid thrown up, and its rays follow OPEN later.
local function open(wearer: Types.TWearer, state: TState, now: number)
	state.Souls = 0
	state.OpenAt = now
	state.RayAt = now + JAR.OPEN
	state.ShutAt = now + JAR.OPEN + JAR.SECONDS
	Shared.Fire(wearer, TricksCore.FIRED.Release, wearer.Root.Position)
end

-- The console's: the jar filled and opened now.
function SoulJar.Force(wearer: Types.TWearer, now: number)
	local state = stateOf(wearer.Player)
	if state.OpenAt then return end
	open(wearer, state, now)
end

local function catch(wearer: Types.TWearer, state: TState, now: number)
	for index, at in state.Caught do
		-- Full, it opens: the rest of what was caught this step is not.
		if state.OpenAt then break end
		local isTwice = state.IsTwice[index]
		state.Souls += if isTwice then JAR.TWICE else 1
		Shared.Fire(wearer, if isTwice then TricksCore.FIRED.SoulTwice else TricksCore.FIRED.Soul, at)
		if state.Souls >= JAR.FULL then open(wearer, state, now) end
	end
	table.clear(state.Caught)
	table.clear(state.IsTwice)
end

local function ray(wearer: Types.TWearer, field: Types.TField)
	if not field.CanAct(wearer.Player) then return end
	local damage = field.GunDamage(wearer.Player) * JAR.RAY_GUN_SECONDS
	if damage <= 0 then return end
	local feet = wearer.Root.Position - Vector3.yAxis * Tune.ROOT_HEIGHT
	local target, at = field.Nearest(feet, JAR.RAY_RADIUS + TricksCore.GRACE)
	if target == nil or not at then return end
	-- Shown first: the ray can kill it, and it is drawn where it stood.
	Shared.Fire(wearer, TricksCore.FIRED.SoulRay, at)
	field.StrikeOne(wearer, target, damage)
end

function SoulJar.Step(wearer: Types.TWearer, now: number)
	local field = Shared.Field
	local state = states[wearer.Player]
	if not field or not state then return end
	if #state.Caught > 0 then catch(wearer, state, now) end
	if not state.OpenAt then return end

	if state.RayAt <= now and state.RayAt < state.ShutAt then
		ray(wearer, field)
		-- Steady through a long frame; after a hitch the next a whole beat on, never a volley.
		state.RayAt = if now - state.RayAt > JAR.RAY_EVERY then now + JAR.RAY_EVERY else state.RayAt + JAR.RAY_EVERY
	end
	if now >= state.ShutAt then shut(wearer, state) end
end

return SoulJar
