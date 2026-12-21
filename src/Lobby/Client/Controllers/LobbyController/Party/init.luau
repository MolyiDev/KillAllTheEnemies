--!nonstrict
-- The mission map's screen on a 1920 x 1080 (PlanMissions.md section 3), over the planet (MissionMapController): the
-- missions stand on the globe's side (Pins), the picked one's page, the difficulty, size and access and CREATE on a panel
-- on the right (Page, Picks), the party's seats and INVITE under the globe (Seats). The host picks; the friends they
-- invited see every pick as it is made, turn a globe of their own and vote by pressing a mission. The panel's edge and
-- glow heat to the picked difficulty's colour, as the planet does. It comes in once the view is down on the planet;
-- CREATE sends it off upward with a flash and a ring as the view goes back up to the pods, where the queue (Queue)
-- follows. Nothing is decided here: the server checks every pick again.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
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
	CLOCK = Vector2.new(252, 260),
	-- CREATE across the panel's foot.
	CREATE = Vector2.new(30, 642),
	CREATE_SIZE = Vector2.new(728, 112),
	CREATE_TEXT = 44,
	CREATE_CLOSED_TEXT = 36,
	CREATE_TRACKING = 4,
	CREATE_ARROW = 32,
	-- Room round the panel inside the group that fades it, for the glow, the brackets, the picture over its top and
	-- CREATE's ring.
	MARGIN = 160,
})

local Shared = ScreenMotion.Timing
local Gesture = table.freeze({
	TITLE_DELAY = Shared.TITLE_DELAY,
	-- CREATE is the last row of the panel's wave (ScreenMotion.Deal, under Page's two and Picks' two).
	CREATE_ROW = 5,
	-- The panel's edge and glow at the hottest difficulty: how far toward its colour, and how strong the glow.
	HEAT_EDGE = 0.8,
	HEAT_GLOW = 0.45,
	-- CREATE: its idle light, how far it goes in while the server is asked, its share of a button's reach (it is wide),
	-- the flash and the one ring as it goes through, the shake of a refusal.
	SHEEN = 0.7,
	CREATE_REACH = 1 / 2,
	CREATE_WIND = 0.03,
	FLASH = 0.35,
	FLASH_PEAK = 0.65,
	RING = 0.5,
	RING_GROW = 70,
	REFUSED = 0.35,
	REFUSED_SHAKE = 7,
	PENDING = 1.5,
	-- The time left to pick: in its last seconds every second punches it and warms it to pink, and the last few tick.
	HURRY_SECONDS = 10,
	TICK_SECONDS = 5,
	CLOCK_PUNCH = 0.22,
	CLOCK_PERIOD = 0.3,
	CLOCK_DAMPING = 0.5,
})

local Party = {}

-- How long the screen keeps the clock ticking after it opens or shuts, or after a pick.
Party.SETTLE_SECONDS = Timing.SETTLED
-- How long the light takes to cross CREATE, how long after the open it first crosses it, and how often after that.
Party.SHEEN_SECONDS = Gesture.SHEEN
Party.FIRST_CALL_SECONDS = 0.5
Party.CALL_SECONDS = 2.6
-- Seconds from stepping on the pad to the screen coming in, the light coming back on the planet by then, and from the
-- party being made to the queue's, as it comes back on the pods (MissionMapController's Tune, viewDark).
Party.MAP_SECONDS = 1.35
Party.BACK_SECONDS = 1

-- The time the host has left to pick (PadsCore.CHOOSE_SECONDS, run by the server), in Heading's gold words. In its last
-- seconds every second punches it and warms it toward pink, and the last few tick.
local function clock(state: Types.TLobbyState, slide: () -> number, shown: () -> number): Frame
	local seconds = derive(function(): number
		local pad = state.Pads[state.CurrentPad()]
		return if pad then pad.Seconds() else -1
	end)
	local punch, strikePunch = Hand.Kick(Gesture.CLOCK_PERIOD, Gesture.CLOCK_DAMPING)
	Parts.OnChange(seconds, function(current: number)
		if current < 0 or current > Gesture.HURRY_SECONDS then return end
		strikePunch(Gesture.CLOCK_PUNCH)
		if current > 0 and current <= Gesture.TICK_SECONDS then SoundsCore.PlayUINamed("UI", "CountdownTick") end
	end)

	return Heading.Info({
		Text = function()
			return Translate.F("CLOSES IN {seconds}s", { seconds = math.max(seconds(), 0) })
		end,
		Glyph = EIcons.Stopwatch,
		Color = function()
			local current = seconds()
			if current < 0 or current > Gesture.HURRY_SECONDS then return Palette.Gold end
			return Palette.Pink:Lerp(Palette.Gold, current / Gesture.HURRY_SECONDS)
		end,
		Slide = slide,
		Shown = function()
			return if seconds() >= 0 then shown() else 0
		end,
	}, {
		Name = "Clock",
		Position = UDim2.fromOffset(Layout.CLOCK.X, Layout.CLOCK.Y),
		create("UIScale")({
			Scale = function()
				return 1 + punch()
			end,
		}),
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

-- CREATE: his green slab, grey on a mission not open yet and for a friend, whose host it is to press. Its light crosses
-- it every few seconds while the screen waits on it; it goes in while the server is asked, and flashes and throws one
-- ring as the press goes through.
local function createButton(state: Types.TLobbyState, actions: Types.TLobbyActions, elapsed: () -> number): { Instance }
	local isLive = derive(function(): boolean
		return state.IsHost() and Parts.IsMissionOpen(state, state.PickMission())
	end)
	local hand = Hand.React("Operate", isLive)
	local dealt = Parts.Dealt(state, elapsed, ScreenMotion.Deal(0.05, Gesture.CREATE_ROW))
	local word = derive(function(): string
		if not state.IsHost() then return Translate.T("HOST IS PICKING") end
		if isLive() then return Translate.T("CREATE") end
		local mission = Parts.PickedMission(state)
		if not mission.Enabled then return Translate.T("COMING SOON") end
		return Translate.F("LEVEL {level}", { level = mission.Level })
	end)
	-- Asked and not answered yet. The server answers by moving the pad on, so a press it turned down is let go after a
	-- while rather than holding CREATE in.
	local isPending = derive(function(): boolean
		return state.IsChoosing() and state.Now() - state.CreatedAt() < Gesture.PENDING
	end)
	local idle = derive(function(): number
		if not isLive() or isPending() then return 1 end
		return Progress(state.Now(), state.PartyCallAt(), Gesture.SHEEN)
	end)
	local flash = Parts.Since(state, state.CreatedAt, Gesture.FLASH)
	local ringed = Parts.Since(state, state.CreatedAt, Gesture.RING)
	local refused = Parts.Since(state, state.PartyRefusedAt, Gesture.REFUSED)
	local shake = derive(function(): number
		return math.round(Gesture.REFUSED_SHAKE * Motion.Shake(refused(), state.PartyRefusedAt()))
	end)
	local wordColor = function(): Color3
		return if isLive() then Palette.Green else Palette.Lavender
	end
	local size = Layout.CREATE_SIZE
	local center = Layout.CREATE + size / 2

	local button = Components.Button({
		Name = "Create",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(center.X + shake(), center.Y)
		end,
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Activated = function()
			if isPending() then return end
			hand.Commit()
			actions.StartParty()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				local handScale = 1 + (hand.Scale() - 1) * Gesture.CREATE_REACH
				local wind = if isPending() then 1 - Gesture.CREATE_WIND else 1
				return dealt() * handScale * wind
			end,
		}),
		Components.Slab({
			Kind = function()
				return if isLive() then "Go" else "Off"
			end,
			Brackets = true,
			GlowTransparency = function()
				return 0.6 - 0.3 * hand.Light()
			end,
		}, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			Components.Sheen(Hand.Sheen(hand, idle), 3, size.X / size.Y),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				Visible = function()
					return flash() < 1
				end,
				BackgroundTransparency = function()
					return 1 - Gesture.FLASH_PEAK * (1 - Motion.Out(flash()))
				end,
				ZIndex = 5,
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			}),
			create("Frame")({
				Name = "Word",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, Layout.CREATE_TEXT),
				BackgroundTransparency = 1,
				ZIndex = 6,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 14),
				}),
				Lettered.Picture({
					Picture = EIcons.Lock,
					Longest = Layout.CREATE_ARROW,
					LetterSize = Layout.CREATE_CLOSED_TEXT,
					Color = wordColor,
					LayoutOrder = 1,
					Visible = function()
						return not isLive() and state.IsHost()
					end,
					ZIndex = 6,
				}),
				Lettered.Tracked({
					Text = "CREATE",
					Size = Layout.CREATE_TEXT,
					Tracking = Layout.CREATE_TRACKING,
					Color = wordColor,
					LayoutOrder = 2,
					Visible = isLive,
					ZIndex = 6,
				}),
				Lettered.Words({
					Name = "Closed",
					Text = word,
					IsVerbatim = true,
					Size = Layout.CREATE_CLOSED_TEXT,
					Color = wordColor,
					LayoutOrder = 2,
					Visible = function()
						return not isLive()
					end,
					ZIndex = 6,
				}),
				-- The arrow leans on toward where the party goes under the hand.
				create("Frame")({
					LayoutOrder = 3,
					Size = UDim2.fromOffset(Layout.CREATE_ARROW + 8, Layout.CREATE_ARROW),
					BackgroundTransparency = 1,
					Visible = isLive,
					Lettered.Picture({
						Picture = EIcons.Arrow,
						Longest = Layout.CREATE_ARROW,
						LetterSize = Layout.CREATE_TEXT,
						Color = wordColor,
						IsLetter = true,
						AnchorPoint = Vector2.new(0, 0.5),
						Position = function()
							return UDim2.new(0, math.round(6 * hand.Rise()), 0.5, 0)
						end,
						ZIndex = 6,
					}),
				}),
			}),
		}),
	}) :: TextButton

	-- One ring, growing off the slab by pixels at one weight as the press goes through.
	local ring = create("Frame")({
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(center.X, center.Y),
		Size = function()
			local grow = math.round(Gesture.RING_GROW * Motion.Decelerate(ringed()))
			return UDim2.fromOffset(size.X + 2 * grow, size.Y + 2 * grow)
		end,
		BackgroundTransparency = 1,
		ZIndex = 3,
		create("UICorner")({ CornerRadius = UDim.new(0, 8) }),
		create("UIStroke")({
			Color = Palette.Green,
			Thickness = 3,
			Transparency = ringed,
		}),
	})

	return { button, ring }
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
							return Palette.EdgePink:Lerp(heatColor(), Gesture.HEAT_EDGE * heat())
						end,
						Glow = heatColor,
						GlowTransparency = function()
							return 1 - Gesture.HEAT_GLOW * heat()
						end,
					}, {
						Name = "Panel",
						Position = UDim2.fromOffset(margin, margin),
						Size = UDim2.new(1, -2 * margin, 1, -2 * margin),
						Page.Build(state, actions, elapsed),
						Picks.Build(state, actions, elapsed),
						createButton(state, actions, elapsed),
					}),
				}),
			}),
		}),
	})

	return { Pins.Build(state, actions), screen }
end

return Party
