--!nonstrict
-- A row of buttons of which one is picked, a slab gliding under it: the admin panel's GIVE and TAKE, its numbers offered
-- and an action's choices; and the same as a row of colours (Swatches), for the rarities.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Parent.Components)
local Hand = require(script.Parent.Parent.Hand)
local ScreenMotion = require(script.Parent.Parent.ScreenMotion)
local Theme = require(script.Parent.Parent.Theme)
local Parts = require(script.Parent.Parts)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Label = Parts.Label

local Timing = table.freeze({
	GLIDE = 0.28,
	GLIDE_DAMPING = 0.74,
	SHOW = 0.16,
	-- A swatch picked swells, and lets go with a little past.
	PICK = 0.26,
	PICK_DAMPING = 0.5,
})

export type TRow = {
	-- The buttons' names: `{Name}1` on.
	Name: string,
	Count: number,
	-- The row's middle, a button's size and the distance between two.
	Middle: Vector2,
	Size: Vector2,
	Step: number,
	-- Which is picked, 0 for none.
	Picked: () -> number,
	Pick: (index: number) -> (),
}

local Options = {}

local function middleOf(row: TRow, index: number): number
	return row.Middle.X + (index - (row.Count + 1) / 2) * row.Step
end

-- The glider's place: it stays where it was while none is picked, shrinking away there.
local function glider(row: TRow): (() -> number, () -> number)
	local last = 1
	local x = Hand.Spring(function(): number
		local index = row.Picked()
		if index > 0 then last = index end
		return middleOf(row, last)
	end, Timing.GLIDE, Timing.GLIDE_DAMPING)
	local present = Hand.Spring(function(): number
		return if row.Picked() > 0 then 1 else 0
	end, Timing.SHOW)

	return x, present
end

-- `word` is each button's, `kind` the slab's (Components.Slab's Kind, or a source of one).
function Options.Words(
	row: TRow,
	word: (index: number) -> string,
	kind: string | () -> string,
	textSize: number
): { any }
	local x, present = glider(row)
	local pieces: { any } = {}
	for index = 1, row.Count do
		local isPicked = derive(function(): boolean
			return row.Picked() == index
		end)
		local hand = Hand.React("Operate", function(): boolean
			return not isPicked()
		end)
		local place = UDim2.fromOffset(middleOf(row, index), row.Middle.Y)
		table.insert(
			pieces,
			Components.Button({
				Name = `{row.Name}{index}`,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = place,
				Size = UDim2.fromOffset(row.Size.X, row.Size.Y),
				BackgroundTransparency = 1,
				ZIndex = 4,
				Activated = function()
					hand.Commit()
					row.Pick(index)
				end,
				hand.Events,
				create("UIScale")({ Scale = hand.Scale }),
				Components.DarkPlate({}, {
					Name = "Plate",
					Size = UDim2.fromScale(1, 1),
					Hand.WashLayer(hand, 3, 3),
				}),
			})
		)
		table.insert(
			pieces,
			Label({
				Name = `{row.Name}Word{index}`,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = place,
				Size = UDim2.fromOffset(row.Size.X, textSize + 2),
				TextSize = textSize,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = function()
					return if isPicked() then Palette.White else Palette.Lavender
				end,
				AutoLocalize = false,
				Text = function()
					return word(index)
				end,
				ZIndex = 6,
				create("UIScale")({ Scale = hand.Scale }),
			})
		)
	end
	table.insert(
		pieces,
		Components.Slab({ Kind = kind }, {
			Name = `{row.Name}Glider`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.fromOffset(math.round(x()), row.Middle.Y)
			end,
			Size = UDim2.fromOffset(row.Size.X + 2, row.Size.Y + 2),
			Visible = function()
				return present() > ScreenMotion.SHOWN_FROM
			end,
			ZIndex = 5,
			create("UIScale")({ Scale = present }),
		})
	)

	return pieces
end

-- `color` is each one's; nil for one that rolls, drawn as a die.
function Options.Swatches(row: TRow, color: (index: number) -> Color3?): { any }
	local pieces: { any } = {}
	for index = 1, row.Count do
		local isPicked = derive(function(): boolean
			return row.Picked() == index
		end)
		local hand = Hand.React("Operate", function(): boolean
			return not isPicked()
		end)
		local grown = Hand.Spring(function(): number
			return if isPicked() then 1 else 0
		end, Timing.PICK, Timing.PICK_DAMPING)
		local face = color(index)
		table.insert(
			pieces,
			Components.Button({
				Name = `{row.Name}{index}`,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(middleOf(row, index), row.Middle.Y),
				Size = UDim2.fromOffset(row.Size.X, row.Size.Y),
				BackgroundTransparency = 1,
				ZIndex = function()
					return if isPicked() then 5 else 4
				end,
				Activated = function()
					hand.Commit()
					row.Pick(index)
				end,
				hand.Events,
				create("UIScale")({
					Scale = function()
						return hand.Scale() + 0.14 * grown()
					end,
				}),
				Components.Card({
					Accent = face or Palette.Lavender,
					Glow = face or Palette.Lavender,
					GlowTransparency = function()
						return 0.9 - 0.2 * hand.Light() - 0.5 * math.clamp(grown(), 0, 1)
					end,
					Tint = 0.95,
					Edge = 2,
				}, {
					Name = "Face",
					Size = UDim2.fromScale(1, 1),
					Hand.WashLayer(hand, 3, 5),
					if face
						then nil
						else Components.Picture(EIcons.Dice, {
							AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromScale(0.5, 0.5),
							Size = Components.PictureBox(row.Size.X - 16),
							ZIndex = 4,
						}),
					Components.Picture(EIcons.Check, {
						Name = "Tick",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = Components.PictureBox(26),
						Visible = function()
							return face ~= nil and grown() > 0.02
						end,
						ZIndex = 5,
						create("UIScale")({
							Scale = function()
								return math.max(grown(), 0)
							end,
						}),
					}),
				}),
			})
		)
	end

	return pieces
end

return Options
