-- The Trophy Belt (TricksCore.TRICKS.Trophies): the wearer's kills with a melee weapon in hand hang a skull on the belt
-- every few, up to a beltful; a blow that lands with one on breaks it: the wearer takes only part of the blow, and the
-- skull bursts, hitting and shoving everything round them. The skulls and the kills toward the next are kept between
-- the wearer's lives, and let go with the run.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)
local Shared = require(script.Parent.Parent.Shared)
local Types = require(script.Parent.Parent.Types)

local TROPHIES = TricksCore.TRICKS.Trophies

local Tune = table.freeze({
	-- The chest over the root, where a blow with nowhere to come from breaks a skull, and the root over the feet, where
	-- its burst is round.
	CHEST = 0.5,
	ROOT_HEIGHT = 3,
})

-- The skulls on the belt, the kills toward the next (held at KILLS while the belt is full, so a skull broken comes
-- back on the next kill), the bodies a skull was taken from since the last step (their feet), and what was told last.
type TState = { Skulls: number, Kills: number, Taken: { Vector3 }, ToldSkulls: number, ToldKills: number }

local Trophies = {}

local states: { [Player]: TState } = {}

local function stateOf(player: Player): TState
	local state = states[player]
	if not state then
		state = { Skulls = 0, Kills = 0, Taken = {}, ToldSkulls = -1, ToldKills = -1 }
		states[player] = state
	end
	return state
end

-- Whether the wearer has a melee weapon in hand (a kill with a gun hangs nothing).
local function isMelee(wearer: Types.TWearer): boolean
	local character = wearer.Root.Parent
	local tool = if character then character:FindFirstChildOfClass("Tool") else nil
	local gun = if tool then GunsCore.FromToolName(tool.Name) else nil
	return gun ~= nil and table.find(gun.Kinds, "Melee") ~= nil
end

-- Everybody hears the skulls on the belt and the share of the way to the next, when either changed.
local function tell(wearer: Types.TWearer, state: TState)
	if state.Skulls == state.ToldSkulls and state.Kills == state.ToldKills then return end
	state.ToldSkulls = state.Skulls
	state.ToldKills = state.Kills
	Shared.Fire(wearer, TricksCore.FIRED.Trophies, Vector3.new(state.Skulls, state.Kills / TROPHIES.KILLS, 0))
end

function Trophies.Begin(wearer: Types.TWearer, _now: number)
	local state = stateOf(wearer.Player)
	table.clear(state.Taken)
	state.ToldSkulls = -1
	tell(wearer, state)
end

-- A wearer still standing has left where tricks play, or taken it off: every client draws the whole belt again.
function Trophies.End(wearer: Types.TWearer)
	local state = states[wearer.Player]
	if state then state.ToldSkulls = -1 end
	local field = Shared.Field
	if field and field.Standing(wearer.Player) then
		Shared.Fire(wearer, TricksCore.FIRED.Trophies, Vector3.new(-1, 0, 0))
	end
end

function Trophies.Forget(player: Player)
	states[player] = nil
end

function Trophies.Killed(wearer: Types.TWearer, at: Vector3, isOwn: boolean, _now: number)
	if not isOwn or not isMelee(wearer) then return end
	local state = stateOf(wearer.Player)
	state.Kills = math.min(state.Kills + 1, TROPHIES.KILLS)
	if state.Kills < TROPHIES.KILLS or state.Skulls >= TROPHIES.MOST then return end
	state.Kills = 0
	state.Skulls += 1
	table.insert(state.Taken, at)
end

-- The console's: a skull hung now, from where the wearer stands.
function Trophies.Force(wearer: Types.TWearer)
	local state = stateOf(wearer.Player)
	if state.Skulls >= TROPHIES.MOST then return end
	state.Skulls += 1
	table.insert(state.Taken, wearer.Root.Position + wearer.Root.CFrame.LookVector * 6 - Vector3.yAxis * 3)
end

function Trophies.Step(wearer: Types.TWearer, _now: number)
	local state = states[wearer.Player]
	if not state then return end
	-- Each taken skull first, so a client counting the belt has it in flight before the count says it is on.
	for _, at in state.Taken do
		Shared.Fire(wearer, TricksCore.FIRED.TrophyTaken, at)
	end
	table.clear(state.Taken)
	tell(wearer, state)
end

function Trophies.Guard(wearer: Types.TWearer, amount: number, from: Vector3?, _now: number): number
	local state = states[wearer.Player]
	if not state or state.Skulls <= 0 then return amount end
	state.Skulls -= 1
	local chest = wearer.Root.Position + Vector3.yAxis * Tune.CHEST
	local feet = wearer.Root.Position - Vector3.yAxis * Tune.ROOT_HEIGHT
	Shared.Strike(wearer, feet, TROPHIES.RADIUS, TROPHIES.GUN_SECONDS, TROPHIES.SHOVE)
	-- Where the blow came from, so the skull breaks on that side.
	Shared.Fire(wearer, TricksCore.FIRED.TrophyBroke, if from then Vector3.new(from.X, chest.Y, from.Z) else chest)
	tell(wearer, state)
	return amount * TROPHIES.TAKEN
end

return Trophies
