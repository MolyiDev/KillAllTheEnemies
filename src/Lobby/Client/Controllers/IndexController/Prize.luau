--!nonstrict
-- A discovery's prize on its card. Not found yet, its Gems stand on the name plate, where a found one has its name, so
-- a locked card has no piece more than it had. Found, the card is lit green with its Gems in its top left corner until
-- its page pays it (Claims): the card strikes (a flash, a ring, a pop), the chip turns into a tick and is gone, and the
-- card is as it ever was.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local ItemCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ItemCard)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local PrizeParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PrizeParts)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette

local Timing = table.freeze({
	-- The glow's lift while it waits.
	LIFT = 0.36,
	-- A strike: the pop's size and spring, the flash and the ring.
	POP = 0.16,
	POP_PERIOD = 0.28,
	POP_DAMPING = 0.5,
	FLASH = 0.4,
	RING = 0.55,
	-- The tick in the chip's place: struck, held, gone.
	TICK_IN = 0.12,
	TICK_OUT = 0.5,
	TICK_GONE = 0.72,
	-- The chip's spring, in and out, and how long its pieces are kept for it once there is nothing to draw.
	CHIP_PERIOD = 0.2,
	CHIP_DAMPING = 0.7,
	CHIP_KEPT = 0.5,
})

local CHECK_SIZE = 40
-- The Gems on a locked card's name plate: their picture and number, and how lit they are.
local BAND_GEM = 26
local BAND_TEXT = 21
local BAND_LIT = 0.4

export type TReaction = {
	-- Whether the card shows a prize waiting: it waits to be paid, or its strike is still to come.
	IsWaiting: () -> boolean,
	Flash: () -> number,
	Ring: () -> number,
	Pop: () -> number,
	Lift: () -> number,
	Since: () -> number?,
	-- Whether it says what it pays: not paid yet, or its strike is still to come.
	IsOwed: () -> boolean,
	-- Whether its corner has anything to draw: found and not paid yet, or struck and not over.
	HasChip: () -> boolean,
}

local Prize = {}

-- What the prize of `id` on page `key` does to its card. `lit` is how far its discovery's reveal has come through.
function Prize.React(state: Types.TIndexState, key: number, id: number, lit: () -> number): TReaction
	local prizeKey = Parts.PrizeKey(key, id)
	local since = Parts.SinceStrike(state, prizeKey)
	local isWaiting = derive(function(): boolean
		if lit() < 1 then return false end
		local at = since()
		return if at then at < 0 else Parts.IsReady(state, key, id)
	end)

	return {
		IsWaiting = isWaiting,
		Since = since,
		IsOwed = derive(function(): boolean
			return since() ~= nil or Parts.IsOwed(state, key, id)
		end),
		HasChip = derive(function(): boolean
			return since() ~= nil or Parts.IsReady(state, key, id)
		end),
		Flash = Parts.Fading(since, Timing.FLASH),
		Ring = Parts.Over(since, Timing.RING, 1),
		Pop = Parts.Popped(since, Timing.POP, Timing.POP_PERIOD, Timing.POP_DAMPING),
		Lift = derive(function(): number
			return if isWaiting() then Timing.LIFT else 0
		end),
	}
end

local function chip(actions: Types.TIndexActions, reaction: TReaction, key: number, id: number): { any }
	local corner = ItemCard.TopLeft()
	local shown = Hand.Spring(function(): number
		return if reaction.IsWaiting() then 1 else 0
	end, Timing.CHIP_PERIOD, Timing.CHIP_DAMPING)
	local tick = derive(function(): number
		local at = reaction.Since()
		return if at and at >= 0 then at else math.huge
	end)

	return {
		create("Frame")({
			Name = "Prize",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(ItemCard.Look.CORNER, corner.Y),
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, ItemCard.BADGE),
			BackgroundTransparency = 1,
			ZIndex = 6,
			Visible = function()
				return shown() > 0.02
			end,
			create("UIScale")({ Scale = shown }),
			vide.action(function(frame: Instance)
				actions.MarkGlyph(Parts.PrizeKey(key, id), frame :: GuiObject)
				vide.cleanup(function()
					actions.MarkGlyph(Parts.PrizeKey(key, id), frame :: GuiObject, true)
				end)
			end),
			ItemCard.Chip(`+{Parts.GemsOf(key, id)}`, Palette.Green, true, EIcons.Gem, {
				Position = UDim2.fromOffset(0, 0),
			}),
		}),
		Lettered.Picture({
			Name = "Claimed",
			Picture = EIcons.Check,
			Longest = CHECK_SIZE,
			LetterSize = CHECK_SIZE,
			Color = Palette.Green,
			IsLetter = true,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(corner.X + CHECK_SIZE / 4, corner.Y + CHECK_SIZE / 8),
			ZIndex = 6,
			Visible = function()
				return tick() < Timing.TICK_GONE
			end,
			create("UIScale")({
				Scale = function()
					local at = tick()
					if at < Timing.TICK_OUT then
						return Motion.Lerp(0.4, 1, Motion.Out(math.min(at / Timing.TICK_IN, 1)))
					end
					return 1
						- Motion.Accelerate(
							math.clamp((at - Timing.TICK_OUT) / (Timing.TICK_GONE - Timing.TICK_OUT), 0, 1)
						)
				end,
			}),
		}),
	}
end

-- The Gems in the card's top left corner while they wait, and the tick they leave: built only for a card that has them,
-- as most cards of most visits do not.
function Prize.Chip(actions: Types.TIndexActions, reaction: TReaction, key: number, id: number): () -> any
	return vide.show(reaction.HasChip, function()
		return chip(actions, reaction, key, id), Timing.CHIP_KEPT
	end)
end

local function band(key: number, id: number, size: Vector2): Frame
	local look = ItemCard.Look
	return PrizeParts.Row({
		-- The Gems alone: the XP is on the stage.
		Prizes = function()
			return { Parts.PrizesOf(key, id)[1] }
		end,
		Size = BAND_GEM,
		TextSize = BAND_TEXT,
		-- Under a padlock a bare number is what it costs to open.
		IsGain = true,
		Lit = function(): number
			return BAND_LIT
		end,
		ZIndex = 5,
	}, {
		Name = "BandPrize",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(size.X / 2, size.Y - look.EDGE - look.BAND / 2),
		Size = UDim2.fromOffset(size.X - 2 * look.TITLE_INSET, BAND_GEM),
		ZIndex = 5,
	})
end

-- The Gems `id` of page `key` pays, on the name plate of its card (`size` px) while `isShown`, until its reveal comes
-- through.
function Prize.Band(key: number, id: number, isShown: () -> boolean, lit: () -> number, size: Vector2): () -> any
	return vide.show(function(): boolean
		return lit() <= 0 and isShown()
	end, function(): Frame
		return band(key, id, size)
	end)
end

return Prize
