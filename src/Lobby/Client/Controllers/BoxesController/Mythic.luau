--!nonstrict
-- A box's Mythic shown on its screen: UI/Reveal as it is for the prize itself, and beside it what a Mythic has and no
-- other: the room gone red behind bigger rays with embers going up through it, MYTHIC stamped over the prize, and then
-- the prize stepping up as its three pieces burst out of it one after another onto cards of their own, each under the
-- place it is worn in. All of it goes home together.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Parts = require(script.Parent.Parts)
local Soon = require(script.Parent.Soon)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Reveal = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Reveal)
local Showcase = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Showcase)
local Stamp = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Stamp)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local CENTRE = Vector2.new(0.5, 0.5)
local RED = Theme.Rarities.Mythic.Accent

local Mythic = {}

-- How much longer it stays than Reveal's own hold: Reveal's clock is slowed by that much from SLOW_FROM to SLOW_TO
-- after the strike, once its throw is over, so what still moves in it (its sway) never stops.
local SLOW_FROM, SLOW_TO = 1.3, 2.7

-- Seconds from the strike.
local At = table.freeze({
	STAMP = 0.5,
	-- The prize steps up, and each piece bursts out of it.
	UP = 1.2,
	UP_LONG = 0.5,
	PIECE = 1.5,
	PIECE_STEP = 0.3,
	PIECE_FLY = 0.34,
	PLACE = 0.16,
	-- The light across the cards, one after another, while they are read.
	SHEEN = 2.75,
	SHEEN_STEP = 0.14,
	SHEEN_LONG = 0.75,
	HOME = 0.36,
})
Mythic.At = At
-- The prize's middle at the strike and once it has stepped up, and how big it is then; the cards under it.
local Place = table.freeze({
	MIDDLE = Vector2.new(960, 470),
	UP = Vector2.new(960, 258),
	SCALE = 0.62,
	STAMP_Y = -336,
	CARDS_Y = 742,
	CARD = Vector2.new(286, 316),
	CARD_GAP = 40,
	BAND = 54,
	PICTURE = 226,
})
local EMBERS = 46

export type TSpec = {
	-- Seconds from the press, on the screen's clock.
	Since: () -> number,
	PressedAt: number,
	LeaveAt: number,
	-- HOLD: how much longer than Reveal's own.
	Hold: number,
	-- The prize and its pieces (Types.TItem; Kind: the place a piece is worn in).
	Item: any,
	Pieces: { any },
	-- Its cards built on turns of their own; nil: all at once.
	Soon: Soon.TSoon?,
	From: Vector2,
	To: Vector2,
	ToSize: number,
}

-- Px the whole page is knocked down by the strike and by each piece landing.
function Mythic.Jolt(since: number, leaveAt: number): number
	local struck = Reveal.Times(leaveAt, "Mythic").ArriveAt
	local function knock(at: number, far: number, seconds: number): number
		local t = since - at
		if t < 0 or t > seconds then return 0 end
		return far * math.sin(t * 52) * (1 - t / seconds) ^ 2
	end
	local all = knock(struck, 24, 0.5)
	for index = 0, 2 do
		all += knock(struck + At.PIECE + At.PIECE_STEP * index + At.PIECE_FLY, 9, 0.24)
	end
	return all
end

local function ember(clock: () -> number, shown: () -> number, random: Random): Frame
	local x, life, phase = random:NextNumber(0, 1920), random:NextNumber(1.5, 3.2), random:NextNumber()
	local side, sway = random:NextInteger(5, 13), random:NextNumber(10, 46)
	local color = if random:NextNumber() < 0.6
		then RED:Lerp(Palette.White, 0.15)
		else Palette.Gold:Lerp(Palette.White, 0.2)
	local gone = function(): number
		return (clock() / life + phase) % 1
	end
	return create("Frame")({
		Name = "Ember",
		AnchorPoint = CENTRE,
		Position = function()
			local k = gone()
			return UDim2.fromOffset(
				math.round(x + sway * math.sin(6.3 * (k * 1.4 + phase))),
				math.round(1110 - 1130 * k ^ 0.85)
			)
		end,
		Size = function()
			local px = math.round(side * math.min(1, (1 - gone()) * 2.4))
			return UDim2.fromOffset(px, px)
		end,
		BackgroundColor3 = color,
		BackgroundTransparency = function()
			return 1 - 0.8 * shown()
		end,
		BorderSizePixel = 0,
		ZIndex = 4,
	})
end

-- One of its pieces: white out of the prize and onto a card of its own at `slot`, which opens round it as it strikes.
local function pieceCard(spec: TSpec, struckAt: number, homeAt: number, index: number): { any }
	local piece = spec.Pieces[index]
	local side = math.round(Place.PICTURE * Parts.WIDE)
	local outAt = struckAt + At.PIECE + At.PIECE_STEP * (index - 1)
	local landAt = outAt + At.PIECE_FLY
	local goAt = homeAt + 0.04 * (index - 1)
	local row = #spec.Pieces * Place.CARD.X + (#spec.Pieces - 1) * Place.CARD_GAP
	local slot = Vector2.new(960 - row / 2 + (index - 0.5) * Place.CARD.X + (index - 1) * Place.CARD_GAP, Place.CARDS_Y)
	local clock = Parts.Within(spec.Since, outAt, goAt + At.HOME)
	local gone = function(): number
		return Motion.Accelerate(Progress(clock(), goAt, At.HOME - 0.08))
	end
	local placed = function(): number
		return Motion.Decelerate(Progress(clock(), landAt + 0.02, At.PLACE))
	end
	local made = {}
	table.insert(
		made,
		Components.Card({
			Accent = RED,
			Tint = 0.4,
			Band = Place.BAND,
			GlowTransparency = function()
				return 0.55 - 0.5 * Parts.Struck(clock(), landAt, 0.6)
			end,
		}, {
			Name = `Piece{index}`,
			AnchorPoint = CENTRE,
			Position = function()
				local back = gone()
				local at = slot:Lerp(spec.To, back)
				return UDim2.fromOffset(math.round(at.X), math.round(at.Y - 60 * math.sin(math.pi * back)))
			end,
			Size = UDim2.fromOffset(Place.CARD.X, Place.CARD.Y),
			Visible = function()
				return clock() >= landAt and gone() < 1
			end,
			ZIndex = 20 + index,
			create("UIScale")({
				Scale = function()
					-- The card opens round it from the strike.
					return Motion.Lerp(0.55, 1, Motion.Decelerate(Progress(clock(), landAt, 0.12)))
						* (1 + 0.24 * Parts.Struck(clock(), landAt, 0.4))
						* Motion.Lerp(1, 0.16, gone())
				end,
			}),
			Parts.Picture(piece, {
				AnchorPoint = CENTRE,
				Position = UDim2.new(0.5, 0, 0, (Place.CARD.Y - Place.BAND) / 2 + 8),
				Size = UDim2.fromOffset(side, side),
				ZIndex = 4,
			}),
			Lettered.Words({
				Name = "Name",
				AnchorPoint = CENTRE,
				Position = UDim2.new(0.5, 0, 1, -Place.BAND / 2 - 1),
				Text = piece.Name,
				Size = 34,
				Color = RED,
				MaxWidth = Place.CARD.X - 24,
				ZIndex = 5,
			}),
			Parts.White(piece, {
				AnchorPoint = CENTRE,
				Position = UDim2.new(0.5, 0, 0, (Place.CARD.Y - Place.BAND) / 2 + 8),
				Size = UDim2.fromOffset(side, side),
				ImageTransparency = function()
					return 1 - Parts.Struck(clock(), landAt, 0.55)
				end,
				ZIndex = 5,
			}),
			create("Frame")({
				Name = "Light",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ClipsDescendants = true,
				ZIndex = 7,
				Components.Sheen(function(): number
					return Progress(clock(), struckAt + At.SHEEN + At.SHEEN_STEP * (index - 1), At.SHEEN_LONG)
				end, 7, Place.CARD.X / Place.CARD.Y),
			}),
			Components.Tag({ Accent = Palette.Gold, Text = piece.Kind, IsInk = true, Height = 44, TextSize = 28 }, {
				Name = "Place",
				AnchorPoint = CENTRE,
				Position = UDim2.fromScale(0.5, 0),
				ZIndex = 9,
				create("UIScale")({
					Scale = function()
						return math.max(0.01, placed() * (1 + 0.3 * Parts.Struck(clock(), landAt + 0.12, 0.3)))
					end,
				}),
			}),
		})
	)
	-- On its way it is white, as the prize was: its shape alone, and two more of it trailing after.
	for trail = 0, 2 do
		local k = function(): number
			return Motion.Decelerate(Progress(clock() - 0.035 * trail, outAt, At.PIECE_FLY))
		end
		table.insert(
			made,
			Parts.White(piece, {
				AnchorPoint = CENTRE,
				Position = function()
					local at = Place.UP:Lerp(slot + Vector2.new(0, 8 - Place.BAND / 2), k())
					return UDim2.fromOffset(math.round(at.X), math.round(at.Y - 110 * math.sin(math.pi * k())))
				end,
				Size = function()
					local px = math.round(side * Motion.Lerp(0.25, 1.15, k()))
					return UDim2.fromOffset(px, px)
				end,
				ImageColor3 = if trail == 0 then Palette.White else RED:Lerp(Palette.White, 0.35),
				ImageTransparency = function()
					return if clock() < outAt + 0.035 * trail or clock() >= landAt then 1 else 0.32 * trail
				end,
				ZIndex = 33 - trail,
			})
		)
	end
	table.insert(
		made,
		create("Frame")({
			Name = "Thrown",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 19,
			Parts.Burst({
				Since = clock,
				At = landAt,
				Center = slot,
				Size = 330,
				Color = RED,
				Chips = 18,
				Rings = 1,
				Glow = 0.7,
				ZIndex = 1,
				Seed = 30 + index,
			}),
		})
	)

	return made
end

function Mythic.Build(spec: TSpec): Frame
	local clock = spec.Since
	local times = Reveal.Times(spec.LeaveAt, "Mythic")
	local struckAt, homeAt = times.ArriveAt, times.HomeAt + spec.Hold
	local slowed = SLOW_TO - SLOW_FROM
	local held = derive(function(): number
		local t = clock() - struckAt - SLOW_FROM
		if t <= 0 then return clock() end
		return if t < slowed + spec.Hold
			then struckAt + SLOW_FROM + t * slowed / (slowed + spec.Hold)
			else clock() - spec.Hold
	end)
	-- The room's own dark comes with the prize and lifts as it goes home.
	local dark = derive(function(): number
		return Motion.Out(Progress(clock(), spec.LeaveAt + 0.05, 0.29)) * (1 - Progress(clock(), homeAt, At.HOME))
	end)
	local lit = derive(function(): number
		if clock() < struckAt then return 0 end
		return 1 - Progress(clock(), homeAt - 0.12, 0.2)
	end)
	local isUp = derive(function(): boolean
		return clock() >= spec.LeaveAt and clock() < homeAt + At.HOME
	end)
	local up = derive(function(): number
		return Motion.Out(Progress(clock(), struckAt + At.UP, At.UP_LONG))
	end)
	-- Each piece that leaves it knocks it.
	local knocked = function(): number
		local all = 0
		for index = 1, #spec.Pieces do
			all += Parts.Struck(clock(), struckAt + At.PIECE + At.PIECE_STEP * (index - 1), 0.28)
		end
		return all
	end
	local function middle(): UDim2
		local at = Place.MIDDLE:Lerp(Place.UP, up())
		return UDim2.fromOffset(math.round(at.X), math.round(at.Y))
	end

	local rays, front = Showcase.Build({
		Look = "Rays",
		Diameter = 2500,
		Floor = 0,
		FloorSize = nil,
		Accent = function()
			return Color3.fromRGB(200, 24, 44)
		end,
		Shown = lit,
		CheeredAt = function()
			return if clock() >= struckAt then spec.PressedAt + struckAt else -math.huge
		end,
		IsActive = isUp,
	}, { Position = middle, ZIndex = 3 }, { Position = middle, ZIndex = 4 })
	-- Its own particles are the prize's; the embers are the room's.
	if front then front:Destroy() end

	local random = Random.new(9)
	local embers = table.create(EMBERS)
	local burning = Parts.Within(clock, struckAt, homeAt + 0.1)
	for index = 1, EMBERS do
		embers[index] = ember(burning, lit, random)
	end

	local cards = table.create(#spec.Pieces)
	for index in spec.Pieces do
		local function build(): { any }
			return pieceCard(spec, struckAt, homeAt, index)
		end
		cards[index] = if spec.Soon then spec.Soon(build) else build()
	end

	local stampedAt = struckAt + At.STAMP
	local group = create("Frame")({
		Name = "Prize",
		AnchorPoint = Vector2.new(0.5, Place.MIDDLE.Y / 1080),
		Position = middle,
		Size = UDim2.fromOffset(1920, 1080),
		BackgroundTransparency = 1,
		ZIndex = 10,
		create("UIScale")({
			Scale = function()
				return Motion.Lerp(1, Place.SCALE, up()) * (1 + 0.07 * knocked())
			end,
		}),
		Parts.Reveal({
			Item = spec.Item,
			Since = held,
			PressedAt = spec.PressedAt,
			LeaveAt = spec.LeaveAt,
			From = spec.From,
			FromSize = 120,
			-- Both in the group's own px, as small as it is by then.
			To = Place.MIDDLE + (spec.To - Place.UP) / Place.SCALE,
			ToSize = spec.ToSize / Place.SCALE,
			Dark = 0,
			IsBare = true,
		}),
		Components.FadeGroup("Stamp", function(): number
			return lit()
		end, { Size = UDim2.fromScale(1, 1), ZIndex = 60 }, {
			Components.Tag({ Accent = RED, Text = "MYTHIC", Height = 78, TextSize = 52, Width = 292 }, {
				Name = "Rarity",
				AnchorPoint = CENTRE,
				Position = UDim2.fromOffset(Place.MIDDLE.X, Place.MIDDLE.Y + Place.STAMP_Y),
				Visible = function()
					return clock() >= stampedAt
				end,
				ZIndex = 60,
				create("UIScale")({
					Scale = function()
						local fall = Motion.Accelerate(Progress(clock(), stampedAt, Stamp.Timing.FALL))
						return Motion.Lerp(Stamp.Timing.FROM, 1, fall)
					end,
				}),
				create("Frame")({
					Name = "Strike",
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Palette.White,
					BorderSizePixel = 0,
					ZIndex = 61,
					BackgroundTransparency = function()
						return 1 - 0.85 * Parts.Struck(clock(), stampedAt + Stamp.Timing.FALL, 0.3)
					end,
					create("UICorner")({ CornerRadius = UDim.new(0, 5) }),
				}),
			}),
			create("Frame")({
				Name = "StampThrown",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 59,
				Parts.Burst({
					Since = clock,
					At = stampedAt + Stamp.Timing.FALL,
					Center = Place.MIDDLE + Vector2.new(0, Place.STAMP_Y),
					Size = 300,
					Color = RED,
					Chips = 14,
					Rings = 0,
					Glow = 0.6,
					ZIndex = 1,
					Seed = 3,
				}),
			}),
		}),
	})

	return create("Frame")({
		Name = "Mythic",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = isUp,
		ZIndex = 40,
		create("Frame")({
			Name = "Dark",
			AnchorPoint = CENTRE,
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(4000, 4000),
			BackgroundColor3 = Color3.fromRGB(30, 3, 12),
			BorderSizePixel = 0,
			BackgroundTransparency = function()
				return 1 - 0.92 * dark()
			end,
		}),
		rays,
		embers,
		group,
		cards,
		-- The strike burns through everything for a moment.
		create("Frame")({
			Name = "Flash",
			AnchorPoint = CENTRE,
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(4000, 4000),
			BackgroundColor3 = Color3.fromRGB(255, 96, 88),
			BorderSizePixel = 0,
			BackgroundTransparency = function()
				return 1 - 0.6 * Parts.Struck(clock(), struckAt, 0.22)
			end,
			ZIndex = 50,
		}),
	})
end

return table.freeze(Mythic)
