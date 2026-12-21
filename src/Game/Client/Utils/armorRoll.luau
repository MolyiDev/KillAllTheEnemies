--!nonstrict
-- The EXTRACTED panel's roll for a piece of squad Bravo's armor (a completed mission's, EquipmentDropsService.RollMission):
-- a strip under the panel's cards with a card a piece (PieceCard) and how many are owned. A light runs along the cards;
-- with nothing won it runs off the end and that is all. With one won it comes round again, slows card by card and stops on
-- it: the piece bursts out of its card over the darkened panel (UI/Reveal) and flies home to be ticked off.
-- The outcome is the server's, known before the light sets off. Drawing only, on the panel's own clock.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local PieceCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PieceCard)
local Reveal = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Reveal)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local TData = require(ReplicatedStorage.Types.TData)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local Lerp = Motion.Lerp

-- Px at 1080: the strip's pieces from its corner, the reveal's middle from the panel's and its words' from that.
local Layout = table.freeze({
	SIZE = Vector2.new(1016, 124),
	WORD = Vector2.new(28, 48),
	WORD_SIZE = 40,
	COUNT_Y = 88,
	COUNT_SIZE = 22,
	CARD = Vector2.new(98, 104),
	CARD_GAP = 20,
	CARDS_RIGHT = 14,

	PIECE = 500,
	PIECE_Y = -50,
	CAPTION_Y = -250,
	CAPTION_SIZE = 34,
	NAME_Y = 246,
	NAME_SIZE = 84,
	STAT_Y = 324,
	STAT_SIZE = 32,
})

-- Seconds from the roll's start, or from the moment named.
local Timing = table.freeze({
	-- The first pass: a card a step. The ones after it slow to the stop: each step longer than the last, up to SLOWEST.
	STEP = 0.1,
	SLOWEST = 0.42,
	-- A card lit falls to REST of the light over LIGHT and keeps it while the light is on it, then lets go over FADE.
	LIGHT = 0.3,
	REST = 0.6,
	FADE = 0.16,
	-- From the light stopping: the card shakes and whitens, then the piece leaves it.
	CHARGE = 0.5,
	SHAKE = 5,
	-- The piece home (Reveal), the strip's answer.
	OWNED = 0.4,
	-- The last piece in: a light along all four, one after another.
	WHOLE_STEP = 0.12,
	WHOLE = 0.5,
	DARK = 0.9,
})
-- Whole laps the light runs before the one it stops on, with a piece won.
local LAPS = 1

local armorRoll = {}

armorRoll.HEIGHT = Layout.SIZE.Y
armorRoll.SIZE = Layout.SIZE

export type TSpec = {
	-- The pieces on the strip, those owned before this mission (by Id), and the one it gave (nil for none).
	Pieces: { TData.TEquipment },
	Owned: { [number]: boolean },
	Won: TData.TEquipment?,
	-- The strip's corner and the panel's size, in the panel's px.
	At: Vector2,
	Panel: Vector2,
	-- When the light sets off, on the panel's clock, and UiClock's time as that clock started.
	StartAt: number,
	OpenedAt: number,
	Elapsed: () -> number,
}

export type TRoll = {
	Strip: Frame,
	-- The reveal, over everything on the panel. Nil with nothing won.
	Reveal: Frame?,
	-- When the last of it is over, on the clock.
	EndAt: number,
	-- Adds what it is heard by.
	AddSounds: (score: uiSounds.TScore) -> (),
}

-- When the light reaches each card it passes, and which: `{ At, Index }` in order. It ends on the won card, or on the
-- last one of its single pass.
local function pathOf(count: number, wonIndex: number?): { { At: number, Index: number } }
	local steps = if wonIndex then count * LAPS + wonIndex else count
	local path = table.create(steps)
	local at = 0
	for step = 1, steps do
		path[step] = { At = at, Index = (step - 1) % count + 1 }
		-- The first pass is the same whatever comes of it.
		local slowed = if step < count then 0 else (step - count + 1) / math.max(steps - count, 1)
		at += Lerp(Timing.STEP, Timing.SLOWEST, slowed * slowed)
	end
	return path
end

function armorRoll.Build(spec: TSpec): TRoll
	local pieces = spec.Pieces
	local count = #pieces
	local won = spec.Won
	local wonIndex = if won then table.find(pieces, won) else nil
	local elapsed = spec.Elapsed
	local path = pathOf(count, wonIndex)
	local stopAt = spec.StartAt + path[#path].At
	local leaveAt = stopAt + Timing.CHARGE
	local times = Reveal.Times(leaveAt, if won then won.Rarity else "Rare")
	local arriveAt, ownedAt = times.ArriveAt, times.EndAt
	local ownedBefore = 0
	for _, piece in pieces do
		if spec.Owned[piece.Id] then
			ownedBefore += 1
		end
	end
	local isWhole = wonIndex ~= nil and ownedBefore + 1 >= count

	-- 0 to 1 as a gesture `seconds` long runs from `at`.
	local function since(at: number, seconds: number): number
		return Progress(elapsed(), at, seconds)
	end
	-- 1 at `at` falling to 0 over `seconds`; 0 before it.
	local function struck(at: number, seconds: number): number
		local t = elapsed() - at
		if t < 0 or t >= seconds then return 0 end
		local k = 1 - t / seconds
		return k * k
	end

	local isOwned = derive(function(): boolean
		return wonIndex ~= nil and elapsed() >= ownedAt
	end)

	local cardsLeft = Layout.SIZE.X - Layout.CARDS_RIGHT - count * Layout.CARD.X - (count - 1) * Layout.CARD_GAP
	local function middleOf(index: number): Vector2
		return Vector2.new(
			cardsLeft + (index - 1) * (Layout.CARD.X + Layout.CARD_GAP) + Layout.CARD.X / 2,
			Layout.SIZE.Y / 2
		)
	end

	local cards = table.create(count)
	for index, piece in pieces do
		local isWon = index == wonIndex
		local isHeld = spec.Owned[piece.Id] == true
		local passes = {}
		for order, step in path do
			if step.Index ~= index then continue end
			local following = path[order + 1]
			table.insert(passes, {
				At = spec.StartAt + step.At,
				-- The stop goes on into the charge, the end of a miss runs off the card as any step does.
				Until = if following
					then spec.StartAt + following.At
					else spec.StartAt + step.At + (if wonIndex then Timing.CHARGE else Timing.STEP),
			})
		end
		local wholeAt = ownedAt + Timing.OWNED + Timing.WHOLE_STEP * (index - 1)

		local passing = derive(function(): number
			local t = elapsed()
			local most = 0
			for _, pass in passes do
				if t < pass.At then continue end
				local held = Lerp(Timing.REST, 1, struck(pass.At, Timing.LIGHT))
				most = math.max(most, held * (1 - Progress(t, pass.Until, Timing.FADE)))
			end
			return most
		end)
		-- The stop: held lit and going whiter until the piece leaves.
		local charge = derive(function(): number
			if not isWon or elapsed() >= leaveAt then return 0 end
			return since(stopAt, Timing.CHARGE)
		end)
		local lit = derive(function(): number
			local answer = if isWon then struck(ownedAt, Timing.OWNED) else 0
			local whole = if isWhole then struck(wholeAt, Timing.WHOLE) else 0
			return math.max(0.7 * passing(), charge(), answer, 0.8 * whole)
		end)
		local middle = middleOf(index)

		cards[index] = create("Frame")({
			Name = piece.ModelName,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local shake = Timing.SHAKE * charge()
				if shake <= 0 then return UDim2.fromOffset(middle.X, middle.Y) end
				local t = elapsed()
				return UDim2.fromOffset(
					middle.X + math.round(shake * math.sin(t * 71)),
					middle.Y + math.round(shake * 0.6 * math.sin(t * 93))
				)
			end,
			Size = UDim2.fromOffset(Layout.CARD.X, Layout.CARD.Y),
			BackgroundTransparency = 1,
			ZIndex = 4,
			create("UIScale")({
				Scale = function()
					local answer = if isWon then 0.26 * struck(ownedAt, Timing.OWNED) else 0
					return 1 + 0.09 * passing() + 0.12 * charge() + answer
				end,
			}),
			PieceCard.Build({
				Piece = piece,
				Size = Layout.CARD,
				IsOwned = function()
					return isHeld or (isWon and isOwned())
				end,
				-- What is still to be won waits in the dark, and the light shows it as it passes.
				Dim = function()
					if isHeld or (isWon and isOwned()) then return 0 end
					return 1 - math.clamp(math.max(passing(), charge() * 3), 0, 1)
				end,
				Lit = lit,
				IsEmpty = function()
					if not isWon then return false end
					local t = elapsed()
					return t >= leaveAt and t < ownedAt
				end,
				Brackets = true,
				BracketsClosed = function()
					return isWon and elapsed() >= stopAt
				end,
			}, {}),
		})
	end

	local strip = Components.DarkPlate({}, {
		Name = "Armor",
		Size = UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y),
		Lettered.Words({
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(Layout.WORD.X, Layout.WORD.Y),
			Text = Translate.Mark("BRAVO ARMOR"),
			Size = Layout.WORD_SIZE,
			MaxWidth = cardsLeft - Layout.WORD.X - 24,
			Color = Palette.Violet,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 4,
		}),
		Lettered.Words({
			Name = "Count",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(Layout.WORD.X, Layout.COUNT_Y),
			Text = function()
				local owned = ownedBefore + (if isOwned() then 1 else 0)
				if owned >= count then return Translate.T("COMPLETE") end
				return Translate.F("{owned} OF {all} OWNED", { owned = owned, all = count })
			end,
			IsVerbatim = true,
			Size = Layout.COUNT_SIZE,
			MaxWidth = cardsLeft - Layout.WORD.X - 24,
			Color = function()
				return if isOwned() then Palette.Green else Palette.Lavender
			end,
			Clock = elapsed,
			SlamAt = function()
				return if isOwned() then ownedAt else -math.huge
			end,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 4,
		}),
		cards,
	})

	local reveal: Frame? = nil
	if won and wonIndex then
		local center = spec.Panel / 2
		local number, words = EquipmentCore.StatText(won.Stats[1])
		local place, side = PieceCard.PlaceOf(won, Layout.CARD)
		local home = spec.At + middleOf(wonIndex) - Layout.CARD / 2 + place
		local function atHome(): Vector2
			return home
		end
		Reveal.Warm({ won.Icon, PieceCard.WhiteOf(won) or won.Icon })
		local made = Reveal.Build({
			Clock = elapsed,
			OpenedAt = spec.OpenedAt,
			LeaveAt = leaveAt,
			Rarity = won.Rarity,
			Picture = won.Icon,
			White = PieceCard.WhiteOf(won),
			Caption = Translate.Mark("NEW ARMOR"),
			Name = Translate.T(string.upper(won.Name)),
			Lines = { { Text = `{number} {Translate.T(words)}`, Color = Palette.Green } },
			From = atHome,
			To = atHome,
			FromScale = side / Layout.PIECE,
			ToScale = side / Layout.PIECE,
			Middle = function()
				return center + Vector2.new(0, Layout.PIECE_Y)
			end,
			Size = Layout.PIECE,
			CaptionY = Layout.CAPTION_Y,
			CaptionSize = Layout.CAPTION_SIZE,
			NameY = Layout.NAME_Y,
			NameSize = Layout.NAME_SIZE,
			LineY = Layout.STAT_Y,
			LineSize = Layout.STAT_SIZE,
			LineGap = 40,
			MaxWidth = spec.Panel.X - 60,
			Dark = "Room",
			DarkAlpha = Timing.DARK,
		})
		made.ZIndex = 30
		reveal = made
	end

	return {
		Strip = strip,
		Reveal = reveal,
		EndAt = if wonIndex
			then ownedAt + Timing.OWNED + (if isWhole then count * Timing.WHOLE_STEP + Timing.WHOLE else 0)
			else stopAt + Timing.LIGHT,
		AddSounds = function(score: uiSounds.TScore)
			for index, step in path do
				-- The last one is the stop, heard as the stamp.
				if wonIndex and index == #path then break end
				score.Add(spec.StartAt + step.At, function()
					uiSounds.Play(if index > count then "ReelTickSlow" else "ReelTick")
				end)
			end
			if not won then return end
			score.Add(stopAt, function()
				uiSounds.Play("Stamp")
			end)
			score.Add(leaveAt, function()
				uiSounds.Play("Throw")
			end)
			score.Add(arriveAt, function()
				uiSounds.Reward(won.Rarity)
			end)
			score.Add(ownedAt, function()
				uiSounds.Landed(won.Material)
			end)
			if not isWhole then return end
			score.Add(ownedAt + Timing.OWNED, function()
				uiSounds.Reward("Legendary")
			end)
		end,
	}
end

return armorRoll
