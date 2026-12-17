--!nonstrict
-- A level drawn as stars, on the classes and weapons screens: one star per upgrade bought, so level 1 shows none. The
-- first star not lit wears a gold outline in the star's own shape, and the next only once it has lit; a star lit by its
-- Gems landing is struck in and throws one echo of itself. Upgrades can be pressed as fast as the hand
-- goes: each level's Gems fly into their own star on their own stamp.
-- The outline and the echo are copies of the rendered star: the atlas has no flat star of its shape, and ImageColor3
-- only darkens, so the outline is the gold star itself, a share bigger, behind the one drawn.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local GemFlight = require(script.Parent.GemFlight)
local Hand = require(script.Parent.Hand)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette

local Tune = table.freeze({
	-- The outline: its size against the star's (its rim about 2 px at the screens' 20 to 23 px), and the size it
	-- closes in from as its star becomes the next, and grows back out to as it goes.
	OUTLINE_SCALE = 1.3,
	OUTLINE_FROM = 1.75,
	OUTLINE_PERIOD = 0.2,
	-- The strike as the Gems land: thrown this far past its size, ringing home on this spring.
	POP = 0.4,
	POP_PERIOD = 0.26,
	POP_DAMPING = 0.55,
	-- The echo: the lit star growing to REACH its size over ECHO seconds, from FROM transparency.
	ECHO = 0.5,
	ECHO_REACH = 2.6,
	ECHO_FROM = 0.1,
	-- A star shards were paid for too (TStar.IsGrand) is struck harder, and its echo goes further.
	GRAND_POP = 0.85,
	GRAND_REACH = 4.2,
	-- Its landings climb by this much of their pitch each, as the lab's do.
	GRAND_STEP = 0.05,
})

export type TStar = {
	-- The star's longer side in px, and the ZIndex of its lowest layer (it takes three).
	Glyph: number,
	ZIndex: number,
	-- The tint of a star not earned.
	Off: Color3,
	-- The screen's clock.
	Now: () -> number,
	-- 0 dark to 1 gold.
	Lit: () -> number,
	IsOutlined: () -> boolean,
	-- The moment its Gems set off (LevelStars.PaidAt), -math.huge for none.
	PaidAt: () -> number,
	-- Whether its level asked for shards as well: it lands harder.
	IsGrand: (() -> boolean)?,
}

local LevelStars = {}

-- From a level's Gems setting off to the moment its star lights, and how far apart the levels one answer grants set
-- theirs off.
LevelStars.FLIGHT_SECONDS = GemFlight.SECONDS
LevelStars.STAGGER_SECONDS = 0.1

-- How many stars a thing with `maxLevel` levels shows.
function LevelStars.Count(maxLevel: number): number
	return maxLevel - 1
end

-- One of a level's Gems landing in its star, `landed` of them in. A level shards were paid for too (`isGrand`) climbs to
-- its landing, and the top one lands on a purchase's reveal in place of the level's cue.
function LevelStars.PlayLanding(isLast: boolean, landed: number, isGrand: boolean, isTop: boolean)
	if isGrand then
		SoundsCore.PlayUIClimb("UI.UpgradePick", "Tick", 1 + Tune.GRAND_STEP * (landed - 1))
	else
		SoundsCore.PlayUINamed("UI.UpgradePick", "Tick")
	end
	if not isLast then return end
	if isGrand and isTop then
		SoundsCore.PlayUINamed("UI.UpgradePick", "RevealLegendary")
	else
		SoundsCore.PlayUINamed("UI", "WeaponUpgrade")
	end
end

-- The level shown out of `level`: a star whose Gems are still flying is not lit yet. `paidAt` is each star's moment
-- its Gems set off, nil for none.
function LevelStars.Landed(level: number, paidAt: { [number]: number }?, now: number): number
	if not paidAt then return level end
	local shown = level
	for star = 1, level - 1 do
		local at = paidAt[star]
		if at and now < at + GemFlight.SECONDS then
			shown -= 1
		end
	end

	return shown
end

-- `stars` (each star's moment its Gems set off) with the levels from `from` up to `to` set off from `at`, the first
-- `queued` staggers late (levels granted before them in the same answer), and how many that is. A new table: the
-- source holding these is replaced, never written into.
function LevelStars.SetOff(
	stars: { [number]: number }?,
	from: number,
	to: number,
	at: number,
	queued: number
): ({ [number]: number }, number)
	local copy = table.clone(stars or {})
	for star = from, to - 1 do
		copy[star] = at + LevelStars.STAGGER_SECONDS * (queued + star - from)
	end

	return copy, to - from
end

-- Star `star`'s moment its Gems set off out of `paidAt`, -math.huge for none. Derived, so the star and its flight's
-- pieces read one number each frame instead of looking it up.
function LevelStars.PaidAt(paidAt: () -> { [number]: number }?, star: number): () -> number
	return derive(function(): number
		local stars = paidAt()
		return if stars then stars[star] or -math.huge else -math.huge
	end)
end

-- Whether star `star` is outlined: the first not lit (`landed`, the level shown), short of the top. Stars pressed for
-- after it wait their turn: each is outlined as the one before it lights.
function LevelStars.IsOutlined(star: number, landed: number, maxLevel: number): boolean
	return star == landed and star < maxLevel
end

-- One star, centred on its Position in `props`.
function LevelStars.Star(spec: TStar, props: { [any]: any }): Frame
	local now, paidAt = spec.Now, spec.PaidAt
	local landsAt = function(): number
		return paidAt() + GemFlight.SECONDS
	end
	local outlined = Hand.Spring(function(): number
		return if spec.IsOutlined() then 1 else 0
	end, Tune.OUTLINE_PERIOD)
	-- Derived so Visible is written as it flips, not every frame of the spring.
	local isOutlineShown = derive(function(): boolean
		return outlined() > 0.01
	end)
	local isStruck = derive(function(): boolean
		local t, at = now(), landsAt()
		return t >= at and t < at + Tune.ECHO
	end)
	local isGrand = spec.IsGrand or function(): boolean
		return false
	end
	local pop, strike = Hand.Kick(Tune.POP_PERIOD, Tune.POP_DAMPING)
	vide.effect(function()
		if not isStruck() then return end
		vide.untrack(function()
			strike(if isGrand() then Tune.GRAND_POP else Tune.POP)
		end)
	end)
	local echo = derive(function(): number
		if not isStruck() then return 1 end
		return Motion.Progress(now(), landsAt(), Tune.ECHO)
	end)
	local box = Components.PictureBox(spec.Glyph)

	return create("Frame")({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = box,
		BackgroundTransparency = 1,
		ZIndex = spec.ZIndex,
		Components.Picture(EIcons.Star, {
			Name = "Outline",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			Visible = isOutlineShown,
			ImageTransparency = function()
				return 1 - outlined()
			end,
			ZIndex = spec.ZIndex,
			create("UIScale")({
				Scale = function()
					return Motion.Lerp(Tune.OUTLINE_FROM, Tune.OUTLINE_SCALE, outlined())
				end,
			}),
		}),
		Components.Picture(EIcons.Star, {
			Name = "Echo",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			Visible = function()
				return echo() < 1
			end,
			ImageTransparency = function()
				return Motion.Lerp(Tune.ECHO_FROM, 1, Motion.Out(echo()))
			end,
			ZIndex = spec.ZIndex + 1,
			create("UIScale")({
				Scale = function()
					return Motion.Lerp(
						1,
						if isGrand() then Tune.GRAND_REACH else Tune.ECHO_REACH,
						Motion.Decelerate(echo())
					)
				end,
			}),
		}),
		Components.Picture(EIcons.Star, {
			Name = "Star",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			ImageColor3 = function()
				return spec.Off:Lerp(Palette.White, spec.Lit())
			end,
			ZIndex = spec.ZIndex + 2,
			create("UIScale")({
				Scale = function()
					return 1 + pop()
				end,
			}),
		}),
		props,
	})
end

return LevelStars
