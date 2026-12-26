--!nonstrict
-- What the Mutation Lab's pieces share: his panel's rect, the open's clock and curves, the rarities' looks, a
-- potion's words, and his section header and word tag.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local panelTop = require(script.Parent.Parent.Parent.Utils.panelTop)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

local Parts = {}

-- A section header's middle line and its rule, from its top, as his were drawn (the rule his 39 px down).
local HEADER = table.freeze({
	MIDDLE = 14,
	RULE_Y = 39,
})

-- His drawn rects in px at 1080, from the screen's top left (UIMatt.md, Monster Mutation; measured off his PNGs).
Parts.PANEL = Rect.new(301, 170, 1619, 940)
-- How far the panel is raised to just under the top bar, its bottom staying put (Screen).
Parts.Lift = panelTop.Lift(Parts.PANEL.Min.Y)
-- Inside it, the column every row lines up on.
Parts.LEFT = 328
Parts.RIGHT = 1592
-- Both pages' first row stands at this top, so a tab switch moves nothing (no title over either).
Parts.TOP = 286

-- The header is every tab bar's (TabBar), its rule ROOM px higher than his, and the pages' first rows stand under it
-- as the daily screen's do: the BREW page's rows his ROOM px higher (Mutate, Tray), the room going to its cards.
Parts.ROOM = 24

-- The room the panel's rise and the header make goes to the BREW page's cards: the top row (the slots, the result
-- card) and the shards' cards under it each grow by a share, the shards' header and cards moving down by the top row's.
function Parts.TopGrowth(): number
	return math.floor((Parts.Lift() + Parts.ROOM) / 2)
end

function Parts.CardsGrowth(): number
	return Parts.Lift() + Parts.ROOM - Parts.TopGrowth()
end

-- Whether a brew could go now: one left, and two types with enough shards. Reads vide sources.
function Parts.CanBrew(state: Types.TLabState): boolean
	if state.BrewsLeft() <= 0 then return false end
	local enough = 0
	local energy = state.Energy()
	for _, shard in PotionsCore.SHARDS do
		if (energy[shard.Id] or 0) >= shard.Cost then
			enough += 1
		end
	end

	return enough >= 2
end

-- Whether an open slot has no potion in it. Reads vide sources.
function Parts.HasFreeSlot(state: Types.TLabState): boolean
	local open = 0
	for _, slot in state.Slots() do
		if slot.IsOpen then
			open += 1
		end
	end

	return #state.Equipped() < open
end

-- The screen's open and shut is every screen's (ScreenMotion).
Parts.Timing = ScreenMotion.Timing

Parts.RARITIES = Theme.RaritiesByNumber
Parts.MAX_RARITY = ERarities.Mythic

function Parts.Rarity(rarity: number)
	return Parts.RARITIES[rarity]
end

-- His locked cards' grey violet.
Parts.LOCKED = Color3.fromRGB(104, 84, 168)
-- The index's red: what is about to be dissolved.
Parts.DANGER = Color3.fromRGB(230, 60, 72)

-- A type of shards, by its data Id.
function Parts.Shard(shardId: number): TData.TShard
	return DataCore.Shards.ById[shardId]
end

-- A type of shards named in full (BASIC SHARDS), in the player's language: drawn with AutoLocalize off.
function Parts.ShardsWord(shard: TData.TShard): string
	return Translate.F("{shard} SHARDS", { shard = Translate.T(PotionsCore.ShardWord(shard)) })
end

-- A potion's effect lines at `rarity`, in the player's language.
function Parts.EffectLines(recipe: TData.TPotion, rarity: number): { string }
	local lines = {}
	for index, effect in PotionsCore.Effects(recipe, rarity) do
		lines[index] = PotionsCore.Describe(effect, Translate.T)
	end
	return lines
end

-- How many matches a potion lasts, in the player's language.
function Parts.MatchesWord(matches: number): string
	return if matches == 1
		then Translate.T("LASTS 1 MATCH")
		else Translate.F("LASTS {matches} MATCHES", { matches = matches })
end

function Parts.Label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 4,
		props,
	})
end

-- Seconds since the screen opened or shut, held once every gesture is over.
function Parts.Elapsed(state: Types.TLabState): () -> number
	return derive(function(): number
		return math.min(state.Now() - state.ToggledAt(), ScreenMotion.Timing.SETTLED)
	end)
end

-- How far from its place a piece on the panel is, as a share of its travel, decelerating in after `delay`; 0 while the
-- screen shuts, when it leaves with the panel.
function Parts.Away(state: Types.TLabState, elapsed: () -> number, delay: number): () -> number
	return derive(function(): number
		return 1 - ScreenMotion.Arrived(state.IsOpen(), elapsed(), delay)
	end)
end

-- How transparent a piece is: its fade in after `delay`, an even fade out.
function Parts.Faded(state: Types.TLabState, elapsed: () -> number, delay: number): () -> number
	return derive(function(): number
		return 1 - ScreenMotion.Shown(state.IsOpen(), elapsed(), delay)
	end)
end

-- When a page's pieces start coming in: its pick, or the screen opening on it.
function Parts.DealFrom(state: Types.TLabState): number
	return math.max(state.TabAt(), state.ToggledAt())
end

-- 0 to 1 as a page's piece grows onto its place, after the page is picked (or the screen opens on it) and `delay`; 1
-- while it is on show, and while the screen shuts: the panel takes its pieces out with it, where dealing them back
-- would drop them all at once. `isComing` false (one out of its window as it comes in): 1 at once, reading no clock.
function Parts.Dealt(state: Types.TLabState, tab: number, delay: number, isComing: (() -> boolean)?): () -> number
	return derive(function(): number
		if not state.IsOpen() then return 1 end
		if state.Tab() ~= tab then return 0 end
		if isComing and not isComing() then return 1 end
		return Motion.Decelerate(Progress(state.Now(), Parts.DealFrom(state), ScreenMotion.Timing.DEAL, delay))
	end)
end

-- How a page's title comes in (ScreenMotion.Title), `delay` into its page's way in: its slide in px, how transparent it
-- is, and how much of its rule is drawn. At rest while the screen shuts: the panel takes it out with everything else.
function Parts.Titled(state: Types.TLabState, tab: number, delay: number): Types.TTitled
	local elapsed = derive(function(): number?
		if not state.IsOpen() then return nil end
		if state.Tab() ~= tab then return -math.huge end
		return state.Now() - math.max(state.TabAt(), state.ToggledAt())
	end)

	return {
		Slide = derive(function(): number
			local t = elapsed()
			if not t then return 0 end
			return ScreenMotion.Title(true, t, delay)
		end),
		Faded = derive(function(): number
			local t = elapsed()
			if not t then return 0 end
			return 1 - ScreenMotion.Shown(true, t, delay)
		end),
		Drawn = derive(function(): number
			local t = elapsed()
			if not t then return 1 end
			return ScreenMotion.Rule(true, t, delay)
		end),
	}
end

-- A button's Interactable: off while the count menu is open, when its catcher has every press and nothing else in the
-- lab may light up. The lobby is a SurfaceGui, where a covered button still gets MouseEnter.
function Parts.Uncovered(state: Types.TLabState): () -> boolean
	return function(): boolean
		return not state.IsMenuOpen()
	end
end

-- His section header (SELECT ENERGY ... PICK 2): every screen's section title (Heading: the mark, the title, the gold
-- words at the right, the rule under it). `title`, `glyph` and `info` may be sources; `tint` is the mark's colour (a
-- white-plastic mark), nil for its own. Laid at `top` across the panel's column. `titled` (Parts.Titled) brings it in
-- as every title comes in.
function Parts.Header(
	title: any,
	info: any,
	top: number,
	glyph: any,
	tint: Color3?,
	props: { [any]: any },
	titled: Types.TTitled
): Frame
	local shown = derive(function(): number
		return 1 - titled.Faded()
	end)
	local row = Heading.Title("Section", {
		Text = title,
		Glyph = glyph,
		Slide = titled.Slide,
		Shown = shown,
	}, {
		Position = UDim2.fromOffset(0, HEADER.MIDDLE),
	})
	-- Heading draws a mark in its own colours; a white-plastic one is tinted here, its only picture.
	if tint then
		local mark = row:FindFirstChildWhichIsA("ImageLabel", true)
		if mark then mark.ImageColor3 = tint end
	end

	return create("Frame")({
		Name = "Header",
		Position = UDim2.fromOffset(Parts.LEFT, top),
		Size = UDim2.fromOffset(Parts.RIGHT - Parts.LEFT, 40),
		BackgroundTransparency = 1,
		ZIndex = 3,
		row,
		Heading.Info({
			Text = info,
			Slide = titled.Slide,
			Shown = shown,
		}, {
			Position = UDim2.new(1, -4, 0, HEADER.MIDDLE),
		}),
		Heading.Rule({ Width = Parts.RIGHT - Parts.LEFT, Drawn = titled.Drawn }, {
			Position = UDim2.fromOffset(0, HEADER.RULE_Y),
		}),
		props,
	})
end

-- A word tag (x10, NEW POTION, EPIC; Components.Tag) in `accent`, its word in ink or white. `text`, `accent`,
-- `isInk`, `textSize` and `padX` may be sources. Its size is the caller's (`props.Size`), the word centred; or, given
-- `padX`, it is that many px wider than its word on each side and only its height is the caller's.
function Parts.Tag(text: any, accent: any, isInk: any, textSize: any, props: { [any]: any }, padX: any?): Frame
	local size: UDim2 = props.Size
	return Components.Tag({
		Accent = accent,
		Text = text,
		IsInk = isInk,
		Height = size.Y.Offset,
		Width = if padX then nil else size.X.Offset,
		TextSize = textSize,
		Pad = padX or 0,
	}, { ZIndex = 5, props })
end

-- One ring thrown out of a piece: its own outline grown `reach` px off it and fading as `t` runs 0 to 1. Out of the
-- renderer at rest.
function Parts.Burst(t: () -> number, reach: number, color: any, props: { [any]: any }): Frame
	return create("Frame")({
		Name = "Burst",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = function()
			local grow = math.round(reach * Motion.Out(t()))
			return UDim2.new(1, 2 * grow, 1, 2 * grow)
		end,
		BackgroundTransparency = 1,
		Visible = function()
			local at = t()
			return at > 0 and at < 1
		end,
		create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		create("UIStroke")({ Color = color, Thickness = 3, Transparency = t }),
		props,
	})
end

return Parts
