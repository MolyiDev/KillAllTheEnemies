--!nonstrict
-- The squad's photo offered to its player on a results screen: the print laid down tilted, and one quiet button under
-- it, to share it, or to save it for who Roblox does not let share. Where it stands and what a press does are the
-- screen's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local SquadPrint = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.SquadPrint)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette

local Layout = table.freeze({
	BUTTON = Vector2.new(250, 69),
	-- From the print's lowest corner to the button.
	GAP = 22,
	TEXT = 32,
	-- Room round a piece in the group that fades it, for the button's glow and the print as it lands.
	MARGIN = 52,
})

local Timing = table.freeze({
	-- The print comes down onto its place from this much larger and more turned (degrees).
	LAND = 0.36,
	LAND_SCALE = 0.1,
	LAND_TURN = 5,
	BUTTON_DELAY = 0.18,
})

local SHARE = Translate.Mark("SHARE")
local SAVE = Translate.Mark("SAVE")

export type TOffer = {
	-- The middle of the button's lower edge, in px of what holds it.
	Foot: () -> Vector2,
	-- The print's width, in whole pixels of its paper (23 across), and its tilt in degrees.
	Width: number,
	Tilt: number,
	-- The screen's: whether it is up, the seconds since it went up or came down, and how long after it went up this lands.
	IsOpen: () -> boolean,
	Elapsed: () -> number,
	LandsAt: number,
	-- The commander in the photo (Utils/squadFigure).
	Figure: Model,
	MayShare: () -> boolean,
	Activated: () -> (),
}

local PhotoOffer = {}

-- How much room a print `width` wide takes, tilted by `tilt` degrees.
function PhotoOffer.BoxOf(width: number, tilt: number): Vector2
	local height = width * SquadPrint.SIZE.Y / SquadPrint.SIZE.X
	local turn = math.rad(math.abs(tilt))
	local cos, sin = math.cos(turn), math.sin(turn)
	return Vector2.new(width * cos + height * sin, width * sin + height * cos)
end

local function button(spec: TOffer): TextButton
	local hand = Hand.React("Operate", spec.IsOpen)

	return Components.Button({
		Name = "Share",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(Layout.BUTTON.X, Layout.BUTTON.Y),
		BackgroundTransparency = 1,
		Active = spec.IsOpen,
		Activated = function()
			if not spec.IsOpen() then return end
			hand.Commit()
			spec.Activated()
		end,
		hand.Events,
		create("UIScale")({ Scale = hand.Scale }),
		Components.Panel({ Brackets = true, HasInsetLine = false }, {
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			Lettered.Words({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = Layout.TEXT,
				Color = Palette.Lavender,
				Text = function(): string
					return if spec.MayShare() then SHARE else SAVE
				end,
				ZIndex = 4,
			}),
			Hand.WashLayer(hand, 3, 4),
		}),
	}) :: TextButton
end

local function print(spec: TOffer): Frame
	local landed = derive(function(): number
		return ScreenMotion.Arrived(spec.IsOpen(), spec.Elapsed(), spec.LandsAt, Timing.LAND)
	end)
	local sheet = create("Frame")({
		Name = "Print",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(spec.Width, math.round(spec.Width * SquadPrint.SIZE.Y / SquadPrint.SIZE.X)),
		Rotation = function()
			return spec.Tilt + math.sign(spec.Tilt) * Timing.LAND_TURN * (1 - landed())
		end,
		BackgroundTransparency = 1,
		create("UIScale")({
			Scale = function()
				return 1 + Timing.LAND_SCALE * (1 - landed())
			end,
		}),
	}) :: Frame
	SquadPrint.Figure(SquadPrint.Flat(sheet), spec.Figure)

	return sheet
end

function PhotoOffer.Build(spec: TOffer): { any }
	local box = PhotoOffer.BoxOf(spec.Width, spec.Tilt)
	local room = 2 * Vector2.one * Layout.MARGIN
	-- `child` in a group of its own, `size` large, its middle `up` over the foot, from `delay` after the print.
	local function fading(
		name: string,
		child: Instance,
		size: Vector2,
		up: number,
		delay: number,
		drop: number
	): { Instance }
		return Components.FadeGroup(name, function(): number
			return ScreenMotion.Shown(spec.IsOpen(), spec.Elapsed(), spec.LandsAt + delay)
		end, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local foot = spec.Foot()
				local lift = drop * (1 - ScreenMotion.Arrived(spec.IsOpen(), spec.Elapsed(), spec.LandsAt + delay))
				return UDim2.fromOffset(foot.X, foot.Y - up - math.round(lift))
			end,
			Size = UDim2.fromOffset(size.X + room.X, size.Y + room.Y),
		}, { child })
	end

	return {
		fading("Print", print(spec), box, Layout.BUTTON.Y + Layout.GAP + box.Y / 2, 0, 0),
		fading(
			"Share",
			button(spec),
			Layout.BUTTON,
			Layout.BUTTON.Y / 2,
			Timing.BUTTON_DELAY,
			ScreenMotion.Timing.PIECE_DROP
		),
	}
end

return PhotoOffer
