--!nonstrict
-- The host's party screen on a 1920 x 1080 (GDD 3: form a party, select an eligible map), in the lobby screens' look:
-- the lobby dimmed, his panel under the spins' header (the pink glyph, CREATE PARTY, the time left to pick), the map
-- the mode (Mode) and the map (Map) on the left, the choices and CREATE on the right (Picks). The panel's edge and glow
-- heat to the picked difficulty's colour (Parts.Heat). The panel drops in and its pieces are dealt onto it from the top
-- down; the pad's EXIT (Exit, under it) lifts it away, and CREATE sends it off upward with a flash and a ring. The queue
-- that follows (Queue) and the board over each pad (Board) are its siblings.
-- Nothing is decided here: CREATE sends the picks and the server checks every one of them again.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Map = require(script.Map)
local Mode = require(script.Mode)
local Parts = require(script.Parts)
local Picks = require(script.Picks)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Timing = Parts.Timing

-- Px at 1080, from the panel's top left unless said otherwise.
local Layout = table.freeze({
	DESIGN = Vector2.new(1920, 1080),
	-- The panel, from the screen's top left: under a phone's top bar (159), its bottom at 940, clear of EXIT.
	PANEL = Vector2.new(140, 190),
	SIZE = Vector2.new(1640, 750),
	-- The window's title (Heading's "Window"): its left and its top, its rule WINDOW_RULE_GAP under that.
	TITLE = Vector2.new(Parts.Columns.LEFT, 26),
	-- The time left to pick (Heading.Info): its right end (where the rule ends), on the title's middle line.
	CLOCK_RIGHT = 1609,
	RULE_WIDTH = 1578,
	-- CREATE across the right column's foot, level with the map's path.
	CREATE = Vector2.new(Parts.Columns.RIGHT, 612),
	CREATE_SIZE = Vector2.new(Parts.Columns.RIGHT_WIDTH, 108),
	CREATE_TEXT = 42,
	CREATE_TRACKING = 4,
	CREATE_ARROW = 32,
	-- Room round the panel inside the group that fades it, for the glow, the brackets and CREATE's ring.
	MARGIN = 120,
})

local Shared = ScreenMotion.Timing
local Gesture = table.freeze({
	DIM = Shared.DIM,
	TITLE_DELAY = Shared.TITLE_DELAY,
	-- CREATE is the last row of the right column's wave (ScreenMotion.Deal, under Picks' two).
	CREATE_ROW = 3,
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
	-- A shut this soon after CREATE is the party going up, not the host walking off.
	LAUNCH_WINDOW = 5,
})

local Party = {}

-- How long the screen keeps the clock ticking after it opens or shuts, or after a pick.
Party.SETTLE_SECONDS = Timing.SETTLED
-- How long the light takes to cross CREATE, how long after the open it first crosses it, and how often after that.
Party.SHEEN_SECONDS = Gesture.SHEEN
Party.FIRST_CALL_SECONDS = 0.5
Party.CALL_SECONDS = 2.6
-- When a map's unlock starts: once the screen's pieces are dealt in, or once its picture has nearly landed.
Party.UNLOCK_OPEN_DELAY = 0.6
Party.UNLOCK_ARRIVE_DELAY = 0.8 * Map.SLIDE_SECONDS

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
			return `CLOSES IN {math.max(seconds(), 0)}s`
		end,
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
		Position = UDim2.fromOffset(Layout.CLOCK_RIGHT, Layout.TITLE.Y + Heading.Look.WINDOW_TITLE / 2),
		create("UIScale")({
			Scale = function()
				return 1 + punch()
			end,
		}),
	})
end

local function header(state: Types.TLobbyState, elapsed: () -> number): { Instance }
	local slide = derive(function(): number
		return ScreenMotion.Title(state.IsChoosing(), elapsed(), Gesture.TITLE_DELAY)
	end)
	-- The title fades up on its own clock as it slides; shutting, it leaves with the panel.
	local shown = derive(function(): number
		if not state.IsChoosing() then return 1 end
		return ScreenMotion.Shown(true, elapsed(), Gesture.TITLE_DELAY)
	end)
	local drawn = derive(function(): number
		return ScreenMotion.Rule(state.IsChoosing(), elapsed(), Gesture.TITLE_DELAY)
	end)

	return {
		Heading.Title("Window", {
			Text = "CREATE PARTY",
			Glyph = EIcons.Friends,
			Slide = slide,
			Shown = shown,
		}, {
			Position = UDim2.fromOffset(Layout.TITLE.X, Layout.TITLE.Y + Heading.Look.WINDOW_TITLE / 2),
		}),
		clock(state, slide, shown),
		Heading.Rule({
			Width = Layout.RULE_WIDTH,
			Drawn = drawn,
		}, {
			Position = UDim2.fromOffset(Layout.TITLE.X, Layout.TITLE.Y + Heading.Look.WINDOW_RULE_GAP),
			ZIndex = 4,
		}),
	}
end

-- CREATE: his green slab, grey on a map still under its veil (locked, or its unlock not landed yet). Its light crosses it
-- every few seconds while the screen waits on it; it goes in while the server is asked, and flashes and throws one ring
-- as the press goes through.
local function createButton(state: Types.TLobbyState, actions: Types.TLobbyActions, elapsed: () -> number): { Instance }
	local isLive = derive(function(): boolean
		return Parts.Opened(state, state.PickMap()) >= 1
	end)
	local hand = Hand.React("Operate", isLive)
	local dealt = Parts.Dealt(state, elapsed, ScreenMotion.Deal(0, Gesture.CREATE_ROW))
	-- Asked and not answered yet. The server answers by moving the pad on, so a press it turned down is let go after a
	-- while rather than holding CREATE in.
	local isPending = derive(function(): boolean
		local at = state.CreatedAt()
		return state.IsChoosing() and at >= state.ChoosingAt() and state.Now() - at < Gesture.PENDING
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
	local textColor = function(): Color3
		return if isLive() then Palette.White else Palette.Lavender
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
			Marks = true,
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
				Components.Picture(EIcons.Lock, {
					LayoutOrder = 1,
					Size = Components.PictureBox(Layout.CREATE_ARROW),
					Visible = function()
						return not isLive()
					end,
					ZIndex = 6,
				}),
				Components.Tracked("CREATE", Layout.CREATE_TEXT, Layout.CREATE_TRACKING, Font.Display, {
					LayoutOrder = 2,
					Color = textColor,
					ZIndex = 6,
				}),
				-- The arrow leans on toward where the party goes under the hand.
				create("Frame")({
					LayoutOrder = 3,
					Size = UDim2.fromOffset(Layout.CREATE_ARROW + 8, Layout.CREATE_ARROW),
					BackgroundTransparency = 1,
					Visible = isLive,
					Components.Picture(EIcons.Arrow, {
						AnchorPoint = Vector2.new(0, 0.5),
						Position = function()
							return UDim2.new(0, math.round(6 * hand.Rise()), 0.5, 0)
						end,
						Size = Components.PictureBox(Layout.CREATE_ARROW),
						ImageColor3 = textColor,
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

-- `modes` is Parts.MODES unless a story shows others.
function Party.Build(state: Types.TLobbyState, actions: Types.TLobbyActions, modes: { Parts.TMode }?): ScreenGui
	local elapsed = Parts.Elapsed(state)
	local heat, heatColor = Parts.Heat(state)
	-- Shut by the party going up rather than by the host leaving: it lifts away further and faster.
	local isLaunch = derive(function(): boolean
		if state.IsChoosing() then return false end
		local since = state.ChoosingAt() - state.CreatedAt()
		return since >= 0 and since < Gesture.LAUNCH_WINDOW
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

	return create("ScreenGui")({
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
			-- Past the screen's edges whatever its shape. A click on it does nothing: leaving the pad is the pad's EXIT's.
			create("TextButton")({
				Name = "Dim",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(4, 4),
				BackgroundColor3 = Color3.new(),
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Modal = true,
				Text = "",
				BackgroundTransparency = function()
					return 1 - Gesture.DIM * shown()
				end,
			}),
			create("Frame")({
				Name = "Window",
				Position = function()
					return UDim2.fromOffset(Layout.PANEL.X, Layout.PANEL.Y + math.round(drop()))
				end,
				Size = UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y),
				BackgroundTransparency = 1,
				ZIndex = 2,
				Components.FadeGroup("Chrome", shown, {
					Position = UDim2.fromOffset(-margin, -margin),
					Size = UDim2.new(1, 2 * margin, 1, 2 * margin),
				}, {
					Components.Panel({
						Brackets = true,
						TexturePhase = Vector2.zero,
						Wide = true,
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
						header(state, elapsed),
						Mode.Build(state, actions, elapsed, modes),
						Map.Build(state, actions, elapsed, heat, heatColor),
						Picks.Build(state, actions, elapsed),
						createButton(state, actions, elapsed),
					}),
				}),
			}),
		}),
	})
end

return Party
