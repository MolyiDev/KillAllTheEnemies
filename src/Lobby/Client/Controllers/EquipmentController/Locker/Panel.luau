--!nonstrict
-- The locker's one panel at the page's right (PlanCosmetics.md section 4, his mock's): the section's title and how
-- much of it is owned, its slots centred (each a picture of what it wears, + when empty; the picked one's brackets
-- closed), ITEMS | COLORS | ADJUST under them where the section has anything to paint or move, then the tab's content
-- (Items, Colors, Adjust, Emotes, Outfits, Titles) and its foot. A look going on in a slot falls into its tile, which
-- flashes and rings; taken off, it is flicked up and a + stamps in (in MOVEMENT, WALK's mark falls in);
-- RANDOM's roll flickers every tile through what is owned.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
-- By the PlayerScripts path: a second copy of a controller would register twice.
local EmotesController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EmotesController)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local ItemCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ItemCard)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local TabBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TabBar)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local panelTop = require(script.Parent.Parent.Parent.Parent.Utils.panelTop)
local pageSpread = require(script.Parent.Parent.Parent.Parent.Utils.pageSpread)
local Adjust = require(script.Parent.Adjust)
local Bits = require(script.Parent.Bits)
local Colors = require(script.Parent.Colors)
local Emotes = require(script.Parent.Emotes)
local Items = require(script.Parent.Items)
local Outfits = require(script.Parent.Outfits)
local Parts = require(script.Parent.Parent.Parts)
local Sections = require(script.Parent.Sections)
local Titles = require(script.Parent.Titles)
local TitlesController = require(script.Parent.Parent.Parent.TitlesController)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local Types = require(script.Parent.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Layout = Bits.Layout
local Timing = Bits.Timing
local Progress = Motion.Progress
local LOOKS = EquipmentCore.LookById

local TAB_WORDS = table.freeze({
	Items = { Word = "ITEMS", Glyph = EIcons.Grid },
	Colors = { Word = "COLORS", Glyph = EIcons.PaintPalette },
	Adjust = { Word = "ADJUST", Glyph = EIcons.Gear },
})

-- How far past the panel its fade reaches: its glow and its brackets.
local MARGIN = 40

local Panel = {}

-- What a slot tile shows while RANDOM's roll turns: another owned look of its place each FLICKER, seeded by the slot.
local function flickerOf(
	state: Types.TEquipmentState,
	slot: string,
	owned: () -> { EquipmentCore.TLook }
): () -> number?
	local seed = #slot * 7 + string.byte(slot, -1)
	return function(): number?
		local now = state.Now()
		if state.RollUntil() <= now then return nil end
		local looks = owned()
		if #looks == 0 then return 0 end
		local beat = math.floor(now / Timing.FLICKER) + seed
		return looks[beat % #looks + 1].Id
	end
end

-- One slot of the row: what it wears, picked by a press (the grid then deals its place's looks).
local function slotTile(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	section: Sections.TSection,
	index: number,
	owned: () -> { EquipmentCore.TLook }
): TextButton
	local slot = section.Slots[index]
	local count = #section.Slots
	-- Its empty slot is WALK, drawn as the player's mark instead of a +.
	local isMovement = section.Key == "Movement"
	local worn = derive(function(): number
		return state.Dress().Slots[slot] or 0
	end)
	local flicker = flickerOf(state, slot, owned)
	local shown = function(): number
		return flicker() or worn()
	end
	-- What the last change took off, drawn while it is flicked away: 0 when the slot was empty before it too.
	local gone = vide.source(0)
	local was = worn()
	local seen: Types.TChange? = nil
	vide.effect(function()
		local last, id = state.Changed(), worn()
		-- Told apart by the change itself: this may run twice for one, its dress coming second.
		if last ~= seen then gone(was) end
		seen = last
		was = id
	end)
	local change = derive(function(): Types.TChange?
		local last = state.Changed()
		if not last then return nil end
		if last.Kind == "Whole" or last.Slot == slot then return last end
		return nil
	end)
	-- 0 to 1 as it is flicked out; 1 once gone, 0 while one is in.
	local lifted = derive(function(): number
		if worn() ~= 0 or flicker() then return 0 end
		local last = change()
		if not last or gone() == 0 then return 1 end
		return Progress(state.Now(), last.At, Timing.LIFT)
	end)
	-- 0 to 1 as a look falls in, or WALK's mark once what was worn is flicked out; 1 otherwise.
	local dropped = derive(function(): number
		local last = change()
		if not last then return 1 end
		local isWorn = worn() ~= 0
		if not isWorn and (not isMovement or lifted() < 1) then return 1 end
		if last.Kind ~= "Whole" and last.Kind ~= (if isWorn then "On" else "Off") then return 1 end
		local wait = if isWorn or gone() == 0 then 0 else Timing.LIFT
		return Progress(state.Now(), last.At, Timing.DROP, wait)
	end)
	-- How far out the picture drawn is: WALK's mark, drawn once the look is gone, stands at rest.
	local leaving = function(): number
		local out = lifted()
		return if isMovement and out >= 1 then 0 else out
	end
	local flash = derive(function(): number
		local last = change()
		-- A colour still being dragged flashes nothing until it is let go.
		if not last or last.Kind == "Off" or last.Kind == "Adjust" or not last.IsDone then return 0 end
		return Motion.Fade(state.Now(), last.At, Timing.FLASH)
	end)
	local ring = derive(function(): number
		local last = change()
		if not last or (last.Kind ~= "On" and last.Kind ~= "Whole") or worn() == 0 then return 1 end
		return Progress(state.Now(), last.At, Timing.RING)
	end)
	local dealt = Bits.Dealt(state, Timing.STAGGER * (index - 1))
	-- A double press takes off what it wears, as a second press on its card does.
	local isDoubled = Hand.Doubled()
	local left = (Layout.PANEL_SIZE.X - (count - 1) * Layout.SLOT_STEP - Layout.SLOT.X) / 2

	return ItemCard.Build({
		Name = slot,
		Size = Layout.SLOT,
		Position = UDim2.fromOffset(
			left + (index - 1) * Layout.SLOT_STEP + Layout.SLOT.X / 2,
			Layout.SLOT_TOP + Layout.SLOT.Y / 2
		),
		Hand = Hand.React("Take"),
		Accent = function(): Color3
			return Bits.AccentOf(shown())
		end,
		Title = function(): string
			local look = LOOKS[shown()]
			if look then return string.upper(look.Name) end
			return if isMovement then "WALK" else "EMPTY"
		end,
		Lit = function(): number
			return if shown() ~= 0 then 1 else 0
		end,
		IsSelected = function(): boolean
			return state.Slot() == slot and count > 1
		end,
		Grown = function()
			return Motion.Decelerate(dealt())
		end,
		Sheen = dealt,
		Flash = flash,
		Ring = ring,
		Picture = create("Frame")({
			Name = "Picture",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(Layout.SLOT_PICTURE, Layout.SLOT_PICTURE),
			BackgroundTransparency = 1,
			ZIndex = 4,
			create("Frame")({
				Name = "Moving",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					local fall = Timing.DROP_FROM * (1 - dropped()) ^ 2
					local rise = Timing.LIFT_TO * Motion.Out(leaving())
					return UDim2.new(0.5, 0, 0.5, -math.round(fall + rise))
				end,
				Size = UDim2.fromOffset(Layout.SLOT_PICTURE, Layout.SLOT_PICTURE),
				BackgroundTransparency = 1,
				ZIndex = 4,
				create("UIScale")({
					Scale = function()
						local grown = 1 + Timing.DROP_SCALE * (1 - Motion.Decelerate(dropped()))
						return grown * (1 - 0.4 * leaving())
					end,
				}),
				Bits.Picture(
					function()
						local current = shown()
						return if current ~= 0 then current elseif lifted() < 1 then gone() else 0
					end,
					Layout.SLOT_PICTURE,
					function(lookId: number)
						return state.Dress().Paints[lookId]
					end,
					nil,
					function()
						return Motion.Out(leaving())
					end,
					section.None
				),
			}),
			-- An empty slot's +, stamped in as its look is flicked out.
			Bits.Label({
				Name = "Plus",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(80, 80),
				Text = "+",
				TextSize = 64,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = Palette.Lavender,
				TextTransparency = 0.2,
				Visible = function()
					return shown() == 0 and lifted() >= 0.6 and not isMovement
				end,
			}),
		}),
		Activated = function()
			local isDouble = isDoubled()
			actions.PickLookSlot(slot)
			if isDouble and worn() ~= 0 then actions.PressLook(worn()) end
		end,
		OnSelected = function()
			actions.PickLookSlot(slot)
		end,
	})
end

-- The slot row of section `section`, drawn while it is picked.
local function slotRow(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	section: Sections.TSection,
	owns: (EquipmentCore.TLook) -> boolean
): Frame
	local isOn = function(): boolean
		return state.Section() == section.Key
	end
	-- One section's row is drawn at a time: the others' gestures never run (Parts.WhileOn).
	state = Parts.WhileOn(state, isOn)
	local tiles = table.create(#section.Slots)
	for index, slot in section.Slots do
		local owned = derive(function(): { EquipmentCore.TLook }
			local looks = {}
			for _, look in Sections.LooksFor(slot, owns) do
				if owns(look) then table.insert(looks, look) end
			end
			return looks
		end)
		tiles[index] = slotTile(state, actions, section, index, owned)
	end

	return create("Frame")({
		Name = "LockerSlots",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = isOn,
		ZIndex = 4,
		tiles,
	})
end

-- ITEMS | COLORS | ADJUST (or the section's own tabs) across the panel, centred, their rule under them.
local function tabRow(state: Types.TEquipmentState, actions: Types.TEquipmentActions, tabs: { Types.TTab }): Frame
	local isOn = function(): boolean
		return #Sections.Of(state.Section()).Tabs == #tabs
	end
	-- Drawn only for a section with these tabs: its gestures run only then (Parts.WhileOn).
	state = Parts.WhileOn(state, isOn)
	local words = table.create(#tabs)
	for index, tab in tabs do
		words[index] = TAB_WORDS[tab]
	end
	local openedAt = function(): number
		return math.max(state.ShownAt(), state.ModeAt(), state.SectionAt())
	end

	return create("Frame")({
		Name = "LockerTabs",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = isOn,
		ZIndex = 4,
		TabBar.Build({
			Tabs = words,
			Picked = function(): number
				return table.find(tabs, state.Tab()) or 1
			end,
			PickedAt = function()
				return state.TabAt()
			end,
			Pick = function(index: number)
				actions.Tab(tabs[index])
			end,
			IsOpen = state.IsShown,
			OpenedAt = openedAt,
			Now = state.Now,
			Elapsed = function(): number
				return state.Now() - openedAt()
			end,
			Origin = function()
				return Vector2.new(0, Layout.PILLS_TOP - TabBar.Layout.TAB_Y)
			end,
			Width = Layout.PANEL_SIZE.X,
			Fill = true,
			HasRule = true,
			-- L2 / R2 turn them (LobbyController's Classes screen): the pad never walks onto them.
			PadKeys = "LockerTab",
		}),
	})
end

-- How much of the section is owned (titles and emotes too), or how many outfits are saved. Reads vide sources.
local function countText(state: Types.TEquipmentState, owns: (EquipmentCore.TLook) -> boolean): () -> string
	return function(): string
		local section = Sections.Of(state.Section())
		if section.Key == "Outfits" then
			local saved = 0
			for _ in state.Outfits() do
				saved += 1
			end
			local slots = 0
			for _ in state.OutfitsOpen() do
				slots += 1
			end
			return Translate.F("{saved} / {slots} SAVED", { saved = saved, slots = slots })
		end
		if section.Key == "Titles" then
			local owned = 0
			for _ in TitlesController.State.Owned() do
				owned += 1
			end
			return Translate.F("{owned} / {total} OWNED", { owned = owned, total = #TitlesCore.TITLES })
		end
		if section.Key == "Emotes" then
			local owned = 0
			for _ in EmotesController.Owned() do
				owned += 1
			end
			return Translate.F("{owned} / {total} OWNED", { owned = owned, total = #DataCore.Emotes.All })
		end
		local places: { [string]: true } = {}
		for _, slot in section.Slots do
			places[EquipmentCore.PlaceOf[slot]] = true
		end
		local owned, total = 0, 0
		for place in places do
			for _, look in EquipmentCore.LooksByPlace[place] do
				total += 1
				if owns(look) then
					owned += 1
				end
			end
		end
		return Translate.F("{owned} / {total} OWNED", { owned = owned, total = total })
	end
end

-- `isUp`: whether the locker is on show; what it holds is built on turns of its own before that (Kept.Later).
function Panel.Build(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	owns: (EquipmentCore.TLook) -> boolean,
	isUp: () -> boolean
): Frame
	local headerIn = Bits.Dealt(state, 0)
	local headerSlide = function(): number
		return -math.round(ScreenMotion.Timing.TITLE_SLIDE * (1 - Motion.Decelerate(headerIn())))
	end
	local headerShown = function(): number
		return Motion.Out(headerIn())
	end
	local landed = Parts.Landing(state, 0)
	-- Never raised under the top bar as the other pages' panels are: it stands under the COSMETICS tab.
	local height = function(): number
		return Layout.PANEL_SIZE.Y
	end
	local arePanelsUp = Parts.ArePanelsUp(state)
	local fade, drop = Parts.ModeShown(state, "Cosmetics")

	local rows = {}
	for _, key in Sections.RAIL do
		local section = Sections.Of(key)
		if #section.Slots == 0 then continue end
		table.insert(
			rows,
			Kept.Later(function(): Frame
				return slotRow(state, actions, section, owns)
			end, function(): boolean
				return isUp() and state.Section() == key
			end)
		)
	end
	local section = function(): Sections.TSection
		return Sections.Of(state.Section())
	end
	local hasTabs = function(): boolean
		return #section().Tabs > 0
	end

	return create("Frame")({
		Name = "LockerPanel",
		BackgroundTransparency = 1,
		Visible = function()
			return arePanelsUp() and fade() > 0
		end,
		Position = function()
			return UDim2.fromOffset(Layout.PANEL.X + pageSpread.Spread(), Layout.PANEL.Y + drop())
		end,
		Size = function()
			return UDim2.fromOffset(Layout.PANEL_SIZE.X, height())
		end,
		ZIndex = 2,
		Parts.FadeGroup(fade, MARGIN, {
			Components.Panel({
				Tall = true,
				Brackets = true,
				BracketLength = Layout.BRACKET_LENGTH,
			}, {
				Name = "Panel",
				Size = UDim2.fromScale(1, 1),
				-- Stops a press here going through to the world under it.
				create("ImageButton")({
					Name = "Sink",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ImageTransparency = 1,
					Selectable = false,
					ZIndex = 0,
				}),
				Components.Sheen(landed, 3),
				Heading.Title("Panel", {
					Text = function()
						return section().Word
					end,
					Glyph = function()
						return section().Glyph
					end,
					Slide = headerSlide,
					Shown = headerShown,
				}, {
					Position = UDim2.fromOffset(Layout.HEADER.X, Layout.HEADER.Y),
				}),
				Heading.Info({
					Text = countText(state, owns),
					Slide = headerSlide,
					Shown = headerShown,
				}, {
					Position = UDim2.fromOffset(Layout.PANEL_SIZE.X - Layout.HEADER.X, Layout.HEADER.Y + 2),
				}),
				Heading.Rule({
					Width = Layout.RULE_WIDTH,
					Drawn = function()
						return Motion.Decelerate(headerIn())
					end,
					Scale = panelTop.Scale,
				}, {
					Position = UDim2.fromOffset(Layout.HEADER.X, Layout.RULE_Y),
					ZIndex = 4,
				}),
				rows,
				tabRow(state, actions, { "Items", "Colors", "Adjust" }),
				tabRow(state, actions, { "Items", "Colors" }),
				-- A section with nothing to paint or move: its rule right under the slots.
				Heading.Rule({
					Width = Layout.RULE_WIDTH,
					Drawn = function()
						return Motion.Decelerate(headerIn())
					end,
					Scale = panelTop.Scale,
				}, {
					Position = UDim2.fromOffset(Layout.HEADER.X, Layout.PLAIN_RULE_Y),
					Visible = function()
						return not hasTabs() and not Sections.IsOwnPanel(section().Key)
					end,
					ZIndex = 4,
				}),
				Items.Build(state, actions, owns, height, isUp),
				-- What another tab or section shows, each built on its own turn: in one, they held a frame 0.3 s on a PC.
				Kept.Later(function(): any
					return Colors.Build(state, actions)
				end, function(): boolean
					return state.Tab() == "Colors"
				end),
				Kept.Later(function(): any
					return Adjust.Build(state, actions)
				end, function(): boolean
					return state.Tab() == "Adjust"
				end),
				Kept.Later(function(): any
					return Emotes.Build(state, actions, height)
				end, function(): boolean
					return state.Section() == "Emotes"
				end),
				Kept.Later(function(): any
					return Outfits.Build(state, actions, height)
				end, function(): boolean
					return state.Section() == "Outfits"
				end),
				-- Seldom opened: built only then.
				vide.show(
					Kept.Opened(function(): boolean
						return state.Section() == "Titles"
					end),
					function(): any
						return Titles.Build(state, actions, height)
					end
				),
			}),
		}),
	})
end

return Panel
