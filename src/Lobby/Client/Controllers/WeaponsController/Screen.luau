--!nonstrict
-- The weapons screen on his 1920 x 1080: the lobby dimmed as his lobby screens dim it, the four tier tabs, the list
-- (List), the stage (Stage), the info panel (Info) and the Gems flying between them (Flight). The HUD's Gems pill stays
-- up over it as the screen's balance. Pieces arrive staged by what the screen is for: the list, then the stage and the
-- gun, the info, the tabs, and the bottom row last.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local ItemCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ItemCard)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Notice = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Notice)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local TabBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TabBar)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local Flight = require(script.Parent.Flight)
local Info = require(script.Parent.Info)
local List = require(script.Parent.List)
local Paint = require(script.Parent.Paint)
local Parts = require(script.Parent.Parts)
local Stage = require(script.Parent.Stage)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local Label = Parts.Label
local GUNS = DataCore.Weapons.ById

-- His drawn rects in px at 1080, from the screen's top left.
local Layout = table.freeze({
	-- The tabs: the first one's top left, the step between them and their size, and the gun's box inside one.
	-- 170 x 150, not his 140 x 112, centred, grown up from where his ended (160): the cards' band grew for a word that
	-- reads on a phone (ItemCard), and the gun over it reads as one at a glance, as Survive a Million Monkeys' tier cards
	-- do; on a phone the space above is the top bar's free middle. Their middles stay where the phone fits them round
	-- the top bar; at 170 x 150 a tab under the hand reached past the screen's top and over the chevrons (the user,
	-- 2026-11-30), so 140 x 128: at a press (Take, 1.085) its brackets end 7 px under the top and 9 px off a chevron.
	TAB = Vector2.new(590, 21),
	TAB_STEP = 200,
	TAB_SIZE = Vector2.new(140, 128),
	TAB_GUN_BOX = 84,
	-- The chevrons between two tabs: their middle past a tab's right edge, half way to the next.
	CHEVRON = Vector2.new(30, 64),
	CHEVRON_TEXT = 22,
})

local Shared = ScreenMotion.Timing
local Timing = table.freeze({
	DIM = Shared.DIM,
	TABS_DELAY = Shared.TABS_DELAY,
	TABS_STAGGER = Shared.TABS_STAGGER,
	TABS_DROP = Shared.TABS_DROP,
	-- The gun a tier holds changing pops its picture.
	HELD_POP_PERIOD = 0.26,
	HELD_POP_DAMPING = 0.58,
	HELD_POP = 0.18,
})

-- The upgrade Notice's middle on a tab.
local NOTICE = ItemCard.TopLeft()

local Screen = {}

-- Where the lobby's Gems counter stands docked on this page (its middle, in the page's 1920 x 1080): over the info
-- panel's middle, level with the tabs' middle.
Screen.GEMS_DOCK = Vector2.new(Info.CENTER_X, Layout.TAB.Y + Layout.TAB_SIZE.Y / 2)

-- How long a purchase's Gems are in the air: the controller holds the purchase's answer until they land.
Screen.FLIGHT_SECONDS = Flight.SECONDS

local function tab(state: Types.TWeaponsState, actions: Types.TWeaponsActions, elapsed: () -> number, tier: number)
	local delay = Timing.TABS_DELAY + Timing.TABS_STAGGER * (tier - 1)
	local away = Parts.Away(state, elapsed, delay)
	local hand = Hand.React("Take")
	local isPicked = derive(function(): boolean
		return state.Tier() == tier
	end)
	local held = derive(function(): number
		return state.Equipped()[tier] or LoadoutCore.Starters[tier].Id
	end)
	-- The tab wears the rarity of the gun it holds, as that gun's card in the list does.
	local accent = derive(function(): Color3
		return Parts.RARITIES[GUNS[held()].Rarity].Accent
	end)
	local offer = derive(function(): boolean
		return Parts.HasOffer(state, LoadoutCore.ByTier[tier])
	end)
	local pop, strikePop = Hand.Kick(Timing.HELD_POP_PERIOD, Timing.HELD_POP_DAMPING)
	local last = nil
	vide.effect(function()
		local current = held()
		vide.untrack(function()
			if last and current ~= last then strikePop(Timing.HELD_POP) end
			last = current
		end)
	end)
	-- A pick answers as every tab bar's does (TabBar.Gesture): the light crosses the picked tier and its gun hops.
	local glint = derive(function(): number
		local at = state.TierAt()
		if state.Tier() ~= tier or at < state.ToggledAt() then return 1 end
		return Progress(state.Now(), at, TabBar.Gesture.GLINT)
	end)
	local hop, strikeHop = Hand.Kick(TabBar.Gesture.HOP_PERIOD, TabBar.Gesture.HOP_DAMPING)
	vide.effect(function()
		local at = state.TierAt()
		vide.untrack(function()
			if state.Tier() ~= tier or at < state.ToggledAt() then return end
			strikeHop(-TabBar.Gesture.HOP)
		end)
	end)
	local left = Layout.TAB.X + Layout.TAB_STEP * (tier - 1)

	-- It grows in from nothing rather than fading under a group: the hand moves its wash, sheen and brackets, and a
	-- group redraws its whole canvas for every frame of that. It goes with the rest under the tabs' group (tabs).
	return ItemCard.Build({
		Name = `Tier{tier}`,
		Size = Layout.TAB_SIZE,
		Position = function()
			return UDim2.fromOffset(
				left + Layout.TAB_SIZE.X / 2,
				Layout.TAB.Y + Layout.TAB_SIZE.Y / 2 - math.round(Timing.TABS_DROP * away())
			)
		end,
		Hand = hand,
		Accent = accent,
		Title = function()
			return Translate.F("TIER {tier}", { tier = tier })
		end,
		IsSelected = isPicked,
		Sheen = glint,
		Grown = function()
			return 1 - away()
		end,
		Picture = Parts.Gun(held, {}, {
			Name = "Gun",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.new(0.5, 0, 0.5, math.round(hop()))
			end,
			Size = UDim2.fromOffset(Layout.TAB_GUN_BOX, Layout.TAB_GUN_BOX),
			create("UIScale")({
				Scale = function()
					return 1 + pop()
				end,
			}),
		}),
		Children = {
			-- Where his gold badge stood: placed by its middle.
			Notice.Build({ Kind = "Upgrade", Size = ItemCard.BADGE, IsShown = offer }, {
				Position = UDim2.fromOffset(NOTICE.X, NOTICE.Y),
				ZIndex = 5,
			}),
		},
		Activated = function()
			actions.PickTier(tier)
		end,
	})
end

local function tabs(state: Types.TWeaponsState, actions: Types.TWeaponsActions, elapsed: () -> number): { Instance }
	local children = {}
	for tier = 1, LoadoutCore.TIERS do
		children[tier] = tab(state, actions, elapsed, tier)
	end

	-- His pink chevrons from each tab to the next. They fade in on their own, and out with the tabs' group.
	local chevronsFaded = derive(function(): number
		if not state.IsOpen() then return 0 end
		return 1 - ScreenMotion.Shown(true, elapsed(), Timing.TABS_DELAY + Timing.TABS_STAGGER * 2)
	end)
	for gap = 1, LoadoutCore.TIERS - 1 do
		local right = Layout.TAB.X + Layout.TAB_STEP * (gap - 1) + Layout.TAB_SIZE.X
		table.insert(
			children,
			Label({
				Name = `Chevron{gap}`,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(right + Layout.CHEVRON.X, Layout.TAB.Y + Layout.CHEVRON.Y),
				Size = UDim2.fromOffset(30, Layout.CHEVRON_TEXT),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextYAlignment = Enum.TextYAlignment.Center,
				TextSize = Layout.CHEVRON_TEXT,
				TextColor3 = Palette.Pink,
				TextTransparency = chevronsFaded,
				Text = "»",
			})
		)
	end

	-- Through a group only while the screen shuts, when they fade and lift with everything else.
	local lift = Parts.Lift(state, elapsed)

	return Components.FadeGroup("Tabs", Parts.Leaving(state, elapsed), {
		Position = function()
			return UDim2.fromOffset(0, math.round(lift()))
		end,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
	}, children)
end

-- `paint`: COLORS (Paint), whose rows the info panel lays.
function Screen.Build(state: Types.TWeaponsState, actions: Types.TWeaponsActions, paint: Paint.TPaint): { any }
	local elapsed = Parts.Elapsed(state)
	local dimFaded = Parts.Faded(state, elapsed, 0)
	-- The armoury behind the screen is the stage and stays as lit as it is.
	local dim = if Stage.HasRoom() then 0 else Timing.DIM

	return {
		-- Past the screen's edges whatever its shape, and it takes the clicks the pieces do not: this is a page, so a
		-- click on nothing shuts nothing.
		create("TextButton")({
			Name = "Dim",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(4, 4),
			BackgroundColor3 = Color3.new(),
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			BackgroundTransparency = function()
				return 1 - dim * (1 - dimFaded())
			end,
		}),
		-- One a turn while the screen is shut, all at once if it is opened first.
		Kept.Later(function(): { Instance }
			return tabs(state, actions, elapsed)
		end, state.IsOpen),
		Kept.Later(function(): Instance
			return List.Build(state, actions, elapsed)
		end, state.IsOpen),
		Kept.Later(function(): { Instance }
			return Stage.Build(state, actions, elapsed)
		end, state.IsOpen),
		Kept.Later(function(): Instance
			return Info.Build(state, actions, elapsed, paint)
		end, state.IsOpen),
		Flight.Build(state),
	}
end

return Screen
