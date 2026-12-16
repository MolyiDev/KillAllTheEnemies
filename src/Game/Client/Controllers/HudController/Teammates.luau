--!nonstrict
-- Every squadmate's health bar over their head: the player's own bar (HealthBar), smaller, seen through walls so a hurt
-- friend is found. Up while their body stands and is drawn. No name on it (the user's, 2026-12-16), and Roblox's own
-- over the head is off on their bodies (HudController), where it would sit in the bar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local BarJuice = require(script.Parent.BarJuice)
local HealthBar = require(script.Parent.HealthBar)
local Overhead = require(script.Parent.Overhead)
local Types = require(script.Parent.Types)

local source = vide.source

-- The bar, in design px, and the most studs off the camera it is drawn.
local WIDTH = 130
local HEIGHT = 16
local MAX_DISTANCE = 250
-- The clock runs this long past a blow (its chips' flight) or the bar coming up or going (Overhead.LEAVE_SECONDS).
local MOTION_SECONDS = 0.8

local Teammates = {}

Teammates.WIDTH = WIDTH
Teammates.HEIGHT = HEIGHT

function Teammates.NewState(): Types.TMates
	local clock = source(0)
	return { List = source({}), Clock = clock, Stir = UiClock.Motion(clock) }
end

-- Takes down the bar of a player who left, or of a body going.
function Teammates.Drop(mates: Types.TMates, gone: Player | Model)
	local list = {}
	for _, mate in mates.List() do
		if mate.Player ~= gone and mate.Body ~= gone then table.insert(list, mate) end
	end
	if #list < #mates.List() then mates.List(list) end
end

-- `player`'s new body, in the place of any before it. Its bar comes up with the server's first word of its health
-- (Step).
function Teammates.Add(mates: Types.TMates, player: Player, body: Model, head: BasePart): Types.TMate
	Teammates.Drop(mates, player)
	local mate: Types.TMate = {
		Player = player,
		Body = body,
		Head = head,
		Chase = BarJuice.NewChase(0),
		Max = source(0),
		Track = BarJuice.NewTrack(),
		ShownAt = source(-math.huge),
		HiddenAt = source(-math.huge),
	}
	local list = table.clone(mates.List())
	table.insert(list, mate)
	mates.List(list)

	return mate
end

-- Whether a squadmate's body is drawn: a scene's stand-in (a pod's rider) or a revive still building it out of bricks
-- hides the head one way or the other.
local function isDrawn(head: BasePart): boolean
	return head.LocalTransparencyModifier < 0.5 and head.Transparency < 0.99
end

-- Steps every bar by `dt` toward the health the server last said of its player (`healthOf`: health, max).
function Teammates.Step(mates: Types.TMates, healthOf: (player: Player) -> (number, number), now: number, dt: number)
	for _, mate in mates.List() do
		local health, max = healthOf(mate.Player)
		if max <= 0 then continue end

		local wasUp = mate.ShownAt() > mate.HiddenAt()
		local isUp = health > 0 and isDrawn(mate.Head)
		if isUp ~= wasUp then
			local at = if isUp then mate.ShownAt else mate.HiddenAt
			at(now)
		end

		-- Coming up, or its max changed (a bought level): put there, no blow and no heal.
		local isSnap = (isUp and not wasUp) or max ~= mate.Max()
		local bite = BarJuice.Step(mate.Chase, health, max, dt, now, isSnap)
		mate.Max(max)
		BarJuice.Write(mate.Track, mate.Chase, bite, health / max, now)
		if bite > 0 or isUp ~= wasUp then mates.Stir(now + MOTION_SECONDS) end
	end
end

function Teammates.Bar(state: Types.THudState, mate: Types.TMate, props: { [any]: any }): Frame
	return HealthBar.Draw(state, {
		Track = mate.Track,
		Max = mate.Max,
		Cell = HealthBar.CELL,
		MaxCells = HealthBar.MAX_CELLS,
	}, props)
end

function Teammates.Build(state: Types.THudState): () -> { BillboardGui }
	-- The HUD's state with the bars' clock for its Now, which every gesture of a bar reads.
	local mateState = table.clone(state)
	mateState.Now = state.Mates.Clock

	return vide.values(state.Mates.List, function(mate: Types.TMate)
		return Overhead.Over(mateState, {
			Name = "MateHealth",
			Adornee = function()
				return mate.Head
			end,
			Offset = Overhead.OFFSET,
			MaxDistance = MAX_DISTANCE,
			Width = WIDTH,
			Height = HEIGHT,
			IsUp = function()
				return state.Phase() ~= "Ended"
			end,
			ShownAt = mate.ShownAt,
			HiddenAt = mate.HiddenAt,
			Bar = function(props)
				return Teammates.Bar(mateState, mate, props)
			end,
		})
	end)
end

return Teammates
