-- The prizes a look at ORDERS pays, flying: Gems into the HUD's counter, XP along the level plate's bar, the HUD let
-- have each piece as it lands (heldPrizes). One for the boards and one for the achievements, each with payouts of its
-- own.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local GemPayout = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GemPayout)
-- Through PlayerScripts, the copy that runs: requiring the StarterPlayer one would load a second controller.
local ProfileController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.ProfileController)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local heldPrizes = require(script.Parent.heldPrizes)

export type TFlights = {
	-- Whether Gems are landing in the counter now, and whether anything is still in the air. Vide sources.
	IsLandingGems: () -> boolean,
	IsPayingOut: () -> boolean,
	-- Where the Gems fly to (the glyph on the HUD's counter) and the XP (the level plate's bar).
	SetGemsTarget: (glyph: GuiObject) -> (),
	SetXpTarget: (bar: GuiObject) -> (),
	-- Makes the payouts and returns their layers, drawn in screen px over the screen's root. `scale` is the screen's;
	-- `xpHeld` all the XP the HUD holds back, whoever's: the bar is short of it, so that is where a piece must land.
	Build: (scale: () -> number, xpHeld: () -> number) -> { any },
	-- Throws what is left of `kind` at `keys` out of `from` (screen px) on payout `index`. Nowhere to fly, it is let
	-- through at once. A payout still flying another's is settled by the new burst (GemPayout), never left owing.
	Throw: (kind: heldPrizes.TKind, keys: { number }, index: number, from: Vector2?, now: number) -> (),
	Step: (now: number) -> (),
}

local prizeFlights = {}

-- `count` payouts of each kind for what `held` holds.
function prizeFlights.New(held: heldPrizes.THeld, count: number): TFlights
	local isLanding, isPayingOut = vide.source(false), vide.source(false)
	local gemPayouts: { GemPayout.TPayout } = {}
	local xpPayouts: { GemPayout.TPayout } = {}
	-- Where each XP payout lands along the bar: from and to, shares of it.
	local xpRanges: { Vector2 } = table.create(count, Vector2.zero)
	local gemsTarget: GuiObject? = nil
	local xpTarget: GuiObject? = nil
	local xpHeldOf: () -> number = held.Xp

	return {
		IsLandingGems = isLanding,
		IsPayingOut = isPayingOut,
		SetGemsTarget = function(glyph: GuiObject)
			gemsTarget = glyph
		end,
		SetXpTarget = function(bar: GuiObject)
			xpTarget = bar
		end,
		Build = function(scale: () -> number, xpHeld: () -> number): { any }
			xpHeldOf = xpHeld
			local layers = table.create(2 * count)
			for index = 1, count do
				local gems = GemPayout.Build(scale, function(): Vector2?
					local glyph = gemsTarget
					if not glyph or not glyph.Parent then return nil end
					return glyph.AbsolutePosition + glyph.AbsoluteSize / 2
				end)
				local xp = GemPayout.Build(scale, function(share: number): Vector2?
					local bar = xpTarget
					if not bar or not bar.Parent then return nil end
					local range = xpRanges[index]
					local size = bar.AbsoluteSize
					return bar.AbsolutePosition
						+ Vector2.new(size.X * (range.X + (range.Y - range.X) * share), size.Y / 2)
				end, EIcons.Rank, "Reel")
				gemPayouts[index], xpPayouts[index] = gems, xp
				table.insert(layers, gems.Layer)
				table.insert(layers, xp.Layer)
			end

			return layers
		end,
		Throw = function(kind: heldPrizes.TKind, keys: { number }, index: number, from: Vector2?, now: number)
			local amount, land = held.Throw(kind, keys)
			if amount <= 0 then return end
			local isGems = kind == "Gems"
			local payout = if isGems then gemPayouts[index] else xpPayouts[index]
			local target = if isGems then gemsTarget else xpTarget
			if not payout or not from or not target or not target.Parent then
				land(0)
				return
			end

			if not isGems then
				-- Each piece lands where the bar's fill will have reached once it has; over a level, to the old level's
				-- end.
				local landed = ProfileController.Xp - xpHeldOf()
				xpRanges[index] = Vector2.new(PrizesCore.BarSpan(ProfileController.Level, landed, amount))
			end
			payout.Burst(from, amount, now, land)
		end,
		Step = function(now: number)
			local isGemsBusy, isXpBusy = false, false
			for index, gems in gemPayouts do
				if gems.Step(now) then isGemsBusy = true end
				if xpPayouts[index].Step(now) then isXpBusy = true end
			end
			local isBusy = isGemsBusy or isXpBusy
			if isBusy ~= isPayingOut() then isPayingOut(isBusy) end
			if isGemsBusy ~= isLanding() then isLanding(isGemsBusy) end
		end,
	}
end

return table.freeze(prizeFlights)
