--!nonstrict
-- The admin panel's look at one player, at the top of the PLAYER tab: who they are, their level, and how much they have of
-- everything, each a button to where it is listed. With several picked it asks for one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local AdminCore = require(ReplicatedStorage.GlobalShared.Core.AdminCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local OrdersCore = require(ReplicatedStorage.GlobalShared.Core.OrdersCore)
local Components = require(script.Parent.Parent.Components)
local Hand = require(script.Parent.Parent.Hand)
local Theme = require(script.Parent.Parent.Theme)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Label = Parts.Label

local WIDTH = 836

local Layout = table.freeze({
	PLATE_HEIGHT = 96,
	FACE = 72,
	NAME_X = 100,
	LEVEL_X = 486,
	BAR = Vector2.new(326, 16),
	-- The tiles, four a row.
	TILES_Y = 112,
	COLUMNS = 4,
	TILE = Vector2.new(198, 66),
	STEP = Vector2.new(212.67, 82),
})

local ACCENT = Color3.fromRGB(118, 93, 180)
local FACE = Color3.fromRGB(26, 17, 48)
-- A number changes by rolling there.
local ROLL = 0.5

local Profile = {}

Profile.HEIGHT = Layout.TILES_Y + Layout.STEP.Y * 2

-- What a tile counts: its key in the holdings, how many there are in all, and where a press goes: the card for it, or the
-- tab and section that lists them (the match lists them in one tab, the lobby in one each).
type TTile = {
	Word: string,
	Icon: string,
	Key: string,
	Most: number?,
	Card: string?,
	LobbyTab: string?,
	Section: string?,
}

local TILES: { TTile } = {
	if AdminCore.ById.Gold
		then { Word = "GOLD", Icon = EIcons.GoldCoin, Key = "Gold", Card = "Gold" }
		else { Word = "TROPHIES", Icon = EIcons.Trophy, Key = "Trophies" },
	{ Word = "GEMS", Icon = EIcons.Gem, Key = "Gems", Card = "Gems" },
	{
		Word = "ORDERS",
		Icon = EIcons.Scroll,
		Key = "Orders",
		Most = #OrdersCore.BOARDS * OrdersCore.BOARD_SIZE,
		Card = "Orders",
	},
	{
		Word = "WEAPONS",
		Icon = EIcons.Rifle,
		Key = "Guns",
		Most = #DataCore.Weapons.All,
		LobbyTab = "WEAPONS",
		Section = "TIER 1 WEAPONS",
	},
	{
		Word = "CLASSES",
		Icon = EIcons.Helmet,
		Key = "Classes",
		Most = #DataCore.Classes.All,
		LobbyTab = "GEAR",
		Section = "CLASSES",
	},
	{
		Word = "GEAR",
		Icon = EIcons.Chestplate,
		Key = "Gears",
		Most = #DataCore.Equipment.All,
		LobbyTab = "GEAR",
		Section = "EQUIPMENT",
	},
	{
		Word = "COSMETICS",
		Icon = EIcons.Hanger,
		Key = "Cosmetics",
		Most = #DataCore.Cosmetics.All,
		LobbyTab = "GEAR",
		Section = "COSMETICS",
	},
	{ Word = "POTIONS", Icon = EIcons.Flask, Key = "Potions", LobbyTab = "POTIONS", Section = "POTIONS" },
}

local function tile(state: Types.TAdminState, actions: Types.TAdminActions, spec: TTile, index: number): TextButton
	local canPress = spec.Card ~= nil or spec.LobbyTab ~= nil
	local hand = Hand.React("Operate", function(): boolean
		return canPress
	end)
	local held = derive(function(): number?
		local all = state.Held()
		return if all then all[spec.Key] or 0 else nil
	end)
	local rolled = Hand.Spring(function(): number
		return held() or 0
	end, ROLL)
	local text = derive(function(): string
		if not held() then return "-" end
		local now = Parts.Brief(math.max(0, math.round(rolled())))
		return if spec.Most then `{now}/{spec.Most}` else now
	end)
	local column, line = (index - 1) % Layout.COLUMNS, (index - 1) // Layout.COLUMNS

	return Components.Button({
		Name = `Has{spec.Key}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(
			math.round(Layout.STEP.X * column + Layout.TILE.X / 2),
			Layout.TILES_Y + Layout.STEP.Y * line + Layout.TILE.Y / 2
		),
		Size = UDim2.fromOffset(Layout.TILE.X, Layout.TILE.Y),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Activated = function()
			if not canPress then return end
			hand.Commit()
			if spec.Card then
				actions.Pick(AdminCore.ById[spec.Card])
			else
				actions.Jump(if AdminCore.IsMatch then "OWNED" else spec.LobbyTab :: string, spec.Section :: string)
			end
		end,
		hand.Events,
		create("UIScale")({ Scale = hand.Scale }),
		Components.DarkPlate({
			Brackets = hand.Rise,
			BracketLength = 12,
			BracketTransparency = function()
				return 0.65 - 0.35 * hand.Light()
			end,
		}, {
			Name = "Plate",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			Components.Picture(spec.Icon, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0, 32, 0.5, 0),
				Size = Components.PictureBox(40),
				ZIndex = 5,
			}),
			Label({
				Name = "Count",
				Position = UDim2.fromOffset(62, 8),
				Size = UDim2.fromOffset(Layout.TILE.X - 70, 26),
				TextSize = 26,
				AutoLocalize = false,
				Text = text,
				ZIndex = 5,
			}),
			Label({
				Name = "Word",
				Position = UDim2.fromOffset(62, 37),
				Size = UDim2.fromOffset(Layout.TILE.X - 70, 20),
				FontFace = Font.DisplayBold,
				TextSize = 20,
				TextColor3 = Palette.Lavender,
				Text = spec.Word,
				ZIndex = 5,
			}),
		}),
	}) :: TextButton
end

-- `came` is its way in with the page, 0 to 1; its left top corner goes at `at`.
function Profile.Build(state: Types.TAdminState, actions: Types.TAdminActions, came: () -> number, at: Vector2): Frame
	local looked = derive(function(): Types.TPlayer?
		return Parts.Looked(state)
	end)
	local xp = Hand.Spring(function(): number
		local held = state.Held()
		return if held then (held.Xp or 0) / PrizesCore.XpOf(held.Level or 1) else 0
	end, ROLL)
	local tiles = {}
	for index, spec in TILES do
		tiles[index] = tile(state, actions, spec, index)
	end

	return create("Frame")({
		Name = "Profile",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(at.X + WIDTH / 2, at.Y + Profile.HEIGHT / 2),
		Size = UDim2.fromOffset(WIDTH, Profile.HEIGHT),
		BackgroundTransparency = 1,
		ZIndex = 3,
		create("UIScale")({ Scale = came }),
		Components.Card({
			Accent = ACCENT,
			Face = FACE,
			Tint = 0.1,
			Edge = 2,
			Wide = true,
			Glow = ACCENT,
			GlowTransparency = 0.8,
		}, {
			Name = "Who",
			Size = UDim2.fromOffset(WIDTH, Layout.PLATE_HEIGHT),
			create("Frame")({
				Name = "Face",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 12, 0.5, 0),
				Size = UDim2.fromOffset(Layout.FACE, Layout.FACE),
				BackgroundColor3 = Palette.Ink,
				BorderSizePixel = 0,
				ZIndex = 4,
				create("UICorner")({ CornerRadius = UDim.new(0, 5) }),
				create("ImageLabel")({
					Name = "Head",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					Image = function()
						local player = looked()
						return if player then Parts.HeadOf(player.UserId) else ""
					end,
					ZIndex = 4,
					create("UICorner")({ CornerRadius = UDim.new(0, 5) }),
				}),
				Components.Border(5, { { Name = "Edge", Px = 2, Color = ACCENT } }, 5),
			}),
			Label({
				Name = "Name",
				Position = UDim2.fromOffset(Layout.NAME_X, 17),
				Size = UDim2.fromOffset(Layout.LEVEL_X - Layout.NAME_X - 20, 32),
				TextSize = 32,
				TextTruncate = Enum.TextTruncate.AtEnd,
				AutoLocalize = false,
				Text = function()
					local player = looked()
					if player then return player.DisplayName end
					return if next(state.Chosen()) then "SEVERAL PICKED" else "NOBODY PICKED"
				end,
			}),
			Label({
				Name = "User",
				Position = UDim2.fromOffset(Layout.NAME_X, 55),
				Size = function()
					-- With nobody looked at there is no level beside it.
					local right = if looked() then Layout.LEVEL_X else WIDTH
					return UDim2.fromOffset(right - Layout.NAME_X - 20, 22)
				end,
				FontFace = Font.DisplayBold,
				TextSize = 22,
				TextColor3 = Palette.Lavender,
				TextTruncate = Enum.TextTruncate.AtEnd,
				AutoLocalize = false,
				Text = function()
					local player = looked()
					return if player then `@{player.Name}` else "Pick one player to see what they have"
				end,
			}),
			create("Frame")({
				Name = "Level",
				Position = UDim2.fromOffset(Layout.LEVEL_X, 0),
				Size = UDim2.new(0, Layout.BAR.X, 1, 0),
				BackgroundTransparency = 1,
				Visible = function()
					return state.Held() ~= nil
				end,
				ZIndex = 4,
				Label({
					Name = "Word",
					Position = UDim2.fromOffset(0, 19),
					Size = UDim2.fromOffset(200, 28),
					TextSize = 28,
					AutoLocalize = false,
					Text = function()
						local held = state.Held()
						return if held then `LEVEL {Parts.Number(held.Level or 1)}` else ""
					end,
				}),
				Label({
					Name = "Xp",
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, 0, 0, 24),
					Size = UDim2.fromOffset(140, 20),
					FontFace = Font.DisplayBold,
					TextSize = 20,
					TextXAlignment = Enum.TextXAlignment.Right,
					TextColor3 = Palette.Lavender,
					AutoLocalize = false,
					Text = function()
						local held = state.Held()
						return if held then `{held.Xp or 0}/{PrizesCore.XpOf(held.Level or 1)} XP` else ""
					end,
				}),
				Components.Bar({
					Position = UDim2.fromOffset(0, 57),
					Size = UDim2.fromOffset(Layout.BAR.X, Layout.BAR.Y),
					BackgroundColor3 = Palette.Ink,
					ClipsDescendants = true,
					ZIndex = 4,
					create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
				}, xp, Palette.Violet),
			}),
		}),
		tiles,
	})
end

return Profile
