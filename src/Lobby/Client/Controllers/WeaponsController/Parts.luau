--!nonstrict
-- What the weapons screen's pieces share: his rarity colours, his badges and selection ring, a gun's
-- picture, and the clock every piece's entrance reads.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Switched = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Switched)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local ShardsCore = require(ReplicatedStorage.GlobalShared.Core.ShardsCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local Types = require(script.Parent.Types)
local TData = require(ReplicatedStorage.Types.TData)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

local Parts = {}

-- The most looks any gun has, its own counted: how many swatches the stage builds.
local mostLooks = 1
for _, gun in DataCore.Weapons.All do
	mostLooks = math.max(mostLooks, 1 + #(gun.Skins or {}))
end
Parts.MAX_LOOKS = mostLooks

-- The screen's open and shut is every screen's (ScreenMotion).
Parts.Timing = ScreenMotion.Timing

-- His card colours. A card's edge is its accent a little darker; the glow is the accent itself.
Parts.EDGE_SHARE = 0.85
Parts.RARITIES = Theme.Rarities
-- A gun not owned yet, drawn dim as his grey glyphs are.
Parts.LOCKED_TINT = Color3.fromRGB(128, 124, 140)
Parts.LOCKED_TRANSPARENCY = 0.25
function Parts.EdgeOf(accent: Color3): Color3
	local share = Parts.EDGE_SHARE
	return Color3.new(accent.R * share, accent.G * share, accent.B * share)
end

function Parts.Label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		ZIndex = 4,
		props,
	})
end

-- Seconds since the screen opened or shut, held once every gesture is over, so the clock ticking for a later
-- gesture works none of the open out again.
function Parts.Elapsed(state: Types.TWeaponsState): () -> number
	return derive(function(): number
		return math.min(state.Now() - state.ToggledAt(), ScreenMotion.Timing.SETTLED)
	end)
end

-- 0 to 1 as a piece's entrance runs, `delay` after the open; 1 while the screen shuts.
function Parts.Since(state: Types.TWeaponsState, elapsed: () -> number, delay: number, seconds: number): () -> number
	return derive(function(): number
		if not state.IsOpen() then return 1 end
		return Progress(elapsed(), delay, seconds)
	end)
end

-- How far from its place a piece is, as a share of its travel, decelerating in after `delay`; 0 while the screen
-- shuts, when it leaves with the rest (Parts.Leaving, Parts.Lift).
function Parts.Away(state: Types.TWeaponsState, elapsed: () -> number, delay: number): () -> number
	return derive(function(): number
		return 1 - ScreenMotion.Arrived(state.IsOpen(), elapsed(), delay)
	end)
end

-- How transparent a piece is: its fade in after `delay` (away at once, gentle onto the mark), an even fade out.
function Parts.Faded(state: Types.TWeaponsState, elapsed: () -> number, delay: number): () -> number
	return derive(function(): number
		return 1 - ScreenMotion.Shown(state.IsOpen(), elapsed(), delay)
	end)
end

-- Px to add to a panel's Y: dropping in from above after `delay` (by `travel`, a panel's by default), lifted with the
-- rest as the screen shuts.
function Parts.Drop(state: Types.TWeaponsState, elapsed: () -> number, delay: number, travel: number?): () -> number
	return derive(function(): number
		return ScreenMotion.Drop(state.IsOpen(), elapsed(), delay, travel)
	end)
end

-- 0 to 1: the light's travel across a panel that started dropping in at `delay`.
function Parts.Landed(state: Types.TWeaponsState, elapsed: () -> number, delay: number): () -> number
	return derive(function(): number
		return ScreenMotion.Landed(state.IsOpen(), elapsed(), delay)
	end)
end

-- For what grows in on its own and is under no panel's fade (cards, tabs, buttons): 1 while the screen is open, the
-- shared fade while it shuts, so everything leaves together.
function Parts.Leaving(state: Types.TWeaponsState, elapsed: () -> number): () -> number
	return derive(function(): number
		if state.IsOpen() then return 1 end
		return ScreenMotion.Shown(false, elapsed())
	end)
end

-- Px to add to a piece standing on its own while the screen shuts (lifted with the rest); 0 while it is open.
function Parts.Lift(state: Types.TWeaponsState, elapsed: () -> number): () -> number
	return derive(function(): number
		if state.IsOpen() then return 0 end
		return ScreenMotion.Drop(false, elapsed())
	end)
end

-- How a gun not owned is got, on its bottom slab: bought with Gems, given on a day of the daily rewards, in a shop
-- bundle (its Robux card), claimed by a Roblox Plus member, the free rewards' prize for doing every step, sold only in
-- the black market's cocoons (one an achievement gives too is still the market's), or given by an achievement alone.
export type TWay = "Gems" | "Daily" | "Bundle" | "Plus" | "Free" | "Market" | "Achievement"

-- Tier `tier`'s guns as the list shows them: one switched off live only to a player who owns it (its slab then says it
-- is unavailable: IsOff), and so one whose bundle is not made yet (ShopCore.IsGunHeldBack). Reads vide sources.
function Parts.Listed(state: Types.TWeaponsState, tier: number): { TData.TGun }
	local levels = state.Levels()
	local guns = {}
	for _, gun in LoadoutCore.ByTier[tier] do
		if levels[gun.Id] or not (Parts.IsOff(gun) or ShopCore.IsGunHeldBack(gun.Name)) then table.insert(guns, gun) end
	end

	return guns
end

-- Whether `gun` is switched off live: not sold, raised, tried, worn nor held. Reads a vide source.
function Parts.IsOff(gun: TData.TGun): boolean
	return not Switched.IsOn("Weapons", gun.Name)
end

function Parts.WayOf(gun: TData.TGun): TWay
	if gun.IsDailyPrize then return "Daily" end
	if gun.IsFreeReward then return "Free" end
	if gun.Bundle then return "Bundle" end
	if gun.IsPlus then return "Plus" end
	if gun.IsBlackMarket then return "Market" end
	if gun.Achievement then return "Achievement" end
	return "Gems"
end

-- Whether the Gems held buy `gun`, not owned yet, or (with the shards, for a last level) raise it if it is, or a Plus
-- member has it to claim: the up arrow (Notice) on its card. Reads vide sources.
function Parts.IsOffered(state: Types.TWeaponsState, gun: TData.TGun): boolean
	local level = state.Levels()[gun.Id]
	-- A starter is always owned; before the first Sync it is only not listed yet.
	if (not level and gun.Price == 0) or Parts.IsOff(gun) then return false end
	local way = Parts.WayOf(gun)
	if not level and way == "Plus" and state.IsPlusMember() then return true end
	-- Not sold for Gems: a day's prize, a bundle's, Plus members', the free rewards', the black market's, an achievement's.
	if not level and way ~= "Gems" then return false end
	local cost = if level then LoadoutCore.UpgradeCost(gun, level) else gun.Price
	if not cost or cost > state.Gems() then return false end
	local shards = if level then LoadoutCore.UpgradeShards(gun, level) else nil
	return ShardsCore.Covers(state.Energy(), shards)
end

-- Whether any of `guns` is offered: the arrow on the WEAPONS slab and on a tier's tab, so each leads to a card with one.
function Parts.HasOffer(state: Types.TWeaponsState, guns: { TData.TGun }): boolean
	for _, gun in guns do
		if Parts.IsOffered(state, gun) then return true end
	end

	return false
end

-- His badges, `size` px square: Check (his green tick square), Lock (his grey-edged ink square with a lock), Cosmetic
-- (the tick square in the cosmetics' violet with a hanger: a piece worn as a look).
function Parts.Badge(kind: string, size: number, props: { [any]: any }): Frame
	if kind == "Lock" then
		return Components.Plaque({
			Size = UDim2.fromOffset(size, size),
			Components.Picture(EIcons.Lock, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = Components.PictureBox(math.round(size * 0.56)),
				ZIndex = 2,
			}),
			props,
		})
	end

	local isCosmetic = kind == "Cosmetic"
	return create("Frame")({
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = if isCosmetic then Palette.Violet else Palette.Green,
		BorderSizePixel = 0,
		create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
		Components.Picture(if isCosmetic then EIcons.Hanger else EIcons.Check, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = Components.PictureBox(math.round(size * if isCosmetic then 0.74 else 0.62)),
			ZIndex = 2,
		}),
		props,
	})
end

-- His selection ring: a thin white rounded outline standing `outset` px off what it frames. `props` are its own
-- (size it to the framed piece; the outset is added).
function Parts.Ring(outset: number, props: { [any]: any }): Frame
	return create("Frame")({
		Name = "Ring",
		BackgroundTransparency = 1,
		create("Frame")({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, 2 * outset, 1, 2 * outset),
			BackgroundTransparency = 1,
			create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
			create("UIStroke")({
				Color = Palette.White,
				Thickness = 1.5,
				Transparency = 0.05,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),
		}),
		props,
	})
end

-- A gun's render (GunPicture.Gun: no ViewportFrame), side on, the barrel to the right and turned as on the match's
-- weapon card (GunPicture.CARD_TILT). `spec` is GunPicture.Gun's; `look` is the look it is drawn in (GunsCore.Look),
-- its own without one. A gun id with no record (0) draws nothing.
function Parts.Gun(gunId: () -> number, spec: { [any]: any }, props: { [any]: any }, look: (() -> number)?): Frame
	if spec.Rotation == nil then spec.Rotation = GunPicture.CARD_TILT end
	return GunPicture.Gun(function()
		local base = DataCore.Weapons.ById[gunId()]
		return if base then GunsCore.Look(base, if look then look() else 0) else nil
	end, spec, props)
end

-- Whether the player owns gun `gunId`'s look number `look` (0, its own, always). Reads a vide source.
function Parts.OwnsLook(state: Types.TWeaponsState, gunId: number, look: number): boolean
	if look == 0 then return true end
	return bit32.btest(state.OwnedLooks()[gunId] or 0, bit32.lshift(1, look - 1))
end

-- Whether `gun`'s look number `look` is the donors' gold.
function Parts.IsGold(gun: TData.TGun, look: number): boolean
	local skin = if gun.Skins then gun.Skins[look] else nil
	return skin ~= nil and skin.IsGold == true
end

-- The look gun `gunId` is held in. Reads a vide source.
function Parts.HeldLook(state: Types.TWeaponsState, gunId: number): number
	return state.Looks()[gunId] or 0
end

return Parts
