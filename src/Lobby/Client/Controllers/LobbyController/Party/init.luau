--!nonstrict
-- The mission map's screen on a 1920 x 1080 (PlanMissions.md section 3), over the planet (MissionMapController): the
-- missions stand on the globe's side (Pins), the picked one's page, the difficulty, size and access and CREATE on a panel
-- on the right (Page, Picks, Foot), the party's seats and INVITE under the globe (Seats). The host picks; the friends they
-- invited see every pick as it is made, turn a globe of their own and vote by pressing a mission. The panel's edge and
-- glow heat to the picked difficulty's colour, as the planet does. It comes in once the view is down on the planet;
-- CREATE sends it off upward with a flash and a ring as the view goes back up to the pods, where the queue (Queue)
-- follows. Nothing is decided here: the server checks every pick again.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Timer = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Timer)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local Foot = require(script.Foot)
local Page = require(script.Page)
local Parts = require(script.Parts)
local Picks = require(script.Picks)
local Pins = require(script.Pins)
local Seats = require(script.Seats)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local Timing = Parts.Timing

-- Px at 1080, from the panel's top left unless said otherwise.
local Layout = table.freeze({
	DESIGN = Vector2.new(1920, 1080),
	-- The panel, from the screen's top left: right of the globe, under a phone's top bar (159), its bottom at 940.
	PANEL = Vector2.new(1062, 164),
	SIZE = Vector2.new(788, 776),
	-- From the screen's top left: the title over the globe, and the time left to pick under it.
	TITLE = Vector2.new(70, 212),
	-- The planet's middle and half its width as the map draws it: a pad's LB / RB, which turn it to the next mission, stand
	-- off its sides.
	PLANET = Vector2.new(527, 590),
	PLANET_HALF = 408,
	CLOCK = Vector2.new(252, 260),
	-- Room round the panel inside the group that fades it, for the glow, the brackets, the picture over its top and
	-- the foot's ring.
	MARGIN = 160,
})

local Shared = ScreenMotion.Timing
local Gesture = table.freeze({
	TITLE_DELAY = Shared.TITLE_DELAY,
	-- The panel's edge and glow at the hottest difficulty: how far toward its colour, and how strong the glow.
	HEAT_EDGE = 0.8,
	HEAT_GLOW = 0.45,
	-- How long they flare as its mission unlocks.
	FLARE = 0.8,
	-- The time left to pick ticks from this many seconds.
	TICK_SECONDS = 5,
})

local Party = {}

-- How long the screen keeps the clock ticking after it opens or shuts, or after a pick.
Party.SETTLE_SECONDS = Timing.SETTLED
-- How long the light takes to cross CREATE, how long after the open it first crosses it, and how often after that.
Party.SHEEN_SECONDS = Foot.SHEEN_SECONDS
Party.FIRST_CALL_SECONDS = 0.5
Party.CALL_SECONDS = 2.6
-- Seconds from stepping on the pad to the screen coming in, the light coming back on the planet by then, and from the
-- party being made to the queue's, as it comes back on the pods (MissionMapController's Tune, viewDark).
Party.MAP_SECONDS = 1.35
Party.BACK_SECONDS = 1

-- The time the host has left to pick (PadsCore.CHOOSE_SECONDS, run by the server); the last few tick.
local function clock(state: Types.TLobbyState, slide: () -> number, shown: () -> number): Frame
	local seconds = derive(function(): number
		local pad = state.Pads[state.CurrentPad()]
		return if pad then pad.Seconds() else -1
	end)
	Parts.OnChange(seconds, function(current: number)
		if current > 0 and current <= Gesture.TICK_SECONDS then SoundsCore.PlayUINamed("UI", "CountdownTick") end
	end)

	return Timer.Build({
		Seconds = seconds,
		Text = function(): string
			return Translate.F("CLOSES IN {seconds}s", { seconds = math.max(seconds(), 0) })
		end,
		Size = Heading.Look.INFO,
		Slide = slide,
		Shown = function(): number
			return if seconds() >= 0 then shown() else 0
		end,
	}, {
		Name = "Clock",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromOffset(Layout.CLOCK.X, Layout.CLOCK.Y),
	})
end

local function header(state: Types.TLobbyState, elapsed: () -> number, screen: () -> number): { Instance }
	local slide = derive(function(): number
		return ScreenMotion.Title(state.IsChoosing(), elapsed(), Gesture.TITLE_DELAY)
	end)
	-- The title fades up on its own clock as it slides; shutting, it leaves with the screen.
	local shown = derive(function(): number
		if not state.IsChoosing() then return screen() end
		return ScreenMotion.Shown(true, elapsed(), Gesture.TITLE_DELAY)
	end)

	return {
		Heading.Title("Window", {
			Text = "MISSIONS",
			Glyph = EIcons.WaveFlag,
			Slide = slide,
			Shown = shown,
		}, {
			Position = UDim2.fromOffset(Layout.TITLE.X, Layout.TITLE.Y),
		}),
		clock(state, slide, shown),
	}
end

-- Where the pad's key that turns the planet stands, on its `side` (-1 left, 1 right): LobbyController's Party screen
-- wears it.
local function missionKey(name: string, side: number): Frame
	return Components.PadSlot({
		Name = name,
		Middle = Layout.PLANET.X,
		Half = Layout.PLANET_HALF,
		Y = Layout.PLANET.Y,
		Side = side,
		Squeeze = function(): number
			return 0
		end,
	})
end

function Party.Build(state: Types.TLobbyState, actions: Types.TLobbyActions): { ScreenGui }
	local elapsed = Parts.Elapsed(state)
	local heat, heatColor = Parts.Heat(state)
	-- Shut by the party being made rather than by this player leaving it: it lifts away further and faster.
	local isLaunch = derive(function(): boolean
		return not state.IsChoosing() and state.CurrentPad() ~= 0
	end)
	-- How much of the screen is there, 0 to 1: its fade, on the clock both ways.
	local shown = derive(function(): number
		if not isLaunch() then return ScreenMotion.Shown(state.IsChoosing(), elapsed()) end
		return 1 - Progress(elapsed(), 0, Timing.LAUNCH)
	end)
	-- How far under its place the panel is, in px (over it as it lifts away).
	local drop = derive(function(): number
		if not isLaunch() then return ScreenMotion.Drop(state.IsChoosing(), elapsed()) end
		return -Timing.LAUNCH_RISE * Motion.Accelerate(Progress(elapsed(), 0, Timing.LAUNCH))
	end)
	local isDrawn = derive(function(): boolean
		return shown() > 0
	end)
	-- The whole panel takes a mission unlocking: its edge and its glow flare in the mission's colour.
	local lock = Parts.MissionLock(state, state.PickMission)
	local flare = derive(function(): number
		if not lock.HasPopped() then return 0 end
		return 1 - Motion.Out(Progress(lock.Since(), 0, Gesture.FLARE))
	end)
	local function flared(color: Color3): Color3
		local share = flare()
		return if share > 0 then color:Lerp(Parts.PickedMission(state).Accent, share) else color
	end
	local margin = Layout.MARGIN

	-- The shop's and the market's opening cue, played as the screen comes in once the view is down on the planet: not
	-- on the step onto the pad, nor for a pad left before then.
	Parts.OnChange(function(): boolean
		return state.IsChoosing() and elapsed() >= 0
	end, function(isUp: boolean)
		if isUp then uiSounds.Play("Open") end
	end)

	local screen = create("ScreenGui")({
		Name = "Party",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		-- Over the lobby's screen, under the Gems counter and the settings.
		DisplayOrder = 5,
		Enabled = isDrawn,
		create("Frame")({
			Name = "Root",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(Layout.DESIGN.X, Layout.DESIGN.Y),
			BackgroundTransparency = 1,
			create("UIScale")({ Scale = state.PageScale }),
			header(state, elapsed, shown),
			create("Frame")({
				Name = "Seats",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Visible = function()
					return state.IsChoosing()
				end,
				ZIndex = 2,
				Seats.Build(state, actions, elapsed),
				missionKey("MissionPrev", -1),
				missionKey("MissionNext", 1),
			}),
			create("Frame")({
				Name = "Window",
				Position = function()
					return UDim2.fromOffset(Layout.PANEL.X, Layout.PANEL.Y + math.round(drop()))
				end,
				Size = UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y),
				BackgroundTransparency = 1,
				ZIndex = 2,
				-- A press between its pieces is the panel's, not the globe's under it.
				create("TextButton")({
					Name = "Back",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					AutoButtonColor = false,
					Selectable = false,
					Text = "",
					ZIndex = 0,
				}),
				Components.FadeGroup("Chrome", shown, {
					Position = UDim2.fromOffset(-margin, -margin),
					Size = UDim2.new(1, 2 * margin, 1, 2 * margin),
				}, {
					Components.Panel({
						Brackets = true,
						Tall = true,
						Stroke = function()
							return flared(Palette.EdgePink:Lerp(heatColor(), Gesture.HEAT_EDGE * heat()))
						end,
						Glow = function()
							return flared(heatColor())
						end,
						GlowTransparency = function()
							return 1 - math.max(Gesture.HEAT_GLOW * heat(), flare())
						end,
					}, {
						Name = "Panel",
						Position = UDim2.fromOffset(margin, margin),
						Size = UDim2.new(1, -2 * margin, 1, -2 * margin),
						Page.Build(state, actions, elapsed, lock),
						Picks.Build(state, actions, elapsed),
						Foot.Build(state, actions, elapsed, lock),
					}),
				}),
			}),
		}),
	})

	return { Pins.Build(state, actions), screen }
end

return Party
