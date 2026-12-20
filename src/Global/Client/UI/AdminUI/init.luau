--!nonstrict
-- The admin panel, in both places: the console's commands for whoever would rather press than type. Left to right it
-- reads as what is done: who (Players), what (Cards, under the tabs), how much and the button (Details). Its open and
-- shut, tabs, titles and EXIT are every screen's (UI.md, "One look, one gesture").
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local ExitButton = require(script.Parent.ExitButton)
local Heading = require(script.Parent.Heading)
local Motion = require(script.Parent.Motion)
local ScreenMotion = require(script.Parent.ScreenMotion)
local TabBar = require(script.Parent.TabBar)
local Cards = require(script.Cards)
local Details = require(script.Details)
local Flights = require(script.Flights)
local Parts = require(script.Parts)
local Players = require(script.Players)
local Types = require(script.Types)

local create = vide.create
local derive = vide.derive
local Shared = ScreenMotion.Timing
local Layout = Parts.Layout

local AdminUI = {}

-- How long a piece is in the air, for the controller's landings.
AdminUI.FLIGHT_SECONDS = Flights.SECONDS

-- The panels' top in design px, on a page scaled by `scale` whose own top is `pageTop` screen px down, with `reach`
-- screen px of the top of the screen kept free.
function AdminUI.TopFor(reach: number, pageTop: number, scale: number): number
	local top = math.round((reach - pageTop) / scale + 32)
	return math.clamp(top, Layout.TOP, Layout.BOTTOM - Layout.LEAST_HEIGHT)
end

function AdminUI.Build(state: Types.TAdminState, actions: Types.TAdminActions): Frame
	local elapsed = derive(function(): number
		return math.min(state.Now() - state.ToggledAt(), Shared.SETTLED)
	end)
	local shown = derive(function(): number
		return ScreenMotion.Shown(state.IsOpen(), elapsed())
	end)

	-- One of the two panels: its place, its drop and its light, `content` on it.
	local function panel(name: string, order: number, x: number, width: number, content: { any }): Frame
		local delay = ScreenMotion.PanelDelay(order)
		local faded = derive(function(): number
			return ScreenMotion.Shown(state.IsOpen(), elapsed(), delay)
		end)
		local landed = derive(function(): number
			return ScreenMotion.Landed(state.IsOpen(), elapsed(), delay)
		end)
		local margin = Layout.MARGIN

		return create("Frame")({
			Name = name,
			Position = function()
				return UDim2.fromOffset(
					x,
					state.Top() + math.round(ScreenMotion.Drop(state.IsOpen(), elapsed(), delay))
				)
			end,
			Size = function()
				return UDim2.fromOffset(width, Parts.Height(state))
			end,
			BackgroundTransparency = 1,
			ZIndex = 2,
			Components.FadeGroup(`{name}Group`, faded, {
				Position = UDim2.fromOffset(-margin, -margin),
				Size = UDim2.new(1, 2 * margin, 1, 2 * margin),
				ZIndex = 2,
			}, {
				Components.Panel({ Brackets = true, Tall = true }, {
					Name = "Panel",
					Position = UDim2.fromOffset(margin, margin),
					Size = UDim2.new(1, -2 * margin, 1, -2 * margin),
					-- A press on the panel goes no further: the dim behind it shuts the screen.
					create("TextButton")({
						Name = "Sink",
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						AutoButtonColor = false,
						Selectable = false,
						Text = "",
						ZIndex = 0,
					}),
					Components.Sheen(landed, 3, width / 800),
					content,
				}),
			}),
		})
	end

	local tabs = vide.untrack(state.Tabs)
	local tabSpecs = table.create(#tabs)
	for index, tab in tabs do
		tabSpecs[index] = { Word = tab.Word, Glyph = tab.Icon, Gesture = "Hop" }
	end

	return create("Frame")({
		Name = "Admin",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = function()
			return shown() > 0.001
		end,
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
				return 1 - Shared.DIM * shown()
			end,
			Activated = actions.Close,
		}),
		-- The 1920 x 1080 round the screen's middle.
		create("Frame")({
			Name = "Page",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(1920, 1080),
			BackgroundTransparency = 1,
			ZIndex = 2,
			panel("Players", 1, Layout.PLAYERS_X, Layout.PLAYERS_WIDTH, Players.Build(state, actions, elapsed, shown)),
			panel("Actions", 2, Layout.MAIN_X, Layout.MAIN_WIDTH, {
				TabBar.Build({
					Tabs = tabSpecs,
					Picked = state.Tab,
					PickedAt = state.TabAt,
					Pick = actions.PickTab,
					IsOpen = state.IsOpen,
					OpenedAt = state.ToggledAt,
					Now = state.Now,
					Elapsed = elapsed,
					Origin = function(): Vector2
						return Vector2.zero
					end,
					Width = Layout.MAIN_WIDTH,
					Fill = #tabSpecs > 2,
					HasRule = true,
					Delay = ScreenMotion.PanelDelay(2),
				}),
				Cards.Build(state, actions, elapsed, shown),
				-- The line between the cards and what is picked, drawn down from the header.
				create("Frame")({
					Name = "Between",
					Position = UDim2.fromOffset(Layout.CARDS_WIDTH + 8, Layout.HEADER + 22),
					Size = function()
						local drawn =
							Motion.Decelerate(Motion.Progress(elapsed(), ScreenMotion.PanelDelay(2) + 0.2, Shared.RULE))
						local whole = Parts.Height(state) - Layout.HEADER - 44
						return UDim2.fromOffset(2, math.round(whole * (if state.IsOpen() then drawn else 1)))
					end,
					BackgroundTransparency = 1,
					ZIndex = 3,
					Components.Hairline(1, Heading.RULE, Heading.RULE_TRANSPARENCY, {
						Size = UDim2.new(0, 1, 1, 0),
					}, true),
				}),
				Details.Build(state, actions, elapsed),
			}),
			Flights.Build(state),
			ExitButton.Build(
				derive(function(): number
					return ScreenMotion.Gone(state.IsOpen(), elapsed())
				end),
				actions.Close
			),
		}),
	})
end

return AdminUI
