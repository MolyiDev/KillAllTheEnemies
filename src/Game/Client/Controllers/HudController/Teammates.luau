--!nonstrict
-- Every squadmate's health bar over their head: the player's own bar (PlayerBar), smaller, seen through walls so a hurt
-- friend is found. Up while their body stands and is drawn; far off or off the screen it is not worked out at all. No name on it (the user's, 2026-12-16), and Roblox's own
-- over the head is off on their bodies (HudController), where it would sit in the bar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local viewEdges = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.viewEdges)
local BarJuice = require(script.Parent.BarJuice)
local HealthUpgrade = require(script.Parent.HealthUpgrade)
local Overhead = require(script.Parent.Overhead)
local PlayerBar = require(script.Parent.PlayerBar)
local Types = require(script.Parent.Types)

local source = vide.source

-- The bar, in design px, and the most studs off the camera it is drawn.
local WIDTH = 134
local HEIGHT = 19
local MAX_DISTANCE = 250
-- Studs round the head the bar and what it throws reach (viewEdges looks a little past the screen on top of it).
local REACH = 5
-- The clock runs this long past a blow or a heal (PlayerBar) or the bar coming up or going (Overhead.LEAVE_SECONDS).
local MOTION_SECONDS = math.max(PlayerBar.MOTION_SECONDS, Overhead.LEAVE_SECONDS)

local Teammates = {}

-- For HudController, whose main chunk is at its 200 locals.
Teammates.IsLow = PlayerBar.IsLow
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
		MaxHealth = source(0),
		GrowsFrom = 0,
		LandAt = source(-math.huge),
		Track = BarJuice.NewTrack(),
		ShownAt = source(-math.huge),
		HiddenAt = source(-math.huge),
		IsInView = source(false),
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

local function isInView(head: BasePart): boolean
	local at = head.Position
	return (at - Workspace.CurrentCamera.CFrame.Position).Magnitude < MAX_DISTANCE and not viewEdges.IsOff(at, REACH)
end

-- Steps every bar by `dt` toward the health the server last said of its player (`healthOf`: health, max). Returns whether
-- one of them is low, and so breathes (state.Breath).
function Teammates.Step(
	mates: Types.TMates,
	healthOf: (player: Player) -> (number, number),
	now: number,
	dt: number
): boolean
	local isAnyLow = false
	for _, mate in mates.List() do
		local health, max = healthOf(mate.Player)
		if max <= 0 then continue end

		local wasUp = mate.ShownAt() > mate.HiddenAt()
		local isUp = health > 0 and isDrawn(mate.Head)
		if isUp ~= wasUp then
			local at = if isUp then mate.ShownAt else mate.HiddenAt
			at(now)
			-- Its coming and going too, out of view: they are read off the clock when it is back.
			mates.Stir(now + MOTION_SECONDS)
		end

		local wasInView, isSeen = mate.IsInView(), isInView(mate.Head)
		mate.IsInView(isSeen)
		if not isSeen then continue end

		-- A level they bought: their bar grows into it as your own does (HudController's updateHealth), with the health
		-- held back by as much.
		local isComingUp = not wasInView or (isUp and not wasUp)
		if max ~= mate.MaxHealth() then
			local isBought = isUp and not isComingUp and max > mate.MaxHealth()
			mate.GrowsFrom = if isBought then mate.Max() else max
			mate.LandAt(if isBought then now else -math.huge)
			mate.MaxHealth(max)
			if isBought then mates.Stir(now + PlayerBar.LEVEL_SECONDS) end
		end
		local grown = Motion.Decelerate(Motion.Progress(now, mate.LandAt(), HealthUpgrade.Timing.GROW))
		local drawnMax = mate.GrowsFrom + (max - mate.GrowsFrom) * grown
		local drawn = math.max(health - (max - drawnMax), 0)

		-- Coming up, into view or growing: put there, no blow and no heal.
		local isSnap = isComingUp or drawnMax ~= mate.Max()
		local bite, given = BarJuice.Step(mate.Chase, drawn, drawnMax, dt, now, isSnap)
		mate.Max(drawnMax)
		BarJuice.Write(mate.Track, mate.Chase, bite, drawn / drawnMax, now, given)
		if bite > 0 or given > 0 then mates.Stir(now + MOTION_SECONDS) end
		if isUp and PlayerBar.IsLow(health, max) then isAnyLow = true end
	end

	return isAnyLow
end

function Teammates.Bar(state: Types.THudState, mate: Types.TMate, props: { [any]: any }): Frame
	return PlayerBar.Build(state, {
		Width = WIDTH,
		Height = HEIGHT,
		Track = mate.Track,
		Max = mate.Max,
		MaxHealth = mate.MaxHealth,
		Landed = PlayerBar.Landed(state.Now, mate.LandAt),
		IsShown = mate.IsInView,
		IsMate = true,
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
