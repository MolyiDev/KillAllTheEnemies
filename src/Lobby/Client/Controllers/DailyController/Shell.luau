--!nonstrict
-- The daily screen round its two pages on his 1920 x 1080 (UIMatt.md, Daily Spins: his DAILY | SPIN tabbed modal): the
-- lobby dimmed, one panel that takes the shape of the page on show (his Daily Rewards rect for DAILY, his Daily Spins
-- rect for SPIN), and its header: the two tabs under his pink slab, the page's gold words, the rule; EXIT under it.
--
-- Three layers: the back (the dim and the panel), the pages seen through the panel under the rule, the front (the
-- header) over them, so a prize's rays never cross the tabs; the flights into the HUD go over all three.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local ExitButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ExitButton)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local TabBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TabBar)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local Types = require(script.Parent.Types)
local lobbyGuide = require(script.Parent.Parent.Parent.Utils.lobbyGuide)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local spring = vide.spring

-- His drawn rects in px at 1080. The panel keeps its left and width on both pages (his two differ by 18 px, and the
-- SPIN page stands in the middle of it); its top and height are each page's, DAILY's 40 px shorter than his so it ends
-- above EXIT as the other lobby screens' panels do, SPIN's his for one reel and growing with more (the page's shape). The header is placed from the panel's top left: his tabs where his
-- Daily Spins draws them, the words and the rule where both his screens do. EXIT is on the screen, where every lobby
-- screen has it.
local Layout = table.freeze({
	PANEL_X = 301,
	PANEL_WIDTH = 1318,
	-- The daily page starts at 190, not his 100, where the weapons and index screens' panels do: on a phone Roblox's
	-- top bar reaches 159 of 1080, and his DAILY tab stood under its buttons.
	TOPS = { 190, 251 },
	HEIGHTS = { 744, 560 },
	-- The room round the panel and the header inside the groups that fade them, for the glow and the brackets.
	MARGIN = 48,
	-- How far down the panel the header (TabBar) reaches, past the rule, and where the pages are cut off above (under
	-- the rule).
	HEADER = TabBar.CONTENT_TOP,
	PAGES_TOP = TabBar.Layout.RULE_Y + 1,
})

-- The screen's open and shut is every screen's (ScreenMotion).
local Shared = ScreenMotion.Timing
local Timing = table.freeze({
	DIM = Shared.DIM,
	-- Every gesture of an open is over by now, the pages' included.
	SETTLED = 1.8,
	-- A page picked: the panel takes the new page's shape on a spring that carries a little past it (a movement, as
	-- the slab under the tabs); the header's tabs, words and rule are every tab bar's (TabBar).
	MORPH_PERIOD = 0.42,
	MORPH_DAMPING = 0.74,
})

local Shell = {}

Shell.LEAVE_SECONDS = ScreenMotion.LEAVE_SECONDS

-- The panel's shape, 0 (DAILY's) to 1 (SPIN's) and a little past on the way: a spring toward the page on show, put on
-- it outright as the screen opens.
function Shell.Morph(state: Types.TDailyScreenState): () -> number
	local goal = derive(function(): number
		return if state.Tab() == 2 then 1 else 0
	end)
	local value, configure = spring(goal, Timing.MORPH_PERIOD, Timing.MORPH_DAMPING)
	local wasOpen = false
	-- Pinned on each change of target too: a spring heading back to 0 never settles (UI.md 5g).
	vide.effect(function()
		local target = goal()
		local isOpen = state.IsOpen()
		vide.untrack(function()
			if isOpen and not wasOpen then
				configure({ position = target, velocity = 0 })
			else
				configure({ position = value() })
			end
			wasOpen = isOpen
		end)
	end)

	return value
end

-- The panel's top in px at 1080 as it takes its shape: `spinShape` is the SPIN page's (its top and height).
function Shell.Top(morph: () -> number, spinShape: () -> Vector2): () -> number
	return derive(function(): number
		return Motion.Lerp(Layout.TOPS[1], spinShape().X, morph())
	end)
end

-- How far below its own place `tab`'s page stands, in px at 1080: it rides the panel's top while on show, and holds
-- where it was as it is taken off, so the panel closes round it (Build clips the pages to it) rather than carrying it.
function Shell.Lift(top: () -> number, tab: number, isShown: () -> boolean): () -> number
	local own = Layout.TOPS[tab]
	local held = source(0)
	vide.effect(function()
		local shown = isShown()
		vide.untrack(function()
			if not shown then held(top() - own) end
		end)
	end)

	return derive(function(): number
		if isShown() then return top() - own end
		return held()
	end)
end

-- Seconds since the screen opened or shut, held once every gesture is over.
local function elapsedOf(state: Types.TDailyScreenState): () -> number
	return derive(function(): number
		return math.min(state.Now() - state.ToggledAt(), Timing.SETTLED)
	end)
end

-- The back (the dim and the panel), the middle (`content`, the pages: unscaled 1920 x 1080 frames, cut to the panel
-- under the rule) and the front (the header), to be stacked in that order. `top` is the panel's top (Shell.Top),
-- `morph` its shape.
function Shell.Build(
	state: Types.TDailyScreenState,
	actions: Types.TDailyScreenActions,
	pages: Types.TPagesInfo,
	morph: () -> number,
	top: () -> number,
	content: { () -> Instance? }
): ({ Instance }, { Instance }, { Instance })
	local elapsed = elapsedOf(state)
	-- How much of the screen is there, 0 to 1: its fade, on the clock both ways.
	local shown = derive(function(): number
		return ScreenMotion.Shown(state.IsOpen(), elapsed())
	end)
	-- Px the screen stands off its place: dropping in decelerating as it opens, lifted accelerating as it shuts.
	local drop = derive(function(): number
		return ScreenMotion.Drop(state.IsOpen(), elapsed())
	end)
	local landed = derive(function(): number
		return ScreenMotion.Landed(state.IsOpen(), elapsed())
	end)
	local height = derive(function(): number
		return math.round(Motion.Lerp(Layout.HEIGHTS[1], pages.SpinShape().Y, morph()))
	end)
	-- The panel's top left on the screen, the jackpot's shake and the open's drop on it.
	local corner = derive(function(): Vector2
		return Vector2.new(Layout.PANEL_X + math.round(pages.Shake()), math.round(top() + drop()))
	end)
	-- How far EXIT still has to come, 1 to 0: it drops in last and shrinks away as the screen shuts. GOOBER speaks in its
	-- place while the tutorial has the screen up.
	local exitGone = derive(function(): number
		if lobbyGuide.IsOn() then return 1 end
		return ScreenMotion.Gone(state.IsOpen(), elapsed())
	end)
	local tabBar = TabBar.Build({
		Tabs = {
			{ Word = "DAILY", Glyph = EIcons.GiftBox, Gesture = "Hop" },
			{ Word = "SPIN", Glyph = EIcons.PrizeWheel, Gesture = "Turn" },
		},
		Picked = state.Tab,
		PickedAt = state.TabAt,
		Pick = actions.PickTab,
		IsOpen = state.IsOpen,
		OpenedAt = state.ToggledAt,
		Now = state.Now,
		Elapsed = elapsed,
		-- The header's group stands MARGIN out from the panel's corner.
		Origin = function(): Vector2
			return Vector2.new(Layout.MARGIN, Layout.MARGIN)
		end,
		Width = Layout.PANEL_WIDTH,
		Info = function(index: number): string
			if index == 1 then
				-- Days away put it back a week: said as what it is, a streak kept.
				local hasSlipped = pages.HasSlipped
				if hasSlipped and hasSlipped() then
					return Translate.F("STREAK SAFE! DAY {day}", { day = pages.Day() })
				end
				return Translate.F("DAY {day} STREAK", { day = pages.Day() })
			end
			return Translate.F("{count} FREE SPINS EVERY DAY", { count = pages.FreePerDay() })
		end,
		HasRule = true,
		-- On a pad the tabs stand right of LB's picture, inside the panel.
		Shift = Components.PadTabShift(),
		Refused = state.Refused,
		RefusedAt = state.RefusedAt,
		IsWaiting = pages.IsWaiting,
	})

	local back = {
		-- Past the screen's edges whatever its shape. A click on it shuts the screen, but never while the reel turns.
		-- Modal: in first person the engine holds the mouse at the centre unless a visible button says otherwise.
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
				return 1 - Timing.DIM * shown()
			end,
			Activated = function()
				if not pages.IsSpinning() then actions.Close() end
			end,
		}),
		create("Frame")({
			Name = "Root",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(1920, 1080),
			BackgroundTransparency = 1,
			ZIndex = 2,
			create("UIScale")({ Scale = state.Scale }),
			-- A press on the panel stops here. A Frame lets it through to the dim, which would shut the screen.
			create("TextButton")({
				Name = "Sink",
				Position = function()
					local at = corner()
					return UDim2.fromOffset(at.X, at.Y)
				end,
				Size = function()
					return UDim2.fromOffset(Layout.PANEL_WIDTH, height())
				end,
				BackgroundTransparency = 1,
				AutoButtonColor = false,
				Text = "",
			}),
			-- Big enough for the taller page's shape, glow and brackets included; the panel moves inside it.
			Components.FadeGroup("Chrome", shown, {
				Position = function()
					return UDim2.fromOffset(
						Layout.PANEL_X - Layout.MARGIN + math.round(pages.Shake()),
						Layout.TOPS[1] - Layout.MARGIN + math.round(drop())
					)
				end,
				Size = UDim2.fromOffset(Layout.PANEL_WIDTH + 2 * Layout.MARGIN, Layout.HEIGHTS[1] + 2 * Layout.MARGIN),
			}, {
				Components.Panel({
					Brackets = true,
					Tall = true,
				}, {
					Name = "Panel",
					Position = function()
						return UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN + math.round(top() - Layout.TOPS[1]))
					end,
					Size = function()
						return UDim2.fromOffset(Layout.PANEL_WIDTH, height())
					end,
					Components.Sheen(landed, 3, Layout.PANEL_WIDTH / Layout.HEIGHTS[1]),
				}),
			}),
		}),
	}

	-- The pages, laid out on the whole screen, seen through the panel under the rule: the one coming rides the panel's
	-- top, the one going holds still as the panel closes round it.
	local middle = {
		create("Frame")({
			Name = "Pages",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(1920, 1080),
			BackgroundTransparency = 1,
			create("UIScale")({ Scale = state.Scale }),
			create("Frame")({
				Name = "Window",
				Position = function()
					local at = corner()
					return UDim2.fromOffset(at.X, at.Y + Layout.PAGES_TOP)
				end,
				Size = function()
					return UDim2.fromOffset(Layout.PANEL_WIDTH, height() - Layout.PAGES_TOP)
				end,
				BackgroundTransparency = 1,
				ClipsDescendants = true,
				create("Frame")({
					Name = "Screen",
					Position = function()
						local at = corner()
						return UDim2.fromOffset(-at.X, -at.Y - Layout.PAGES_TOP)
					end,
					Size = UDim2.fromOffset(1920, 1080),
					BackgroundTransparency = 1,
					content,
				}),
			}),
		}),
	}

	local front = {
		create("Frame")({
			Name = "Header",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(1920, 1080),
			BackgroundTransparency = 1,
			create("UIScale")({ Scale = state.Scale }),
			Components.FadeGroup("Group", shown, {
				Position = function()
					local at = corner()
					return UDim2.fromOffset(at.X - Layout.MARGIN, at.Y - Layout.MARGIN)
				end,
				Size = UDim2.fromOffset(Layout.PANEL_WIDTH + 2 * Layout.MARGIN, Layout.HEADER + 2 * Layout.MARGIN),
			}, {
				tabBar,
			}),
			ExitButton.Build(exitGone, actions.Close),
		}),
	}

	return back, middle, front
end

return Shell
